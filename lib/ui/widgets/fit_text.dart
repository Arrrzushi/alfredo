import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

/// Sets a command as large as its space allows. The width axis does the
/// fitting: "Fluff the rice" stretches, a long one condenses, and both can be
/// read from across the kitchen.
class FitText extends StatelessWidget {
  const FitText(this.text, {super.key, this.max = 92, this.min = 30, this.color = Tone.tamarind, this.hug = false});

  final String text;
  final double max;
  final double min;
  final Color color;

  /// Takes only the height the words need.
  final bool hug;

  static final _cache = <(String, int, int, double, Color), TextStyle>{};

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final style = _cache.putIfAbsent(
        (text, box.maxWidth.round(), box.maxHeight.round(), max, color),
        () => _fit(box.biggest),
      );
      return Align(
        alignment: Alignment.centerLeft,
        heightFactor: hug ? 1 : null,
        child: Semantics(
          header: true,
          // Already as large as it can be.
          child: Text(text, textScaler: TextScaler.noScaling, style: style),
        ),
      );
    },
  );

  TextStyle _fit(Size box) {
    final longest = text.split(' ').reduce((a, b) => a.length >= b.length ? a : b);
    for (var size = max; size >= min; size -= 2) {
      for (final width in const [122.0, 112.0, 102.0, 92.0, 82.0, 75.0]) {
        // Narrow letters are only worth it at large sizes.
        final style = anek(size, weight: 760, width: width, height: .96, spacing: -size * .012, color: color);
        final word = TextPainter(text: TextSpan(text: longest, style: style), textDirection: TextDirection.ltr)..layout();
        if (word.width > box.width) continue;
        final all = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)
          ..layout(maxWidth: box.width);
        if (all.height <= box.height) return style;
      }
    }
    return anek(min, weight: 740, width: 78, height: 1, color: color);
  }
}
