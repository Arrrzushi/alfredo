/// What is in the house and what has to be bought.
library;

import '../engine/dish.dart';
import '../engine/suggest.dart';
import 'ingredients.dart';

class PantryItem {
  const PantryItem({
    required this.ingredient,
    this.amount,
    this.bestBefore,
    this.place,
    this.sample = false,
  });

  /// Id of an ingredient in `ingredients.dart`.
  final String ingredient;

  /// Null for things you simply have, such as salt.
  final double? amount;
  final DateTime? bestBefore;

  /// Where it is, when that is not where it usually lives.
  final Place? place;

  Place get where => place ?? ingredients[ingredient]?.place ?? Place.cupboard;

  /// Put there by "Try a sample pantry".
  final bool sample;

  /// Whole days until best before. Negative once it has passed.
  int? daysLeft(DateTime now) {
    final by = bestBefore;
    if (by == null) return null;
    return DateTime.utc(by.year, by.month, by.day)
        .difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;
  }

  PantryItem changed({double? amount, DateTime? Function()? bestBefore, Place? place}) => PantryItem(
    ingredient: ingredient,
    amount: amount ?? this.amount,
    bestBefore: bestBefore == null ? this.bestBefore : bestBefore(),
    place: place ?? this.place,
    sample: sample,
  );

  Map<String, Object?> toJson() => {
    'ingredient': ingredient,
    'amount': amount,
    'bestBefore': bestBefore?.toIso8601String(),
    if (place != null) 'place': place!.name,
    if (sample) 'sample': true,
  };

  static PantryItem fromJson(Map<String, Object?> j) => PantryItem(
    ingredient: j['ingredient']! as String,
    amount: (j['amount'] as num?)?.toDouble(),
    bestBefore: DateTime.tryParse(j['bestBefore'] as String? ?? ''),
    place: Place.values.asNameMap()[j['place']],
    sample: j['sample'] == true,
  );
}

/// A line on the shopping list that you typed or ticked yourself. Lines that
/// come from the menu are worked out, not stored.
class ShoppingNote {
  const ShoppingNote(this.text, {this.done = false});
  final String text;
  final bool done;

  Map<String, Object?> toJson() => {'text': text, 'done': done};
  static ShoppingNote fromJson(Map<String, Object?> j) =>
      ShoppingNote(j['text']! as String, done: j['done'] == true);
}

/// Everything that is saved.
class KitchenData {
  const KitchenData({
    this.pantry = const [],
    this.notes = const [],
    this.ticked = const {},
    this.menu = const [],
    this.people = 4,
    this.burners = 3,
    this.speaks = true,
    this.hindi = false,
    this.taste = const Taste(),
    this.ware,
    this.swaps = const {},
    this.own = const [],
    this.learned = const [],
    this.session,
  });

  final List<PantryItem> pantry;
  final List<ShoppingNote> notes;

  /// Ingredients from the menu that are already in the basket.
  final Set<String> ticked;

  /// Dish ids on the plate.
  final List<String> menu;
  final int people;
  final int burners;

  /// Alfredo reads the steps out loud.
  final bool speaks;

  /// Show Hindi names next to the English ones.
  final bool hindi;

  /// How hungry, what mood, what diet. The default for next time.
  final Taste taste;

  /// What the plate is served on, when the cook picked something.
  final Ware? ware;

  /// Per dish on the plate: what was traded for what.
  final Map<String, Map<String, String>> swaps;

  /// Recipes written for this cook, and ingredients only they use.
  final List<Dish> own;
  final List<Ingredient> learned;

  /// A meal that is being cooked right now.
  final Map<String, Object?>? session;

  KitchenData copyWith({
    List<PantryItem>? pantry,
    List<ShoppingNote>? notes,
    Set<String>? ticked,
    List<String>? menu,
    int? people,
    int? burners,
    bool? speaks,
    bool? hindi,
    Taste? taste,
    Ware? Function()? ware,
    Map<String, Map<String, String>>? swaps,
    List<Dish>? own,
    List<Ingredient>? learned,
    Map<String, Object?>? session,
    bool clearSession = false,
  }) => KitchenData(
    pantry: pantry ?? this.pantry,
    notes: notes ?? this.notes,
    ticked: ticked ?? this.ticked,
    menu: menu ?? this.menu,
    people: people ?? this.people,
    burners: burners ?? this.burners,
    speaks: speaks ?? this.speaks,
    hindi: hindi ?? this.hindi,
    taste: taste ?? this.taste,
    ware: ware == null ? this.ware : ware(),
    swaps: swaps ?? this.swaps,
    own: own ?? this.own,
    learned: learned ?? this.learned,
    session: clearSession ? null : session ?? this.session,
  );

  Map<String, Object?> toJson() => {
    'pantry': [for (final p in pantry) p.toJson()],
    'notes': [for (final n in notes) n.toJson()],
    'ticked': [...ticked],
    'menu': menu,
    'people': people,
    'burners': burners,
    'speaks': speaks,
    'hindi': hindi,
    'taste': taste.toJson(),
    'ware': ware?.name,
    'swaps': swaps,
    'own': [for (final d in own) d.toJson()],
    'learned': [for (final i in learned) i.toJson()],
    'session': session,
  };

  static KitchenData fromJson(Map<String, Object?> j) {
    List<Map<String, Object?>> maps(String key) => [
      for (final m in (j[key] as List?) ?? const []) (m as Map).cast<String, Object?>(),
    ];
    return KitchenData(
      pantry: [for (final m in maps('pantry')) PantryItem.fromJson(m)],
      notes: [for (final m in maps('notes')) ShoppingNote.fromJson(m)],
      ticked: {...((j['ticked'] as List?) ?? const []).cast<String>()},
      menu: ((j['menu'] as List?) ?? const []).cast<String>(),
      people: (j['people'] as num?)?.toInt() ?? 4,
      burners: (j['burners'] as num?)?.toInt() ?? 3,
      speaks: j['speaks'] != false,
      hindi: j['hindi'] == true,
      taste: Taste.fromJson(((j['taste'] as Map?) ?? const {}).cast()),
      ware: Ware.values.asNameMap()[j['ware']],
      swaps: {
        for (final e in ((j['swaps'] as Map?) ?? const {}).entries) '${e.key}': (e.value as Map).cast<String, String>(),
      },
      own: [for (final m in maps('own')) Dish.fromJson(m)],
      learned: [for (final m in maps('learned')) Ingredient.fromJson(m)],
      session: (j['session'] as Map?)?.cast<String, Object?>(),
    );
  }
}
