import 'package:flutter/foundation.dart';

import '../data/ingredients.dart';
import '../data/recipe_check.dart';
import '../engine/dish.dart';
import '../engine/menu.dart';
import '../engine/suggest.dart';
import '../services/assistant.dart';
import 'kitchen.dart';

/// Gets any dish written down: asks the assistant, checks the answer, asks once
/// more when it was not good enough, and puts it in the library.
class Recipes extends ChangeNotifier {
  Recipes(this._kitchen, this._assistant);
  final Kitchen _kitchen;
  final Assistant _assistant;

  bool busy = false;

  /// What went wrong last time, in words for the cook.
  String? problem;

  /// What was put right in the last recipe.
  List<String> fixed = const [];
  bool _gone = false;

  bool get canWrite => _assistant.available;

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }

  void _tell() {
    if (!_gone) notifyListeners();
  }

  void clear() {
    problem = null;
    _tell();
  }

  /// Returns the new dish, already in the library, or null with [problem] set.
  Future<Dish?> write(String wish, {Taste? taste}) async {
    if (busy) return null;
    final t = taste ?? _kitchen.taste;
    busy = true;
    problem = null;
    fixed = const [];
    _tell();
    try {
      final brief = briefFor(wish, t, _kitchen);
      final limits = Limits(diet: t.diet, avoid: t.avoid);
      final first = await _assistant.writeRecipe(brief);
      var verdict = checkRecipe(first, limits: limits);
      if (verdict case Refused(:final why)) {
        verdict = checkRecipe(await _assistant.writeRecipe(brief, before: first, correction: why), limits: limits);
      }
      switch (verdict) {
        case Refused(:final why):
          problem = '$why Nothing was saved. Try it in other words.';
          return null;
        case Good(:final dish, :final learned, fixed: final put):
          fixed = put;
          if (!_gone) _kitchen.keep(dish, learned);
          return dish;
      }
    } on AssistantProblem catch (e) {
      problem = e.message;
      return null;
    } catch (e, at) {
      // Never leave the cook looking at a page that says nothing.
      problem = 'Something went wrong while writing that. Nothing was saved. Try again.';
      debugPrint('Writing a recipe failed: $e\n$at');
      return null;
    } finally {
      busy = false;
      _tell();
    }
  }
}

/// What the assistant is told. Only food: no name, no account, no address.
String briefFor(String wish, Taste t, Kitchen k) {
  final hand = [
    for (final p in k.pantry)
      if (!ingredients[p.ingredient]!.basic)
        '${ingredients[p.ingredient]!.name}${p.amount == null ? '' : ' ${formatAmount(p.amount!, ingredients[p.ingredient]!.unit)}'}',
  ];
  final soon = [for (final p in k.useSoon) ingredients[p.ingredient]!.name];
  return [
    'The wish: ${wish.trim().isEmpty ? 'something good from what is in the kitchen' : wish.trim()}.',
    if (t.moods.isNotEmpty) 'In the mood for: ${t.moods.map((m) => m.title.toLowerCase()).join(', ')}.',
    if (t.cuisines.isNotEmpty) 'Cuisine: ${t.cuisines.map((c) => c.title).join(' or ')}.',
    if (t.minutes != null) 'Ready within ${t.minutes} minutes, waiting included.',
    if (t.diet != Diet.anything) 'Diet, with no exceptions: ${switch (t.diet) { Diet.vegan => 'vegan', Diet.vegetarian => 'vegetarian', _ => 'fish is fine, no meat' }}.',
    if (t.avoid.isNotEmpty) 'Allergies, with no exceptions: no ${t.avoid.map((a) => a.name).join(', no ')}.',
    if (hand.isNotEmpty) 'In the kitchen, use these where they suit the dish: ${hand.take(50).join(', ')}.',
    if (soon.isNotEmpty) 'Goes off soon, use it if it fits: ${soon.take(8).join(', ')}.',
  ].join('\n');
}
