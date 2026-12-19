/// What a dish is made of, how it is cooked and how it looks. Pure data, no
/// Flutter, so the planner, the tests and the recipe checker share it.
library;

// ---- Ingredients ----------------------------------------------------------

/// Where an ingredient is found in a shop. Used to group the shopping list.
enum Aisle {
  vegetables('Vegetables and herbs'),
  fruit('Fruit'),
  dairy('Dairy and eggs'),
  meat('Meat and fish'),
  dals('Beans and lentils'),
  grains('Grains, pasta and bread'),
  jars('Jars, tins and sauces'),
  spices('Spices and fats');

  const Aisle(this.title);
  final String title;
}

/// Where it lives at home.
enum Place {
  fridge('Fridge'),
  freezer('Freezer'),
  cupboard('Cupboard');

  const Place(this.title);
  final String title;
}

/// What is in an ingredient that someone may not eat, or that must be cooked
/// through.
enum Holds {
  poultry,
  mince,
  pork,
  beef,
  lamb,
  fish,
  shellfish,
  egg,
  dairy,
  gluten,
  nuts,
  peanut,
  sesame,
  soy,
  honey,
  alcohol;

  bool get isMeat => index <= lamb.index;
  bool get isAnimal => index <= dairy.index || this == honey;
}

class Ingredient {
  const Ingredient(
    this.id,
    this.name,
    this.unit,
    this.aisle, {
    this.shelfDays,
    this.basic = false,
    this.place = Place.cupboard,
    this.contains = const {},
    this.each,
    this.density = 1,
    this.hindi,
    this.aliases = const [],
    this.own = false,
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
  final Place place;
  final Set<Holds> contains;

  /// What one of them weighs, in grams or millilitres. Turns "half a cabbage"
  /// into 450 g, and 300 g of onions into two.
  final double? each;

  /// Grams in a millilitre, for cups of flour and rice.
  final double density;
  final String? hindi;

  /// Other words people and cameras use for it.
  final List<String> aliases;

  /// Not one of Alfredo's own: typed by the cook, or from a written recipe.
  final bool own;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'unit': unit,
    'aisle': aisle.name,
    'place': place.name,
    if (shelfDays != null) 'days': shelfDays,
    if (contains.isNotEmpty) 'contains': [for (final c in contains) c.name],
    if (each != null) 'each': each,
  };

  static Ingredient fromJson(Map<String, Object?> j) => Ingredient(
    j['id']! as String,
    j['name']! as String,
    j['unit'] as String? ?? '',
    Aisle.values.asNameMap()[j['aisle']] ?? Aisle.jars,
    place: Place.values.asNameMap()[j['place']] ?? Place.cupboard,
    shelfDays: (j['days'] as num?)?.toInt(),
    contains: {for (final c in (j['contains'] as List?) ?? const []) ?Holds.values.asNameMap()[c]},
    each: (j['each'] as num?)?.toDouble(),
    own: true,
  );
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

  Map<String, Object?> toJson() => {'i': ingredient, 'a': amount, if (scaling == Scaling.gentle) 'g': true};
  static Need fromJson(Map<String, Object?> j) =>
      Need(j['i']! as String, (j['a']! as num).toDouble(), j['g'] == true ? Scaling.gentle : Scaling.full);
}

// ---- Steps ------------------------------------------------------------------

class StepDef {
  const StepDef(
    this.id, {
    required this.title,
    required this.say,
    this.minutes = 1,
    this.perPerson = 0,
    this.hands = true,
    this.burner = false,
    this.oven,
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

  /// Oven temperature in Celsius while this step runs, or null.
  final int? oven;

  /// Which pan of this dish is on the burner.
  final String pan;

  /// Steps of the same dish that must finish first.
  final List<String> after;

  /// Minutes the result can wait before the next step.
  /// 0 means the next step must follow at once. Null means it keeps.
  /// On the last step this is how long the dish stays hot.
  final double? holds;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'say': say,
    'min': minutes,
    if (perPerson != 0) 'per': perPerson,
    if (!hands) 'alone': true,
    if (burner) 'burner': true,
    if (oven != null) 'oven': oven,
    if (pan != 'main') 'pan': pan,
    if (after.isNotEmpty) 'after': after,
    if (holds != null) 'holds': holds,
  };

  static StepDef fromJson(Map<String, Object?> j) => StepDef(
    j['id']! as String,
    title: j['title']! as String,
    say: j['say']! as String,
    minutes: (j['min']! as num).toDouble(),
    perPerson: (j['per'] as num?)?.toDouble() ?? 0,
    hands: j['alone'] != true,
    burner: j['burner'] == true,
    oven: (j['oven'] as num?)?.toInt(),
    pan: j['pan'] as String? ?? 'main',
    after: ((j['after'] as List?) ?? const []).cast<String>(),
    holds: (j['holds'] as num?)?.toDouble(),
  );
}

/// Switching the oven on, then waiting for it. Every oven dish starts with
/// these two, and [Menu] shares them between dishes at the same heat.
const ovenOn = 'oven_on';
const ovenHot = 'oven_hot';
List<StepDef> preheat(int celsius) => [
  StepDef(ovenOn, title: 'Turn the oven on', say: 'Set it to {oven}, or {fan} with a fan.', minutes: .5, oven: celsius, holds: 0),
  StepDef(ovenHot, title: 'Oven heats up', say: 'Do not rush it. Food that goes into a cold oven goes soft instead of brown.', minutes: 11, hands: false, oven: celsius, after: const [ovenOn]),
];

// ---- Looks ------------------------------------------------------------------

/// What the food is, as far as a picture is concerned. Every dish, also one
/// nobody has cooked before, is one of these with its own colours and toppings.
enum Base {
  gravy(wet: true),
  soup(wet: true),
  noodleSoup(wet: true),
  creamy(wet: true),
  dip(wet: true),
  stew(wet: true),
  rice,
  friedRice,
  risotto(wet: true),
  noodles,
  spaghetti,
  pasta,
  lasagne,
  stirFry,
  salad,
  beans,
  crumble,
  scramble,
  roast,
  fries,
  steak,
  chicken,
  fish,
  meatballs,
  skewers,
  fritters,
  dumplings,
  sushi,
  tacos,
  wrap,
  burger,
  sandwich,
  toast,
  pizza,
  flatbread,
  friedEggs,
  omelette,
  pancakes,
  cake,
  cookies,
  iceCream;

  const Base({this.wet = false});

  /// Runs if you put it on a flat plate, so it gets a bowl of its own.
  final bool wet;
}

/// Things you can see in or on the food.
enum Bit {
  chicken, beef, pork, bacon, sausage, prawn, fish, tofu, paneer, egg, friedEgg,
  broccoli, carrot, pea, corn, redPepper, greenPepper, mushroom, tomato, cherryTomato,
  cucumber, onion, redOnion, potato, cauliflower, okra, kidneyBean, chickpea, olive,
  cheese, feta, mozzarella, parmesan, lettuce, spinach, cabbage, avocado, kimchi, nori,
  scallion, sesame, basil, coriander, parsley, mint, chilli, dryChilli, garlic, cumin,
  lemon, lime, cream, sauce, pepper, crumbs, nuts, raisin, berry, strawberry, banana,
  chocolate, sugar, syrup, butter;
}

class Look {
  const Look(this.base, this.tone, [this.tone2, this.bits = const [], this.top = const []]);
  final Base base;

  /// The main colour, and a second one for sauce, crust or filling. 0xRRGGBB.
  final int tone;
  final int? tone2;

  /// In the food.
  final List<Bit> bits;

  /// What goes on at the very end.
  final List<Bit> top;

  Map<String, Object?> toJson() => {
    'base': base.name,
    'tone': tone,
    if (tone2 != null) 'tone2': tone2,
    'bits': [for (final b in bits) b.name],
    'top': [for (final b in top) b.name],
  };

  static Look fromJson(Map<String, Object?> j) {
    List<Bit> bits(Object? l) => [for (final b in (l as List?) ?? const []) ?Bit.values.asNameMap()[b]];
    return Look(
      Base.values.asNameMap()[j['base']] ?? Base.stew,
      (j['tone'] as num?)?.toInt() ?? 0xC98A3C,
      (j['tone2'] as num?)?.toInt(),
      bits(j['bits']),
      bits(j['top']),
    );
  }
}

/// What it is served on.
enum Ware {
  thali('Steel thali'),
  plate('White plate'),
  pastaBowl('Pasta bowl'),
  ramenBowl('Ramen bowl'),
  bento('Bento box'),
  board('Wooden board'),
  skillet('Sizzler'),
  tray('Taco tray'),
  enamel('Enamel plate'),
  steamer('Bamboo steamer'),
  blue('Blue plate');

  const Ware(this.title);
  final String title;
}

// ---- Dishes -----------------------------------------------------------------

/// [hello] is what people there say when the food is on the table.
enum Cuisine {
  indian('Indian', 'Khana taiyaar hai'),
  italian('Italian', 'Buon appetito'),
  chinese('Chinese', 'Chī fàn le'),
  japanese('Japanese', 'Itadakimasu'),
  korean('Korean', 'Jal meokgesseumnida'),
  thai('Thai', 'Kin khao'),
  mexican('Mexican', 'Buen provecho'),
  middleEastern('Middle Eastern', 'Sahtein'),
  american('American', 'Dig in'),
  european('European', 'Bon appétit');

  const Cuisine(this.title, this.hello);
  final String title;
  final String hello;
}

enum Course { main, side, salad, rice, bread, breakfast, snack, dessert }

enum Mood {
  spicy('Spicy'),
  comforting('Comforting'),
  light('Light'),
  crunchy('Crunchy'),
  fresh('Fresh'),
  cheesy('Cheesy'),
  soupy('Soupy'),
  smoky('Smoky'),
  sweet('Sweet'),
  quick('Quick');

  const Mood(this.title);
  final String title;
}

enum Diet {
  anything('Anything'),
  pescatarian('Fish, no meat'),
  vegetarian('Vegetarian'),
  vegan('Vegan');

  const Diet(this.title);
  final String title;

  bool allows(Set<Holds> contains) => switch (this) {
    anything => true,
    pescatarian => !contains.any((c) => c.isMeat),
    vegetarian => !contains.any((c) => c.isMeat || c == Holds.fish || c == Holds.shellfish),
    vegan => !contains.any((c) => c.isAnimal),
  };
}

class Dish {
  const Dish({
    required this.id,
    required this.name,
    required this.cuisine,
    required this.course,
    required this.served,
    required this.ware,
    required this.look,
    required this.needs,
    required this.steps,
    this.moods = const {},
    this.hindi,
    this.cold = false,
    this.ahead,
    this.own = false,
    this.alsoContains = const {},
  });

  static const baseServings = 4;

  final String id;
  final String name;
  final String? hindi;
  final Cuisine cuisine;
  final Course course;
  final Set<Mood> moods;

  /// One line for the picker.
  final String served;
  final Ware ware;
  final Look look;
  final List<Need> needs;
  final List<StepDef> steps;

  /// Served cold, so it does not count towards landing hot together.
  final bool cold;

  /// Something that must be done long before cooking starts.
  final String? ahead;

  /// Written for this cook, not from Alfredo's own library.
  final bool own;

  /// Declared by whoever wrote the recipe, on top of what the ingredients say.
  final Set<Holds> alsoContains;

  StepDef get last => steps.last;
  bool get needsOven => steps.any((s) => s.oven != null);

  /// The same dish with one ingredient traded for another.
  Dish swapped(String from, String to, double ratio) => Dish(
    id: id,
    name: name,
    hindi: hindi,
    cuisine: cuisine,
    course: course,
    moods: moods,
    served: served,
    ware: ware,
    look: look,
    cold: cold,
    ahead: ahead,
    own: own,
    alsoContains: alsoContains,
    needs: [for (final n in needs) n.ingredient == from ? Need(to, n.amount * ratio, n.scaling) : n],
    steps: [
      for (final s in steps)
        StepDef(
          s.id,
          title: s.title,
          say: s.say.replaceAll('{$from}', '{$to}').replaceAll('{$from:n}', '{$to:n}'),
          minutes: s.minutes,
          perPerson: s.perPerson,
          hands: s.hands,
          burner: s.burner,
          oven: s.oven,
          pan: s.pan,
          after: s.after,
          holds: s.holds,
        ),
    ],
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'cuisine': cuisine.name,
    'course': course.name,
    'moods': [for (final m in moods) m.name],
    'served': served,
    'ware': ware.name,
    'look': look.toJson(),
    'needs': [for (final n in needs) n.toJson()],
    'steps': [for (final s in steps) s.toJson()],
    if (cold) 'cold': true,
    if (ahead != null) 'ahead': ahead,
    if (alsoContains.isNotEmpty) 'contains': [for (final c in alsoContains) c.name],
  };

  static Dish fromJson(Map<String, Object?> j) {
    List<Map<String, Object?>> maps(String key) => [for (final m in j[key]! as List) (m as Map).cast<String, Object?>()];
    return Dish(
      id: j['id']! as String,
      name: j['name']! as String,
      cuisine: Cuisine.values.asNameMap()[j['cuisine']] ?? Cuisine.european,
      course: Course.values.asNameMap()[j['course']] ?? Course.main,
      moods: {for (final m in (j['moods'] as List?) ?? const []) ?Mood.values.asNameMap()[m]},
      served: j['served'] as String? ?? '',
      ware: Ware.values.asNameMap()[j['ware']] ?? Ware.plate,
      look: Look.fromJson((j['look']! as Map).cast()),
      needs: [for (final m in maps('needs')) Need.fromJson(m)],
      steps: [for (final m in maps('steps')) StepDef.fromJson(m)],
      cold: j['cold'] == true,
      ahead: j['ahead'] as String?,
      alsoContains: {for (final c in (j['contains'] as List?) ?? const []) ?Holds.values.asNameMap()[c]},
      own: true,
    );
  }
}

const _proper = {
  'american', 'asian', 'caesar', 'chinese', 'christmas', 'english', 'french', 'german', 'greek', 'hainanese', 'indian', 'irish', 'italian', 'japanese',
  'korean', 'mexican', 'moroccan', 'persian', 'portuguese', 'sichuan', 'spanish', 'sunday', 'swedish', 'thai', 'turkish', 'vietnamese',
};

/// The name of a dish in the middle of a sentence: small letters, but Greek
/// stays Greek.
String inLine(String name) => [
  for (final w in name.toLowerCase().split(' ')) _proper.contains(w) ? w[0].toUpperCase() + w.substring(1) : w,
].join(' ');
