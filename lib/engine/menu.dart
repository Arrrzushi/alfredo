/// A chosen set of dishes for a number of people, with amounts and times
/// worked out.
library;

import 'dart:math' as math;

import 'dish.dart';
import 'planner.dart';

double scaleAmount(Need need, num eaters) {
  final ratio = eaters / Dish.baseServings;
  return need.amount *
      (need.scaling == Scaling.full ? ratio : math.pow(ratio, .75));
}

/// Rounds to something you can measure in a kitchen.
double tidyAmount(double amount, String unit) {
  double to(double grid) => math.max(grid, (amount / grid).round() * grid);
  return switch (unit) {
    'g' || 'ml' => amount >= 100 ? to(10) : to(5),
    'tsp' || 'tbsp' => amount < 1 ? to(.25) : to(.5),
    _ => math.max(1, amount.round()).toDouble(),
  };
}

String formatNumber(double v) {
  final whole = v.floor();
  final rest = v - whole;
  final part = switch (rest) {
    > .23 && < .27 => '¼',
    > .48 && < .52 => '½',
    > .73 && < .77 => '¾',
    _ => '',
  };
  if (part.isEmpty) {
    return rest < .05 ? '$whole' : v.toStringAsFixed(1);
  }
  return whole == 0 ? part : '$whole$part';
}

String formatAmount(double amount, String unit) {
  if (unit == 'g' && amount >= 1000) return '${formatNumber(amount / 1000)} kg';
  if (unit == 'ml' && amount >= 1000) return '${formatNumber(amount / 1000)} l';
  return unit.isEmpty ? formatNumber(amount) : '${formatNumber(amount)} $unit';
}

/// "Cucumbers", or "Cucumber" when there is one or less of it.
String nameFor(Ingredient i, double amount) {
  if (i.unit.isNotEmpty || amount > 1) return i.name;
  if (i.name.startsWith('Slices ')) return i.name.replaceFirst('Slices', 'Slice');
  for (final (many, one) in const [('oes', 'o'), ('illies', 'illi'), ('s', '')]) {
    if (i.name.endsWith(many)) return i.name.substring(0, i.name.length - many.length) + one;
  }
  return i.name;
}

class Menu {
  Menu({
    required this.dishes,
    required this.people,
    required this.ingredients,
    this.portion = 1,
  }) : steps = _share(dishes, [
         for (final d in dishes)
           for (final s in d.steps) _scaled(d, s, people * portion),
       ]);

  final List<Dish> dishes;
  final int people;

  /// How big a plate everyone gets: 1 is an ordinary one.
  final double portion;

  /// People, counted by appetite. Four starving people eat like six.
  double get eaters => people * portion;
  final Map<String, Ingredient> ingredients;
  final List<PlanStep> steps;

  /// One oven is heated once, however many dishes go into it. Dishes that want
  /// nearly the same heat meet in the middle. The others take turns, and what
  /// waits best goes first.
  static List<PlanStep> _share(List<Dish> dishes, List<PlanStep> all) {
    final baked = [for (final d in dishes) if (d.needsOven) d];
    if (baked.length < 2) return all;
    int heat(Dish d) => d.steps.map((s) => s.oven ?? 0).reduce(math.max);
    final groups = <List<Dish>>[];
    for (final d in [...baked]..sort((a, b) => heat(a).compareTo(heat(b)))) {
      if (groups.isNotEmpty && heat(d) - heat(groups.last.first) <= 20) {
        groups.last.add(d);
      } else {
        groups.add([d]);
      }
    }
    double waits(List<Dish> g) => g.map((d) => d.cold ? 10000.0 : d.last.holds ?? 10000).reduce(math.min);
    groups.sort((a, b) => waits(b).compareTo(waits(a)));

    final shared = <String, int>{};
    final lit = <String, String>{};
    final turn = <String, List<String>>{};
    var before = <String>[];
    for (final g in groups) {
      final mean = g.map(heat).reduce((a, b) => a + b) / g.length;
      final own = g.firstWhere((d) => d.steps.any((s) => s.id == ovenHot), orElse: () => g.first).id;
      for (final d in g) {
        shared[d.id] = (mean / 10).round() * 10;
        lit[d.id] = own;
      }
      turn['$own/$ovenOn'] = before;
      before = [for (final s in all) if (s.oven != null && lit[s.dish] == own && s.id != ovenOn && s.id != ovenHot) s.key];
    }
    bool heats(String id) => id == ovenOn || id == ovenHot;
    return [
      for (final s in all)
        if (!heats(s.id) || lit[s.dish] == s.dish)
          s.changed(
            oven: s.oven == null ? null : shared[s.dish],
            after: [
              for (final a in s.after)
                a == '${s.dish}/$ovenHot' && lit.containsKey(s.dish) ? '${lit[s.dish]}/$ovenHot' : a,
              ...?turn[s.key],
            ],
          ),
    ];
  }

  static PlanStep _scaled(Dish d, StepDef s, num people) {
    final minutes = math.max(
      .5,
      s.minutes + s.perPerson * (people - Dish.baseServings),
    );
    return PlanStep(
      dish: d.id,
      id: s.id,
      // Half minute grid keeps the spoken times round.
      seconds: (minutes * 2).round() * 30,
      hands: s.hands,
      burner: s.burner,
      oven: s.oven,
      pan: s.pan,
      after: [for (final a in s.after) '${d.id}/$a'],
      holds: s.holds == null ? null : (s.holds! * 60).round(),
      isLast: identical(s, d.steps.last),
      servedHot: !d.cold,
    );
  }

  Dish dish(String id) => dishes.firstWhere((d) => d.id == id);

  StepDef def(PlanStep s) =>
      dish(s.dish).steps.firstWhere((d) => d.id == s.id);

  /// The instruction with real amounts for this many people.
  String instruction(PlanStep s) {
    final d = dish(s.dish);
    return def(s).say.replaceAllMapped(RegExp(r'\{(\w+)(:n)?\}'), (m) {
      if (m[1] == 'oven') return '${s.oven}°C';
      if (m[1] == 'fan') return '${(s.oven ?? 0) - 20}°C';
      final need = d.needs.firstWhere((n) => n.ingredient == m[1]);
      final ing = ingredients[need.ingredient]!;
      final amount = tidyAmount(scaleAmount(need, eaters), ing.unit);
      final text = formatAmount(amount, ing.unit);
      return m[2] != null ? text : '$text ${nameFor(ing, amount).toLowerCase()}';
    });
  }

  /// Everything the meal needs, with the same ingredient added up once.
  Map<String, double> get totals {
    final out = <String, double>{};
    for (final d in dishes) {
      for (final n in d.needs) {
        out.update(
          n.ingredient,
          (v) => v + scaleAmount(n, eaters),
          ifAbsent: () => scaleAmount(n, eaters),
        );
      }
    }
    return {
      for (final e in out.entries)
        e.key: tidyAmount(e.value, ingredients[e.key]!.unit),
    };
  }
}
