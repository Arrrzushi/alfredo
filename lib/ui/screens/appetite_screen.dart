import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../engine/dish.dart';
import '../../engine/suggest.dart';
import '../../services/assistant.dart' show Assistant;
import '../../state/kitchen.dart';
import '../../state/recipes.dart';
import '../table/cloth.dart';
import '../table/dish_picture.dart';
import '../table/table_painter.dart';
import '../table/table_view.dart';
import '../theme/tokens.dart';
import '../widgets/choices.dart';
import '../widgets/controls.dart';
import '../widgets/hear.dart';
import '../widgets/icons.dart';
import '../words.dart';
import 'dish_sheet.dart';
import 'settings_sheet.dart';
import 'table_screen.dart' show sideBySide;

/// Asks what everybody feels like. The plate on top answers as you go. Returns
/// a dish when one was written just now.
Future<Dish?> askAppetite(BuildContext context) =>
    Navigator.of(context).push<Dish>(MaterialPageRoute<Dish>(fullscreenDialog: true, builder: (_) => const AppetiteScreen()));

class AppetiteScreen extends StatefulWidget {
  const AppetiteScreen({super.key});

  @override
  State<AppetiteScreen> createState() => _AppetiteScreenState();
}

class _AppetiteScreenState extends State<AppetiteScreen> {
  late Taste _t = context.read<Kitchen>().taste;
  late final _wish = TextEditingController(text: _t.wish);
  late List<Meal> _found = _look();
  bool _listening = false;
  late bool _allergies = _t.avoid.isNotEmpty;
  double _pull = 0;

  @override
  void dispose() {
    _wish.dispose();
    super.dispose();
  }

  List<Meal> _look() {
    final k = context.read<Kitchen>();
    final now = k.now;
    return k.suggester.meals(
      _t,
      stock: k.stock,
      people: k.people,
      burners: k.burners,
      hour: now.hour,
      day: DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay,
    );
  }

  void _set(Taste t) => setState(() {
    _t = t;
    _found = _look();
  });

  Set<T> _flip<T>(Set<T> all, T one) => all.contains(one) ? ({...all}..remove(one)) : {...all, one};

  void _hunger(int by) {
    final to = (_t.hunger.index + by).clamp(0, Hunger.values.length - 1);
    if (to == _t.hunger.index) return;
    HapticFeedback.selectionClick();
    _set(_t.copyWith(hunger: Hunger.values[to]));
  }

  void _show() {
    context.read<Kitchen>().taste = _t;
    Navigator.pop(context);
  }

  Future<void> _write() async {
    FocusScope.of(context).unfocus();
    final k = context.read<Kitchen>();
    final recipes = context.read<Recipes>();
    final dish = await recipes.write(_t.wish, taste: _t);
    if (dish == null || !mounted) return;
    // The wish has come true, so it does not narrow the next evening.
    k.taste = _t.copyWith(wish: '');
    Navigator.pop(context, dish);
  }

  bool get _named {
    if (_t.wish.trim().isEmpty || _found.isEmpty) return true;
    final k = context.read<Kitchen>();
    final words = [for (final w in _t.wish.toLowerCase().split(RegExp('[^a-z]+'))) if (w.length > 2) w];
    return k.suggester.matches(_found.first.main, words) > 0;
  }

  @override
  Widget build(BuildContext context) {
    final recipes = context.watch<Recipes>();
    final wide = sideBySide(context);
    final low = MediaQuery.sizeOf(context).height < 600;
    final top = _Head(busy: recipes.busy);
    final plate = _Preview(
      meal: _found.firstOrNull,
      hunger: _t.hunger,
      writing: recipes.busy,
      wish: _t.wish.trim(),
      onPull: (d) {
        _pull += d;
        if (_pull.abs() > 46) {
          _hunger(_pull > 0 ? 1 : -1);
          _pull = 0;
        }
      },
    );
    final hunger = Slots<Hunger>(
      label: 'How hungry are you?',
      options: [for (final h in Hunger.values) (h, h.title)],
      value: _t.hunger,
      onChanged: (h) => _set(_t.copyWith(hunger: h)),
      height: 52,
    );
    final end = _End(
      taste: _t,
      found: _found.length,
      named: _named,
      onShow: _show,
      onWrite: _write,
      onClear: () {
        _wish.clear();
        _set(Taste(diet: _t.diet, avoid: _t.avoid));
      },
    );
    final form = IgnorePointer(
      ignoring: recipes.busy,
      child: AnimatedOpacity(
        opacity: recipes.busy ? .35 : 1,
        duration: const Duration(milliseconds: 200),
        child: _form(),
      ),
    );

    return Scaffold(
      backgroundColor: Tone.steel,
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: low ? 9 : 11,
                  child: _OnCloth(
                    cuisine: _found.firstOrNull?.main.cuisine ?? Cuisine.european,
                    child: Padding(
                      padding: EdgeInsets.all(low ? 12 : 32),
                      child: Column(
                        children: [
                          Expanded(child: Center(child: plate)),
                          SizedBox(height: low ? 8 : 20),
                          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: hunger),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 10,
                  child: SafeArea(
                    left: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(padding: EdgeInsets.fromLTRB(low ? 18 : 40, low ? 4 : 22, 14, 0), child: top),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(low ? 18 : 40, low ? 4 : 10, low ? 18 : 44, 20),
                            child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 620), child: form)),
                          ),
                        ),
                        Padding(padding: EdgeInsets.fromLTRB(low ? 18 : 40, 8, low ? 18 : 44, low ? 8 : 24), child: end),
                      ],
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
                      SliverToBoxAdapter(
                        child: _OnCloth(
                          cuisine: _found.firstOrNull?.main.cuisine ?? Cuisine.european,
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 8, 16, 14),
                            child: Column(
                              children: [
                                DecoratedBox(
                                  decoration: BoxDecoration(color: Tone.steel, borderRadius: BorderRadius.circular(26)),
                                  child: Padding(padding: const EdgeInsets.only(left: 18), child: top),
                                ),
                                const SizedBox(height: 10),
                                SizedBox(height: math.min(268, MediaQuery.sizeOf(context).height * .32), child: plate),
                                const SizedBox(height: 12),
                                hunger,
                              ],
                            ),
                          ),
                        ),
                      ),
                      SliverPadding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 24), sliver: SliverToBoxAdapter(child: form)),
                    ],
                  ),
                ),
                DecoratedBox(
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: Tone.line, width: 1.5))),
                  child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 12), child: end)),
                ),
              ],
            ),
    );
  }

  Widget _form() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextBar(
        controller: _wish,
        hint: _listening ? 'Listening' : 'Ramen, or eggs and spinach',
        action: TextInputAction.search,
        onChanged: (w) => _set(_t.copyWith(wish: w)),
        onSubmitted: (_) => FocusScope.of(context).unfocus(),
        trailing: HearButton(
          label: 'Say it',
          onListening: (on) => setState(() => _listening = on),
          onWords: (w) {
            _wish.text = w;
            _set(_t.copyWith(wish: w));
          },
        ),
      ),
      const _Ask('In the mood for'),
      LayoutBuilder(
        builder: (context, box) {
          final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
          final columns = scale > 1.3 ? 4 : 5;
          final side = math.min(104.0, box.maxWidth / columns);
          return Wrap(
            runSpacing: 8,
            children: [
              for (final m in Mood.values)
                _Mood(m, side: side, on: _t.moods.contains(m), onPressed: () => _set(_t.copyWith(moods: _flip(_t.moods, m)))),
            ],
          );
        },
      ),
      const _Ask('On the table within'),
      Slots<int?>(
        label: 'On the table within',
        options: const [(15, '15 min'), (30, '30 min'), (45, '45 min'), (60, '1 hour'), (null, 'Any time')],
        value: _t.minutes,
        onChanged: (m) => _set(_t.copyWith(minutes: () => m)),
      ),
      const _Ask('From'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final c in Cuisine.values)
            Choice(c.title, picture: Swatch(c, size: 34), on: _t.cuisines.contains(c), onPressed: () => _set(_t.copyWith(cuisines: _flip(_t.cuisines, c)))),
        ],
      ),
      const _Ask('Everybody eats'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final d in Diet.values) Choice(d.title, on: _t.diet == d, single: true, onPressed: () => _set(_t.copyWith(diet: d))),
          if (!_allergies) Choice('Allergies', on: false, single: true, onPressed: () => setState(() => _allergies = true)),
        ],
      ),
      if (_allergies) ...[
        const _Ask('Allergies, leave these out'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final h in const [Holds.gluten, Holds.dairy, Holds.egg, Holds.nuts, Holds.peanut, Holds.sesame, Holds.soy, Holds.fish, Holds.shellfish, Holds.pork, Holds.beef, Holds.alcohol])
              Choice(
                holdsName(h)[0].toUpperCase() + holdsName(h).substring(1),
                on: _t.avoid.contains(h),
                onPressed: () => _set(_t.copyWith(avoid: _flip(_t.avoid, h))),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text('Alfredo goes by the ingredients in the recipe. Read the packets yourself.', style: anek(15.5, height: 1.3, color: Tone.wet)),
      ],
    ],
  );
}

class _OnCloth extends StatefulWidget {
  const _OnCloth({required this.cuisine, required this.child});
  final Cuisine cuisine;
  final Widget child;

  @override
  State<_OnCloth> createState() => _OnClothState();
}

class _OnClothState extends State<_OnCloth> with SingleTickerProviderStateMixin {
  late Cuisine _from = widget.cuisine;
  late final _t = AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: 1);

  @override
  void didUpdateWidget(_OnCloth old) {
    super.didUpdateWidget(old);
    if (old.cuisine == widget.cuisine) return;
    _from = old.cuisine;
    calm(context) ? _t.value = 1 : _t.forward(from: 0);
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: AnimatedBuilder(animation: _t, builder: (_, _) => Cloth(from: _from, to: widget.cuisine, t: Curves.easeInOut.transform(_t.value)))),
      widget.child,
    ],
  );
}

class _Head extends StatelessWidget {
  const _Head({required this.busy});
  final bool busy;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text('What do you feel like?', maxLines: 1, overflow: TextOverflow.ellipsis, style: anek(sideBySide(context) && MediaQuery.sizeOf(context).height >= 600 ? 34 : 22, weight: 760, width: 94, height: 1.15)),
        ),
      ),
      IconPress(Glyph.close, label: busy ? 'Close. The recipe is still being written' : 'Close', onPressed: () => Navigator.maybePop(context)),
    ],
  );
}

class _Ask extends StatelessWidget {
  const _Ask(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 9),
    child: Semantics(header: true, child: Text(text, style: anek(18.5, weight: 720, width: 96, height: 1.2))),
  );
}

/// The first thing that fits, in the amount you asked for. Pull it sideways to
/// get more or less.
class _Preview extends StatelessWidget {
  const _Preview({required this.meal, required this.hunger, required this.writing, required this.wish, required this.onPull});
  final Meal? meal;
  final Hunger hunger;
  final bool writing;
  final String wish;
  final ValueChanged<double> onPull;

  @override
  Widget build(BuildContext context) {
    final m = writing ? null : meal;
    // Portions are drawn a little less far apart than they are, or a bite
    // would be lost on the plate and a feast would fall off it.
    final size = switch (hunger) { Hunger.nibble => .62, Hunger.peckish => .82, Hunger.hungry => 1.0, Hunger.starving => 1.08 };
    final names = m == null ? '' : listed([for (final d in m.dishes) d.name]);
    return Semantics(
      label: m == null ? (writing ? 'Writing the recipe' : 'Nothing fits yet') : 'For example $names, ${hunger.title.toLowerCase()} portions',
      increasedValue: hunger == Hunger.starving ? null : Hunger.values[hunger.index + 1].title,
      decreasedValue: hunger == Hunger.nibble ? null : Hunger.values[hunger.index - 1].title,
      value: hunger.title,
      onIncrease: hunger == Hunger.starving ? null : () => onPull(60),
      onDecrease: hunger == Hunger.nibble ? null : () => onPull(-60),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: writing ? null : (d) => onPull(d.delta.dx),
        child: AspectRatio(
          aspectRatio: 1,
          child: TableView(
            ware: m?.on ?? Ware.plate,
            slides: true,
            sweep: true,
            engraving: writing
                ? 'Writing ${wish.isEmpty ? 'a recipe' : wish}'
                : m == null
                ? 'Nothing in the library fits all of that'
                : null,
            servings: [
              if (m != null)
                for (final (i, d) in m.dishes.indexed) Serving(d.id, scale: i == 0 ? size : math.min(1, size * 1.06)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A mouthful to pick up, with its name under it.
class _Mood extends StatelessWidget {
  const _Mood(this.mood, {required this.side, required this.on, required this.onPressed});
  final Mood mood;
  final double side;
  final bool on;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final quick = Duration(milliseconds: calm(context) ? 0 : 200);
    return SizedBox(
      width: side,
      child: Press(
        onPressed: onPressed,
        label: mood.title,
        checked: on,
        excludeChild: true,
        radius: 18,
        give: .9,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  duration: quick,
                  curve: Curves.easeOutCubic,
                  width: side - 10,
                  height: side - 10,
                  decoration: BoxDecoration(color: on ? Tone.turmeric : Tone.bright, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: AnimatedScale(
                    scale: on ? 1.06 : .92,
                    duration: quick,
                    curve: Curves.easeOutBack,
                    child: MoodPicture(mood, size: side * .70),
                  ),
                ),
                if (on)
                  const Positioned(
                    right: -1,
                    top: -1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: Tone.leaf, shape: BoxShape.circle),
                      child: Padding(padding: EdgeInsets.all(4.5), child: GlyphIcon(Glyph.check, size: 14, color: Tone.bright, weight: 3.6)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(mood.title, style: anek(15, weight: on ? 720 : 580, width: 88, height: 1.2)),
            ),
          ],
        ),
      ),
    );
  }
}

/// What you get for all that: plates from the library, or a new recipe.
class _End extends StatelessWidget {
  const _End({required this.taste, required this.found, required this.named, required this.onShow, required this.onWrite, required this.onClear});
  final Taste taste;
  final int found;

  /// The library has something by that name.
  final bool named;
  final VoidCallback onShow;
  final VoidCallback onWrite;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final recipes = context.watch<Recipes>();
    final ai = context.watch<Assistant>();
    final wish = taste.wish.trim();
    if (recipes.busy) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const ClipRRect(
            borderRadius: BorderRadius.all(Radius.circular(4)),
            child: LinearProgressIndicator(minHeight: 8, color: Tone.turmeric, backgroundColor: Tone.pressed),
          ),
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Text(
              'Asking ${ai.who}. It can take half a minute. Close this page if you like, and find the recipe in the cookbook.',
              style: anek(16.5, weight: 540, height: 1.3),
            ),
          ),
        ],
      );
    }
    final write = recipes.canWrite;
    // A wish the library cannot grant is what the AI is for.
    final writeFirst = write && wish.isNotEmpty && !named || write && found == 0;
    final show = found == 0
        ? null
        : !named
        ? 'Show me something else'
        : found == 1
        ? 'Show me the one that fits'
        : 'Show me $found plates';
    final line = recipes.problem ??
        (writeFirst
            ? null
            : !named && !write
            ? 'Alfredo has no recipe for "$wish". With a free AI key it can write you one.'
            : found == 0 && !write
            ? 'Nothing fits all of that. Give it more time, or drop a wish.'
            : null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (line != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Semantics(
              liveRegion: true,
              child: Text(line, style: anek(16.5, weight: 560, height: 1.28, color: recipes.problem != null ? Tone.chilli : Tone.tamarind)),
            ),
          ),
        if (writeFirst)
          MainButton(wish.isEmpty ? 'Write me a new recipe' : 'Write me this recipe', glyph: Glyph.pen, onPressed: onWrite)
        else
          MainButton(show ?? 'Nothing fits yet', onPressed: show == null ? null : onShow),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (writeFirst && show != null) QuietButton(show, onPressed: onShow),
            if (!writeFirst && write) QuietButton('Write me a new one', glyph: Glyph.pen, onPressed: onWrite),
            if (!write) QuietButton('Let AI write any dish', glyph: Glyph.pen, onPressed: () => showSettings(context, ai: true)),
            if (taste.asks || taste.hunger != Hunger.hungry) QuietButton('Start over', onPressed: onClear),
          ],
        ),
      ],
    );
  }
}
