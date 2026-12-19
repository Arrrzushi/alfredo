import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/dishes.dart';
import '../../engine/dish.dart';
import '../../state/kitchen.dart';
import '../table/cloth.dart';
import '../table/dish_picture.dart';
import '../theme/tokens.dart';
import '../widgets/choices.dart';
import '../widgets/controls.dart';
import '../widgets/icons.dart';
import '../words.dart';
import 'appetite_screen.dart';
import 'dish_sheet.dart';
import 'page.dart';

/// Every dish there is, laid out on the cloth of the kitchen it comes from.
class CookbookScreen extends StatefulWidget {
  const CookbookScreen({super.key, required this.onTable});

  /// Something new is on the table. Go and look.
  final VoidCallback onTable;

  @override
  State<CookbookScreen> createState() => _CookbookScreenState();
}

class _CookbookScreenState extends State<CookbookScreen> {
  final _text = TextEditingController();
  final _cuisines = <Cuisine>{};
  Diet _diet = Diet.anything;
  Course? _course;
  int? _minutes;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _searching => _text.text.trim().isNotEmpty || _cuisines.isNotEmpty || _diet != Diet.anything || _course != null || _minutes != null;

  void _clear() => setState(() {
    _text.clear();
    _cuisines.clear();
    _diet = Diet.anything;
    _course = null;
    _minutes = null;
  });

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final across = MediaQuery.sizeOf(context).width;
    final wide = across >= 900;
    final side = wide ? 44.0 : 16.0;
    final taste = k.taste;
    // Allergies are not a filter you can forget to set.
    final hits = k.suggester.search(text: _text.text, cuisines: _cuisines, diet: _diet, avoid: taste.avoid, course: _course, minutes: _minutes);
    final hidden = k.library.length - k.suggester.search(avoid: taste.avoid).length;

    final filters = [
      for (final d in const [Diet.vegetarian, Diet.vegan])
        Choice(d.title, on: _diet == d, onPressed: () => setState(() => _diet = _diet == d ? Diet.anything : d)),
      Choice('Under 30 min', on: _minutes == 30, onPressed: () => setState(() => _minutes = _minutes == 30 ? null : 30)),
      for (final (c, t) in const [(Course.breakfast, 'Breakfast'), (Course.snack, 'Snacks'), (Course.dessert, 'Sweet')])
        Choice(t, on: _course == c, onPressed: () => setState(() => _course = _course == c ? null : c)),
      for (final c in Cuisine.values)
        Choice(c.title, picture: Swatch(c, size: 32), on: _cuisines.contains(c), onPressed: () => setState(() => _cuisines.contains(c) ? _cuisines.remove(c) : _cuisines.add(c))),
    ];

    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageTitle('Cookbook'),
        SizedBox(height: wide ? 18 : 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: TextBar(
            controller: _text,
            hint: 'Search ${k.library.length} dishes, or an ingredient',
            action: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            trailing: _text.text.isEmpty
                ? const Padding(padding: EdgeInsets.all(12), child: GlyphIcon(Glyph.search, size: 24, color: Tone.wet))
                : IconPress(Glyph.close, label: 'Clear the search', iconSize: 20, onPressed: () => setState(_text.clear)),
          ),
        ),
      ],
    );

    return CustomScrollView(
      slivers: [
        SliverPadding(padding: EdgeInsets.fromLTRB(side, wide ? 36 : 16, side, 12), sliver: SliverToBoxAdapter(child: head)),
        SliverToBoxAdapter(
          child: wide
              ? Padding(padding: EdgeInsets.symmetric(horizontal: side), child: Wrap(spacing: 8, runSpacing: 8, children: filters))
              : SizedBox(
                  height: 46 * math.max(1, MediaQuery.textScalerOf(context).scale(10) / 11),
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: side),
                    itemCount: filters.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => filters[i],
                  ),
                ),
        ),
        if (hidden > 0)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(side, 12, side, 0),
            sliver: SliverToBoxAdapter(
              child: Text(
                '${count(hidden, 'dish', 'dishes')} with ${listed([for (final a in taste.avoid) holdsName(a)])} left out, because of your allergies.',
                style: anek(16, height: 1.3, color: Tone.wet),
              ),
            ),
          ),
        if (_searching) ...[
          SliverPadding(
            padding: EdgeInsets.fromLTRB(side, 22, side, 4),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(hits.isEmpty ? 'Nothing like that yet' : count(hits.length, 'dish', 'dishes'), style: anek(22, weight: 720, width: 96, height: 1.2)),
                    ),
                  ),
                  QuietButton('Show all', onPressed: _clear),
                ],
              ),
            ),
          ),
          if (hits.isEmpty)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 8, side, 40),
              sliver: SliverToBoxAdapter(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _text.text.trim().isEmpty ? 'No dish passes all of those filters. Take one off.' : 'The library has no "${_text.text.trim()}". AI can write it for you, when you have set it up.',
                          style: anek(18, height: 1.35),
                        ),
                        if (_text.text.trim().isNotEmpty) ...[
                          const SizedBox(height: 14),
                          QuietButton('Ask for it', glyph: Glyph.pen, onPressed: () => _askFor(_text.text.trim())),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side - 8, 4, side - 8, 40),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: wide ? 220 : 190,
                  mainAxisExtent: (wide ? 190 : 166) + 56 * MediaQuery.textScalerOf(context).scale(10) / 10,
                ),
                itemCount: hits.length,
                itemBuilder: (context, i) => _Dish(hits[i], size: wide ? 178 : 150),
              ),
            ),
        ] else ...[
          if (k.own.isNotEmpty) _Runner(title: 'Written for you', cuisine: k.own.first.cuisine, dishes: k.own, side: side, wide: wide),
          for (final c in Cuisine.values)
            if ([for (final d in dishes) if (d.cuisine == c && !taste.avoid.any(contentsOf(d).contains)) d] case final list when list.isNotEmpty)
              _Runner(title: c.title, cuisine: c, dishes: list, side: side, wide: wide),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ],
    );
  }

  Future<void> _askFor(String wish) async {
    final k = context.read<Kitchen>();
    k.taste = k.taste.copyWith(wish: wish);
    final dish = await askAppetite(context);
    if (!mounted) return;
    if (dish != null) k.setMenu([dish.id]);
    widget.onTable();
  }
}

/// One kitchen: its cloth, with plates along it.
class _Runner extends StatelessWidget {
  const _Runner({required this.title, required this.cuisine, required this.dishes, required this.side, required this.wide});
  final String title;
  final Cuisine cuisine;
  final List<Dish> dishes;
  final double side;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final plate = wide ? 196.0 : 142.0;
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(side, wide ? 34 : 26, side, 8),
            child: Semantics(header: true, child: Text(title, style: anek(wide ? 30 : 25, weight: 740, width: 96, height: 1.15))),
          ),
          SizedBox(
            height: plate + 12 + 50 * scale,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 10,
                  height: plate - 20,
                  child: ClipRect(child: RepaintBoundary(child: CustomPaint(painter: ClothPainter(cuisine, scale: wide ? 1 : .8)))),
                ),
                ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: side - 6),
                  itemCount: dishes.length,
                  itemBuilder: (context, i) => _Dish(dishes[i], size: plate),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dish extends StatelessWidget {
  const _Dish(this.dish, {required this.size});
  final Dish dish;
  final double size;

  @override
  Widget build(BuildContext context) {
    final time = context.read<Kitchen>().suggester.minutes(dish);
    return Align(
      alignment: Alignment.topCenter,
      child: Press(
        onPressed: () => showDish(context, dish.id),
        label: '${dish.name}, ${minutes(time * 60)}',
        excludeChild: true,
        radius: 20,
        give: .95,
        child: SizedBox(
          width: size + 6,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DishPicture.one(dish, size: size),
              const SizedBox(height: 2),
              Text(dish.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: anek(16.5, weight: 640, width: 88, height: 1.2)),
              Text('$time min', style: anek(14.5, weight: 500, height: 1.2, color: Tone.wet)),
            ],
          ),
        ),
      ),
    );
  }
}
