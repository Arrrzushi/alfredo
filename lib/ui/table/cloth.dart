import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../engine/dish.dart';

/// The tablecloth. Every kitchen of the world has one it is known by, and they
/// are the colour of this app: the steel around them stays quiet.
class ClothPainter extends CustomPainter {
  const ClothPainter(this.cuisine, {this.scale = 1});
  final Cuisine cuisine;
  final double scale;

  /// The colour it is from far away. Used for a chip or while it loads.
  static Color ground(Cuisine c) => switch (c) {
    Cuisine.indian => const Color(0xFF1F5A52),
    Cuisine.italian => const Color(0xFFC6352B),
    Cuisine.chinese => const Color(0xFFB52A22),
    Cuisine.japanese => const Color(0xFF24407A),
    Cuisine.korean => const Color(0xFFE9C9C2),
    Cuisine.thai => const Color(0xFF8A3D7C),
    Cuisine.mexican => const Color(0xFFE2572B),
    Cuisine.middleEastern => const Color(0xFF1D6F8C),
    Cuisine.american => const Color(0xFF5C93BC),
    Cuisine.european => const Color(0xFFE6DFCC),
  };

  /// True when dark words are easier to read on it.
  static bool pale(Cuisine c) => c == Cuisine.korean || c == Cuisine.european;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final base = ground(cuisine);
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    canvas.scale(scale);
    final w = size.width / scale, h = size.height / scale;
    switch (cuisine) {
      case Cuisine.indian:
        _blockPrint(canvas, w, h);
      case Cuisine.italian:
        _gingham(canvas, w, h, const Color(0xFFF8F1E4), const Color(0xFFCB3A2E), 34);
      case Cuisine.chinese:
        _lattice(canvas, w, h);
      case Cuisine.japanese:
        _waves(canvas, w, h);
      case Cuisine.korean:
        _patchwork(canvas, w, h);
      case Cuisine.thai:
        _silk(canvas, w, h);
      case Cuisine.mexican:
        _serape(canvas, w, h);
      case Cuisine.middleEastern:
        _stars(canvas, w, h);
      case Cuisine.american:
        _gingham(canvas, w, h, const Color(0xFFF4F7F5), const Color(0xFF3F7FB0), 46);
      case Cuisine.european:
        _teaTowel(canvas, w, h);
    }
    _weave(canvas, w, h);
  }

  /// Threads, so no field of colour is ever quite flat.
  void _weave(Canvas canvas, double w, double h) {
    final light = Paint()
      ..strokeWidth = .7
      ..color = const Color(0x0EFFFFFF);
    final dark = Paint()
      ..strokeWidth = .7
      ..color = const Color(0x0E000000);
    for (var y = 0.0; y < h; y += 3) {
      canvas.drawLine(Offset(0, y), Offset(w, y), light);
      canvas.drawLine(Offset(0, y + 1.5), Offset(w, y + 1.5), dark);
    }
    for (var x = 0.0; x < w; x += 3) {
      canvas.drawLine(Offset(x, 0), Offset(x, h), dark);
    }
  }

  void _gingham(Canvas canvas, double w, double h, Color white, Color color, double cell) {
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = white);
    final band = Paint()..color = color.withValues(alpha: .52);
    for (var x = -cell / 2; x < w; x += cell * 2) {
      canvas.drawRect(Rect.fromLTWH(x, 0, cell, h), band);
    }
    for (var y = -cell / 2; y < h; y += cell * 2) {
      canvas.drawRect(Rect.fromLTWH(0, y, w, cell), band);
    }
  }

  /// Small flowers pressed on with a carved block, never quite even.
  void _blockPrint(Canvas canvas, double w, double h) {
    final rnd = math.Random(4);
    final petal = Paint()..color = const Color(0xFFF0C05A);
    final leaf = Paint()..color = const Color(0xFF6FB08E);
    final dot = Paint()..color = const Color(0xFFE2694A);
    const step = 58.0;
    var row = 0;
    for (var y = 12.0; y < h + step; y += step * .86, row++) {
      for (var x = row.isOdd ? step / 2 : 0.0; x < w + step; x += step) {
        canvas.save();
        canvas.translate(x + rnd.nextDouble() * 1.6, y + rnd.nextDouble() * 1.6);
        canvas.rotate(row.isOdd ? .4 : 0);
        for (var i = 0; i < 6; i++) {
          canvas.save();
          canvas.rotate(i * math.pi / 3);
          canvas.drawPath(Path()
            ..moveTo(0, -3)
            ..quadraticBezierTo(4.6, -8, 0, -13)
            ..quadraticBezierTo(-4.6, -8, 0, -3), petal);
          canvas.restore();
        }
        canvas.drawCircle(Offset.zero, 2.3, dot);
        for (final k in [-1.0, 1.0]) {
          canvas.drawPath(Path()
            ..moveTo(k * 15, 4)
            ..quadraticBezierTo(k * 22, -6, k * 27, 3)
            ..quadraticBezierTo(k * 21, 8, k * 15, 4), leaf);
        }
        canvas.restore();
      }
    }
  }

  void _lattice(Canvas canvas, double w, double h) {
    final gold = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFFE9A93C).withValues(alpha: .62);
    const c = 62.0;
    // Squares in squares, joined at the corners, like a window screen.
    for (var y = -c / 2; y < h + c; y += c) {
      for (var x = -c / 2; x < w + c; x += c) {
        canvas.drawRect(Rect.fromLTWH(x + 9, y + 9, c - 18, c - 18), gold);
        canvas.drawRect(Rect.fromLTWH(x + 20, y + 20, c - 40, c - 40), gold);
        for (final (dx, dy) in const [(1, 0), (0, 1), (-1, 0), (0, -1)]) {
          final m = Offset(x + c / 2, y + c / 2);
          canvas.drawLine(m + Offset(dx * (c / 2 - 20), dy * (c / 2 - 20)), m + Offset(dx * c / 2, dy * c / 2), gold);
        }
      }
    }
  }

  void _waves(Canvas canvas, double w, double h) {
    const r = 34.0;
    final white = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..color = const Color(0xFFDDE6F2).withValues(alpha: .55);
    final fill = Paint()..color = ground(Cuisine.japanese);
    var row = 0;
    for (var y = 0.0; y < h + r * 2; y += r / 2, row++) {
      for (var x = row.isOdd ? 0.0 : -r; x < w + r; x += r * 2) {
        final c = Offset(x, y);
        canvas.drawCircle(c, r, fill);
        for (final k in const [1.0, .72, .44]) {
          canvas.drawArc(Rect.fromCircle(center: c, radius: r * k - 1), math.pi, math.pi, false, white);
        }
      }
    }
  }

  /// Pojagi: leftovers of ramie, sewn together.
  void _patchwork(Canvas canvas, double w, double h) {
    final rnd = math.Random(11);
    const tones = [Color(0xFFF0D8CF), Color(0xFFE3B7AE), Color(0xFFBFD0C0), Color(0xFFF3E3B8), Color(0xFFD9A6A6), Color(0xFFA9C3CC), Color(0xFFF6EBDD)];
    final seam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = const Color(0x66A0605A);
    var last = -1;
    void cut(Rect r, int depth) {
      final long = r.longestSide;
      if (depth > 0 && long > 70 && (depth > 3 || rnd.nextDouble() < .85)) {
        final f = .35 + rnd.nextDouble() * .3;
        if (r.width > r.height) {
          cut(Rect.fromLTWH(r.left, r.top, r.width * f, r.height), depth - 1);
          cut(Rect.fromLTWH(r.left + r.width * f, r.top, r.width * (1 - f), r.height), depth - 1);
        } else {
          cut(Rect.fromLTWH(r.left, r.top, r.width, r.height * f), depth - 1);
          cut(Rect.fromLTWH(r.left, r.top + r.height * f, r.width, r.height * (1 - f)), depth - 1);
        }
        return;
      }
      var i = rnd.nextInt(tones.length);
      if (i == last) i = (i + 1) % tones.length;
      last = i;
      canvas.drawRect(r, Paint()..color = tones[i]);
      canvas.drawRect(r, seam);
    }

    cut(Rect.fromLTWH(0, 0, w, h), w * h > 700000 ? 8 : 6);
  }

  void _silk(Canvas canvas, double w, double h) {
    final gold = Paint()..color = const Color(0xFFE8B04A).withValues(alpha: .75);
    final pink = Paint()..color = const Color(0xFFC2609E).withValues(alpha: .55);
    const c = 48.0;
    void diamond(Offset m, double a, double b, Paint p) => canvas.drawPath(Path()
      ..moveTo(m.dx, m.dy - b)
      ..lineTo(m.dx + a, m.dy)
      ..lineTo(m.dx, m.dy + b)
      ..lineTo(m.dx - a, m.dy)
      ..close(), p);
    var row = 0;
    for (var y = 0.0; y < h + c; y += c / 2, row++) {
      for (var x = row.isOdd ? c / 2 : 0.0; x < w + c; x += c) {
        diamond(Offset(x, y), c / 2 - 5, c / 2 - 5, pink);
        diamond(Offset(x, y), 10, 10, Paint()..color = ground(Cuisine.thai));
        diamond(Offset(x, y), 5, 5, gold);
      }
    }
  }

  void _serape(Canvas canvas, double w, double h) {
    const bands = [
      (Color(0xFFE2572B), 46.0), (Color(0xFFF6B32A), 10.0), (Color(0xFFC22A5C), 22.0), (Color(0xFFF7E7C8), 5.0), (Color(0xFF127C78), 26.0), (Color(0xFFF7E7C8), 5.0),
      (Color(0xFFC22A5C), 12.0), (Color(0xFFF6B32A), 18.0), (Color(0xFFE2572B), 34.0), (Color(0xFF127C78), 10.0), (Color(0xFFF7E7C8), 4.0), (Color(0xFF7A2A5E), 20.0), (Color(0xFFF7E7C8), 4.0), (Color(0xFFF6B32A), 10.0),
    ];
    var x = -20.0, i = 0;
    while (x < w) {
      final (c, b) = bands[i++ % bands.length];
      canvas.drawRect(Rect.fromLTWH(x, 0, b + .5, h), Paint()..color = c);
      // A zigzag woven into the broad ones.
      if (b >= 26) {
        final p = Path()..moveTo(x + b / 2 - 6, 0);
        for (var y = 0.0, k = 0; y < h + 12; y += 12, k++) {
          p.lineTo(x + b / 2 + (k.isEven ? 6 : -6), y);
        }
        canvas.drawPath(p, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.4
          ..color = const Color(0xFFF7E7C8).withValues(alpha: .85));
      }
      x += b;
    }
  }

  void _stars(Canvas canvas, double w, double h) {
    const c = 66.0;
    final white = Paint()..color = const Color(0xFFEAF3EE);
    final deep = Paint()..color = const Color(0xFF124E66);
    final warm = Paint()..color = const Color(0xFFE0A63A);
    Path star(Offset m, double r) {
      final p = Path();
      for (var i = 0; i < 16; i++) {
        final a = i * math.pi / 8;
        final d = i.isEven ? r : r * .77;
        final q = m + Offset(math.cos(a), math.sin(a)) * d;
        i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
      }
      return p..close();
    }

    for (var y = 0.0; y < h + c; y += c) {
      for (var x = 0.0; x < w + c; x += c) {
        final m = Offset(x, y);
        canvas.drawPath(star(m, c * .48), white);
        canvas.drawPath(star(m, c * .39), deep);
        canvas.drawPath(star(m, c * .22), white);
        canvas.drawCircle(m, c * .085, warm);
        // The crosses between the stars.
        final q = m + const Offset(c / 2, c / 2);
        canvas.drawPath(Path()
          ..moveTo(q.dx, q.dy - 13)
          ..lineTo(q.dx + 13, q.dy)
          ..lineTo(q.dx, q.dy + 13)
          ..lineTo(q.dx - 13, q.dy)
          ..close(), white);
        canvas.drawCircle(q, 4.5, deep);
      }
    }
  }

  void _teaTowel(Canvas canvas, double w, double h) {
    final blue = Paint()..color = const Color(0xFF2E5A8C).withValues(alpha: .82);
    final thin = Paint()..color = const Color(0xFF2E5A8C).withValues(alpha: .62);
    for (var x = 26.0; x < w + 60; x += 132) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 13, h), blue);
      canvas.drawRect(Rect.fromLTWH(x - 9, 0, 3, h), thin);
      canvas.drawRect(Rect.fromLTWH(x + 19, 0, 3, h), thin);
    }
  }

  @override
  bool shouldRepaint(ClothPainter old) => old.cuisine != cuisine || old.scale != scale;
}

/// A cloth that fades into the next one.
class Cloth extends StatelessWidget {
  const Cloth({super.key, required this.from, required this.to, this.t = 0});
  final Cuisine from;
  final Cuisine to;
  final double t;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      RepaintBoundary(child: CustomPaint(painter: ClothPainter(from))),
      if (t > 0 && to != from) Opacity(opacity: t.clamp(0, 1), child: RepaintBoundary(child: CustomPaint(painter: ClothPainter(to)))),
    ],
  );
}
