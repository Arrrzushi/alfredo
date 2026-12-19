import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../data/dishes.dart';
import '../../engine/dish.dart';
import '../widgets/controls.dart';
import 'plating.dart';
import 'table_painter.dart';

/// A damped spring, stepped by hand so it can change its mind at any moment.
class _Spring {
  _Spring(this.x);
  double x;
  double v = 0;

  bool step(double to, double dt, {double stiffness = 170, double damping = 22}) {
    v += ((to - x) * stiffness - v * damping) * dt;
    x += v * dt;
    if ((to - x).abs() < .0006 && v.abs() < .006) {
      x = to;
      v = 0;
      return false;
    }
    return true;
  }
}

class _Placed {
  _Placed(this.dish, Offset from, this.radius)
    : x = _Spring(from.dx),
      y = _Spring(from.dy);

  final String dish;
  final _Spring x;
  final _Spring y;
  final _Spring radius;
  final lift = _Spring(1);
  final level = _Spring(1);
  final garnish = _Spring(1);
  final heat = _Spring(0);
  final size = _Spring(1);
  Serving? target;
  bool leaving = false;
  bool held = false;
  bool landed = false;
  Offset grip = Offset.zero;

  /// Its seat before it was taken away.
  Seat last = const Seat(Offset.zero, .2);

  Serving get serving => Serving(
    dish,
    level: level.x.clamp(0, 1),
    garnish: garnish.x.clamp(0, 1),
    heat: heat.x.clamp(0, 1),
    lift: lift.x.clamp(0, 1),
    scale: size.x.clamp(0, 2),
  );
}

/// A laid table. Drop dishes on it, drag them off, tap one to look closer, or
/// drag across the bare plate to move the light.
class TableView extends StatefulWidget {
  const TableView({
    super.key,
    required this.servings,
    required this.ware,
    this.onTap,
    this.onRemove,
    this.onDrop,
    this.engraving,
    this.warm = 0,
    this.describe,
    this.sweep = false,
    this.slides = false,
  });

  final List<Serving> servings;

  /// What it is all served on.
  final Ware ware;
  final ValueChanged<String>? onTap;
  final ValueChanged<String>? onRemove;

  /// A dish was dragged here from the shelf.
  final ValueChanged<String>? onDrop;

  /// Words engraved in the middle of an empty plate.
  final String? engraving;
  final double warm;

  /// What a screen reader says about a dish.
  final String Function(String dish)? describe;

  /// Light slides across the plate once when it appears.
  final bool sweep;

  /// Lies on a page that slides sideways. Pulling a dish up or down still
  /// lifts it off.
  final bool slides;

  @override
  State<TableView> createState() => _TableViewState();
}

class _TableViewState extends State<TableView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _steel = ValueNotifier(0);
  final _steam = ValueNotifier(0);
  final _placed = <String, _Placed>{};
  late final _lightX = _Spring(widget.sweep ? -1.1 : 0);
  late final _lightY = _Spring(widget.sweep ? .5 : 0);
  Offset _lightTo = Offset.zero;
  Duration _last = Duration.zero;
  double _time = 2;
  Offset? _dropAt;
  _Placed? _held;
  bool _shining = false;
  late final _wareX = _Spring(0);
  late final _wareY = _Spring(0);
  late final _wareSize = _Spring(1);
  late Ware _ware = widget.ware;
  double _turn = 0;
  Setting _setting = const Setting(Ware.plate, Offset.zero, 1, {});
  double _side = 1;

  bool get _hot => _placed.values.any((p) => p.heat.x > .01 || p.heat.x < (p.target?.heat ?? 0));

  @override
  void initState() {
    super.initState();
    _sync(first: true);
  }

  @override
  void didUpdateWidget(TableView old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _wake();
  }

  void _sync({bool first = false}) {
    final dishes = [for (final s in widget.servings) ?dishById[s.dish]];
    final setting = lay(dishes, widget.ware);
    final seats = setting.seats;
    for (final s in widget.servings) {
      final seat = seats[s.dish];
      if (seat == null) continue;
      var p = _placed[s.dish];
      if (p == null || p.leaving) {
        final from = first ? seat.at : _dropAt ?? p?.serving.let((_) => Offset(p!.x.x, p.y.x)) ?? Offset(seat.at.dx * .4, 1.25);
        p = _Placed(s.dish, from, _Spring(first ? seat.radius : seat.radius * 1.12));
        p.level.x = s.level;
        p.garnish.x = s.garnish;
        p.heat.x = first ? s.heat : 0;
        p.size.x = s.scale;
        if (first) {
          p.lift.x = 0;
          p.landed = true;
        }
        _placed[s.dish] = p;
      }
      p.target = s;
      p.last = seat;
    }
    _dropAt = null;
    for (final p in _placed.values) {
      if (!seats.containsKey(p.dish)) p.leaving = true;
    }
    _seats = seats;
    _setting = setting;
    if (first) {
      _wareX.x = setting.at.dx;
      _wareY.x = setting.at.dy;
      _wareSize.x = setting.size;
    }
    // The first time, didChangeDependencies follows and starts the motion.
    if (!first) _wake();
  }

  Map<String, Seat> _seats = const {};

  void _wake() {
    if (!mounted) return;
    if (calm(context)) {
      // No movement: everything is simply where it belongs.
      _placed.removeWhere((_, p) => p.leaving);
      for (final p in _placed.values) {
        if (!p.held) _settle(p);
      }
      _lightX.x = _lightTo.dx;
      _lightY.x = _lightTo.dy;
      _wareX.x = _setting.at.dx;
      _wareY.x = _setting.at.dy;
      _wareSize.x = _setting.size;
      _ware = widget.ware;
      _turn = 0;
      _ticker.stop();
      _steel.value++;
      _steam.value++;
      return;
    }
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _settle(_Placed p) {
    final seat = _seats[p.dish]!;
    final t = p.target!;
    p
      ..x.x = seat.at.dx
      ..y.x = seat.at.dy
      ..radius.x = seat.radius
      ..lift.x = 0
      ..level.x = t.level
      ..garnish.x = t.garnish
      ..heat.x = t.heat
      ..size.x = t.scale
      ..landed = true;
  }

  void _tick(Duration now) {
    final elapsed = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (elapsed <= 0) return;
    // Small fixed steps stay stable when a frame takes long.
    final dt = math.min(elapsed, .05);
    _time += dt;
    const steps = 3;
    var moving = false;
    final gone = <String>[];
    for (var i = 0; i < steps; i++) {
      final h = dt / steps;
      moving = false;
      for (final p in _placed.values) {
        if (p.leaving) {
          p.y.step(p.y.x + .9, h, stiffness: 40, damping: 14);
          p.lift.step(1, h);
          p.size.step(-.05, h, stiffness: 120, damping: 24);
          moving = true;
          if (p.size.x < .06) gone.add(p.dish);
          continue;
        }
        final seat = _seats[p.dish]!;
        final t = p.target!;
        var m = false;
        if (!p.held) {
          final far = (Offset(p.x.x, p.y.x) - seat.at).distance;
          m |= p.x.step(seat.at.dx, h, stiffness: 150, damping: 20);
          m |= p.y.step(seat.at.dy, h, stiffness: 150, damping: 20);
          m |= p.lift.step(far > .10 ? .8 : 0, h, stiffness: 260, damping: 26);
          if (far < .03 && !p.landed) {
            p.landed = true;
            HapticFeedback.lightImpact();
          }
        } else {
          m |= p.lift.step(1, h, stiffness: 260, damping: 26);
        }
        m |= p.radius.step(seat.radius, h);
        // Food pours rather than springs.
        m |= p.level.step(t.level, h, stiffness: 26, damping: 11);
        m |= p.garnish.step(t.garnish, h, stiffness: 40, damping: 13);
        m |= p.heat.step(t.heat, h, stiffness: 6, damping: 5);
        m |= p.size.step(t.scale, h, stiffness: 190, damping: 17);
        moving |= m;
      }
      moving |= _wareX.step(_setting.at.dx, h, stiffness: 150, damping: 20);
      moving |= _wareY.step(_setting.at.dy, h, stiffness: 150, damping: 20);
      moving |= _wareSize.step(_setting.size, h, stiffness: 150, damping: 20);
      // A new plate slides in under the food: up, swapped, down again.
      if (_ware != widget.ware || _turn > 0) {
        _turn += h / .34;
        if (_turn >= .5) _ware = widget.ware;
        if (_turn >= 1) _turn = 0;
        moving = true;
      }
      moving |= _lightX.step(_lightTo.dx, h, stiffness: _shining ? 90 : 14, damping: _shining ? 18 : 6.5);
      moving |= _lightY.step(_lightTo.dy, h, stiffness: _shining ? 90 : 14, damping: _shining ? 18 : 6.5);
    }
    gone.forEach(_placed.remove);
    if (moving || gone.isNotEmpty) _steel.value++;
    if (_hot) {
      _steam.value++;
    } else if (!moving) {
      _steam.value++;
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _steel.dispose();
    _steam.dispose();
    super.dispose();
  }

  Offset _plate(Offset local) => (local - Offset(_side / 2, _side / 2)) / (_side / 2);

  _Placed? _at(Offset p) {
    _Placed? hit;
    for (final o in _placed.values) {
      if (o.leaving) continue;
      if ((p - Offset(o.x.x, o.y.x)).distance > o.radius.x) continue;
      if (hit == null || _seats[o.dish]?.holder != Holder.none) hit = o;
    }
    return hit;
  }

  void _panStart(DragStartDetails d) {
    final p = _plate(d.localPosition);
    final hit = widget.onRemove == null ? null : _at(p);
    if (hit != null) {
      HapticFeedback.selectionClick();
      _held = hit
        ..held = true
        ..grip = Offset(hit.x.x, hit.y.x) - p;
    } else {
      _shining = true;
      _lightTo = _clamp(p);
    }
    _wake();
  }

  static Offset _clamp(Offset p) => p.distance > 1 ? p / p.distance : p;

  void _panUpdate(DragUpdateDetails d) {
    final p = _plate(d.localPosition);
    final held = _held;
    if (held != null) {
      held.x.x = p.dx + held.grip.dx;
      held.y.x = p.dy + held.grip.dy;
      held.x.v = 0;
      held.y.v = 0;
      if (calm(context)) _steel.value++;
    } else {
      _lightTo = _clamp(p);
    }
    _wake();
  }

  void _panEnd([DragEndDetails? d]) {
    final held = _held;
    if (held != null) {
      held.held = false;
      final speed = d == null ? Offset.zero : d.velocity.pixelsPerSecond / (_side / 2);
      held.x.v = speed.dx.clamp(-4, 4);
      held.y.v = speed.dy.clamp(-4, 4);
      final land = Offset(held.x.x, held.y.x) + speed * .12;
      if (land.distance > 1.02) widget.onRemove?.call(held.dish);
      _held = null;
    }
    _shining = false;
    _lightTo = Offset.zero;
    _wake();
  }

  /// On a sliding page only an upward or downward pull takes a dish.
  Widget? _lifted(Widget? child) {
    if (!widget.slides || widget.onRemove == null) return child;
    Offset local(Offset global) => (_table.currentContext!.findRenderObject()! as RenderBox).globalToLocal(global);
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      gestures: {
        _Pull: GestureRecognizerFactoryWithHandlers<_Pull>(_Pull.new, (g) {
          g
            ..dragStartBehavior = DragStartBehavior.down
            ..onStart = ((d) => _panStart(DragStartDetails(localPosition: local(d.globalPosition), globalPosition: d.globalPosition)))
            ..onUpdate = ((d) => _panUpdate(DragUpdateDetails(localPosition: local(d.globalPosition), globalPosition: d.globalPosition)))
            ..onEnd = _panEnd
            ..onCancel = _panEnd;
        }),
      },
      child: child,
    );
  }

  final _table = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final empty = widget.servings.isEmpty;
    Widget plate = LayoutBuilder(
      builder: (context, box) {
        _side = box.biggest.shortestSide;
        List<Serving> servings() => [for (final p in _placed.values) p.serving];
        Map<String, Seat> seats() => {
          for (final p in _placed.values)
            p.dish: () {
              final s = _seats[p.dish] ?? p.last;
              return Seat(Offset(p.x.x, p.y.x), p.radius.x, holder: s.holder, lie: s.lie, room: s.room);
            }(),
        };
        return SizedBox.square(
          key: _table,
          dimension: _side,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true,
            onTapUp: widget.onTap == null
                ? null
                : (d) {
                    final hit = _at(_plate(d.localPosition));
                    if (hit != null) widget.onTap!(hit.dish);
                  },
            onPanStart: widget.slides ? null : _panStart,
            onPanUpdate: widget.slides ? null : _panUpdate,
            onPanEnd: widget.slides ? null : _panEnd,
            onPanCancel: widget.slides ? null : _panEnd,
            child: Stack(
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    painter: TablePainter(
                      servings: servings,
                      seats: seats,
                      ware: () => WareNow(_ware, at: Offset(_wareX.x, _wareY.x), size: _wareSize.x, turn: _turn),
                      light: () => Offset(_lightX.x, _lightY.x),
                      pixelRatio: ratio,
                      warm: widget.warm,
                      repaint: _steel,
                    ),
                  ),
                ),
                if (widget.engraving != null)
                  IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: empty ? 1 : 0,
                      duration: const Duration(milliseconds: 220),
                      child: Center(
                        child: SizedBox(
                          width: _side * .56,
                          child: _Engraved(widget.engraving!, size: _side * .062),
                        ),
                      ),
                    ),
                  ),
                IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: SteamPainter(servings: servings, seats: seats, time: () => _time, repaint: _steam),
                    ),
                  ),
                ),
                // The picture above is silent, so each dish gets a name here.
                for (final s in widget.servings)
                  if (_seats[s.dish] case final seat?)
                    Positioned.fromRect(
                      rect: Rect.fromCircle(
                        center: (seat.at + const Offset(1, 1)) * _side / 2,
                        radius: seat.radius * _side / 2,
                      ),
                      child: Semantics(
                        button: widget.onTap != null,
                        image: true,
                        label: widget.describe?.call(s.dish) ?? dishById[s.dish]!.name,
                        onTap: widget.onTap == null ? null : () => widget.onTap!(s.dish),
                        child: _lifted(widget.onTap == null
                            ? null
                            : FocusableActionDetector(
                                mouseCursor: SystemMouseCursors.click,
                                actions: {
                                  ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onTap!(s.dish)),
                                },
                                child: Builder(
                                  builder: (context) => DecoratedBox(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Focus.of(context).hasFocus && FocusManager.instance.highlightMode == FocusHighlightMode.traditional
                                          ? Border.all(color: const Color(0xFF2E1A12), width: 3)
                                          : null,
                                    ),
                                  ),
                                ),
                              )),
                      ),
                    ),
              ],
            ),
          ),
        );
      },
    );

    if (widget.onDrop != null) {
      final table = plate;
      plate = DragTarget<String>(
        onWillAcceptWithDetails: (d) => true,
        onAcceptWithDetails: (d) {
          final box = context.findRenderObject()! as RenderBox;
          final local = box.globalToLocal(d.offset);
          _dropAt = _plate(local - Offset((box.size.width - _side) / 2, (box.size.height - _side) / 2));
          widget.onDrop!(d.data);
          _dropAt = null;
        },
        builder: (context, _, _) => Center(child: table),
      );
    }
    return plate;
  }
}

/// A drag that starts a little earlier than the page does, so a dish that is
/// pulled up comes along.
class _Pull extends VerticalDragGestureRecognizer {
  @override
  bool hasSufficientGlobalDistanceToAccept(PointerDeviceKind kind, double? deviceTouchSlop) =>
      globalDistanceMoved.abs() > (kind == PointerDeviceKind.mouse ? .8 : 13);
}

extension<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

/// Words cut into steel: a dark stroke with a lit lower edge.
class _Engraved extends StatelessWidget {
  const _Engraved(this.text, {required this.size});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35),
    style: TextStyle(
      fontFamily: 'Anek',
      fontSize: size,
      height: 1.18,
      color: const Color(0xFF26343B),
      fontVariations: const [FontVariation('wght', 560), FontVariation('wdth', 96)],
      shadows: const [Shadow(color: Color(0xD9FFFFFF), offset: Offset(0, 1.2), blurRadius: .4)],
    ),
  );
}
