import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../engine/dish.dart';
import 'food.dart';
import 'looks.dart';

const _dark = Color(0xFF1C0B04);

/// Every single thing that can lie in or on a dish, drawn with one hand and in
/// one light. Sizes are in food radii.
extension Bits on FoodPainter {
  /// How big one of them usually is.
  double sizeOf(Bit b) => switch (b) {
    Bit.pea || Bit.corn || Bit.kidneyBean || Bit.chickpea || Bit.olive || Bit.pork => .085,
    Bit.carrot || Bit.redPepper || Bit.greenPepper || Bit.cabbage || Bit.kimchi || Bit.bacon || Bit.mushroom || Bit.onion || Bit.redOnion => .14,
    Bit.tomato || Bit.cucumber || Bit.avocado || Bit.prawn || Bit.broccoli || Bit.cauliflower || Bit.chicken || Bit.beef || Bit.tofu || Bit.paneer || Bit.fish || Bit.potato || Bit.sausage || Bit.egg => .17,
    Bit.spinach || Bit.lettuce => .24,
    _ => .10,
  };

  void bit(Bit b, Offset at, double size) {
    final turn = rnd(0, 6.28);
    switch (b) {
      case Bit.chicken:
        meat(at, size * 1.08, const Color(0xFFE2AC62), const Color(0xFF8A4412));
      case Bit.beef:
        meat(at, size, const Color(0xFF85492A), const Color(0xFF34150A));
      case Bit.pork:
        meat(at, size, const Color(0xFFB9754A), const Color(0xFF6A3212));
      case Bit.fish:
        meat(at, size, const Color(0xFFF6C6A0), const Color(0xFFCE7C42));
      case Bit.bacon:
        bacon(at, size, turn);
      case Bit.sausage:
        _disc(at, size, const Color(0xFFB4603A), rim: const Color(0xFF6E2A12), dots: const Color(0xFFE0A888));
      case Bit.prawn:
        prawn(at, size * 1.15, turn);
      case Bit.tofu:
        cube(at, size * 1.35, const Color(0xFFFBF3DE), const Color(0xFFDCC79A), scorch: rnd(0, 1) < .3 ? const Color(0xFFC78A3A) : null);
      case Bit.paneer:
        cube(at, size * 1.35, const Color(0xFFFBF0D6), const Color(0xFFCDB583), scorch: const Color(0xFFC07A2A));
      case Bit.egg:
        halfEgg(at, size * 1.25, turn);
      case Bit.friedEgg:
        friedEgg(at, size * 2.6);
      case Bit.broccoli:
        broccoli(at, size * 1.1);
      case Bit.cauliflower:
        floret(at, size * 1.2);
      case Bit.carrot:
        rnd(0, 1) < .5 ? _stick(at, size, const Color(0xFFEE8420)) : _disc(at, size * .62, const Color(0xFFF08C24), rim: const Color(0xFFD56A10), core: const Color(0xFFF8AC4E));
      case Bit.pea:
        ball(at, size * .62, Color.lerp(const Color(0xFF7DB83A), const Color(0xFF579422), rnd(0, 1))!);
      case Bit.corn:
        piece(blob(size * .58, corners: 5, wobble: .10, stretch: .86), at, turn, Color.lerp(const Color(0xFFF9D23C), const Color(0xFFEDB01C), rnd(0, 1))!, depth: .018, contrast: .30, wet: .7, shadow: .4);
      case Bit.redPepper:
        _stick(at, size, Color.lerp(const Color(0xFFD9301C), const Color(0xFFB81E12), rnd(0, 1))!, bend: .35, wet: .7);
      case Bit.greenPepper:
        _stick(at, size, Color.lerp(const Color(0xFF5FA02C), const Color(0xFF3C7A1E), rnd(0, 1))!, bend: .35, wet: .7);
      case Bit.mushroom:
        mushroom(at, size, turn);
      case Bit.tomato:
        wedge(at, size * 1.1, turn);
      case Bit.cherryTomato:
        rnd(0, 1) < .45 ? tomatoSlice(at, size * 1.0) : ball(at, size * .95, const Color(0xFFDB2F1E));
      case Bit.cucumber:
        cucumber(at, size * .95);
      case Bit.onion:
        onionSlice(at, size * 1.1, tone: const Color(0xFFEBD9A8));
      case Bit.redOnion:
        onionSlice(at, size * 1.1, tone: const Color(0xFFC77AA6));
      case Bit.potato:
        potato(at, size);
      case Bit.okra:
        okra(at, size * .9);
      case Bit.kidneyBean:
        bean(at, size * 1.25, Color.lerp(const Color(0xFF7A1D16), const Color(0xFF3E0D0B), rnd(0, 1))!);
      case Bit.chickpea:
        chickpea(at, size);
      case Bit.olive:
        _ring(at, size * .95, const Color(0xFF3A2A34), const Color(0xFF6E4A52));
      case Bit.cheese:
        _shred(at, size, const Color(0xFFF6B638));
      case Bit.feta:
        piece(_rock(size * .95), at, turn, const Color(0xFFFBF8EE), depth: .04, contrast: .16, wet: 0, shadow: .45);
      case Bit.mozzarella:
        piece(blob(size * 1.7, corners: 7, wobble: .16), at, turn, const Color(0xFFFCF8EC), depth: .045, contrast: .12, wet: .55, shadow: .42);
      case Bit.parmesan:
        _flake(at, size * 1.25, const Color(0xFFF6E6B4));
      case Bit.lettuce:
        lettuce(at, size, const Color(0xFF8CC23E));
      case Bit.spinach:
        broadLeaf(at, size, const Color(0xFF3C7A28));
      case Bit.cabbage:
        _stick(at, size * 1.2, Color.lerp(const Color(0xFFDDE7A8), const Color(0xFFB9D07A), rnd(0, 1))!, bend: .5, thin: .7);
      case Bit.kimchi:
        _stick(at, size * 1.2, Color.lerp(const Color(0xFFE2502A), const Color(0xFFF0A070), rnd(0, 1))!, bend: .45, thin: 1.1, wet: .7);
      case Bit.avocado:
        avocado(at, size * 1.2, turn);
      case Bit.nori:
        _flake(at, size * 1.1, const Color(0xFF1E2C20));
      case Bit.scallion:
        _ring(at, size * .42, Color.lerp(const Color(0xFF6BAA32), const Color(0xFFA9CF6A), rnd(0, 1))!, const Color(0xFFE4F0BE));
      case Bit.sesame:
        _seed(at, size * .24);
      case Bit.basil:
        broadLeaf(at, size * 1.6, const Color(0xFF3F8A2B), shine: true);
      case Bit.coriander || Bit.parsley:
        leaf(at, size * 1.1);
      case Bit.mint:
        leaf(at, size * 1.3, color: const Color(0xFF2F8A4A));
      case Bit.chilli:
        _ring(at, size * .55, const Color(0xFFD42A18), const Color(0xFFF3A078));
      case Bit.dryChilli:
        dryChilli(at, size * 2.4, turn);
      case Bit.garlic:
        piece(blob(size * .48, corners: 6, wobble: .12, stretch: 1.5), at, turn, Color.lerp(const Color(0xFFF1C465), const Color(0xFFC27A1E), rnd(0, 1))!, depth: .02, contrast: .25, wet: .4);
      case Bit.cumin:
        seeds(1, .5);
      case Bit.lemon:
        lemonWedge(at, size * 3, rnd(-.9, .9));
      case Bit.lime:
        limeWedge(at, size * 2.8, rnd(-.9, .9));
      case Bit.crumbs:
        piece(_rock(size * rnd(.2, .5)), at, turn, Color.lerp(const Color(0xFFD99A3E), const Color(0xFF9A5A1C), rnd(0, 1))!, depth: .012, contrast: .3, wet: 0);
      case Bit.nuts:
        bean(at, size * .8, Color.lerp(const Color(0xFFE8BE7C), const Color(0xFFC98E42), rnd(0, 1))!, wet: .3);
      case Bit.raisin:
        piece(blob(size * .62, corners: 7, wobble: .16, stretch: 1.35), at, turn, const Color(0xFF5A2A12), depth: .03, contrast: .4, wet: .5);
      case Bit.berry:
        berry(at, size * .85);
      case Bit.strawberry:
        strawberry(at, size * 1.5, turn);
      case Bit.banana:
        _disc(at, size * 1.15, const Color(0xFFF8E7AE), rim: const Color(0xFFE9CC7A), core: const Color(0xFFF1D68A), dots: const Color(0xFFB08A48));
      case Bit.chocolate:
        piece(_rock(size * .75), at, turn, const Color(0xFF4A2512), depth: .03, contrast: .34, wet: .4);
      case Bit.butter:
        cube(at, size * 2.1, const Color(0xFFFBE38A), const Color(0xFFE3BE4E));
      case Bit.cream || Bit.sauce || Bit.syrup || Bit.sugar || Bit.pepper:
        break; // Poured or dusted over everything, see [top].
    }
  }

  /// Puts a topping where a cook would. [within] is how far the food reaches.
  void top(Bit b, {double within = .62, int turn = 0}) {
    // Big toppings each get their own side of the plate.
    Offset side(double away, [double nudge = 0]) {
      final a = -2.4 + turn * 1.75 + nudge;
      return Offset(math.cos(a), math.sin(a)) * away * within / .62;
    }

    switch (b) {
      case Bit.egg:
        halfEgg(side(.40), .24, .4);
        halfEgg(side(.40, .95), .24, 1.6);
      case Bit.friedEgg:
        friedEgg(side(.10), .46);
      case Bit.nori:
        for (final (i, k) in const [(0, -.14), (1, .14)]) {
          final at = side(.74, k);
          _sheet(at, .22, math.atan2(at.dy, at.dx) + i * .12);
        }
      case Bit.lemon:
        lemonWedge(side(.56), .30, 1.2 + turn);
        if (within > .6) lemonWedge(side(.58, .75), .26, 2.3 + turn);
      case Bit.lime:
        limeWedge(side(.56), .28, 1.2 + turn);
        if (within > .6) limeWedge(side(.58, .75), .25, 2.3 + turn);
      case Bit.dryChilli:
        dryChilli(const Offset(-.12, -.08), .28, .5);
        dryChilli(const Offset(.24, .26), .23, 2.7);
        dryChilli(const Offset(-.30, .34), .20, -1.2);
      case Bit.basil:
        for (final (i, p) in scatter(5, within * .8, .26).indexed) {
          broadLeaf(p, .15 + .03 * (i % 3), const Color(0xFF3F8A2B), shine: true);
        }
      case Bit.coriander:
        coriander(9, within, size: .105);
      case Bit.parsley:
        for (var i = 0; i < 90; i++) {
          final p = spot(within);
          canvas.drawCircle((p + const Offset(.006, .01)) * r, r * .015, Paint()..color = const Color(0x55101A04));
          canvas.drawPath(blob(rnd(.010, .021), corners: 5, wobble: .4).shift(p * r), Paint()..color = Color.lerp(const Color(0xFF3F8A2B), const Color(0xFF7DB84A), rnd(0, 1))!);
        }
        coriander(3, within * .8, size: .09);
      case Bit.mint:
        leaf(const Offset(.10, .04), .20, color: const Color(0xFF2F8A4A));
        leaf(const Offset(.02, .08), .16, color: const Color(0xFF2F8A4A));
      case Bit.scallion:
        for (var i = 0; i < 30; i++) {
          bit(Bit.scallion, spot(within), .10);
        }
      case Bit.sesame:
        for (var i = 0; i < 90; i++) {
          _seed(spot(within + .06), .022);
        }
      case Bit.cumin:
        seeds(44, within);
      case Bit.garlic:
        garlic(12, within);
      case Bit.chilli:
        for (final p in scatter(9, within, .2)) {
          bit(Bit.chilli, p, .10);
        }
      case Bit.pepper:
        _dust(220, within + .1, const Color(0xFF2A1A12), const Color(0xFF6E5240), .012);
      case Bit.sugar:
        _dust(900, within + .1, const Color(0xFFFFFFFF), const Color(0xFFFFFFFF), .008, alpha: .8);
      case Bit.chocolate:
        _dust(1500, within + .06, const Color(0xFF4A2410), const Color(0xFF7A4424), .011, alpha: .9);
      case Bit.cream:
        swirl(const Color(0xFFFFFBEE), within);
      case Bit.sauce:
        drizzle(const Color(0xFFB7301A), within);
      case Bit.syrup:
        drizzle(const Color(0xFFC47A1A), within, glassy: true);
      case Bit.butter:
        cube(const Offset(-.03, -.03), .26, const Color(0xFFFBE38A), const Color(0xFFE3BE4E));
      case Bit.parmesan:
        for (final p in scatter(16, within, .13)) {
          _flake(p, rnd(.06, .11), const Color(0xFFF8EABF));
        }
      case Bit.cheese:
        for (final p in scatter(46, within, .07)) {
          _shred(p, .12, const Color(0xFFF6B638));
        }
      case Bit.feta:
        for (final p in scatter(16, within, .15)) {
          bit(Bit.feta, p, rnd(.06, .11));
        }
      case Bit.crumbs:
        for (var i = 0; i < 160; i++) {
          bit(Bit.crumbs, spot(within + .08), .08);
        }
      case Bit.nuts:
        for (final p in scatter(16, within, .13)) {
          rnd(0, 1) < .5 ? bit(Bit.nuts, p, .09) : bit(Bit.crumbs, p, .16);
        }
      case Bit.redOnion || Bit.onion:
        for (final p in scatter(7, within, .24)) {
          bit(b, p, .13);
        }
      case Bit.avocado:
        for (var i = 0; i < 4; i++) {
          avocado(side(.36, i * .3), .20, .4 + i * .3);
        }
      case Bit.berry || Bit.strawberry || Bit.banana || Bit.tomato || Bit.cherryTomato || Bit.chickpea || Bit.olive || Bit.raisin || Bit.prawn:
        for (final p in scatter(7, within * .85, .27)) {
          bit(b, p, sizeOf(b) * 1.1);
        }
      default:
        for (final p in scatter(8, within, .24)) {
          bit(b, p, sizeOf(b));
        }
    }
  }

  // ---- Meat and fish -----------------------------------------------------------

  /// A browned bite: seared on the outside, paler where it was cut.
  void meat(Offset at, double size, Color color, Color seared) {
    final n = rnd(5, 7.9).floor();
    final long = rnd(1.05, 1.45);
    // Cut with a knife, so it has flat sides and soft corners.
    final path = Path();
    final pts = [
      for (var i = 0; i < n; i++)
        () {
          final a = i / n * math.pi * 2 + rnd(-.22, .22);
          final d = size * rnd(.86, 1.12) * r;
          return Offset(math.cos(a) * d * long, math.sin(a) * d * .88);
        }(),
    ];
    for (var i = 0; i < n; i++) {
      final here = pts[i], next = pts[(i + 1) % n], before = pts[(i + n - 1) % n];
      final from = Offset.lerp(here, before, .30)!, to = Offset.lerp(here, next, .30)!;
      i == 0 ? path.moveTo(from.dx, from.dy) : path.lineTo(from.dx, from.dy);
      path.quadraticBezierTo(here.dx, here.dy, to.dx, to.dy);
    }
    path.close();
    surface(path, at, rnd(0, 6.28), 7, rnd(0, 60), FoodPainter.shade(color, -.22), FoodPainter.shade(color, .22), spot: seared, amount: .70, gloss: .75, depth: .05, size: 1.15);
  }

  /// Draws something clipped to a piece that was just put down.
  void inside(Path path, Offset at, double turn, VoidCallback paint) {
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    canvas.clipPath(path);
    paint();
    canvas.restore();
  }

  void bacon(Offset at, double size, double turn) {
    final s = size * r;
    final path = Path()..moveTo(-s * 1.2, -s * .32);
    for (var i = 0; i < 4; i++) {
      path.quadraticBezierTo(s * (-.9 + i * .6), s * (i.isEven ? -.62 : -.12), s * (-.6 + i * .6), -s * .32);
    }
    path.lineTo(s * 1.2, s * .32);
    for (var i = 0; i < 4; i++) {
      path.quadraticBezierTo(s * (.9 - i * .6), s * (i.isEven ? .12 : .62), s * (.6 - i * .6), s * .32);
    }
    path.close();
    piece(path, at, turn, const Color(0xFFB23E22), depth: .035, contrast: .34, wet: .6, shadow: .5);
    inside(path, at, turn, () {
      for (final y in [-.16, .20]) {
        canvas.drawPath(
          Path()
            ..moveTo(-s * 1.3, s * y)
            ..quadraticBezierTo(-s * .4, s * (y - .22), s * .2, s * y)
            ..quadraticBezierTo(s * .8, s * (y + .2), s * 1.3, s * y),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * .16
            ..color = const Color(0xFFF2C49A).withValues(alpha: .85),
        );
      }
    });
  }

  void prawn(Offset at, double size, double turn) {
    final s = size * r;
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    final tail = Path()
      ..moveTo(s * .50, s * .55)
      ..quadraticBezierTo(s * .95, s * .50, s * 1.02, s * .92)
      ..quadraticBezierTo(s * .75, s * .80, s * .60, s * 1.02)
      ..quadraticBezierTo(s * .46, s * .80, s * .50, s * .55)
      ..close();
    final arc = Path()..addArc(Rect.fromCircle(center: Offset.zero, radius: s * .62), -2.6, 4.0);
    Paint line(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * w
      ..color = c;
    canvas.drawPath(arc.shift(Offset(s * .10, s * .14)), line(_dark.withValues(alpha: .45), .62)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .10));
    canvas.drawPath(tail, Paint()..color = const Color(0xFFD8481F));
    canvas.drawPath(arc, line(const Color(0xFFD9602E), .60));
    canvas.drawPath(arc, line(const Color(0xFFF59A6A), .46));
    for (var i = 0; i < 7; i++) {
      final a = -2.45 + i * .60;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(d * s * .36, d * s * .90, line(const Color(0xFFFFE2CF).withValues(alpha: .85), .075));
    }
    canvas.drawArc(Rect.fromCircle(center: Offset(-s * .03, -s * .04), radius: s * .72), -2.5, 2.2, false, line(const Color(0xFFFFFFFF).withValues(alpha: .65), .07));
    canvas.restore();
  }

  // ---- Eggs --------------------------------------------------------------------

  void halfEgg(Offset at, double size, double turn) {
    final s = size * r;
    final white = Path()
      ..moveTo(-s, 0)
      ..cubicTo(-s * 1.0, -s * .86, s * .35, -s * .84, s * .95, -s * .30)
      ..cubicTo(s * 1.18, -s * .05, s * 1.12, s * .35, s * .80, s * .50)
      ..cubicTo(s * .2, s * .88, -s * .98, s * .78, -s, 0)
      ..close();
    piece(white, at, turn, const Color(0xFFFCF6EA), depth: .05, contrast: .10, wet: .25, shadow: .5, edge: const Color(0xFFE3C08A));
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    final yolk = Offset(-s * .10, 0);
    canvas.drawCircle(yolk, s * .50, Paint()..color = const Color(0xFFDE8A10));
    canvas.drawCircle(
      yolk,
      s * .47,
      Paint()..shader = ui.Gradient.radial(yolk + const Offset(-.12, -.16) * s, s * .62, const [Color(0xFFFFC93A), Color(0xFFF59A14), Color(0xFFE47C08)], [0, .6, 1]),
    );
    canvas.restore();
    canvas.drawOval(Rect.fromCenter(center: (at + light * size * .22) * r, width: s * .26, height: s * .15), Paint()..color = const Color(0xCCFFFFFF)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .04));
  }

  static const light = FoodPainter.light;

  void friedEgg(Offset at, double size) {
    final white = blob(size, corners: 11, wobble: .13);
    piece(white, at, 0, const Color(0xFFFDFAF2), depth: .045, contrast: .09, wet: 0, shadow: .42, edge: const Color(0xFFC9935A).withValues(alpha: .6));
    // Lacy brown edge and the bumps of a white that bubbled.
    inside(white, at, 0, () {
      canvas.drawPath(
        white,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size * r * .09
          ..color = const Color(0xFFD49A52).withValues(alpha: .55)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * r * .04),
      );
      for (var i = 0; i < 12; i++) {
        final p = Offset(rnd(-.9, .9), rnd(-.9, .9)) * size * r;
        canvas.drawCircle(p, size * r * rnd(.04, .10), Paint()..color = const Color(0xFFD9D2C2).withValues(alpha: .35)..maskFilter = MaskFilter.blur(BlurStyle.normal, size * r * .03));
        canvas.drawCircle(p + light * size * r * .03, size * r * .03, Paint()..color = const Color(0xCCFFFFFF));
      }
    });
    final y = at + Offset(rnd(-.1, .1), rnd(-.08, .12)) * size;
    ball(y, size * .42, const Color(0xFFF7A918), low: const Color(0xFFD97406));
  }

  // ---- Vegetables ----------------------------------------------------------------

  /// A shiny round thing.
  void ball(Offset at, double size, Color color, {Color? low, double wet = .8}) {
    final s = size * r;
    final c = at * r;
    canvas.drawCircle(c - light * s * .34, s * .98, Paint()..color = _dark.withValues(alpha: .42)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .22));
    canvas.drawCircle(
      c,
      s,
      Paint()..shader = ui.Gradient.radial(c + light * s * .45, s * 1.6, [FoodPainter.shade(color, .30), color, low ?? FoodPainter.shade(color, -.45)], [0, .45, 1]),
    );
    if (wet > 0) {
      canvas.drawOval(
        Rect.fromCenter(center: c + light * s * .48, width: s * .42, height: s * .26),
        Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: wet)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .07),
      );
    }
  }

  void _disc(Offset at, double size, Color color, {Color? rim, Color? core, Color? dots}) {
    final path = blob(size, corners: 9, wobble: .05, stretch: rnd(.86, 1));
    final turn = rnd(0, 6.28);
    piece(path, at, turn, color, depth: .035, contrast: .18, wet: .35, shadow: .45, edge: rim);
    if (core != null) {
      canvas.drawCircle(at * r, size * r * .34, Paint()..color = core);
    }
    if (dots != null) {
      for (var i = 0; i < 7; i++) {
        final a = i * .9;
        canvas.drawCircle((at + Offset(math.cos(a), math.sin(a)) * size * (core == null ? rnd(.1, .7) : .18)) * r, size * r * .06, Paint()..color = dots);
      }
    }
  }

  void _stick(Offset at, double size, Color color, {double bend = .12, double thin = 1, double wet = .4}) {
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(rnd(0, 6.28));
    final s = size * r;
    final b = s * rnd(-bend, bend) * 2;
    final w = s * .36 * thin;
    final path = Path()
      ..moveTo(-s, 0)
      ..quadraticBezierTo(0, b, s, 0);
    Paint line(Color c, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = c;
    canvas.drawPath(path.shift(Offset(s * .07, s * .12)), line(_dark.withValues(alpha: .42), w)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .07));
    canvas.drawPath(path, line(FoodPainter.shade(color, -.30), w));
    canvas.drawPath(path.shift(Offset(0, -w * .10)), line(color, w * .74));
    canvas.drawPath(path.shift(Offset(0, -w * .24)), line(FoodPainter.shade(color, .55).withValues(alpha: .35 + wet * .6), w * .16));
    canvas.restore();
  }

  void _ring(Offset at, double size, Color out, Color hole) {
    final s = size * r;
    final c = at * r;
    final box = Rect.fromCenter(center: c, width: s * 2, height: s * rnd(1.5, 1.9));
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(rnd(0, 3.1));
    canvas.translate(-c.dx, -c.dy);
    canvas.drawOval(box.shift(Offset(s * .16, s * .24)), Paint()..color = _dark.withValues(alpha: .40)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .16));
    canvas.drawOval(box, Paint()..color = FoodPainter.shade(out, -.12));
    canvas.drawOval(box.deflate(s * .16).shift(light * s * .05), Paint()..color = FoodPainter.shade(out, .16));
    canvas.drawOval(box.deflate(s * .52), Paint()..color = Color.lerp(hole, const Color(0xFF3A2A14), .25)!);
    canvas.drawOval(box.deflate(s * .60).shift(const Offset(.06, .09) * s), Paint()..color = hole);
    canvas.restore();
  }

  void cucumber(Offset at, double size) {
    final path = blob(size, corners: 10, wobble: .03, stretch: rnd(.88, 1));
    final turn = rnd(0, 6.28);
    piece(path, at, turn, const Color(0xFF3F7A2A), depth: .035, contrast: .2, wet: 0, shadow: .45);
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    canvas.scale(.90);
    canvas.drawPath(path, Paint()..color = const Color(0xFFDDECB4));
    canvas.scale(.66);
    canvas.drawPath(path, Paint()..color = const Color(0xFFC5DD92));
    canvas.restore();
    for (var i = 0; i < 7; i++) {
      final a = turn + i * math.pi * 2 / 7;
      canvas.save();
      canvas.translate((at.dx + math.cos(a) * size * .34) * r, (at.dy + math.sin(a) * size * .34) * r);
      canvas.rotate(a);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: size * r * .26, height: size * r * .11), Paint()..color = const Color(0xFFF3F7DC));
      canvas.restore();
    }
    canvas.drawOval(Rect.fromCenter(center: (at + light * size * .4) * r, width: size * r * .5, height: size * r * .2), Paint()..color = const Color(0x77FFFFFF)..maskFilter = MaskFilter.blur(BlurStyle.normal, size * r * .08));
  }

  void tomatoSlice(Offset at, double size) {
    final path = blob(size, corners: 10, wobble: .04);
    final turn = rnd(0, 6.28);
    piece(path, at, turn, const Color(0xFFD42E1C), depth: .035, contrast: .16, wet: 0, shadow: .45);
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    const n = 5;
    for (var i = 0; i < n; i++) {
      canvas.save();
      canvas.rotate(i * math.pi * 2 / n);
      final s = size * r;
      canvas.drawPath(
        smooth([Offset(s * .20, 0), Offset(s * .48, -s * .36), Offset(s * .80, -s * .20), Offset(s * .80, s * .20), Offset(s * .48, s * .36)]),
        Paint()..color = const Color(0xFFF07A45),
      );
      for (var k = 0; k < 4; k++) {
        canvas.drawOval(Rect.fromCenter(center: Offset(s * (.42 + (k % 2) * .20), s * (k < 2 ? -.12 : .12)), width: s * .13, height: s * .08), Paint()..color = const Color(0xFFFBDF9A));
      }
      canvas.restore();
    }
    canvas.restore();
    canvas.drawOval(Rect.fromCenter(center: (at + light * size * .42) * r, width: size * r * .6, height: size * r * .22), Paint()..color = const Color(0x88FFFFFF)..maskFilter = MaskFilter.blur(BlurStyle.normal, size * r * .09));
  }

  void wedge(Offset at, double size, double turn) {
    final s = size * r;
    final path = Path()
      ..moveTo(-s, -s * .06)
      ..quadraticBezierTo(0, -s * .82, s, -s * .06)
      ..quadraticBezierTo(0, s * .62, -s, -s * .06)
      ..close();
    piece(path, at, turn, Color.lerp(const Color(0xFFDC3620), const Color(0xFFC02416), rnd(0, 1))!, depth: .05, contrast: .30, wet: .7, shadow: .5);
    inside(path, at, turn, () {
      canvas.drawPath(
        Path()
          ..moveTo(-s * .72, s * .00)
          ..quadraticBezierTo(0, -s * .22, s * .72, s * .00)
          ..quadraticBezierTo(0, s * .46, -s * .72, s * .00)
          ..close(),
        Paint()..color = const Color(0xFFF2814A).withValues(alpha: .85),
      );
      for (var i = 0; i < 6; i++) {
        canvas.drawOval(Rect.fromCenter(center: Offset(s * (-.42 + i * .17), s * (.05 + (i % 2) * .09)), width: s * .10, height: s * .07), Paint()..color = const Color(0xFFFBE0A0));
      }
    });
  }

  void mushroom(Offset at, double size, double turn) {
    final s = size * r;
    final path = Path()
      ..moveTo(-s, s * .06)
      ..cubicTo(-s * 1.02, -s * .92, s * 1.02, -s * .92, s, s * .06)
      ..cubicTo(s * .92, s * .30, s * .46, s * .16, s * .26, s * .12)
      ..lineTo(s * .30, s * .78)
      ..quadraticBezierTo(0, s * .98, -s * .30, s * .78)
      ..lineTo(-s * .26, s * .12)
      ..cubicTo(-s * .46, s * .16, -s * .92, s * .30, -s, s * .06)
      ..close();
    piece(path, at, turn, const Color(0xFFD9B88A), depth: .04, contrast: .28, wet: .3, shadow: .5, edge: const Color(0xFF7A4E22).withValues(alpha: .8));
    inside(path, at, turn, () {
      final gill = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .13
        ..color = const Color(0xFF7A4A22).withValues(alpha: .75)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .04);
      canvas.drawPath(
        Path()
          ..moveTo(-s * .72, s * .02)
          ..quadraticBezierTo(0, -s * .34, s * .72, s * .02),
        gill,
      );
    });
  }

  void broccoli(Offset at, double size) {
    final turn = rnd(0, 6.28);
    final out = Offset(math.cos(turn), math.sin(turn));
    piece(
      smooth([for (final (x, y) in const [(-1.0, .18), (-1.0, -.20), (-.1, -.36), (.2, 0.0), (-.1, .36)]) Offset(x, y) * size * r]),
      at,
      turn,
      const Color(0xFFA9C96A),
      depth: .05,
      contrast: .3,
      wet: .15,
    );
    final c = at + out * size * .15;
    piece(blob(size * .72, corners: 9, wobble: .12), c, 0, const Color(0xFF2F5E1C), depth: .06, contrast: .34, wet: 0, shadow: .6);
    for (var i = 0; i < 90; i++) {
      final p = spot(1);
      final lit = (.45 + (p.dx * light.dx + p.dy * light.dy) * .45 + rnd(-.1, .1)).clamp(0.0, 1.0);
      final o = (c + p * size * .70) * r;
      final b = size * r * rnd(.07, .12);
      canvas.drawCircle(o + Offset(b * .3, b * .45), b, Paint()..color = const Color(0x66102405));
      canvas.drawCircle(o, b, Paint()..color = Color.lerp(const Color(0xFF2C5C1A), const Color(0xFF8FBE4C), lit)!);
    }
  }

  void chickpea(Offset at, double size) {
    ball(at, size * .95, Color.lerp(const Color(0xFFE6BE78), const Color(0xFFD19E50), rnd(0, 1))!, low: const Color(0xFF96642A), wet: .55);
    canvas.drawArc(
      Rect.fromCircle(center: at * r, radius: size * r * .5),
      rnd(0, 6),
      1.5,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size * r * .14
        ..color = const Color(0xFFA87434).withValues(alpha: .55),
    );
  }

  void avocado(Offset at, double size, double turn) {
    final s = size * r;
    final path = Path()
      ..moveTo(-s * .95, s * .10)
      ..quadraticBezierTo(-s * .2, -s * .95, s * .95, -s * .20)
      ..quadraticBezierTo(s * 1.05, s * .08, s * .78, s * .14)
      ..quadraticBezierTo(-s * .05, -s * .30, -s * .70, s * .34)
      ..quadraticBezierTo(-s * .95, s * .42, -s * .95, s * .10)
      ..close();
    piece(path, at, turn, const Color(0xFFD3DC7E), depth: .05, contrast: .20, wet: .45, shadow: .45, edge: const Color(0xFF5E7E28));
    inside(path, at, turn, () {
      canvas.drawPath(
        Path()
          ..moveTo(-s * .95, s * .10)
          ..quadraticBezierTo(-s * .2, -s * .95, s * .95, -s * .20),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * .34
          ..color = const Color(0xFF8DB046).withValues(alpha: .75)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .08),
      );
    });
  }

  // ---- Leaves -----------------------------------------------------------------------

  /// A whole leaf with a spine: basil, spinach.
  void broadLeaf(Offset at, double size, Color color, {bool shine = false}) {
    final s = size * r;
    final turn = rnd(0, 6.28);
    final c = Color.lerp(color, const Color(0xFF69A83A), rnd(0, .4))!;
    final path = Path()
      ..moveTo(-s, 0)
      ..cubicTo(-s * .55, -s * .70, s * .40, -s * .66, s, 0)
      ..cubicTo(s * .36, s * .62, -s * .60, s * .66, -s, 0)
      ..close();
    piece(path, at, turn, c, depth: .045, contrast: .40, wet: shine ? .55 : .2, shadow: .45);
    inside(path, at, turn, () {
      final vein = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * .045
        ..color = FoodPainter.shade(c, .42).withValues(alpha: .75);
      canvas.drawLine(Offset(-s, 0), Offset(s * .9, 0), vein);
      for (var i = 0; i < 4; i++) {
        final x = s * (-.6 + i * .38);
        for (final k in [-1, 1]) {
          canvas.drawPath(
            Path()
              ..moveTo(x, 0)
              ..quadraticBezierTo(x + s * .18, k * s * .16, x + s * .34, k * s * .42),
            vein..strokeWidth = s * .025,
          );
        }
      }
    });
  }

  /// A frilly piece of lettuce.
  void lettuce(Offset at, double size, Color color) {
    final turn = rnd(0, 6.28);
    final c = Color.lerp(color, const Color(0xFFC3DD72), rnd(0, .6))!;
    const n = 22;
    final path = smooth([
      for (var i = 0; i < n; i++)
        () {
          final a = i / n * math.pi * 2;
          final d = size * (i.isEven ? 1.12 : .86) * (1 + rnd(-.10, .10));
          return Offset(math.cos(a) * d * 1.15, math.sin(a) * d * .9) * r;
        }(),
    ]);
    piece(path, at, turn, c, depth: .05, contrast: .30, wet: 0, shadow: .42);
    inside(path, at, turn, () {
      final s = size * r;
      for (var i = 0; i < 9; i++) {
        final a = -1.2 + i * .3;
        canvas.drawLine(
          Offset(-s * .9, 0),
          Offset(-s * .9 + math.cos(a) * s * 2.1, math.sin(a) * s * 1.3),
          Paint()
            ..strokeWidth = s * .05
            ..color = const Color(0xFFF2F8CC).withValues(alpha: .45),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * .20
          ..color = FoodPainter.shade(c, -.28).withValues(alpha: .38)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .08),
      );
    });
  }

  // ---- Fruit, cheese and small things ----------------------------------------------

  void limeWedge(Offset at, double size, double turn) {
    final s = size * r;
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    Path half(double k) => Path()
      ..moveTo(-s * k, 0)
      ..arcToPoint(Offset(s * k, 0), radius: Radius.circular(s * k), clockwise: false)
      ..close();
    canvas.drawPath(half(1).shift(Offset(s * .06, s * .12)), Paint()..color = const Color(0x77180C04)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .08));
    canvas.drawPath(half(1), Paint()..color = const Color(0xFF4F8E22));
    canvas.drawPath(half(.90), Paint()..color = const Color(0xFFF0F6CE));
    for (var i = 0; i < 4; i++) {
      canvas.save();
      canvas.rotate(math.pi * (i + .5) / 4 - math.pi / 2);
      canvas.drawPath(
        smooth([Offset(0, s * .06), Offset(-s * .10, s * .16), Offset(-s * .30, s * .72), Offset(0, s * .86), Offset(s * .30, s * .72), Offset(s * .10, s * .16)]),
        Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, s), const [Color(0xFFDDF0A0), Color(0xFF9CCB4A)]),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  void berry(Offset at, double size) {
    if (rnd(0, 1) < .55) {
      ball(at, size, const Color(0xFF3B4A86), low: const Color(0xFF161B3E), wet: .45);
      canvas.drawCircle(at * r, size * r * .30, Paint()..color = const Color(0xFF1D2450));
      canvas.drawCircle(at * r, size * r * .16, Paint()..color = const Color(0xFF5A69A8));
    } else {
      ball(at, size, const Color(0xFFC41E42), low: const Color(0xFF6E0A22), wet: 0);
      for (var i = 0; i < 16; i++) {
        final p = spot(.82);
        ball(at + p * size, size * .25, Color.lerp(const Color(0xFFE23A5E), const Color(0xFFB0163A), rnd(0, 1))!, wet: .7);
      }
    }
  }

  void strawberry(Offset at, double size, double turn) {
    final s = size * r;
    final path = smooth([Offset(0, -s * .62), Offset(-s * .62, -s * .50), Offset(-s * .52, s * .18), Offset(0, s * .86), Offset(s * .52, s * .18), Offset(s * .62, -s * .50)]);
    piece(path, at, turn, const Color(0xFFDD2A2E), depth: .05, contrast: .30, wet: .5, shadow: .5);
    inside(path, at, turn, () {
      canvas.drawPath(smooth([Offset(0, -s * .34), Offset(-s * .26, -s * .14), Offset(0, s * .44), Offset(s * .26, -s * .14)]), Paint()..color = const Color(0xFFFBD3C8)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .06));
    });
  }

  Path _rock(double size) {
    final n = 5 + (rnd(0, 2.9)).floor();
    final turn = rnd(0, 6.28);
    final path = Path();
    for (var i = 0; i < n; i++) {
      final a = turn + i / n * math.pi * 2;
      final p = Offset(math.cos(a), math.sin(a)) * size * rnd(.75, 1.15) * r;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  Path rock(double size) => _rock(size);

  void _flake(Offset at, double size, Color color) {
    final s = size * r;
    final path = Path()
      ..moveTo(-s, -s * .25)
      ..quadraticBezierTo(0, -s * rnd(.3, .6), s, -s * .18)
      ..lineTo(s * .86, s * .28)
      ..quadraticBezierTo(0, s * rnd(0, .3), -s * .9, s * .30)
      ..close();
    piece(path, at, rnd(0, 6.28), color, depth: .022, contrast: .22, wet: .12, shadow: .38);
  }

  void _shred(Offset at, double size, Color color) {
    final s = size * r;
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(rnd(0, 6.28));
    final path = Path()
      ..moveTo(-s * .8, 0)
      ..quadraticBezierTo(0, s * rnd(-.5, .5), s * .8, 0);
    Paint line(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * w
      ..color = c;
    canvas.drawPath(path.shift(Offset(s * .06, s * .12)), line(const Color(0x66200C02), .24));
    canvas.drawPath(path, line(FoodPainter.shade(color, -.12), .24));
    canvas.drawPath(path.shift(Offset(0, -s * .04)), line(FoodPainter.shade(color, .30), .12));
    canvas.restore();
  }

  void _seed(Offset at, double size) {
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(rnd(0, 6.28));
    final box = Rect.fromCenter(center: Offset.zero, width: size * r * 1.5, height: size * r * .86);
    canvas.drawOval(box.shift(Offset(size * r * .18, size * r * .28)), Paint()..color = const Color(0x77140803));
    canvas.drawOval(box, Paint()..color = Color.lerp(const Color(0xFFFFF6DA), const Color(0xFFE6C98E), rnd(0, 1))!);
    canvas.restore();
  }

  void _sheet(Offset at, double size, double turn) {
    final s = size * r;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: s * 1.9, height: s * 1.35), Radius.circular(s * .05)));
    piece(path, at, turn, const Color(0xFF22342A), depth: .05, contrast: .18, wet: 0, shadow: .5);
    inside(path, at, turn, () {
      for (var i = 0; i < 26; i++) {
        canvas.drawCircle(Offset(rnd(-.95, .95), rnd(-.65, .65)) * s, s * rnd(.02, .05), Paint()..color = const Color(0xFF4F6E50).withValues(alpha: .6));
      }
      canvas.drawLine(Offset(-s, -s * .5), Offset(s, -s * .62), Paint()..strokeWidth = s * .05..color = const Color(0x448FB08A));
    });
  }

  void _dust(int n, double within, Color a, Color b, double size, {double alpha = .95}) {
    for (var i = 0; i < n; i++) {
      canvas.drawCircle(spot(within) * r, r * rnd(size * .35, size), Paint()..color = Color.lerp(a, b, rnd(0, 1))!.withValues(alpha: alpha * rnd(.55, 1)));
    }
  }

  void swirl(Color color, double within) {
    final k = within * .74;
    final p = Path()..moveTo(-k * r, .02 * r);
    for (var i = 1; i <= 46; i++) {
      final a = i * .26 + math.pi;
      final d = k * (1 - i / 54);
      p.lineTo(math.cos(a) * d * r, math.sin(a) * d * r);
    }
    Paint line(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = r * w
      ..color = c
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .007);
    canvas.drawPath(p.shift(Offset(r * .008, r * .014)), line(const Color(0x33200C02), .042));
    canvas.drawPath(p, line(color.withValues(alpha: .90), .036));
  }

  void drizzle(Color color, double within, {bool glassy = false}) {
    final p = Path();
    const n = 8;
    final pts = [
      for (var i = 0; i < n; i++)
        () {
          final x = -within + 2 * within * i / (n - 1);
          final y = math.sqrt(math.max(0, within * within - x * x)) * .80 + .04;
          return Offset(x + rnd(-.03, .03), (i.isEven ? -y : y) + rnd(-.05, .05)) * r;
        }(),
    ];
    // Poured from a spoon: it turns in loops, never in corners.
    p.moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < n; i++) {
      final a = pts[i - 1], b = pts[i];
      final out = Offset(within * .22 * r, 0);
      final pull = Offset(0, (i.isOdd ? 1 : -1) * within * .34 * r);
      p.cubicTo(a.dx + out.dx, a.dy - pull.dy * .3, b.dx - out.dx * .9, b.dy + pull.dy * .3, b.dx, b.dy);
    }
    Paint line(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = r * w
      ..color = c;
    canvas.save();
    canvas.rotate(.5);
    if (glassy) {
      // Syrup spreads before it runs.
      final pool = blob(within * .80, corners: 11, wobble: .20, stretch: 1.1);
      canvas.drawPath(pool.shift(Offset(r * .012, r * .02)), Paint()..color = const Color(0x44200C02)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .015));
      canvas.drawPath(pool, Paint()..shader = ui.Gradient.radial(FoodPainter.light * within * .5 * r, within * r * 1.5, [FoodPainter.shade(color, .30).withValues(alpha: .62), color.withValues(alpha: .70), FoodPainter.shade(color, -.35).withValues(alpha: .80)], [0, .6, 1]));
      for (var i = 0; i < 4; i++) {
        canvas.drawOval(Rect.fromCenter(center: (FoodPainter.light * within * .48 + spot(.16)) * r, width: r * rnd(.05, .22), height: r * .035), Paint()..color = const Color(0xCCFFFFFF)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .010));
      }
    } else {
      canvas.drawPath(p.shift(Offset(r * .01, r * .018)), line(const Color(0x66200C02), .05)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .01));
      canvas.drawPath(p, line(color.withValues(alpha: .96), .046));
      canvas.drawPath(p.shift(Offset(-r * .008, -r * .010)), line(const Color(0xFFFFFFFF).withValues(alpha: .34), .010));
    }
    canvas.restore();
  }
}
