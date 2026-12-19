import 'package:alfredo/data/dishes.dart';
import 'package:alfredo/data/ingredients.dart';
import 'package:alfredo/data/swaps.dart';
import 'package:alfredo/engine/dish.dart';
import 'package:alfredo/engine/menu.dart';
import 'package:alfredo/engine/suggest.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final s = Suggester(library: dishes, ingredients: ingredients, contents: contentsOf);
  List<Meal> ask(Taste t, {Stock stock = const Stock(), int hour = 19, int day = 100}) => s.meals(t, stock: stock, people: 2, hour: hour, day: day);

  test('the library is big and comes from everywhere', () {
    expect(dishes.length, greaterThanOrEqualTo(60));
    for (final c in Cuisine.values) {
      expect(dishes.where((d) => d.cuisine == c).length, greaterThanOrEqualTo(4), reason: c.title);
    }
    expect(dishes.where((d) => Diet.vegetarian.allows(contentsOf(d))).length, greaterThan(30));
    expect(dishes.where((d) => Diet.vegan.allows(contentsOf(d))).length, greaterThan(10));
  });

  group('how hungry you are', () {
    test('changes the number of dishes', () {
      int most(Hunger h) => ask(Taste(hunger: h)).map((m) => m.dishes.length).reduce((a, b) => a > b ? a : b);
      expect(most(Hunger.nibble), 1);
      expect(most(Hunger.peckish), 1);
      expect(most(Hunger.hungry), 2);
      expect(most(Hunger.starving), greaterThanOrEqualTo(3));
    });

    test('changes how much goes in the pan', () {
      double rice(Hunger h) => Menu(dishes: [dishById['rice']!], people: 2, ingredients: ingredients, portion: h.portion).totals['rice']!;
      expect(rice(Hunger.nibble), lessThan(rice(Hunger.hungry) * .7));
      expect(rice(Hunger.starving), greaterThan(rice(Hunger.hungry) * 1.25));
    });
  });

  test('diet and allergies are never bent, whatever else is asked', () {
    for (final diet in Diet.values) {
      for (final avoid in [<Holds>{}, {Holds.gluten}, {Holds.dairy, Holds.egg}, {Holds.nuts, Holds.peanut, Holds.sesame, Holds.soy}]) {
        for (final hunger in Hunger.values) {
          for (final moods in [<Mood>{}, {Mood.cheesy}, {Mood.sweet, Mood.smoky}]) {
            final t = Taste(diet: diet, avoid: avoid, hunger: hunger, moods: moods);
            for (final m in ask(t)) {
              for (final d in m.dishes) {
                expect(t.allows(contentsOf(d)), isTrue, reason: '${d.name} for ${diet.title} without $avoid');
              }
            }
          }
        }
      }
    }
  });

  test('a meal is ready within the time you have', () {
    for (final limit in [15, 30, 45, 60]) {
      final found = ask(Taste(minutes: limit, hunger: Hunger.starving));
      expect(found, isNotEmpty, reason: 'something takes $limit minutes');
      for (final m in found) {
        expect(s.minutesFor(m.dishes, people: 2, burners: 3, portion: Hunger.starving.portion), lessThanOrEqualTo(limit + 4), reason: m.key);
      }
    }
  });

  test('cuisine and mood do what they say', () {
    expect(ask(const Taste(cuisines: {Cuisine.mexican})).every((m) => m.main.cuisine == Cuisine.mexican), isTrue);
    expect(ask(const Taste(moods: {Mood.soupy})).every((m) => m.main.moods.contains(Mood.soupy)), isTrue);
  });

  test('a wish finds it by name, by ingredient and by cuisine', () {
    expect(ask(const Taste(wish: 'ramen')).first.main.name.toLowerCase(), contains('ramen'));
    expect(ask(const Taste(wish: 'something with prawns')).first.main.needs.any((n) => n.ingredient == 'prawns'), isTrue);
    final korean = dishes.where((d) => d.cuisine == Cuisine.korean).toSet();
    expect(s.search(text: 'korean').take(korean.length).toSet(), korean);
    expect(s.search(text: 'mushrooms'), isNotEmpty);
    expect(s.search(text: 'zzzz'), isEmpty);
  });

  test('flicking through is a tour', () {
    final m = ask(const Taste());
    expect(m.length, greaterThanOrEqualTo(8));
    expect({for (final x in m) x.main.cuisine}.length, greaterThanOrEqualTo(5));
    expect({for (final x in m) x.on}.length, greaterThanOrEqualTo(5));
    var again = 0;
    for (var i = 1; i < m.length; i++) {
      if (m[i].main.cuisine == m[i - 1].main.cuisine) again++;
    }
    expect(again, lessThanOrEqualTo(1));
  });

  test('the same plates all day, others tomorrow', () {
    String keys(int day) => ask(const Taste(), day: day).map((m) => m.key).join(' ');
    expect(keys(3), keys(3));
    expect(keys(3), isNot(keys(4)));
  });

  test('what will not keep comes first', () {
    final stock = Stock(amounts: {'spinach': 500, 'paneer': 400, 'onion': 5, 'tomato': 6, 'garlic': 12, 'ginger': 60}, soon: {'spinach'});
    final first = ask(const Taste(), stock: stock).take(3);
    expect(first.any((m) => m.dishes.any((d) => d.needs.any((n) => n.ingredient == 'spinach'))), isTrue);
  });

  test('breakfast in the morning', () {
    expect(ask(const Taste(), hour: 8).first.main.course, Course.breakfast);
    expect(ask(const Taste(), hour: 19).take(3).every((m) => m.main.course == Course.main), isTrue);
  });

  test('company is never a second dinner, or rice with rice', () {
    for (final d in dishes) {
      final m = s.round(d, const Taste(hunger: Hunger.starving), people: 4);
      final starch = m.dishes.where((x) => x.course == Course.rice || x.course == Course.bread);
      expect(starch.length, lessThanOrEqualTo(1), reason: m.key);
      expect(m.dishes.toSet().length, m.dishes.length, reason: m.key);
    }
  });

  test('nobody gets soup with their soup', () {
    for (final d in dishes.where((d) => d.look.base == Base.soup || d.look.base == Base.noodleSoup)) {
      final beside = s.round(d, const Taste(hunger: Hunger.starving), people: 4).dishes.skip(1);
      expect(beside.any((x) => x.look.base == Base.soup || x.look.base == Base.noodleSoup), isFalse, reason: d.name);
    }
  });

  group('swaps', () {
    test('only between things Alfredo knows, in amounts that make sense', () {
      for (final e in allSwaps.entries) {
        final from = ingredients[e.key];
        expect(from, isNotNull, reason: e.key);
        for (final x in e.value) {
          final to = ingredients[x.to];
          expect(to, isNotNull, reason: '${e.key} to ${x.to}');
          expect(x.to, isNot(e.key));
          expect(x.ratio, greaterThan(0));
          if (from!.unit == to!.unit) expect(x.ratio, inInclusiveRange(.1, 7), reason: '${e.key} to ${x.to}');
        }
      }
    });

    test('never bring in what somebody cannot eat', () {
      const vegan = Taste(diet: Diet.vegan);
      for (final from in allSwaps.keys) {
        for (final x in swapsFor(from, have: (_) => true, allows: vegan.allows)) {
          expect(vegan.allows(ingredients[x.to]!.contains), isTrue, reason: '$from to ${x.to}');
        }
      }
    });

    test('leave a recipe that can still be read out', () {
      for (final d in dishes) {
        for (final n in d.needs) {
          for (final x in allSwaps[n.ingredient] ?? const <Swap>[]) {
            if (d.needs.any((o) => o.ingredient == x.to)) continue;
            final other = d.swapped(n.ingredient, x.to, x.ratio);
            final menu = Menu(dishes: [other], people: 4, ingredients: ingredients);
            for (final step in menu.steps) {
              expect(menu.instruction(step), isNot(contains('{')), reason: '${d.id}: ${n.ingredient} to ${x.to}');
            }
          }
        }
      }
    });
  });

  test('a dish keeps its proper words in the middle of a sentence', () {
    expect(inLine('Greek salad'), 'Greek salad');
    expect(inLine('Sunday roast chicken'), 'Sunday roast chicken');
    expect(inLine('Miso soup'), 'miso soup');
  });
}
