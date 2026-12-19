import '../engine/dish.dart';
import '../engine/measure.dart';
import '../engine/menu.dart';
import 'ingredients.dart';

/// One thing read from a typed or spoken line.
class Entry {
  const Entry(this.ingredient, {this.amount, this.place, this.bestBefore});
  final Ingredient ingredient;

  /// In the ingredient's own unit. Null when the line did not say.
  final double? amount;
  final Place? place;
  final DateTime? bestBefore;

  String get text => amount == null || ingredient.basic
      ? ingredient.name
      : ingredient.unit.isEmpty
      ? '${formatNumber(amount!)} ${nameFor(ingredient, amount!).toLowerCase()}'
      : '${ingredient.name}, ${formatAmount(amount!, ingredient.unit)}';
}

const _days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
const _months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];

/// Reads "6 eggs, half a cabbage, 500 g chicken in the freezer, milk until
/// friday". Anything it does not know becomes a new ingredient, so nothing you
/// type is lost.
List<Entry> readPantryLine(String line, DateTime now) {
  final out = <Entry>[];
  for (final raw in line.split(RegExp(r'[,;\n]|\band\b(?! a (?:half|quarter))|\bplus\b'))) {
    final e = _one(raw, now);
    if (e != null) out.add(e);
  }
  return out;
}

Entry? _one(String raw, DateTime now) {
  var text = ' ${raw.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim()} ';
  if (text.trim().isEmpty) return null;

  Place? place;
  void where(RegExp r, Place p) {
    if (r.hasMatch(text)) {
      place = p;
      text = text.replaceAll(r, ' ');
    }
  }

  where(RegExp(r' (in|from) the freezer '), Place.freezer);
  where(RegExp(r' (in|from) the fridge '), Place.fridge);
  where(RegExp(r' (in|from) the (cupboard|pantry|larder) '), Place.cupboard);
  if (place == null && text.contains(' frozen ') && !text.contains(' peas ')) {
    place = Place.freezer;
    text = text.replaceFirst(' frozen ', ' ');
  }

  DateTime? by;
  final today = DateTime(now.year, now.month, now.day);
  final when = RegExp(r' (?:use by|best before|goes off|expires|until|till|by|before|for) (?:the )?([a-z0-9 /.]+?) $').firstMatch(text) ??
      RegExp(r' (tomorrow|today|in \d+ days?|\d+ days? left) $').firstMatch(text);
  if (when != null) {
    by = _date(when[1]!.trim(), today);
    if (by != null) text = '${text.substring(0, when.start)} ';
  }

  text = text.trim().replaceFirst(RegExp(r'^(some|the|my|about|around|i have|we have|got|there is|there are)\s+'), '');
  var (n, rest) = takeNumber(text);
  final (unit, name) = takeUnit(rest);
  rest = name.replaceFirst(RegExp(r'^of\s+'), '').trim();
  if (rest.isEmpty) return null;
  final hit = exactIngredient(unit == 'tin' && !rest.startsWith('tinned') ? 'tinned $rest' : rest) ?? exactIngredient(rest) ?? _loose(rest);
  // "250 ml" of something nobody has heard of is still 250 ml.
  final i = hit ?? inventIngredient(rest, unit: switch (unit) { 'g' || 'kg' || 'oz' || 'lb' => 'g', 'ml' || 'l' => 'ml', _ => '' });
  double? amount;
  if (n != null || unit != null) {
    n ??= 1;
    amount = convert(n, unit ?? (i.unit.isNotEmpty && i.each == null ? i.unit : ''), i) ?? (i.unit.isEmpty ? n : null);
    if (amount != null) {
      amount = i.unit.isEmpty ? (amount * 4).round() / 4 : amount.roundToDouble();
      if (amount <= 0) amount = null;
    }
  }
  return Entry(i, amount: amount?.clamp(0, 20000).toDouble(), place: place, bestBefore: by);
}

/// "cherry tomatoes on the vine": a known ingredient with words around it. Not
/// used when the extra word changes what it is.
Ingredient? _loose(String rest) {
  if (RegExp(r'\b(milk|flour|butter|sauce|oil|paste|powder|juice|soup|cake|chips|crackers|jam)\b').hasMatch(rest)) return null;
  return matchIngredient(rest);
}

DateTime? _date(String s, DateTime today) {
  if (s == 'today' || s == 'tonight') return today;
  if (s == 'tomorrow') return today.add(const Duration(days: 1));
  final inDays = RegExp(r'^(?:in )?(\d+) days?').firstMatch(s);
  if (inDays != null) return today.add(Duration(days: int.parse(inDays[1]!).clamp(0, 3650)));
  if (RegExp(r'^(?:a|next|1) week').hasMatch(s)) return today.add(const Duration(days: 7));
  for (final (i, d) in _days.indexed) {
    if (s == d || s == d.substring(0, 3) || s == 'next $d') {
      var add = (i + 1 - today.weekday) % 7;
      if (s.startsWith('next') && add < 7) add += add == 0 ? 7 : 0;
      return today.add(Duration(days: add));
    }
  }
  DateTime? on(int day, int month, [int? year]) {
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    var d = DateTime(year ?? today.year, month, day);
    if (year == null && d.isBefore(today.subtract(const Duration(days: 60)))) d = DateTime(today.year + 1, month, day);
    return d;
  }

  final named = RegExp(r'^(\d{1,2})(?:st|nd|rd|th)? ([a-z]{3})').firstMatch(s);
  if (named != null) return on(int.parse(named[1]!), _months.indexOf(named[2]!) + 1);
  final turned = RegExp(r'^([a-z]{3})[a-z]* (\d{1,2})').firstMatch(s);
  if (turned != null && _months.contains(turned[1])) return on(int.parse(turned[2]!), _months.indexOf(turned[1]!) + 1);
  final digits = RegExp(r'^(\d{1,2})[/.](\d{1,2})(?:[/.](\d{2,4}))?$').firstMatch(s);
  if (digits != null) {
    final y = digits[3] == null ? null : int.parse(digits[3]!);
    return on(int.parse(digits[1]!), int.parse(digits[2]!), y == null ? null : y < 100 ? 2000 + y : y);
  }
  return null;
}
