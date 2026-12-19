import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../data/dishes.dart';
import '../data/ingredients.dart';
import '../data/kitchen_items.dart';
import '../data/quick_add.dart';
import '../data/swaps.dart';
import '../engine/dish.dart';
import '../engine/menu.dart';
import '../engine/planner.dart';
import '../engine/suggest.dart';
import '../services/kitchen_store.dart';

/// Something the menu needs and the kitchen does not have.
class Missing {
  const Missing(this.ingredient, this.amount, this.dishes);
  final Ingredient ingredient;
  final double amount;

  /// Names of the dishes that need it.
  final List<String> dishes;

  String get text => ingredient.basic
      ? ingredient.name
      : '${ingredient.name}, ${formatAmount(amount, ingredient.unit)}';
}

/// What a cooked meal took out of the kitchen.
class Used {
  const Used(this.item, this.left);
  final PantryItem item;

  /// What is left of it. Zero means it is gone.
  final double left;
  double get amount => item.amount! - left;
}

enum AddResult { added, removed, full }

/// The inventory, the plate and the shopping list. One object, because each is
/// worked out from the others.
class Kitchen extends ChangeNotifier {
  Kitchen(this._store, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  /// More than this does not fit on a table, or in one pair of hands.
  static const maxDishes = 6;

  final KitchenStore _store;
  final DateTime Function() _clock;
  StreamSubscription<KitchenData>? _remote;
  KitchenData _data = const KitchenData();
  KitchenData get data => _data;
  bool _loaded = false;
  bool get loaded => _loaded;
  DateTime get now => _clock();

  Future<void> load() async {
    _data = _learn(await _store.load() ?? const KitchenData());
    _loaded = true;
    _remote = _store.remote.listen((fresh) {
      // The meal on this stove stays as it is.
      _data = _learn(_data.session == null
          ? fresh.copyWith(session: _data.session)
          : fresh.copyWith(session: _data.session, menu: _data.menu, people: _data.people, burners: _data.burners, taste: _data.taste, swaps: _data.swaps));
      _forget();
      notifyListeners();
    });
    notifyListeners();
  }

  /// Puts the cook's own recipes into the library, and leaves out whatever this
  /// version does not know or cannot plan.
  static KitchenData _learn(KitchenData d) {
    d.learned.forEach(learnIngredient);
    final own = <Dish>[];
    for (final dish in d.own) {
      try {
        const Planner(tries: 1).plan(Menu(dishes: [dish], people: 4, ingredients: ingredients).steps, burners: 1);
        if (!dish.needs.every((n) => ingredients.containsKey(n.ingredient))) continue;
        learnDish(dish);
        own.add(dish);
      } catch (e) {
        debugPrint('Alfredo: a saved recipe could not be read. $e');
      }
    }
    return d.copyWith(
      own: own,
      menu: [for (final id in d.menu) if (dishById.containsKey(id)) id],
      pantry: [for (final p in d.pantry) if (ingredients.containsKey(p.ingredient)) p],
    );
  }

  @override
  void dispose() {
    _remote?.cancel();
    super.dispose();
  }

  void _set(KitchenData next) {
    _data = next;
    _forget();
    notifyListeners();
    unawaited(_store.save(next));
  }

  void _forget() {
    _menu = null;
    _plan = null;
    _meals = null;
    _stock = null;
    _canMake = null;
  }

  /// Saves again, for example right after signing in.
  void push() => unawaited(_store.save(_data));

  // ---- The library --------------------------------------------------------

  /// The cook's own recipes first, then the library.
  List<Dish> get library => [..._data.own, ...dishes];
  List<Dish> get own => _data.own;

  late final _suggesters = Expando<Suggester>();
  Suggester get suggester => _suggesters[_data.own] ??= Suggester(library: library, ingredients: ingredients, contents: contentsOf);

  /// Keeps a recipe that was written for this cook.
  void keep(Dish d, List<Ingredient> learned) {
    learned.forEach(learnIngredient);
    learnDish(d);
    _set(_data.copyWith(
      own: [d, ..._data.own.where((o) => o.id != d.id)],
      learned: [..._data.learned.where((i) => learned.every((l) => l.id != i.id)), ...learned],
    ));
  }

  void forgetOwn(String id) {
    _set(_data.copyWith(own: [..._data.own.where((d) => d.id != id)], menu: [..._data.menu.where((m) => m != id)]));
    forgetDish(id);
  }

  /// A dish as it will be cooked, with what was traded in it.
  Dish dish(String id) {
    var d = dishById[id]!;
    (_data.swaps[id] ?? const {}).forEach((from, to) {
      final s = allSwaps[from]?.where((s) => s.to == to).firstOrNull;
      if (s != null && d.needs.any((n) => n.ingredient == from)) d = d.swapped(from, to, s.ratio);
    });
    return d;
  }

  /// Trades one ingredient for another in a dish, or back with null.
  void swap(String dish, String from, String? to) {
    final mine = {...?_data.swaps[dish]};
    to == null ? mine.remove(from) : mine[from] = to;
    _set(_data.copyWith(swaps: {..._data.swaps, dish: mine}..removeWhere((_, v) => v.isEmpty)));
  }

  List<Swap> swapsOf(String ingredient) =>
      swapsFor(ingredient, have: (id) => inPantry(id) != null, allows: _data.taste.allows);

  // ---- The plate ----------------------------------------------------------

  List<Dish> get chosen => [for (final id in _data.menu) dish(id)];
  bool has(String dish) => _data.menu.contains(dish);
  bool get full => _data.menu.length >= maxDishes;

  AddResult toggle(String dish) {
    if (has(dish)) {
      _set(_data.copyWith(menu: [..._data.menu.where((d) => d != dish)]));
      return AddResult.removed;
    }
    if (full) return AddResult.full;
    // Rice and bread sit beside the main dish, whatever was picked first.
    final d = dishById[dish]!;
    final lead = d.course == Course.main && (_data.menu.isEmpty || dishById[_data.menu.first]!.course != Course.main);
    _set(_data.copyWith(menu: lead ? [dish, ..._data.menu] : [..._data.menu, dish]));
    return AddResult.added;
  }

  void setMenu(List<String> dishes, {Ware? ware}) => _set(_data.copyWith(menu: dishes, ware: () => ware));
  void clearPlate() => setMenu(const []);

  /// What it is served on: what the cook picked, or what suits the main dish.
  Ware get ware => _data.ware ?? chosen.firstOrNull?.ware ?? Ware.plate;
  set ware(Ware w) => _set(_data.copyWith(ware: () => w));

  int get people => _data.people;
  set people(int n) => _set(_data.copyWith(people: n.clamp(1, 8)));

  int get burners => _data.burners;
  set burners(int n) => _set(_data.copyWith(burners: n.clamp(1, 4)));

  bool get speaks => _data.speaks;
  set speaks(bool on) => _set(_data.copyWith(speaks: on));

  bool get hindi => _data.hindi;
  set hindi(bool on) => _set(_data.copyWith(hindi: on));

  Taste get taste => _data.taste;
  set taste(Taste t) => _set(_data.copyWith(taste: t));
  double get portion => _data.taste.hunger.portion;
  double get eaters => _data.people * portion;

  Menu? _menu;
  Menu get menu => _menu ??= menuFor(_data.menu);
  Menu menuFor(List<String> ids, {int? people, double? portion}) => Menu(
    dishes: [for (final id in ids) dish(id)],
    people: people ?? _data.people,
    portion: portion ?? this.portion,
    ingredients: ingredients,
  );

  Plan? _plan;

  /// The plan for what is on the plate, from its first step at 0.
  Plan get plan => _plan ??= const Planner().plan(menu.steps, burners: _data.burners);

  // ---- Suggestions --------------------------------------------------------

  List<Meal>? _meals;
  String _mealsFor = '';

  /// Plates to flick through, for this appetite, this kitchen and this hour.
  List<Meal> get meals {
    final t = now;
    final key = '${t.year}-${t.month}-${t.day} ${t.hour}';
    if (_meals == null || key != _mealsFor) {
      _mealsFor = key;
      _meals = suggester.meals(
        _data.taste,
        stock: stock,
        people: _data.people,
        burners: _data.burners,
        hour: t.hour,
        day: DateTime.utc(t.year, t.month, t.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay,
      );
    }
    return _meals!;
  }

  Stock? _stock;
  Stock get stock => _stock ??= Stock(
    amounts: {for (final p in _data.pantry) p.ingredient: p.amount},
    soon: {for (final p in useSoon) p.ingredient},
  );

  final _minutes = <String, int>{};

  /// How long a meal takes in this kitchen, rounded up to a minute.
  int minutesFor(Meal m) =>
      _minutes['${m.key} $people $burners $portion'] ??= suggester.minutesFor([for (final d in m.dishes) dish(d.id)], people: people, burners: burners, portion: portion);

  // ---- Serving time -------------------------------------------------------

  DateTime? _serveAt;

  /// When you want to eat, if you said so.
  DateTime? get wanted => _serveAt;
  set wanted(DateTime? t) {
    _serveAt = t;
    notifyListeners();
  }

  /// The earliest everything can be hot, starting this minute.
  DateTime get earliest => now.add(Duration(seconds: plan.length));

  /// When the food is: the time you asked for, or as soon as it can be.
  DateTime get serveAt {
    final w = _serveAt;
    final e = earliest;
    return w != null && w.isAfter(e) ? w : e;
  }

  /// True when the time you asked for is closer than the cooking takes.
  bool get tooSoon => _serveAt != null && _data.menu.isNotEmpty && _serveAt!.isBefore(earliest.subtract(const Duration(minutes: 1)));

  DateTime get startBy => serveAt.subtract(Duration(seconds: plan.length));

  // ---- The inventory ------------------------------------------------------

  List<PantryItem> get pantry => _data.pantry;
  String nameOf(String ingredient) => ingredients[ingredient]?.name ?? ingredient;
  PantryItem? inPantry(String id) => _data.pantry.where((p) => p.ingredient == id).firstOrNull;

  /// What is kept somewhere, what goes off first on top.
  List<PantryItem> inPlace(Place p) => [for (final i in _data.pantry) if (i.where == p) i]
    ..sort((a, b) {
      final c = (a.daysLeft(now) ?? 9999).compareTo(b.daysLeft(now) ?? 9999);
      return c != 0 ? c : ingredients[a.ingredient]!.name.compareTo(ingredients[b.ingredient]!.name);
    });

  /// What has to be used soon, soonest first. The freezer stops the clock.
  List<PantryItem> get useSoon => [
    for (final p in _data.pantry)
      if (p.where != Place.freezer && (p.daysLeft(now) ?? 99) <= 3) p,
  ]..sort((a, b) => a.daysLeft(now)!.compareTo(b.daysLeft(now)!));

  bool get hasSample => _data.pantry.any((p) => p.sample);

  void put(String id, {double? amount, DateTime? bestBefore, Place? place}) {
    final i = ingredients[id]!;
    final old = inPantry(id);
    final at = place ?? old?.place;
    _putItem(PantryItem(
      ingredient: id,
      amount: i.basic ? null : amount ?? old?.amount ?? usualAmount(i),
      bestBefore: bestBefore ?? _usualDate(i, at ?? i.place),
      place: at == i.place ? null : at,
    ));
  }

  DateTime? _usualDate(Ingredient i, Place at) {
    if (at == Place.freezer) return now.add(const Duration(days: 90));
    return i.shelfDays == null ? null : now.add(Duration(days: i.shelfDays!));
  }

  void _putItem(PantryItem item) =>
      _set(_data.copyWith(pantry: [item, ..._data.pantry.where((p) => p.ingredient != item.ingredient)]));

  /// Reads a typed line and puts it all away. What is there already grows.
  List<Entry> addLine(String line) {
    final entries = readPantryLine(line, now);
    final learned = <Ingredient>[];
    for (final e in entries) {
      if (e.ingredient.own && !ingredients.containsKey(e.ingredient.id)) {
        learnIngredient(e.ingredient);
        learned.add(e.ingredient);
      }
      final have = inPantry(e.ingredient.id);
      final more = e.amount ?? usualAmount(e.ingredient);
      put(
        e.ingredient.id,
        amount: e.ingredient.basic ? null : (have?.amount ?? 0) + more,
        bestBefore: e.bestBefore,
        place: e.place,
      );
    }
    if (learned.isNotEmpty) _set(_data.copyWith(learned: [..._data.learned, ...learned]));
    return entries;
  }

  void change(String id, {double? amount, DateTime? Function()? bestBefore, Place? place}) {
    final old = inPantry(id);
    if (old == null) return;
    var next = old.changed(amount: amount, bestBefore: bestBefore, place: place);
    if (place != null && place != old.where && bestBefore == null) next = next.changed(bestBefore: () => _usualDate(ingredients[id]!, place));
    _set(_data.copyWith(pantry: [for (final p in _data.pantry) p.ingredient == id ? next : p]));
  }

  void putAll(Iterable<String> ids) {
    for (final id in ids) {
      if (inPantry(id) == null) put(id);
    }
  }

  void takeOut(String id) => _set(_data.copyWith(pantry: [..._data.pantry.where((p) => p.ingredient != id)]));

  void restore(PantryItem item) => _putItem(item);

  static final _most = () {
    final out = <String, double>{};
    for (final d in dishes) {
      for (final n in d.needs) {
        out.update(n.ingredient, (v) => math.max(v, n.amount), ifAbsent: () => n.amount);
      }
    }
    return out;
  }();

  /// A sensible amount to start from: what people buy at once.
  static double usualAmount(Ingredient i) {
    final most = _most[i.id] ?? (i.each != null && i.unit.isNotEmpty ? i.each! * 2 : i.unit.isEmpty ? 1 : 200);
    final bought = switch (i.unit) {
      'g' || 'ml' => most >= 150 && (i.shelfDays ?? 99) > 3 ? most * 2 : most,
      _ => math.max(most, 2.0),
    };
    return tidyAmount(bought, i.unit);
  }

  static const basics = ['salt', 'black_pepper', 'oil', 'olive_oil', 'soy_sauce', 'vinegar', 'chilli_flakes', 'cumin', 'paprika', 'turmeric', 'garam_masala', 'oregano', 'honey', 'stock', 'mustard', 'cornflour'];

  /// Fills the kitchen with an example. Every item is marked as a sample.
  void trySample() {
    const fresh = {
      'spinach': 1, 'chicken': 1, 'mushroom': 2, 'curd': 3, 'coriander': 2, 'tomato': 4, 'cucumber': 3, 'scallion': 3, 'cherry_tomato': 4,
      'egg': 12, 'milk': 4, 'cheddar': 20, 'parmesan': 40, 'feta': 9, 'butter': 30, 'cream': 4, 'bok_choy': 2,
      'onion': 14, 'potato': 12, 'garlic': 20, 'ginger': 12, 'pepper': 6, 'lemon': 8, 'lime': 8, 'carrot': 10, 'bread': 3, 'banana': 2,
    };
    const dry = ['spaghetti', 'noodles', 'rice', 'short_rice', 'chickpeas', 'tinned_tomato', 'coconut_milk', 'flour', 'miso', 'gochujang'];
    const frozen = ['prawns', 'peas', 'dumpling_wrappers'];
    final all = {...fresh.keys, ...dry, ...frozen, ...basics};
    _set(_data.copyWith(pantry: [
      for (final e in fresh.entries)
        PantryItem(ingredient: e.key, amount: usualAmount(ingredients[e.key]!), bestBefore: now.add(Duration(days: e.value)), sample: true),
      for (final id in frozen)
        PantryItem(ingredient: id, amount: usualAmount(ingredients[id]!), bestBefore: now.add(const Duration(days: 80)), place: Place.freezer, sample: true),
      for (final id in dry)
        PantryItem(ingredient: id, amount: ingredients[id]!.basic ? null : usualAmount(ingredients[id]!), sample: true),
      for (final id in basics) PantryItem(ingredient: id, sample: true),
      ..._data.pantry.where((p) => !p.sample && !all.contains(p.ingredient)),
    ]));
  }

  void clearSample() => _set(_data.copyWith(pantry: [..._data.pantry.where((p) => !p.sample)]));

  /// What a meal takes out of the kitchen, to show before or after doing it.
  List<Used> usedBy(Menu cooked) {
    final totals = cooked.totals;
    return [
      for (final p in _data.pantry)
        if (p.amount != null && totals[p.ingredient] != null) Used(p, math.max(0, p.amount! - totals[p.ingredient]!) < .01 ? 0 : math.max(0, p.amount! - totals[p.ingredient]!)),
    ];
  }

  /// Takes the cooked meal out of the inventory.
  List<Used> useUp(Menu cooked) {
    final used = usedBy(cooked);
    final left = {for (final u in used) u.item.ingredient: u.left};
    _set(_data.copyWith(
      pantry: [
        for (final p in _data.pantry)
          if (!left.containsKey(p.ingredient)) p else if (left[p.ingredient]! > 0) p.changed(amount: left[p.ingredient]),
      ],
      ticked: {},
    ));
    return used;
  }

  /// Puts back what [useUp] took.
  void putBack(List<Used> used) {
    final back = {for (final u in used) u.item.ingredient: u.item};
    _set(_data.copyWith(pantry: [
      for (final p in _data.pantry) back.remove(p.ingredient) ?? p,
      ...back.values,
    ]));
  }

  // ---- What is missing ----------------------------------------------------

  List<Missing> missingFor(List<String> ids) {
    final m = identical(ids, _data.menu) ? menu : menuFor(ids);
    final out = <Missing>[];
    for (final e in m.totals.entries) {
      final i = ingredients[e.key]!;
      final have = inPantry(e.key);
      if (i.basic) {
        if (have != null) continue;
      } else if (have != null && (have.amount == null || have.amount! >= e.value - .01)) {
        continue;
      }
      out.add(Missing(
        i,
        i.basic ? e.value : tidyAmount(e.value - (have?.amount ?? 0), i.unit),
        [for (final d in m.dishes) if (d.needs.any((n) => n.ingredient == e.key)) d.name],
      ));
    }
    return out;
  }

  List<Missing> get shopping => missingFor(_data.menu);

  /// What can be made: dishes that fit diet and allergies, with the things
  /// that will not keep first, then by how little is missing. Spices and oil
  /// count for less than food.
  List<(Dish, List<Missing>)> get canMake => _canMake ??= _rank();
  List<(Dish, List<Missing>)>? _canMake;

  List<(Dish, List<Missing>)> _rank() {
    final soon = stock.soon;
    final rows = <(Dish, List<Missing>, double)>[];
    for (final d in library) {
      if (!taste.allows(contentsOf(d))) continue;
      final m = missingFor([d.id]);
      final food = m.where((x) => !x.ingredient.basic).length;
      final rank = food * 3.0 + (m.length - food) * .6 - d.needs.where((n) => soon.contains(n.ingredient)).length * 2;
      rows.add((d, m, rank));
    }
    final order = {for (final (i, r) in rows.indexed) r.$1.id: i};
    rows.sort((a, b) {
      final c = a.$3.compareTo(b.$3);
      return c != 0 ? c : order[a.$1.id]!.compareTo(order[b.$1.id]!);
    });
    return [for (final r in rows) (r.$1, r.$2)];
  }

  bool isTicked(String ingredient) => _data.ticked.contains(ingredient);

  void tick(String ingredient) {
    final t = {..._data.ticked};
    t.contains(ingredient) ? t.remove(ingredient) : t.add(ingredient);
    _set(_data.copyWith(ticked: t));
  }

  /// Moves everything in the basket into the kitchen.
  int unpack() {
    final bought = [for (final m in shopping) if (_data.ticked.contains(m.ingredient.id)) m];
    for (final m in bought) {
      final have = inPantry(m.ingredient.id)?.amount ?? 0;
      put(m.ingredient.id, amount: m.ingredient.basic ? null : have + m.amount);
    }
    final done = [for (final n in _data.notes) if (n.done) n];
    // "Kitchen roll" is not food. What Alfredo knows goes in the fridge.
    for (final n in done) {
      if (readPantryLine(n.text, now) case [final e] when !e.ingredient.own) addLine(n.text);
    }
    _set(_data.copyWith(ticked: {}, notes: [..._data.notes.where((n) => !n.done)]));
    return bought.length + done.length;
  }

  int get inBasket =>
      shopping.where((m) => _data.ticked.contains(m.ingredient.id)).length + _data.notes.where((n) => n.done).length;

  void addNote(String text) {
    final t = text.trim();
    if (t.isEmpty || _data.notes.any((n) => n.text.toLowerCase() == t.toLowerCase())) return;
    _set(_data.copyWith(notes: [..._data.notes, ShoppingNote(t)]));
  }

  void tickNote(ShoppingNote n) => _set(_data.copyWith(
    notes: [for (final o in _data.notes) identical(o, n) ? ShoppingNote(o.text, done: !o.done) : o],
  ));

  void removeNote(ShoppingNote n) => _set(_data.copyWith(notes: [..._data.notes.where((o) => !identical(o, n))]));

  // ---- The meal being cooked ----------------------------------------------

  Map<String, Object?>? get session => _data.session;

  void touch() => notifyListeners();

  /// Saved quietly: nothing on screen depends on it.
  void saveSession(Map<String, Object?>? session) {
    _data = session == null ? _data.copyWith(clearSession: true) : _data.copyWith(session: session);
    unawaited(_store.save(_data));
  }
}
