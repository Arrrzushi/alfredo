import 'package:flutter/widgets.dart';

import '../../engine/dish.dart';
import '../table/cloth.dart';
import '../theme/tokens.dart';
import 'controls.dart';
import 'icons.dart';

/// One thing you can switch on or off, with a picture when there is one.
class Choice extends StatelessWidget {
  const Choice(this.text, {super.key, required this.on, required this.onPressed, this.picture, this.fill = Tone.bright, this.single = false});

  final String text;
  final bool on;
  final VoidCallback onPressed;
  final Widget? picture;
  final Color fill;

  /// One of a set, rather than a box to tick.
  final bool single;

  @override
  Widget build(BuildContext context) => Press(
    onPressed: onPressed,
    label: text,
    selected: single ? on : null,
    checked: single ? null : on,
    excludeChild: true,
    radius: 22,
    give: .95,
    child: AnimatedContainer(
      duration: Duration(milliseconds: calm(context) ? 0 : 160),
      constraints: const BoxConstraints(minHeight: 44),
      padding: EdgeInsets.fromLTRB(picture == null ? 15 : 6, 5, 15, 5),
      decoration: BoxDecoration(color: on ? Tone.tamarind : fill, borderRadius: BorderRadius.circular(22)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (picture != null) ...[picture!, const SizedBox(width: 9)],
          Flexible(child: Text(text, style: anek(16.5, weight: 600, width: 96, height: 1.15, color: on ? Tone.bright : Tone.tamarind))),
          if (on && !single) ...[const SizedBox(width: 7), const GlyphIcon(Glyph.check, size: 16, color: Tone.turmeric, weight: 3.2)],
        ],
      ),
    ),
  );
}

/// A round piece of a kitchen's tablecloth.
class Swatch extends StatelessWidget {
  const Swatch(this.cuisine, {super.key, this.size = 32});
  final Cuisine cuisine;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ClipOval(child: RepaintBoundary(child: CustomPaint(painter: ClothPainter(cuisine, scale: size / 78)))),
  );
}

/// A few options in a pressed steel tray, with a marker that slides.
class Slots<T> extends StatelessWidget {
  const Slots({super.key, required this.options, required this.value, required this.onChanged, required this.label, this.height = 48});

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  final String label;
  final double height;

  @override
  Widget build(BuildContext context) {
    final at = options.indexWhere((o) => o.$1 == value);
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    return Semantics(
      container: true,
      label: label,
      child: Container(
        height: height * (scale > 1.2 ? 1.25 : 1),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: Tone.pressed, borderRadius: BorderRadius.circular(14)),
        child: Stack(
          children: [
            if (at >= 0)
              AnimatedAlign(
                duration: Duration(milliseconds: calm(context) ? 0 : 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment(options.length == 1 ? 0 : -1 + 2 * at / (options.length - 1), 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / options.length,
                  heightFactor: 1,
                  child: DecoratedBox(decoration: BoxDecoration(color: Tone.bright, borderRadius: BorderRadius.circular(11))),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (v, text) in options)
                  Expanded(
                    child: Press(
                      onPressed: () => onChanged(v),
                      label: text,
                      selected: v == value,
                      excludeChild: true,
                      radius: 11,
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(text, maxLines: 1, style: anek(16.5, weight: v == value ? 720 : 540, width: 92, height: 1.1, color: v == value ? Tone.tamarind : Tone.wet)),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
