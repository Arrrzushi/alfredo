import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import 'controls.dart';

double _wave(double x) => math.sin(x) * .5 + math.sin(x * 2.3 + 1.7) * .3 + math.sin(x * 4.1 + .6) * .2;

/// A gas burner seen from above. Flames go out one by one, clockwise from the
/// top, so what still burns is the time that is left.
void paintBurner(
  Canvas canvas,
  Offset centre,
  double radius, {
  required double left,
  required double time,
  int ports = 44,
  double flame = .24,
  bool stand = false,
}) {
  final body = radius * (1 - flame);
  final inner = body - radius * .085;
  // Cast iron ring.
  canvas.drawCircle(
    centre + Offset(0, radius * .03),
    (body + inner) / 2,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = body - inner
      ..color = const Color(0x3325343C)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * .03),
  );
  canvas.drawCircle(
    centre,
    (body + inner) / 2,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = body - inner
      ..shader = ui.Gradient.linear(
        centre - Offset(radius * .6, radius * .8),
        centre + Offset(radius * .6, radius * .8),
        const [Color(0xFF6C5A50), Color(0xFF2E1A12), Color(0xFF1D0F0A)],
        [0, .5, 1],
      ),
  );

  if (stand) {
    // Cap and pan supports, so an empty burner still looks like one.
    canvas.drawCircle(
      centre,
      radius * .20,
      Paint()
        ..shader = ui.Gradient.linear(
          centre - Offset(radius * .16, radius * .2),
          centre + Offset(radius * .16, radius * .2),
          const [Color(0xFF6C5A50), Color(0xFF2E1A12)],
        ),
    );
    final bar = Paint()
      ..strokeWidth = radius * .075
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF2E1A12);
    for (var i = 0; i < 4; i++) {
      final a = math.pi / 4 + i * math.pi / 2;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(centre + d * radius * .36, centre + d * inner, bar);
    }
  }

  final lit = left.clamp(0.0, 1.0) * ports;
  for (var i = ports - 1; i >= 0; i--) {
    final a = -math.pi / 2 + (i + .5) / ports * math.pi * 2;
    final dir = Offset(math.cos(a), math.sin(a));
    final side = Offset(-dir.dy, dir.dx);
    final at = centre + dir * (body - radius * .03);
    canvas.drawCircle(centre + dir * (body - radius * .030), radius * .012, Paint()..color = const Color(0xFF0E0704));
    // The last flame dies down instead of vanishing.
    final here = (lit - (ports - 1 - i)).clamp(0.0, 1.0);
    if (here <= 0) continue;
    final flick = 1 + .30 * _wave(time * 6 + i * 2.4) + .12 * _wave(time * 13 + i * 4.3);
    final length = radius * flame * .80 * flick * (.35 + .65 * here);
    final wide = body * math.pi / ports * 1.12;
    final lean = side * radius * .022 * _wave(time * 3.1 + i * .7);
    Path tongue(double l, double w) {
      final tip = at + dir * l + lean;
      return Path()
        ..moveTo(at.dx - side.dx * w * .55, at.dy - side.dy * w * .55)
        ..cubicTo(
          at.dx - side.dx * w * 1.15 + dir.dx * l * .38,
          at.dy - side.dy * w * 1.15 + dir.dy * l * .38,
          tip.dx - side.dx * w * .22 - dir.dx * l * .24,
          tip.dy - side.dy * w * .22 - dir.dy * l * .24,
          tip.dx,
          tip.dy,
        )
        ..cubicTo(
          tip.dx + side.dx * w * .22 - dir.dx * l * .24,
          tip.dy + side.dy * w * .22 - dir.dy * l * .24,
          at.dx + side.dx * w * 1.15 + dir.dx * l * .38,
          at.dy + side.dy * w * 1.15 + dir.dy * l * .38,
          at.dx + side.dx * w * .55,
          at.dy + side.dy * w * .55,
        )
        ..close();
    }

    canvas.drawPath(
      tongue(length, wide),
      Paint()
        ..shader = ui.Gradient.linear(
          at,
          at + dir * length,
          const [Color(0xFFB3241A), Color(0xFFE4570F), Color(0xFFF3A60F)],
          [0, .34, 1],
        ),
    );
    canvas.drawPath(
      tongue(length * .58, wide * .55),
      Paint()..color = const Color(0xFFFFD75A).withValues(alpha: .92),
    );
  }
}

/// The time left on what your hands are doing.
class HeatRing extends StatefulWidget {
  const HeatRing({super.key, required this.left, required this.child, this.burning = true});

  /// Read every frame: 1 just started, 0 time is up.
  final double Function() left;
  final bool burning;
  final Widget child;

  @override
  State<HeatRing> createState() => _HeatRingState();
}

class _HeatRingState extends State<HeatRing> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((t) => _time.value = t.inMicroseconds / 1e6);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(HeatRing old) {
    super.didUpdateWidget(old);
    _sync();
    // Without motion the ring still has to show the right time.
    if (!_ticker.isActive) _time.value += .0001;
  }

  void _sync() {
    final run = widget.burning && !calm(context);
    if (run && !_ticker.isActive) _ticker.start();
    if (!run && _ticker.isActive) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: CustomPaint(painter: _RingPainter(widget.left, _time))),
        FractionallySizedBox(
          widthFactor: .56,
          heightFactor: .56,
          child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: widget.child)),
        ),
      ],
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.left, this.time) : super(repaint: time);
  final double Function() left;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) => paintBurner(
    canvas,
    size.center(Offset.zero),
    size.shortestSide / 2,
    left: left(),
    time: time.value,
  );

  @override
  bool shouldRepaint(_RingPainter old) => true;
}

/// Four burners. Light the ones you have.
class StovePicker extends StatelessWidget {
  const StovePicker({super.key, required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 1; i <= 4; i++)
        Expanded(
          child: Press(
            onPressed: () => onChanged(i),
            label: count(i),
            selected: value == i,
            excludeChild: true,
            radius: 16,
            give: .93,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  SizedBox(
                    height: 68,
                    width: 68,
                    child: CustomPaint(painter: _SmallBurner(i <= value)),
                  ),
                  Text('$i', style: anek(17, weight: value == i ? 780 : 500, color: i <= value ? Tone.tamarind : Tone.wet)),
                ],
              ),
            ),
          ),
        ),
    ],
  );

  static String count(int n) => n == 1 ? '1 burner' : '$n burners';
}

class _SmallBurner extends CustomPainter {
  const _SmallBurner(this.on);
  final bool on;

  @override
  void paint(Canvas canvas, Size size) => paintBurner(
    canvas,
    size.center(Offset.zero),
    size.shortestSide / 2,
    left: on ? 1 : 0,
    time: 1.3,
    ports: 24,
    flame: .26,
    stand: true,
  );

  @override
  bool shouldRepaint(_SmallBurner old) => old.on != on;
}
