import 'dart:convert';
import 'dart:math' as math;

import 'package:alfredo/data/dishes.dart';
import 'package:alfredo/data/ingredients.dart';
import 'package:alfredo/engine/menu.dart';
import 'package:alfredo/engine/planner.dart';
import 'package:alfredo/engine/session.dart';
import 'package:flutter_test/flutter_test.dart';

CookSession cook(List<String> ids, {int burners = 3, int people = 4}) {
  final menu = Menu(
    dishes: [for (final id in ids) dishById[id]!],
    people: people,
    ingredients: ingredients,
  );
  return CookSession(
    menu: menu,
    burners: burners,
    plan: const Planner(tries: 40).plan(menu.steps, burners: burners),
    planner: const Planner(tries: 15),
  );
}

/// What really happened must obey the same rules as the plan.
void expectRealKitchen(CookSession s) {
  final steps = {for (final p in s.menu.steps) p.key: p};
  final hands = [for (final e in s.records.entries) if (steps[e.key]!.hands) e.value]
    ..sort((a, b) => a.start.compareTo(b.start));
  for (var i = 1; i < hands.length; i++) {
    expect(hands[i].start, greaterThanOrEqualTo(hands[i - 1].end));
  }
  for (final at in {for (final r in s.records.values) r.start}) {
    final on = s.records.entries.where((e) => steps[e.key]!.burner && e.value.start <= at && e.value.end > at);
    expect(on.length, lessThanOrEqualTo(s.burners));
    expect({for (final e in on) e.value.burner}.length, on.length, reason: 'two pans on one burner');
  }
  for (final e in s.records.entries) {
    for (final p in steps[e.key]!.after) {
      expect(e.value.start, greaterThanOrEqualTo(s.records[p]!.end), reason: '$p before ${e.key}');
    }
  }
}

void main() {
  const thali = ['dal', 'rice', 'aloo_gobi', 'phulka', 'raita'];

  test('a cook who keeps to the plan serves on time', () {
    final s = cook(thali);
    for (var t = 0; t <= s.promised + 60 && !s.finished; t += 5) {
      s.tick(t);
      if (s.hands != null && s.hands!.end <= t + 5) s.done();
    }
    expect(s.finished, isTrue, reason: 'now ${s.now}, promised ${s.promised}, serving ${s.plan.serveAt}, hands ${s.hands?.step.key}, next ${s.next?.step.key} at ${s.next?.start}');
    expect(s.finishedAt, lessThanOrEqualTo(s.promised + 60));
    expect(s.actualSpread, lessThanOrEqualTo(20 * 60));
    expectRealKitchen(s);
  });

  test('five more minutes is absorbed or moves serving by no more than five', () {
    final s = cook(thali)..tick(0);
    final before = s.plan.serveAt;
    final end = s.hands!.end;
    s.needMore(300);
    expect(s.hands!.end, end + 300);
    expect(s.plan.serveAt, inInclusiveRange(before, before + 300));
  });

  test('cooks of every speed finish, and the kitchen rules always hold', () {
    for (final seed in [1, 2, 3, 4]) {
      final random = math.Random(seed);
      final s = cook(thali, burners: 1 + seed % 4);
      var pace = 1.0;
      String? on;
      for (var t = 0; t < 5 * 3600 && !s.finished; t += 10) {
        s.tick(t);
        final h = s.hands;
        if (h == null) continue;
        if (h.step.key != on) {
          on = h.step.key;
          pace = .5 + random.nextDouble() * 1.5;
        }
        if (t - s.records[h.step.key]!.start >= h.step.seconds * pace) s.done();
      }
      expect(s.finished, isTrue, reason: 'seed $seed');
      expectRealKitchen(s);
    }
  });

  test('pausing stops your hands, not the pans', () {
    final s = cook(['dal', 'rice']);
    var t = 0;
    while (!(s.hands != null && s.alone.any((a) => a.step.burner))) {
      s.tick(t += 5);
      if (s.hands != null && s.hands!.end <= t + 5 && s.alone.isEmpty) s.done();
      if (t > 7200) fail('never had hands and a pan busy at once');
    }
    final pan = s.alone.firstWhere((a) => a.step.burner);
    final mine = s.hands!;
    final panEnd = s.records[pan.step.key]!.end;
    final left = s.records[mine.step.key]!.end - t;
    s.pause();
    s.tick(t += 120);
    expect(s.records[pan.step.key]!.end, panEnd);
    expect(s.records[mine.step.key]!.end - t, left);
    s.resume();
    expect(s.paused, isFalse);
  });

  test('undo takes back an accidental done', () {
    final s = cook(thali)..tick(0);
    final first = s.hands!.step.key;
    s.tick(20);
    s.done();
    expect(s.records[first]!.done, isTrue);
    s.undo();
    expect(s.hands!.step.key, first);
    expect(s.records[first]!.start, 0);
    expect(s.canUndo, isFalse);
  });

  test('survives being closed and opened again', () {
    final s = cook(thali);
    for (var t = 0; t < 1500; t += 5) {
      s.tick(t);
      if (s.hands != null && s.hands!.end <= t + 5) s.done();
    }
    final copy = CookSession.restore(
      (jsonDecode(jsonEncode(s.toJson())) as Map).cast(),
      menu: s.menu,
      burners: s.burners,
      planner: const Planner(tries: 15),
    );
    expect(copy.hands?.step.key, s.hands?.step.key);
    expect(copy.plan.serveAt, inInclusiveRange(s.plan.serveAt - 30, s.plan.serveAt + 120));
    copy.tick(1505);
    expect(copy.records.length, greaterThanOrEqualTo(s.records.length));
  });

  test('tells you when hands are needed and when the meal is ready', () {
    final s = cook(['raita', 'rice']);
    final seen = <Type>[];
    for (var t = 0; t <= 7200 && !s.finished; t += 5) {
      for (final e in s.tick(t)) {
        seen.add(e.runtimeType);
      }
      if (s.hands != null && s.hands!.end <= t + 5) {
        for (final e in s.done()) {
          seen.add(e.runtimeType);
        }
      }
    }
    expect(seen.first, HandsNeeded);
    expect(seen, contains(HandsFree));
    expect(seen, contains(StepFinished));
    expect(seen.last, MealReady);
  });

  test('being a little late on every step only costs those seconds', () {
    for (final lag in [3, 20]) {
      final s = cook(['dal', 'aloo_gobi', 'raita', 'rice', 'phulka']);
      var lost = 0;
      for (var t = 0; t < 3 * 3600 && !s.finished; t++) {
        s.tick(t);
        if (s.hands != null && s.over >= lag) {
          lost += s.over;
          s.done();
        }
      }
      expect(s.finished, isTrue);
      expect(s.finishedAt - s.promised, lessThanOrEqualTo(lost + 60), reason: '$lag seconds late each time');
      expect(s.actualSpread, lessThan(12 * 60));
      expectRealKitchen(s);
    }
  });

  test('more time asked for is not called late', () {
    final s = cook(['dal', 'rice']);
    s.tick(0);
    final end = s.hands!.end;
    s
      ..needMore(300)
      ..tick(end + 200);
    expect(s.over, lessThan(0));
    s.tick(end + 310);
    expect(s.over, 10);
  });
}
