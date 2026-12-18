import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../data/dishes.dart';
import '../data/ingredients.dart';
import '../data/kitchen_items.dart';
import '../engine/dish.dart';
import '../engine/menu.dart';
import '../engine/planner.dart';
import '../services/kitchen_store.dart';

/// Something the menu needs and the pantry does not have.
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

enum AddResult { added, removed, full }

/// The pantry, the thali and the shopping list. One object, because each is
/// worked out from the others.
class Kitchen extends ChangeNotifier {
  Kitchen(this._store, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  static const maxBowls = 5;

  final KitchenStore _store;
  final DateTime Function() _clock;
  StreamSubscription<KitchenData>? _remote;
  KitchenData _data = const KitchenData();
  KitchenData get data => _data;
  bool _loaded = false;
  bool get loaded => _loaded;
  DateTime get now => _clock();

  Future<void> load() async {
    _data = await _store.load() ?? const KitchenData();
    // A dish can disappear between versions.
    _data = _data.copyWith(menu: [..._data.menu.where(dishById.containsKey)]);
    _loaded = true;
    _remote = _store.remote.listen((fresh) {
      // The meal on this stove stays as it is.
      _data = fresh.copyWith(
        session: _data.session,
        menu: _data.session == null ? null : _data.menu,
        people: _data.session == null ? null : _data.people,
        burners: _data.session == null ? null : _data.burners,
      );
      _forget();
      notifyListeners();
    });
    notifyListeners();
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
  }

  /// Saves again, for example right after signing in.
  void push() => unawaited(_store.save(_data));

  // ---- The thali ----------------------------------------------------------

  List<Dish> get chosen => [for (final id in _data.menu) dishById[id]!];
  bool has(String dish) => _data.menu.contains(dish);

  bool get bowlsFull => chosen.where((d) => d.vessel == Vessel.katori).length >= maxBowls;

  AddResult toggle(String dish) {
    if (has(dish)) {
      _set(_data.copyWith(menu: [..._data.menu.where((d) => d != dish)]));
      return AddResult.removed;
    }
    if (dishById[dish]!.vessel == Vessel.katori && bowlsFull) return AddResult.full;
    _set(_data.copyWith(menu: [..._data.menu, dish]));
    return AddResult.added;
  }

  void setMenu(List<String> dishes) => _set(_data.copyWith(menu: dishes));
  void clearThali() => setMenu(const []);

  int get people => _data.people;
  set people(int n) => _set(_data.copyWith(people: n.clamp(1, 8)));

  int get burners => _data.burners;
  set burners(int n) => _set(_data.copyWith(burners: n.clamp(1, 4)));

  bool get speaks => _data.speaks;
  set speaks(bool on) => _set(_data.copyWith(speaks: on));

  Menu? _menu;
  Menu get menu => _menu ??= menuFor(_data.menu);
  Menu menuFor(List<String> ids) => Menu(
    dishes: [for (final id in ids) dishById[id]!],
    people: _data.people,
    ingredients: ingredients,
  );

  Plan? _plan;

  /// The plan for what is on the thali, from its first step at 0.
  Plan get plan => _plan ??= const Planner().plan(menu.steps, burners: _data.burners);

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

  /// When dinner is: the time you asked for, or as soon as it can be.
  DateTime get serveAt {
    final w = _serveAt;
    final e = earliest;
    return w != null && w.isAfter(e) ? w : e;
  }

  /// True when the time you asked for is closer than the cooking takes.
  bool get tooSoon => _serveAt != null && _data.menu.isNotEmpty && _serveAt!.isBefore(earliest.subtract(const Duration(minutes: 1)));

  DateTime get startBy => serveAt.subtract(Duration(seconds: plan.length));

  // ---- The pantry ---------------------------------------------------------

  List<PantryItem> get pantry => _data.pantry;
  PantryItem? inPantry(String id) => _data.pantry.where((p) => p.ingredient == id).firstOrNull;

  /// What has to be used soon, soonest first.
  List<PantryItem> get useSoon => [
    for (final p in _data.pantry)
      if ((p.daysLeft(now) ?? 99) <= 3) p,
  ]..sort((a, b) => a.daysLeft(now)!.compareTo(b.daysLeft(now)!));

  bool get hasSample => _data.pantry.any((p) => p.sample);

  void put(String id, {double? amount, DateTime? bestBefore}) {
    final i = ingredients[id]!;
    final item = PantryItem(
      ingredient: id,
      amount: i.basic ? null : amount ?? inPantry(id)?.amount ?? usualAmount(i),
      bestBefore: bestBefore ?? (i.shelfDays == null ? null : now.add(Duration(days: i.shelfDays!))),
    );
    _set(_data.copyWith(pantry: [item, ..._data.pantry.where((p) => p.ingredient != id)]));
  }

  void putAll(Iterable<String> ids) {
    for (final id in ids) {
      if (inPantry(id) == null) put(id);
    }
  }

  void takeOut(String id) => _set(_data.copyWith(pantry: [..._data.pantry.where((p) => p.ingredient != id)]));

  void restore(PantryItem item) =>
      _set(_data.copyWith(pantry: [item, ..._data.pantry.where((p) => p.ingredient != item.ingredient)]));

  /// A sensible amount to start from: enough for one dish for four.
  static double usualAmount(Ingredient i) {
    var most = 0.0;
    for (final d in dishes) {
      for (final n in d.needs) {
        if (n.ingredient == i.id) most = math.max(most, n.amount);
      }
    }
    final bought = switch (i.unit) {
      'g' || 'ml' => most >= 150 ? most * 2 : most,
      _ => math.max(most * 2, 2.0),
    };
    return tidyAmount(bought, i.unit);
  }

  static const basics = ['salt', 'oil', 'ghee', 'turmeric', 'chilli_powder', 'cumin', 'coriander_powder', 'garam_masala', 'amchur', 'dry_chilli'];

  /// Fills the pantry with an example. Every item is marked as a sample.
  void trySample() {
    const fresh = {
      'spinach': 1, 'paneer': 2, 'curd': 2, 'coriander': 1, 'tomato': 4, 'cucumber': 3,
      'onion': 14, 'potato': 12, 'garlic': 20, 'ginger': 12, 'green_chilli': 6, 'cauliflower': 3,
    };
    const dry = ['toor_dal', 'rice', 'atta', 'cream'];
    _set(_data.copyWith(pantry: [
      for (final e in fresh.entries)
        PantryItem(ingredient: e.key, amount: usualAmount(ingredients[e.key]!), bestBefore: now.add(Duration(days: e.value)), sample: true),
      for (final id in dry)
        PantryItem(
          ingredient: id,
          amount: usualAmount(ingredients[id]!),
          bestBefore: id == 'cream' ? now.add(const Duration(days: 4)) : null,
          sample: true,
        ),
      for (final id in basics) PantryItem(ingredient: id, sample: true),
      ..._data.pantry.where((p) => !p.sample && !fresh.containsKey(p.ingredient) && !dry.contains(p.ingredient) && !basics.contains(p.ingredient)),
    ]));
  }

  void clearSample() => _set(_data.copyWith(pantry: [..._data.pantry.where((p) => !p.sample)]));

  /// Takes the cooked meal out of the pantry.
  void useUp(Menu cooked) {
    final used = cooked.totals;
    _set(_data.copyWith(
      pantry: [
        for (final p in _data.pantry)
          if (p.amount == null || !used.containsKey(p.ingredient))
            p
          else if (p.amount! - used[p.ingredient]! > .01)
            p.withAmount(p.amount! - used[p.ingredient]!),
      ],
      ticked: {},
    ));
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
      } else if (have != null && (have.amount ?? 0) >= e.value - .01) {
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

  /// Dishes in the order that makes sense tonight: what you can cook, with the
  /// things that will not keep first, then by how little is missing.
  List<(Dish, List<Missing>)> get tonight {
    final soon = {for (final p in useSoon) p.ingredient};
    final list = [for (final d in dishes) (d, missingFor([d.id]))];
    int rank((Dish, List<Missing>) e) =>
        e.$2.length * 10 - e.$1.needs.where((n) => soon.contains(n.ingredient)).length;
    final order = {for (final (i, d) in dishes.indexed) d.id: i};
    list.sort((a, b) {
      final c = rank(a).compareTo(rank(b));
      return c != 0 ? c : order[a.$1.id]!.compareTo(order[b.$1.id]!);
    });
    return list;
  }

  bool isTicked(String ingredient) => _data.ticked.contains(ingredient);

  void tick(String ingredient) {
    final t = {..._data.ticked};
    t.contains(ingredient) ? t.remove(ingredient) : t.add(ingredient);
    _set(_data.copyWith(ticked: t));
  }

  /// Moves everything in the basket into the pantry.
  int unpack() {
    final bought = [for (final m in shopping) if (_data.ticked.contains(m.ingredient.id)) m];
    for (final m in bought) {
      final have = inPantry(m.ingredient.id)?.amount ?? 0;
      put(m.ingredient.id, amount: m.ingredient.basic ? null : have + m.amount);
    }
    final notes = _data.notes.where((n) => n.done).length;
    _set(_data.copyWith(ticked: {}, notes: [..._data.notes.where((n) => !n.done)]));
    return bought.length + notes;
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
