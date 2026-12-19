import 'package:flutter/foundation.dart';

import '../data/ingredients.dart';
import '../engine/dish.dart';
import '../engine/menu.dart';
import '../services/assistant.dart';
import 'cooking.dart';
import 'kitchen.dart';

/// A question Alfredo answers from the kitchen and the plan, without a network.
enum LocalQuestion {
  useFirst('What should I use up first?'),
  tonight('What can I make tonight?'),
  missing('What is missing for this meal?'),
  why('Why this order?');

  const LocalQuestion(this.text);
  final String text;
}

class TalkLine {
  const TalkLine(this.text, {required this.mine, this.local = false, this.problem = false, this.photo});
  final String text;
  final bool mine;

  /// Worked out on this device, not by AI.
  final bool local;
  final bool problem;
  final Uint8List? photo;
}

class Talk extends ChangeNotifier {
  Talk(this._kitchen, this._assistant);

  final Kitchen _kitchen;
  final Assistant _assistant;
  final lines = <TalkLine>[];
  bool busy = false;
  bool _gone = false;

  bool get canChat => _assistant.available;
  bool get seesPhotos => _assistant.seesPhotos;
  String get who => _assistant.who;

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }

  void askLocal(LocalQuestion q) {
    lines
      ..add(TalkLine(q.text, mine: true, local: true))
      ..add(TalkLine(answer(q, _kitchen), mine: false, local: true));
    notifyListeners();
  }

  /// Returns the answer, so it can be read aloud, or null when it failed.
  Future<String?> ask(String text, {Uint8List? photo, Cooking? cooking}) async {
    final question = text.trim();
    if ((question.isEmpty && photo == null) || busy) return null;
    lines.add(TalkLine(question, mine: true, photo: photo));
    busy = true;
    notifyListeners();
    try {
      // Recent talk only, and only the last photo: pictures are heavy.
      final recent = [for (final l in lines) if (!l.problem && !l.local) l];
      final turns = recent.skip(recent.length > 12 ? recent.length - 12 : 0).toList();
      while (turns.isNotEmpty && !turns.first.mine) {
        turns.removeAt(0);
      }
      final lastPhoto = turns.lastIndexWhere((l) => l.photo != null);
      final reply = await _assistant.ask(
        [for (final (i, l) in turns.indexed) ChatTurn(l.text, mine: l.mine, photo: i == lastPhoto ? l.photo : null)],
        kitchen: describeKitchen(_kitchen, cooking),
      );
      if (_gone) return null;
      lines.add(TalkLine(reply, mine: false));
      return reply;
    } on AssistantProblem catch (e) {
      if (!_gone) lines.add(TalkLine(e.message, mine: false, problem: true));
      return null;
    } finally {
      if (!_gone) {
        busy = false;
        notifyListeners();
      }
    }
  }
}

String _join(Iterable<String> items) {
  final l = [...items];
  return l.length < 2 ? l.join() : '${l.sublist(0, l.length - 1).join(', ')} and ${l.last}';
}

String answer(LocalQuestion q, Kitchen k) {
  switch (q) {
    case LocalQuestion.useFirst:
      final soon = k.useSoon;
      if (k.pantry.isEmpty) return 'The kitchen is empty, so I cannot tell. Add what you have and I will keep an eye on it.';
      if (soon.isEmpty) return 'Nothing is in a hurry. Everything you have keeps for more than three days.';
      final names = [for (final p in soon.take(3)) ingredients[p.ingredient]!.name.toLowerCase()];
      final first = soon.first.ingredient;
      final uses = k.canMake.where((t) => t.$1.needs.any((n) => n.ingredient == first)).firstOrNull;
      return 'Use the ${_join(names)} first.${uses == null ? '' : ' ${uses.$1.name} would take care of the ${names.first}.'}';
    case LocalQuestion.tonight:
      final rows = k.canMake;
      final ready = [for (final t in rows) if (t.$2.isEmpty) inLine(t.$1.name)];
      if (k.pantry.isEmpty) return 'The kitchen is empty, so I can only guess. Add what you have first.';
      if (ready.isNotEmpty) return 'You have everything for ${ready.length > 5 ? '${ready.take(4).join(', ')} and ${ready.length - 4} more dishes' : _join(ready)}.';
      final (d, missing) = rows.first;
      return 'Nothing is complete, but ${inLine(d.name)} is close. You only need ${_join([for (final m in missing.take(4)) m.ingredient.name.toLowerCase()])}${missing.length > 4 ? ' and ${missing.length - 4} more' : ''}.';
    case LocalQuestion.missing:
      if (k.chosen.isEmpty) return 'There is nothing on the table yet.';
      final m = k.shopping;
      return m.isEmpty ? 'Nothing. You can start.' : 'You need ${_join([for (final x in m) x.text.toLowerCase().replaceFirst(',', '')])}.';
    case LocalQuestion.why:
      if (k.chosen.isEmpty) return 'Put something on the table and I will work out an order.';
      final plan = k.plan;
      final first = plan.slots.firstWhere((s) => s.step.hands);
      final last = plan.slots.lastWhere((s) => s.step.isLast && s.step.hands, orElse: () => plan.slots.last);
      final longest = plan.slots.where((s) => !s.step.hands).fold(plan.slots.first, (a, b) => b.end - b.start > a.end - a.start ? b : a);
      return 'I start from the moment you eat and work backwards. ${k.menu.dish(first.step.dish).name} goes first because it needs the longest run-up. '
          'While ${k.menu.def(longest.step).title.toLowerCase()}, your hands are free for other things. '
          '${k.menu.dish(last.step.dish).name} is finished last, so it reaches the plate at its best.';
  }
}

/// What the AI is told about the kitchen. Food, pans and times, nothing else.
String describeKitchen(Kitchen k, Cooking? cooking) {
  final b = StringBuffer()
    ..writeln('People: ${k.people}. Burners: ${k.burners}.')
    ..writeln('On the table: ${k.chosen.isEmpty ? 'nothing yet' : [for (final d in k.chosen) d.name].join(', ')}.')
    ..writeln(
      'In the kitchen: ${k.pantry.isEmpty ? 'not filled in' : [for (final p in k.pantry) '${ingredients[p.ingredient]!.name}${p.amount == null ? '' : ' ${formatAmount(p.amount!, ingredients[p.ingredient]!.unit)}'}${p.daysLeft(k.now) == null ? '' : ' (${p.daysLeft(k.now)} days left)'}'].join(', ')}.',
    );
  if (cooking != null) {
    final s = cooking.session;
    final h = s.hands;
    if (h != null) b.writeln('In their hands now: ${s.menu.def(h.step).title}. ${s.menu.instruction(h.step)} ${spokenTime(h.end - s.now)} left.');
    for (final a in s.alone) {
      b.writeln('By itself: ${s.menu.dish(a.step.dish).name}, ${s.menu.def(a.step).title}, ${spokenTime(a.end - s.now)} left.');
    }
    if (s.next case final n?) b.writeln('Next: ${s.menu.def(n.step).title} in ${spokenTime(n.start - s.now)}.');
    b.writeln('Serving in ${spokenTime(s.plan.serveAt - s.now)}.');
  }
  return b.toString();
}
