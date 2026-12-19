import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../data/dishes.dart';
import '../../engine/dish.dart';
import '../theme/dish_tones.dart';
import 'art.dart';
import 'food.dart';
import 'plating.dart';

/// How one dish looks at this moment.
class Serving {
  const Serving(
    this.dish, {
    this.level = 1,
    this.garnish = 1,
    this.heat = 0,
    this.lift = 0,
    this.scale = 1,
  });

  final String dish;

  /// 0 is an empty bowl, 1 is full.
  final double level;

  /// The finishing touch, 0 to 1.
  final double garnish;

  /// How much it steams, 0 to 1.
  final double heat;

  /// 0 rests on the table, 1 is held above it.
  final double lift;
  final double scale;
}

/// The big plate at this moment: what it is, where it stands, how large.
class WareNow {
  const WareNow(this.ware, {this.at = Offset.zero, this.size = 1, this.turn = 0});
  final Ware ware;
  final Offset at;
  final double size;

  /// While one ware is traded for another this runs from 0 to 1 and back.
  final double turn;
}

/// The plate, the bowls and the food. Steam is a separate layer so it can move
/// without repainting everything else.
class TablePainter extends CustomPainter {
  TablePainter({
    required this.servings,
    required this.seats,
    required this.ware,
    required this.light,
    required this.pixelRatio,
    this.warm = 0,
    this.bare = false,
    required Listenable super.repaint,
  }) : owner = repaint;

  /// Lives as long as the view that paints this.
  final Object owner;

  /// Leaves out chopsticks and fork, for small pictures.
  final bool bare;

  final List<Serving> Function() servings;
  final Map<String, Seat> Function() seats;
  final WareNow Function() ware;
  final Offset Function() light;
  final double pixelRatio;
  final double warm;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final seats = this.seats();
    final servings = this.servings();
    final light = this.light();
    final now = ware();
    final spec = wareSpecs[now.ware]!;
    canvas.translate(size.width / 2, size.height / 2);

    // Shade of everything that stands or lies on the ware, in ware units.
    final lying = <(Offset, double, double)>[];
    for (final s in servings) {
      final seat = seats[s.dish];
      if (seat == null || seat.holder == Holder.room) continue;
      final at = (seat.at - now.at) / now.size;
      if (at.distance > .98) continue;
      final stands = seat.holder != Holder.none;
      final strength = stands
          ? 1.0
          : seat.lie == Lie.bowl
          ? 0.0
          : (s.level * 6).clamp(0, .55).toDouble();
      lying.add((at, seat.radius / now.size * s.scale * (stands ? 1 : math.sqrt(s.level.clamp(.0001, 1)) * .86), (1 - s.lift) * strength));
    }

    canvas.save();
    canvas.translate(now.at.dx * r, now.at.dy * r - math.sin(now.turn * math.pi) * r * .06);
    final big = r * now.size;
    if (now.turn != 0) canvas.scale(1 - .10 * math.sin(now.turn * math.pi));
    paintWare(canvas, owner, now.ware, big, light, warm: warm, on: lying);
    canvas.restore();

    if (now.ware == Ware.bento) {
      for (final s in servings) {
        if (seats[s.dish] case final seat? when seat.room != Size.zero) _room(canvas, seat, r);
      }
    }

    // What lies on the plate first, bowls stand over it.
    final order = [...servings]..sort((a, b) {
      final h = _height(seats[a.dish]).compareTo(_height(seats[b.dish]));
      return h != 0 ? h : a.lift.compareTo(b.lift);
    });
    for (final s in order) {
      final seat = seats[s.dish];
      if (seat == null) continue;
      canvas.save();
      canvas.translate(seat.at.dx * r, seat.at.dy * r);
      paintServing(canvas, s, seat, seat.radius * r * s.scale * (1 + .10 * s.lift), light, pixelRatio, owner: owner, side: spec.side, unit: r);
      canvas.restore();
    }

    canvas.save();
    canvas.translate(now.at.dx * r, now.at.dy * r);
    if (spec.sticks && !bare) paintChopsticks(canvas, big, box: now.ware == Ware.bento, low: ((.97 - now.size) / .17).clamp(0, 1));
    if (spec.fork && !bare) paintFork(canvas, big, light);
    canvas.restore();
  }

  static int _height(Seat? s) => switch (s?.holder) {
    Holder.none || Holder.room => 0,
    Holder.saucer => 1,
    _ => 2,
  };

  @override
  bool shouldRepaint(TablePainter old) => true;
}

/// A round or square shadow on the cloth, three layers deep.
void _groundShadow(Canvas canvas, double r, Offset light, void Function(Canvas, Paint) shape) {
  for (final (dy, blur, alpha) in const [(.012, .012, .36), (.045, .05, .28), (.10, .11, .20)]) {
    canvas.save();
    canvas.translate(r * dy * (.6 - light.dx * .3), r * dy);
    shape(canvas, Paint()
      ..color = const Color(0xFF1A1410).withValues(alpha: alpha)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * blur));
    canvas.restore();
  }
}

/// The big plate itself, centred on the origin.
void paintWare(Canvas canvas, Object owner, Ware ware, double r, Offset light, {double warm = 0, List<(Offset, double, double)> on = const []}) {
  final art = TableArt.instance;
  if (ware == Ware.thali) {
    _groundShadow(canvas, r, light, (c, p) => c.drawCircle(Offset.zero, r * .985, p));
    final shader = art.plateShader(owner, r, light, warm, on);
    if (shader != null) {
      canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: r + 1), Paint()..shader = shader);
    } else {
      canvas.drawCircle(Offset.zero, r, Paint()..shader = TableArt.steelFallback(r, light));
      for (final k in [.96, .84, .78]) {
        canvas.drawCircle(Offset.zero, r * k, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .008
          ..color = const Color(0x55304048));
      }
    }
    return;
  }
  final glaze = wareSpecs[ware]!.glaze!;
  if (ware == Ware.skillet) {
    // A sizzler: hot iron on a wooden board, its handle to the upper right.
    const under = Glaze(7, Color(0xFF9A6636), Color(0xFF4A2C14));
    _board(canvas, owner, 91, under, r, light, [(Offset.zero, .86, 1.0)]);
    canvas.save();
    canvas.rotate(math.pi / 4);
    for (final k in [-1.0, 1.0]) {
      final ear = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(k * r * .86, 0), width: r * .20, height: r * .34), Radius.circular(r * .08));
      canvas.drawRRect(ear.shift(Offset(r * .02, r * .02)), Paint()..color = const Color(0x88100804)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .02));
      canvas.drawRRect(ear, Paint()..shader = ui.Gradient.linear(Offset(k * r * .86, -r * .17), Offset(k * r * .86, r * .17), const [Color(0xFF55524F), Color(0xFF2A2827), Color(0xFF161413)], [0, .4, 1]));
    }
    canvas.restore();
    _round(canvas, owner, 1, glaze, r * .86, light, [for (final (at, s, k) in on) (at / .86, s / .86, k)]);
    return;
  }
  if (ware == Ware.board) return _board(canvas, owner, 1, glaze, r, light, on);
  if (ware == Ware.bento || ware == Ware.tray) {
    final box = ware == Ware.bento
        ? RRect.fromRectAndRadius(Rect.fromCircle(center: Offset.zero, radius: r * .96), Radius.circular(r * .15))
        : RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 1.72), Radius.circular(r * .16));
    _groundShadow(canvas, r, light, (c, p) => c.drawRRect(box, p));
    final shader = art.wareShader(owner, 1, r, light, glaze, on);
    canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: r + 1), shader == null ? (Paint()..color = const Color(0x00000000)) : (Paint()..shader = shader));
    if (shader == null) canvas.drawRRect(box, Paint()..color = glaze.edge);
    return;
  }
  _groundShadow(canvas, r, light, (c, p) => c.drawCircle(Offset.zero, r * .985, p));
  _round(canvas, owner, 1, glaze, r, light, on);
}

void _round(Canvas canvas, Object owner, int slot, Glaze glaze, double r, Offset light, List<(Offset, double, double)> on) {
  final shader = TableArt.instance.wareShader(owner, slot, r, light, glaze, on);
  if (shader != null) {
    canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: r + 1), Paint()..shader = shader);
  } else {
    canvas.drawCircle(Offset.zero, r, Paint()..color = glaze.edge);
    canvas.drawCircle(Offset.zero, r * .95, Paint()
      ..shader = ui.Gradient.radial(FoodPainter.light * r * .4, r * 1.5, [FoodPainter.shade(glaze.tone, .2), glaze.tone, FoodPainter.shade(glaze.tone, -.2)], [0, .5, 1]));
  }
}

/// A small glazed bowl and whatever [fill] puts in it.
void paintBowl(Canvas canvas, Glaze glaze, double r, int seed, void Function(FoodPainter) fill) {
  canvas.drawCircle(
    Offset(r * .04, r * .08),
    r * .95,
    Paint()
      ..color = const Color(0xFF1B1410).withValues(alpha: .36)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .07),
  );
  _round(canvas, Object(), 2, glaze, r, Offset.zero, const []);
  final inside = r * (glaze.kind == 2 ? .86 : .80);
  fill(FoodPainter(canvas, inside, TableArt.instance, seed));
  canvas.save();
  canvas.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: inside)));
  canvas.drawCircle(
    const Offset(.5, .7) * r * .10,
    inside * 1.07,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .15
      ..color = const Color(0x55140A06)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .07),
  );
  canvas.restore();
}

void _board(Canvas canvas, Object owner, int slot, Glaze glaze, double r, Offset light, List<(Offset, double, double)> on) {
  _groundShadow(canvas, r, light, (c, p) {
    c.drawCircle(Offset.zero, r * .95, p);
    c.save();
    c.rotate(-math.pi / 4);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(r * .8, -r * .13, r * 1.42, r * .13), Radius.circular(r * .12)), p);
    c.restore();
  });
  final shader = TableArt.instance.wareShader(owner, slot, r, light, glaze, on);
  if (shader != null) {
    // The handle reaches past the circle.
    canvas.drawRect(Rect.fromLTRB(-r, -r * 1.2, r * 1.2, r), Paint()..shader = shader);
  } else {
    canvas.drawCircle(Offset.zero, r * .955, Paint()..color = glaze.tone);
  }
}

/// A red lacquered hollow in the box.
void _room(Canvas canvas, Seat seat, double r) {
  final box = RRect.fromRectAndRadius(
    Rect.fromCenter(center: seat.at * r, width: seat.room.width * 2 * r, height: seat.room.height * 2 * r),
    Radius.circular(r * .07),
  );
  canvas.drawRRect(box, Paint()..shader = ui.Gradient.linear(box.outerRect.topLeft, box.outerRect.bottomRight, const [Color(0xFF6E130E), Color(0xFFA2271D), Color(0xFFB7352A)], [0, .55, 1]));
  canvas.save();
  canvas.clipRRect(box);
  canvas.drawRRect(box.shift(Offset(r * .035, r * .05)).inflate(r * .03), Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = r * .10
    ..color = const Color(0xAA1E0403)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .035));
  canvas.restore();
}

/// Draws one dish with its bowl, centred on the origin. Also used for the
/// small pictures in lists.
void paintServing(
  Canvas canvas,
  Serving s,
  Seat seat,
  double r,
  Offset light,
  double pixelRatio, {
  Object? owner,
  Glaze side = const Glaze(1, Color(0xFFF7F6F2), Color(0xFFDAD5C8)),
  double unit = 1,
}) {
  final art = TableArt.instance;
  final dish = dishById[s.dish];
  if (dish == null) return;
  final from = owner ?? art;
  final slot = 2 + (s.dish.hashCode & 0xFFFF);
  final round = seat.holder == Holder.katori || seat.holder == Holder.bowl || seat.holder == Holder.saucer;
  if (s.lift > 0 || round && seat.holder != Holder.katori) {
    final up = s.lift;
    canvas.drawCircle(
      Offset(r * (.03 + .08 * up), r * (.06 + .24 * up)),
      r * .96,
      Paint()
        ..color = const Color(0xFF1B1410).withValues(alpha: .40)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * (.07 + .09 * up)),
    );
  }

  switch (seat.holder) {
    case Holder.katori:
      paintKatori(
        canvas,
        r,
        light,
        slot: s.dish.hashCode ^ r.round(),
        level: s.level,
        glow: glowOf(dish),
        food: s.level > 0 ? art.food(dish, r * 2 * pixelRatio) : null,
        garnish: s.garnish,
        turn: (s.dish.codeUnits.first % 13) / 13,
      );
    case Holder.bowl:
      _round(canvas, from, slot, side, r, light, const []);
      _fill(canvas, art, dish, s, r * (side.kind == 2 ? .86 : side.kind == 1 ? .78 : .80), Lie.bowl, pixelRatio);
    case Holder.saucer:
      _round(canvas, from, slot, Glaze(side.kind == 2 || side.kind == 1 ? 0 : side.kind, side.tone, side.edge), r, light, [(Offset.zero, .74, .6 * s.level)]);
      _fill(canvas, art, dish, s, r * .80, Lie.plate, pixelRatio);
    case Holder.room:
      final box = Rect.fromCenter(center: Offset.zero, width: seat.room.width * 2 * unit * s.scale, height: seat.room.height * 2 * unit * s.scale);
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(box.deflate(unit * .012), Radius.circular(unit * .06)));
      if (seat.lie == Lie.plate && box.longestSide > box.shortestSide * 1.5) {
        // A long room takes the food twice, side by side.
        for (final k in [-1, 1]) {
          canvas.save();
          canvas.translate(box.width > box.height ? k * box.width * .25 : 0, box.width > box.height ? 0 : k * box.height * .25);
          _fill(canvas, art, dish, s, r, seat.lie, pixelRatio);
          canvas.restore();
        }
      } else {
        _fill(canvas, art, dish, s, r, seat.lie, pixelRatio);
      }
      canvas.restore();
    case Holder.none:
      if (dish.look.base == Base.flatbread) {
        _stack(canvas, art, dish, s, r, pixelRatio);
      } else {
        _fill(canvas, art, dish, s, r, seat.lie, pixelRatio);
      }
  }
}

void _fill(Canvas canvas, TableArt art, Dish dish, Serving s, double r, Lie lie, double pixelRatio) {
  if (s.level <= 0) return;
  final pictures = art.food(dish, r * 2 * pixelRatio, lie: lie);
  final grown = r * (.55 + .45 * math.sqrt(s.level.clamp(0, 1))) / (lie == Lie.plate ? .92 : 1);
  _paintFood(canvas, pictures, grown, opacity: (s.level * 8).clamp(0, 1), garnish: s.garnish);
  if (lie == Lie.bowl) {
    // Shade of the wall on the food.
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: grown)));
    canvas.drawCircle(
      const Offset(.5, .7) * r * .10,
      grown * 1.07,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .17
        ..color = const Color(0xFF1A0E08).withValues(alpha: .30)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .05),
    );
    canvas.restore();
  }
}

/// Breads arrive one at a time.
void _stack(Canvas canvas, TableArt art, Dish dish, Serving s, double r, double pixelRatio) {
  if (s.level <= 0) return;
  final pictures = art.food(dish, r * 2 * pixelRatio, lie: Lie.plate);
  const count = 4;
  final n = s.level * count;
  for (var i = 0; i < count; i++) {
    final here = (n - i).clamp(0.0, 1.0);
    if (here <= 0) break;
    canvas.save();
    final off = Offset(const [-.07, .06, -.02, .03][i], const [.05, .035, -.02, -.045][i]) * r;
    canvas.translate(off.dx, off.dy - (1 - here) * r * .12);
    canvas.drawCircle(
      Offset(r * .025, r * .045),
      r * .88,
      Paint()
        ..color = const Color(0xFF1B120C).withValues(alpha: .30 * here)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .035),
    );
    _paintFood(
      canvas,
      pictures,
      r * 1.04 * (1.06 - .06 * here),
      opacity: here,
      garnish: i == count - 1 ? s.garnish : 0,
      turn: const [.0, 2.1, 4.0, 5.3][i],
    );
    canvas.restore();
  }
}

void _paintFood(
  Canvas canvas,
  FoodImages pictures,
  double radius, {
  double opacity = 1,
  double garnish = 1,
  double turn = 0,
}) {
  final body = pictures.body;
  final src = Rect.fromLTWH(0, 0, body.width.toDouble(), body.height.toDouble());
  final dst = Rect.fromCircle(center: Offset.zero, radius: radius);
  Paint p(double a) => Paint()
    ..filterQuality = FilterQuality.medium
    ..color = Color.fromRGBO(255, 255, 255, a.clamp(0, 1));
  canvas.save();
  if (turn != 0) canvas.rotate(turn);
  canvas.drawImageRect(body, src, dst, p(opacity));
  if (garnish > 0) canvas.drawImageRect(pictures.garnish, src, dst, p(opacity * garnish));
  canvas.restore();
}

/// A steel bowl with something in it, centred on the origin.
void paintKatori(
  Canvas canvas,
  double r,
  Offset light, {
  required int slot,
  required double level,
  required Color glow,
  FoodImages? food,
  double garnish = 1,
  double turn = 0,
}) {
  final shader = TableArt.instance.katoriShader(slot, r, light, level, glow, turn);
  if (shader != null) {
    canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: r + 1), Paint()..shader = shader);
  } else {
    canvas.drawCircle(Offset.zero, r, Paint()..shader = TableArt.steelFallback(r, light));
    canvas.drawCircle(Offset.zero, r * .9, Paint()..color = const Color(0xFF8D9AA1));
    canvas.drawCircle(Offset.zero, r * .6, Paint()..shader = TableArt.steelFallback(r, -light));
  }
  if (level <= 0 || food == null) return;
  // Food rises up the sloping wall, so its surface grows.
  final rise = .56 + (.885 - .56) * Curves.easeOut.transform(level.clamp(0, 1));
  final shown = (level * 12).clamp(0.0, 1.0);
  _paintFood(canvas, food, r * rise * (.7 + .3 * shown), opacity: shown, garnish: garnish);
  // Shade of the lip on the food, deeper in a bowl that is half full.
  final deep = 1 - level.clamp(0, 1);
  canvas.save();
  canvas.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r * rise)));
  canvas.drawCircle(
    const Offset(.62, .95) * r * (.10 + .16 * deep),
    r * rise * 1.12,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * (.26 + .20 * deep)
      ..color = const Color(0xFF1A0E08).withValues(alpha: .34 + .18 * deep)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .075),
  );
  canvas.restore();
}

/// A pair of sticks resting on the right of a bowl, or in front of a box.
/// [low] moves them out of the way of the little bowls behind.
void paintChopsticks(Canvas canvas, double r, {bool box = false, double low = 0}) {
  for (final (i, lean) in const [0.0, .035].indexed) {
    canvas.save();
    if (box) {
      canvas.translate(r * .02, r * (1.07 + i * .065));
      canvas.rotate(math.pi / 2 - .02 + lean * .6);
    } else {
      canvas.translate(r * (.70 + i * .085 + .02 * low), r * (.26 * low - .02));
      canvas.rotate(.16 + lean + .10 * low);
    }
    final l = r * (.98 - .10 * low);
    final stick = Path()
      ..moveTo(-r * .011, l)
      ..lineTo(-r * .028, -l)
      ..quadraticBezierTo(0, -l - r * .03, r * .028, -l)
      ..lineTo(r * .011, l)
      ..quadraticBezierTo(0, l + r * .02, -r * .011, l)
      ..close();
    canvas.drawPath(stick.shift(Offset(r * .03, r * .035)), Paint()..color = const Color(0x77140A04)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .018));
    canvas.drawPath(stick, Paint()..shader = ui.Gradient.linear(Offset(-r * .03, 0), Offset(r * .03, 0), const [Color(0xFFD8A468), Color(0xFFB87A3E), Color(0xFF7A4A20)], [0, .5, 1]));
    // Lacquered tops.
    canvas.save();
    canvas.clipPath(stick);
    canvas.drawRect(Rect.fromLTRB(-r * .04, -l - r * .05, r * .04, -l * .52), Paint()..shader = ui.Gradient.linear(Offset(-r * .03, 0), Offset(r * .03, 0), const [Color(0xFFD24A36), Color(0xFF9A2218), Color(0xFF5C0F0A)], [0, .5, 1]));
    canvas.drawRect(Rect.fromLTRB(-r * .04, -l * .52, r * .04, -l * .49), Paint()..color = const Color(0xFFE8C878));
    canvas.restore();
    canvas.restore();
  }
}

/// A steel fork resting on the rim.
void paintFork(Canvas canvas, double r, Offset light) {
  canvas.save();
  canvas.translate(r * .74, r * .30);
  canvas.rotate(-.62);
  final w = r * .075;
  final head = Path()
    ..moveTo(-w * .22, -r * .04)
    ..cubicTo(-w * .4, -r * .14, -w * 1.06, -r * .12, -w * 1.02, -r * .28)
    ..lineTo(-w * .98, -r * .52)
    ..quadraticBezierTo(-w * .82, -r * .56, -w * .70, -r * .52);
  for (var i = 0; i < 3; i++) {
    final x = -.70 + i * .56;
    head
      ..lineTo(w * x, -r * .33)
      ..quadraticBezierTo(w * (x + .14), -r * .30, w * (x + .28), -r * .33)
      ..lineTo(w * (x + .28), -r * .52)
      ..quadraticBezierTo(w * (x + .42), -r * .56, w * (x + .56), -r * .52);
  }
  head
    ..lineTo(w * 1.02, -r * .28)
    ..cubicTo(w * 1.06, -r * .12, w * .4, -r * .14, w * .22, -r * .04)
    ..lineTo(w * .30, r * .56)
    ..quadraticBezierTo(w * .75, r * .80, w * .40, r * .88)
    ..quadraticBezierTo(0, r * .93, -w * .40, r * .88)
    ..quadraticBezierTo(-w * .75, r * .80, -w * .30, r * .56)
    ..close();
  canvas.drawPath(head.shift(Offset(r * .03, r * .035)), Paint()..color = const Color(0x88140A04)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .02));
  final slide = light.dx * .2;
  canvas.drawPath(
    head,
    Paint()
      ..shader = ui.Gradient.linear(Offset(-w, -r * .5), Offset(w, r * .9), const [Color(0xFFF7FBFC), Color(0xFF9FACB3), Color(0xFFE9F0F2), Color(0xFF87949B), Color(0xFFDDE6E9)], [0, .28 + slide * .5, .46 + slide * .5, .70, 1]),
  );
  canvas.drawPath(head, Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = r * .006
    ..color = const Color(0x99546068));
  canvas.restore();
}

class SteamPainter extends CustomPainter {
  SteamPainter({
    required this.servings,
    required this.seats,
    required this.time,
    required Listenable super.repaint,
  }) : owner = repaint;

  /// Lives as long as the view that paints this.
  final Object owner;

  final List<Serving> Function() servings;
  final Map<String, Seat> Function() seats;
  final double Function() time;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final seats = this.seats();
    final hot = [
      for (final s in servings())
        if (s.heat > .01)
          if (seats[s.dish] case final seat?) (seat.at, math.min(seat.radius, .5), s.heat),
    ];
    if (hot.isEmpty) return;
    final shader = TableArt.instance.steamShader(owner, r, time(), hot);
    if (shader == null) return;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.drawRect(
      Rect.fromCircle(center: Offset.zero, radius: r * 1.2),
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(SteamPainter old) => true;
}
