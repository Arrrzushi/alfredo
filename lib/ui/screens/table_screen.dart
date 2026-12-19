import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/dishes.dart';
import '../../engine/dish.dart';
import '../../engine/suggest.dart';
import '../../state/kitchen.dart';
import '../../state/recipes.dart';
import '../table/cloth.dart';
import '../table/dish_picture.dart';
import '../table/table_painter.dart';
import '../table/table_view.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/icons.dart';
import '../widgets/plate_between.dart';
import '../words.dart';
import 'appetite_screen.dart';
import 'ask_screen.dart';
import 'cook_screen.dart';
import 'dish_sheet.dart';
import 'plan_screen.dart';
import 'settings_sheet.dart';
import 'tonight_sheet.dart';

/// A wide window, or a phone on its side.
bool sideBySide(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width >= 900 || (size.width >= 620 && size.width > size.height);
}

/// One plate on the table: the cook's own, a suggestion, or an empty one.
class _Page {
  const _Page(this.dishes, this.ware, {this.own = false});
  final List<Dish> dishes;
  final Ware ware;
  final bool own;

  Cuisine get cuisine => dishes.isEmpty ? Cuisine.european : dishes.first.cuisine;
  String get key => own ? 'own' : dishes.map((d) => d.id).join('+');
}

/// Home. Plates of food to flick through, each on the cloth it belongs on. One
/// tap cooks what is in front of you.
class TableScreen extends StatefulWidget {
  const TableScreen({super.key});

  @override
  State<TableScreen> createState() => _TableScreenState();
}

class _TableScreenState extends State<TableScreen> {
  PageController? _pages;
  double _fraction = 0;
  int _at = 0;

  /// What suggestions are served on when the cook picked something else.
  final _wares = <String, Ware>{};

  /// The cook's plate keeps its state wherever it is in the row.
  final _ownPlate = GlobalKey();

  /// Once there was something on it, the cook's plate stays in front.
  bool _ownFirst = false;
  String? _menuSeen;

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  PageController _controller(double fraction) {
    if (_pages == null || (fraction - _fraction).abs() > .01) _open(fraction);
    return _pages!;
  }

  /// A fresh row of plates, standing at [_at].
  void _open(double fraction) {
    final old = _pages;
    _pages = PageController(viewportFraction: fraction, initialPage: _at);
    _fraction = fraction;
    if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  List<_Page> _list(Kitchen k) {
    final mine = k.chosen;
    final mineKey = mine.map((d) => d.id).join('+');
    return [
      if (_ownFirst) _Page(mine, k.ware, own: true),
      for (final m in k.meals)
        if (m.key != mineKey) _Page(m.dishes, _wares[m.key] ?? m.on),
      if (!_ownFirst) _Page(const [], k.ware, own: true),
    ];
  }

  void _to(int page) {
    if (_pages?.hasClients != true) return;
    calm(context) ? _pages!.jumpToPage(page) : _pages!.animateToPage(page, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
  }

  /// Puts a suggestion on the cook's own plate.
  void _take(_Page p) {
    context.read<Kitchen>().setMenu([for (final d in p.dishes) d.id], ware: p.ware);
  }

  void _cook(_Page p) {
    if (!p.own) _take(p);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PlanScreen()));
  }

  Future<void> _pickWare(_Page p) async {
    final ware = await pickWare(context, p.dishes, p.ware);
    if (ware == null || !mounted) return;
    p.own ? context.read<Kitchen>().ware = ware : setState(() => _wares[p.key] = ware);
  }

  Future<void> _ask() async {
    final before = context.read<Kitchen>().taste;
    final dish = await askAppetite(context);
    if (!mounted) return;
    final k = context.read<Kitchen>();
    if (dish != null) {
      // Written just now: straight onto the table.
      k.setMenu([for (final d in k.suggester.round(dish, k.taste, stock: k.stock, people: k.people, burners: k.burners).dishes) d.id]);
      showDish(context, dish.id, fixed: context.read<Recipes>().fixed);
    } else if (!identical(before, k.taste)) {
      setState(() {
        _at = _ownFirst ? 1 : 0;
        _open(_fraction);
      });
    }
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _to(math.max(0, _at - 1)), const SingleActivator(LogicalKeyboardKey.arrowRight): () => _to(_at + 1)},
    child: Focus(autofocus: true, skipTraversal: true, child: _table(context)),
  );

  Widget _table(BuildContext context) {
    final k = context.watch<Kitchen>();
    final menu = k.data.menu.join('+');
    if (menu != _menuSeen) {
      // A new plate, from here or from another page, comes to the front.
      final fresh = menu.isNotEmpty && (_menuSeen == null || !_ownFirst || _at != 0);
      _ownFirst |= menu.isNotEmpty;
      if (fresh && _at != 0) {
        _at = 0;
        _open(_fraction);
      }
      _menuSeen = menu;
    }
    final pages = _list(k);
    // Another diet or appetite can leave fewer plates than before.
    _at = math.min(_at, pages.length - 1);
    final page = pages[_at];
    final wide = sideBySide(context);

    final panel = _Panel(
      key: ValueKey('panel ${page.key}'),
      page: page,
      wide: wide,
      onCook: () => _cook(page),
      onChange: () => _take(page),
      onWare: () => _pickWare(page),
      onMeals: () => _to(_ownFirst ? 1 : 0),
    );

    Widget plates(double width, double height, double side) => _Carousel(
      // Beside the words one plate fills the cloth. On a phone the next leans in.
      controller: _controller(wide ? 1 : (side * 1.10 / width).clamp(.4, .94)),
      pages: pages,
      at: _at,
      side: side,
      ownPlate: _ownPlate,
      onPage: (i) {
        HapticFeedback.selectionClick();
        setState(() => _at = i);
      },
      onBeside: _to,
      onDish: (p, id) => showDish(context, id, onPlate: p.own),
    );

    if (wide) {
      final low = MediaQuery.sizeOf(context).height < 600;
      return LayoutBuilder(
        builder: (context, box) {
          final left = box.maxWidth * (low ? .50 : .60);
          final side = math.min(left * .80, box.maxHeight - (low ? 20 : 110));
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: left,
                child: ClipRect(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _Cloths(controller: _controller(1), pages: pages, at: _at),
                      plates(left, box.maxHeight, side),
                      if (!low)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 18,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconPress(Glyph.back, label: 'Plate before', fill: Tone.bright, onPressed: _at > 0 ? () => _to(_at - 1) : null),
                              const SizedBox(width: 12),
                              IconPress(Glyph.forward, label: 'Next plate', fill: Tone.bright, onPressed: _at < pages.length - 1 ? () => _to(_at + 1) : null),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: low ? const EdgeInsets.fromLTRB(18, 6, 18, 8) : const EdgeInsets.fromLTRB(40, 28, 44, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Top(onAsk: _ask),
                      SizedBox(height: low ? 6 : 12),
                      Expanded(
                        child: low
                            ? SingleChildScrollView(child: panel)
                            : Center(
                                child: SingleChildScrollView(
                                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: panel),
                                ),
                              ),
                      ),
                      if (!low) _Strip(pages: pages, at: _at, onPick: _to),
                      if (low) _Buttons(page: page, onCook: () => _cook(page), onChange: () => _take(page), onWare: () => _pickWare(page), onMeals: () => _to(_ownFirst ? 1 : 0)),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      );
    }

    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: PlateBetween(
          viewport: box.maxHeight,
          behind: _Cloths(controller: _controller(.90), pages: pages, at: _at),
          above: Padding(
            padding: EdgeInsets.fromLTRB(16, 8 + MediaQuery.paddingOf(context).top, 12, 4),
            child: _Top(onAsk: _ask),
          ),
          plate: LayoutBuilder(builder: (context, box) => plates(box.maxWidth, box.maxHeight, math.min(box.maxWidth * .90, box.maxHeight - 16))),
          below: ColoredBox(
            color: Tone.steel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Beads(pages: pages, at: _at),
                if (calm(context)) panel else AnimatedSize(duration: const Duration(milliseconds: 240), curve: Curves.easeOutCubic, alignment: Alignment.topCenter, child: panel),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The cloth under the plate, on its way to the next one.
class _Cloths extends StatelessWidget {
  const _Cloths({required this.controller, required this.pages, required this.at});
  final PageController controller;
  final List<_Page> pages;
  final int at;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) {
      var p = at.toDouble();
      if (controller.hasClients && controller.position.hasContentDimensions) p = controller.page ?? p;
      p = p.clamp(0, pages.length - 1.0);
      final a = p.floor();
      return Cloth(from: pages[a].cuisine, to: pages[math.min(a + 1, pages.length - 1)].cuisine, t: Curves.easeInOut.transform(p - a));
    },
  );
}

class _Carousel extends StatelessWidget {
  const _Carousel({
    required this.controller,
    required this.pages,
    required this.at,
    required this.side,
    required this.ownPlate,
    required this.onPage,
    required this.onBeside,
    required this.onDish,
  });

  final PageController controller;
  final List<_Page> pages;
  final int at;
  final double side;
  final GlobalKey ownPlate;
  final ValueChanged<int> onPage;
  final ValueChanged<int> onBeside;
  final void Function(_Page, String) onDish;

  @override
  Widget build(BuildContext context) {
    final k = context.read<Kitchen>();
    return PageView.builder(
      key: ObjectKey(controller),
      controller: controller,
      clipBehavior: Clip.none,
      onPageChanged: onPage,
      itemCount: pages.length,
      itemBuilder: (context, i) {
        final p = pages[i];
        final here = i == at;
        final plate = TableView(
          key: p.own ? ownPlate : ValueKey(p.key),
          ware: p.ware,
          sweep: here,
          slides: true,
          servings: [for (final d in p.dishes) Serving(d.id, heat: d.cold || !here ? 0 : .75)],
          engraving: p.dishes.isEmpty ? 'Drag a dish here, or tap one below' : null,
          describe: (id) => '${dishById[id]?.name ?? id}, on the table. Open',
          onTap: here ? (id) => onDish(p, id) : null,
          onRemove: p.own ? (id) => takeOff(context, id) : null,
          onDrop: p.own
              ? (id) {
                  if (!k.has(id)) addToPlate(context, id);
                }
              : null,
        );
        return AnimatedBuilder(
          animation: controller,
          builder: (context, child) {
            var off = (i - at).toDouble();
            if (controller.hasClients && controller.position.hasContentDimensions) off = i - (controller.page ?? at.toDouble());
            final far = off.abs().clamp(0.0, 1.0);
            return Transform.scale(
              scale: calm(context) ? 1 : 1 - .14 * far,
              // Neighbours lean in, so there is always a bit of the next meal.
              alignment: Alignment(
                off > 0
                    ? -.75
                    : off < 0
                    ? .75
                    : 0,
                0,
              ),
              child: child,
            );
          },
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true,
            onTap: here ? null : () => onBeside(i),
            child: ExcludeSemantics(
              excluding: !here,
              child: Center(
                child: SizedBox.square(dimension: side, child: plate),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The question that starts everything, and the way to the rest.
class _Top extends StatelessWidget {
  const _Top({required this.onAsk});
  final VoidCallback onAsk;

  @override
  Widget build(BuildContext context) {
    final taste = context.select<Kitchen, Taste>((k) => k.taste);
    final words = tasteInWords(taste);
    return Row(
      children: [
        Expanded(
          child: Press(
            onPressed: onAsk,
            label: words == null ? 'What do you feel like? Say how hungry you are and what you want' : 'You asked for: $words. Change',
            excludeChild: true,
            radius: 26,
            give: .985,
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.fromLTRB(18, 8, 14, 8),
              decoration: BoxDecoration(
                color: Tone.bright,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: Tone.line, width: 1.2),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: words == null && MediaQuery.textScalerOf(context).scale(10) <= 13
                        ? FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text('What do you feel like?', style: anek(19, weight: 680, width: 100, height: 1.2)),
                          )
                        : Text(
                            words ?? 'What do you feel like?',
                            maxLines: MediaQuery.textScalerOf(context).scale(10) > 13 ? 3 : 1,
                            overflow: TextOverflow.ellipsis,
                            style: anek(19, weight: 680, width: 92, height: 1.2),
                          ),
                  ),
                  const SizedBox(width: 8),
                  const GlyphIcon(Glyph.fork, size: 24),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        IconPress(
          Glyph.ask,
          label: 'Ask Alfredo',
          fill: Tone.bright,
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AskScreen())),
        ),
        const SizedBox(width: 6),
        IconPress(Glyph.dials, label: 'Settings', fill: Tone.bright, onPressed: () => showSettings(context)),
      ],
    );
  }
}

/// "Starving, spicy or crunchy, in 30 minutes". Null when nothing was asked.
String? tasteInWords(Taste t) {
  if (!t.asks && t.hunger == Hunger.hungry) return null;
  final moods = [for (final m in t.moods) m.title.toLowerCase()];
  return [
    t.hunger.title,
    if (t.wish.trim().isNotEmpty) '"${t.wish.trim()}"',
    if (moods.isNotEmpty) moods.length > 2 ? '${moods.take(2).join(', ')} and more' : moods.join(' or '),
    if (t.cuisines.isNotEmpty) t.cuisines.length > 2 ? '${t.cuisines.length} cuisines' : t.cuisines.map((c) => c.title).join(' or '),
    if (t.minutes != null) 'in ${t.minutes} minutes',
  ].join(', ');
}

/// Where you are in the row of plates: one bead of cloth for each.
class _Beads extends StatelessWidget {
  const _Beads({required this.pages, required this.at});
  final List<_Page> pages;
  final int at;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Plate ${at + 1} of ${pages.length}',
    child: Container(
      height: 26,
      alignment: Alignment.bottomCenter,
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFF7FAFB), width: 1.5)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final (i, p) in pages.indexed)
            AnimatedContainer(
              duration: Duration(milliseconds: calm(context) ? 0 : 200),
              width: i == at ? 22 : 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: p.dishes.isEmpty ? Tone.bright : ClothPainter.ground(p.cuisine),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: i == at ? Tone.tamarind : const Color(0x55303F47), width: i == at ? 1.4 : .8),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Every meal on offer, small, where there is room for it.
class _Strip extends StatefulWidget {
  const _Strip({required this.pages, required this.at, required this.onPick});
  final List<_Page> pages;
  final int at;
  final ValueChanged<int> onPick;

  @override
  State<_Strip> createState() => _StripState();
}

class _StripState extends State<_Strip> {
  static const _one = 104.0;
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(_Strip old) {
    super.didUpdateWidget(old);
    if (old.at == widget.at || !_scroll.hasClients) return;
    final view = _scroll.position;
    final to = (widget.at * _one - (view.viewportDimension - _one) / 2).clamp(0.0, view.maxScrollExtent);
    calm(context) ? _scroll.jumpTo(to) : _scroll.animateTo(to, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 112,
    child: ListView.builder(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      itemExtent: _one,
      itemCount: widget.pages.length,
      itemBuilder: (context, i) {
        final p = widget.pages[i];
        final here = i == widget.at;
        return Press(
          onPressed: () => widget.onPick(i),
          label: p.dishes.isEmpty ? 'Your own plate' : '${p.own ? 'Your plate: ' : ''}${listed(p.dishes.map((d) => d.name))}',
          selected: here,
          excludeChild: true,
          radius: 14,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: here ? 1 : .88,
                duration: Duration(milliseconds: calm(context) ? 0 : 200),
                curve: Curves.easeOutCubic,
                child: p.dishes.isEmpty ? BareWare(p.ware, size: 92) : DishPicture(p.dishes, key: ValueKey(p.key), size: 92, ware: p.ware),
              ),
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: Duration(milliseconds: calm(context) ? 0 : 200),
                width: here ? 34 : 0,
                height: 4,
                decoration: BoxDecoration(color: Tone.tamarind, borderRadius: BorderRadius.circular(2)),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({super.key, required this.page, required this.wide, required this.onCook, required this.onChange, required this.onWare, required this.onMeals});

  final _Page page;
  final bool wide;
  final VoidCallback onCook;
  final VoidCallback onChange;
  final VoidCallback onWare;
  final VoidCallback onMeals;

  @override
  Widget build(BuildContext context) {
    final low = MediaQuery.sizeOf(context).height < 600;
    final inset = wide ? 0.0 : 20.0;
    final buttons = _Buttons(page: page, onCook: onCook, onChange: onChange, onWare: onWare, onMeals: onMeals);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(inset, 8, inset, 0),
          child: page.dishes.isEmpty
              ? const _Invite()
              : page.own
              ? const _Dinner()
              : _Suggestion(page, wide: wide && !low),
        ),
        if (page.own) ...[SizedBox(height: wide && !low ? 20 : 10), _Beside(inset: inset, wrap: wide && !low)],
        if (!(wide && low)) Padding(padding: EdgeInsets.fromLTRB(wide ? 0 : 16, wide ? 24 : 12, wide ? 0 : 16, wide ? 0 : 12), child: buttons),
      ],
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion(this.page, {required this.wide});
  final _Page page;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final main = page.dishes.first;
    final rest = page.dishes.skip(1).map((d) => inLine(d.name));
    final time = k.minutesFor(Meal(page.dishes));
    final missing = k.pantry.isEmpty ? null : k.missingFor([for (final d in page.dishes) d.id]);
    final all = k.menuFor([for (final d in page.dishes) d.id]).totals.length;
    final soon = [
      for (final p in k.useSoon)
        if (page.dishes.any((d) => d.needs.any((n) => n.ingredient == p.ingredient))) k.nameOf(p.ingredient).toLowerCase(),
    ];
    final facts = [
      'Ready in $time min for ${k.people}.',
      if (missing != null) missing.isEmpty ? 'You have everything.' : 'You have ${all - missing.length} of $all things.',
      if (soon.isNotEmpty) 'Uses up the ${listed(soon.take(2))}.',
    ].join(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            main.name,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: anek(wide ? 62 : 36, weight: 780, width: wide ? 92 : 88, height: 1.0, spacing: -.5),
          ),
        ),
        if (k.hindi && main.hindi != null) Text(main.hindi!, style: devanagari(wide ? 22 : 18, color: Tone.tamarind)),
        SizedBox(height: wide ? 14 : 5),
        if (rest.isNotEmpty)
          Text('with ${listed(rest)}', maxLines: 2, overflow: TextOverflow.ellipsis, style: anek(wide ? 23 : 19, weight: 600, width: 96, height: 1.2))
        else
          Text(main.served, maxLines: 2, overflow: TextOverflow.ellipsis, style: anek(wide ? 23 : 19, weight: 560, width: 94, height: 1.2)),
        SizedBox(height: wide ? 12 : 5),
        Text(facts, style: anek(wide ? 18 : 16.5, weight: 500, height: 1.3, color: Tone.wet)),
      ],
    );
  }
}

/// The cook's own plate: when it is ready, and what the plan promises.
class _Dinner extends StatelessWidget {
  const _Dinner();

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final screen = MediaQuery.sizeOf(context);
    final roomy = screen.width >= 1100 && screen.height >= 700;
    final (time, half) = clockParts(context, k.serveAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Press(
          onPressed: () => showTonight(context),
          label: '${mealWord(k.serveAt)} at $time $half, for ${k.people}, on ${count(k.burners, 'burner')}. Change',
          excludeChild: true,
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 10,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('${mealWord(k.serveAt)} at ', style: anek(roomy ? 34 : 24, weight: 660, width: 92, height: 1.1)),
                    Text(time, style: anek(roomy ? 70 : 44, weight: 780, width: 108, height: .96, spacing: -.8, tabular: true)),
                    if (half.isNotEmpty) Text(' $half', style: anek(roomy ? 24 : 19, weight: 640)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text('for ${k.people} on ${count(k.burners, 'burner')}', style: anek(17, weight: 520, height: 1.2, color: Tone.wet)),
                    ),
                    const SizedBox(width: 4),
                    const GlyphIcon(Glyph.down, size: 18, color: Tone.wet, weight: 2.6),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: roomy ? 10 : 4),
        const _Promise(),
      ],
    );
  }
}

/// What the plan promises, in one sentence.
class _Promise extends StatelessWidget {
  const _Promise();

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final style = anek(17, weight: 480, height: 1.28);
    final strong = anek(17, weight: 720, height: 1.28);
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

class _Invite extends StatelessWidget {
  const _Invite();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(header: true, child: Text('Build your own', style: anek(36, weight: 780, width: 92, height: 1.02))),
      const SizedBox(height: 4),
      Text('Put up to ${Kitchen.maxDishes} dishes on it. Alfredo works out when to start each one.', style: anek(17, height: 1.3)),
    ],
  );
}

class _Buttons extends StatelessWidget {
  const _Buttons({required this.page, required this.onCook, required this.onChange, required this.onWare, required this.onMeals});
  final _Page page;
  final VoidCallback onCook;
  final VoidCallback onChange;
  final VoidCallback onWare;
  final VoidCallback onMeals;

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final busy = k.session != null && page.own;
    return Row(
      children: [
        Expanded(
          child: page.dishes.isEmpty
              ? MainButton(k.session == null ? 'Back to the suggestions' : 'Back to the stove', onPressed: k.session == null ? onMeals : () => resumeCooking(context))
              : MainButton(
                  busy
                      ? 'Back to the stove'
                      : page.own
                      ? 'See the plan'
                      : 'Cook this',
                  glyph: busy ? Glyph.flame : null,
                  onPressed: busy ? () => resumeCooking(context) : onCook,
                ),
        ),
        if (!page.own) ...[const SizedBox(width: 8), IconPress(Glyph.plus, label: 'Add or change dishes', size: 58, iconSize: 28, fill: Tone.bright, onPressed: onChange)],
        const SizedBox(width: 8),
        IconPress(Glyph.plate, label: 'Serve it on something else', size: 58, iconSize: 28, fill: Tone.bright, onPressed: onWare),
      ],
    );
  }
}

/// What goes with the dish in the middle, and after that everything else.
class _Beside extends StatelessWidget {
  const _Beside({required this.inset, required this.wrap});
  final double inset;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final main = k.chosen.firstOrNull;
    final friends = main == null ? const <String>[] : Suggester.company(main);
    final on = [for (final d in k.chosen) d.id];
    final rows = [
      ...on,
      for (final id in friends)
        if (!on.contains(id) && dishById.containsKey(id) && k.taste.allows(contentsOf(dishById[id]!))) id,
    ];
    // Then the rest of that kitchen, and only then everybody else's.
    final rest = [for (final (d, _) in k.canMake) if (!rows.contains(d.id)) d];
    final more = [
      for (final d in rest) if (d.cuisine == main?.cuisine) d.id,
      for (final d in rest) if (d.cuisine != main?.cuisine) d.id,
    ];
    final ids = [...rows, ...more.take(wrap ? math.max(0, 8 - rows.length) : 16)];
    final items = [for (final id in ids) _ShelfDish(k.dish(id))];
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: Text(main == null ? 'Start with one of these' : 'Goes well with it', style: anek(17, weight: 720, width: 96, height: 1.2)),
        ),
        const SizedBox(height: 4),
        if (wrap)
          Wrap(spacing: 4, runSpacing: 10, children: items)
        else
          SizedBox(
            height: 78 + 2 + 37 * scale,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: math.max(0, inset - 6)),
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
  const _ShelfDish(this.dish);
  final Dish dish;

  static const _bowl = 78.0;

  @override
  Widget build(BuildContext context) {
    final on = context.select<Kitchen, bool>((k) => k.has(dish.id));
    return Draggable<String>(
      data: dish.id,
      // Sideways scrolls the shelf, up picks the dish up.
      affinity: Axis.vertical,
      maxSimultaneousDrags: on ? 0 : 1,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      onDragStarted: HapticFeedback.selectionClick,
      feedback: FractionalTranslation(translation: const Offset(-.5, -.5), child: DishPicture.one(dish, size: 104)),
      childWhenDragging: Opacity(opacity: .35, child: _column(context, true)),
      child: Press(
        onPressed: () => on ? takeOff(context, dish.id) : addToPlate(context, dish.id),
        label: '${dish.name}. ${on ? 'On the table, tap to take it off' : 'Tap to add it'}',
        excludeChild: true,
        selected: on,
        radius: 16,
        give: .94,
        child: _column(context, on),
      ),
    );
  }

  Widget _column(BuildContext context, bool on) => SizedBox(
    width: 96,
    child: Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedOpacity(
              opacity: on ? .42 : 1,
              duration: const Duration(milliseconds: 160),
              child: DishPicture.one(dish, size: _bowl),
            ),
            if (on)
              const Positioned.fill(
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: Tone.leaf, shape: BoxShape.circle),
                    child: Padding(
                      padding: EdgeInsets.all(6),
                      child: GlyphIcon(Glyph.check, size: 20, color: Tone.bright, weight: 3),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          dish.name,
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: anek(15, weight: 620, width: 84, height: 1.15, color: on ? Tone.wet : Tone.tamarind),
        ),
      ],
    ),
  );
}

/// The same food on everything in the cupboard.
Future<Ware?> pickWare(BuildContext context, List<Dish> dishes, Ware now) => showSheet<Ware>(
  context,
  (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('Serve it on', style: anek(30, weight: 760, width: 96, height: 1.1)),
      const SizedBox(height: 10),
      LayoutBuilder(
        builder: (context, box) {
          final side = math.min(148.0, (box.maxWidth - 16) / 3);
          return Wrap(
            spacing: 8,
            runSpacing: 10,
            children: [
              for (final w in Ware.values)
                Press(
                  onPressed: () => Navigator.pop(context, w),
                  label: w.title,
                  selected: w == now,
                  excludeChild: true,
                  radius: 18,
                  give: .95,
                  child: Container(
                    width: side,
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                    decoration: BoxDecoration(color: w == now ? Tone.turmeric : Tone.steel, borderRadius: BorderRadius.circular(18)),
                    child: Column(
                      children: [
                        dishes.isEmpty ? BareWare(w, size: side - 12) : DishPicture(dishes, size: side - 12, ware: w),
                        Text(
                          w.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: anek(15, weight: w == now ? 720 : 560, width: 86, height: 1.2),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  ),
);
