import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../engine/dish.dart';
import '../../state/kitchen.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/icons.dart';
import '../words.dart';
import 'page.dart';

/// What the table needs, minus what is in the kitchen.
class ShoppingScreen extends StatefulWidget {
  const ShoppingScreen({super.key, required this.onTable});
  final VoidCallback onTable;

  @override
  State<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends State<ShoppingScreen> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _copy(Kitchen k) async {
    final lines = [
      for (final m in k.shopping)
        if (!k.isTicked(m.ingredient.id)) m.text,
      for (final n in k.data.notes)
        if (!n.done) n.text,
    ];
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (mounted) tell(context, '${count(lines.length, 'line')} copied, ready to paste in a message');
  }

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final list = k.shopping;
    final notes = k.data.notes;
    final basket = k.inBasket;

    final String intro;
    if (k.chosen.isEmpty) {
      intro = 'Put dishes on the table, and whatever you lack for them shows up here.';
    } else if (list.isEmpty) {
      intro = 'You have everything for ${listed([for (final d in k.chosen) inLine(d.name)])}.';
    } else if (k.pantry.isEmpty) {
      intro = 'Everything for ${k.people}. Fill in your kitchen and this gets shorter.';
    } else {
      intro = 'For ${k.people}, after taking off what is in your kitchen.';
    }

    final left = <Widget>[
      Text(intro, style: anek(18, height: 1.35)),
      if (k.chosen.isEmpty) ...[
        const SizedBox(height: 16),
        Align(alignment: Alignment.centerLeft, child: QuietButton('Choose dishes', glyph: Glyph.plate, onPressed: widget.onTable)),
      ],
      for (final aisle in Aisle.values)
        if (list.where((m) => m.ingredient.aisle == aisle).toList() case final items when items.isNotEmpty) ...[
          Heading(aisle.title),
          for (final m in items)
            TickRow(
              text: m.text,
              note: 'For ${listed([for (final d in m.dishes) inLine(d)])}',
              ticked: k.isTicked(m.ingredient.id),
              onPressed: () => k.tick(m.ingredient.id),
            ),
        ],
      if (list.isNotEmpty || notes.any((n) => !n.done)) ...[
        const SizedBox(height: 18),
        Align(alignment: Alignment.centerLeft, child: QuietButton('Copy the list', glyph: Glyph.copy, onPressed: () => _copy(k))),
      ],
    ];
    final right = <Widget>[
      const Heading('Anything else'),
      const SizedBox(height: 6),
      TextBar(
        controller: _text,
        hint: 'Milk, matches, foil',
        onSubmitted: (t) {
          for (final part in t.split(',')) {
            k.addNote(part);
          }
          _text.clear();
        },
        trailing: IconPress(
          Glyph.plus,
          label: 'Add to the list',
          onPressed: () {
            k.addNote(_text.text);
            _text.clear();
          },
        ),
      ),
      for (final n in notes)
        TickRow(
          text: n.text,
          ticked: n.done,
          onPressed: () => k.tickNote(n),
          trailing: IconPress(Glyph.close, label: 'Remove ${n.text}', iconSize: 20, color: Tone.wet, onPressed: () => k.removeNote(n)),
        ),
    ];
    return SplitPage(
      title: 'Shopping',
      left: left,
      right: right,
      bottom: basket == 0
          ? null
          : MainButton(
              'Put ${count(basket, 'thing')} away',
              onPressed: () {
                final n = k.unpack();
                tell(context, '${count(n, 'thing')} put away. Your kitchen is up to date');
              },
            ),
    );
  }
}
