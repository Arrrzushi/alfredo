import 'package:flutter/widgets.dart';

/// A steel kitchen in daylight.
abstract final class Tone {
  /// The page: daylight on a steel counter.
  static const steel = Color(0xFFDEE4E7);

  /// Sheets and fields, a brighter sheet of the same metal.
  static const bright = Color(0xFFF1F5F6);

  /// Pressed-in areas and dividers.
  static const pressed = Color(0xFFC6D0D5);
  static const line = Color(0xFFB4C0C6);

  /// Secondary text. 5.6:1 on [steel].
  static const wet = Color(0xFF4A5860);

  /// Text.
  static const tamarind = Color(0xFF2E1A12);

  /// Heat, and the one thing to do next.
  static const turmeric = Color(0xFFF0AC12);
  static const turmericDeep = Color(0xFFD98A05);

  /// In the house, ready, done.
  static const leaf = Color(0xFF2A6336);

  /// Late or missing.
  static const chilli = Color(0xFFB3241A);
}

/// Anek Latin has a width axis from 75 to 125. Width does a job here: short
/// commands stretch, long ones condense, so each fills the same space.
TextStyle anek(
  double size, {
  double weight = 450,
  double width = 100,
  double? height,
  Color color = Tone.tamarind,
  double spacing = 0,
  bool tabular = false,
}) => TextStyle(
  fontFamily: 'Anek',
  fontFamilyFallback: const ['Anek Devanagari'],
  fontSize: size,
  height: height ?? (size >= 34 ? .98 : 1.32),
  color: color,
  letterSpacing: spacing,
  decoration: TextDecoration.none,
  leadingDistribution: TextLeadingDistribution.even,
  fontVariations: [FontVariation('wght', weight), FontVariation('wdth', width)],
  fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
);

TextStyle devanagari(
  double size, {
  double weight = 500,
  Color color = Tone.wet,
}) => TextStyle(
  fontFamily: 'Anek Devanagari',
  fontFamilyFallback: const ['Anek'],
  fontSize: size,
  height: 1.35,
  color: color,
  decoration: TextDecoration.none,
  leadingDistribution: TextLeadingDistribution.even,
  fontVariations: [FontVariation('wght', weight)],
);
