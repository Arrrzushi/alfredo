/// Cooking in real time.
///
/// The session follows the plan, starts what is due, ends what cooks by
/// itself, and plans the rest again whenever the kitchen disagrees with it.
library;

import 'dart:math' as math;

import 'dish.dart';
import 'menu.dart';
import 'planner.dart';

sealed class CookEvent {
  const CookEvent();
}

/// Your hands are needed now.
class HandsNeeded extends CookEvent {
  const HandsNeeded(this.slot);
  final Slot slot;
}

/// Something finished by itself.
class StepFinished extends CookEvent {
  const StepFinished(this.step);
  final PlanStep step;
}

/// Serving moved by [seconds] (later is positive).
class ServingMoved extends CookEvent {
  const ServingMoved(this.seconds);
  final int seconds;
}

/// Nothing to do with your hands until [next].
class HandsFree extends CookEvent {
  const HandsFree(this.next);
  final Slot? next;
}

class MealReady extends CookEvent {
  const MealReady();
}

class CookSession {
  CookSession({
    required this.menu,
    required this.burners,
    required Plan plan,
    this.planner = const Planner(tries: 200),
  }) : _plan = _fromZero(plan) {
    promised = _plan.serveAt;
    _aim = promised;
    _told = promised;
  }

  CookSession._restored(this.menu, this.burners, this._plan, this.planner);

  static Plan _fromZero(Plan p) => Plan(
    slots: [for (final s in p.slots) s.shifted(-p.start)],
    serveAt: p.serveAt - p.start,
    longWaits: p.longWaits,
  );

  final Menu menu;
  final int burners;
  final Planner planner;

  Plan _plan;
  Plan get plan => _plan;

  /// The first serving time we gave.
  late int promised;

  /// The time we still try to make. Later than [promised] only when the cook
  /// asked for that, so lost minutes can be won back.
  late int _aim;

  /// The serving time the cook last heard from us.
  late int _told;

  final records = <String, StepRecord>{};
  final _history = <Map<String, StepRecord>>[];
  final _events = <CookEvent>[];
  int _now = 0;
  int get now => _now;
  bool _paused = false;
  bool get paused => _paused;
  bool _announcedFree = false;

  /// When each hands-on step should be done: the planned time, plus what the
  /// cook asked for.
  final _due = <String, int>{};

  /// Seconds past the time the current hands-on step was due. Negative while
  /// there is time left.
  int get over {
    final h = hands;
    return h == null ? 0 : _now - (_due[h.step.key] ?? h.start + h.step.seconds);
  }

  /// Extra time on a hands-on step before the plan is worked out again.
  static const grace = 30;

  bool get finished => records.length == menu.steps.length && records.values.every((r) => r.done);

  /// When the last dish was done. Only meaningful once [finished].
  int get finishedAt => records.values.map((r) => r.end).fold(0, math.max);

  /// What your hands are on.
  Slot? get hands => _active((s) => s.hands).firstOrNull;

  /// What cooks by itself, soonest to finish first.
  List<Slot> get alone => _active((s) => !s.hands)..sort((a, b) => a.end.compareTo(b.end));

  List<Slot> _active(bool Function(PlanStep) test) => [
    for (final s in _plan.slots)
      if (records[s.step.key] case final r? when !r.done && test(s.step)) s,
  ];

  /// The next thing your hands have to do, after the current one.
  Slot? get next => _plan.slots.where((s) => s.step.hands && !records.containsKey(s.step.key)).firstOrNull;

  /// What is in the oven now.
  List<Slot> get inOven => _active((s) => s.oven != null);

  /// What is on each burner now, or null.
  List<Slot?> get onBurners {
    final out = List<Slot?>.filled(burners, null);
    for (final s in _active((s) => s.burner)) {
      if (s.burner != null) out[s.burner!] = s;
    }
    return out;
  }

  /// Moves the clock on. Call it often, with seconds since cooking started.
  List<CookEvent> tick(int now) {
    if (now < _now) now = _now;
    final since = now - _now;
    if (_paused && since > 0) {
      // Your hands stopped. The pans did not.
      final h = hands;
      if (h != null) {
        final r = records[h.step.key]!;
        records[h.step.key] = StepRecord(start: r.start, end: r.end + since, done: false, burner: r.burner);
        _due[h.step.key] = (_due[h.step.key] ?? r.end) + since;
      }
    }
    _now = now;

    var replan = false;
    var changed = true;
    while (changed) {
      changed = false;
      for (final s in alone) {
        final r = records[s.step.key]!;
        if (r.end <= now) {
          records[s.step.key] = StepRecord(start: r.start, end: r.end, done: true, burner: r.burner);
          _events.add(StepFinished(s.step));
          changed = true;
        }
      }
      for (final s in _plan.slots) {
        if (records.containsKey(s.step.key) || s.start > now) continue;
        if (!_ready(s.step)) continue;
        if (s.step.hands) {
          if (_paused || hands != null) continue;
          _begin(s, now);
          _events.add(HandsNeeded(s));
          _announcedFree = false;
        } else {
          // It really started when the step before it ended.
          _begin(s, math.max(s.start, _readyAt(s.step)));
        }
        changed = true;
      }
    }

    final h = hands;
    if (!_paused && h != null && records[h.step.key]!.end <= now) {
      final r = records[h.step.key]!;
      records[h.step.key] = StepRecord(start: r.start, end: now + grace, done: false, burner: r.burner);
      replan = true;
    }
    if (_paused && since > 0 && _plan.slots.any((s) => !records.containsKey(s.step.key) && s.start <= now)) {
      replan = true;
    }
    // A step that should have started is blocked, so the plan is out of date.
    if (!_paused && _plan.slots.any((s) => !records.containsKey(s.step.key) && s.start < now - 2)) {
      replan = true;
    }
    if (replan) _replan();

    if (hands == null && !_announcedFree && !finished && !_paused) {
      _announcedFree = true;
      _events.add(HandsFree(next));
    }
    if (finished && !_saidReady) {
      _saidReady = true;
      _events.add(const MealReady());
    }
    return _drain();
  }

  bool _saidReady = false;

  bool _ready(PlanStep s) {
    if (!s.after.every((p) => records[p]?.done ?? false)) return false;
    if (s.oven case final heat?) {
      final inside = _active((o) => o.oven != null);
      if (inside.length >= ovenShelves || inside.any((o) => !sameHeat(o.step.oven!, heat))) return false;
    }
    return !s.burner || _active((o) => o.burner).length < burners;
  }

  int _readyAt(PlanStep s) => s.after.map((p) => records[p]!.end).fold(0, math.max);

  void _begin(Slot s, int at) {
    int? burner = s.burner;
    if (s.step.burner) {
      final busy = {for (final o in _active((o) => o.burner)) records[o.step.key]!.burner};
      if (burner == null || busy.contains(burner)) {
        burner = [for (var i = 0; i < burners; i++) i].firstWhere((i) => !busy.contains(i), orElse: () => 0);
      }
    }
    records[s.step.key] = StepRecord(start: at, end: at + s.step.seconds, done: false, burner: burner);
    if (s.step.hands) _due[s.step.key] = at + s.step.seconds;
  }

  void _replan({int? target}) {
    if (target != null) _aim = target;
    _plan = planner.plan(
      menu.steps,
      burners: burners,
      now: _now,
      records: records,
      serveNotBefore: math.max(_aim, _now),
      keepOrderOf: _plan,
    );
    // Only a move of a minute or more is worth a word.
    final moved = _plan.serveAt - _told;
    if (moved.abs() >= 60) {
      _events.add(ServingMoved(moved));
      _told = _plan.serveAt;
    }
  }

  void _remember() {
    _history.add(Map.of(records));
    if (_history.length > 30) _history.removeAt(0);
  }

  /// "Done" or "next": the step in your hands is finished.
  List<CookEvent> done() {
    final h = hands;
    if (h == null) return startNext();
    _remember();
    final r = records[h.step.key]!;
    records[h.step.key] = StepRecord(start: r.start, end: _now, done: true, burner: r.burner);
    if ((_now - h.end).abs() > 1) _replan();
    return tick(_now);
  }

  /// True when the next hands-on step could begin before its planned time.
  bool get canStartNext {
    final n = next;
    return hands == null && !_paused && n != null && _ready(n.step);
  }

  /// Begins the next hands-on step ahead of time.
  List<CookEvent> startNext() {
    final n = next;
    if (n == null || !canStartNext) return _drain();
    _remember();
    _begin(n, _now);
    _announcedFree = false;
    _events.add(HandsNeeded(n));
    _replan();
    return tick(_now);
  }

  /// "I need five more minutes."
  List<CookEvent> needMore(int seconds) {
    final h = hands;
    if (h != null) {
      final r = records[h.step.key]!;
      records[h.step.key] = StepRecord(start: r.start, end: math.max(r.end, _now) + seconds, done: false, burner: r.burner);
      _due[h.step.key] = math.max(r.end, _now) + seconds;
      _replan();
    } else {
      // Nothing in your hands: the next thing starts that much later.
      _replan(target: _plan.serveAt + seconds);
    }
    return tick(_now);
  }

  bool get canUndo => _history.isNotEmpty;

  /// Takes back the last "done". Wet fingers hit the wrong thing.
  List<CookEvent> undo() {
    if (_history.isEmpty) return _drain();
    records
      ..clear()
      ..addAll(_history.removeLast());
    final h = hands;
    if (h != null && records[h.step.key]!.end <= _now) {
      final r = records[h.step.key]!;
      records[h.step.key] = StepRecord(start: r.start, end: _now + grace, done: false, burner: r.burner);
    }
    _saidReady = false;
    _replan();
    final again = hands;
    if (again != null) _events.add(HandsNeeded(again));
    return tick(_now);
  }

  void pause() => _paused = true;

  List<CookEvent> resume() {
    _paused = false;
    _replan();
    return tick(_now);
  }

  List<CookEvent> _drain() {
    final out = [..._events];
    _events.clear();
    return out;
  }

  // ---- How a dish is coming along ----------------------------------------

  Iterable<Slot> _of(String dish) => _plan.slots.where((s) => s.step.dish == dish);

  /// 0 to 1, by time spent.
  double progress(String dish) {
    var done = 0.0;
    var total = 0.0;
    for (final s in _of(dish)) {
      total += s.step.seconds;
      final r = records[s.step.key];
      if (r == null) continue;
      done += r.done
          ? s.step.seconds
          : s.step.seconds * ((_now - r.start) / math.max(1, r.end - r.start)).clamp(0, 1);
    }
    return total == 0 ? 0 : done / total;
  }

  bool isReady(String dish) => _of(dish).every((s) => records[s.step.key]?.done ?? false);

  /// 0 cold to 1 steaming. Fades slowly once a dish is off the heat.
  double heat(String dish) {
    if (!_of(dish).first.step.servedHot) return 0;
    var onHeat = false;
    int? off;
    for (final s in _of(dish)) {
      final r = records[s.step.key];
      if (r == null || !(s.step.burner || s.step.oven != null && s.step.id != ovenHot && s.step.id != ovenOn)) continue;
      if (!r.done) onHeat = true;
      off = math.max(off ?? 0, r.end);
    }
    if (onHeat) return (.35 + progress(dish)).clamp(0, 1);
    if (off == null) return 0;
    return (1 - (_now - off) / (60 * 60)).clamp(.45, 1) * (.35 + progress(dish)).clamp(0, 1);
  }

  /// Real minutes between the first and last hot dish being ready.
  int get actualSpread {
    final ends = [
      for (final s in menu.steps)
        if (s.isLast && s.servedHot) ?records[s.key]?.end,
    ];
    if (ends.length < 2) return 0;
    return ends.reduce(math.max) - ends.reduce(math.min);
  }

  // ---- Surviving a restart -------------------------------------------------

  Map<String, Object?> toJson() => {
    'now': _now,
    'promised': promised,
    'aim': _aim,
    'paused': _paused,
    'records': {for (final e in records.entries) e.key: e.value.toJson()},
    'due': _due,
    'order': {for (final s in _plan.slots) s.step.key: s.start},
  };

  static CookSession restore(
    Map<String, Object?> j, {
    required Menu menu,
    required int burners,
    Planner planner = const Planner(tries: 200),
  }) {
    final records = {
      for (final e in (j['records']! as Map).entries)
        e.key as String: StepRecord.fromJson((e.value as Map).cast()),
    };
    final order = (j['order']! as Map).cast<String, num>();
    final now = (j['now']! as num).toInt();
    final previous = Plan(
      slots: [for (final s in menu.steps) Slot(s, order[s.key]?.toInt() ?? now, 0)],
      serveAt: 0,
      longWaits: const [],
    );
    final plan = planner.plan(
      menu.steps,
      burners: burners,
      now: now,
      records: records,
      serveNotBefore: ((j['aim'] ?? j['promised'])! as num).toInt(),
      keepOrderOf: previous,
    );
    return CookSession._restored(menu, burners, plan, planner)
      ..records.addAll(records)
      .._due.addAll(((j['due'] as Map?) ?? const {}).cast<String, num>().map((k, v) => MapEntry(k, v.toInt())))
      .._now = now
      .._paused = j['paused']! as bool
      ..promised = (j['promised']! as num).toInt()
      .._told = plan.serveAt
      .._aim = ((j['aim'] ?? j['promised'])! as num).toInt();
  }
}
