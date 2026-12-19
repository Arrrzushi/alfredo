import 'package:flutter/painting.dart';

import '../../data/dishes.dart';
import '../../engine/dish.dart';
import '../table/food.dart';
import 'tokens.dart';

/// One flat colour per dish, for the plan and the labels. The first dishes have
/// one picked by eye, the others take theirs from the food.
const _tones = <String, Color>{
  'dal': Color(0xFFF0AC12),
  'rice': Color(0xFFFBF7EA),
  'phulka': Color(0xFFD9A867),
  'aloo_gobi': Color(0xFFE8CB56),
  'palak': Color(0xFF2F6B33),
  'bhindi': Color(0xFF8FA845),
  'rajma': Color(0xFF9A2A1C),
  'raita': Color(0xFFBFDDE0),
  'kachumber': Color(0xFFE2705A),
  'halwa': Color(0xFF9C5F2A),
};

Color dishTone(String id) {
  final picked = _tones[id];
  if (picked != null) return picked;
  final d = dishById[id];
  if (d == null) return Tone.line;
  final c = HSLColor.fromColor(Color(0xFF000000 | d.look.tone));
  // Food is brown more often than not. A label needs a little more colour.
  return c.withSaturation((c.saturation * 1.15).clamp(0, 1)).withLightness(c.lightness.clamp(.26, .95)).toColor();
}

/// Text that is readable on [dishTone].
Color onDish(String dish) => onTone(dishTone(dish));
Color onTone(Color c) => c.computeLuminance() > .24 ? Tone.tamarind : const Color(0xFFFFFFFF);

/// Which colour a dish throws onto the steel around it.
Color glowOf(Dish d) => foodGlow[d.id] ?? Color(0xFF000000 | d.look.tone);

/// Colours for dishes that are drawn side by side, such as in the plan. Two
/// stews are both brown on the plate, but their threads have to be told apart.
Map<String, Color> tonesFor(Iterable<String> ids) {
  final out = <String, Color>{};
  double apart(Color a, Color b) {
    final x = HSLColor.fromColor(a), y = HSLColor.fromColor(b);
    final hue = (x.hue - y.hue).abs();
    return (hue > 180 ? 360 - hue : hue) / 180 * 1.6 * (x.saturation * y.saturation) + (x.lightness - y.lightness).abs() * 1.5;
  }

  for (final id in ids) {
    final first = dishTone(id);
    final h = HSLColor.fromColor(first);
    final look = dishById[id]?.look;
    final choices = [
      first,
      if (look?.tone2 case final t?) Color(0xFF000000 | t),
      h.withLightness((h.lightness + .26).clamp(0, .88)).toColor(),
      h.withLightness((h.lightness - .20).clamp(.18, 1)).toColor(),
      for (final c in const [0xFFE8CB56, 0xFF8FA845, 0xFFE2705A, 0xFF2F6B33, 0xFFBFDDE0, 0xFF9A2A1C]) Color(c),
    ];
    double far(Color c) => out.values.fold(9.0, (d, o) => d < apart(c, o) ? d : apart(c, o));
    out[id] = choices.firstWhere((c) => far(c) > .24, orElse: () => choices.reduce((a, b) => far(a) >= far(b) ? a : b));
  }
  return out;
}
