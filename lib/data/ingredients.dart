import '../engine/dish.dart';

/// Every ingredient the dishes use. Ids are stable: they are what gets saved.
const _all = <Ingredient>[
  // Vegetables and herbs
  Ingredient('onion', 'Onions', '', Aisle.vegetables, shelfDays: 21, aliases: ['onion', 'pyaz', 'pyaaz', 'kanda']),
  Ingredient('tomato', 'Tomatoes', '', Aisle.vegetables, shelfDays: 7, aliases: ['tomato', 'tamatar']),
  Ingredient('potato', 'Potatoes', '', Aisle.vegetables, shelfDays: 21, aliases: ['potato', 'aloo', 'batata']),
  Ingredient('cauliflower', 'Cauliflower', 'g', Aisle.vegetables, shelfDays: 6, aliases: ['gobi', 'gobhi', 'phool gobi']),
  Ingredient('okra', 'Okra', 'g', Aisle.vegetables, shelfDays: 4, aliases: ['bhindi', 'ladyfinger', 'lady finger']),
  Ingredient('spinach', 'Spinach', 'g', Aisle.vegetables, shelfDays: 3, aliases: ['palak', 'leaf vegetable']),
  Ingredient('cucumber', 'Cucumbers', '', Aisle.vegetables, shelfDays: 7, aliases: ['cucumber', 'kheera', 'kakdi']),
  Ingredient('ginger', 'Ginger', 'g', Aisle.vegetables, shelfDays: 21, aliases: ['adrak']),
  Ingredient('garlic', 'Garlic cloves', '', Aisle.vegetables, shelfDays: 30, aliases: ['garlic', 'lehsun', 'lasun']),
  Ingredient('green_chilli', 'Green chillies', '', Aisle.vegetables, shelfDays: 10, aliases: ['green chilli', 'green chili', 'hari mirch', 'chili pepper']),
  Ingredient('coriander', 'Fresh coriander', 'g', Aisle.vegetables, shelfDays: 5, aliases: ['coriander', 'cilantro', 'dhania', 'hara dhania']),
  Ingredient('lemon', 'Lemons', '', Aisle.vegetables, shelfDays: 14, aliases: ['lemon', 'lime', 'nimbu', 'citrus']),
  // Dairy
  Ingredient('curd', 'Curd', 'g', Aisle.dairy, shelfDays: 5, aliases: ['dahi', 'yogurt', 'yoghurt']),
  Ingredient('paneer', 'Paneer', 'g', Aisle.dairy, shelfDays: 5, aliases: ['cottage cheese', 'cheese']),
  Ingredient('cream', 'Fresh cream', 'ml', Aisle.dairy, shelfDays: 5, aliases: ['cream', 'malai']),
  Ingredient('ghee', 'Ghee', 'tbsp', Aisle.dairy, basic: true, aliases: ['clarified butter']),
  // Dals and beans
  Ingredient('toor_dal', 'Toor dal', 'g', Aisle.dals, aliases: ['arhar dal', 'tur dal', 'lentil', 'pigeon pea']),
  Ingredient('rajma', 'Rajma', 'g', Aisle.dals, aliases: ['kidney beans', 'kidney bean', 'bean']),
  // Grains
  Ingredient('rice', 'Basmati rice', 'g', Aisle.grains, aliases: ['rice', 'chawal', 'basmati']),
  Ingredient('atta', 'Atta', 'g', Aisle.grains, aliases: ['wheat flour', 'whole wheat flour', 'flour']),
  Ingredient('sooji', 'Sooji', 'g', Aisle.grains, aliases: ['semolina', 'rava', 'suji']),
  Ingredient('sugar', 'Sugar', 'g', Aisle.grains, aliases: ['cheeni', 'shakkar']),
  Ingredient('cashew', 'Cashews', 'g', Aisle.grains, aliases: ['cashew', 'kaju', 'nut']),
  Ingredient('raisin', 'Raisins', 'g', Aisle.grains, aliases: ['raisin', 'kishmish']),
  // Spices and fat
  Ingredient('oil', 'Oil', 'tbsp', Aisle.spices, basic: true, aliases: ['cooking oil', 'mustard oil', 'sunflower oil', 'tel']),
  Ingredient('salt', 'Salt', 'tsp', Aisle.spices, basic: true, aliases: ['namak']),
  Ingredient('turmeric', 'Turmeric', 'tsp', Aisle.spices, basic: true, aliases: ['haldi']),
  Ingredient('chilli_powder', 'Red chilli powder', 'tsp', Aisle.spices, basic: true, aliases: ['lal mirch', 'chili powder']),
  Ingredient('coriander_powder', 'Coriander powder', 'tsp', Aisle.spices, basic: true, aliases: ['dhania powder']),
  Ingredient('cumin', 'Cumin seeds', 'tsp', Aisle.spices, basic: true, aliases: ['cumin', 'jeera', 'zeera']),
  Ingredient('garam_masala', 'Garam masala', 'tsp', Aisle.spices, basic: true),
  Ingredient('amchur', 'Amchur', 'tsp', Aisle.spices, basic: true, aliases: ['dry mango powder', 'mango powder']),
  Ingredient('dry_chilli', 'Dried red chillies', '', Aisle.spices, basic: true, aliases: ['dried chilli', 'sukhi lal mirch']),
  Ingredient('cardamom', 'Cardamom pods', '', Aisle.spices, basic: true, aliases: ['cardamom', 'elaichi']),
];

final Map<String, Ingredient> ingredients = {for (final i in _all) i.id: i};

const aisleNames = {
  Aisle.vegetables: 'Vegetables and herbs',
  Aisle.dairy: 'Dairy',
  Aisle.dals: 'Dals and beans',
  Aisle.grains: 'Grains and dry goods',
  Aisle.spices: 'Spices and fats',
};

/// Finds the ingredient a word refers to: "2 bhindi", "tamatar", "Yogurt".
/// Longer names win, so "dried red chillies" is not "red chilli powder".
Ingredient? matchIngredient(String text) {
  String norm(String s) => ' ${s.toLowerCase().replaceAll(RegExp('[^a-z ]'), ' ').replaceAll(RegExp(' +'), ' ').trim()} ';
  final hay = norm(text);
  if (hay.trim().isEmpty) return null;
  Ingredient? best;
  var length = 0;
  for (final i in _all) {
    for (final name in [i.name, i.id.replaceAll('_', ' '), ...i.aliases]) {
      final needle = norm(name);
      final hit = hay.contains(needle) ||
          hay.contains('${needle.trimRight()}s ') ||
          hay.contains('${needle.trimRight()}es ');
      if (hit && needle.length > length) {
        best = i;
        length = needle.length;
      }
    }
  }
  return best;
}
