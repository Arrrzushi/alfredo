import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../engine/dish.dart' show ovenHot, ovenOn;
import '../../engine/menu.dart';
import '../../engine/planner.dart';
import '../../state/kitchen.dart';
import '../table/plating.dart';
import '../table/table_painter.dart';
import '../table/table_view.dart';
import '../theme/dish_tones.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/icons.dart';
import '../words.dart';
import 'cook_screen.dart';
import 'dish_sheet.dart';
import 'table_screen.dart' show sideBySide;

/// The whole meal woven into one timeline: your hands on the left, the burners
/// and the oven on the right, and every dish running down into the plate.
class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    if (k.chosen.isEmpty) {
      return const Scaffold(backgroundColor: Tone.steel, body: SizedBox());
    }
    final plan = k.plan;
    final hands = plan.slots.where((s) => s.step.hands).fold(0, (a, s) => a + s.end - s.start);
    final across = MediaQuery.sizeOf(context).width;
    final wide = sideBySide(context);
    final missing = k.shopping.length;

    final intro = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${(plan.length / 60).round()} minutes',
          style: anek(across < 900 ? (wide ? 44 : 52) : 56, weight: 780, width: 112, height: .95, spacing: -1),
        ),
        const SizedBox(height: 6),
        Text(
          [
            hands >= plan.length * .97 ? 'There is something for your hands all the way.' : 'Your hands are busy for ${(hands / 60).round()} of them.',
            if (k.chosen.length > 1) 'Each colour is a dish, and they all run down into the plate.',
          ].join(' '),
          style: anek(17.5, color: Tone.wet),
        ),
        for (final d in k.chosen)
          if (d.ahead != null) ...[const SizedBox(height: 12), Note(d.ahead!, fill: Tone.bright)],
        for (final w in plan.longWaits) ...[
          const SizedBox(height: 12),
          Note(_waitText(k, w), fill: Tone.bright),
        ],
        if (missing > 0 && k.pantry.isNotEmpty) ...[
          const SizedBox(height: 12),
          Note('${count(missing, 'thing')} still to buy. They are on the shopping list.', fill: Tone.bright, color: Tone.tamarind),
        ],
      ],
    );
    final actions = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MainButton('Start cooking', glyph: Glyph.flame, onPressed: () => startCooking(context)),
        const SizedBox(height: 8),
        QuietButton('Watch a practice run, about a minute', onPressed: () => startCooking(context, practice: true)),
      ],
    );

    return Scaffold(
      backgroundColor: Tone.steel,
      body: SafeArea(
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: across < 900 ? across * .42 : 440,
                    child: SingleChildScrollView(
                      padding: across < 900 ? const EdgeInsets.fromLTRB(16, 4, 16, 16) : const EdgeInsets.fromLTRB(40, 24, 28, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Back(),
                          SizedBox(height: across < 900 ? 4 : 28),
                          intro,
                          SizedBox(height: across < 900 ? 14 : 28),
                          actions,
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: across < 900 ? const EdgeInsets.fromLTRB(4, 14, 16, 24) : const EdgeInsets.fromLTRB(12, 32, 48, 40),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: Timeline(plan: plan, kitchen: k),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                          sliver: SliverToBoxAdapter(child: Align(alignment: Alignment.centerLeft, child: _Back())),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                          sliver: SliverToBoxAdapter(child: intro),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                          sliver: SliverToBoxAdapter(child: Timeline(plan: plan, kitchen: k)),
                        ),
                      ],
                    ),
                  ),
                  DecoratedBox(
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: Tone.line, width: 1.5))),
                    child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: actions),
                  ),
                ],
              ),
      ),
    );
  }

  static String _waitText(Kitchen k, LongWait w) {
    final name = k.menu.dish(w.step.dish).name;
    final fix = k.burners < 3 ? 'Another burner or one dish less would fix it.' : 'Keep it covered and warm it just before you eat.';
    return w.step.isLast
        ? '$name is ready ${minutes(w.waits)} before you eat. $fix'
        : '$name has to wait ${minutes(w.waits)} halfway. Take it off the heat and cover it.';
  }
}

class _Back extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      IconPress(Glyph.back, label: 'Back to the table', onPressed: () => Navigator.maybePop(context));
}

/// Turns time into height. Short steps get room for their words, and long waits
/// are squeezed, but the order and what overlaps stay true.
class TimeScale {
  TimeScale(Plan plan, double textScale) {
    final marks = <int>{plan.start, plan.serveAt};
    final busy = <(int, int)>[];
    for (final s in plan.slots) {
      if (s.step.hands) {
        marks.addAll([s.start, s.end]);
        busy.add((s.start, s.end));
      }
    }
    _times = [...marks]..sort();
    _heights = [0];
    for (var i = 1; i < _times.length; i++) {
      final a = _times[i - 1], b = _times[i];
      final minutes = (b - a) / 60;
      final hands = busy.any((s) => s.$1 <= a && s.$2 >= b);
      _heights.add(_heights.last + (hands ? math.max(44 * textScale, minutes * 10) : math.max(16, minutes * 7)));
    }
  }

  late final List<int> _times;
  late final List<double> _heights;
  double get height => _heights.last;

  double call(int t) {
    if (t <= _times.first) return 0;
    for (var i = 1; i < _times.length; i++) {
      if (t <= _times[i]) {
        final f = (t - _times[i - 1]) / math.max(1, _times[i] - _times[i - 1]);
        return _heights[i - 1] + (_heights[i] - _heights[i - 1]) * f;
      }
    }
    return height;
  }
}

class Timeline extends StatelessWidget {
  const Timeline({super.key, required this.plan, required this.kitchen});
  final Plan plan;
  final Kitchen kitchen;

  static const _clockWidth = 46.0;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final y = TimeScale(plan, textScale);
    final menu = kitchen.menu;
    final tones = tonesFor([for (final d in menu.dishes) d.id]);
    // Burners that are used, and the oven when something goes in it.
    final burners = plan.slots.map((s) => (s.burner ?? -1) + 1).fold(0, math.max);
    final bakes = plan.slots.any((s) => s.step.oven != null && !s.step.hands);
    final lanes = burners + (bakes ? 1 : 0);
    return LayoutBuilder(
      builder: (context, box) {
        final lane = box.maxWidth > 520 ? 46.0 : (lanes > 3 ? 28.0 : 33.0);
        final handsLeft = _clockWidth * math.min(textScale, 1.5);
        final lanesLeft = box.maxWidth - lanes * (lane + 5);
        final gutter = menu.dishes.length * 6.0 + 10;
        final handsRight = lanesLeft - gutter;
        double restX(String dish) => handsRight + 9 + menu.dishes.indexWhere((d) => d.id == dish) * 6.0;
        double laneX(int b) => lanesLeft + b * (lane + 5) + lane / 2 + 5;
        const top = 34.0;
        final plate = math.min(300.0, box.maxWidth * .74);
        const fall = 118.0;
        final total = top + y.height + fall + plate + 76 * textScale;

        return SizedBox(
          height: total,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _ThreadPainter(
                    plan: plan,
                    y: y,
                    top: top,
                    laneX: laneX,
                    lane: lane,
                    handsX: (handsLeft + handsRight) / 2,
                    restX: restX,
                    plate: Offset(box.maxWidth / 2, top + y.height + fall + plate / 2),
                    plateRadius: plate / 2,
                    menu: menu,
                    tones: tones,
                    seats: lay(menu.dishes, kitchen.ware).seats,
                    lanes: lanes,
                    oven: bakes ? burners : null,
                  ),
                ),
              ),
              Positioned(
                left: handsLeft,
                top: 0,
                child: Row(
                  children: [
                    const GlyphIcon(Glyph.hand, size: 20, color: Tone.tamarind),
                    const SizedBox(width: 6),
                    Text('Your hands', style: anek(15.5, weight: 680, height: 1.2)),
                  ],
                ),
              ),
              for (var b = 0; b < lanes; b++)
                Positioned(
                  left: laneX(b) - lane / 2,
                  width: lane,
                  top: 0,
                  child: Semantics(
                    label: b == burners ? 'Oven' : 'Burner ${b + 1}',
                    excludeSemantics: true,
                    child: Center(child: GlyphIcon(b == burners ? Glyph.oven : Glyph.flame, size: 22, color: Tone.chilli)),
                  ),
                ),
              for (final s in plan.slots.where((s) => s.step.hands)) ...[
                Positioned(
                  left: 0,
                  width: handsLeft - 6,
                  top: top + y(s.start) + 4,
                  child: Text(
                    clockParts(context, kitchen.startBy.add(Duration(seconds: s.start - plan.start))).$1,
                    style: anek(14.5, weight: 560, width: 88, height: 1.1, color: Tone.wet, tabular: true),
                  ),
                ),
                Positioned(
                  left: handsLeft,
                  width: handsRight - handsLeft,
                  top: top + y(s.start) + 1.5,
                  height: y(s.end) - y(s.start) - 3,
                  child: _HandsBlock(slot: s, menu: menu, tone: tones[s.step.dish]!),
                ),
              ],
              for (final s in plan.slots.where((s) => s.burner != null && !s.step.hands))
                Positioned(
                  left: laneX(s.burner!) - lane / 2,
                  width: lane,
                  top: top + y(s.start),
                  height: math.max(20, y(s.end) - y(s.start)),
                  child: _Upright(menu.dish(s.step.dish).name, color: onTone(tones[s.step.dish]!), label: '${menu.def(s.step).title}, ${minutes(s.end - s.start)} on burner ${s.burner! + 1}'),
                ),
              for (final b in ovenBars(plan))
                Positioned(
                  left: laneX(burners) - lane / 2 + lane / b.of * b.at,
                  width: lane / b.of,
                  top: top + y(b.slot.start),
                  height: math.max(20, y(b.slot.end) - y(b.slot.start)),
                  child: _Upright(
                    b.heating ? '${b.slot.step.oven}°C' : menu.dish(b.slot.step.dish).name,
                    color: b.heating ? Tone.tamarind : onTone(tones[b.slot.step.dish]!),
                    label: '${menu.def(b.slot.step).title}, ${minutes(b.slot.end - b.slot.start)} in the oven at ${b.slot.step.oven} degrees',
                  ),
                ),
              Positioned(
                left: (box.maxWidth - plate) / 2,
                top: top + y.height + fall,
                width: plate,
                height: plate,
                child: TableView(
                  ware: kitchen.ware,
                  servings: [for (final d in menu.dishes) Serving(d.id, heat: d.cold ? 0 : .8)],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Text(
                  '${mealWord(kitchen.serveAt)} at ${clock(context, kitchen.serveAt)}',
                  textAlign: TextAlign.center,
                  style: anek(30, weight: 740, width: 104, height: 1.1),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One dish in the oven. Two at once share the lane.
class OvenBar {
  const OvenBar(this.slot, this.at, this.of);
  final Slot slot;
  final int at;
  final int of;

  /// Empty, on its way to being hot.
  bool get heating => slot.step.id == ovenHot;
}

List<OvenBar> ovenBars(Plan plan) {
  final all = [for (final s in plan.slots) if (s.step.oven != null && !s.step.hands && s.step.id != ovenOn) s]..sort((a, b) => a.start.compareTo(b.start));
  final at = <Slot, int>{};
  for (final s in all) {
    final taken = {for (final o in at.keys) if (o.end > s.start && o.start < s.end) at[o]};
    var i = 0;
    while (taken.contains(i)) {
      i++;
    }
    at[s] = i;
  }
  return [
    for (final s in all)
      OvenBar(s, at[s]!, 1 + [for (final o in all) if (o.end > s.start && o.start < s.end) at[o]!].fold(0, math.max)),
  ];
}

class _HandsBlock extends StatelessWidget {
  const _HandsBlock({required this.slot, required this.menu, required this.tone});
  final Slot slot;
  final Menu menu;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final def = menu.def(slot.step);
    final ink = onTone(tone);
    return Press(
      onPressed: () => showSheet<void>(
        context,
        (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(def.title, style: anek(30, weight: 740, width: 92, height: 1.08)),
            const SizedBox(height: 8),
            Text(menu.instruction(slot.step), style: anek(19, height: 1.4)),
            const SizedBox(height: 14),
            Text(
              '${menu.dish(slot.step.dish).name}, ${minutes(slot.end - slot.start)}${slot.burner == null ? '' : ', on burner ${slot.burner! + 1}'}',
              style: anek(17, color: Tone.wet),
            ),
          ],
        ),
      ),
      label: '${def.title}, ${minutes(slot.end - slot.start)}, ${menu.dish(slot.step.dish).name}',
      excludeChild: true,
      radius: 9,
      child: Container(
        padding: const EdgeInsets.fromLTRB(11, 3, 8, 3),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(9)),
        child: Row(
          children: [
            Expanded(
              child: Text(
                def.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: anek(15.5, weight: 640, width: 88, height: 1.12, color: ink),
              ),
            ),
            const SizedBox(width: 5),
            Text('${((slot.end - slot.start) / 60).round()}', style: anek(15.5, weight: 700, height: 1.1, color: ink, tabular: true)),
          ],
        ),
      ),
    );
  }
}

/// A dish name running up its burner.
class _Upright extends StatelessWidget {
  const _Upright(this.text, {required this.color, required this.label});
  final String text;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    excludeSemantics: true,
    child: LayoutBuilder(
      builder: (context, box) => box.maxHeight < 62
          ? const SizedBox()
          : RotatedBox(
              quarterTurns: 3,
              child: Center(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                  style: anek(14.5, weight: 640, width: 90, height: 1.1, color: color),
                ),
              ),
            ),
    ),
  );
}

class _ThreadPainter extends CustomPainter {
  _ThreadPainter({
    required this.plan,
    required this.y,
    required this.top,
    required this.laneX,
    required this.lane,
    required this.handsX,
    required this.restX,
    required this.plate,
    required this.plateRadius,
    required this.menu,
    required this.tones,
    required this.seats,
    required this.lanes,
    required this.oven,
  });

  final Map<String, Color> tones;
  final Map<String, Seat> seats;
  final int lanes;

  /// Which lane is the oven, if any.
  final int? oven;
  final Plan plan;
  final TimeScale y;
  final double top;
  final double Function(int burner) laneX;
  final double lane;
  final double handsX;
  final double Function(String dish) restX;
  final Offset plate;
  final double plateRadius;
  final Menu menu;

  @override
  void paint(Canvas canvas, Size size) {
    // Pressed channels for the burners and the oven.
    for (var b = 0; b < lanes; b++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(laneX(b) - lane / 2, top, lane, y.height), const Radius.circular(9)),
        Paint()..color = Tone.pressed.withValues(alpha: .55),
      );
    }
    Paint thread(String dish, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = tones[dish]!;

    // Between steps, and once it is done, a dish runs down its own thread.
    final bottom = top + y.height + 8;
    for (final (i, d) in menu.dishes.indexed) {
      final mine = [for (final s in plan.slots) if (s.step.dish == d.id) s]..sort((a, b) => a.start.compareTo(b.start));
      final x = restX(d.id);
      final end = plate + seats[d.id]!.at * plateRadius;
      final first = top + y(mine.first.start) + 12;
      final path = Path()
        ..moveTo(x, first)
        ..lineTo(x, bottom + i * 5)
        ..cubicTo(x, bottom + 62 + i * 5, end.dx, plate.dy - plateRadius - 66, end.dx, end.dy);
      canvas.drawPath(path, thread(d.id, 5)..color = Tone.steel);
      canvas.drawPath(path, thread(d.id, 3.4));
      for (final s in mine) {
        if (!s.step.hands) continue;
        final mid = top + (y(s.start) + y(s.end)) / 2;
        if (s.burner != null) canvas.drawLine(Offset(x, mid), Offset(laneX(s.burner!), mid), thread(d.id, 3.4));
        canvas.drawLine(Offset(handsX, mid), Offset(x, mid), thread(d.id, 3.4));
      }
    }

    for (final s in plan.slots) {
      final a = top + y(s.start), b = top + y(s.end);
      if (s.step.oven != null && !s.step.hands) continue;
      if (s.burner != null) {
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTRB(laneX(s.burner!) - lane / 2, a + (s.step.hands ? 1.5 : 0), laneX(s.burner!) + lane / 2, b),
          const Radius.circular(7),
        );
        canvas.drawRRect(rect, Paint()..color = tones[s.step.dish]!);
      } else if (!s.step.hands) {
        canvas.drawLine(Offset(restX(s.step.dish), a + 5), Offset(restX(s.step.dish), b - 5), thread(s.step.dish, 5));
      }
    }
    if (oven case final lane_?) {
      for (final bar in ovenBars(plan)) {
        final wide = lane / bar.of;
        final left = laneX(lane_) - lane / 2 + wide * bar.at;
        final a = top + y(bar.slot.start), b = top + y(bar.slot.end);
        final rect = Rect.fromLTRB(left + (bar.at > 0 ? 1 : 0), a, left + wide - (bar.at < bar.of - 1 ? 1 : 0), b);
        final paint = Paint();
        if (bar.heating) {
          // Warming up: cold steel to hot.
          paint.shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00F0AC12), Color(0xFFF0AC12)]).createShader(rect);
        } else {
          paint.color = tones[bar.slot.step.dish]!;
          final from = a + 8;
          canvas.drawLine(Offset(restX(bar.slot.step.dish), from), Offset(rect.left + 2, from), thread(bar.slot.step.dish, 3.4));
        }
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(7)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_ThreadPainter old) => old.plan != plan || old.lane != lane || old.plate != plate;
}
