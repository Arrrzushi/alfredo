import '../engine/dish.dart';
import 'ingredients.dart';

/// Something else that does the same job in a dish.
class Swap {
  const Swap(this.to, [this.ratio = 1, this.note = '']);
  final String to;

  /// How much of it, in its own unit, for one unit of what it replaces.
  final double ratio;
  final String note;
}

const _swaps = <String, List<Swap>>{
  'chicken': [Swap('tofu', 1, 'Press it dry first'), Swap('paneer', .8, 'Goes in at the end'), Swap('chickpeas', 1, 'Drain them first')],
  'beef_mince': [Swap('pork_mince'), Swap('black_beans', 1, 'Crush half of them'), Swap('mushroom', 1.2, 'Chop it fine and brown it hard')],
  'pork_mince': [Swap('beef_mince'), Swap('tofu', 1, 'Crumble it'), Swap('mushroom', 1.2, 'Chop it fine')],
  'bacon': [Swap('mushroom', 1.2, 'With a little smoked paprika'), Swap('sausage', .016)],
  'prawns': [Swap('chicken', 1.1, 'Cut it small and cook it through, 74°C'), Swap('tofu', 1)],
  'salmon': [Swap('white_fish')],
  'white_fish': [Swap('salmon')],
  'paneer': [Swap('tofu'), Swap('feta', .7, 'Saltier, so use less salt')],
  'tofu': [Swap('paneer')],
  'feta': [Swap('paneer', 1, 'Add a pinch of salt'), Swap('ricotta')],
  'mozzarella': [Swap('cheddar', .8)],
  'cheddar': [Swap('mozzarella', 1, 'Milder, so season it')],
  'parmesan': [Swap('cheddar', 1, 'Grate it fine')],
  'ricotta': [Swap('curd', 1, 'Strain it through a cloth'), Swap('cream', .8)],
  'cream': [Swap('coconut_milk'), Swap('curd', 1, 'Off the heat, or it splits')],
  'curd': [Swap('cream', .8, 'With a squeeze of lemon'), Swap('coconut_milk', .9)],
  'milk': [Swap('coconut_milk', .7, 'Thin it with water')],
  'butter': [Swap('ghee', .07), Swap('olive_oil', .06)],
  'coconut_milk': [Swap('cream', .6, 'Thin it with water')],
  'tomato': [Swap('tinned_tomato', 110), Swap('cherry_tomato', 110)],
  'tinned_tomato': [Swap('tomato', .0095, 'Ripe ones, chopped')],
  'cherry_tomato': [Swap('tomato', .0091)],
  'spinach': [Swap('bok_choy'), Swap('cabbage', .8, 'Shred it thin')],
  'bok_choy': [Swap('spinach'), Swap('cabbage', .9, 'Shred it thin'), Swap('broccoli')],
  'cabbage': [Swap('bok_choy')],
  'cauliflower': [Swap('broccoli', 1, 'Needs a little less time')],
  'green_beans': [Swap('peas'), Swap('broccoli')],
  'courgette': [Swap('aubergine', .7)],
  'aubergine': [Swap('courgette', 1.4)],
  'pepper': [Swap('carrot', 2)],
  'mushroom': [Swap('aubergine', .0036)],
  'onion': [Swap('red_onion'), Swap('leek', .75), Swap('scallion', 6)],
  'red_onion': [Swap('onion'), Swap('scallion', 6)],
  'scallion': [Swap('onion', .15, 'Slice it very thin')],
  'leek': [Swap('onion', 1.3)],
  'lemon': [Swap('lime', 1.3), Swap('vinegar', 2)],
  'lime': [Swap('lemon', .7), Swap('vinegar', 1.5)],
  'coriander': [Swap('parsley')],
  'parsley': [Swap('coriander')],
  'basil': [Swap('coriander'), Swap('mint', .7)],
  'mint': [Swap('coriander')],
  'rosemary': [Swap('oregano', .3)],
  'rice': [Swap('short_rice'), Swap('couscous', 1, 'Pour hot water on it, no cooking')],
  'short_rice': [Swap('rice')],
  'risotto_rice': [Swap('short_rice')],
  'spaghetti': [Swap('penne'), Swap('noodles')],
  'penne': [Swap('spaghetti', 1, 'Break it up')],
  'noodles': [Swap('spaghetti', 1, 'A pinch of baking powder in the water makes it springy'), Swap('rice_noodles')],
  'rice_noodles': [Swap('noodles')],
  'tortilla': [Swap('flour_tortilla', .7), Swap('pita', .5)],
  'flour_tortilla': [Swap('tortilla', 2), Swap('pita')],
  'pita': [Swap('flour_tortilla')],
  'buns': [Swap('bread', 2)],
  'bread': [Swap('buns', .5), Swap('pita', .5)],
  'atta': [Swap('flour')],
  'flour': [Swap('atta', 1, 'A little more liquid')],
  'black_beans': [Swap('chickpeas'), Swap('white_beans')],
  'white_beans': [Swap('chickpeas'), Swap('black_beans')],
  'chickpeas': [Swap('white_beans')],
  'toor_dal': [Swap('red_lentils', 1, 'Cooks in half the time')],
  'red_lentils': [Swap('toor_dal', 1, 'Needs longer')],
  'peanut': [Swap('cashew')],
  'cashew': [Swap('almond'), Swap('peanut')],
  'almond': [Swap('cashew')],
  'honey': [Swap('sugar', 12)],
  'ghee': [Swap('butter', 14), Swap('oil')],
  'soy_sauce': [Swap('miso', .7, 'Loosen it with water')],
  'fish_sauce': [Swap('soy_sauce')],
  'gochujang': [Swap('tomato_paste', 1, 'With chilli flakes and a little sugar')],
  'berries': [Swap('banana', .008), Swap('apple', .006)],
  'apple': [Swap('berries', 150)],
};

/// What could take its place, from things that are in the kitchen and that
/// everyone may eat.
List<Swap> swapsFor(String ingredient, {required bool Function(String id) have, required bool Function(Set<Holds>) allows}) => [
  for (final s in _swaps[ingredient] ?? const <Swap>[])
    if (have(s.to) && allows(ingredients[s.to]!.contains)) s,
];

/// Every swap, for the tests.
Map<String, List<Swap>> get allSwaps => _swaps;
