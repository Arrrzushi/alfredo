import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../data/ingredients.dart';
import '../../data/kitchen_items.dart';
import '../../data/quick_add.dart';
import '../../engine/dish.dart';
import '../../engine/menu.dart';
import '../../services/assistant.dart' show Assistant, AssistantProblem;
import '../../services/spotter.dart';
import '../../state/kitchen.dart';
import '../../state/recipes.dart';
import '../table/dish_picture.dart';
import '../theme/tokens.dart';
import '../widgets/choices.dart';
import '../widgets/controls.dart';
import '../widgets/hear.dart';
import '../widgets/icons.dart';
import '../widgets/spice_box.dart';
import '../words.dart';
import 'dish_sheet.dart';
import 'page.dart';
import 'settings_sheet.dart';

/// What is in the house, and what can be made of it.
class KitchenScreen extends StatefulWidget {
  const KitchenScreen({super.key, required this.onTable});

  /// Something new is on the table. Go and look.
  final VoidCallback onTable;

  @override
  State<KitchenScreen> createState() => _KitchenScreenState();
}

class _KitchenScreenState extends State<KitchenScreen> {
  Place _place = Place.fridge;

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final soon = k.useSoon;
    final soonIds = {for (final p in soon) p.ingredient};
    List<PantryItem> at(Place p) => [for (final i in k.inPlace(p)) if (!soonIds.contains(i.ingredient)) i];
    final here = at(_place);

    final stock = <Widget>[
      _AddBar(onPlace: (p) => setState(() => _place = p)),
      if (k.hasSample) Padding(padding: const EdgeInsets.only(top: 14), child: _SampleLabel(onClear: k.clearSample)),
      if (k.pantry.isEmpty) _Empty(onSample: k.trySample),
    ];
    final first = <Widget>[
      if (soon.isNotEmpty) ...[
        const Heading('Use these first'),
        _Shelf(soon),
      ],
    ];
    final places = <Widget>[
      if (k.pantry.isNotEmpty) ...[
        const SizedBox(height: 24),
        Slots<Place>(
          label: 'Where it is kept',
          options: [for (final p in Place.values) (p, '${p.title} ${k.inPlace(p).length}')],
          value: _place,
          onChanged: (p) => setState(() => _place = p),
        ),
        if (here.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Text(
              switch (_place) {
                Place.fridge => 'Nothing else in the fridge.',
                Place.freezer => 'The freezer is empty. Type "peas in the freezer" to start it.',
                Place.cupboard => 'The cupboard is empty. Rice, tins and spices live here.',
              },
              style: anek(17.5, height: 1.35, color: Tone.wet),
            ),
          )
        else
          Padding(padding: const EdgeInsets.only(top: 14), child: _Shelf(here)),
      ],
    ];
    final make = k.pantry.isEmpty ? const <Widget>[] : [_CanMake(onTable: widget.onTable)];
    const spices = <Widget>[
      Heading('Spice box'),
      Text('Tap a bowl when it runs out.'),
      SizedBox(height: 14),
      SpiceBox(),
    ];
    return wide
        ? SplitPage(title: 'Kitchen', left: [...stock, ...first, ...places], right: [...make, ...spices])
        : SplitPage(title: 'Kitchen', left: [...stock, ...first, ...make, ...places], right: spices);
  }
}

/// The library against the shelves: what works, what is missing, and what would
/// do instead.
class _CanMake extends StatelessWidget {
  const _CanMake({required this.onTable});
  final VoidCallback onTable;

  Future<void> _write(BuildContext context) async {
    final recipes = context.read<Recipes>();
    final k = context.read<Kitchen>();
    final dish = await recipes.write('something good from what is in the kitchen');
    if (!context.mounted) return;
    if (dish == null) {
      tell(context, recipes.problem ?? 'No recipe came back. Try again.');
      return;
    }
    k.setMenu([dish.id]);
    onTable();
    showDish(context, dish.id, fixed: recipes.fixed);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final recipes = context.watch<Recipes>();
    final rows = k.canMake.where((r) => r.$1.course != Course.rice && r.$1.course != Course.bread).take(6).toList();
    final ready = k.canMake.where((r) => r.$2.isEmpty).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(ready == 0 ? 'Closest to what you have' : 'You can make ${ready == 1 ? 'this now' : '$ready dishes now'}'),
        for (final (d, missing) in rows) _Makeable(d, missing),
        const SizedBox(height: 14),
        if (recipes.busy)
          Semantics(liveRegion: true, child: Text('Writing a recipe. It can take half a minute.', style: anek(17, weight: 560)))
        else
          Align(
            alignment: Alignment.centerLeft,
            child: recipes.canWrite
                ? QuietButton('Write a recipe from what I have', glyph: Glyph.pen, onPressed: () => _write(context))
                : QuietButton('Let AI write a recipe from it', glyph: Glyph.pen, onPressed: () => showSettings(context, ai: true)),
          ),
      ],
    );
  }
}

class _Makeable extends StatelessWidget {
  const _Makeable(this.dish, this.missing);
  final Dish dish;
  final List<Missing> missing;

  @override
  Widget build(BuildContext context) {
    final k = context.read<Kitchen>();
    final saves = [for (final p in k.useSoon) if (dish.needs.any((n) => n.ingredient == p.ingredient)) k.nameOf(p.ingredient).toLowerCase()];
    final swap = [for (final m in missing) if (k.swapsOf(m.ingredient.id).firstOrNull case final s?) (m.ingredient, s)].firstOrNull;
    final names = [for (final m in missing.take(3)) m.ingredient.name.toLowerCase()];
    return Container(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Tone.line, width: 1.2))),
      child: Press(
        onPressed: () => showDish(context, dish.id),
        radius: 12,
        give: .985,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              DishPicture.one(dish, size: 92),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(dish.name, style: anek(19, weight: 660, width: 94, height: 1.2)),
                    Text(
                      missing.isEmpty
                          ? 'You have everything'
                          : 'Missing ${missing.length > 3 ? '${names.join(', ')} and ${missing.length - 3} more' : listed(names)}',
                      style: anek(15.5, weight: 600, height: 1.28, color: missing.isEmpty ? Tone.leaf : Tone.wet),
                    ),
                    if (swap != null)
                      Text('${swap.$2.to == '' ? '' : k.nameOf(swap.$2.to)} would do for the ${swap.$1.name.toLowerCase()}', style: anek(15.5, height: 1.28, color: Tone.wet)),
                    if (saves.isNotEmpty) Text('Uses up the ${listed(saves.take(2))}', style: anek(15.5, height: 1.28, color: Tone.wet)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onSample});
  final VoidCallback onSample;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Type what you have, all in one line. Alfredo puts it in the right place, keeps an eye on the dates, and tells you what you can make.',
          style: anek(18, height: 1.35),
        ),
        const SizedBox(height: 14),
        QuietButton('Try a sample kitchen', onPressed: onSample),
      ],
    ),
  );
}

class _SampleLabel extends StatelessWidget {
  const _SampleLabel({required this.onClear});
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
    decoration: BoxDecoration(color: Tone.bright, borderRadius: BorderRadius.circular(13)),
    child: Row(
      children: [
        Expanded(child: Text('A sample kitchen, not yours.', style: anek(16, weight: 560, height: 1.2))),
        Press(
          onPressed: onClear,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('Clear it', style: anek(16, weight: 700, color: Tone.chilli)),
          ),
        ),
      ],
    ),
  );
}

/// Bowls next to each other, as many as fit.
class _Shelf extends StatelessWidget {
  const _Shelf(this.items);
  final List<PantryItem> items;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
      final across = math.max(2, (box.maxWidth / (104 * scale.clamp(1, 1.8))).floor());
      final width = box.maxWidth / across;
      return Wrap(
        runSpacing: 14,
        children: [for (final p in items) SizedBox(width: width, child: _Bowl(p, key: ValueKey(p.ingredient)))],
      );
    },
  );
}

class _Bowl extends StatelessWidget {
  const _Bowl(this.item, {super.key});
  final PantryItem item;

  @override
  Widget build(BuildContext context) {
    final k = context.read<Kitchen>();
    final i = ingredients[item.ingredient]!;
    final d = item.daysLeft(k.now);
    final frozen = item.where == Place.freezer;
    final near = !frozen && d != null && d <= 3;
    final when = frozen ? 'Frozen' : d == null ? null : freshness(item, k.now);
    return Press(
      onPressed: () => _edit(context, item.ingredient),
      label: [i.name, item.amount == null ? 'have it' : amountOf(item), ?when].join(', '),
      excludeChild: true,
      radius: 14,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Column(
          children: [
            StockPicture(i, size: 78),
            const SizedBox(height: 3),
            Text(i.name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: anek(16, weight: 640, width: 88, height: 1.12)),
            if (item.amount != null) Text(amountOf(item), textAlign: TextAlign.center, style: anek(15.5, weight: 560, height: 1.25, tabular: true)),
            if (when != null)
              Text(
                when,
                textAlign: TextAlign.center,
                style: anek(14.5, weight: near ? 680 : 480, width: 92, height: 1.2, color: near && d <= 0 ? Tone.chilli : near ? Tone.tamarind : Tone.wet),
              ),
          ],
        ),
      ),
    );
  }
}

void _edit(BuildContext context, String id) => showSheet<void>(
  context,
  (context) => Builder(
    builder: (context) {
      final k = context.watch<Kitchen>();
      final i = ingredients[id]!;
      final item = k.inPantry(id);
      if (item == null) return const SizedBox(height: 40);
      final step = switch (i.unit) {
        'g' || 'ml' => (item.amount ?? 0) >= 500 ? 100.0 : 50.0,
        _ => 1.0,
      };
      final days = item.daysLeft(k.now);
      void day(int by) => k.change(id, bestBefore: () => k.now.add(Duration(days: (days ?? 0) + by)));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              StockPicture(i, size: 88),
              const SizedBox(width: 12),
              Expanded(child: Text(i.name, style: anek(32, weight: 740, width: 94, height: 1.1))),
            ],
          ),
          const SizedBox(height: 12),
          if (item.amount != null)
            _EditRow(
              'How much',
              StepDial(
                text: formatAmount(item.amount!, i.unit),
                what: i.name.toLowerCase(),
                less: item.amount! > step ? () => k.change(id, amount: item.amount! - step) : null,
                more: () => k.change(id, amount: item.amount! + step),
              ),
            ),
          if (days != null)
            _EditRow(
              'Best before',
              StepDial(
                text: switch (days) {
                  < 0 => 'Past',
                  0 => 'Today',
                  1 => '1 day',
                  _ => '$days days',
                },
                what: 'days',
                less: days > 0 ? () => day(-1) : null,
                more: () => day(1),
              ),
            )
          else
            _EditRow('Best before', QuietButton('Set a date', onPressed: () => k.change(id, bestBefore: () => k.now.add(const Duration(days: 7))))),
          const SizedBox(height: 10),
          Slots<Place>(
            label: 'Where it is kept',
            options: [for (final p in Place.values) (p, p.title)],
            value: item.where,
            onChanged: (p) => k.change(id, place: p),
          ),
          const SizedBox(height: 18),
          MainButton('Done', onPressed: () => Navigator.pop(context)),
          const SizedBox(height: 8),
          QuietButton(
            'It is used up',
            color: Tone.chilli,
            onPressed: () {
              Navigator.pop(context);
              k.takeOut(id);
            },
          ),
        ],
      );
    },
  ),
);

class _EditRow extends StatelessWidget {
  const _EditRow(this.title, this.child);
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [Text(title, style: anek(18, weight: 600)), child],
    ),
  );
}

/// One line for everything: "6 eggs, half a cabbage, peas in the freezer".
class _AddBar extends StatefulWidget {
  const _AddBar({required this.onPlace});
  final ValueChanged<Place> onPlace;

  @override
  State<_AddBar> createState() => _AddBarState();
}

class _AddBarState extends State<_AddBar> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  bool _looking = false;
  bool _listening = false;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  static final _split = RegExp(r'^(.*[,;\n]\s*|.*\band\s+|)((?:\S+\s+)*?)(\S+)$', dotAll: true);

  /// Endings for the word you are in the middle of.
  List<Ingredient> get _endings {
    final word = _split.firstMatch(_text.text.toLowerCase())?[3] ?? '';
    if (word.length < 2 || RegExp(r'\d').hasMatch(word)) return const [];
    final hits = [
      for (final i in ingredients.values)
        if ([i.name, ...i.aliases].any((n) => n.toLowerCase().split(' ').any((w) => w.startsWith(word) && w != word))) i,
    ]..sort((a, b) => (a.name.toLowerCase().startsWith(word) ? 0 : 1).compareTo(b.name.toLowerCase().startsWith(word) ? 0 : 1));
    return hits.take(4).toList();
  }

  void _finish(Ingredient i) {
    final m = _split.firstMatch(_text.text)!;
    final t = '${m[1]}${m[2]}${i.name.toLowerCase()}';
    _text.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
    setState(() {});
    _focus.requestFocus();
  }

  void _add() {
    final k = context.read<Kitchen>();
    if (_text.text.trim().isEmpty) return;
    final before = k.pantry;
    final added = k.addLine(_text.text);
    if (added.isEmpty) return;
    _text.clear();
    setState(() {});
    _focus.requestFocus();
    if (k.inPantry(added.first.ingredient.id) case final item?) widget.onPlace(item.where);
    tell(
      context,
      added.length == 1 ? '${added.first.text} in the ${k.inPantry(added.first.ingredient.id)!.where.title.toLowerCase()}' : '${added.length} things put away',
      action: 'Undo',
      onAction: () {
        final ids = {for (final e in added) e.ingredient.id};
        for (final id in ids) {
          final old = before.where((p) => p.ingredient == id).firstOrNull;
          old == null ? k.takeOut(id) : k.restore(old);
        }
      },
    );
  }

  Future<void> _photo() async {
    final ai = context.read<Assistant>();
    final device = context.read<Spotter>();
    if (!(ai.available && ai.seesPhotos) && !device.available) {
      final settings = await showSheet<bool>(
        context,
        (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Photos need something that can see', style: anek(28, weight: 740, width: 94, height: 1.1)),
            const SizedBox(height: 10),
            Text(
              'The Android and iPhone app recognises ingredients by itself. In a browser it takes a free AI key from Gemini or OpenRouter. Typing works everywhere.',
              style: anek(18, height: 1.4),
            ),
            const SizedBox(height: 18),
            MainButton('Type it instead', onPressed: () => Navigator.pop(context, false)),
            const SizedBox(height: 8),
            QuietButton('Set up AI', glyph: Glyph.key, onPressed: () => Navigator.pop(context, true)),
          ],
        ),
      );
      if (!mounted) return;
      settings == true ? showSettings(context, ai: true) : _focus.requestFocus();
      return;
    }
    final byAi = ai.available && ai.seesPhotos;
    final source = await showSheet<ImageSource>(
      context,
      (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Show Alfredo what you have', style: anek(28, weight: 740, width: 94, height: 1.1)),
          const SizedBox(height: 8),
          Text(
            byAi ? 'Spread things out so nothing hides. The photo goes to ${ai.who} to be read.' : 'One kind of vegetable at a time works best. The photo stays on this phone.',
            style: anek(18, height: 1.35),
          ),
          const SizedBox(height: 18),
          MainButton('Take a photo', glyph: Glyph.camera, onPressed: () => Navigator.pop(context, ImageSource.camera)),
          const SizedBox(height: 8),
          QuietButton('Choose one', glyph: Glyph.photo, onPressed: () => Navigator.pop(context, ImageSource.gallery)),
        ],
      ),
    );
    if (source == null || !mounted) return;
    setState(() => _looking = true);
    String? problem;
    var found = <Ingredient>[];
    try {
      final file = await ImagePicker().pickImage(source: source, maxWidth: 1280, maxHeight: 1280, imageQuality: 85);
      if (file == null) return;
      final words = byAi
          ? await ai.ingredientsIn(await file.readAsBytes(), known: [for (final i in ingredients.values) i.name])
          : await device.labels(file);
      found = <Ingredient>{for (final w in words) ?matchIngredient(w)}.toList();
      if (found.isEmpty) problem = 'No ingredient Alfredo knows in that photo. Try closer, or type it.';
    } on AssistantProblem catch (e) {
      problem = e.message;
    } catch (_) {
      problem = 'The camera did not give a photo. Check that Alfredo may use it.';
    } finally {
      if (mounted) setState(() => _looking = false);
    }
    if (!mounted) return;
    if (problem != null) {
      tell(context, problem);
      return;
    }
    final picked = await showSheet<Set<String>>(context, (_) => _Found(found));
    if (picked == null || picked.isEmpty || !mounted) return;
    final k = context.read<Kitchen>();
    for (final id in picked) {
      k.put(id);
    }
    tell(context, '${count(picked.length, 'thing')} put away');
  }

  @override
  Widget build(BuildContext context) {
    final typed = _text.text.trim();
    final entries = typed.isEmpty ? const <Entry>[] : readPantryLine(typed, context.read<Kitchen>().now);
    final endings = typed.isEmpty ? const <Ingredient>[] : _endings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextBar(
          controller: _text,
          focusNode: _focus,
          hint: _listening ? 'Listening' : '6 eggs, half a cabbage',
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _add(),
          trailing: _looking
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 3, color: Tone.tamarind, semanticsLabel: 'Looking at the photo')),
                )
              : typed.isEmpty || _listening
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    HearButton(
                      label: 'Say what you have',
                      onListening: (on) => setState(() => _listening = on),
                      onWords: (w) => setState(() => _text.text = w),
                    ),
                    IconPress(Glyph.camera, label: 'Add from a photo', onPressed: _photo),
                  ],
                )
              : IconPress(Glyph.plus, label: 'Put it away', onPressed: _add),
        ),
        if (entries.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10, left: 2),
            child: Semantics(
              liveRegion: true,
              child: Text.rich(
                TextSpan(
                  style: anek(16.5, height: 1.35, color: Tone.wet),
                  children: [
                    const TextSpan(text: 'Puts away '),
                    for (final (i, e) in entries.indexed) ...[
                      if (i > 0) TextSpan(text: i == entries.length - 1 ? ' and ' : ', '),
                      TextSpan(text: _low(e.text), style: anek(16.5, weight: 700, height: 1.35)),
                      if (e.place != null && e.place != e.ingredient.place) TextSpan(text: ' in the ${e.place!.title.toLowerCase()}'),
                    ],
                    const TextSpan(text: '.'),
                  ],
                ),
              ),
            ),
          ),
        if (endings.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final i in endings) QuietButton(i.name, fill: true, onPressed: () => _finish(i))],
            ),
          ),
      ],
    );
  }

  static String _low(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);
}

class _Found extends StatefulWidget {
  const _Found(this.items);
  final List<Ingredient> items;

  @override
  State<_Found> createState() => _FoundState();
}

class _FoundState extends State<_Found> {
  late final _on = {for (final i in widget.items) i.id};

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('Is this right?', style: anek(30, weight: 740, width: 96, height: 1.1)),
      const SizedBox(height: 10),
      for (final i in widget.items)
        TickRow(
          text: i.name,
          ticked: _on.contains(i.id),
          onPressed: () => setState(() => _on.contains(i.id) ? _on.remove(i.id) : _on.add(i.id)),
        ),
      const SizedBox(height: 16),
      MainButton('Put ${count(_on.length, 'thing')} away', onPressed: _on.isEmpty ? null : () => Navigator.pop(context, _on)),
    ],
  );
}
