import 'package:flutter/painting.dart';

import 'tokens.dart';

/// One flat colour per dish, for the plan and the labels.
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

Color dishTone(String dish) => _tones[dish] ?? Tone.line;

/// Text that is readable on [dishTone].
Color onDish(String dish) =>
    dishTone(dish).computeLuminance() > .24 ? Tone.tamarind : const Color(0xFFFFFFFF);
