import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:alfredo/data/dishes.dart';
import 'package:alfredo/data/ingredients.dart';
import 'package:alfredo/data/recipe_check.dart';
import 'package:alfredo/engine/dish.dart';
import 'package:alfredo/engine/menu.dart';
import 'package:alfredo/engine/planner.dart';
import 'package:flutter_test/flutter_test.dart';

import 'planner_test.dart' show expectFeasible;

Map<String, Object?> recorded() => (jsonDecode(File('test/recorded/ramen.json').readAsStringSync()) as Map).cast();

Map<String, Object?> small({List<Object?>? ingredients, List<Object?>? steps, Map<String, Object?> more = const {}}) => {
  'name': 'Test dish',
  'cuisine': 'italian',
  'ingredients': ingredients ??
      [
        {'name': 'Spaghetti', 'amount': 400, 'unit': 'g'},
        {'name': 'Tomatoes', 'amount': 4, 'unit': 'piece'},
      ],
  'steps': steps ??
      [
        {'id': 'a', 'title': 'Chop', 'say': 'Chop {Tomatoes}.', 'minutes': 5, 'hands': true, 'heat': 'none', 'after': [], 'waits': -1},
        {'id': 'b', 'title': 'Cook', 'say': 'Cook {Spaghetti}.', 'minutes': 10, 'hands': true, 'heat': 'burner', 'after': ['a'], 'waits': 5},
      ],
  ...more,
};

Good good(Object? json, {Limits limits = const Limits()}) {
  final v = checkRecipe(json is String ? json : jsonEncode(json), limits: limits);
  expect(v, isA<Good>(), reason: v is Refused ? v.why : '');
  sound((v as Good).dish, v.learned);
  return v;
}

String refused(Object? json, {Limits limits = const Limits()}) {
  final v = checkRecipe(json is String ? json : jsonEncode(json), limits: limits);
  expect(v, isA<Refused>());
  return (v as Refused).why;
}

/// Everything the planner and cook mode rely on.
void sound(Dish d, List<Ingredient> learned) {
  final all = {...ingredients, for (final i in learned) i.id: i};
  final seen = <String>{};
  final by = {for (final s in d.steps) s.id: s};
  expect(by.length, d.steps.length);
  for (final s in d.steps) {
    expect(seen.containsAll(s.after), isTrue, reason: s.id);
    expect(s.title, isNotEmpty);
    expect(s.minutes, inInclusiveRange(.5, 300));
    if (!s.hands && (s.burner || s.oven != null) && s.id != ovenHot) {
      expect(
        s.after.any((a) => by[a]!.holds == 0 && (s.oven != null ? by[a]!.oven != null : by[a]!.burner && by[a]!.pan == s.pan)),
        isTrue,
        reason: '${s.id} starts by itself',
      );
    }
    seen.add(s.id);
  }
  expect(d.last.holds, isNotNull);
  for (final people in [1, 2, 4, 8]) {
    final m = Menu(dishes: [d], people: people, ingredients: all);
    for (final s in m.steps) {
      final text = m.instruction(s);
      expect(text, isNot(matches(RegExp('[{}<>*\u2014]'))));
    }
    for (final burners in [1, 2, 4]) {
      expectFeasible(const Planner(tries: 4).plan(m.steps, burners: burners), m.steps, burners);
    }
  }
}

void main() {
  test('a recorded answer becomes a dish the planner can cook', () {
    final r = good(recorded());
    // Written like every other dish, whatever the model did.
    expect(r.dish.name, 'Shoyu chicken ramen');
    expect(r.dish.ware, Ware.ramenBowl);
    expect(r.dish.look.base, Base.noodleSoup);
    expect(r.dish.needs.map((n) => n.ingredient), containsAll(['chicken', 'noodles', 'egg', 'spinach', 'scallion']));
    final text = r.dish.steps.map((s) => s.say).join(' ');
    // The model said 65 degrees for chicken.
    expect(text, isNot(contains('65°C')));
    expect(text, contains('74°C'));
    // It had a pot of water boil by itself before anyone put it on.
    expect(r.dish.steps.map((s) => s.id), contains('water_on'));
    final m = Menu(dishes: [r.dish], people: 8, ingredients: {...ingredients, for (final i in r.learned) i.id: i});
    expect(m.instruction(m.steps.firstWhere((s) => s.id == 'noodles')), contains('800 g wheat noodles'));
  });

  test('survives being saved and loaded', () {
    final d = good(recorded()).dish;
    final again = Dish.fromJson((jsonDecode(jsonEncode(d.toJson())) as Map).cast());
    expect(jsonEncode(again.toJson()), jsonEncode(d.toJson()));
    expect(contentsOf(again), contains(Holds.egg));
  });

  test('reads an answer wrapped in chat and code fences', () {
    good('Sure! Here you go:\n```json\n{"recipe": ${jsonEncode(recorded())}}\n```\nEnjoy!');
  });

  test('refuses what is not a recipe', () {
    for (final s in ['', 'I cannot help with that.', '{"name": "x"', '[1,2]', '{}', 'null', '{"steps": 4}', '{"name":"Soup","ingredients":[],"steps":[]}', '{' * 5000]) {
      expect(refused(s), isNotEmpty);
    }
  });

  group('repairs', () {
    test('steps that wait for each other', () {
      final r = good(small(steps: [
        {'id': 'a', 'title': 'Chop', 'say': 'Chop.', 'minutes': 5, 'hands': true, 'heat': 'none', 'after': ['c']},
        {'id': 'b', 'title': 'Fry', 'say': 'Fry.', 'minutes': 5, 'hands': true, 'heat': 'burner', 'after': ['a', 'b', 'nowhere']},
        {'id': 'c', 'title': 'Serve', 'say': 'Serve.', 'minutes': 1, 'hands': true, 'heat': 'none', 'after': ['b']},
      ]));
      expect(r.fixed.join(), contains('waiting for each other'));
      expect(r.dish.last.id, isNot('a'));
    });

    test('two steps with one name, and times that cannot be', () {
      final r = good(small(steps: [
        {'id': 'x', 'title': 'Chop', 'say': 'Chop.', 'minutes': -4, 'hands': true, 'heat': 'none', 'after': []},
        {'id': 'x', 'title': 'Simmer', 'say': 'Simmer.', 'minutes': 99999, 'hands': false, 'heat': 'burner', 'after': ['x']},
        {'id': 'y', 'title': 'Serve', 'say': 'Serve.', 'minutes': 'a while', 'hands': true, 'heat': 'none', 'after': ['x']},
      ]));
      expect(r.dish.steps.every((s) => s.minutes > 0 && s.minutes <= 300), isTrue);
    });

    test('an oven in Fahrenheit, two heats and a preheat step of its own', () {
      final r = good(small(steps: [
        {'id': 'pre', 'title': 'Preheat the oven', 'say': 'Preheat.', 'minutes': 10, 'hands': true, 'heat': 'oven', 'celsius': 400, 'after': []},
        {'id': 'mix', 'title': 'Mix', 'say': 'Mix.', 'minutes': 5, 'hands': true, 'heat': 'none', 'after': []},
        {'id': 'bake', 'title': 'Bake', 'say': 'Bake.', 'minutes': 40, 'hands': false, 'heat': 'oven', 'celsius': 400, 'after': ['pre', 'mix']},
        {'id': 'brown', 'title': 'Brown the top', 'say': 'Brown.', 'minutes': 5, 'hands': false, 'heat': 'oven', 'celsius': 240, 'after': ['bake']},
      ]));
      expect({for (final s in r.dish.steps) ?s.oven}, {200});
      expect(r.dish.steps.where((s) => s.title.contains('oven on')).length, 1);
      expect(r.dish.steps.first.id, ovenOn);
    });

    test('a soak of twelve hours moves to the day before', () {
      final r = good(small(steps: [
        {'id': 'w', 'title': 'Cover the beans with water', 'say': 'Cover.', 'minutes': 2, 'hands': true, 'heat': 'none', 'after': []},
        {'id': 's', 'title': 'Beans soak', 'say': 'Soak.', 'minutes': 720, 'hands': false, 'heat': 'none', 'after': ['w']},
        {'id': 'c', 'title': 'Cook', 'say': 'Cook.', 'minutes': 10, 'hands': true, 'heat': 'burner', 'after': ['s']},
        {'id': 'e', 'title': 'Serve', 'say': 'Serve.', 'minutes': 1, 'hands': true, 'heat': 'none', 'after': ['c']},
      ]));
      expect(r.dish.ahead, contains('12 hours'));
      expect(r.dish.steps.length, 2);
    });

    test('amounts for two people, odd units, whole sentences and unknown names', () {
      final r = good(small(more: {'serves': 2}, ingredients: [
        {'name': 'Spaghetti', 'amount': 0.2, 'unit': 'kg'},
        {'name': 'fresh tomatoes, chopped', 'amount': '2', 'unit': ''},
        '3 tbsp olive oil',
        {'name': 'Dragon fruit', 'amount': '1 1/2', 'unit': 'cups'},
        {'name': 'Salt', 'amount': 900, 'unit': 'tsp'},
        {'name': 'Cold water', 'amount': 1, 'unit': 'l'},
      ]));
      final by = {for (final n in r.dish.needs) n.ingredient: n.amount};
      expect(by['spaghetti'], 400);
      expect(by['tomato'], 4);
      expect(by['olive_oil'], 6);
      expect(by['salt'], 3);
      expect(by.keys, contains('own_dragon_fruit'));
      expect(by.keys.any((k) => k.contains('water')), isFalse);
    });

    test('amounts in the words grow with the number of people', () {
      final r = good(small(steps: [
        {'id': 'a', 'title': 'Boil', 'say': 'Cook 400 g of spaghetti until it bends.', 'minutes': 10, 'hands': true, 'heat': 'burner', 'after': []},
        {'id': 'b', 'title': 'Toss', 'say': 'Toss with {Tomatoes} and {basil}.', 'minutes': 2, 'hands': true, 'heat': 'none', 'after': ['a']},
      ]));
      final m = Menu(dishes: [r.dish], people: 8, ingredients: ingredients);
      expect(m.instruction(m.steps.first), contains('800 g spaghetti'));
      expect(m.instruction(m.steps.last), 'Toss with 8 tomatoes and basil.');
    });

    test('markup, links, emoji and long dashes never reach the screen', () {
      final r = good(small(more: {'name': '<b>**Best**</b> pasta 🍝 https://x.example'}, steps: [
        {'id': 'a', 'title': '1. Chop it', 'say': '<script>alert(1)</script>Chop \u2014 finely 🔪.', 'minutes': 5, 'hands': true, 'heat': 'none', 'after': []},
        {'id': 'b', 'title': 'Cook', 'say': 'Cook it {now.', 'minutes': 5, 'hands': true, 'heat': 'burner', 'after': ['a']},
      ]));
      expect(r.dish.name, 'Best pasta');
      expect(r.dish.steps.first.title, 'Chop it');
    });
  });

  group('safety', () {
    final chicken = [
      {'name': 'Chicken breast', 'amount': 600, 'unit': 'g'},
      {'name': 'Lemon', 'amount': 1, 'unit': 'piece'},
    ];

    test('raw chicken is refused, and so is chicken cooked for two minutes', () {
      expect(refused(small(ingredients: chicken, steps: [
        {'id': 'a', 'title': 'Slice', 'say': 'Slice.', 'minutes': 5, 'hands': true, 'heat': 'none', 'after': []},
        {'id': 'b', 'title': 'Serve', 'say': 'Serve.', 'minutes': 5, 'hands': true, 'heat': 'none', 'after': ['a']},
      ])), contains('raw chicken'));
      expect(refused(small(ingredients: chicken, steps: [
        {'id': 'a', 'title': 'Slice', 'say': 'Slice.', 'minutes': 5, 'hands': true, 'heat': 'none', 'after': []},
        {'id': 'b', 'title': 'Fry', 'say': 'Fry.', 'minutes': 2, 'hands': true, 'heat': 'burner', 'after': ['a']},
      ])), contains('long enough'));
    });

    test('a safe temperature is added, a low one raised, washing chicken taken out', () {
      final r = good(small(ingredients: chicken, steps: [
        {'id': 'a', 'title': 'Prepare', 'say': 'Rinse the chicken. Slice it.', 'minutes': 5, 'hands': true, 'heat': 'none', 'after': []},
        {'id': 'b', 'title': 'Fry', 'say': 'Fry until it is 140 °F inside.', 'minutes': 12, 'hands': true, 'heat': 'burner', 'after': ['a']},
      ]));
      final text = r.dish.steps.map((s) => s.say).join(' ');
      expect(text, isNot(contains('Rinse the chicken')));
      expect(text, contains('74°C'));
      expect(text, isNot(contains('140')));
      expect(text, contains('Wash your hands'));
    });

    test('allergens are found even when the model forgets them', () {
      final r = good(small(ingredients: [
        {'name': 'Rice flour', 'amount': 200, 'unit': 'g'},
        {'name': 'Almond milk', 'amount': 300, 'unit': 'ml'},
        {'name': 'Walnut pesto', 'amount': 3, 'unit': 'tbsp'},
        {'name': 'Halloumi', 'amount': 200, 'unit': 'g'},
      ], more: {'contains': []}));
      expect(contentsOf(r.dish), containsAll([Holds.nuts, Holds.dairy]));
      expect(contentsOf(r.dish), isNot(contains(Holds.gluten)));
    });

    test('diet and allergies are a hard no', () {
      expect(refused(recorded(), limits: const Limits(diet: Diet.vegetarian)), contains('not vegetarian'));
      expect(refused(recorded(), limits: const Limits(avoid: {Holds.egg})), contains('no egg'));
      good(small(), limits: const Limits(diet: Diet.vegan));
    });
  });

  test('two thousand broken recipes never break the planner', () {
    final random = Random(11);
    T one<T>(List<T> l) => l[random.nextInt(l.length)];
    Object? junk() => one<Object?>([null, -1, 0, 3, 7.5, 1e9, double.maxFinite, 'ten', '', true, [], {}, '\u2014', 'oven', ['a', 4, null]]);
    var ok = 0;
    for (var n = 0; n < 2000; n++) {
      final r = recorded();
      final steps = [for (final s in r['steps']! as List) {...(s as Map).cast<String, Object?>()}];
      final things = [for (final s in r['ingredients']! as List) {...(s as Map).cast<String, Object?>()}];
      for (var k = 0; k < 1 + random.nextInt(8); k++) {
        switch (random.nextInt(8)) {
          case 0:
            one(steps)[one(['minutes', 'hands', 'heat', 'pan', 'after', 'waits', 'id', 'title', 'say', 'celsius'])] = junk();
          case 1:
            one(steps)['after'] = [for (var i = 0; i < random.nextInt(4); i++) one(steps)['id']];
          case 2:
            if (steps.length > 2) steps.removeAt(random.nextInt(steps.length));
          case 3:
            steps.shuffle(random);
          case 4:
            one(steps)['heat'] = one(['oven', 'burner', 'none']);
            one(steps)['hands'] = random.nextBool();
          case 5:
            one(things)[one(['name', 'amount', 'unit'])] = junk();
          case 6:
            one(steps)['waits'] = one([0, 0, 1, -1, 500]);
          case 7:
            r[one(r.keys.where((k) => k != 'steps').toList())] = junk();
        }
      }
      if (r['steps'] is List) r['steps'] = steps;
      if (r['ingredients'] is List) r['ingredients'] = things;
      final String text;
      try {
        text = jsonEncode(r);
      } on JsonUnsupportedObjectError {
        continue;
      }
      switch (checkRecipe(text)) {
        case Good(:final dish, :final learned):
          ok++;
          sound(dish, learned);
        case Refused(:final why):
          expect(why, isNotEmpty);
          expect(why, isNot(contains('broken')), reason: text);
      }
    }
    printOnFailure('$ok usable');
    expect(ok, greaterThan(800));
  });
}
