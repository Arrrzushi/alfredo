import '../engine/dish.dart';
import 'dishes/american.dart';
import 'dishes/east_asian.dart';
import 'dishes/european.dart';
import 'dishes/indian.dart';
import 'dishes/italian.dart';
import 'dishes/middle_eastern.dart';
import 'dishes/thai_mexican.dart';
import 'ingredients.dart';

/// The library that ships with the app, written for four people. Times are for
/// a home stove and a cook who is not in a rush.
final dishes = <Dish>[
  ...indian, ...italian, ...chinese, ...japanese, ...korean, ...thai,
  ...mexican, ...middleEastern, ...american, ...european, //
];

/// The library and everything written for this cook, see [learnDish].
final Map<String, Dish> dishById = {for (final d in dishes) d.id: d};

void learnDish(Dish d) {
  if (d.own) dishById[d.id] = d;
}

void forgetDish(String id) {
  if (dishById[id]?.own ?? false) dishById.remove(id);
}

/// What someone would want to know before eating this: from its ingredients,
/// and from whoever wrote the recipe.
Set<Holds> contentsOf(Dish d) => _contents[d] ??= {
  ...d.alsoContains,
  for (final n in d.needs) ...?ingredients[n.ingredient]?.contains,
};
final _contents = Expando<Set<Holds>>();
