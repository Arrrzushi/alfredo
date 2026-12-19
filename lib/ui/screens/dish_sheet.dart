import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/dishes.dart';
import '../../data/ingredients.dart';
import '../../data/swaps.dart';
import '../../engine/dish.dart';
import '../../engine/menu.dart';
import '../../state/kitchen.dart';
import '../table/dish_picture.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/icons.dart';
import '../words.dart';
import 'plan_screen.dart';

void addToPlate(BuildContext context, String id) {
  final k = context.read<Kitchen>();
  if (k.toggle(id) == AddResult.full) {
    HapticFeedback.heavyImpact();
    tell(context, '${Kitchen.maxDishes} dishes is all a table holds. Take one off first.');
  }
}

void takeOff(BuildContext context, String id) {
  final k = context.read<Kitchen>();
  final before = [...k.data.menu];
  final ware = k.data.ware;
  final name = k.dish(id).name;
  k.toggle(id);
  tell(context, '$name is off the table', action: 'Put back', onAction: () => k.setMenu(before, ware: ware));
}

/// Cooks one dish on its own, or the plate as it is.
void cookOnly(BuildContext context, String id) {
  context.read<Kitchen>().setMenu([id]);
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PlanScreen()));
}

const _holdsNames = {
  Holds.poultry: 'poultry',
  Holds.mince: 'minced meat',
  Holds.pork: 'pork',
  Holds.beef: 'beef',
  Holds.lamb: 'lamb',
  Holds.fish: 'fish',
  Holds.shellfish: 'shellfish',
  Holds.egg: 'egg',
  Holds.dairy: 'milk',
  Holds.gluten: 'gluten',
  Holds.nuts: 'nuts',
  Holds.peanut: 'peanut',
  Holds.sesame: 'sesame',
  Holds.soy: 'soy',
  Holds.honey: 'honey',
  Holds.alcohol: 'alcohol',
};

String holdsName(Holds h) => _holdsNames[h]!;

/// "Vegan. Contains gluten and soy."
String contentsInWords(Dish d) {
  final c = contentsOf(d);
  final kind = Diet.vegan.allows(c)
      ? 'Vegan.'
      : Diet.vegetarian.allows(c)
      ? 'Vegetarian.'
      : Diet.pescatarian.allows(c)
      ? 'With fish.'
      : 'With meat.';
  final watch = [for (final h in c) if (!h.isMeat) holdsName(h)];
  return watch.isEmpty ? kind : '$kind Contains ${listed(watch)}.';
}

/// A closer look at one dish: what it needs, what could stand in for what, and
/// how it is made.
void showDish(BuildContext context, String id, {bool? onPlate, List<String> fixed = const []}) =>
    showSheet<void>(context, (_) => _DishSheet(id, outside: context, fixed: fixed));

class _DishSheet extends StatefulWidget {
  const _DishSheet(this.id, {required this.outside, required this.fixed});
  final String id;

  /// The page under the sheet, for what happens after it closes.
  final BuildContext outside;
  final List<String> fixed;

  @override
  State<_DishSheet> createState() => _DishSheetState();
}

class _DishSheetState extends State<_DishSheet> {
  /// The need whose swaps are open.
  String? _open;

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final id = widget.id;
    final original = dishById[id];
    if (original == null) return const SizedBox(height: 40);
    final d = k.dish(id);
    final alone = k.menuFor([id]);
    final missing = {for (final m in k.missingFor([id])) m.ingredient.id};
    final on = k.has(id);
    final hands = alone.steps.where((s) => s.hands).fold(0, (a, s) => a + s.seconds);
    final total = k.suggester.minutesFor([d], people: k.people, burners: k.burners, portion: k.portion);
    final swaps = k.data.swaps[id] ?? const <String, String>{};
    final needs = [...d.needs]..sort((a, b) {
      int rank(Need n) => ingredients[n.ingredient]!.basic ? 1 : 0;
      return rank(a).compareTo(rank(b));
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            DishPicture.one(d, size: 132),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text(d.name, style: anek(31, weight: 760, width: 90, height: 1.02))),
                  if (k.hindi && d.hindi != null) Text(d.hindi!, style: devanagari(19, color: Tone.tamarind)),
                  const SizedBox(height: 4),
                  Text(d.served, style: anek(16.5, height: 1.28, color: Tone.wet)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            style: anek(17, height: 1.35),
            children: [
              TextSpan(text: '$total minutes', style: anek(17, weight: 720, height: 1.35)),
              TextSpan(text: hands >= total * 57 ? ', all of them busy ones. ' : ', ${(hands / 60).ceil()} of them with your hands. '),
              TextSpan(text: contentsInWords(d)),
            ],
          ),
        ),
        if (d.own) ...[
          const SizedBox(height: 12),
          Note(
            widget.fixed.isEmpty
                ? 'AI wrote this recipe and nobody has cooked it yet. Taste as you go, and check allergies yourself.'
                : 'AI wrote this recipe and nobody has cooked it yet. Alfredo checked it and put this right: ${listed(widget.fixed.map(_lower))}.',
            color: Tone.tamarind,
          ),
        ],
        if (d.ahead != null) ...[const SizedBox(height: 12), Note(d.ahead!)],
        const SizedBox(height: 20),
        Text('For ${count(k.people, 'person', 'people')}${k.portion == 1 ? '' : ', ${k.taste.hunger.title.toLowerCase()}'}', style: anek(20, weight: 720, width: 96)),
        const SizedBox(height: 4),
        for (final n in needs)
          _Need(
            need: n,
            amount: formatAmount(tidyAmount(scaleAmount(n, k.eaters), ingredients[n.ingredient]!.unit), ingredients[n.ingredient]!.unit),
            missing: k.pantry.isNotEmpty && missing.contains(n.ingredient),
            insteadOf: swaps.entries.where((e) => e.value == n.ingredient).map((e) => e.key).firstOrNull,
            swaps: allSwaps[n.ingredient]?.where((s) => k.taste.allows(ingredients[s.to]!.contains) && !d.needs.any((o) => o.ingredient == s.to)).toList() ?? const [],
            have: (id) => k.inPantry(id) != null,
            open: _open == n.ingredient,
            onOpen: () => setState(() => _open = _open == n.ingredient ? null : n.ingredient),
            onSwap: (to) {
              k.swap(id, n.ingredient, to);
              setState(() => _open = null);
            },
            onUndo: (from) => k.swap(id, from, null),
          ),
        const SizedBox(height: 20),
        Text('How it goes', style: anek(20, weight: 720, width: 96)),
        const SizedBox(height: 6),
        for (final s in alone.steps)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 58 * MediaQuery.textScalerOf(context).scale(10) / 10,
                  child: Text('${(s.seconds / 60).ceil()} min', style: anek(16.5, weight: 700, width: 92, height: 1.35, color: s.hands ? Tone.tamarind : Tone.wet, tabular: true)),
                ),
                Expanded(child: Text(alone.instruction(s), style: anek(16.5, height: 1.35))),
              ],
            ),
          ),
        const SizedBox(height: 10),
        if (on) ...[
          MainButton(
            'See the plan',
            onPressed: () {
              Navigator.pop(context);
              Navigator.of(widget.outside).push(MaterialPageRoute<void>(builder: (_) => const PlanScreen()));
            },
          ),
          const SizedBox(height: 8),
          QuietButton(
            'Take it off the table',
            onPressed: () {
              Navigator.pop(context);
              takeOff(widget.outside, id);
            },
          ),
        ] else ...[
          MainButton(
            'Cook this',
            onPressed: () {
              Navigator.pop(context);
              cookOnly(widget.outside, id);
            },
          ),
          const SizedBox(height: 8),
          QuietButton(
            k.chosen.isEmpty ? 'Put it on the table' : 'Add it to what is on the table',
            onPressed: () {
              Navigator.pop(context);
              addToPlate(widget.outside, id);
              if (k.has(id)) tell(widget.outside, '${d.name} is on the table');
            },
          ),
        ],
        if (d.own) ...[
          const SizedBox(height: 8),
          QuietButton(
            'Throw this recipe away',
            color: Tone.chilli,
            onPressed: () {
              Navigator.pop(context);
              k.forgetOwn(id);
              tell(widget.outside, '${original.name} is gone', action: 'Put back', onAction: () => k.keep(original, const []));
            },
          ),
        ],
      ],
    );
  }
}

String _lower(String s) {
  final t = s.endsWith('.') ? s.substring(0, s.length - 1) : s;
  return t.isEmpty ? t : t[0].toLowerCase() + t.substring(1);
}

class _Need extends StatelessWidget {
  const _Need({
    required this.need,
    required this.amount,
    required this.missing,
    required this.insteadOf,
    required this.swaps,
    required this.have,
    required this.open,
    required this.onOpen,
    required this.onSwap,
    required this.onUndo,
  });

  final Need need;
  final String amount;
  final bool missing;
  final String? insteadOf;
  final List<Swap> swaps;
  final bool Function(String id) have;
  final bool open;
  final VoidCallback onOpen;
  final ValueChanged<String> onSwap;
  final ValueChanged<String> onUndo;

  @override
  Widget build(BuildContext context) {
    final name = ingredients[need.ingredient]!.name;
    final from = insteadOf;
    return Container(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Tone.steel, width: 1.5))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: MergeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              text: name,
                              style: anek(17, weight: 560, height: 1.25),
                              children: [
                                if (from != null) TextSpan(text: '  instead of ${ingredients[from]!.name.toLowerCase()}', style: anek(15, height: 1.25, color: Tone.wet)),
                                if (missing) TextSpan(text: '  to buy', style: anek(15, weight: 640, height: 1.25, color: Tone.chilli)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(amount, style: anek(17, weight: 640, height: 1.25)),
                      ],
                    ),
                  ),
                ),
              ),
              if (from != null)
                IconPress(Glyph.undo, label: 'Back to ${ingredients[from]!.name.toLowerCase()}', size: 44, iconSize: 21, onPressed: () => onUndo(from))
              else if (swaps.isNotEmpty)
                IconPress(Glyph.swap, label: 'What could replace ${name.toLowerCase()}', size: 44, iconSize: 21, selected: open, color: missing ? Tone.tamarind : Tone.wet, onPressed: onOpen)
              else
                const SizedBox(width: 44, height: 44),
            ],
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  for (final s in swaps)
                    QuietButton(
                      [
                        'Use ${ingredients[s.to]!.name.toLowerCase()}',
                        if (have(s.to)) ', which you have',
                        if (s.note.isNotEmpty) '. ${s.note}',
                      ].join(),
                      glyph: Glyph.swap,
                      onPressed: () => onSwap(s.to),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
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
    child: Text(text, style: anek(16.5, weight: 560, height: 1.32, color: color)),
  );
}
