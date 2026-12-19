import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../data/ingredients.dart';
import '../../state/kitchen.dart';
import '../table/art.dart';
import '../table/food.dart';
import '../table/table_painter.dart';
import '../theme/tokens.dart';
import 'controls.dart';

/// The masala dabba: seven small bowls in a round steel box. Tap one when it
/// runs out, tap it again when it is filled.
class SpiceBox extends StatelessWidget {
  const SpiceBox({super.key});

  static const order = ['turmeric', 'chilli_powder', 'coriander_powder', 'cumin', 'garam_masala', 'amchur', 'salt'];
  static const _english = {
    'turmeric': 'Turmeric',
    'chilli_powder': 'Chilli',
    'coriander_powder': 'Coriander',
    'cumin': 'Cumin',
    'garam_masala': 'Garam masala',
    'amchur': 'Mango powder',
    'salt': 'Salt',
  };
  static const _hindi = {
    'turmeric': 'Haldi',
    'chilli_powder': 'Lal mirch',
    'coriander_powder': 'Dhania',
    'cumin': 'Jeera',
    'garam_masala': 'Garam masala',
    'amchur': 'Amchur',
    'salt': 'Namak',
  };

  static Offset seat(int i) {
    if (i == 6) return Offset.zero;
    final a = -math.pi / 2 + i * math.pi / 3;
    return Offset(math.cos(a), math.sin(a)) * .578;
  }

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final short = k.hindi ? _hindi : _english;
    return LayoutBuilder(
      builder: (context, box) {
        final side = math.min(box.maxWidth, 360.0);
        final r = side / 2;
        final small = side * .139;
        return Center(
          child: SizedBox.square(
            dimension: side,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const RepaintBoundary(child: CustomPaint(painter: _BoxPainter())),
                for (final (i, id) in order.indexed)
                  Positioned.fromRect(
                    rect: Rect.fromCircle(center: Offset(r, r) + seat(i) * r, radius: small),
                    child: Press(
                      onPressed: () => k.inPantry(id) == null ? k.put(id) : k.takeOut(id),
                      label: '${short[id]}, ${ingredients[id]!.name}',
                      checked: k.inPantry(id) != null,
                      excludeChild: true,
                      radius: small,
                      give: .93,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: k.inPantry(id) == null ? 0 : 1),
                        duration: Duration(milliseconds: calm(context) ? 0 : 420),
                        curve: Curves.easeOutCubic,
                        builder: (context, level, child) => CustomPaint(
                          painter: _SpicePainter(id, i, level, MediaQuery.devicePixelRatioOf(context)),
                          child: child,
                        ),
                        child: Center(
                          child: SizedBox(
                            width: small * 1.45,
                            child: Text(
                              short[id]!,
                              textAlign: TextAlign.center,
                              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                              style: anek(
                                side * .0425,
                                weight: 760,
                                width: 84,
                                height: 1.02,
                                color: k.inPantry(id) != null && (id == 'chilli_powder' || id == 'garam_masala' || id == 'cumin')
                                    ? const Color(0xFFFFFFFF)
                                    : Tone.tamarind,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BoxPainter extends CustomPainter {
  const _BoxPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    canvas.translate(r, r);
    canvas.drawCircle(
      Offset(r * .02, r * .05),
      r * .97,
      Paint()
        ..color = const Color(0x5025343C)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .04),
    );
    final small = size.width * .139 / r;
    final shader = TableArt.instance.katoriShader(-77, r * .985, const Offset(.1, .1), 0, const Color(0xFFFFFFFF), .4);
    if (shader != null) {
      canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: r), Paint()..shader = shader);
    } else {
      canvas.drawCircle(Offset.zero, r * .985, Paint()..shader = TableArt.steelFallback(r, Offset.zero));
    }
    // A flat floor for the bowls to stand on.
    canvas.drawCircle(Offset.zero, r * .895, Paint()..color = const Color(0xFF7F8C93));
    canvas.drawCircle(
      Offset.zero,
      r * .895,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(.25, .4),
          colors: [Color(0xFFAFBABF), Color(0xFF8A979E), Color(0xFF5F6C74)],
          stops: [0, .62, 1],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r * .895)),
    );
    for (var i = 0; i < 7; i++) {
      canvas.drawCircle(
        SpiceBox.seat(i) * r + Offset(r * .018, r * .032),
        small * r * 1.02,
        Paint()
          ..color = const Color(0x8A1A252B)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .028),
      );
    }
  }

  @override
  bool shouldRepaint(_BoxPainter old) => false;
}

class _SpicePainter extends CustomPainter {
  const _SpicePainter(this.id, this.slot, this.level, this.ratio);
  final String id;
  final int slot;
  final double level;
  final double ratio;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    canvas.translate(r, r);
    paintKatori(
      canvas,
      r,
      Offset.zero,
      slot: 7000 + slot,
      level: level * .9,
      glow: spiceTones[id]!.$2,
      food: level > 0 ? TableArt.instance.spice(id, r * 2 * ratio) : null,
      turn: slot / 7,
    );
  }

  @override
  bool shouldRepaint(_SpicePainter old) => old.level != level || old.ratio != ratio;
}
