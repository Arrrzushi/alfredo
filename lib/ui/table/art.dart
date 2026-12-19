import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../engine/dish.dart';
import 'bits.dart';
import 'food.dart';
import 'looks.dart';
import 'plating.dart';
import 'stock_art.dart';
import 'table_painter.dart';

/// Two painted layers for one dish.
class FoodImages {
  FoodImages(this.body, this.garnish);
  final ui.Image body;
  final ui.Image garnish;
}

/// Loads the shaders once and keeps the painted food.
///
/// If a device cannot compile the shaders the table still draws, with plain
/// gradients instead of steel, glaze and wood.
class TableArt {
  TableArt._(this._plate, this._katori, this._food, this._steam, this._ware);

  static TableArt instance = TableArt._(null, null, null, null, null);

  static Future<void> load() async {
    Future<ui.FragmentProgram?> get(String name) async {
      try {
        return await ui.FragmentProgram.fromAsset('shaders/$name.frag');
      } catch (e) {
        debugPrint('Alfredo: shader $name is not available, using gradients.');
        return null;
      }
    }

    final p = await Future.wait([get('plate'), get('katori'), get('food'), get('steam'), get('ware')]);
    instance = TableArt._(p[0], p[1], p[2], p[3], p[4]);
  }

  final ui.FragmentProgram? _plate;
  final ui.FragmentProgram? _katori;
  final ui.FragmentProgram? _food;
  final ui.FragmentProgram? _steam;
  final ui.FragmentProgram? _ware;

  // A shader object remembers its last numbers. Two plates alive at once, such
  // as the one at home under the one in the plan, each need their own.
  final _plateShaders = Expando<ui.FragmentShader>();
  final _steamShaders = Expando<ui.FragmentShader>();
  final _katoriShaders = <int, ui.FragmentShader>{};
  final _wareShaders = Expando<Map<int, ui.FragmentShader>>();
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

  /// Any ware that is not steel. [slot] tells the plates of one table apart.
  ui.Shader? wareShader(Object owner, int slot, double radius, Offset light, Glaze g, List<(Offset, double, double)> on) {
    if (_ware == null) return null;
    final s = (_wareShaders[owner] ??= {}).putIfAbsent(slot, _ware.fragmentShader);
    var i = 0;
    for (final v in [radius, light.dx, light.dy, g.kind.toDouble(), g.tone.r, g.tone.g, g.tone.b, g.edge.r, g.edge.g, g.edge.b, (slot % 17) * .37]) {
      s.setFloat(i++, v);
    }
    _setSpots(s, i, on);
    return s;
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
    double gloss, {
    int edge = 0,
  }) {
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
      edge.toDouble(),
    ]) {
      s.setFloat(i++, v);
    }
    return s;
  }

  /// The painted food for [dish], at least [pixels] wide. Sizes are stepped so
  /// a bowl that grows on screen does not repaint its food every frame.
  FoodImages food(Dish dish, double pixels, {Lie lie = Lie.bowl}) {
    final size = pixels <= 110 ? 128 : pixels <= 230 ? 256 : pixels <= 420 ? 448 : 720;
    return _images.putIfAbsent('${dish.id}/${lie.name}@$size', () {
      ui.Image bake(void Function(FoodPainter) paint, int seed) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)..translate(size / 2, size / 2);
        final r = lie == Lie.bowl ? size / 2 - 1 : size / 2 * .92;
        if (lie == Lie.bowl) canvas.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r)));
        paint(FoodPainter(canvas, r, this, seed, lie: lie));
        final picture = recorder.endRecording();
        final image = picture.toImageSync(size, size);
        picture.dispose();
        return image;
      }

      final seed = dish.id.codeUnits.fold(7, (a, b) => (a * 31 + b) & 0xFFFFF);
      final byHand = foodGlow.containsKey(dish.id);
      return FoodImages(
        bake((f) => byHand ? paintBody(f, dish.id) : f.body(dish.look, seed: seed), seed),
        bake((f) => byHand ? paintGarnish(f, dish.id) : f.finish(dish.look), seed + 1),
      );
    });
  }

  final _plates = <String, ui.Image>{};

  /// A whole laid table as one picture, for lists and pickers.
  ui.Image? platedNow(String key, int pixels) => _plates['$key@$pixels'];

  ui.Image plated(String key, List<Dish> dishes, Ware ware, int pixels) => _plates.putIfAbsent('$key@$pixels', () {
    // Old ones go first when somebody has looked at a great many.
    if (_plates.length > 260) _plates.remove(_plates.keys.first)?.dispose();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final setting = lay(dishes, ware);
    TablePainter(
      servings: () => [for (final d in dishes) Serving(d.id)],
      seats: () => setting.seats,
      ware: () => WareNow(setting.ware, at: setting.at, size: setting.size),
      light: () => Offset.zero,
      pixelRatio: 1,
      bare: pixels < 330,
      repaint: ChangeNotifier(),
    ).paint(canvas..translate(pixels * .06, pixels * .06), Size.square(pixels * .88));
    final picture = recorder.endRecording();
    final image = picture.toImageSync(pixels, pixels);
    picture.dispose();
    return image;
  });

  /// An ingredient in a small bowl.
  ui.Image stock(Ingredient i, int pixels) => _plates.putIfAbsent('stock/${i.id}@$pixels', () {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..translate(pixels * .49, pixels * .48);
    paintBowl(canvas, bowlOf(i), pixels * .44, i.id.codeUnits.fold(7, (a, c) => (a * 31 + c) & 0xFFFF), (f) => paintStock(f, i));
    final picture = recorder.endRecording();
    final image = picture.toImageSync(pixels, pixels);
    picture.dispose();
    return image;
  });

  /// One small drawing that stands for a mood.
  ui.Image token(Mood mood, int pixels) => _plates.putIfAbsent('mood/${mood.name}@$pixels', () {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..translate(pixels / 2, pixels / 2);
    paintMood(FoodPainter(canvas, pixels * .46, this, mood.index * 31 + 5, lie: Lie.plate), mood);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(pixels, pixels);
    picture.dispose();
    return image;
  });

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

/// What each mood looks like, as one mouthful.
void paintMood(FoodPainter f, Mood mood) {
  switch (mood) {
    case Mood.spicy:
      f.dryChilli(const Offset(-.10, -.18), 1.0, .5);
      f.dryChilli(const Offset(.12, .34), .86, -.35);
    case Mood.comforting:
      f.body(const Look(Base.pasta, 0xF2B53A, 0xC67F1C, [Bit.cheese]), seed: 5);
    case Mood.light:
      f.lettuce(const Offset(-.12, .10), .66, const Color(0xFF8CC23E));
      f.cucumber(const Offset(.30, -.26), .40);
      f.ball(const Offset(.36, .42), .26, const Color(0xFFDB2F1E));
    case Mood.crunchy:
      f.body(const Look(Base.fries, 0xEDB440, 0xC07E1E), seed: 3);
    case Mood.fresh:
      f.limeWedge(const Offset(-.12, -.34), .82, .35);
      f.leaf(const Offset(.34, .34), .46, color: const Color(0xFF2F8A4A));
      f.leaf(const Offset(-.20, .46), .36, color: const Color(0xFF2F8A4A));
    case Mood.cheesy:
      f.body(const Look(Base.pizza, 0xC93A1C, 0xE3B877, [Bit.mozzarella]), seed: 8);
    case Mood.soupy:
      f.canvas.drawCircle(Offset(f.r * .03, f.r * .06), f.r * .97, Paint()..color = const Color(0x66140A04)..maskFilter = MaskFilter.blur(BlurStyle.normal, f.r * .05));
      f.canvas.drawCircle(Offset.zero, f.r * .97, Paint()..color = const Color(0xFF1E3A5C));
      f.canvas.drawCircle(Offset.zero, f.r * .88, Paint()..color = const Color(0xFFF3EAD6));
      f.canvas.save();
      f.canvas.scale(.84);
      f.base(6, 3, const Color(0xFF8E5A1C), const Color(0xFFD79A48), oil: const Color(0xFFF0C070), oilAmount: .6, gloss: 1, own: false);
      f.noodles(const Color(0xFFF0D592), width: .07, bundles: 9, within: .62, each: 5);
      f.halfEgg(const Offset(-.30, -.28), .32, .4);
      for (var i = 0; i < 10; i++) {
        f.bit(Bit.scallion, f.spot(.6), .16);
      }
      f.canvas.restore();
    case Mood.smoky:
      f.canvas.save();
      f.canvas.translate(f.r * .10, f.r * .02);
      f.canvas.scale(1.18);
      f.steak(const Color(0xFF6E3A1E), const Color(0xFFB84A3A), 4);
      f.canvas.restore();
    case Mood.sweet:
      f.strawberry(const Offset(-.20, .02), .72, .25);
      f.berry(const Offset(.48, .36), .25);
      f.berry(const Offset(.52, -.28), .27);
    case Mood.quick:
      f.friedEgg(Offset.zero, .86);
  }
}
