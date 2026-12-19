/// Reading amounts the way people write them, and turning one measure into
/// another.
library;

import 'dish.dart';

const _words = {
  'zero': 0.0, 'a': 1.0, 'an': 1.0, 'one': 1.0, 'two': 2.0, 'three': 3.0, 'four': 4.0, 'five': 5.0, 'six': 6.0,
  'seven': 7.0, 'eight': 8.0, 'nine': 9.0, 'ten': 10.0, 'eleven': 11.0, 'twelve': 12.0, 'fifteen': 15.0,
  'twenty': 20.0, 'half': .5, 'quarter': .25, 'dozen': 12.0, 'couple': 2.0, 'few': 3.0, 'several': 4.0,
};
const _fractions = {'½': .5, '¼': .25, '¾': .75, '⅓': 1 / 3, '⅔': 2 / 3, '⅛': .125};

/// Takes a number off the front of [text]: "1½", "2 1/2", "half a dozen",
/// "2-3", "500g". Returns the number, if any, and what is left.
(double?, String) takeNumber(String text) {
  var rest = text.trim().toLowerCase();
  final digits = RegExp(r'^(\d+(?:[.,]\d+)?)?\s*([½¼¾⅓⅔⅛])').firstMatch(rest);
  if (digits != null) {
    final whole = double.tryParse((digits[1] ?? '0').replaceAll(',', '.')) ?? 0;
    return (whole + _fractions[digits[2]]!, rest.substring(digits.end).trim());
  }
  final mixed = RegExp(r'^(?:(\d+)\s+)?(\d+)\s*/\s*(\d+)(?![\d/])').firstMatch(rest);
  if (mixed != null && mixed[3] != '0') {
    return ((double.tryParse(mixed[1] ?? '0') ?? 0) + double.parse(mixed[2]!) / double.parse(mixed[3]!), rest.substring(mixed.end).trim());
  }
  final range = RegExp(r'^(\d+(?:\.\d+)?)\s*(?:-|–|to)\s*(\d+(?:\.\d+)?)').firstMatch(rest);
  if (range != null) {
    return ((double.parse(range[1]!) + double.parse(range[2]!)) / 2, rest.substring(range.end).trim());
  }
  final plain = RegExp(r'^\d+(?:[.,]\d+)?').firstMatch(rest);
  if (plain != null) {
    return (double.parse(plain[0]!.replaceAll(',', '.')), rest.substring(plain.end).replaceFirst(RegExp(r'^\s*x\s+'), '').trim());
  }
  double? n;
  while (true) {
    final w = RegExp(r'^([a-z]+)\b').firstMatch(rest);
    if (w == null) break;
    final v = _words[w[1]];
    if (v == null) {
      // "two and a half onions"
      if (n != null && w[1] == 'and' && RegExp(r'^and a (half|quarter)\b').hasMatch(rest)) {
        n += rest.startsWith('and a half') ? .5 : .25;
        rest = rest.replaceFirst(RegExp(r'^and a (half|quarter)\s*'), '');
      }
      break;
    }
    n = n == null ? v : (v == 1.0 && (w[1] == 'a' || w[1] == 'an') ? n : n * v);
    rest = rest.substring(w.end).trim();
    if (rest.startsWith('of ')) break;
  }
  return (n, rest);
}

/// The one spelling of each unit. 'tin', 'bunch' and the like are things you
/// count that stand for a weight.
const _units = {
  'g': ['g', 'gr', 'gm', 'gms', 'gram', 'grams'],
  'kg': ['kg', 'kgs', 'kilo', 'kilos', 'kilogram', 'kilograms'],
  'ml': ['ml', 'millilitre', 'millilitres', 'milliliter', 'milliliters'],
  'l': ['l', 'litre', 'litres', 'liter', 'liters'],
  'tsp': ['tsp', 'tsps', 'teaspoon', 'teaspoons'],
  'tbsp': ['tbsp', 'tbsps', 'tbs', 'tablespoon', 'tablespoons'],
  'cup': ['cup', 'cups'],
  'oz': ['oz', 'ounce', 'ounces'],
  'lb': ['lb', 'lbs', 'pound', 'pounds'],
  'pinch': ['pinch', 'pinches', 'dash', 'dashes'],
  'handful': ['handful', 'handfuls'],
  'tin': ['tin', 'tins', 'can', 'cans', 'jar', 'jars'],
  'bunch': ['bunch', 'bunches'],
  'bag': ['bag', 'bags', 'pack', 'packs', 'packet', 'packets', 'box', 'boxes'],
  'bottle': ['bottle', 'bottles', 'carton', 'cartons'],
  'head': ['head', 'heads', 'bulb', 'bulbs'],
  'loaf': ['loaf', 'loaves'],
  'clove': ['clove', 'cloves'],
  'slice': ['slice', 'slices'],
  '': ['piece', 'pieces', 'pc', 'pcs', 'whole', 'fillet', 'fillets', 'sheet', 'sheets', 'stick', 'sticks', 'count', 'unit', 'units', 'sprig', 'sprigs', 'leaf', 'leaves'],
};
final _unitOf = {for (final e in _units.entries) for (final w in e.value) w: e.key};

String? readUnit(String word) => _unitOf[word.trim().toLowerCase().replaceAll('.', '')];

/// Takes a unit off the front: "g of rice" gives ('g', 'rice').
(String?, String) takeUnit(String text) {
  final w = RegExp(r'^([a-z]+)\.?(?=\s|$)').firstMatch(text);
  final unit = w == null ? null : _unitOf[w[1]];
  // "can" and "leaf" alone are not units of anything.
  if (unit == null || text.substring(w!.end).trim().isEmpty) return (null, text);
  return (unit, text.substring(w.end).trim().replaceFirst(RegExp(r'^of\s+'), ''));
}

/// [amount] of [from] in the measure that [i] is kept in, or null when that
/// makes no sense, such as a litre of eggs.
double? convert(double amount, String from, Ingredient i) {
  if (from == i.unit) return amount;
  final each = i.each;
  // First to grams, where that is possible.
  final double? grams = switch (from) {
    'g' => amount,
    'kg' => amount * 1000,
    'oz' => amount * 28.35,
    'lb' => amount * 453.6,
    'ml' => amount * i.density,
    'l' => amount * 1000 * i.density,
    'tsp' => amount * 5 * i.density,
    'tbsp' => amount * 15 * i.density,
    'cup' => amount * 240 * i.density,
    'pinch' => amount * .6 * i.density,
    'handful' => amount * 30,
    'tin' => amount * (each ?? 240),
    'bunch' => each == null ? null : amount * (each < 60 ? each : 1),
    'bag' => amount * (i.unit.isEmpty ? (each ?? 100) * 6 : 250),
    'bottle' => amount * 1000,
    'head' => i.id == 'garlic' ? amount * 10 * 4 : each == null ? null : amount * each,
    'loaf' => i.id == 'bread' ? amount * 16 * 35 : null,
    '' || 'clove' || 'slice' => i.unit.isEmpty ? null : each == null ? null : amount * each,
    _ => null,
  };
  switch (i.unit) {
    case '':
      if (from == 'clove' || from == 'slice' || from == 'head' && i.id != 'garlic') return amount;
      return grams == null || each == null ? null : grams / each;
    case 'g':
      return grams;
    case 'ml':
      return grams == null ? null : grams / i.density;
    case 'tsp' || 'tbsp':
      final spoon = i.unit == 'tsp' ? 5 : 15;
      if (from == 'tsp') return amount * 5 / spoon;
      if (from == 'tbsp') return amount * 15 / spoon;
      return grams == null ? null : grams / i.density / spoon;
  }
  return null;
}
