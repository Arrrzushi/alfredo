import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../engine/dish.dart';
import '../widgets/controls.dart';
import 'art.dart';

/// Paints one picture at a time, with a clear frame after each, so a long list of
/// food never holds up a scroll or a tap. Pictures nobody is waiting for any more
/// are left out.
abstract final class _Kitchenette {
  static final _waiting = LinkedHashMap<Object, VoidCallback>.identity();
  static int? _frame;

  static void ask(Object who, VoidCallback paint) {
    _waiting[who] = paint;
    _frame ??= SchedulerBinding.instance.scheduleFrameCallback(_paintOne);
  }

  static void forget(Object who) {
    _waiting.remove(who);
    if (_waiting.isNotEmpty || _frame == null) return;
    SchedulerBinding.instance.cancelFrameCallbackWithId(_frame!);
    _frame = null;
  }

  static void _paintOne(Duration _) {
    _frame = null;
    final who = _waiting.keys.firstOrNull;
    if (who == null) return;
    _waiting.remove(who)!();
    if (_waiting.isNotEmpty) _frame ??= SchedulerBinding.instance.scheduleFrameCallback(_rest);
  }

  static void _rest(Duration _) => _frame = SchedulerBinding.instance.scheduleFrameCallback(_paintOne);
}

/// Food on its plate as a still picture.
class DishPicture extends StatelessWidget {
  const DishPicture(this.dishes, {super.key, required this.size, this.ware});

  DishPicture.one(Dish dish, {Key? key, required double size, Ware? ware}) : this([dish], key: key, size: size, ware: ware);

  final List<Dish> dishes;
  final double size;
  final Ware? ware;

  @override
  Widget build(BuildContext context) {
    final on = ware ?? dishes.first.ware;
    final name = '${on.name}/${dishes.map((d) => d.id).join('+')}';
    return _Picture(name, size: size, paint: (pixels) => TableArt.instance.plated(name, dishes, on, pixels));
  }
}

/// An ingredient in its bowl.
class StockPicture extends StatelessWidget {
  const StockPicture(this.ingredient, {super.key, required this.size});
  final Ingredient ingredient;
  final double size;

  @override
  Widget build(BuildContext context) =>
      _Picture('stock/${ingredient.id}', size: size, paint: (pixels) => TableArt.instance.stock(ingredient, pixels));
}

/// Shows what [paint] draws, as soon as its turn comes.
class _Picture extends StatefulWidget {
  const _Picture(this.name, {required this.size, required this.paint});
  final String name;
  final double size;
  final ui.Image Function(int pixels) paint;

  @override
  State<_Picture> createState() => _PictureState();
}

class _PictureState extends State<_Picture> {
  ui.Image? _image;
  String _asked = '';
  bool _late = false;

  void _find() {
    final wide = widget.size * MediaQuery.devicePixelRatioOf(context);
    final pixels = wide <= 160 ? 160 : wide <= 260 ? 260 : wide <= 380 ? 380 : 560;
    final ask = '${widget.name}@$pixels';
    if (ask == _asked) return;
    _asked = ask;
    _image?.dispose();
    _image = TableArt.instance.platedNow(widget.name, pixels)?.clone();
    if (_image != null) return _Kitchenette.forget(this);
    _late = true;
    _Kitchenette.ask(this, () {
      if (!mounted || _asked != ask) return;
      final image = widget.paint(pixels).clone();
      setState(() => _image = image);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _find();
  }

  @override
  void didUpdateWidget(_Picture old) {
    super.didUpdateWidget(old);
    _find();
  }

  @override
  void dispose() {
    _Kitchenette.forget(this);
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.size,
    child: AnimatedOpacity(
      opacity: _image == null ? 0 : 1,
      duration: Duration(milliseconds: _late && !calm(context) ? 180 : 0),
      child: _image == null ? null : RawImage(image: _image, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
    ),
  );
}

/// A mood as a mouthful of food.
class MoodPicture extends StatelessWidget {
  const MoodPicture(this.mood, {super.key, required this.size});
  final Mood mood;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pixels = size * MediaQuery.devicePixelRatioOf(context) > 130 ? 220 : 120;
    return RawImage(image: TableArt.instance.token(mood, pixels), width: size, height: size, filterQuality: FilterQuality.medium);
  }
}

/// A ware with nothing on it.
class BareWare extends StatelessWidget {
  const BareWare(this.ware, {super.key, required this.size});
  final Ware ware;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pixels = size * MediaQuery.devicePixelRatioOf(context) > 220 ? 260 : 160;
    return RawImage(image: TableArt.instance.plated('${ware.name}/', const [], ware, pixels), width: size, height: size, filterQuality: FilterQuality.medium);
  }
}
