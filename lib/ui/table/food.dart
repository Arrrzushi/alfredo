import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'art.dart';

/// Food fills a round bowl, or lies on a plate with an edge of its own.
enum Lie { bowl, plate }

/// Paints one dish into a unit circle scaled to [r] pixels.
///
/// The soft base comes from the food shader. Beans, florets, paneer, rice and
/// the garnish are drawn here, each with the same light from the upper left.
class FoodPainter {
  FoodPainter(this.canvas, this.r, this.art, int seed, {this.lie = Lie.bowl}) : _rnd = math.Random(seed);

  /// What holds the food in.
  final Lie lie;

  final Canvas canvas;
  final double r;
  final TableArt art;
  final math.Random _rnd;

  static const light = Offset(-.58, -.81);

  double rnd(double a, double b) => a + (b - a) * _rnd.nextDouble();

  Offset spot(double within) {
    final a = rnd(0, math.pi * 2);
    return Offset(math.cos(a), math.sin(a)) * within * math.sqrt(_rnd.nextDouble());
  }

  /// Points spread over the disc without landing on each other.
  List<Offset> scatter(int n, double within, double gap) {
    final out = <Offset>[];
    for (var i = 0; i < n * 40 && out.length < n; i++) {
      final p = spot(within);
      if (out.every((o) => (o - p).distance > gap)) out.add(p);
    }
    return out;
  }

  static Color shade(Color c, double by) =>
      by >= 0 ? Color.lerp(c, const Color(0xFFFFFFFF), by)! : Color.lerp(c, const Color(0xFF1A0D06), -by)!;

  // ---- Bases -------------------------------------------------------------

  void base(
    int kind,
    double seed,
    Color low,
    Color high, {
    Color oil = const Color(0xFFD97A0A),
    double oilAmount = 0,
    double gloss = 1,
    double size = 1,
    Offset at = Offset.zero,
    bool? own,
  }) {
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    final radius = r * size;
    final edge = own ?? lie == Lie.plate ? 1 : 0;
    if (edge == 1) {
      canvas.drawCircle(
        -light * radius * .035,
        radius * .95,
        Paint()
          ..color = const Color(0xFF1C0B04).withValues(alpha: .42)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * .035),
      );
    }
    final shader = art.foodShader(kind, seed, radius, low, high, oil, oilAmount, gloss, edge: edge);
    final paint = Paint();
    if (shader != null) {
      paint.shader = shader;
    } else {
      paint.shader = RadialGradient(
        center: const Alignment(-.3, -.4),
        colors: [high, Color.lerp(low, high, .4)!, low],
        stops: const [0, .6, 1],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius));
    }
    if (shader != null) {
      canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: radius * 1.01), paint);
    } else {
      canvas.drawCircle(Offset.zero, radius, paint);
    }
    canvas.restore();
  }

  // ---- Solid pieces ------------------------------------------------------

  /// A closed smooth path through [pts].
  Path smooth(List<Offset> pts) {
    final path = Path();
    final n = pts.length;
    Offset mid(int i) => (pts[i % n] + pts[(i + 1) % n]) / 2;
    path.moveTo(mid(0).dx, mid(0).dy);
    for (var i = 1; i <= n; i++) {
      final c = pts[i % n];
      final m = mid(i);
      path.quadraticBezierTo(c.dx, c.dy, m.dx, m.dy);
    }
    return path..close();
  }

  Path blob(double size, {int corners = 7, double wobble = .18, double stretch = 1}) {
    final turn = rnd(0, 6.28);
    return smooth([
      for (var i = 0; i < corners; i++)
        () {
          final a = turn + i / corners * math.pi * 2;
          final d = size * (1 + rnd(-wobble, wobble));
          return Offset(math.cos(a) * d * stretch, math.sin(a) * d) * r;
        }(),
    ]);
  }

  /// Draws a solid with a shadow, light across it and a wet highlight.
  void piece(
    Path path,
    Offset at,
    double turn,
    Color color, {
    double depth = .03,
    double contrast = .30,
    double wet = .5,
    double shadow = .45,
    Color? edge,
  }) {
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    final box = path.getBounds();
    if (shadow > 0) {
      canvas.save();
      canvas.translate(-light.dx * depth * r, -light.dy * depth * r);
      canvas.rotate(turn);
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF1C0B04).withValues(alpha: shadow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, depth * r * .55),
      );
      canvas.restore();
    }
    canvas.rotate(turn);
    // The light stays put while the piece turns.
    final c = math.cos(-turn), s = math.sin(-turn);
    final dir = Offset(light.dx * c - light.dy * s, light.dx * s + light.dy * c);
    final reach = box.longestSide * .6;
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(
          box.center + dir * reach,
          box.center - dir * reach,
          [shade(color, contrast * .75), color, shade(color, -contrast * 1.1)],
          [0, .45, 1],
        ),
    );
    if (edge != null) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .012
          ..color = edge,
      );
    }
    if (wet > 0) {
      canvas.save();
      canvas.clipPath(path);
      canvas.drawOval(
        Rect.fromCenter(
          center: box.center + dir * box.shortestSide * .24,
          width: box.width * .34,
          height: box.height * .24,
        ),
        Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: wet)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, box.shortestSide * .07),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  Path _bean(double size) {
    final s = size * r;
    return Path()
      ..moveTo(-s, .02 * s)
      ..cubicTo(-1.05 * s, -.62 * s, -.35 * s, -.70 * s, 0, -.60 * s)
      ..cubicTo(.38 * s, -.70 * s, 1.08 * s, -.55 * s, s, .06 * s)
      ..cubicTo(.95 * s, .52 * s, .48 * s, .46 * s, .28 * s, .24 * s)
      ..cubicTo(.12 * s, .08 * s, -.14 * s, .08 * s, -.28 * s, .24 * s)
      ..cubicTo(-.50 * s, .50 * s, -.95 * s, .48 * s, -s, .02 * s)
      ..close();
  }

  void bean(Offset at, double size, Color color, {double wet = .75}) =>
      piece(_bean(size), at, rnd(0, 6.28), color, depth: .035, contrast: .34, wet: wet);

  void cube(Offset at, double size, Color top, Color side, {Color? scorch}) {
    final turn = rnd(-.7, .7);
    final w = size * r;
    final h = size * r * rnd(.82, 1.05);
    final face = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        Radius.circular(w * .16),
      ));
    // A thicker block underneath gives it a side.
    piece(face, at + const Offset(.020, .030), turn, side, depth: .045, contrast: .1, wet: 0, shadow: .55);
    piece(face, at, turn, top, depth: .01, contrast: .14, wet: .25, shadow: 0);
    if (scorch != null) {
      canvas.save();
      canvas.translate(at.dx * r, at.dy * r);
      canvas.rotate(turn);
      canvas.clipPath(face);
      for (var i = 0; i < 3; i++) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(rnd(-.4, .4) * w, rnd(-.4, .4) * h),
            width: w * rnd(.25, .6),
            height: h * rnd(.12, .3),
          ),
          Paint()
            ..color = scorch.withValues(alpha: .42)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .06),
        );
      }
      canvas.restore();
    }
  }

  void potato(Offset at, double size) {
    final color = Color.lerp(const Color(0xFFEFC24B), const Color(0xFFD99A25), rnd(0, 1))!;
    final path = blob(size, corners: 5, wobble: .14, stretch: rnd(1.0, 1.35));
    final turn = rnd(0, 6.28);
    piece(path, at, turn, color, depth: .05, contrast: .28, wet: .35, shadow: .55, edge: const Color(0xFFB8741A).withValues(alpha: .55));
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    canvas.clipPath(path);
    for (var i = 0; i < 6; i++) {
      canvas.drawCircle(
        Offset(rnd(-1, 1), rnd(-1, 1)) * size * r,
        size * r * rnd(.04, .16),
        Paint()
          ..color = const Color(0xFF8A4A10).withValues(alpha: .40)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * r * .06),
      );
    }
    canvas.restore();
  }

  void floret(Offset at, double size) {
    final turn = rnd(0, 6.28);
    final out = Offset(math.cos(turn), math.sin(turn));
    final side = Offset(-out.dy, out.dx);
    // A short cut stalk shows on one side.
    final stalk = smooth([
      (out * -1.02 + side * .20) * size * r,
      (out * -1.06 - side * .22) * size * r,
      (out * -.2 - side * .46) * size * r,
      (out * .3) * size * r,
      (out * -.2 + side * .46) * size * r,
    ]);
    piece(stalk, at, 0, const Color(0xFFE3CC7C), depth: .05, contrast: .28, wet: .12, shadow: .55);
    // One solid head first, so no gravy shows between the buds.
    final centre = at + out * size * .12;
    piece(blob(size * .74, corners: 9, wobble: .10), centre, 0, const Color(0xFFCF9A35), depth: .06, contrast: .34, wet: 0, shadow: .62);
    final buds = <(double, Offset)>[
      for (var i = 0; i < 46; i++)
        () {
          final a = rnd(0, 6.28);
          final d = math.sqrt(_rnd.nextDouble());
          return (d, Offset(math.cos(a), math.sin(a)) * d * .70);
        }(),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    for (final (d, o) in buds) {
      // The head is a dome: brighter towards the window, browned at the edge.
      final lit = .58 + (o.dx * light.dx + o.dy * light.dy) * .42 + (1 - d) * .20 + rnd(-.08, .08);
      final c = Color.lerp(const Color(0xFFB9791F), const Color(0xFFFDF0BE), lit.clamp(0, 1))!;
      final bud = size * rnd(.13, .20) * (1.12 - d * .3);
      final p = (centre + o * size) * r;
      canvas.drawCircle(p + Offset(bud, bud * 1.5) * r * .22, bud * r, Paint()..color = const Color(0xFF6E430C).withValues(alpha: .45));
      canvas.drawCircle(p, bud * r, Paint()..color = c);
      canvas.drawCircle(p + light * bud * r * .30, bud * r * .48, Paint()..color = Color.lerp(c, const Color(0xFFFFFCEA), .6)!);
    }
    if (_rnd.nextDouble() < .7) {
      canvas.drawCircle(
        (centre + side * rnd(-.4, .4) * size) * r,
        size * r * .24,
        Paint()
          ..color = const Color(0xFF6E3708).withValues(alpha: .42)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * r * .13),
      );
    }
  }

  void okra(Offset at, double size) {
    final turn = rnd(0, 6.28);
    final green = Color.lerp(const Color(0xFF567F25), const Color(0xFF2F5A18), rnd(0, 1))!;
    Path star(double s, double pinch) => smooth([
      for (var i = 0; i < 10; i++)
        Offset(math.cos(i * math.pi / 5), math.sin(i * math.pi / 5)) * s * r * (i.isEven ? 1 : pinch),
    ]);
    piece(star(size, .88), at, turn, green, depth: .045, contrast: .34, wet: .25, shadow: .55);
    piece(star(size * .74, .86), at, turn, const Color(0xFFC9CF86), depth: .01, contrast: .16, wet: 0, shadow: 0);
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    for (var i = 0; i < 5; i++) {
      final a = i * math.pi * 2 / 5;
      final o = Offset(math.cos(a), math.sin(a)) * size * r;
      canvas.drawLine(
        o * .08,
        o * .64,
        Paint()
          ..color = const Color(0xFF7F9440).withValues(alpha: .7)
          ..strokeWidth = size * r * .07,
      );
      final b = a + math.pi / 5;
      final seed = Offset(math.cos(b), math.sin(b)) * size * r * .38;
      canvas.drawCircle(seed, size * r * .135, Paint()..color = const Color(0xFF6E6A2C));
      canvas.drawCircle(seed + light * size * r * .03, size * r * .10, Paint()..color = const Color(0xFFF3EBC4));
    }
    // Browned rim.
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: size * r * .80),
      rnd(0, 6),
      rnd(.8, 2.2),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = size * r * .16
        ..color = const Color(0xFF4A2A0C).withValues(alpha: .50),
    );
    canvas.restore();
  }

  void okraFinger(Offset at, double size) {
    final s = size * r;
    final path = Path()
      ..moveTo(-s, 0)
      ..cubicTo(-s * .9, -s * .42, s * .3, -s * .36, s, 0)
      ..cubicTo(s * .3, s * .36, -s * .9, s * .42, -s, 0)
      ..close();
    final turn = rnd(0, 6.28);
    piece(path, at, turn, const Color(0xFF47721E), depth: .05, contrast: .36, wet: .45, shadow: .55);
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    for (final y in [-.14, .10]) {
      canvas.drawPath(
        Path()
          ..moveTo(-s * .85, s * y * .6)
          ..quadraticBezierTo(0, s * y * 1.7, s * .85, 0),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * .05
          ..color = const Color(0xFF223F0E).withValues(alpha: .55),
      );
    }
    canvas.restore();
  }

  void onionSlice(Offset at, double size, {Color tone = const Color(0xFFD9A06A)}) {
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(rnd(0, 6.28));
    final s = size * r;
    final path = Path()
      ..moveTo(-s, s * .25)
      ..quadraticBezierTo(0, -s * .85, s, s * .25);
    Paint line(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * w
      ..color = c;
    canvas.drawPath(
      path.shift(Offset(s * .08, s * .10)),
      line(const Color(0xFF1C0B04).withValues(alpha: .4), .26)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .06),
    );
    canvas.drawPath(path, line(shade(tone, -.25), .25));
    canvas.drawPath(path, line(tone, .18));
    canvas.drawPath(path.shift(Offset(0, -s * .03)), line(shade(tone, .5).withValues(alpha: .8), .05));
    canvas.restore();
  }

  void leaf(Offset at, double size, {Color color = const Color(0xFF3F8A2B)}) {
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(rnd(0, 6.28));
    final s = size * r;
    final c = Color.lerp(color, const Color(0xFF6CB03A), rnd(0, .5))!;
    Path lobe() => Path()
      ..moveTo(0, 0)
      ..cubicTo(-s * .50, -s * .18, -s * .62, -s * .62, -s * .34, -s * .72)
      ..cubicTo(-s * .30, -s * .95, -s * .06, -s * .86, 0, -s)
      ..cubicTo(s * .08, -s * .84, s * .32, -s * .94, s * .36, -s * .70)
      ..cubicTo(s * .62, -s * .58, s * .48, -s * .16, 0, 0)
      ..close();
    final p = lobe();
    for (final (turn, scale) in [(-1.05, .82), (1.05, .82), (0.0, 1.0)]) {
      canvas.save();
      canvas.rotate(turn);
      canvas.scale(scale);
      canvas.drawPath(
        p.shift(Offset(s * .05, s * .09)),
        Paint()
          ..color = const Color(0xFF0F1A06).withValues(alpha: .38)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .06),
      );
      canvas.drawPath(
        p,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(-s * .5, -s * .9),
            Offset(s * .5, 0),
            [shade(c, .28), c, shade(c, -.32)],
            [0, .5, 1],
          ),
      );
      canvas.drawLine(
        Offset.zero,
        Offset(0, -s * .74),
        Paint()
          ..strokeWidth = s * .04
          ..color = shade(c, .45).withValues(alpha: .7),
      );
      canvas.restore();
    }
    canvas.drawLine(
      Offset.zero,
      Offset(s * .10, s * .62),
      Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * .10
        ..color = shade(c, -.05),
    );
    canvas.restore();
  }

  void coriander(int n, double within, {double size = .10}) {
    for (final p in scatter(n, within, size * 1.5)) {
      leaf(p, size * rnd(.75, 1.2));
    }
    for (var i = 0; i < n * 3; i++) {
      canvas.drawCircle(
        spot(within + .08) * r,
        r * rnd(.006, .014),
        Paint()..color = const Color(0xFF3E7A26).withValues(alpha: .9),
      );
    }
  }

  void seeds(int n, double within, {Color color = const Color(0xFF6B3F16), double size = .035}) {
    for (var i = 0; i < n; i++) {
      final at = spot(within) * r;
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(rnd(0, 6.28));
      final box = Rect.fromCenter(center: Offset.zero, width: size * r * rnd(1.4, 2), height: size * r * .55);
      canvas.drawOval(box.shift(Offset(r * .006, r * .010)), Paint()..color = const Color(0x66140803));
      canvas.drawOval(box, Paint()..color = Color.lerp(color, const Color(0xFF3A1E0A), rnd(0, .6))!);
      canvas.drawLine(
        Offset(-box.width * .3, -box.height * .12),
        Offset(box.width * .3, -box.height * .12),
        Paint()
          ..strokeWidth = r * .005
          ..color = const Color(0xFFE0B070).withValues(alpha: .8),
      );
      canvas.restore();
    }
  }

  void dryChilli(Offset at, double size, double turn) {
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    final s = size * r;
    final path = Path()
      ..moveTo(-s * .95, -s * .05)
      ..cubicTo(-s * .80, -s * .34, -s * .20, -s * .34, s * .25, -s * .12)
      ..cubicTo(s * .60, s * .06, s * .85, s * .22, s * 1.05, s * .10)
      ..cubicTo(s * .90, s * .42, s * .45, s * .36, s * .10, s * .18)
      ..cubicTo(-s * .25, s * .06, -s * .75, s * .30, -s * .95, -s * .05)
      ..close();
    canvas.drawPath(
      path.shift(Offset(s * .08, s * .14)),
      Paint()
        ..color = const Color(0xFF1C0B04).withValues(alpha: .5)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .08),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, -s * .35),
          Offset(0, s * .40),
          const [Color(0xFFD23A22), Color(0xFF9B1710), Color(0xFF4E0906)],
          [0, .45, 1],
        ),
    );
    Paint glint(double a, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * w
      ..color = const Color(0xFFFFD9C8).withValues(alpha: a);
    canvas.drawPath(
      Path()
        ..moveTo(-s * .68, -s * .12)
        ..quadraticBezierTo(-s * .15, -s * .28, s * .28, s * .0),
      glint(.75, .05),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-s * .4, s * .06)
        ..quadraticBezierTo(0, -s * .02, s * .6, s * .24),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .03
        ..color = const Color(0xFF3A0604).withValues(alpha: .6),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-s * .90, -s * .04)
        ..quadraticBezierTo(-s * 1.15, -s * .06, -s * 1.32, -s * .28),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * .11
        ..color = const Color(0xFF8A6A2E),
    );
    canvas.restore();
  }

  /// A cut cube seen from above: four uneven sides with soft corners.
  void dice(Offset at, double size, Color fill, {Color? skin}) {
    final s = size * r;
    Offset corner(double x, double y) => Offset((x + rnd(-.16, .16)) * s, (y + rnd(-.16, .16)) * s);
    final pts = [corner(-.9, -.8), corner(.9, -.8), corner(.9, .8), corner(-.9, .8)];
    final path = Path();
    for (var i = 0; i < 4; i++) {
      final a = pts[i], b = pts[(i + 1) % 4], c = pts[(i + 2) % 4];
      final from = Offset.lerp(a, b, .22)!, to = Offset.lerp(a, b, .78)!, after = Offset.lerp(b, c, .22)!;
      i == 0 ? path.moveTo(from.dx, from.dy) : path.lineTo(from.dx, from.dy);
      path.lineTo(to.dx, to.dy);
      path.quadraticBezierTo(b.dx, b.dy, after.dx, after.dy);
    }
    path.close();
    final turn = rnd(0, 6.28);
    // The side of the cube, then its top.
    piece(path, at + const Offset(.012, .020), turn, shade(fill, -.34), depth: .03, contrast: .1, wet: 0, shadow: .55);
    piece(path, at, turn, fill, depth: .01, contrast: .20, wet: .42, shadow: 0);
    if (skin != null) {
      canvas.save();
      canvas.translate(at.dx * r, at.dy * r);
      canvas.rotate(turn);
      canvas.clipPath(path);
      canvas.drawRect(Rect.fromLTWH(-s * 1.5, s * .48, s * 3, s), Paint()..color = skin);
      canvas.restore();
    }
  }

  void lemonWedge(Offset at, double size, double turn) {
    final s = size * r;
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    Path half(double k) => Path()
      ..moveTo(-s * k, 0)
      ..arcToPoint(Offset(s * k, 0), radius: Radius.circular(s * k), clockwise: false)
      ..close();
    canvas.drawPath(
      half(1).shift(Offset(s * .06, s * .12)),
      Paint()
        ..color = const Color(0x77180C04)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .08),
    );
    canvas.drawPath(half(1), Paint()..color = const Color(0xFFE9C21B));
    canvas.drawPath(half(.90), Paint()..color = const Color(0xFFFBF3C4));
    for (var i = 0; i < 4; i++) {
      final a = math.pi * (i + .5) / 4;
      canvas.save();
      canvas.rotate(a - math.pi / 2);
      canvas.drawPath(
        smooth([
          Offset(0, s * .06),
          Offset(-s * .10, s * .16),
          Offset(-s * .30, s * .72),
          Offset(0, s * .86),
          Offset(s * .30, s * .72),
          Offset(s * .10, s * .16),
        ]),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, 0),
            Offset(0, s),
            const [Color(0xFFFFF09A), Color(0xFFF2CF3B)],
          ),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  void garlic(int n, double within) {
    for (final p in scatter(n, within, .12)) {
      piece(
        blob(.045, corners: 6, wobble: .12, stretch: 1.5),
        p,
        rnd(0, 6.28),
        Color.lerp(const Color(0xFFF1C465), const Color(0xFFC27A1E), rnd(0, 1))!,
        depth: .02,
        contrast: .25,
        wet: .4,
      );
    }
  }

  // ---- Rice --------------------------------------------------------------

  void rice({int grains = 1500, Color dark = const Color(0xFF98876A), Color pale = const Color(0xFFFFFCF0), double size = 1, bool bed = true, double plump = 1}) {
    if (bed) {
      canvas.drawCircle(
        Offset(r * .03, r * .05),
        r * .93 * size,
        Paint()
          ..color = const Color(0x66101418)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .05),
      );
    }
    final edge = [for (var i = 0; i < 18; i++) rnd(.86, .97) * size];
    double edgeAt(double a) {
      final f = (a / (math.pi * 2) % 1) * 18;
      final i = f.floor();
      return ui.lerpDouble(edge[i % 18], edge[(i + 1) % 18], f - i)!;
    }

    final under = smooth([
      for (var i = 0; i < 36; i++)
        () {
          final a = i / 36 * math.pi * 2;
          return Offset(math.cos(a), math.sin(a)) * edgeAt(a) * .94 * r;
        }(),
    ]);
    if (bed) canvas.drawPath(under, Paint()..color = Color.lerp(dark, pale, .16)!);

    final all = <(double, Offset)>[];
    for (var i = 0; i < grains; i++) {
      final a = rnd(0, math.pi * 2);
      final d = math.sqrt(_rnd.nextDouble()) * edgeAt(a);
      all.add((d, Offset(math.cos(a), math.sin(a)) * d));
    }
    // Outer grains first, the top of the mound last.
    all.sort((a, b) => b.$1.compareTo(a.$1));
    final w = r * .052 * plump;
    for (final (d, p) in all) {
      // The mound is a dome, so grains on the window side are brighter.
      final towards = p.dx * light.dx + p.dy * light.dy;
      final lit = (.80 + towards * (.25 + .40 * d) - .12 * d * d + rnd(-.08, .08)).clamp(0.0, 1.0);
      final turn = rnd(0, math.pi);
      final len = r * rnd(.070, .105) * (plump > 1 ? .72 : 1);
      final dir = Offset(math.cos(turn), math.sin(turn)) * len;
      final bend = Offset(-dir.dy, dir.dx) * rnd(-.16, .16);
      final c = p * r;
      final path = Path()
        ..moveTo(c.dx - dir.dx, c.dy - dir.dy)
        ..quadraticBezierTo(c.dx + bend.dx, c.dy + bend.dy, c.dx + dir.dx, c.dy + dir.dy);
      Paint stroke(Color color, double width) => Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width
        ..color = color;
      canvas.drawPath(
        path.shift(Offset(w * .22, w * .34)),
        stroke(const Color(0xFF4F4330).withValues(alpha: .38), w * 1.06),
      );
      final body = Color.lerp(dark, pale, lit)!;
      canvas.drawPath(path, stroke(body, w));
      canvas.drawPath(
        path.shift(Offset(-w * .13, -w * .18)),
        stroke(const Color(0xFFFFFFFF).withValues(alpha: .75 * lit), w * .28),
      );
    }
  }
}

/// Which colour each dish throws onto the steel around it.
const foodGlow = <String, Color>{
  'dal': Color(0xFFE7A01C),
  'rajma': Color(0xFF8A2A17),
  'palak': Color(0xFF47742B),
  'aloo_gobi': Color(0xFFDDA62E),
  'bhindi': Color(0xFF5D7C2C),
  'raita': Color(0xFFF2F4EC),
  'kachumber': Color(0xFFCF5A44),
  'halwa': Color(0xFFC98B3F),
  'rice': Color(0xFFEFE8D3),
  'phulka': Color(0xFFD7AE74),
};

/// The food itself, without what goes on at the very end.
void paintBody(FoodPainter f, String dish) {
  switch (dish) {
    case 'dal':
      f.base(0, 1.3, const Color(0xFFD08A10), const Color(0xFFF6C23E), oil: const Color(0xFFB9540A), oilAmount: .62, gloss: .95);
    case 'rajma':
      f.base(0, 2.1, const Color(0xFF6E1E0E), const Color(0xFFB04A1F), oil: const Color(0xFFC2420E), oilAmount: .55, gloss: 1.0);
      for (final p in f.scatter(40, .86, .165)) {
        f.bean(p, f.rnd(.100, .122), Color.lerp(const Color(0xFF7A1D16), const Color(0xFF4E0F0D), f.rnd(0, 1))!);
      }
    case 'palak':
      f.base(0, 3.7, const Color(0xFF234F16), const Color(0xFF5E8C2E), oil: const Color(0xFF8FA23A), oilAmount: .30, gloss: .85);
      for (final p in f.scatter(9, .68, .36)) {
        f.cube(p, f.rnd(.23, .28), const Color(0xFFFBF0D6), const Color(0xFFCDB583), scorch: const Color(0xFFC07A2A));
        // Spinach smeared over the corners.
        f.canvas.drawCircle(
          (p + Offset(f.rnd(-.1, .1), f.rnd(.06, .12))) * f.r,
          f.r * f.rnd(.03, .06),
          Paint()
            ..color = const Color(0xFF3E6A20).withValues(alpha: .75)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, f.r * .012),
        );
      }
    case 'aloo_gobi':
      f.base(2, 4.2, const Color(0xFF6E3D08), const Color(0xFFC08018), gloss: .5);
      final at = f.scatter(24, .78, .285);
      for (var i = 0; i < at.length; i++) {
        if (i % 5 < 2) f.potato(at[i], f.rnd(.145, .18));
      }
      for (var i = 0; i < at.length; i++) {
        if (i % 5 >= 2) f.floret(at[i], f.rnd(.21, .26));
      }
    case 'bhindi':
      f.base(2, 5.6, const Color(0xFF2E2A0C), const Color(0xFF655B1E), gloss: .5);
      for (final p in f.scatter(9, .80, .25)) {
        f.onionSlice(p, f.rnd(.15, .20));
      }
      for (final p in f.scatter(14, .82, .24)) {
        f.okraFinger(p, f.rnd(.15, .20));
      }
      for (final p in f.scatter(58, .87, .165)) {
        f.okra(p, f.rnd(.095, .130));
      }
    case 'raita':
      f.base(1, 6.4, const Color(0xFFE3E7DC), const Color(0xFFFFFFFA), gloss: .5);
      for (final p in f.scatter(34, .84, .13)) {
        f.piece(
          f.blob(.045, corners: 5, wobble: .2, stretch: 1.6),
          p,
          f.rnd(0, 6.28),
          Color.lerp(const Color(0xFFBFD79A), const Color(0xFFE3EDC8), f.rnd(0, 1))!,
          depth: .012,
          contrast: .18,
          wet: .3,
          shadow: .20,
        );
      }
    case 'kachumber':
      f.base(0, 7.1, const Color(0xFF4A2A1C), const Color(0xFF8E5A40), gloss: .8);
      for (final p in [...f.scatter(70, .90, .13), ...f.scatter(110, .88, .118)]) {
        final k = f.rnd(0, 1);
        if (k < .38) {
          f.dice(p, f.rnd(.070, .090), Color.lerp(const Color(0xFFD8392A), const Color(0xFFB92419), f.rnd(0, 1))!);
        } else if (k < .72) {
          f.dice(p, f.rnd(.070, .090), const Color(0xFFD5E5AC), skin: const Color(0xFF4F7F34));
        } else {
          f.dice(p, f.rnd(.060, .080), const Color(0xFFF4E6EC), skin: const Color(0xFFA9487A));
        }
      }
    case 'halwa':
      f.base(2, 8.8, const Color(0xFFA8621C), const Color(0xFFE2A850), gloss: .75);
    case 'rice':
      f.rice();
      f.seeds(34, .80, size: .030);
    case 'phulka':
      f.base(3, 1.7, const Color(0xFFDDBB86), const Color(0xFFF6E3BC), gloss: .10);
  }
}

/// What goes on last: tadka, coriander, nuts, a squeeze of lemon.
void paintGarnish(FoodPainter f, String dish) {
  switch (dish) {
    case 'dal':
      f.seeds(46, .70);
      f.garlic(11, .62);
      f.dryChilli(const Offset(-.10, -.10), .30, .5);
      f.dryChilli(const Offset(.22, .26), .24, 2.7);
      f.coriander(8, .62);
    case 'rajma':
      f.coriander(11, .62, size: .11);
    case 'palak':
      final p = Path()..moveTo(-.46 * f.r, .02 * f.r);
      for (var i = 1; i <= 46; i++) {
        final a = i * .26 + math.pi;
        final d = .46 * (1 - i / 54);
        p.lineTo(math.cos(a) * d * f.r, math.sin(a) * d * f.r);
      }
      f.canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = f.r * .034
          ..color = const Color(0xFFFFFBEE).withValues(alpha: .88)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, f.r * .007),
      );
    case 'aloo_gobi':
      f.coriander(13, .74, size: .11);
    case 'bhindi':
      f.seeds(16, .72);
      f.dryChilli(const Offset(.12, -.06), .26, -.6);
    case 'raita':
      // A pinch of roasted cumin and chilli, dropped from above.
      for (var i = 0; i < 240; i++) {
        final d = f.spot(.44);
        f.canvas.drawCircle(
          (d + const Offset(-.08, -.04)) * f.r,
          f.r * f.rnd(.004, .013),
          Paint()..color = (i % 4 == 0 ? const Color(0xFFB23A1B) : const Color(0xFF7A4A1E)).withValues(alpha: f.rnd(.5, .95)),
        );
      }
      f.leaf(const Offset(.34, .34), .20, color: const Color(0xFF2F7D3A));
    case 'kachumber':
      f.coriander(13, .74, size: .11);
      f.lemonWedge(const Offset(.30, .26), .34, -.5);
    case 'halwa':
      for (final p in f.scatter(8, .62, .28)) {
        f.bean(p, .115, const Color(0xFFF0D7A2), wet: .35);
      }
      for (final p in f.scatter(9, .70, .20)) {
        f.piece(f.blob(.062, corners: 7, wobble: .16, stretch: 1.35), p, f.rnd(0, 6.28), const Color(0xFF5A2A12), depth: .03, contrast: .4, wet: .5);
      }
    case 'rice':
      f.coriander(5, .42, size: .085);
    case 'phulka':
      // Ghee catching the light.
      for (var i = 0; i < 5; i++) {
        final p = f.spot(.6) * f.r;
        f.canvas.drawOval(
          Rect.fromCenter(center: p, width: f.r * f.rnd(.2, .45), height: f.r * f.rnd(.08, .18)),
          Paint()
            ..color = const Color(0xFFFFF6D8).withValues(alpha: .34)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, f.r * .03),
        );
      }
  }
}

/// Colours of the seven spices in the spice box.
const spiceTones = <String, (Color, Color)>{
  'turmeric': (Color(0xFFD08A00), Color(0xFFF8BE1E)),
  'chilli_powder': (Color(0xFF9E1C0E), Color(0xFFD8402A)),
  'cumin': (Color(0xFF6E4A22), Color(0xFFA67C48)),
  'coriander_powder': (Color(0xFF8A7440), Color(0xFFC2AE74)),
  'garam_masala': (Color(0xFF4A2813), Color(0xFF80502C)),
  'amchur': (Color(0xFFB99A6A), Color(0xFFE6D0A4)),
  'salt': (Color(0xFFD3DADC), Color(0xFFFFFFFF)),
};

void paintSpice(FoodPainter f, String id) {
  final (low, high) = spiceTones[id]!;
  f.base(2, id.length * 1.7, low, high, gloss: id == 'salt' ? .5 : .12);
  if (id == 'cumin') f.seeds(420, .98, color: const Color(0xFF8A6030), size: .062);
}
