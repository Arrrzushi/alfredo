import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../data/ingredients.dart';
import '../../data/kitchen_items.dart';
import '../../engine/dish.dart';
import '../../engine/menu.dart';
import '../../services/assistant.dart';
import '../../services/spotter.dart';
import '../../state/kitchen.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/icons.dart';
import '../widgets/spice_box.dart';
import '../words.dart';
import 'page.dart';

/// What is in the house. Food that will not wait comes first.
class PantryScreen extends StatelessWidget {
  const PantryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final soon = k.useSoon;
    final soonIds = {for (final p in soon) p.ingredient};
    final rest = [
      for (final p in k.pantry)
        if (!soonIds.contains(p.ingredient) && !SpiceBox.order.contains(p.ingredient)) p,
    ];
    final left = <Widget>[
      const _AddBar(),
      if (k.hasSample)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _SampleLabel(onClear: k.clearSample),
        ),
      if (k.pantry.isEmpty) _Empty(onSample: k.trySample),
      if (soon.isNotEmpty) ...[
        const Heading('Use these first'),
        for (final p in soon) _Row(p),
      ],
      for (final aisle in Aisle.values)
        if (rest.where((p) => ingredients[p.ingredient]!.aisle == aisle).toList() case final items when items.isNotEmpty) ...[
          Heading(aisleNames[aisle]!),
          for (final p in items) _Row(p),
        ],
    ];
    const right = <Widget>[
      Heading('Spice box'),
      Text('Tap a bowl when it runs out.'),
      SizedBox(height: 14),
      SpiceBox(),
    ];
    return SplitPage(title: 'Pantry', left: left, right: right);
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
          'Add what you have, and Alfredo shows which dishes you can make tonight and what is worth using up.',
          style: anek(18, height: 1.35),
        ),
        const SizedBox(height: 14),
        QuietButton('Try a sample pantry', onPressed: onSample),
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
        Expanded(child: Text('A sample pantry, not yours.', style: anek(16, weight: 560, height: 1.2))),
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

class _Row extends StatelessWidget {
  const _Row(this.item);
  final PantryItem item;

  @override
  Widget build(BuildContext context) {
    final k = context.read<Kitchen>();
    final i = ingredients[item.ingredient]!;
    final d = item.daysLeft(k.now);
    final tone = d == null
        ? Tone.wet
        : d <= 0
        ? Tone.chilli
        : d <= 3
        ? Tone.tamarind
        : Tone.wet;
    return Dismissible(
      key: ValueKey(item.ingredient),
      background: const _Away(Alignment.centerLeft),
      secondaryBackground: const _Away(Alignment.centerRight),
      onDismissed: (_) {
        k.takeOut(item.ingredient);
        tell(context, '${i.name} is out of the pantry', action: 'Put back', onAction: () => k.restore(item));
      },
      child: Press(
        onPressed: () => _edit(context, item.ingredient),
        radius: 10,
        give: .99,
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Tone.line, width: 1.2))),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(i.name, style: anek(19, weight: 620, width: 96, height: 1.2)),
                    Text(freshness(item, k.now), style: anek(15, weight: d != null && d <= 3 ? 660 : 480, height: 1.25, color: tone)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(amountOf(item), style: anek(19, weight: 640, tabular: true)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Away extends StatelessWidget {
  const _Away(this.side);
  final Alignment side;

  @override
  Widget build(BuildContext context) => Container(
    alignment: side,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    color: Tone.pressed,
    child: Text('Used up', style: anek(17, weight: 700)),
  );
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
      void amount(double v) => k.put(id, amount: v, bestBefore: item.bestBefore);
      final days = item.daysLeft(k.now);
      void day(int by) => k.put(id, amount: item.amount, bestBefore: k.now.add(Duration(days: (days ?? 0) + by)));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(i.name, style: anek(32, weight: 740, width: 94, height: 1.1)),
          const SizedBox(height: 12),
          if (item.amount != null)
            _EditRow(
              'How much',
              StepDial(
                text: formatAmount(item.amount!, i.unit),
                what: i.name.toLowerCase(),
                less: item.amount! > step ? () => amount(item.amount! - step) : null,
                more: () => amount(item.amount! + step),
              ),
            ),
          if (days != null)
            _EditRow(
              'Best before',
              StepDial(
                text: switch (days) { < 0 => 'Past', 0 => 'Today', 1 => '1 day', _ => '$days days' },
                what: 'days',
                less: days > 0 ? () => day(-1) : null,
                more: () => day(1),
              ),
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

/// Type a name in English or Hindi, or take a photo.
class _AddBar extends StatefulWidget {
  const _AddBar();

  @override
  State<_AddBar> createState() => _AddBarState();
}

class _AddBarState extends State<_AddBar> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  bool _looking = false;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  List<Ingredient> get _matches {
    final q = _text.text.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final hits = [
      for (final i in ingredients.values)
        if ([i.name, ...i.aliases].any((n) => n.toLowerCase().split(' ').any((w) => w.startsWith(q)) || n.toLowerCase().startsWith(q))) i,
    ];
    final exact = matchIngredient(q);
    return <Ingredient>{?exact, ...hits}.take(5).toList();
  }

  void _put(Ingredient i) {
    final k = context.read<Kitchen>()..put(i.id);
    final item = k.inPantry(i.id)!;
    _text.clear();
    setState(() {});
    _focus.requestFocus();
    tell(
      context,
      item.amount == null ? '${i.name} is in' : '${i.name}, ${formatAmount(item.amount!, i.unit)}',
      action: item.amount == null ? null : 'Change',
      onAction: () => _edit(context, i.id),
    );
  }

  Future<void> _photo() async {
    final gemini = context.read<Assistant>();
    final device = context.read<Spotter>();
    if (!gemini.available && !device.available) {
      await showSheet<void>(
        context,
        (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Photos need the phone app', style: anek(28, weight: 740, width: 96, height: 1.1)),
            const SizedBox(height: 10),
            Text(
              'On Android and iPhone, ML Kit recognises ingredients on the device. In a browser it needs a build with a Gemini key, and this one has none. Typing works everywhere.',
              style: anek(18, height: 1.4),
            ),
            const SizedBox(height: 18),
            MainButton('Type it instead', onPressed: () => Navigator.pop(context)),
          ],
        ),
      );
      _focus.requestFocus();
      return;
    }
    final source = await showSheet<ImageSource>(
      context,
      (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Show Alfredo what you have', style: anek(28, weight: 740, width: 94, height: 1.1)),
          const SizedBox(height: 8),
          Text(
            gemini.available
                ? 'Spread things out so nothing hides. The photo is sent to Gemini to be read.'
                : 'One kind of vegetable at a time works best. The photo stays on this phone.',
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
      final List<String> words;
      if (gemini.available) {
        words = await gemini.ingredientsIn(await file.readAsBytes(), known: [for (final i in ingredients.values) i.name]);
      } else {
        words = await device.labels(file);
      }
      found = <Ingredient>{for (final w in words) ?matchIngredient(w)}.toList();
      if (found.isEmpty) problem = 'No ingredient Alfredo cooks with in that photo. Try closer, or type it.';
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
    tell(context, '${count(picked.length, 'thing')} in the pantry');
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextBar(
          controller: _text,
          focusNode: _focus,
          hint: 'Add tomatoes, bhindi, atta',
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) {
            if (matches.isNotEmpty) _put(matches.first);
          },
          trailing: _looking
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 3, color: Tone.tamarind, semanticsLabel: 'Looking at the photo')),
                )
              : IconPress(Glyph.camera, label: 'Add from a photo', onPressed: _photo),
        ),
        if (_text.text.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: matches.isEmpty
                ? Text('None of the ten dishes use that. Put it on the shopping list as a note instead.', style: anek(16, color: Tone.wet))
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [for (final i in matches) QuietButton(i.name, glyph: Glyph.plus, fill: true, onPressed: () => _put(i))],
                  ),
          ),
      ],
    );
  }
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
      MainButton('Put ${count(_on.length, 'thing')} in the pantry', onPressed: _on.isEmpty ? null : () => Navigator.pop(context, _on)),
    ],
  );
}
