import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

import '../../data/dishes.dart';
import '../../engine/dish.dart';
import 'food.dart';
import 'thali_art.dart';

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

  /// 0 rests on the plate, 1 is held above it.
  final double lift;
  final double scale;
}

/// Where a dish sits, in plate units: the rim is at 1.
class Seat {
  const Seat(this.at, this.radius);
  final Offset at;
  final double radius;

  static Seat lerp(Seat a, Seat b, double t) => Seat(
    Offset.lerp(a.at, b.at, t)!,
    a.radius + (b.radius - a.radius) * t,
  );
}

/// Lays a thali the way it is laid: bowls around the far side of the rim, rice
/// and roti in front of you.
Map<String, Seat> layThali(List<String> ids) {
  final bowls = [for (final id in ids) if (dishById[id]!.vessel == Vessel.katori) id];
  final rice = ids.where((id) => dishById[id]!.vessel == Vessel.mound).firstOrNull;
  final roti = ids.where((id) => dishById[id]!.vessel == Vessel.stack).firstOrNull;
  final open = rice == null && roti == null;
  final out = <String, Seat>{};

  final n = bowls.length;
  final size = n <= 3 ? .262 : n == 4 ? .238 : .222;
  final ring = .817 - size;
  if (n == 1 && open) {
    out[bowls.first] = const Seat(Offset.zero, .33);
  } else {
    final gap = open ? math.pi * 2 / n : (n <= 3 ? 1.0 : n == 4 ? .85 : .80);
    for (var i = 0; i < n; i++) {
      final a = -math.pi / 2 + (open ? i * gap : (i - (n - 1) / 2) * gap);
      out[bowls[i]] = Seat(Offset(math.cos(a), math.sin(a)) * ring, size);
    }
  }

  if (rice != null && roti != null) {
    final (riceAt, rotiAt) = switch (n) {
      0 => (const Seat(Offset(-.37, .05), .34), const Seat(Offset(.33, .0), .40)),
      <= 3 => (const Seat(Offset(-.335, .315), .31), const Seat(Offset(.275, .30), .355)),
      4 => (const Seat(Offset(-.325, .35), .295), const Seat(Offset(.29, .345), .34)),
      _ => (const Seat(Offset(-.315, .43), .265), const Seat(Offset(.265, .425), .31)),
    };
    out[rice] = riceAt;
    out[roti] = rotiAt;
  } else {
    final one = switch (n) {
      0 => const Seat(Offset.zero, .46),
      <= 3 => const Seat(Offset(0, .27), .41),
      4 => const Seat(Offset(0, .30), .38),
      _ => const Seat(Offset(0, .34), .36),
    };
    if (rice != null) out[rice] = one;
    if (roti != null) out[roti] = one;
  }
  return out;
}

/// The plate, the bowls and the food. Steam is a separate layer so it can move
/// without repainting the steel.
class ThaliPainter extends CustomPainter {
  ThaliPainter({
    required this.servings,
    required this.seats,
    required this.light,
    required this.pixelRatio,
    this.warm = 0,
    this.showPlate = true,
    required Listenable super.repaint,
  }) : owner = repaint;

  /// Lives as long as the view that paints this.
  final Object owner;

  final List<Serving> Function() servings;
  final Map<String, Seat> Function() seats;
  final Offset Function() light;
  final double pixelRatio;
  final double warm;
  final bool showPlate;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final art = ThaliArt.instance;
    final seats = this.seats();
    final servings = this.servings();
    final light = this.light();
    canvas.translate(size.width / 2, size.height / 2);

    if (showPlate) {
      // The plate on the counter.
      for (final (dy, blur, alpha) in [(.012, .012, .34), (.045, .05, .26), (.10, .11, .16)]) {
        canvas.drawCircle(
          Offset(r * dy * (.5 - light.dx * .3), r * dy),
          r * .985,
          Paint()
            ..color = const Color(0xFF25343C).withValues(alpha: alpha)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * blur),
        );
      }
      final spots = [
        for (final s in servings)
          if (seats[s.dish] case final seat?)
            (seat.at, seat.radius * s.scale * _footprint(s), (1 - s.lift) * _presence(s)),
      ];
      final shader = art.plateShader(owner, r, light, warm, spots);
      if (shader != null) {
        canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: r + 1), Paint()..shader = shader);
      } else {
        canvas.drawCircle(Offset.zero, r, Paint()..shader = ThaliArt.steelFallback(r, light));
        for (final k in [.96, .84, .78]) {
          canvas.drawCircle(
            Offset.zero,
            r * k,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = r * .008
              ..color = const Color(0x55304048),
          );
        }
      }
    }

    // Rice and roti lie on the plate, bowls stand over them.
    final order = [...servings]
      ..sort((a, b) => _height(a.dish).compareTo(_height(b.dish)) != 0
          ? _height(a.dish).compareTo(_height(b.dish))
          : a.lift.compareTo(b.lift));
    for (final s in order) {
      final seat = seats[s.dish];
      if (seat == null) continue;
      canvas.save();
      canvas.translate(seat.at.dx * r, seat.at.dy * r);
      paintServing(canvas, s, seat.radius * r * s.scale * (1 + .10 * s.lift), light, pixelRatio);
      canvas.restore();
    }
  }

  static double _footprint(Serving s) => switch (dishById[s.dish]!.vessel) {
    Vessel.katori => 1,
    Vessel.mound => math.sqrt(s.level.clamp(.0001, 1)) * .93,
    Vessel.stack => .95,
  };

  static double _presence(Serving s) =>
      dishById[s.dish]!.vessel == Vessel.katori ? 1 : (s.level * 6).clamp(0, .55);

  static int _height(String id) => switch (dishById[id]!.vessel) {
    Vessel.stack => 0,
    Vessel.mound => 1,
    Vessel.katori => 2,
  };

  @override
  bool shouldRepaint(ThaliPainter old) => true;
}

/// Draws one dish centred on the origin. Also used on the dish shelf.
void paintServing(Canvas canvas, Serving s, double r, Offset light, double pixelRatio) {
  final art = ThaliArt.instance;
  final vessel = dishById[s.dish]!.vessel;
  if (s.lift > 0) {
    canvas.drawCircle(
      Offset(r * .10, r * .28) * s.lift,
      r * (vessel == Vessel.katori ? .98 : .9),
      Paint()
        ..color = const Color(0xFF1B262C).withValues(alpha: .34 * s.lift)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .14 * s.lift + .5),
    );
  }
  final pictures = s.level > 0 ? art.food(s.dish, r * 2 * pixelRatio) : null;

  void image(double radius, {double opacity = 1, double garnish = 1, double turn = 0}) =>
      _paintFood(canvas, pictures!, radius, opacity: opacity, garnish: garnish, turn: turn);

  switch (vessel) {
    case Vessel.katori:
      paintKatori(
        canvas,
        r,
        light,
        slot: s.dish.hashCode ^ r.round(),
        level: s.level,
        glow: foodGlow[s.dish]!,
        food: pictures,
        garnish: s.garnish,
        turn: (s.dish.codeUnits.first % 13) / 13,
      );
    case Vessel.mound:
      if (s.level <= 0) return;
      image(r * math.sqrt(s.level.clamp(0, 1)), opacity: (s.level * 8).clamp(0, 1), garnish: s.garnish);
    case Vessel.stack:
      if (s.level <= 0) return;
      // Phulkas arrive one at a time.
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
        image(
          r * .96 * (1.06 - .06 * here),
          opacity: here,
          garnish: i == count - 1 ? s.garnish : 0,
          turn: const [.0, 2.1, 4.0, 5.3][i],
        );
        canvas.restore();
      }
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
  final shader = ThaliArt.instance.katoriShader(slot, r, light, level, glow, turn);
  if (shader != null) {
    canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: r + 1), Paint()..shader = shader);
  } else {
    canvas.drawCircle(Offset.zero, r, Paint()..shader = ThaliArt.steelFallback(r, light));
    canvas.drawCircle(Offset.zero, r * .9, Paint()..color = const Color(0xFF8D9AA1));
    canvas.drawCircle(Offset.zero, r * .6, Paint()..shader = ThaliArt.steelFallback(r, -light));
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
          if (seats[s.dish] case final seat?) (seat.at, seat.radius, s.heat),
    ];
    if (hot.isEmpty) return;
    final shader = ThaliArt.instance.steamShader(owner, r, time(), hot);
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
