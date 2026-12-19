import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/kitchen.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/stove.dart';
import '../words.dart';

/// When, for how many, and on how many burners.
void showTonight(BuildContext context) => showSheet<void>(context, (_) => const _Tonight());

class _Tonight extends StatelessWidget {
  const _Tonight();

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final at = k.serveAt;
    void move(int minutes) {
      var t = DateTime(at.year, at.month, at.day, at.hour, at.minute).add(Duration(minutes: minutes));
      // Land on quarter hours.
      final over = t.minute % 15;
      if (over != 0) t = t.add(Duration(minutes: minutes > 0 ? -over : 15 - over));
      k.wanted = t.isAfter(k.earliest) ? t : null;
    }

    final (time, half) = clockParts(context, at);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Row(
          title: '${mealWord(at)} at',
          note: k.wanted == null ? 'As soon as it can be ready' : 'Start at ${clock(context, k.startBy)}',
          child: StepDial(
            text: '$time${half.isEmpty ? '' : ' $half'}',
            what: 'time before you eat',
            less: k.wanted == null ? null : () => move(-15),
            more: () => move(15),
          ),
        ),
        _Row(
          title: 'People',
          note: 'Amounts and times follow',
          child: StepDial(
            text: '${k.people}',
            what: 'people',
            less: k.people > 1 ? () => k.people-- : null,
            more: k.people < 8 ? () => k.people++ : null,
          ),
        ),
        const SizedBox(height: 14),
        Text('Burners you can use', style: anek(19, weight: 680, width: 96)),
        const SizedBox(height: 10),
        StovePicker(value: k.burners, onChanged: (n) => k.burners = n),
        const SizedBox(height: 18),
        Text(
          'That makes ${minutes(k.plan.length)} of cooking, with everything hot within ${minutes(math.max(60, k.plan.hotSpread))}.',
          style: anek(17, color: Tone.wet),
        ),
        const SizedBox(height: 16),
        MainButton('Done', onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.title, required this.note, required this.child});
  final String title;
  final String note;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Tone.steel, width: 2))),
    child: LayoutBuilder(
      builder: (context, box) {
        final words = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: anek(19, weight: 680, width: 96)),
            Text(note, style: anek(15, height: 1.2, color: Tone.wet)),
          ],
        );
        // Large text needs the dial on a line of its own.
        if (MediaQuery.textScalerOf(context).scale(10) > 12) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [words, child]);
        }
        return Row(children: [Expanded(child: words), const SizedBox(width: 8), child]);
      },
    ),
  );
}
