import 'package:flutter/widgets.dart';

import '../data/kitchen_items.dart';
import '../engine/menu.dart';
import '../data/ingredients.dart';

/// "8:42" and "pm", or "20:42" and nothing, the way the phone is set.
(String, String) clockParts(BuildContext context, DateTime t) {
  final minutes = t.minute.toString().padLeft(2, '0');
  if (MediaQuery.alwaysUse24HourFormatOf(context)) return ('${t.hour.toString().padLeft(2, '0')}:$minutes', '');
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return ('$h:$minutes', t.hour < 12 ? 'am' : 'pm');
}

String clock(BuildContext context, DateTime t) {
  final (a, b) = clockParts(context, t);
  return b.isEmpty ? a : '$a $b';
}

/// What you call a meal at this hour.
String mealWord(DateTime t) => switch (t.hour) {
  >= 4 && < 11 => 'Breakfast',
  >= 11 && < 16 => 'Lunch',
  >= 16 && < 22 => 'Dinner',
  _ => 'Supper',
};

/// "4:05" for a countdown.
String countdown(int seconds) {
  final s = seconds.abs();
  if (s >= 3600) return '${s ~/ 3600}:${((s % 3600) ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// "9 min", "under a minute", "1 h 20".
String shortTime(int seconds) {
  if (seconds < 60) return 'under a min';
  final m = (seconds / 60).round();
  if (m < 60) return '$m min';
  return m % 60 == 0 ? '${m ~/ 60} h' : '${m ~/ 60} h ${m % 60}';
}

String minutes(int seconds) {
  final m = (seconds / 60).round();
  return m == 1 ? '1 minute' : '$m minutes';
}

String count(int n, String one, [String? many]) => n == 1 ? '1 $one' : '$n ${many ?? '${one}s'}';

/// "a, b and c".
String listed(Iterable<String> items) {
  final l = [...items];
  if (l.length < 2) return l.join();
  return '${l.sublist(0, l.length - 1).join(', ')} and ${l.last}';
}

/// "Use today", "2 days left", "3 days past its date".
String freshness(PantryItem p, DateTime now) {
  final d = p.daysLeft(now);
  return switch (d) {
    null => 'Keeps',
    < -1 => '${-d} days past its date',
    -1 => 'Best before yesterday',
    0 => 'Use today',
    1 => 'Use by tomorrow',
    _ => '$d days left',
  };
}

String amountOf(PantryItem p) {
  final i = ingredients[p.ingredient]!;
  return p.amount == null ? '' : formatAmount(p.amount!, i.unit);
}
