/// Turns an appetite into meals. Pure Dart: the library, what is in the
/// kitchen and what the cook feels like go in, plates of food come out.
library;

import 'dart:math' as math;

import 'dish.dart';
import 'menu.dart';
import 'planner.dart';

/// How hungry everyone is. It sets how much food there is, not just a label.
enum Hunger {
  nibble('Just a bite', .6, 1),
  peckish('Peckish', .8, 1),
  hungry('Hungry', 1, 2),
  starving('Starving', 1.35, 4);

  const Hunger(this.title, this.portion, this.dishes);
  final String title;

  /// Size of everyone's plate, where 1 is an ordinary one.
  final double portion;

  /// The most dishes a suggested meal has.
  final int dishes;
}

/// What the cook wants, and may eat. Remembered as the default for next time.
class Taste {
  const Taste({
    this.hunger = Hunger.hungry,
    this.moods = const {},
    this.cuisines = const {},
    this.minutes,
    this.diet = Diet.anything,
    this.avoid = const {},
    this.wish = '',
  });

  final Hunger hunger;
  final Set<Mood> moods;
  final Set<Cuisine> cuisines;

  /// The longest it may take, or null when there is no hurry.
  final int? minutes;
  final Diet diet;
  final Set<Holds> avoid;

  /// In the cook's own words.
  final String wish;

  /// True when it says something about tonight, beyond diet and allergies.
  bool get asks => moods.isNotEmpty || cuisines.isNotEmpty || minutes != null || wish.trim().isNotEmpty;

  bool allows(Set<Holds> contents) => diet.allows(contents) && !contents.any(avoid.contains);

  Taste copyWith({Hunger? hunger, Set<Mood>? moods, Set<Cuisine>? cuisines, int? Function()? minutes, Diet? diet, Set<Holds>? avoid, String? wish}) => Taste(
    hunger: hunger ?? this.hunger,
    moods: moods ?? this.moods,
    cuisines: cuisines ?? this.cuisines,
    minutes: minutes == null ? this.minutes : minutes(),
    diet: diet ?? this.diet,
    avoid: avoid ?? this.avoid,
    wish: wish ?? this.wish,
  );

  Map<String, Object?> toJson() => {
    'hunger': hunger.name,
    'moods': [for (final m in moods) m.name],
    'cuisines': [for (final c in cuisines) c.name],
    'minutes': minutes,
    'diet': diet.name,
    'avoid': [for (final a in avoid) a.name],
    'wish': wish,
  };

  static Taste fromJson(Map<String, Object?> j) {
    Set<T> set<T extends Enum>(List<T> all, String key) => {for (final n in (j[key] as List?) ?? const []) ?all.asNameMap()[n]};
    return Taste(
      hunger: Hunger.values.asNameMap()[j['hunger']] ?? Hunger.hungry,
      moods: set(Mood.values, 'moods'),
      cuisines: set(Cuisine.values, 'cuisines'),
      minutes: (j['minutes'] as num?)?.toInt(),
      diet: Diet.values.asNameMap()[j['diet']] ?? Diet.anything,
      avoid: set(Holds.values, 'avoid'),
      wish: j['wish'] as String? ?? '',
    );
  }
}

/// A plate of food: one dish, or a few that belong together.
class Meal {
  const Meal(this.dishes, {this.ware});
  final List<Dish> dishes;

  /// What it is served on when the cook picked something else.
  final Ware? ware;

  Dish get main => dishes.first;
  Ware get on => ware ?? main.ware;
  String get key => dishes.map((d) => d.id).join('+');
}

/// What the library needs to know about a kitchen.
class Stock {
  const Stock({this.amounts = const {}, this.soon = const {}});

  /// Null for things you simply have, such as salt.
  final Map<String, double?> amounts;

  /// What will not keep.
  final Set<String> soon;

  bool get isEmpty => amounts.isEmpty;

  bool covers(Need n, Ingredient i, num eaters) {
    if (!amounts.containsKey(n.ingredient)) return false;
    final have = amounts[n.ingredient];
    return i.basic || have == null || have >= tidyAmount(scaleAmount(n, eaters), i.unit) - .01;
  }
}

class Suggester {
  Suggester({required this.library, required this.ingredients, required this.contents});

  final List<Dish> library;
  final Map<String, Ingredient> ingredients;
  final Set<Holds> Function(Dish) contents;

  final _minutes = <(String, int), int>{};

  /// Minutes a dish takes on its own.
  int minutes(Dish d, {int burners = 3}) => _minutes[(d.id, burners)] ??= minutesFor([d], people: 4, burners: burners);

  int minutesFor(List<Dish> dishes, {required int people, required int burners, double portion = 1}) =>
      (const Planner(tries: 12)
                  .plan(Menu(dishes: dishes, people: people, ingredients: ingredients, portion: portion).steps, burners: burners)
                  .length /
              60)
          .ceil();

  static const _wetOrDry = {Base.gravy, Base.stew, Base.stirFry, Base.beans, Base.scramble, Base.fish};

  /// What goes with it, best first. Ids, because an own dish has company too.
  static List<String> company(Dish d) {
    final needsRice = _wetOrDry.contains(d.look.base);
    // Nobody wants soup with their soup, or chips with their pancakes.
    final soup = d.look.base == Base.soup || d.look.base == Base.noodleSoup;
    if (d.course == Course.breakfast && const {Cuisine.american, Cuisine.european, Cuisine.italian}.contains(d.cuisine)) return const [];
    return switch (d.cuisine) {
      Cuisine.indian => d.course == Course.breakfast ? const ['raita'] : const ['rice', 'phulka', 'raita', 'kachumber', 'halwa', 'dal'],
      Cuisine.chinese => [if (needsRice) 'gohan', 'garlic_greens', 'smashed_cucumber', if (!soup) 'miso_soup'],
      Cuisine.japanese => [if (needsRice && d.id != 'oyakodon') 'gohan', if (!soup) 'miso_soup', 'smashed_cucumber', 'garlic_greens'],
      Cuisine.korean => [if (needsRice) 'gohan', 'smashed_cucumber', 'korean_cauliflower', 'garlic_greens'],
      Cuisine.thai => [if (needsRice) 'gohan', 'smashed_cucumber', 'mango_rice', 'garlic_greens'],
      Cuisine.italian => const ['caprese', 'garlic_greens', 'tiramisu'],
      Cuisine.mexican => const ['guacamole', 'corn_salad', 'quesadilla', 'cookies'],
      Cuisine.middleEastern => const ['hummus', 'tabbouleh', 'greek_salad', 'crumble'],
      Cuisine.american => const ['fries', 'corn_salad', 'cookies', 'caprese'],
      Cuisine.european => const ['greek_salad', 'fries', 'crumble', 'caprese'],
    };
  }

  static bool _alone(Dish d) => d.course == Course.main || d.course == Course.breakfast || d.course == Course.snack;

  /// Meals for this appetite, best first. Diet and allergies are never bent.
  /// Cuisine and time are kept as long as anything fits them.
  List<Meal> meals(Taste taste, {Stock stock = const Stock(), required int people, int burners = 3, int hour = 19, int day = 0, int most = 14}) {
    final fits = [for (final d in library) if (taste.allows(contents(d))) d];
    final words = [for (final w in taste.wish.toLowerCase().split(RegExp('[^a-z]+'))) if (w.length > 2 && !_filler.contains(w)) w];

    var pool = [
      for (final d in fits)
        if (_alone(d) || taste.hunger == Hunger.nibble || taste.moods.contains(Mood.sweet) && d.course == Course.dessert || words.isNotEmpty && matches(d, words) > 0) d,
    ];
    if (taste.cuisines.isNotEmpty) pool = [for (final d in pool) if (taste.cuisines.contains(d.cuisine)) d];
    if (taste.minutes case final limit?) pool = [for (final d in pool) if (minutes(d, burners: burners) <= limit) d];
    if (words.isNotEmpty) {
      final hits = [for (final d in pool) if (matches(d, words) > 0) d];
      if (hits.isNotEmpty) pool = hits;
    }
    if (taste.moods.isNotEmpty) {
      final hits = [for (final d in pool) if (d.moods.any(taste.moods.contains)) d];
      if (hits.isNotEmpty) pool = hits;
    }

    // The same order all day, another one tomorrow.
    final random = math.Random(day * 7919 + 13);
    final luck = {for (final d in pool) d: random.nextDouble()};
    final morning = hour >= 4 && hour < 11;
    double score(Dish d) {
      var s = luck[d]! * 2;
      s += 3.0 * d.moods.where(taste.moods.contains).length;
      s += 6.0 * matches(d, words);
      s += onHand(d, stock) * (stock.isEmpty ? 0 : 7);
      s += 1.5 * math.min(3, d.needs.where((n) => stock.soon.contains(n.ingredient)).length);
      if (d.own) s += 2;
      if (!taste.asks && morning == (d.course == Course.breakfast)) s += 4;
      s += switch ((taste.hunger, d.course)) {
        (Hunger.nibble, Course.snack || Course.side || Course.salad) => 4,
        (Hunger.nibble, Course.main) => -3,
        (Hunger.peckish, Course.snack) => 1,
        (Hunger.hungry || Hunger.starving, Course.snack) => -4,
        (Hunger.starving, Course.main) => 2,
        _ => 0,
      };
      return s;
    }

    final ranked = [...pool]..sort((a, b) {
      final c = score(b).compareTo(score(a));
      return c != 0 ? c : a.id.compareTo(b.id);
    });

    // Flicking through should feel like a tour, so the next plate is from
    // somewhere else when it can be.
    final out = <Meal>[];
    final left = [...ranked];
    final been = <Cuisine, int>{};
    while (left.isNotEmpty && out.length < most) {
      final before = out.isEmpty ? null : out.last.main;
      final near = left.take(taste.asks ? 2 : 8);
      final fresh = [for (final d in near) if (before == null || d.cuisine != before.cuisine && d.ware != before.ware) d];
      // Of those, the one from where we have been least. Ties keep the order.
      final next = fresh.isEmpty ? left.first : fresh.reduce((a, b) => (been[b.cuisine] ?? 0) < (been[a.cuisine] ?? 0) ? b : a);
      been.update(next.cuisine, (n) => n + 1, ifAbsent: () => 1);
      left.remove(next);
      out.add(round(next, taste, stock: stock, people: people, burners: burners));
    }
    return out;
  }

  static const _filler = {'something', 'with', 'and', 'the', 'for', 'some', 'like', 'want', 'make', 'me', 'please', 'dish', 'food', 'dinner', 'lunch', 'recipe', 'from', 'that', 'have', 'tonight', 'feel', 'good'};

  /// How well words describe a dish: its name counts most, then what is in it.
  double matches(Dish d, List<String> words) {
    var s = 0.0;
    final name = d.name.toLowerCase();
    for (final w in words) {
      final stem = w.length > 4 && w.endsWith('s') ? w.substring(0, w.length - 1) : w;
      if (name.contains(stem)) {
        s += 2;
      } else if (d.cuisine.title.toLowerCase().contains(stem) || d.course.name == stem || d.moods.any((m) => m.name == stem)) {
        s += 1.5;
      } else if (d.needs.any((n) {
        final i = ingredients[n.ingredient];
        return i != null && (i.name.toLowerCase().contains(stem) || i.aliases.any((a) => a.split(' ').any((p) => p == stem || p == w)));
      })) {
        s += 1.2;
      } else if (d.served.toLowerCase().contains(stem)) {
        s += 1;
      }
    }
    return words.isEmpty ? 0 : s / words.length;
  }

  /// Share of a dish that is in the kitchen, spices counting for less.
  double onHand(Dish d, Stock stock, {num eaters = Dish.baseServings}) {
    var have = 0.0, all = 0.0;
    for (final n in d.needs) {
      final i = ingredients[n.ingredient]!;
      final weight = i.basic ? .25 : 1.0;
      all += weight;
      if (stock.covers(n, i, eaters)) have += weight;
    }
    return all == 0 ? 0 : have / all;
  }

  /// A dish and what goes with it, as many as the hunger asks for.
  Meal round(Dish main, Taste taste, {Stock stock = const Stock(), required int people, int burners = 3}) {
    final want = taste.hunger.dishes;
    if (want < 2 || !(main.course == Course.main || main.course == Course.breakfast)) return Meal([main]);
    final byId = {for (final d in library) d.id: d};
    final chosen = [main];
    for (final id in company(main)) {
      if (chosen.length >= want) break;
      final d = byId[id];
      if (d == null || chosen.contains(d) || !taste.allows(contents(d))) continue;
      // Hungry means one thing beside it, and that is not a second dinner.
      if (want == 2 && (d.course == Course.dessert || d.course == Course.main)) continue;
      // Rice or bread, not both.
      if ((d.course == Course.rice || d.course == Course.bread) && chosen.any((c) => c.course == Course.rice || c.course == Course.bread)) continue;
      if (taste.minutes case final limit?) {
        if (minutesFor([...chosen, d], people: people, burners: burners, portion: taste.hunger.portion) > limit) continue;
      }
      chosen.add(d);
    }
    return Meal(chosen);
  }

  /// Every dish that fits the words and filters, for the cookbook.
  List<Dish> search({String text = '', Set<Cuisine> cuisines = const {}, Diet diet = Diet.anything, Set<Holds> avoid = const {}, Course? course, int? minutes}) {
    final words = [for (final w in text.toLowerCase().split(RegExp('[^a-z]+'))) if (w.length > 1) w];
    final rows = [
      for (final d in library)
        if ((cuisines.isEmpty || cuisines.contains(d.cuisine)) &&
            diet.allows(contents(d)) &&
            !contents(d).any(avoid.contains) &&
            (course == null || d.course == course) &&
            (minutes == null || this.minutes(d) <= minutes))
          (d, matches(d, words)),
    ];
    if (words.isEmpty) return [for (final r in rows) r.$1];
    final hits = [for (final r in rows) if (r.$2 > 0) r]..sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final r in hits) r.$1];
  }
}
