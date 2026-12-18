import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../engine/dish.dart';
import '../../engine/menu.dart';
import '../../state/kitchen.dart';
import '../thali/thali_painter.dart';
import '../thali/thali_view.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/icons.dart';
import '../widgets/plate_between.dart';
import '../words.dart';
import 'ask_screen.dart';
import 'cook_screen.dart';
import 'plan_screen.dart';
import 'settings_sheet.dart';
import 'tonight_sheet.dart';

/// Home. The thali, what can go on it, and when dinner is.
class ThaliScreen extends StatelessWidget {
  const ThaliScreen({super.key});

  @override
  Widget build(BuildContext context) {
    if (sideBySide(context)) return const _Wide();
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: PlateBetween(
          viewport: box.maxHeight,
          above: const Padding(padding: EdgeInsets.fromLTRB(20, 8, 10, 0), child: _Header()),
          plate: const _Plate(),
          below: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: _Promise()),
              SizedBox(height: 10),
              _Shelf(),
              Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 10), child: _Go()),
            ],
          ),
        ),
      ),
    );
  }
}

/// A wide window, or a phone on its side.
bool sideBySide(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width >= 900 || (size.width >= 620 && size.width > size.height);
}

class _Wide extends StatelessWidget {
  const _Wide();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final pad = box.maxHeight < 600 ? 24.0 : 72.0;
      final plate = math.min(box.maxWidth * .54, box.maxHeight - pad);
      return Row(
        children: [
          SizedBox(
            width: plate + pad,
            child: Center(child: SizedBox.square(dimension: plate, child: const _Plate())),
          ),
          Expanded(
            child: box.maxHeight < 600
                // A phone on its side: the button stays in sight.
                ? const Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.only(top: 4, right: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [_Header(), SizedBox(height: 4), _Promise(), SizedBox(height: 8), _Shelf(inset: 0)],
                          ),
                        ),
                      ),
                      Padding(padding: EdgeInsets.fromLTRB(0, 4, 20, 8), child: _Go()),
                    ],
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: const SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(8, 28, 40, 28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Header(),
                            SizedBox(height: 14),
                            _Promise(),
                            SizedBox(height: 26),
                            _Shelf(wrap: true),
                            SizedBox(height: 22),
                            _Go(),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      );
    },
  );
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final empty = k.chosen.isEmpty;
    final screen = MediaQuery.sizeOf(context);
    final roomy = screen.width >= 1100 && screen.height >= 700;
    final (time, half) = clockParts(context, k.serveAt);
    final title = empty
        ? Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('What goes on the thali tonight?', style: anek(roomy ? 54 : 35, weight: 740, width: 88, height: 1.0)),
          )
        : Press(
            onPressed: () => showTonight(context),
            label: 'Dinner at $time $half, for ${k.people}, on ${count(k.burners, 'burner')}. Change',
            excludeChild: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Dinner at', style: anek(21, weight: 560, width: 92, height: 1.1)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(time, style: anek(roomy ? 96 : 62, weight: 780, width: 118, height: .94, spacing: -1, tabular: true)),
                      const SizedBox(width: 7),
                      Text(half, style: anek(23, weight: 640, width: 100)),
                    ],
                  ),
                ),
                Row(
                  children: [
                    Flexible(
                      child: Text('for ${k.people} on ${count(k.burners, 'burner')}', style: anek(17, weight: 500, height: 1.2, color: Tone.wet)),
                    ),
                    const SizedBox(width: 5),
                    const GlyphIcon(Glyph.down, size: 18, color: Tone.wet, weight: 2.6),
                  ],
                ),
              ],
            ),
          );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: title),
        IconPress(
          Glyph.ask,
          label: 'Ask Alfredo',
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AskScreen())),
        ),
        IconPress(Glyph.dials, label: 'Settings', onPressed: () => showSettings(context)),
      ],
    );
  }
}

class _Plate extends StatelessWidget {
  const _Plate();

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    return ThaliView(
      sweep: true,
      servings: [for (final d in k.chosen) Serving(d.id)],
      engraving: 'Drag a dish here, or tap one below',
      describe: (id) => '${k.chosen.firstWhere((d) => d.id == id).name}, on the thali. Open',
      onTap: (id) => showDish(context, id),
      onRemove: (id) => _takeOff(context, id),
      onDrop: (id) {
        if (!k.has(id)) _add(context, id);
      },
    );
  }
}

void _add(BuildContext context, String id) {
  final k = context.read<Kitchen>();
  if (k.toggle(id) == AddResult.full) {
    HapticFeedback.heavyImpact();
    tell(context, 'Five bowls is all a thali holds. Drag one off first.');
  }
}

void _takeOff(BuildContext context, String id) {
  final k = context.read<Kitchen>();
  final before = [...k.data.menu];
  final name = k.chosen.firstWhere((d) => d.id == id).name;
  k.toggle(id);
  tell(context, '$name is off the thali', action: 'Put back', onAction: () => k.setMenu(before));
}

/// What the plan promises, in one sentence.
class _Promise extends StatelessWidget {
  const _Promise();

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final style = anek(17.5, weight: 480, height: 1.28);
    final strong = anek(17.5, weight: 720, height: 1.28);
    if (k.chosen.isEmpty) {
      return Text(
        'Alfredo works out when to start each dish, so all of it is hot at the same time.',
        style: style,
      );
    }
    final plan = k.plan;
    final hot = k.chosen.where((d) => !d.cold).length;
    final wait = k.startBy.difference(k.now).inSeconds;
    final start = k.tooSoon
        ? 'Too close. Start now and'
        : wait < 60
        ? 'Start now and'
        : 'Start at ${clock(context, k.startBy)} and';
    return Semantics(
      liveRegion: true,
      child: Text.rich(
        TextSpan(
          style: style,
          children: [
            TextSpan(text: start),
            if (hot < 2)
              TextSpan(text: ' it takes ${minutes(plan.length)}.')
            else if (plan.hotSpread > 15 * 60) ...[
              const TextSpan(text: ' the first hot dish waits '),
              TextSpan(text: minutes(plan.hotSpread), style: strong),
              TextSpan(text: ' for the last. ${k.burners < 3 ? 'Another burner or fewer dishes would help.' : 'Fewer dishes would help.'}'),
            ] else ...[
              TextSpan(text: ' ${hot == 2 ? 'both' : 'all $hot'} hot dishes are ready within '),
              TextSpan(text: minutes(math.max(60, plan.hotSpread)), style: strong),
              const TextSpan(text: ' of each other.'),
            ],
          ],
        ),
      ),
    );
  }
}

class _Go extends StatelessWidget {
  const _Go();

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    if (k.session != null) {
      return MainButton(
        'Back to the stove',
        glyph: Glyph.flame,
        onPressed: () => resumeCooking(context),
      );
    }
    if (k.chosen.isEmpty) {
      return MainButton(
        'Lay a simple dinner',
        onPressed: () => k.setMenu(const ['dal', 'aloo_gobi', 'raita', 'rice', 'phulka']),
      );
    }
    return MainButton(
      'See the plan',
      onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PlanScreen())),
    );
  }
}

/// Everything Alfredo can cook, what you have the ingredients for first.
class _Shelf extends StatelessWidget {
  const _Shelf({this.wrap = false, this.inset = 20});
  final bool wrap;
  final double inset;

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final tonight = k.tonight;
    final ready = tonight.where((t) => t.$2.isEmpty).length;
    final title = k.pantry.isEmpty
        ? 'Ten dishes to choose from'
        : ready == 0
        ? 'Closest to what you have'
        : 'You can make ${ready == 1 ? 'this' : 'these $ready'} tonight';
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final items = [for (final (d, missing) in tonight) _ShelfDish(d, missing, showStock: k.pantry.isNotEmpty)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: wrap ? 0 : inset),
          child: Text(title, style: anek(17.5, weight: 720, width: 96, height: 1.2)),
        ),
        const SizedBox(height: 8),
        if (wrap)
          LayoutBuilder(
            builder: (context, box) {
              // Five to a row when they fit: ten dishes, two rows.
              final gap = ((box.maxWidth - 5 * 94) / 4).clamp(4.0, 26.0);
              return Wrap(spacing: gap, runSpacing: 16, children: items);
            },
          )
        else
          SizedBox(
            height: 74 + 8 + 42 * scale,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: inset == 0 ? 0 : 14),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 2),
              itemBuilder: (_, i) => items[i],
            ),
          ),
      ],
    );
  }
}

class _ShelfDish extends StatelessWidget {
  const _ShelfDish(this.dish, this.missing, {required this.showStock});

  final Dish dish;
  final List<Missing> missing;
  final bool showStock;

  static const _bowl = 74.0;

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final on = k.has(dish.id);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final stock = !showStock
        ? null
        : missing.isEmpty
        ? 'In the house'
        : '${missing.length} to buy';
    final bowl = SizedBox.square(
      dimension: _bowl,
      child: CustomPaint(painter: on ? const _Gap() : BowlPainter(dish.id, ratio)),
    );
    return Draggable<String>(
      data: dish.id,
      // Sideways scrolls the shelf, up picks the dish up.
      affinity: Axis.vertical,
      maxSimultaneousDrags: on ? 0 : 1,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      onDragStarted: HapticFeedback.selectionClick,
      feedback: FractionalTranslation(
        translation: const Offset(-.5, -.5),
        child: SizedBox.square(
          dimension: 96,
          child: CustomPaint(painter: BowlPainter(dish.id, ratio, lift: 1)),
        ),
      ),
      childWhenDragging: _column(context, const SizedBox.square(dimension: _bowl, child: CustomPaint(painter: _Gap())), stock, true),
      child: Press(
        onPressed: () => on ? _takeOff(context, dish.id) : _add(context, dish.id),
        label: '${dish.name}. ${on ? 'On the thali, tap to take it off' : 'Tap to put it on the thali'}${stock == null ? '' : '. $stock'}',
        excludeChild: true,
        selected: on,
        radius: 16,
        give: .94,
        child: _column(context, bowl, stock, on),
      ),
    );
  }

  Widget _column(BuildContext context, Widget bowl, String? stock, bool on) => SizedBox(
    width: 94,
    child: Column(
      children: [
        bowl,
        const SizedBox(height: 4),
        Text(
          dish.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: anek(15.5, weight: 640, width: 86, height: 1.2, color: on ? Tone.wet : Tone.tamarind),
        ),
        if (stock != null)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (missing.isEmpty) ...[
                const GlyphIcon(Glyph.check, size: 13, color: Tone.leaf, weight: 3.2),
                const SizedBox(width: 3),
              ],
              Flexible(
                child: Text(
                  stock,
                  maxLines: 1,
                  style: anek(13.5, weight: 560, width: 88, height: 1.2, color: missing.isEmpty ? Tone.leaf : Tone.wet),
                ),
              ),
            ],
          )
        else
          Text(dish.hindi, maxLines: 1, style: devanagari(13)),
      ],
    ),
  );
}

/// One dish in its bowl, on its own.
class BowlPainter extends CustomPainter {
  const BowlPainter(this.dish, this.ratio, {this.lift = 0, this.level = 1, this.garnish = 1});
  final String dish;
  final double ratio;
  final double lift;
  final double level;
  final double garnish;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    canvas.translate(size.width / 2, size.height / 2);
    if (lift == 0) {
      canvas.drawCircle(
        Offset(r * .05, r * .12),
        r * .86,
        Paint()
          ..color = const Color(0x5525343C)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .10),
      );
    }
    paintServing(canvas, Serving(dish, lift: lift, level: level, garnish: garnish), r * .95, Offset.zero, ratio);
  }

  @override
  bool shouldRepaint(BowlPainter old) =>
      old.dish != dish || old.lift != lift || old.level != level || old.garnish != garnish;
}

/// The mark a bowl leaves on the shelf when it is on the thali.
class _Gap extends CustomPainter {
  const _Gap();

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    canvas.drawCircle(c, r * .84, Paint()..color = Tone.pressed.withValues(alpha: .75));
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * .84),
      math.pi * .95,
      math.pi * .9,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x40303F47),
    );
    canvas.save();
    canvas.translate(c.dx - 13, c.dy - 13);
    canvas.drawPath(
      Path()
        ..moveTo(5, 14)
        ..lineTo(10.5, 19.5)
        ..lineTo(21, 8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 3
        ..color = Tone.leaf,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Gap old) => false;
}

/// A closer look at one dish.
void showDish(BuildContext context, String id) => showSheet<void>(
  context,
  (context) => Builder(
    builder: (context) {
      final k = context.watch<Kitchen>();
      final d = dishByIdOf(k, id);
      final alone = k.menuFor([id]);
      final missing = {for (final m in k.missingFor([id])) m.ingredient.id: m};
      final on = k.has(id);
      final hands = alone.steps.where((s) => s.hands).fold(0, (a, s) => a + s.seconds);
      final passive = alone.steps.where((s) => !s.hands).fold(0, (a, s) => a + s.seconds);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox.square(dimension: 104, child: CustomPaint(painter: BowlPainter(id, MediaQuery.devicePixelRatioOf(context)))),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.name, style: anek(32, weight: 740, width: 92, height: 1.05)),
                    Text(d.hindi, style: devanagari(19, color: Tone.tamarind)),
                    const SizedBox(height: 3),
                    Text(d.served, style: anek(16.5, color: Tone.wet)),
                  ],
                ),
              ),
            ],
          ),
          if (d.ahead != null) ...[const SizedBox(height: 14), Note(d.ahead!)],
          const SizedBox(height: 16),
          Text(
            'Your hands for ${minutes(hands)}${passive > 0 ? ', then it cooks or rests by itself for ${minutes(passive)}' : ''}.',
            style: anek(17),
          ),
          const SizedBox(height: 18),
          Text('For ${count(k.people, 'person', 'people')}', style: anek(20, weight: 700, width: 96)),
          const SizedBox(height: 4),
          for (final e in alone.totals.entries)
            _NeedRow(
              name: alone.ingredients[e.key]!.name,
              amount: formatAmount(e.value, alone.ingredients[e.key]!.unit),
              missing: missing.containsKey(e.key),
              known: k.pantry.isNotEmpty,
            ),
          const SizedBox(height: 20),
          if (on)
            QuietButton(
              'Take it off the thali',
              onPressed: () {
                Navigator.pop(context);
                k.toggle(id);
              },
            )
          else
            MainButton(
              'Put it on the thali',
              onPressed: () {
                Navigator.pop(context);
                _add(context, id);
              },
            ),
        ],
      );
    },
  ),
);

Dish dishByIdOf(Kitchen k, String id) => k.menuFor([id]).dishes.first;

class _NeedRow extends StatelessWidget {
  const _NeedRow({required this.name, required this.amount, required this.missing, required this.known});
  final String name;
  final String amount;
  final bool missing;
  final bool known;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Tone.steel, width: 1.5))),
      child: Row(
        children: [
          Expanded(child: Text(name, style: anek(17, weight: 540))),
          if (known && missing) Text('to buy  ', style: anek(15, weight: 620, color: Tone.chilli)),
          Text(amount, style: anek(17, weight: 620, color: known && missing ? Tone.chilli : Tone.tamarind)),
        ],
      ),
    ),
  );
}

/// Something worth knowing before you start.
class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.color = Tone.chilli, this.fill = Tone.steel});
  final String text;
  final Color color;
  final Color fill;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
    decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(12)),
    child: Text(text, style: anek(16.5, weight: 560, color: color)),
  );
}
