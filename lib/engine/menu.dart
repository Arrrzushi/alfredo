/// A chosen set of dishes for a number of people, with amounts and times
/// worked out.
library;

import 'dart:math' as math;

import 'dish.dart';
import 'planner.dart';

double scaleAmount(Need need, int people) {
  final ratio = people / Dish.baseServings;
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
  }) : steps = [
         for (final d in dishes)
           for (final s in d.steps) _scaled(d, s, people),
       ];

  final List<Dish> dishes;
  final int people;
  final Map<String, Ingredient> ingredients;
  final List<PlanStep> steps;

  static PlanStep _scaled(Dish d, StepDef s, int people) {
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
      final need = d.needs.firstWhere((n) => n.ingredient == m[1]);
      final ing = ingredients[need.ingredient]!;
      final amount = tidyAmount(scaleAmount(need, people), ing.unit);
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
          (v) => v + scaleAmount(n, people),
          ifAbsent: () => scaleAmount(n, people),
        );
      }
    }
    return {
      for (final e in out.entries)
        e.key: tidyAmount(e.value, ingredients[e.key]!.unit),
    };
  }
}
