import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../data/dishes.dart';
import '../../engine/dish.dart';
import 'food.dart';

/// Two painted layers for one dish.
class FoodImages {
  FoodImages(this.body, this.garnish);
  final ui.Image body;
  final ui.Image garnish;
}

/// Loads the shaders once and keeps the painted food.
///
/// If a device cannot compile the shaders the thali still draws, with sweep
/// gradients instead of real anisotropic steel.
class ThaliArt {
  ThaliArt._(this._plate, this._katori, this._food, this._steam);

  static ThaliArt instance = ThaliArt._(null, null, null, null);

  static Future<void> load() async {
    Future<ui.FragmentProgram?> get(String name) async {
      try {
        return await ui.FragmentProgram.fromAsset('shaders/$name.frag');
      } catch (e) {
        debugPrint('Alfredo: shader $name is not available, using gradients.');
        return null;
      }
    }

    final p = await Future.wait([get('plate'), get('katori'), get('food'), get('steam')]);
    instance = ThaliArt._(p[0], p[1], p[2], p[3]);
  }

  final ui.FragmentProgram? _plate;
  final ui.FragmentProgram? _katori;
  final ui.FragmentProgram? _food;
  final ui.FragmentProgram? _steam;

  // A shader object remembers its last numbers. Two plates alive at once, such
  // as the one at home under the one in the plan, each need their own.
  final _plateShaders = Expando<ui.FragmentShader>();
  final _steamShaders = Expando<ui.FragmentShader>();
  final _katoriShaders = <int, ui.FragmentShader>{};
  final _images = <String, FoodImages>{};

  bool get hasSteam => _steam != null;

  ui.Shader? plateShader(Object owner, double radius, Offset light, double warm, List<(Offset, double, double)> bowls) {
    if (_plate == null) return null;
    final s = _plateShaders[owner] ??= _plate.fragmentShader();
    s
      ..setFloat(0, radius)
      ..setFloat(1, light.dx)
      ..setFloat(2, light.dy)
      ..setFloat(3, warm);
    _setSpots(s, 4, bowls);
    return s;
  }

  ui.Shader? steamShader(Object owner, double radius, double time, List<(Offset, double, double)> hot) {
    if (_steam == null) return null;
    final s = _steamShaders[owner] ??= _steam.fragmentShader();
    s
      ..setFloat(0, radius)
      ..setFloat(1, time);
    _setSpots(s, 2, hot);
    return s;
  }

  static void _setSpots(ui.FragmentShader s, int from, List<(Offset, double, double)> spots) {
    for (var i = 0; i < 7; i++) {
      final (at, r, k) = i < spots.length ? spots[i] : (const Offset(9, 9), .01, 0.0);
      s
        ..setFloat(from + i * 4, at.dx)
        ..setFloat(from + i * 4 + 1, at.dy)
        ..setFloat(from + i * 4 + 2, r)
        ..setFloat(from + i * 4 + 3, k);
    }
  }

  /// One shader object per bowl, so several can be drawn in one frame.
  ui.Shader? katoriShader(int slot, double radius, Offset light, double level, Color food, double turn) {
    if (_katori == null) return null;
    final s = _katoriShaders.putIfAbsent(slot, _katori.fragmentShader);
    return s
      ..setFloat(0, radius)
      ..setFloat(1, light.dx)
      ..setFloat(2, light.dy)
      ..setFloat(3, level)
      ..setFloat(4, food.r)
      ..setFloat(5, food.g)
      ..setFloat(6, food.b)
      ..setFloat(7, turn);
  }

  ui.Shader? foodShader(
    int kind,
    double seed,
    double radius,
    Color low,
    Color high,
    Color oil,
    double oilAmount,
    double gloss,
  ) {
    if (_food == null) return null;
    final s = _food.fragmentShader();
    var i = 0;
    for (final v in [
      radius,
      kind.toDouble(),
      seed,
      low.r, low.g, low.b,
      high.r, high.g, high.b,
      oil.r, oil.g, oil.b,
      oilAmount,
      gloss,
    ]) {
      s.setFloat(i++, v);
    }
    return s;
  }

  /// The painted food for [dish], at least [pixels] wide. Sizes are stepped so
  /// a bowl that grows on screen does not repaint its food every frame.
  FoodImages food(String dish, double pixels) {
    final size = pixels <= 110 ? 128 : pixels <= 230 ? 256 : pixels <= 420 ? 448 : 720;
    return _images.putIfAbsent('$dish@$size', () {
      ui.Image bake(void Function(FoodPainter) paint, int seed) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)..translate(size / 2, size / 2);
        final round = dishById[dish]?.vessel == Vessel.katori;
        final r = round ? size / 2 - 1 : size / 2 * .94;
        if (round) canvas.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r)));
        paint(FoodPainter(canvas, r, this, seed));
        final picture = recorder.endRecording();
        final image = picture.toImageSync(size, size);
        picture.dispose();
        return image;
      }

      final seed = dish.codeUnits.fold(7, (a, b) => (a * 31 + b) & 0xFFFFF);
      return FoodImages(
        bake((f) => paintBody(f, dish), seed),
        bake((f) => paintGarnish(f, dish), seed + 1),
      );
    });
  }

  /// A heap of ground spice for the spice box.
  FoodImages spice(String id, double pixels) {
    final size = pixels <= 110 ? 128 : 256;
    return _images.putIfAbsent('spice/$id@$size', () {
      ui.Image bake(void Function(FoodPainter) paint) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)..translate(size / 2, size / 2);
        final r = size / 2 - 1;
        canvas.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r)));
        paint(FoodPainter(canvas, r, this, id.length * 91));
        final picture = recorder.endRecording();
        final image = picture.toImageSync(size, size);
        picture.dispose();
        return image;
      }

      return FoodImages(bake((f) => paintSpice(f, id)), bake((_) {}));
    });
  }

  /// Steel without shaders.
  static Shader steelFallback(double r, Offset light) => SweepGradient(
    transform: GradientRotation(math.atan2(light.dy - .9, light.dx - .6)),
    colors: const [
      Color(0xFFFAFDFE), Color(0xFFA9B5BB), Color(0xFF8A979E), Color(0xFFBAC5CA),
      Color(0xFFF2F6F8), Color(0xFFA4B0B7), Color(0xFF86939A), Color(0xFFB5C0C6), Color(0xFFFAFDFE),
    ],
  ).createShader(Rect.fromCircle(center: Offset.zero, radius: r));
}
