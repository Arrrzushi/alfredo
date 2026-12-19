
import 'package:alfredo/data/dishes.dart';
import 'package:alfredo/data/dishes/indian.dart';
import 'package:alfredo/data/ingredients.dart';
import 'package:alfredo/engine/dish.dart';
import 'package:alfredo/engine/menu.dart';
import 'package:alfredo/engine/planner.dart';
import 'package:flutter_test/flutter_test.dart';

Menu menuOf(Iterable<String> ids, {int people = 4}) => Menu(
  dishes: [for (final id in ids) dishById[id]!],
  people: people,
  ingredients: ingredients,
);

/// The four rules no plan may ever break.
void expectFeasible(Plan plan, List<PlanStep> steps, int burners) {
  expect(plan.slots.length, steps.length);
  final hands = plan.slots.where((s) => s.step.hands).toList()
    ..sort((a, b) => a.start.compareTo(b.start));
  for (var i = 1; i < hands.length; i++) {
    expect(
      hands[i].start,
      greaterThanOrEqualTo(hands[i - 1].end),
      reason: '${hands[i - 1].step.key} and ${hands[i].step.key} both need hands',
    );
  }
  for (var b = 0; b < burners; b++) {
    final on = plan.slots.where((s) => s.burner == b).toList()
      ..sort((a, c) => a.start.compareTo(c.start));
    for (var i = 1; i < on.length; i++) {
      expect(
        on[i].start,
        greaterThanOrEqualTo(on[i - 1].end),
        reason: 'burner $b: ${on[i - 1].step.key} and ${on[i].step.key}',
      );
    }
  }
  final baked = plan.slots.where((s) => s.step.oven != null).toList();
  for (final s in baked) {
    final with_ = baked.where((o) => o != s && o.start < s.end && o.end > s.start);
    for (final o in with_) {
      expect(sameHeat(o.step.oven!, s.step.oven!), isTrue, reason: '${s.step.key} and ${o.step.key} need a different heat');
    }
    expect(with_.where((o) => o.start <= s.start && o.end > s.start).length, lessThan(ovenShelves), reason: s.step.key);
  }
  for (final s in plan.slots) {
    expect(s.step.burner, s.burner != null, reason: s.step.key);
    if (s.burner != null) expect(s.burner, inInclusiveRange(0, burners - 1));
    expect(s.end - s.start, greaterThanOrEqualTo(0));
    expect(s.end, lessThanOrEqualTo(plan.serveAt));
    for (final p in s.step.after) {
      expect(s.start, greaterThanOrEqualTo(plan.byKey[p]!.end), reason: '$p before ${s.step.key}');
    }
  }
}

Iterable<List<String>> subsets(int maxSize) sync* {
  final ids = [for (final d in indian.take(10)) d.id];
  for (var mask = 1; mask < 1 << ids.length; mask++) {
    final pick = [
      for (var i = 0; i < ids.length; i++)
        if (mask & (1 << i) != 0) ids[i],
    ];
    if (pick.length <= maxSize) yield pick;
  }
}

void main() {
  group('dish data', () {
    test('steps refer to steps that come before them, ingredients exist', () {
      for (final d in dishes) {
        final seen = <String>{};
        for (final s in d.steps) {
          expect(seen.containsAll(s.after), isTrue, reason: '${d.id}/${s.id}');
          seen.add(s.id);
        }
        expect(seen.length, d.steps.length);
        for (final n in d.needs) {
          expect(ingredients, contains(n.ingredient));
        }
        expect(d.last.holds, isNotNull, reason: '${d.id} must say how long it keeps');
      }
    });

    test('every step leads to the end of its dish', () {
      for (final d in dishes) {
        final used = {for (final s in d.steps) ...s.after};
        for (final s in d.steps) {
          if (s != d.last) expect(used, contains(s.id), reason: '${d.id}/${s.id}');
        }
      }
    });

    test('a pan only cooks by itself if hands put it on the heat', () {
      for (final d in dishes) {
        final by = {for (final s in d.steps) s.id: s};
        for (final s in d.steps.where((s) => s.burner && !s.hands)) {
          expect(
            s.after.any((a) => by[a]!.holds == 0 && by[a]!.pan == s.pan),
            isTrue,
            reason: '${d.id}/${s.id}',
          );
        }
      }
    });

    test('there are at least sixty, from ten kitchens, with something for everyone', () {
      expect(dishes.length, greaterThanOrEqualTo(60));
      expect({for (final d in dishes) d.id}.length, dishes.length);
      for (final c in Cuisine.values) {
        expect(dishes.where((d) => d.cuisine == c).length, greaterThanOrEqualTo(4), reason: c.title);
      }
      final vegetarian = dishes.where((d) => Diet.vegetarian.allows(contentsOf(d))).length;
      final vegan = dishes.where((d) => Diet.vegan.allows(contentsOf(d))).length;
      printOnFailure('$vegetarian vegetarian, $vegan vegan of ${dishes.length}');
      expect(vegetarian, greaterThanOrEqualTo(35));
      expect(vegan, greaterThanOrEqualTo(18));
    });

    test('meat, fish and oven steps are written safely', () {
      for (final d in dishes) {
        final inside = contentsOf(d);
        final text = d.steps.map((s) => '${s.title} ${s.say}').join(' ');
        if (inside.contains(Holds.poultry)) expect(text, contains('74°C'), reason: d.id);
        if (inside.contains(Holds.mince) && !text.contains('71°C')) expect(text, contains('no pink'), reason: d.id);
        if (d.needsOven) {
          expect({for (final s in d.steps) ?s.oven}.length, 1, reason: '${d.id} uses one oven temperature');
          for (final s in d.steps.where((s) => s.oven != null && !s.hands && s.id != ovenHot)) {
            final by = {for (final o in d.steps) o.id: o};
            expect(s.after.any((a) => by[a]!.oven != null && by[a]!.holds == 0), isTrue, reason: '${d.id}/${s.id}');
          }
        }
        expect(text, isNot(contains('\u2014')), reason: '${d.id} has a long dash');
      }
    });

    test('what the words mention is on the ingredient list', () {
      for (final d in dishes) {
        final have = {for (final n in d.needs) n.ingredient};
        for (final s in d.steps) {
          for (final m in RegExp(r'\{(\w+)(:n)?\}').allMatches(s.say)) {
            expect(have.contains(m[1]) || m[1] == 'oven' || m[1] == 'fan', isTrue, reason: '${d.id}/${s.id} {${m[1]}}');
          }
        }
      }
    });

    test('instructions fill in amounts for any number of people', () {
      for (final people in [1, 2, 3, 4, 6, 8]) {
        final menu = menuOf(dishById.keys, people: people);
        for (final s in menu.steps) {
          expect(menu.instruction(s), isNot(contains('{')));
        }
      }
      expect(menuOf(['dal']).instruction(menuOf(['dal']).steps.first), contains('200 g toor dal'));
      expect(menuOf(['dal'], people: 8).instruction(menuOf(['dal']).steps.first), contains('400 g toor dal'));
    });
  });

  group('amounts', () {
    test('spices grow slower than the pot', () {
      const spice = Need('cumin', 1, Scaling.gentle);
      const grain = Need('rice', 300);
      expect(scaleAmount(grain, 8), 600);
      expect(scaleAmount(spice, 8), closeTo(1.68, .01));
    });

    test('are rounded to kitchen measures', () {
      expect(formatAmount(tidyAmount(.3, 'tsp'), 'tsp'), '¼ tsp');
      expect(formatAmount(tidyAmount(1.4, 'tsp'), 'tsp'), '1½ tsp');
      expect(formatAmount(tidyAmount(1234, 'g'), 'g'), '1.2 kg');
      expect(formatAmount(tidyAmount(.2, ''), ''), '1');
    });

    test('the same ingredient in two dishes is added up once', () {
      expect(menuOf(['dal', 'palak']).totals['onion'], 2);
    });
  });

  group('planning', () {
    test('every dish in the library, alone and in pairs, works on one to four burners', () {
      const planner = Planner(tries: 6);
      final late = <String>[];
      for (final d in dishes) {
        for (final people in [1, 4, 8]) {
          final menu = menuOf([d.id], people: people);
          for (var burners = 1; burners <= 4; burners++) {
            final plan = planner.plan(menu.steps, burners: burners);
            expectFeasible(plan, menu.steps, burners);
            if (burners >= 2 && people == 4) {
              for (final w in plan.longWaits) {
                late.add('${w.step.key} ${w.waits ~/ 60}/${w.allowed ~/ 60}');
              }
            }
          }
        }
      }
      expect(late, isEmpty, reason: late.join('\n'));
      var n = 0;
      for (var i = 0; i < dishes.length; i++) {
        for (var j = i + 1; j < dishes.length; j++) {
          final burners = 1 + n++ % 4;
          final menu = menuOf([dishes[i].id, dishes[j].id], people: 1 + n % 8);
          expectFeasible(planner.plan(menu.steps, burners: burners), menu.steps, burners);
        }
      }
    });

    test('one oven: shared when the heat is close, taken in turns when it is not', () {
      final shared = menuOf(['lasagne', 'fries']);
      expect({for (final s in shared.steps) ?s.oven}, {210});
      expect(shared.steps.where((s) => s.id == ovenHot).length, 1);
      expect(shared.instruction(shared.steps.firstWhere((s) => s.id == ovenOn)), contains('210°C'));
      expectFeasible(const Planner().plan(shared.steps, burners: 2), shared.steps, 2);

      final turns = menuOf(['margherita', 'cookies']);
      final plan = const Planner().plan(turns.steps, burners: 2);
      expectFeasible(plan, turns.steps, 2);
      expect(plan.byKey['margherita/oven_on']!.start, greaterThanOrEqualTo(plan.byKey['cookies/bake']!.end));
    });

    test('every meal of up to five dishes is feasible on one to four burners', () {
      const planner = Planner(tries: 12);
      var planned = 0;
      for (final ids in subsets(5)) {
        // Sizes rotate so the suite covers them without planning everything thrice.
        final people = [2, 4, 8][planned % 3];
        final menu = menuOf(ids, people: people);
        for (var burners = 1; burners <= 4; burners++) {
          expectFeasible(planner.plan(menu.steps, burners: burners), menu.steps, burners);
        }
        planned++;
      }
      expect(planned, 637);
    });

    test('a steel plate dinner lands together', () {
      final menu = menuOf(['dal', 'rice', 'aloo_gobi', 'phulka', 'raita']);
      for (final burners in [2, 3, 4]) {
        final plan = const Planner().plan(menu.steps, burners: burners);
        printOnFailure('burners $burners spread ${plan.hotSpread / 60} length ${plan.length / 60}');
        expect(plan.longWaits, isEmpty);
        expect(plan.hotSpread, lessThanOrEqualTo(20 * 60));
      }
    });

    test('nothing hot waits longer than it stays hot, with three burners', () {
      const planner = Planner();
      final late = <String>[];
      for (final ids in subsets(4)) {
        final menu = menuOf(ids);
        final plan = planner.plan(menu.steps, burners: 3);
        for (final w in plan.longWaits) {
          late.add('${ids.join('+')}: ${w.step.key} ${w.waits ~/ 60}/${w.allowed ~/ 60}');
        }
      }
      expect(late, isEmpty, reason: late.join('\n'));
    });

    test('is much shorter than cooking one dish after another', () {
      final ids = ['dal', 'rice', 'aloo_gobi', 'phulka'];
      final together = const Planner().plan(menuOf(ids).steps, burners: 3).length;
      final oneByOne = ids
          .map((id) => const Planner().plan(menuOf([id]).steps, burners: 3).length)
          .reduce((a, b) => a + b);
      expect(together, lessThan(oneByOne * .65));
    });

    test('is the same every time', () {
      final steps = menuOf(['dal', 'rice', 'phulka']).steps;
      String sig(Plan p) => p.slots.map((s) => '${s.step.key}@${s.start}').join();
      expect(
        sig(const Planner().plan(steps, burners: 2)),
        sig(const Planner().plan(steps, burners: 2)),
      );
    });

    test('keeps a pan on one burner while it stays on the heat', () {
      for (final burners in [2, 3, 4]) {
        final plan = const Planner().plan(
          menuOf(['dal', 'rice', 'aloo_gobi', 'palak']).steps,
          burners: burners,
        );
        for (final a in plan.slots.where((s) => s.burner != null)) {
          for (final b in plan.slots.where((s) => s.burner != null)) {
            if (a.step.dish == b.step.dish && a.step.pan == b.step.pan && a.end == b.start) {
              expect(b.burner, a.burner, reason: '${a.step.key} to ${b.step.key}');
            }
          }
        }
      }
    });

    test('a later serving time moves the start, not the finish', () {
      final steps = menuOf(['dal', 'rice']).steps;
      final plan = const Planner().plan(steps, burners: 2, serveNotBefore: 3 * 3600);
      expect(plan.serveAt, 3 * 3600);
      expect(plan.start, greaterThan(3600));
      expect(plan.longWaits, isEmpty);
    });
  });
}
