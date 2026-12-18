import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../engine/planner.dart';
import '../../services/voice.dart';
import '../../state/cooking.dart';
import '../../state/kitchen.dart';
import '../thali/thali_painter.dart';
import '../thali/thali_view.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/fit_text.dart';
import '../widgets/icons.dart';
import '../widgets/stove.dart';
import '../words.dart';
import 'ask_screen.dart';

/// One minute passes each second.
const practiceSpeed = 60;

void startCooking(BuildContext context, {bool practice = false}) {
  final k = context.read<Kitchen>();
  final cooking = Cooking.start(
    k,
    speaker: context.read<Speaker>(),
    listener: context.read<Microphone>(),
    speed: practice ? practiceSpeed : 1,
  );
  _open(context, cooking);
}

void resumeCooking(BuildContext context) {
  final k = context.read<Kitchen>();
  final cooking = Cooking.resume(k, speaker: context.read<Speaker>(), listener: context.read<Microphone>());
  if (cooking == null) {
    tell(context, 'That meal could not be picked up again. Start it fresh from the plan.');
    k.saveSession(null);
    return;
  }
  _open(context, cooking);
}

void _open(BuildContext context, Cooking cooking) {
  final quiet = calm(context);
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: Duration(milliseconds: quiet ? 0 : 420),
      reverseTransitionDuration: Duration(milliseconds: quiet ? 0 : 260),
      pageBuilder: (_, _, _) => ChangeNotifierProvider(create: (_) => cooking, child: const CookScreen()),
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: CurveTween(curve: Curves.easeOut).animate(a),
        child: child,
      ),
    ),
  );
}

class CookScreen extends StatefulWidget {
  const CookScreen({super.key});

  @override
  State<CookScreen> createState() => _CookScreenState();
}

class _CookScreenState extends State<CookScreen> {
  final _keys = FocusNode();

  @override
  void dispose() {
    _keys.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    final c = context.read<Cooking>();
    if (c.practice || c.session.finished) {
      Navigator.of(context).pop();
      return;
    }
    final stop = await showSheet<bool>(
      context,
      (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Leave the stove?', style: anek(30, weight: 740, width: 96, height: 1.1)),
          const SizedBox(height: 8),
          Text('The timers keep running. You can come back from the thali.', style: anek(18)),
          const SizedBox(height: 18),
          MainButton('Leave and keep the timers', onPressed: () => Navigator.pop(context, false)),
          const SizedBox(height: 8),
          QuietButton('Stop cooking this meal', color: Tone.chilli, onPressed: () => Navigator.pop(context, true)),
        ],
      ),
    );
    if (stop == null || !mounted) return;
    if (stop) c.abandon();
    Navigator.of(context).pop();
    // The thali screen shows "Back to the stove" from what was saved.
    c.refreshKitchen();
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final c = context.read<Cooking>();
    if (c.session.finished) return KeyEventResult.ignored;
    switch (e.logicalKey) {
      case LogicalKeyboardKey.arrowRight:
        c.next();
      case LogicalKeyboardKey.arrowLeft:
        c.undo();
      case LogicalKeyboardKey.keyR:
        c.repeat();
      case LogicalKeyboardKey.keyP:
        c.session.paused ? c.resumeCooking() : c.pause();
      case LogicalKeyboardKey.keyM:
        c.needMore();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final finished = context.select<Cooking, bool>((c) => c.session.finished);
    return PopScope(
      canPop: finished,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Focus(
        focusNode: _keys,
        autofocus: true,
        onKeyEvent: _key,
        child: Scaffold(
          backgroundColor: Tone.steel,
          body: finished ? const _Finish() : SafeArea(child: _Stage(onLeave: _leave)),
        ),
      ),
    );
  }
}

class _Stage extends StatelessWidget {
  const _Stage({required this.onLeave});
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<Cooking>();
    final size = MediaQuery.sizeOf(context);
    final across = size.width > size.height && size.width >= 620;
    final low = across && size.height < 600;
    final hands = c.session.hands;
    final main = hands == null ? _Free(across: across) : _Step(slot: hands, across: across);
    return Column(
      children: [
        _TopBar(onLeave: onLeave, low: low),
        if (c.practice && !low) const _PracticeLabel(),
        Expanded(
          child: _Swipe(stepKey: hands?.step.key ?? 'free', child: main),
        ),
        _Notice(),
        if (across)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Expanded(flex: 5, child: _Stove()),
                const SizedBox(width: 16),
                Expanded(flex: 6, child: Column(children: const [_Tools(), SizedBox(height: 8), _Next()])),
              ],
            ),
          )
        else
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 2, 16, 12),
            child: Column(children: [_Stove(), SizedBox(height: 10), _Tools(), SizedBox(height: 8), _Next()]),
          ),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onLeave, required this.low});
  final VoidCallback onLeave;

  /// A phone on its side has no height for a separate practice label.
  final bool low;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<Cooking>();
    final late_ = c.session.plan.serveAt - c.session.promised;
    final moved = late_ >= 60;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: Row(
        children: [
          IconPress(Glyph.close, label: 'Leave the stove', onPressed: onLeave),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dinner at ${clock(context, c.clockAt(c.session.plan.serveAt))}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: anek(20, weight: 700, width: 98, height: 1.15, tabular: true),
                ),
                if (low && c.practice)
                  Text(
                    'Practice run. A minute passes every second.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: anek(15.5, weight: 600, height: 1.15, color: Tone.wet),
                  )
                else if (moved)
                  Text(
                    '${minutes(late_)} later than planned',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: anek(14.5, weight: 600, height: 1.15, color: Tone.chilli),
                  ),
              ],
            ),
          ),
          if (c.session.canUndo) IconPress(Glyph.undo, label: 'Undo the last done', onPressed: c.undo),
          IconPress(
            c.speaks ? Glyph.speaker : Glyph.mute,
            label: c.speaks ? 'Alfredo reads steps aloud. Turn off' : 'Alfredo is silent. Turn the voice on',
            onPressed: c.toggleVoice,
          ),
          IconPress(
            Glyph.ask,
            label: 'Ask Alfredo',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AskScreen(cooking: c))),
          ),
        ],
      ),
    );
  }
}

class _PracticeLabel extends StatelessWidget {
  const _PracticeLabel();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(16, 2, 16, 4),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
    decoration: BoxDecoration(color: Tone.tamarind, borderRadius: BorderRadius.circular(10)),
    child: Text(
      'Practice run. A minute passes every second.',
      textAlign: TextAlign.center,
      style: anek(15.5, weight: 560, height: 1.2, color: Tone.bright),
    ),
  );
}

/// Follows the finger. Left is done, right says it again.
class _Swipe extends StatefulWidget {
  const _Swipe({required this.stepKey, required this.child});
  final String stepKey;
  final Widget child;

  @override
  State<_Swipe> createState() => _SwipeState();
}

class _SwipeState extends State<_Swipe> with SingleTickerProviderStateMixin {
  late final _x = AnimationController.unbounded(vsync: this);
  double _width = 400;
  bool _leaving = false;

  static const _spring = SpringDescription(mass: 1, stiffness: 320, damping: 34);

  @override
  void didUpdateWidget(_Swipe old) {
    super.didUpdateWidget(old);
    if (old.stepKey != widget.stepKey && !calm(context)) {
      // The new step comes in from where the next one waits.
      _leaving = false;
      _x.value = _width * (_x.value < -_width * .4 ? .55 : .16);
      _x.animateWith(SpringSimulation(_spring, _x.value, 0, 0));
    }
  }

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  Future<void> _end(DragEndDetails d) async {
    final c = context.read<Cooking>();
    final v = d.velocity.pixelsPerSecond.dx;
    final goal = _x.value + v * .12;
    if (goal < -_width * .30 && (c.session.hands != null || c.session.canStartNext)) {
      HapticFeedback.mediumImpact();
      if (!calm(context)) {
        _leaving = true;
        await _x
            .animateTo(-_width * 1.05, duration: const Duration(milliseconds: 150), curve: Curves.easeIn)
            .orCancel
            .catchError((_) {});
        if (!mounted) return;
      }
      c.next();
      if (_leaving) {
        _leaving = false;
        _x.animateWith(SpringSimulation(_spring, _width * .5, 0, 0));
      } else {
        _x.value = 0;
      }
      return;
    }
    if (goal > _width * .30) {
      HapticFeedback.selectionClick();
      c.repeat();
    }
    if (calm(context)) {
      _x.value = 0;
    } else {
      _x.animateWith(SpringSimulation(_spring, _x.value, 0, v));
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _width = box.maxWidth;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onHorizontalDragStart: (_) => _x.stop(),
        onHorizontalDragUpdate: (d) => _x.value += d.delta.dx * (_x.value > 0 ? .55 : 1),
        onHorizontalDragEnd: _end,
        child: ClipRect(
          clipper: const _Sides(),
          child: AnimatedBuilder(
            animation: _x,
            builder: (context, child) {
              final f = (_x.value / _width).clamp(-1.0, 1.0);
              return Stack(
                fit: StackFit.expand,
                children: [
                  if (f.abs() > .04) _Hint(f),
                  Transform.translate(
                    offset: Offset(_x.value, 0),
                    child: Opacity(opacity: (1 - f.abs() * .85).clamp(0, 1), child: child),
                  ),
                ],
              );
            },
            child: widget.child,
          ),
        ),
      );
    },
  );
}

class _Hint extends StatelessWidget {
  const _Hint(this.f);
  final double f;

  @override
  Widget build(BuildContext context) {
    final next = f < 0;
    return Align(
      alignment: next ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26),
        child: Opacity(
          opacity: ((f.abs() - .04) * 5).clamp(0, 1),
          child: Text(next ? 'Done' : 'Again', style: anek(38, weight: 760, width: 110, color: next ? Tone.leaf : Tone.wet)),
        ),
      ),
    );
  }
}

/// Your hands are needed.
class _Step extends StatelessWidget {
  const _Step({required this.slot, required this.across});
  final Slot slot;
  final bool across;

  @override
  Widget build(BuildContext context) {
    final c = context.read<Cooking>();
    final menu = c.session.menu;
    final def = menu.def(slot.step);
    final total = math.max(1, slot.end - slot.start);
    final left = slot.end - c.session.now;
    final over = c.session.over;
    final running = over > 0;
    final roomy = across && MediaQuery.sizeOf(context).height >= 600;

    final ring = HeatRing(
      burning: !c.session.paused,
      left: () => running ? 0 : (slot.end - c.seconds) / total,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            countdown(running ? over : math.max(0, left)),
            style: anek(
              roomy ? 112 : 64,
              weight: 780,
              width: 96,
              height: .95,
              spacing: -1.5,
              tabular: true,
              color: running ? Tone.chilli : Tone.tamarind,
            ),
          ),
          Text(
            c.session.paused
                ? 'paused'
                : running
                ? 'over'
                : 'left',
            style: anek(roomy ? 30 : 22, weight: 600, height: 1.1, color: running ? Tone.chilli : Tone.wet),
          ),
        ],
      ),
    );
    final detail = Text(menu.instruction(slot.step), style: anek(roomy ? 25 : across ? 18.5 : 21, weight: 500, width: 94, height: 1.3));
    final dish = Text(menu.dish(slot.step.dish).name, style: anek(roomy ? 24 : 19, weight: 640, height: 1.2, color: Tone.wet));

    if (across) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
        child: Row(
          children: [
            Expanded(flex: 5, child: Center(child: ring)),
            const SizedBox(width: 20),
            Expanded(
              flex: 6,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  dish,
                  SizedBox(height: roomy ? 10 : 2),
                  if (roomy)
                    Flexible(flex: 3, child: FitText(def.title, max: 96, hug: true))
                  else
                    // One line, so the instruction gets the rest of the height.
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 54),
                      child: FitText(def.title, max: 54, hug: true),
                    ),
                  SizedBox(height: roomy ? 22 : 4),
                  Flexible(flex: 2, child: SingleChildScrollView(child: detail)),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
      child: LayoutBuilder(
        builder: (context, box) {
          final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              dish,
              SizedBox(height: math.min(168.0, box.maxHeight * .32), child: FitText(def.title, max: 86)),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight * (scale > 1.2 ? .36 : .30)),
                child: SingleChildScrollView(child: detail),
              ),
              const SizedBox(height: 4),
              Expanded(child: Center(child: ring)),
            ],
          );
        },
      ),
    );
  }
}

/// Nothing for your hands: the plate takes the stage.
class _Free extends StatelessWidget {
  const _Free({required this.across});
  final bool across;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<Cooking>();
    final s = c.session;
    final next = s.next;
    final wait = next == null ? s.plan.serveAt - s.now : next.start - s.now;
    final thali = ThaliView(
      servings: [for (final d in s.menu.dishes) cookingServing(c, d.id)],
      describe: (id) => '${s.menu.dish(id).name}, ${s.isReady(id) ? 'ready' : '${(s.progress(id) * 100).round()} percent done'}',
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          s.paused
              ? 'Paused'
              : next == null
              ? 'Almost there'
              : 'Hands free',
          style: anek(across ? 46 : 42, weight: 780, width: 112, height: 1),
        ),
        const SizedBox(height: 4),
        Text(
          s.paused
              ? 'Pans on the heat keep cooking.'
              : next == null
              ? 'The last pan finishes by itself in ${shortTime(wait)}.'
              : 'In ${shortTime(math.max(0, wait))}: ${s.menu.def(next.step).title.toLowerCase()}.',
          style: anek(21, weight: 520, height: 1.25),
        ),
      ],
    );
    if (across) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
        child: Row(
          children: [
            Expanded(flex: 5, child: Center(child: thali)),
            const SizedBox(width: 20),
            Expanded(flex: 6, child: words),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          words,
          const SizedBox(height: 12),
          Expanded(child: Center(child: thali)),
        ],
      ),
    );
  }
}

/// How full, how hot and how finished a dish looks right now.
Serving cookingServing(Cooking c, String dish) {
  final p = c.session.progress(dish);
  final ready = c.session.isReady(dish);
  return Serving(dish, level: ready ? 1 : p * .92, garnish: ready ? 1 : 0, heat: c.session.heat(dish));
}

/// A strip of what the burners are doing while your hands do something else.
class _Stove extends StatelessWidget {
  const _Stove();

  @override
  Widget build(BuildContext context) {
    final c = context.watch<Cooking>();
    final s = c.session;
    final on = s.onBurners;
    final resting = [
      for (final a in s.alone)
        if (!a.step.burner) a,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (resting.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Text(
              [for (final r in resting.take(2)) '${s.menu.def(r.step).title}, ${shortTime(r.end - s.now)}'].join('. '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: anek(15.5, weight: 540, height: 1.2, color: Tone.wet),
            ),
          ),
        if (on.any((s) => s != null))
          Row(
            children: [
              for (final (i, slot) in on.indexed)
                Expanded(
                  child: _Burner(index: i, slot: slot, cooking: c),
                ),
            ],
          ),
      ],
    );
  }
}

class _Burner extends StatelessWidget {
  const _Burner({required this.index, required this.slot, required this.cooking});
  final int index;
  final Slot? slot;
  final Cooking cooking;

  @override
  Widget build(BuildContext context) {
    final s = slot;
    final session = cooking.session;
    final name = s == null ? 'Free' : session.menu.dish(s.step.dish).name;
    final mine = s != null && s.step.hands;
    final left = s == null ? 0.0 : ((s.end - cooking.seconds) / math.max(1, s.end - s.start)).clamp(0.0, 1.0);
    final time = s == null
        ? ''
        : mine
        ? 'in your hands'
        : shortTime(math.max(0, s.end - session.now));
    return Semantics(
      label: 'Burner ${index + 1}: $name${time.isEmpty ? '' : ', $time'}',
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox.square(
            dimension: 62,
            child: CustomPaint(
              painter: _PanPainter(
                dish: s?.step.dish,
                left: s == null ? 0 : left,
                level: s == null ? 0 : math.max(.35, session.progress(s.step.dish)),
                time: calm(context) ? 1 : cooking.seconds / cooking.speed,
                ratio: MediaQuery.devicePixelRatioOf(context),
              ),
            ),
          ),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: anek(14.5, weight: 640, width: 86, height: 1.2, color: s == null ? Tone.wet : Tone.tamarind),
          ),
          if (time.isNotEmpty)
            Text(
              time,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: anek(14, weight: 540, width: 84, height: 1.15, color: Tone.wet, tabular: true),
            ),
        ],
      ),
    );
  }
}

class _PanPainter extends CustomPainter {
  const _PanPainter({required this.dish, required this.left, required this.level, required this.time, required this.ratio});
  final String? dish;
  final double left;
  final double level;
  final double time;
  final double ratio;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    paintBurner(canvas, c, r, left: left, time: time, ports: 28, flame: .24,
      stand: dish == null);
    if (dish == null) return;
    canvas.translate(c.dx, c.dy);
    paintServing(canvas, Serving(dish!, level: level, garnish: 0), r * .63, Offset.zero, ratio);
  }

  @override
  bool shouldRepaint(_PanPainter old) => old.dish != dish || old.left != left || old.level != level || old.time != time;
}

class _Notice extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.watch<Cooking>();
    final text =
        c.notice ?? (c.listening ? (c.heard.isEmpty ? 'Listening. Say next, repeat, how long, or pause.' : c.heard) : null);
    return AnimatedSwitcher(
      duration: Duration(milliseconds: calm(context) ? 0 : 180),
      child: text == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              key: ValueKey(c.notice ?? 'mic'),
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Semantics(
                liveRegion: true,
                child: Text(text, textAlign: TextAlign.center, style: anek(17, weight: 640, height: 1.25)),
              ),
            ),
    );
  }
}

class _Tools extends StatelessWidget {
  const _Tools();

  @override
  Widget build(BuildContext context) {
    final c = context.watch<Cooking>();
    final paused = c.session.paused;
    return Row(
      children: [
        _Tool(Glyph.repeat, 'Repeat', c.repeat),
        _Tool(Glyph.plus, '5 more min', c.needMore),
        _Tool(paused ? Glyph.play : Glyph.pause, paused ? 'Carry on' : 'Pause', paused ? c.resumeCooking : c.pause),
        _Tool(Glyph.mic, c.listening ? 'Listening' : 'Listen', c.toggleMic, on: c.listening),
      ],
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool(this.glyph, this.text, this.onPressed, {this.on = false});
  final Glyph glyph;
  final String text;
  final VoidCallback onPressed;
  final bool on;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Press(
        onPressed: onPressed,
        radius: 13,
        selected: on ? true : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          decoration: BoxDecoration(color: on ? Tone.leaf : Tone.bright, borderRadius: BorderRadius.circular(13)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlyphIcon(glyph, size: 24, color: on ? Tone.bright : Tone.tamarind),
              Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                style: anek(14.5, weight: 580, width: 88, height: 1.2, color: on ? Tone.bright : Tone.tamarind),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Next extends StatelessWidget {
  const _Next();

  @override
  Widget build(BuildContext context) {
    final c = context.watch<Cooking>();
    final s = c.session;
    if (s.paused) return MainButton('Carry on', height: 72, size: 27, onPressed: c.resumeCooking);
    if (s.hands != null) return MainButton('Done', height: 72, size: 27, onPressed: c.next);
    return MainButton(
      s.canStartNext ? 'Start it early' : 'Wait for the pans',
      height: 72,
      size: s.canStartNext ? 25 : 22,
      onPressed: s.canStartNext ? c.next : null,
    );
  }
}

/// Everything is hot. The room turns turmeric and the plate steams.
class _Finish extends StatefulWidget {
  const _Finish();

  @override
  State<_Finish> createState() => _FinishState();
}

class _FinishState extends State<_Finish> with SingleTickerProviderStateMixin {
  late final _flood = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  bool _started = false;
  bool _hot = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    HapticFeedback.heavyImpact();
    calm(context) ? _flood.value = 1 : _flood.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _hot = true);
    });
  }

  @override
  void dispose() {
    _flood.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.read<Cooking>();
    final k = context.read<Kitchen>();
    final s = c.session;
    final size = MediaQuery.sizeOf(context);
    final across = size.width > size.height && size.width >= 620;
    final low = across && size.height < 600;
    final spread = s.actualSpread;
    final hot = s.menu.dishes.where((d) => !d.cold).length;
    final late_ = s.finishedAt - s.promised;

    final plate = ThaliView(
      warm: .6,
      servings: [for (final d in s.menu.dishes) Serving(d.id, garnish: _hot ? 1 : 0, heat: d.cold || !_hot ? 0 : 1)],
    );
    final facts = [
      if (hot > 1) '$hot hot dishes, ready within ${minutes(math.max(60, spread))} of each other.',
      if (late_ >= 90)
        '${minutes(late_)} later than the first plan.'
      else
        'On time, after ${minutes(s.finishedAt)} at the stove.',
    ].join(' ');
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('खाना तैयार है', style: devanagari(low ? 22 : across ? 30 : 25, weight: 600, color: Tone.tamarind)),
        Text('Serve now', style: anek(low ? 52 : across ? 88 : 66, weight: 800, width: 112, height: .92, spacing: -1.5)),
        const SizedBox(height: 10),
        Text(facts, style: anek(low ? 17.5 : 19, weight: 540, height: 1.3)),
        if (c.practice) ...[
          const SizedBox(height: 6),
          Text('This was a practice run, nothing was really cooked.', style: anek(17, weight: 540, height: 1.3)),
        ],
      ],
    );
    void leave() => Navigator.of(context).pop();
    final actions = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!c.practice && k.pantry.isNotEmpty)
          _Dark('Take it out of the pantry', () {
            k.useUp(s.menu);
            tell(context, 'The pantry is up to date');
            leave();
          })
        else
          _Dark(c.practice ? 'Back to the plan' : 'Back to the thali', leave),
        if (!c.practice && k.pantry.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Press(
              onPressed: leave,
              child: SizedBox(
                height: 48,
                child: Center(child: Text('Leave the pantry as it is', style: anek(17, weight: 620))),
              ),
            ),
          ),
      ],
    );

    return AnimatedBuilder(
      animation: _flood,
      builder: (context, child) =>
          CustomPaint(painter: _Flood(Curves.easeInOutCubic.transform(_flood.value), across), child: child),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: across
              ? Row(
                  children: [
                    Expanded(flex: 6, child: Center(child: plate)),
                    const SizedBox(width: 36),
                    Expanded(
                      flex: 5,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          // The words scroll if they must. The way out never does.
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Flexible(child: SingleChildScrollView(child: words)),
                              SizedBox(height: low ? 14 : 24),
                              actions,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Flexible(child: SingleChildScrollView(child: words)),
                    const SizedBox(height: 12),
                    Expanded(flex: 2, child: Center(child: plate)),
                    const SizedBox(height: 12),
                    actions,
                  ],
                ),
        ),
      ),
    );
  }
}

class _Dark extends StatelessWidget {
  const _Dark(this.text, this.onPressed);
  final String text;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Press(
    onPressed: onPressed,
    radius: 16,
    give: .985,
    child: Container(
      constraints: const BoxConstraints(minHeight: 60),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(color: Tone.tamarind, borderRadius: BorderRadius.circular(16)),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: anek(21, weight: 700, width: 106, height: 1.1, color: Tone.bright),
      ),
    ),
  );
}

class _Flood extends CustomPainter {
  const _Flood(this.t, this.across);
  final double t;
  final bool across;

  @override
  void paint(Canvas canvas, Size size) {
    final c = across ? Offset(size.width * .29, size.height * .5) : Offset(size.width / 2, size.height * .58);
    final reach = Offset(math.max(c.dx, size.width - c.dx), math.max(c.dy, size.height - c.dy)).distance;
    canvas.drawRect(Offset.zero & size, Paint()..color = Tone.steel);
    canvas.drawCircle(c, reach * t * 1.02, Paint()..color = const Color(0xFFF3B21C));
  }

  @override
  bool shouldRepaint(_Flood old) => old.t != t || old.across != across;
}

/// Cuts a swiped step off at the sides, and leaves the plate's shadow alone.
class _Sides extends CustomClipper<Rect> {
  const _Sides();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, -80, size.width, size.height + 80);

  @override
  bool shouldReclip(_Sides old) => false;
}
