import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../engine/dish.dart';
import 'bits.dart';
import 'food.dart';

/// Draws any dish from its [Look]. The library's own ten first dishes have
/// hand-set pictures in food.dart, everything else comes through here, also
/// recipes that did not exist a minute ago.
extension Looks on FoodPainter {
  void body(Look look, {int seed = 1}) {
    final one = Color(0xFF000000 | look.tone);
    final two = Color(0xFF000000 | (look.tone2 ?? look.tone));
    final s = (seed % 97) / 9.7;
    final bits = look.bits;
    switch (look.base) {
      case Base.gravy:
        base(0, s, dim(one, .34), lift(one, .16), oil: two, oilAmount: .5, gloss: .95);
        sunk(bits, one, fill: .80);
      case Base.stew:
        base(0, s, dim(two, .10), lift(one, .10), oil: two, oilAmount: .55, gloss: 1);
        sunk(bits, one, fill: .86, more: 1.5);
      case Base.beans:
        base(0, s, dim(one, .40), lift(one, .06), oil: two, oilAmount: .5, gloss: 1);
        for (final p in scatter(54, .88, .145)) {
          bit(bits.isEmpty ? Bit.kidneyBean : bits[_pick(bits.length)], p, rnd(.085, .10));
        }
        _skin(one, 14);
      case Base.soup:
        base(6, s, dim(one, .16), lift(one, .16), oil: lift(two, .22), oilAmount: look.top.contains(Bit.cream) ? .10 : .34, gloss: .9);
        sunk(bits, one, fill: .84, more: bits.length > 2 ? 1.9 : 1.25, shrink: .84);
      case Base.noodleSoup:
        base(6, s, dim(one, .42), lift(one, .12), oil: lift(one, .36), oilAmount: .6, gloss: 1);
        noodles(two, width: .040, bundles: 15, within: .66);
        _pool(one, .26);
        // Toppings sit in their own corners, the way a bowl is built.
        for (final (i, b) in bits.take(4).indexed) {
          final a = .5 + i * math.pi * 2 / math.max(3, bits.length) + .3;
          final at = Offset(math.cos(a), math.sin(a)) * .56;
          for (final p in scatter(b == Bit.corn || b == Bit.pea ? 22 : 6, .24, b == Bit.corn || b == Bit.pea ? .07 : .13)) {
            bit(b, at + p, sizeOf(b) * .85);
          }
        }
      case Base.creamy:
        base(1, s, dim(one, .10), lift(one, .35), gloss: .55);
        sunk(bits, one, fill: .82, more: .8, shrink: .7);
      case Base.dip:
        base(1, s, dim(one, .16), lift(one, .26), gloss: .6);
        _groove(one);
        sunk(bits, one, fill: .80, more: .9, shrink: .55);
      case Base.rice:
        // With things beside it: wedges of colour around a bed of rice.
        rice(grains: 1500, dark: dim(one, .42), pale: lift(one, .3), plump: 1.15);
        if (bits.isNotEmpty) _wedges(bits);
      case Base.friedRice:
        rice(grains: 1150, dark: dim(one, .42), pale: lift(one, .30));
        for (final p in scatter(54, .78, .105)) {
          if (bits.isNotEmpty) _small(bits[_pick(bits.length)], p);
        }
        rice(grains: 260, dark: dim(one, .40), pale: lift(one, .38), size: .88, bed: false);
        for (final p in scatter(34, .80, .14)) {
          if (bits.isNotEmpty) _small(bits[_pick(bits.length)], p);
        }
      case Base.risotto:
        base(1, s, dim(one, .24), lift(one, .22), gloss: .8);
        rice(grains: 520, dark: dim(one, .30), pale: lift(one, .40), size: .94, bed: false, plump: 1.25);
        sunk(bits, one, fill: .78, more: .9);
      case Base.noodles:
        _bed(two, s, .82);
        noodles(one, width: .036, bundles: 40, within: .90);
        _over(bits, 30, .80);
        noodles(one, width: .036, bundles: 8, within: .76);
        _over(bits, 10, .66);
      case Base.spaghetti:
        _bed(two, s, .78);
        noodles(one, width: .024, bundles: 58, within: .90, each: 10);
        _over(bits, 24, .72);
        noodles(one, width: .024, bundles: 12, within: .66, each: 9);
        _over(bits, 12, .56);
      case Base.pasta:
        if (lie == Lie.plate) {
          _bed(two, s, .86);
        } else {
          base(0, s, dim(two, .25), lift(two, .10), oil: lift(two, .2), oilAmount: .3, gloss: 1);
        }
        for (final p in [...scatter(40, .86, .16), ...scatter(34, .74, .17)]) {
          tube(p, .13, one, two);
        }
        _over(bits, 14, .74);
      case Base.lasagne:
        slab(one, two, s, cheese: bits.contains(Bit.cheese) || !bits.contains(Bit.cream));
      case Base.stirFry:
        _bed(two, s, .88);
        final all = bits.isEmpty ? const [Bit.chicken, Bit.greenPepper] : bits;
        for (final p in [...scatter(40, .84, .185), ...scatter(30, .70, .20)]) {
          final b = all[_pick(all.length)];
          bit(b, p, sizeOf(b) * rnd(.92, 1.15));
        }
        _skin(one, 18);
      case Base.salad:
        final leafy = bits.where((b) => b == Bit.parsley || b == Bit.spinach || b == Bit.lettuce).isNotEmpty || bits.isEmpty;
        if (bits.contains(Bit.mozzarella)) {
          _caprese();
        } else if (bits.contains(Bit.corn)) {
          for (final p in [...scatter(170, .88, .085), ...scatter(90, .74, .10)]) {
            bit(rnd(0, 1) < .10 ? Bit.redOnion : Bit.corn, p, .09);
          }
          for (var i = 0; i < 26; i++) {
            canvas.drawCircle(spot(.8) * r, r * rnd(.012, .034), Paint()..color = const Color(0xFF3A1E08).withValues(alpha: .55)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .008));
          }
        } else {
          if (bits.contains(Bit.parsley)) {
            for (final p in [...scatter(80, .88, .125), ...scatter(60, .80, .135)]) {
              leaf(p, rnd(.10, .15), color: const Color(0xFF3C8A2C));
            }
          } else if (leafy || bits.length < 3) {
            for (final p in [...scatter(14, .78, .26), ...scatter(10, .55, .24)]) {
              lettuce(p, rnd(.22, .30), const Color(0xFF8CC23E));
            }
          } else {
            base(2, s, dim(one, .6), dim(two, .2), gloss: .6, size: .80);
          }
          final top = [for (final b in bits) if (b != Bit.lettuce && b != Bit.parsley) b];
          if (top.isNotEmpty) {
            for (final p in [...scatter(leafy ? 22 : 34, .82, leafy ? .24 : .20), ...scatter(leafy ? 8 : 18, .62, .24)]) {
              final b = top[_pick(top.length)];
              bit(b, p, sizeOf(b) * rnd(1, 1.2));
            }
          }
        }
      case Base.crumble:
        base(2, s, dim(two, .20), lift(one, .06), gloss: .5);
        for (final p in [...scatter(80, .88, .12), ...scatter(60, .80, .12)]) {
          piece(rock(rnd(.035, .075)), p, 0, Color.lerp(lift(one, .18), two, rnd(0, .8))!, depth: .025, contrast: .26, wet: 0, shadow: .5);
        }
      case Base.scramble:
        _bed(two, s, .84);
        // Soft curds: each is a few small folds that set against each other.
        for (final p in [...scatter(18, .74, .24), ...scatter(13, .56, .22)]) {
          final turn = rnd(0, 6.28);
          final tone = Color.lerp(dim(one, .07), lift(one, .34), rnd(0, 1))!;
          for (var i = 0; i < 5; i++) {
            final a = turn + i * 1.35;
            final at = p + Offset(math.cos(a), math.sin(a)) * (i == 4 ? .02 : rnd(.055, .095));
            piece(blob(rnd(.06, .095), corners: 9, wobble: .20, stretch: rnd(1.2, 2.0)), at, a + rnd(-.5, .5), lift(tone, rnd(0, .18)), depth: .035, contrast: .30, wet: .4, shadow: i == 4 ? .18 : .34);
          }
        }
        _over(bits, 16, .76);
      case Base.roast:
        for (final p in [...scatter(22, .78, .27), ...scatter(12, .56, .26)]) {
          final b = bits.isEmpty ? Bit.potato : bits[_pick(bits.length)];
          bit(b, p, sizeOf(b) * 1.15);
        }
      case Base.fries:
        fries(one, two);
      case Base.steak:
        _sideOf(bits);
        steak(one, two, s);
      case Base.chicken:
        bits.contains(Bit.potato) || bits.contains(Bit.carrot) ? _roastBird(one, two, bits, s) : _sliced(one, two, bits, s);
      case Base.fish:
        if (bits.isNotEmpty) {
          for (final p in scatter(20, .86, .24)) {
            final b = bits[_pick(bits.length)];
            bit(b, p, sizeOf(b) * 1.05);
          }
        }
        fillet(const Offset(-.02, -.28), .76, -.22, one, two, s);
        fillet(const Offset(.05, .34), .72, -.10, one, two, s + 4);
      case Base.meatballs:
        final green = two.g > two.r;
        if (!green) _bed(two, s, .86);
        final at = [for (var i = 0; i < 7; i++) i == 0 ? Offset.zero : Offset(math.cos(i * math.pi / 3), math.sin(i * math.pi / 3)) * .50];
        for (final (i, p) in at.indexed) {
          _patty(p + Offset(rnd(-.03, .03), rnd(-.03, .03)), .25, one, s + i, inside: i == 2 || i == 5 ? (green ? two : lift(one, .3)) : null);
        }
        _over(bits, 8, .8);
      case Base.skewers:
        for (final (i, y) in const [-.46, .0, .46].indexed) {
          canvas.save();
          canvas.rotate(-.32);
          final stick = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(-.98 * r, (y - .018) * r, .98 * r, (y + .018) * r), Radius.circular(r * .02)));
          piece(stick, Offset.zero, 0, const Color(0xFFE2BE80), depth: .03, contrast: .3, wet: 0);
          final all = bits.isEmpty ? const [Bit.chicken, Bit.greenPepper] : bits;
          for (var k = 0; k < 6; k++) {
            final b = all[(k + i) % all.length];
            bit(b, Offset(-.62 + k * .25, y), math.max(.14, sizeOf(b)));
          }
          canvas.restore();
        }
      case Base.fritters:
        for (final (i, p) in const [Offset(-.50, -.42), Offset(.02, -.60), Offset(.52, -.36), Offset(-.62, .12), Offset(.62, .18), Offset(-.34, .56), Offset(.22, .62), Offset(-.10, -.06), Offset(.24, .10)].indexed) {
          fritter(p + Offset(rnd(-.05, .05), rnd(-.05, .05)), rnd(.27, .33), one, two, s + i * 3);
        }
      case Base.dumplings:
        for (var i = 0; i < 7; i++) {
          final a = i * math.pi * 2 / 7 + .2;
          dumpling(Offset(math.cos(a), math.sin(a)) * .62, .31, a + math.pi / 2, one, two);
        }
        dumpling(const Offset(0, .0), .31, .5, one, two);
      case Base.sushi:
        onigiri(const Offset(-.42, -.34), .50, -.18, one, two);
        onigiri(const Offset(.46, -.22), .50, .22, one, two);
        onigiri(const Offset(-.05, .48), .50, .04, one, two);
      case Base.tacos:
        for (final (i, x) in const [-.60, .0, .60].indexed) {
          taco(Offset(x, 0), .88, one, two, bits, s + i);
        }
      case Base.wrap:
        for (final (i, a) in const [-2.5, -.95, .62, 2.2].indexed) {
          _quarter(Offset(math.cos(a), math.sin(a)) * .40, a, one, two, s + i, bits);
        }
      case Base.burger:
        burger(one, two, bits, s);
      case Base.sandwich:
        _sandwich(const Offset(-.20, -.26), 0, one, two, s);
        _sandwich(const Offset(.20, .28), math.pi, one, two, s + 3);
      case Base.toast:
        _slice(const Offset(-.38, -.14), .64, -.16, one, two, s, bits);
        _slice(const Offset(.40, .18), .64, .12, one, two, s + 3, bits);
      case Base.pizza:
        pizza(one, two, bits, s);
      case Base.flatbread:
        base(3, s, dim(one, .06), lift(one, .34), gloss: .10);
      case Base.friedEggs:
        base(0, s, dim(one, .30), lift(one, .08), oil: lift(one, .22), oilAmount: .5, gloss: 1);
        sunk(bits, one, fill: .86, more: 1.4);
        for (final p in const [Offset(-.38, -.34), Offset(.38, -.30), Offset(-.34, .38), Offset(.40, .36)]) {
          friedEgg(p + Offset(rnd(-.04, .04), rnd(-.04, .04)), .32);
        }
      case Base.omelette:
        omelette(one, two, s);
      case Base.pancakes:
        pancakes(one, two, s);
      case Base.cake:
        cake(one, two, s);
      case Base.cookies:
        for (final p in const [Offset(-.42, -.36), Offset(.40, -.40), Offset(0, .02), Offset(-.40, .46), Offset(.46, .40)]) {
          cookie(p, .35, one, two, s + p.dx * 7 + p.dy * 3);
        }
      case Base.iceCream:
        for (final (i, p) in const [Offset(-.32, .20), Offset(.34, .22), Offset(.0, -.28)].indexed) {
          scoop(p, .44, i == 1 ? lift(two, .25) : one, s + i);
        }
    }
  }

  /// The last touch. Solid food carries its toppings in the middle, wet food
  /// up to the rim.
  void finish(Look look) {
    final within = switch (look.base) {
      Base.burger || Base.steak || Base.omelette || Base.pancakes || Base.cake || Base.toast || Base.sandwich => .42,
      Base.sushi || Base.dumplings || Base.tacos || Base.skewers || Base.fries => .70,
      Base.dip || Base.creamy => .46,
      Base.lasagne || Base.iceCream => .50,
      _ => .62,
    };
    if (look.base == Base.burger) return; // Its sesame is baked in.
    // Syrup is poured first, the fruit sits on it.
    if (look.top.contains(Bit.syrup)) top(Bit.syrup, within: within * 1.25);
    for (final (i, b) in look.top.indexed) {
      if (b != Bit.syrup) top(b, within: within, turn: i);
    }
    if (look.base == Base.dip || look.base == Base.soup) {
      // A thread of good oil.
      for (var i = 0; i < 7; i++) {
        final p = spot(.42) * r;
        canvas.drawOval(Rect.fromCenter(center: p, width: r * rnd(.05, .16), height: r * rnd(.04, .09)), Paint()..color = const Color(0xFFE2A81C).withValues(alpha: .50));
      }
    }
  }

  // ---- Helpers ------------------------------------------------------------------

  /// Food gets warmer as it gets darker, not greyer.
  static Color dim(Color c, double by) => Color.from(
    alpha: 1,
    red: (c.r * (1 - by * .84)).clamp(0, 1),
    green: (c.g * (1 - by * 1.06)).clamp(0, 1),
    blue: (c.b * (1 - by * 1.28)).clamp(0, 1),
  );
  static Color lift(Color c, double by) => FoodPainter.shade(c, by);
  int _pick(int n) => n <= 1 ? 0 : rnd(0, n.toDouble()).floor().clamp(0, n - 1);

  /// A thin sauce or a shadow under a heap, so food never floats.
  void _bed(Color c, double s, double size) {
    if (lie == Lie.plate) {
      base(0, s, dim(c, .30), c, oil: lift(c, .2), oilAmount: .3, gloss: 1, size: size);
    } else {
      base(0, s, dim(c, .30), lift(c, .05), oil: lift(c, .2), oilAmount: .3, gloss: 1);
    }
  }

  /// Pieces half under the surface: each is drawn, then the sauce closes over
  /// its lower edge.
  void sunk(List<Bit> bits, Color sauce, {double fill = .8, double more = 1, double shrink = 1}) {
    if (bits.isEmpty) return;
    final big = bits.map(sizeOf).reduce(math.max) * shrink;
    final gap = big * 2.0 / more;
    for (final p in scatter((11 * more * .03 / (big * big)).round().clamp(8, 40), fill, gap)) {
      final b = bits[_pick(bits.length)];
      final size = sizeOf(b) * shrink * rnd(.9, 1.15);
      bit(b, p, size);
      canvas.drawOval(
        Rect.fromCenter(center: (p - FoodPainter.light * size * .95) * r, width: size * r * rnd(1.2, 1.9), height: size * r * rnd(.5, .9)),
        Paint()
          ..color = sauce.withValues(alpha: .80)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * r * .16),
      );
    }
  }

  /// Sauce that clings to what is on top.
  void _skin(Color c, int n) {
    for (var i = 0; i < n; i++) {
      canvas.drawOval(
        Rect.fromCenter(center: spot(.78) * r, width: r * rnd(.05, .16), height: r * rnd(.03, .07)),
        Paint()
          ..color = lift(c, .12).withValues(alpha: .42)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .012),
      );
    }
  }

  void _over(List<Bit> bits, int n, double within) {
    if (bits.isEmpty) return;
    for (final p in scatter(n, within, .14)) {
      final b = bits[_pick(bits.length)];
      b == Bit.egg ? _small(b, p) : bit(b, p, sizeOf(b) * rnd(.85, 1.1));
    }
  }

  /// Diced small, for rice.
  void _small(Bit b, Offset p) {
    switch (b) {
      case Bit.pea || Bit.corn || Bit.nuts || Bit.raisin:
        bit(b, p, .085);
      case Bit.egg:
        piece(blob(rnd(.07, .11), corners: 7, wobble: .3, stretch: 1.3), p, rnd(0, 6), const Color(0xFFFAD55A), depth: .03, contrast: .26, wet: .4);
      case Bit.carrot:
        dice(p, .05, const Color(0xFFF08A26));
      default:
        bit(b, p, sizeOf(b) * .62);
    }
  }

  void _groove(Color c) {
    for (final (k, w, a) in [(.62, .16, .16), (.36, .13, .15)]) {
      final box = Rect.fromCircle(center: Offset(r * .02, 0), radius: r * k);
      Paint line(Color c) => Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * w
        ..color = c
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .035);
      canvas.drawArc(box, .4, 5.0, false, line(dim(c, .55).withValues(alpha: a + .08)));
      canvas.drawArc(box.shift(Offset(r * .03, r * .045)), .4, 5.0, false, line(const Color(0xFFFFFFFF).withValues(alpha: a + .10)));
    }
  }

  /// Broth over the edge of what stands in it.
  void _pool(Color c, double width) {
    canvas.drawCircle(
      Offset.zero,
      r * (1 - width * .30),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * width
        ..color = dim(c, .16).withValues(alpha: .50)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .07),
    );
  }

  /// Piles of vegetables around the rim of a bowl of rice.
  void _wedges(List<Bit> bits) {
    final n = math.max(bits.length, 3);
    if (bits.length == 1) {
      // Fruit beside sweet rice.
      for (var i = 0; i < 8; i++) {
        final a = -.62 + i * .19;
        final at = const Offset(-.30, .10) + Offset(math.cos(a), math.sin(a)) * .72;
        piece(blob(.30, corners: 10, wobble: .05, stretch: .42), at, a + math.pi / 2 + .05, Color.lerp(const Color(0xFFFFBE32), const Color(0xFFF49A10), rnd(0, 1))!, depth: .045, contrast: .26, wet: .5, shadow: .42);
      }
      return;
    }
    for (var i = 0; i < bits.length; i++) {
      final a = -math.pi / 2 + i * math.pi * 2 / n;
      final at = Offset(math.cos(a), math.sin(a)) * .56;
      final size = sizeOf(bits[i]);
      for (final p in [...scatter(13, .25, .10), ...scatter(8, .17, .10)]) {
        bit(bits[i], at + p, math.min(.15, size));
      }
    }
  }

  // ---- Noodles --------------------------------------------------------------------

  /// Bundles of strands that curl around each other.
  void noodles(Color tone, {required double width, required int bundles, required double within, int each = 7}) {
    Paint line(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * w
      ..color = c;
    for (var b = 0; b < bundles; b++) {
      final high = b / math.max(1, bundles - 1);
      // Every bundle is an arc of a circle somewhere in the heap.
      final reach = within * (1 - high * .35);
      final mid = spot(reach * .72);
      final bend = rnd(.16, .52) * within / .8;
      final from = rnd(0, 6.28);
      final sweep = rnd(1.5, 3.9) * (rnd(0, 1) < .5 ? -1 : 1);
      final centre = mid - Offset(math.cos(from + sweep / 2), math.sin(from + sweep / 2)) * bend * .6;
      for (var k = 0; k < each; k++) {
        final d = bend + (k - each / 2) * width * 1.02;
        if (d < width) continue;
        final path = Path();
        const n = 14;
        for (var i = 0; i <= n; i++) {
          final t = i / n;
          final a = from + sweep * t + k * .03;
          var p = centre + Offset(math.cos(a), math.sin(a)) * (d + .02 * math.sin(t * 5 + k * .7 + b));
          // Nothing hangs over the edge of the heap.
          if (p.distance > reach) p = p / p.distance * (reach - (p.distance - reach) * .25);
          i == 0 ? path.moveTo(p.dx * r, p.dy * r) : path.lineTo(p.dx * r, p.dy * r);
        }
        final lit = (.45 + .40 * high + (mid.dx * FoodPainter.light.dx + mid.dy * FoodPainter.light.dy) * .35 + rnd(-.12, .12)).clamp(0.0, 1.0);
        final c = Color.lerp(dim(tone, .26), Color.lerp(tone, const Color(0xFFFFEDB4), .45)!, lit)!;
        canvas.drawPath(path.shift(Offset(r * width * .35, r * width * .60)), line(const Color(0xFF4A1E04).withValues(alpha: .26), width * 1.15));
        canvas.drawPath(path, line(dim(c, .20), width));
        canvas.drawPath(path.shift(Offset(-r * width * .08, -r * width * .12)), line(c, width * .72));
        canvas.drawPath(path.shift(Offset(-r * width * .20, -r * width * .26)), line(const Color(0xFFFFF6D2).withValues(alpha: .14 + .44 * lit), width * .20));
      }
    }
  }

  void tube(Offset at, double size, Color tone, Color sauce) {
    final s = size * r;
    final turn = rnd(0, 6.28);
    final path = Path()
      ..moveTo(-s * .92, -s * .36)
      ..lineTo(s * 1.0, -s * .36)
      ..lineTo(s * .84, s * .36)
      ..lineTo(-s * 1.08, s * .36)
      ..close();
    final c = Color.lerp(tone, sauce, rnd(0, .22))!;
    piece(path, at, turn, c, depth: .05, contrast: .30, wet: 0, shadow: .52);
    inside(path, at, turn, () {
      for (var i = 0; i < 6; i++) {
        canvas.drawLine(
          Offset(-s * 1.2, s * (-.30 + i * .12)),
          Offset(s * 1.2, s * (-.30 + i * .12)),
          Paint()
            ..strokeWidth = s * .03
            ..color = dim(c, .35).withValues(alpha: .40),
        );
      }
      canvas.drawLine(Offset(-s, -s * .18), Offset(s, -s * .18), Paint()..strokeWidth = s * .13..color = const Color(0x77FFFFFF)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .05));
    });
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    canvas.drawOval(Rect.fromCenter(center: Offset(s * .92, 0), width: s * .30, height: s * .72), Paint()..color = lift(c, .12));
    canvas.drawOval(Rect.fromCenter(center: Offset(s * .93, 0), width: s * .18, height: s * .50), Paint()..color = dim(sauce, .45));
    canvas.restore();
  }

  // ---- Built food ------------------------------------------------------------------

  /// Fills a shape with one of the food surfaces.
  void surface(Path path, Offset at, double turn, int kind, double s, Color low, Color high, {Color? spot, double amount = 0, double gloss = .4, double depth = .06, double shadow = .5, double size = 1}) {
    canvas.save();
    canvas.translate((at.dx - FoodPainter.light.dx * depth) * r, (at.dy - FoodPainter.light.dy * depth) * r);
    canvas.rotate(turn);
    canvas.drawPath(path, Paint()..color = const Color(0xFF1C0B04).withValues(alpha: shadow)..maskFilter = MaskFilter.blur(BlurStyle.normal, depth * r * .5));
    canvas.restore();
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    canvas.clipPath(path);
    canvas.rotate(-turn);
    final shader = art.foodShader(kind, s, r * size * 1.6, low, high, spot ?? high, amount, gloss, edge: 2);
    final box = Rect.fromCircle(center: Offset.zero, radius: r * 1.6);
    canvas.drawRect(box, shader == null ? (Paint()..color = Color.lerp(low, high, .55)!) : (Paint()..shader = shader));
    canvas.restore();
    // Light on the near edge, shade on the far one.
    final b = path.getBounds();
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    canvas.clipPath(path);
    final c = math.cos(-turn), q = math.sin(-turn);
    final dir = Offset(FoodPainter.light.dx * c - FoodPainter.light.dy * q, FoodPainter.light.dx * q + FoodPainter.light.dy * c);
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(b.center + dir * b.longestSide * .55, b.center - dir * b.longestSide * .55, const [Color(0x30FFFFFF), Color(0x00FFFFFF), Color(0x00000000), Color(0x59180602)], [0, .35, .62, 1]),
    );
    canvas.restore();
  }

  void _rim(Path path, Offset at, double turn, Color c, double width) {
    inside(path, at, turn, () {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * width
          ..color = c
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * width * .30),
      );
    });
  }

  void fries(Color one, Color two) {
    for (var i = 0; i < 58; i++) {
      final high = i / 57;
      final at = spot(.66 - .30 * high);
      final turn = rnd(0, 3.14);
      final l = rnd(.26, .44) * r, w = rnd(.045, .062) * r;
      final path = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: l * 2, height: w * 2), Radius.circular(w * .35)));
      final c = Color.lerp(one, lift(one, .28), rnd(0, 1))!;
      piece(path, at, turn, c, depth: .045, contrast: .24, wet: 0, shadow: .42);
      inside(path, at, turn, () {
        // Darker tips and one bright edge.
        for (final k in [-1, 1]) {
          canvas.drawCircle(Offset(k * l, 0), w * 1.5, Paint()..color = two.withValues(alpha: .75)..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .5));
        }
        canvas.drawLine(Offset(-l, -w * .62), Offset(l, -w * .62), Paint()..strokeWidth = w * .45..color = const Color(0xFFFFF0B8).withValues(alpha: .65));
        canvas.drawLine(Offset(-l, w * .8), Offset(l, w * .8), Paint()..strokeWidth = w * .5..color = dim(two, .25).withValues(alpha: .55));
      });
    }
    for (var i = 0; i < 70; i++) {
      canvas.drawCircle(spot(.7) * r, r * rnd(.004, .009), Paint()..color = const Color(0xEEFFFFFF));
    }
  }

  void _sideOf(List<Bit> bits) {
    final b = bits.firstOrNull ?? Bit.potato;
    for (final p in const [Offset(.52, -.56), Offset(.72, -.28), Offset(.22, -.70), Offset(.46, -.28), Offset(.74, .04)]) {
      bit(b, p, sizeOf(b) * 1.05);
    }
  }

  void steak(Color one, Color two, double s) {
    final whole = smooth([
      for (final (x, y) in const [(-.60, -.34), (-.20, -.46), (.16, -.36), (.22, .02), (.10, .36), (-.34, .44), (-.66, .24), (-.76, -.06)]) Offset(x, y) * r,
    ]);
    const at = Offset(-.10, -.02);
    surface(whole, at, 0, 7, s, dim(one, .45), lift(one, .12), spot: const Color(0xFF241008), amount: .8, gloss: .9, depth: .09);
    _rim(whole, at, 0, const Color(0xFFE6C08A), .05);
    inside(whole, at, 0, () {
      for (var i = -6; i < 7; i++) {
        canvas.drawLine(Offset(i * .17 - .5, -.8) * r, Offset(i * .17 + .4, .8) * r, Paint()..strokeWidth = r * .042..color = const Color(0xFF1C0A04).withValues(alpha: .62)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .008));
      }
    });
    // Slices cut off and laid down, pink in the middle.
    for (var i = 0; i < 4; i++) {
      final p = Offset(.10 + i * .165, .18 + i * .11);
      const turn = .52;
      final w = .092 * r, h = (.44 - i * .035) * r;
      final path = smooth([Offset(-w * .8, -h * .86), Offset(0, -h), Offset(w * .8, -h * .88), Offset(w * rnd(.92, 1.1), 0), Offset(w * .8, h * .88), Offset(0, h), Offset(-w * .8, h * .86), Offset(-w * rnd(.92, 1.1), 0)]);
      piece(path, p, turn, dim(one, .05), depth: .06, contrast: .25, wet: 0, shadow: .55);
      inside(path, p, turn, () {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w * 1.46, height: h * 1.80), Radius.circular(w * .6)),
          Paint()
            ..shader = ui.Gradient.linear(Offset(-w * .8, 0), Offset(w * .8, 0), [lift(one, .30), two, lift(two, .10), two, lift(one, .30)], [0, .28, .5, .72, 1]),
        );
        for (var k = 0; k < 7; k++) {
          canvas.drawLine(Offset(rnd(-.5, .5) * w, rnd(-.9, .9) * h), Offset(rnd(-.5, .5) * w, rnd(-.9, .9) * h), Paint()..strokeWidth = r * .006..color = const Color(0x55FFE2D0));
        }
        canvas.drawOval(Rect.fromCenter(center: Offset(-w * .2, -h * .4), width: w * .7, height: h * .5), Paint()..color = const Color(0x66FFFFFF)..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .3));
      });
    }
  }

  void _roastBird(Color one, Color two, List<Bit> bits, double s) {
    for (final p in scatter(24, .88, .25).where((p) => p.distance > .42)) {
      final b = bits[_pick(bits.length)];
      bit(b, p, sizeOf(b) * 1.1);
    }
    Path leg(double k) => smooth([for (final (x, y) in const [(.06, .10), (.34, .00), (.52, .24), (.40, .56), (.20, .74), (.14, .78), (.10, .62), (.04, .40)]) Offset(x * k, y) * r]);
    final trunk = smooth([for (final (x, y) in const [(0.0, -.62), (.34, -.52), (.48, -.16), (.42, .26), (.18, .46), (-.18, .46), (-.42, .26), (-.48, -.16), (-.34, -.52)]) Offset(x, y) * r]);
    for (final k in [-1.0, 1.0]) {
      final wing = smooth([for (final (x, y) in const [(.30, -.42), (.56, -.34), (.64, -.02), (.50, .06), (.38, -.12)]) Offset(x * k, y) * r]);
      surface(wing, Offset.zero, 0, 4, s + k, dim(one, .28), lift(one, .12), spot: two, amount: .8, gloss: .9, depth: .05);
    }
    surface(trunk, Offset.zero, 0, 4, s, dim(one, .12), lift(one, .28), spot: two, amount: .55, gloss: 1, depth: .09);
    for (final k in [-1.0, 1.0]) {
      surface(leg(k), Offset(-.02 * k, -.02), 0, 4, s + k * 2, dim(one, .16), lift(one, .24), spot: two, amount: .7, gloss: 1, depth: .05);
      // The bone.
      ball(Offset(.15 * k, .76), .055, const Color(0xFFF1E2C0), wet: .2);
    }
    inside(trunk, Offset.zero, 0, () {
      // Breast bone and the shine of the butter.
      canvas.drawLine(Offset(0, -.5 * r), Offset(0, .16 * r), Paint()..strokeWidth = r * .05..color = dim(two, .2).withValues(alpha: .45)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .03));
      for (final x in [-.22, .20]) {
        canvas.drawOval(Rect.fromCenter(center: Offset(x - .03, -.26) * r, width: r * .20, height: r * .38), Paint()..color = const Color(0x8CFFF3D2)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .05));
      }
      for (var i = 0; i < 60; i++) {
        canvas.drawCircle(spot(.5) * r, r * rnd(.004, .010), Paint()..color = const Color(0xFF3A1E08).withValues(alpha: .5));
      }
    });
  }

  void _sliced(Color one, Color two, List<Bit> bits, double s) {
    for (final p in scatter(12, .80, .26)) {
      if (bits.isNotEmpty) bit(bits[_pick(bits.length)], p, .17);
    }
    for (final (i, p) in [...scatter(22, .66, .21), ...scatter(12, .42, .20)].indexed) {
      final l = rnd(.17, .25) * r, w = rnd(.075, .105) * r;
      final path = smooth([Offset(-l, -w * .6), Offset(-l * .3, -w * 1.1), Offset(l * .7, -w), Offset(l, w * .1), Offset(l * .5, w), Offset(-l * .5, w * .9), Offset(-l * 1.05, w * .3)]);
      final turn = rnd(0, 3.14);
      surface(path, p, turn, 7, s + i, dim(two, .05), lift(one, .30), spot: dim(two, .45), amount: .75, gloss: 1, depth: .055, size: .6);
    }
  }

  void fillet(Offset at, double size, double turn, Color one, Color two, double s) {
    final path = smooth([
      for (final (x, y) in const [(-1.0, -.16), (-.55, -.44), (.15, -.46), (.72, -.30), (1.04, .02), (.70, .30), (.05, .42), (-.62, .38), (-1.0, .16)]) Offset(x, y) * size * r,
    ]);
    surface(path, at, turn, 7, s, one, lift(one, .42), spot: two, amount: .55, gloss: .8, depth: .075, size: 1.5);
    inside(path, at, turn, () {
      // Flakes show as pale arcs across the fillet.
      for (var i = 0; i < 9; i++) {
        final x = (-.86 + i * .22) * size * r;
        canvas.drawPath(
          Path()
            ..moveTo(x, -size * r * .5)
            ..quadraticBezierTo(x + size * r * .24, 0, x, size * r * .5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = size * r * .035
            ..color = lift(one, .72).withValues(alpha: .60)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * r * .008),
        );
      }
    });
    _rim(path, at, turn, dim(two, .12).withValues(alpha: .75), .035);
  }

  void _patty(Offset at, double size, Color c, double s, {Color? inside}) {
    final path = blob(size, corners: 12, wobble: .06);
    surface(path, at, 0, 2, s, dim(c, .36), lift(c, .14), gloss: .6, depth: .07, size: .55);
    if (inside == null) return;
    // Broken open, so you see it is cooked through.
    final cut = blob(size * .78, corners: 10, wobble: .07);
    surface(cut, at, 0, 2, s + 3, dim(inside, .18), lift(inside, .24), gloss: .3, depth: .012, shadow: .4, size: .4);
  }

  /// Red fried food is glazed, golden fried food is dry.
  static bool saucy(Color c) => c.r > c.g * 2.2;

  void fritter(Offset at, double size, Color one, Color two, double s) {
    final path = blob(size, corners: 17, wobble: .17);
    surface(path, at, 0, saucy(one) ? 5 : 2, s, dim(two, .16), lift(one, saucy(one) ? .10 : .18), spot: dim(two, .2), amount: .5, gloss: saucy(one) ? 1 : .75, depth: .07, size: .55);
    for (var i = 0; i < (saucy(one) ? 5 : 20); i++) {
      final p = at + spot(size * .92);
      piece(rock(rnd(.02, .05)), p, 0, Color.lerp(lift(one, .34), two, rnd(0, 1))!, depth: .02, contrast: .3, wet: .15, shadow: .45);
    }
  }

  void dumpling(Offset at, double size, double turn, Color one, Color two) {
    final s = size * r;
    final path = smooth([Offset(-s, s * .28), Offset(-s * .78, -s * .30), Offset(0, -s * .58), Offset(s * .78, -s * .30), Offset(s, s * .28), Offset(s * .40, s * .52), Offset(-s * .40, s * .52)]);
    piece(path, at, turn, one, depth: .07, contrast: .20, wet: .35, shadow: .48);
    inside(path, at, turn, () {
      // Browned where it stood in the pan.
      canvas.drawOval(Rect.fromCenter(center: Offset(0, s * .52), width: s * 1.9, height: s * .62), Paint()..color = two.withValues(alpha: .80)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .10));
      canvas.drawOval(Rect.fromCenter(center: Offset(0, s * .04), width: s * 1.3, height: s * .5), Paint()..color = dim(one, .12).withValues(alpha: .45)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .14));
    });
    canvas.save();
    canvas.translate(at.dx * r, at.dy * r);
    canvas.rotate(turn);
    for (var i = 0; i < 7; i++) {
      final x = -.66 + i * .22;
      final y = -.46 + x * x * .42;
      canvas.drawPath(
        Path()
          ..moveTo(x * s, (y - .12) * s)
          ..quadraticBezierTo((x + .10) * s, (y + .06) * s, (x + .02) * s, (y + .30) * s),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = s * .05
          ..color = dim(one, .34).withValues(alpha: .55)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .012),
      );
      canvas.drawOval(Rect.fromCenter(center: Offset((x - .05) * s, (y - .05) * s), width: s * .15, height: s * .26), Paint()..color = lift(one, .55).withValues(alpha: .60)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .025));
    }
    canvas.restore();
  }

  void onigiri(Offset at, double size, double turn, Color one, Color two) {
    final s = size * r;
    final path = smooth([Offset(0, -s * 1.02), Offset(-s * .56, -s * .42), Offset(-s * 1.02, s * .56), Offset(-s * .48, s * .86), Offset(s * .48, s * .86), Offset(s * 1.02, s * .56), Offset(s * .56, -s * .42)]);
    piece(path, at, turn, dim(one, .10), depth: .08, contrast: .16, wet: 0, shadow: .5);
    inside(path, at, turn, () {
      for (var i = 0; i < 230; i++) {
        final p = Offset(rnd(-1, 1) * s, rnd(-1, .95) * s);
        final lit = (.72 - p.dx / s * .16 - p.dy / s * .22 + rnd(-.1, .1)).clamp(0.0, 1.0);
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(rnd(0, 3.1));
        final g = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: s * .19, height: s * .10), Radius.circular(s * .05));
        canvas.drawRRect(g.shift(Offset(s * .012, s * .022)), Paint()..color = const Color(0x50604E30));
        canvas.drawRRect(g, Paint()..color = Color.lerp(dim(one, .18), lift(one, .6), lit)!);
        canvas.restore();
      }
    });
    final band = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(-s * .42, s * .10, s * .42, s * .92), Radius.circular(s * .05)));
    inside(path, at, turn, () {
      canvas.drawPath(band, Paint()..shader = ui.Gradient.linear(Offset(-s * .4, 0), Offset(s * .4, s * .9), [lift(two, .10), two, dim(two, .4)], [0, .5, 1]));
      for (var i = 0; i < 14; i++) {
        canvas.drawCircle(Offset(rnd(-.4, .4), rnd(.14, .84)) * s, s * rnd(.01, .03), Paint()..color = const Color(0x554F7A50));
      }
    });
  }

  /// A taco standing up, seen from above: shell, filling, shell.
  void taco(Offset at, double size, Color one, Color two, List<Bit> bits, double s) {
    final h = size * r, w = .30 * r;
    Path shell(double k) => Path()
      ..moveTo(k * w * .10, -h)
      ..cubicTo(k * w * 1.05, -h * .72, k * w * 1.12, h * .72, k * w * .10, h)
      ..cubicTo(k * w * .34, h * .5, k * w * .34, -h * .5, k * w * .10, -h)
      ..close();
    final hull = Path()
      ..moveTo(0, -h)
      ..cubicTo(w * 1.2, -h * .72, w * 1.2, h * .72, 0, h)
      ..cubicTo(-w * 1.2, h * .72, -w * 1.2, -h * .72, 0, -h)
      ..close();
    surface(hull, at, 0, 2, s, dim(two, .3), lift(two, .1), gloss: .6, depth: .07, size: .5);
    surface(shell(-1), at, 0, 3, s, dim(one, .10), lift(one, .26), gloss: .1, depth: .02, size: .7);
    final all = [for (final b in bits) if (b != Bit.lettuce) b];
    if (bits.contains(Bit.lettuce)) {
      for (var i = 0; i < 10; i++) {
        lettuce(at + Offset(rnd(-.05, .07), -size * .82 + i * size * .18), .105, const Color(0xFF8CC23E));
      }
    }
    for (var i = 0; i < 30; i++) {
      final t = i / 29;
      final wide = .15 * math.sin(math.pi * (.08 + .84 * t));
      final p = at + Offset(rnd(-wide, wide), -size * .86 + t * size * 1.72);
      final b = all.isEmpty ? Bit.beef : all[i % all.length];
      bit(b, p, math.min(.125, sizeOf(b) * .80));
    }
    surface(shell(1), at, 0, 3, s + 5, dim(one, .16), lift(one, .18), gloss: .1, depth: .03, shadow: .6, size: .7);
  }

  void _quarter(Offset at, double a, Color one, Color two, double s, List<Bit> bits) {
    // A quarter of a folded tortilla, its point in the middle.
    final k = .62 * r;
    final path = Path()
      ..moveTo(-k * .52, 0)
      ..lineTo(k * .42, -k * .58)
      ..quadraticBezierTo(k * .78, 0, k * .42, k * .58)
      ..close();
    final turn = a;
    // What leaks out of the cut sides.
    ooze(const Offset(.26, -.36), const Offset(-.32, 0), turn, at, two, drop: -.07);
    ooze(const Offset(.26, .36), const Offset(-.32, 0), turn, at, two, drop: .07);
    if (bits.isNotEmpty) {
      for (final side in [-1.0, 1.0]) {
        for (var i = 0; i < 4; i++) {
          final t = .15 + i * .22;
          final p = Offset(-.50 + .90 * t, side * (.58 * t + .02)) * .62;
          bit(bits[_pick(bits.length)], Offset(p.dx * math.cos(turn) - p.dy * math.sin(turn), p.dx * math.sin(turn) + p.dy * math.cos(turn)) + at, .075);
        }
      }
    }
    surface(path, at, turn, 3, s, dim(one, .08), lift(one, .34), gloss: .25, depth: .06);
  }

  void burger(Color one, Color two, List<Bit> bits, double s) {
    // Each layer peeks out below the one above it.
    surface(blob(.74, corners: 14, wobble: .02), const Offset(.05, .20), 0, 4, s + 4, dim(one, .1), lift(one, .34), spot: one, amount: .4, depth: .08);
    if (bits.contains(Bit.lettuce)) {
      for (var i = 0; i < 18; i++) {
        final a = i * math.pi / 9;
        lettuce(const Offset(.03, .13) + Offset(math.cos(a), math.sin(a)) * .64, .19, const Color(0xFF8CC23E));
      }
    }
    surface(blob(.76, corners: 24, wobble: .045), const Offset(.03, .11), 0, 7, s, dim(two, .30), lift(two, .16), spot: const Color(0xFF1E0B04), amount: .7, gloss: .9, depth: .06);
    if (bits.contains(Bit.cheese)) {
      final c = Path()
        ..addPolygon([for (final (x, y) in const [(-.84, .08), (-.06, -.76), (.86, -.02), (.06, .84)]) Offset(x, y) * r], true);
      piece(c, const Offset(.01, .07), .12, const Color(0xFFF8B62C), depth: .035, contrast: .16, wet: .2, shadow: .5);
    }
    if (bits.contains(Bit.tomato)) {
      for (final p in const [Offset(-.36, .40), Offset(.40, .42), Offset(.02, .54)]) {
        tomatoSlice(p, .25);
      }
    }
    if (bits.contains(Bit.redOnion)) {
      for (final p in const [Offset(-.56, .28), Offset(.60, .30)]) {
        bit(Bit.redOnion, p, .17);
      }
    }
    final bun = blob(.70, corners: 16, wobble: .012);
    const at = Offset(-.04, -.10);
    surface(bun, at, 0, 4, s, lift(one, .10), lift(one, .36), spot: dim(one, .10), amount: .9, gloss: .8, depth: .09, shadow: .55, size: .62);
    // The shine of an egg-washed bun.
    canvas.drawOval(Rect.fromCenter(center: (at + const Offset(-.20, -.30)) * r, width: r * .50, height: r * .28), Paint()..color = const Color(0x70FFF4DC)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .07));
    for (final p in scatter(34, .54, .13)) {
      bit(Bit.sesame, at + p, .155);
    }
  }

  /// Something melted, running out of a straight edge.
  void ooze(Offset from, Offset to, double turn, Offset at, Color c, {double drop = .10}) {
    Offset put(Offset p) => Offset(p.dx * math.cos(turn) - p.dy * math.sin(turn), p.dx * math.sin(turn) + p.dy * math.cos(turn)) + at;
    final a = put(from), b = put(to);
    final along = b - a;
    final out = Offset(-along.dy, along.dx) / along.distance;
    const n = 9;
    final path = Path()..moveTo(a.dx * r, a.dy * r);
    var last = a;
    for (var i = 1; i <= n; i++) {
      final p = a + along * (i / n);
      final d = drop * rnd(.25, 1) * (i == n ? .3 : 1);
      final c1 = last + out * d * 1.25, c2 = p + out * d * 1.25;
      path.cubicTo(c1.dx * r, c1.dy * r, c2.dx * r, c2.dy * r, (p + out * drop * .18).dx * r, (p + out * drop * .18).dy * r);
      last = p + out * drop * .18;
    }
    path
      ..lineTo((b - out * .06).dx * r, (b - out * .06).dy * r)
      ..lineTo((a - out * .06).dx * r, (a - out * .06).dy * r)
      ..close();
    piece(path, Offset.zero, 0, c, depth: .03, contrast: .18, wet: 0, shadow: .45);
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .010
      ..color = lift(c, .6).withValues(alpha: .65));
  }

  void _sandwich(Offset at, double turn, Color one, Color two, double s) {
    // Two layers of toast and what is between them, cut corner to corner.
    Path tri(double k) => Path()
      ..moveTo(-.70 * r * k, .34 * r * k)
      ..lineTo(.70 * r * k, .34 * r * k)
      ..lineTo(.02 * r, -.40 * r * k)
      ..close();
    surface(tri(1.02), at + const Offset(.02, .13), turn, 4, s + 2, dim(one, .18), lift(one, .22), spot: one, amount: .4, depth: .08);
    ooze(const Offset(-.66, .34), const Offset(.66, .34), turn, at, two, drop: .13);
    final top = tri(1);
    surface(top, at, turn, 4, s, lift(one, .12), lift(one, .40), spot: dim(one, .10), amount: .8, gloss: .35, depth: .05);
    inside(top, at, turn, () {
      for (var i = 0; i < 6; i++) {
        canvas.drawLine(Offset((-.75 + i * .28) * r, -.5 * r), Offset((-.45 + i * .28) * r, .5 * r), Paint()..strokeWidth = r * .045..color = dim(one, .55).withValues(alpha: .50)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .012));
      }
    });
    _rim(top, at, turn, dim(one, .34), .035);
  }

  void _slice(Offset at, double size, double turn, Color one, Color two, double s, List<Bit> bits) {
    final k = size * r;
    final path = smooth([for (final (x, y) in const [(-.60, -.80), (0.0, -.98), (.60, -.80), (.80, -.50), (.62, -.10), (.64, .62), (.48, .88), (-.48, .88), (-.64, .62), (-.62, -.10), (-.80, -.50)]) Offset(x, y * 1.12) * k]);
    surface(path, at, turn, 4, s, lift(one, .30), lift(one, .55), spot: one, amount: .55, gloss: .1, depth: .075, size: .7);
    _rim(path, at, turn, dim(one, .28), .05);
    // Spread, with the marks of the knife.
    final spread = smooth([for (final (x, y) in const [(-.46, -.70), (0.0, -.86), (.48, -.68), (.60, -.46), (.46, -.06), (.50, .52), (.34, .74), (-.36, .72), (-.50, .50), (-.48, -.08), (-.60, -.46)]) Offset(x + rnd(-.04, .04), y * 1.10 + rnd(-.04, .04)) * k]);
    surface(spread, at, turn, 1, s + 5, dim(two, .14), lift(two, .22), gloss: .6, depth: .022, shadow: .4, size: .5);
    if (bits.isNotEmpty && bits.first != Bit.avocado) {
      for (final p in scatter(5, size * .5, .2)) {
        bit(bits[_pick(bits.length)], at + p, .14);
      }
    }
  }

  void pizza(Color sauce, Color crust, List<Bit> bits, double s) {
    final round = blob(.955, corners: 22, wobble: .016);
    surface(round, Offset.zero, 0, 4, s, dim(crust, .06), lift(crust, .34), spot: const Color(0xFFB8712A), amount: .5, gloss: .15, depth: .045);
    inside(round, Offset.zero, 0, () {
      // Leopard spots on the rim.
      for (var i = 0; i < 46; i++) {
        final a = rnd(0, 6.28);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(math.cos(a), math.sin(a)) * rnd(.84, .95) * r, width: r * rnd(.02, .08), height: r * rnd(.02, .06)),
          Paint()..color = const Color(0xFF3A1A08).withValues(alpha: rnd(.25, .75))..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .008),
        );
      }
    });
    final red = blob(.81, corners: 18, wobble: .03);
    surface(red, Offset.zero, 0, 0, s + 2, dim(sauce, .18), lift(sauce, .12), spot: const Color(0xFFE2661C), amount: .5, gloss: 1, depth: .010, shadow: .35);
    // Cheese first melts together, then browns.
    for (final p in [...scatter(16, .66, .26), ...scatter(10, .5, .26)]) {
      surface(blob(rnd(.12, .19), corners: 11, wobble: .16), p, 0, 5, s + p.dx * 5, const Color(0xFFF0CF80), const Color(0xFFFFF5D8), spot: const Color(0xFFC77A22), amount: .75, gloss: .9, depth: .016, shadow: .32, size: .55);
    }
    final rest = [for (final b in bits) if (b != Bit.mozzarella && b != Bit.cheese) b];
    if (rest.isNotEmpty) {
      for (final p in scatter(16, .66, .25)) {
        final b = rest[_pick(rest.length)];
        bit(b, p, sizeOf(b));
      }
    }
    // Cut in eight.
    for (var i = 0; i < 4; i++) {
      final a = .25 + i * math.pi / 4;
      final d = Offset(math.cos(a), math.sin(a)) * .95 * r;
      canvas.drawLine(d, -d, Paint()..strokeWidth = r * .014..color = const Color(0xFF4A1C08).withValues(alpha: .55)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .004));
      canvas.drawLine(d + Offset(r * .006, r * .008), -d + Offset(r * .006, r * .008), Paint()..strokeWidth = r * .005..color = const Color(0x66FFE9C0));
    }
  }

  void omelette(Color one, Color two, double s) {
    final path = smooth([for (final (x, y) in const [(-.88, -.04), (-.60, -.36), (0.0, -.46), (.60, -.36), (.90, -.02), (.62, .34), (0.0, .44), (-.62, .34)]) Offset(x, y) * r]);
    const turn = -.30;
    surface(path, Offset.zero, turn, 5, s, dim(one, .06), lift(one, .34), spot: two, amount: .30, gloss: 1, depth: .09, size: 1.2);
    inside(path, Offset.zero, turn, () {
      for (final (y, w, c) in [(.16, .05, dim(two, .30)), (.11, .03, lift(one, .6))]) {
        canvas.drawPath(
          Path()
            ..moveTo(-.86 * r, (y - .08) * r)
            ..quadraticBezierTo(0, (y + .20) * r, .88 * r, (y - .10) * r),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * w
            ..color = c.withValues(alpha: .50)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .014),
        );
      }
      canvas.drawOval(Rect.fromCenter(center: Offset(-.20 * r, -.22 * r), width: r * .95, height: r * .16), Paint()..color = const Color(0x88FFFFFF)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .05));
    });
  }

  void pancakes(Color one, Color two, double s) {
    for (var i = 0; i < 5; i++) {
      final at = Offset(const [.05, -.03, .06, -.02, .01][i], .24 - i * .105);
      final path = blob(.74 - i * .008, corners: 14, wobble: .022);
      // The pale side of each pancake, then its browned face.
      surface(path, at, 0, 4, s + i, lift(one, .42), lift(one, .62), spot: lift(one, .3), amount: .3, gloss: .1, depth: .05, shadow: .45);
      surface(blob(.71 - i * .008, corners: 14, wobble: .022), at + const Offset(-.005, -.035), 0, 4, s + i * 3, one, lift(one, .28), spot: two, amount: .85, gloss: .30, depth: .006, shadow: .2, size: .62);
    }
  }

  void cake(Color one, Color two, double s) {
    // One slice, seen from above and a little from the front.
    final top = Path()
      ..moveTo(-.70 * r, .02 * r)
      ..lineTo(.64 * r, -.52 * r)
      ..quadraticBezierTo(.92 * r, -.22 * r, .74 * r, .20 * r)
      ..close();
    final side = Path()
      ..moveTo(-.70 * r, .02 * r)
      ..lineTo(.74 * r, .20 * r)
      ..lineTo(.72 * r, .66 * r)
      ..lineTo(-.66 * r, .46 * r)
      ..close();
    surface(side, Offset.zero, 0, 2, s, dim(one, .16), lift(one, .18), gloss: .12, depth: .08, size: .5);
    inside(side, Offset.zero, 0, () {
      for (final y in [.16, .34]) {
        canvas.drawLine(Offset(-.80, y - .10) * r, Offset(.90, y + .11) * r, Paint()..strokeWidth = r * .055..color = two);
        canvas.drawLine(Offset(-.80, y - .07) * r, Offset(.90, y + .14) * r, Paint()..strokeWidth = r * .010..color = dim(two, .30).withValues(alpha: .7));
      }
    });
    surface(top, const Offset(0, -.01), 0, 1, s + 2, dim(two, .06), lift(two, .40), gloss: .5, depth: .02, shadow: .3, size: .8);
    canvas.drawLine(Offset(-.70, .035) * r, Offset(.74, .215) * r, Paint()..strokeWidth = r * .055..strokeCap = StrokeCap.round..color = lift(two, .12));
    for (var i = 0; i < 4; i++) {
      ball(Offset(.74 - i * .05, -.34 + i * .14), .085, lift(two, .35), wet: .5);
    }
  }

  void cookie(Offset at, double size, Color one, Color two, double s) {
    final path = blob(size, corners: 13, wobble: .045);
    surface(path, at, 0, 2, s, dim(one, .10), lift(one, .24), gloss: .25, depth: .06, size: .7);
    _rim(path, at, 0, two.withValues(alpha: .8), .06);
    for (var i = 0; i < 5; i++) {
      final p = at + spot(size * .62);
      canvas.drawPath(
        Path()
          ..moveTo(p.dx * r, p.dy * r)
          ..relativeQuadraticBezierTo(rnd(-.06, .06) * r, rnd(-.06, .06) * r, rnd(-.14, .14) * r, rnd(-.14, .14) * r),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .010
          ..color = dim(two, .35).withValues(alpha: .55),
      );
    }
    for (final p in scatter(8, size * .72, size * .42)) {
      bit(Bit.chocolate, at + p, .085);
    }
  }

  void scoop(Offset at, double size, Color c, double s) {
    surface(blob(size * 1.08, corners: 18, wobble: .06), at + const Offset(.01, .03), 0, 4, s + 3, dim(c, .14), lift(c, .10), gloss: .5, depth: .07, size: .8);
    final path = blob(size, corners: 16, wobble: .025);
    surface(path, at, 0, 4, s, dim(c, .05), lift(c, .40), gloss: .55, depth: .02, shadow: .35, size: size * .62);
    inside(path, at, 0, () {
      // Ridges left by the spoon.
      for (var i = 0; i < 6; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset(size * .5, size * .7) * r, radius: size * r * (.7 + i * .20)),
          3.3,
          1.6,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * .016
            ..color = (i.isEven ? const Color(0xFFFFFFFF) : dim(c, .3)).withValues(alpha: .34)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .008),
        );
      }
      canvas.drawOval(Rect.fromCenter(center: FoodPainter.light * size * r * .42, width: size * r * .6, height: size * r * .36), Paint()..color = const Color(0x77FFFFFF)..maskFilter = MaskFilter.blur(BlurStyle.normal, size * r * .14));
    });
  }

  /// A square of something layered, its cut side towards you.
  void slab(Color one, Color two, double s, {required bool cheese}) {
    final top = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(-.72 * r, -.66 * r, .72 * r, .34 * r), Radius.circular(r * .06)));
    final side = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(-.72 * r, .18 * r, .72 * r, .72 * r), Radius.circular(r * .05)));
    const turn = -.10;
    surface(side, Offset.zero, turn, 2, s, dim(one, .14), lift(one, .10), gloss: .5, depth: .10, size: .6);
    inside(side, Offset.zero, turn, () {
      for (var i = 0; i < 4; i++) {
        final y = .36 + i * .105;
        final p = Path()..moveTo(-.8 * r, y * r);
        for (var k = 0; k < 8; k++) {
          p.relativeQuadraticBezierTo(.1 * r, (k.isEven ? .030 : -.030) * r, .2 * r, 0);
        }
        canvas.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = r * .045..color = lift(two, .12));
        canvas.drawPath(p.shift(Offset(0, r * .026)), Paint()..style = PaintingStyle.stroke..strokeWidth = r * .012..color = dim(one, .5).withValues(alpha: .6));
      }
    });
    surface(top, Offset.zero, turn, cheese ? 5 : 1, s + 1, dim(cheese ? two : one, .12), lift(cheese ? two : one, .30), spot: cheese ? const Color(0xFFB8641C) : two, amount: cheese ? .9 : 0, gloss: cheese ? 1 : .35, depth: .02, shadow: .3, size: 1.1);
    if (cheese) {
      // The edge where it ran over and caught.
      for (var i = 0; i < 9; i++) {
        final x = -.64 + i * .16;
        piece(blob(rnd(.05, .085), corners: 8, wobble: .14, stretch: .8), Offset(x, .34 + rnd(0, .06)), turn, Color.lerp(two, const Color(0xFFD08A34), rnd(0, .6))!, depth: .02, contrast: .2, wet: .6, shadow: .3);
      }
    }
  }

  void _caprese() {
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final at = Offset(math.cos(a), math.sin(a)) * .56;
      i.isEven ? tomatoSlice(at, .27) : piece(blob(.25, corners: 10, wobble: .05), at, 0, const Color(0xFFFDF9EE), depth: .05, contrast: .10, wet: .45, shadow: .42);
    }
    for (final (i, p) in const [Offset(-.16, -.10), Offset(.20, .04), Offset(-.04, .22)].indexed) {
      i == 1 ? piece(blob(.25, corners: 10, wobble: .05), p, 0, const Color(0xFFFDF9EE), depth: .05, contrast: .10, wet: .45, shadow: .42) : tomatoSlice(p, .26);
    }
  }
}
