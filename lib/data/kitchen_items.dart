/// What is in the house and what has to be bought.
library;

class PantryItem {
  const PantryItem({
    required this.ingredient,
    this.amount,
    this.bestBefore,
    this.sample = false,
  });

  /// Id of an ingredient in `ingredients.dart`.
  final String ingredient;

  /// Null for things you simply have, such as salt.
  final double? amount;
  final DateTime? bestBefore;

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

  PantryItem withAmount(double? value) => PantryItem(
    ingredient: ingredient,
    amount: value,
    bestBefore: bestBefore,
    sample: sample,
  );

  Map<String, Object?> toJson() => {
    'ingredient': ingredient,
    'amount': amount,
    'bestBefore': bestBefore?.toIso8601String(),
    if (sample) 'sample': true,
  };

  static PantryItem fromJson(Map<String, Object?> j) => PantryItem(
    ingredient: j['ingredient']! as String,
    amount: (j['amount'] as num?)?.toDouble(),
    bestBefore: DateTime.tryParse(j['bestBefore'] as String? ?? ''),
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
    this.session,
  });

  final List<PantryItem> pantry;
  final List<ShoppingNote> notes;

  /// Ingredients from the menu that are already in the basket.
  final Set<String> ticked;

  /// Dish ids on the thali.
  final List<String> menu;
  final int people;
  final int burners;

  /// Alfredo reads the steps out loud.
  final bool speaks;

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
      session: (j['session'] as Map?)?.cast<String, Object?>(),
    );
  }
}
