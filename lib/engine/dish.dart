/// What a dish is made of and how it is cooked. Pure data, no Flutter.
library;

/// How the food sits on the thali.
enum Vessel { katori, mound, stack }

/// Where an ingredient is found in a shop. Used to group the shopping list.
enum Aisle { vegetables, dairy, dals, grains, spices }

class Ingredient {
  const Ingredient(
    this.id,
    this.name,
    this.unit,
    this.aisle, {
    this.shelfDays,
    this.basic = false,
    this.aliases = const [],
  });

  final String id;
  final String name;

  /// 'g', 'ml', 'tsp', 'tbsp' or '' for things you count.
  final String unit;
  final Aisle aisle;

  /// How long it usually keeps. Null means months.
  final int? shelfDays;

  /// Salt, oil, spices: you have it or you do not. Never counted by weight.
  final bool basic;

  /// Other words people and cameras use for it.
  final List<String> aliases;
}

/// How an amount grows with the number of people.
enum Scaling {
  /// Twice the people, twice the amount.
  full,

  /// Spices and fat grow slower than the pot.
  gentle,
}

class Need {
  const Need(this.ingredient, this.amount, [this.scaling = Scaling.full]);

  final String ingredient;

  /// Amount for [Dish.baseServings] people.
  final double amount;
  final Scaling scaling;
}

class StepDef {
  const StepDef(
    this.id, {
    required this.title,
    required this.say,
    this.minutes = 1,
    this.perPerson = 0,
    this.hands = true,
    this.burner = false,
    this.pan = 'main',
    this.after = const [],
    this.holds,
  });

  final String id;

  /// A short command, big enough to read from across the kitchen.
  final String title;

  /// The full instruction. `{toor_dal}` becomes "200 g toor dal".
  final String say;

  /// Minutes for [Dish.baseServings] people.
  final double minutes;

  /// Extra minutes for each person above the base, and fewer below it.
  final double perPerson;

  /// True when it needs your hands the whole time.
  final bool hands;
  final bool burner;

  /// Which pan of this dish is on the burner.
  final String pan;

  /// Steps of the same dish that must finish first.
  final List<String> after;

  /// Minutes the result can wait before the next step.
  /// 0 means the next step must follow at once. Null means it keeps.
  /// On the last step this is how long the dish stays hot.
  final double? holds;
}

class Dish {
  const Dish({
    required this.id,
    required this.name,
    required this.hindi,
    required this.vessel,
    required this.served,
    required this.needs,
    required this.steps,
    this.cold = false,
    this.ahead,
  });

  static const baseServings = 4;

  final String id;
  final String name;
  final String hindi;
  final Vessel vessel;

  /// One line for the picker.
  final String served;
  final List<Need> needs;
  final List<StepDef> steps;

  /// Served cold, so it does not count towards landing hot together.
  final bool cold;

  /// Something that must be done long before cooking starts.
  final String? ahead;

  StepDef get last => steps.last;
}
