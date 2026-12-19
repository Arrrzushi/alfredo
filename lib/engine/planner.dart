/// The scheduler.
///
/// Takes steps from several dishes, a number of burners and one pair of hands,
/// and finds a timeline where every dish is done as close as possible to one
/// serving time. See the README for how it works.
library;

import 'dart:math' as math;

/// Long before any plan. Written out, because shifting a negative number gives
/// a positive one in a browser.
const _never = -1000000000;

/// Once you are cooking, a dish may wait this many seconds longer than planned.
/// Without it, being a few seconds late would turn the whole plan around.
const cookingLeeway = 120;

/// One step, already scaled to the number of people. Times are in seconds.
class PlanStep {
  const PlanStep({
    required this.dish,
    required this.id,
    required this.seconds,
    required this.hands,
    required this.burner,
    this.oven,
    required this.pan,
    required this.after,
    required this.holds,
    required this.isLast,
    required this.servedHot,
  });

  final String dish;
  final String id;
  final int seconds;
  final bool hands;
  final bool burner;

  /// Oven temperature while it runs, or null.
  final int? oven;
  final String pan;

  /// Keys of steps that must finish first.
  final List<String> after;

  /// Seconds the result can wait. Null means it keeps.
  final int? holds;

  /// The dish is ready when this step ends.
  final bool isLast;
  final bool servedHot;

  String get key => '$dish/$id';

  PlanStep changed({List<String>? after, int? oven}) => PlanStep(
    dish: dish,
    id: id,
    seconds: seconds,
    hands: hands,
    burner: burner,
    oven: oven ?? this.oven,
    pan: pan,
    after: after ?? this.after,
    holds: holds,
    isLast: isLast,
    servedHot: servedHot,
  );
}

/// Trays that fit in the oven at once, and how far their heat may differ.
const ovenShelves = 2;
const ovenSlack = 10;
bool sameHeat(int a, int b) => (a - b).abs() <= ovenSlack;

/// A step that has already started, or finished, in the real kitchen.
class StepRecord {
  const StepRecord({
    required this.start,
    required this.end,
    required this.done,
    this.burner,
  });

  final int start;

  /// Actual end when [done], otherwise the expected end.
  final int end;
  final bool done;
  final int? burner;

  Map<String, Object?> toJson() => {
    's': start,
    'e': end,
    'd': done,
    if (burner != null) 'b': burner,
  };

  static StepRecord fromJson(Map<String, Object?> j) => StepRecord(
    start: (j['s']! as num).toInt(),
    end: (j['e']! as num).toInt(),
    done: j['d']! as bool,
    burner: (j['b'] as num?)?.toInt(),
  );
}

/// A step with a place on the timeline.
class Slot {
  const Slot(this.step, this.start, this.end, {this.burner});

  final PlanStep step;
  final int start;
  final int end;

  /// 0-based burner, or null when the step is off the heat.
  final int? burner;

  Slot shifted(int by) => Slot(step, start + by, end + by, burner: burner);
}

/// Something that waits longer than it should in the best plan found.
class LongWait {
  const LongWait(this.step, this.waits, this.allowed);
  final PlanStep step;
  final int waits;
  final int allowed;
}

class Plan {
  Plan({required this.slots, required this.serveAt, required this.longWaits})
    : byKey = {for (final s in slots) s.step.key: s};

  /// Ordered by start time.
  final List<Slot> slots;
  final int serveAt;
  final List<LongWait> longWaits;
  final Map<String, Slot> byKey;

  int get start =>
      slots.isEmpty ? serveAt : slots.map((s) => s.start).reduce(math.min);

  int get length => serveAt - start;

  /// When each dish is done.
  Map<String, int> get finishes => {
    for (final s in slots)
      if (s.step.isLast) s.step.dish: s.end,
  };

  /// Seconds between the first and the last hot dish being ready.
  int get hotSpread {
    final ends = [
      for (final s in slots)
        if (s.step.isLast && s.step.servedHot) s.end,
    ];
    if (ends.length < 2) return 0;
    return ends.reduce(math.max) - ends.reduce(math.min);
  }
}

class _Block {
  _Block(this.steps, this.offsets);

  final List<PlanStep> steps;
  final List<int> offsets;
  final preds = <_Block>{};
  final succs = <_Block>{};

  int get length => offsets.last + steps.last.seconds;

  /// Longest chain of work from here to the end of the meal.
  int tail = 0;

  /// Earliest start allowed by steps that are already running or done.
  int ready = 0;

  /// Latest good start, because something running or done is waiting for it.
  int? cap;

  int start = 0;
  bool placed = false;

  int endOf(int i) => start + offsets[i] + steps[i].seconds;
}

class _Span {
  const _Span(this.start, this.end, [this.heat = 0]);
  final int start;
  final int end;

  /// Oven temperature, for spans in the oven.
  final int heat;
}

/// What is taken, and when.
class _Busy {
  _Busy() : hands = [], fire = [], oven = [];
  _Busy.of(_Busy o) : hands = [...o.hands], fire = [...o.fire], oven = [...o.oven];
  final List<_Span> hands;
  final List<_Span> fire;
  final List<_Span> oven;

  void take(PlanStep s, int from, int to) {
    if (s.hands) hands.add(_Span(from, to));
    if (s.burner) fire.add(_Span(from, to));
    if (s.oven != null) oven.add(_Span(from, to, s.oven!));
  }
}

class Planner {
  const Planner({this.tries = 500, this.seed = 7});

  final int tries;
  final int seed;

  /// Plans [steps] from [now] onwards.
  ///
  /// [records] holds steps that have started or finished. [serveNotBefore]
  /// keeps a promised serving time when there is slack. [keepOrderOf] makes the
  /// new plan stay close to the old one unless changing it is clearly better.
  Plan plan(
    List<PlanStep> steps, {
    required int burners,
    int now = 0,
    Map<String, StepRecord> records = const {},
    int? serveNotBefore,
    Plan? keepOrderOf,
  }) {
    assert(burners >= 1, 'Cooking needs at least one burner.');
    final byKey = {for (final s in steps) s.key: s};
    final pending = [
      for (final s in steps)
        if (!records.containsKey(s.key)) s,
    ];
    final blocks = _blocks(pending, byKey, records, now);

    final busy = _Busy();
    var fixedEnd = now;
    for (final e in records.entries) {
      final step = byKey[e.key];
      if (step == null || e.value.done) continue;
      final end = math.max(e.value.end, now);
      fixedEnd = math.max(fixedEnd, end);
      busy.take(step, math.min(e.value.start, now), end);
    }

    final random = math.Random(seed);
    double? bestCost;
    Map<_Block, int>? best;
    var bestServe = fixedEnd;
    Map<_Block, double>? bestPriority;

    void keepIfBetter(int serve, Map<_Block, double> priority, double bonus) {
      final cost = bonus * _cost(blocks, serve, now, records, byKey);
      if (bestCost != null && cost >= bestCost! - 1e-6) return;
      bestCost = cost;
      best = {for (final b in blocks) b: b.start};
      bestServe = serve;
      bestPriority = priority;
    }

    int lastEnd() => blocks.fold(
      math.max(fixedEnd, serveNotBefore ?? 0),
      (t, b) => math.max(t, b.start + b.length),
    );

    void consider(Map<_Block, double> priority, {bool shuffle = false, int slack = 0}) {
      var p = priority;
      for (var cycle = 0; cycle < 2; cycle++) {
        _forward(blocks, p, burners, busy);
        final serve = lastEnd() + slack;
        _backward(
          blocks,
          serve,
          burners,
          busy,
          jitter: shuffle ? random : null,
        );
        if (shuffle) _backward(blocks, serve, burners, busy);
        keepIfBetter(serve, p, 1);
        // Feed the squeezed plan back in: what starts first gets placed first.
        p = {for (final b in blocks) b: -b.start.toDouble()};
      }
    }

    if (blocks.isNotEmpty) {
      if (keepOrderOf != null) {
        // The old plan, with each step pushed back only as far as it must be.
        final old = {
          for (final b in blocks)
            b: (keepOrderOf.byKey[b.steps.first.key]?.start ?? now).toDouble(),
        };
        _forward(
          blocks,
          {for (final e in old.entries) e.key: -e.value},
          burners,
          busy,
          notBefore: old,
          inOrder: true,
        );
        final pushed = {for (final b in blocks) b: -b.start.toDouble()};
        // Changing a cook's plan has a price, so a new one must be clearly better.
        keepIfBetter(lastEnd(), pushed, .9);
        _backward(blocks, lastEnd(), burners, busy);
        keepIfBetter(lastEnd(), pushed, .93);
        // The same order again, closing up the gaps to win back lost time.
        _forward(blocks, {for (final e in old.entries) e.key: -e.value}, burners, busy, inOrder: true);
        final early = lastEnd();
        _backward(blocks, early, burners, busy);
        keepIfBetter(early, {for (final b in blocks) b: -b.start.toDouble()}, .9);
      }
      consider({for (final b in blocks) b: b.tail.toDouble()});
      for (var i = 0; i < tries; i++) {
        final from = i.isEven ? bestPriority! : null;
        consider(
          {
            for (final b in blocks)
              b: from == null
                  ? b.tail * (.35 + 1.3 * random.nextDouble())
                  : from[b]! + (random.nextDouble() - .5) * 1500,
          },
          shuffle: i % 3 != 0,
          // Serving a few minutes later can untangle the last steps.
          slack: i % 4 < 2 ? 0 : 60 * (1 + random.nextInt(6)),
        );
      }
      best!.forEach((b, start) => b.start = start);
      _prepEarly(
        blocks,
        burners,
        busy,
        cooking: records.isNotEmpty,
      );
    }

    return _finish(blocks, byKey, records, bestServe, burners, now);
  }

  /// Groups steps that must follow each other at once into rigid blocks.
  List<_Block> _blocks(
    List<PlanStep> pending,
    Map<String, PlanStep> byKey,
    Map<String, StepRecord> records,
    int now,
  ) {
    final next = <String, PlanStep>{};
    final glued = <String>{};
    for (final s in pending) {
      for (final p in s.after) {
        // A cook can get to a pan a minute late, so once cooking has begun only
        // what carries on by itself is tied to the step before it. Otherwise
        // blocks that fit like a jigsaw would fall apart over a few seconds.
        if (records.isNotEmpty && s.hands) continue;
        if (byKey[p]!.dish == s.dish && byKey[p]!.holds == 0 && !records.containsKey(p)) {
          assert(!next.containsKey(p), '$p is followed at once by two steps.');
          next[p] = s;
          glued.add(s.key);
        }
      }
    }
    final blocks = <_Block>[];
    final owner = <String, _Block>{};
    for (final s in pending) {
      if (glued.contains(s.key)) continue;
      final chain = <PlanStep>[s];
      final offsets = <int>[0];
      for (var n = next[s.key]; n != null; n = next[n.key]) {
        offsets.add(offsets.last + chain.last.seconds);
        chain.add(n);
      }
      final block = _Block(chain, offsets);
      blocks.add(block);
      for (final c in chain) {
        owner[c.key] = block;
      }
    }
    for (final b in blocks) {
      b.ready = now;
      for (var i = 0; i < b.steps.length; i++) {
        for (final p in b.steps[i].after) {
          final record = records[p];
          if (record != null) {
            final end = record.done ? record.end : math.max(record.end, now);
            b.ready = math.max(b.ready, end - b.offsets[i]);
            final holds = byKey[p]!.holds;
            if (holds != null && byKey[p]!.dish == b.steps[i].dish) {
              final cap = end + holds - b.offsets[i];
              b.cap = b.cap == null ? cap : math.min(b.cap!, cap);
            }
          } else if (owner[p] != b) {
            b.preds.add(owner[p]!);
            owner[p]!.succs.add(b);
          }
        }
      }
    }
    int tail(_Block b) {
      if (b.tail > 0) return b.tail;
      var longest = 0;
      for (final s in b.succs) {
        longest = math.max(longest, tail(s));
      }
      return b.tail = b.length + longest;
    }

    blocks.forEach(tail);
    return blocks;
  }

  int _readyTime(_Block b) {
    var t = b.ready;
    for (var i = 0; i < b.steps.length; i++) {
      for (final p in b.preds) {
        for (var j = 0; j < p.steps.length; j++) {
          if (b.steps[i].after.contains(p.steps[j].key)) {
            t = math.max(t, p.endOf(j) - b.offsets[i]);
          }
        }
      }
    }
    return t;
  }

  void _forward(
    List<_Block> blocks,
    Map<_Block, double> priority,
    int burners,
    _Busy fixed, {
    Map<_Block, double>? notBefore,
    bool inOrder = false,
  }) {
    final busy = _Busy.of(fixed);
    for (final b in blocks) {
      b.placed = false;
    }
    // Food that is already waiting on the heat goes first.
    // What is running out of time goes first, unless an order was asked for.
    double rank(_Block b) => (b.cap != null && !inOrder ? 1e7 - b.cap! : 0) + priority[b]!;
    for (var n = 0; n < blocks.length; n++) {
      _Block? pick;
      for (final b in blocks) {
        if (b.placed || b.preds.any((p) => !p.placed)) continue;
        if (pick == null || rank(b) > rank(pick)) pick = b;
      }
      final b = pick!;
      final from = math.max(_readyTime(b), notBefore?[b]?.toInt() ?? 0);
      b.start = _fitForward(b, from, burners, busy);
      b.placed = true;
      _reserve(b, busy);
    }
  }

  void _backward(
    List<_Block> blocks,
    int serve,
    int burners,
    _Busy fixed, {
    math.Random? jitter,
  }) {
    // Latest first. Who goes first gets the good place next to serving time,
    // so some tries shuffle the ones that end close together.
    final rank = {
      for (final b in blocks)
        b: b.start + b.length + (jitter == null ? 0 : jitter.nextInt(720)),
    };
    final order = [...blocks]
      ..sort((a, b) {
        final c = rank[b]!.compareTo(rank[a]!);
        return c != 0 ? c : b.start.compareTo(a.start);
      });
    for (final b in order) {
      var latest = serve - b.length;
      for (final s in b.succs) {
        for (var i = 0; i < s.steps.length; i++) {
          for (var j = 0; j < b.steps.length; j++) {
            if (s.steps[i].after.contains(b.steps[j].key)) {
              latest = math.min(
                latest,
                s.start + s.offsets[i] - b.offsets[j] - b.steps[j].seconds,
              );
            }
          }
        }
      }
      if (b.cap != null) latest = math.min(latest, b.cap!);
      if (latest <= b.start) continue;
      final busy = _Busy.of(fixed);
      for (final o in blocks) {
        if (o != b) _reserve(o, busy);
      }
      // Its current place always fits, so this never moves it earlier.
      b.start = math.max(b.start, _fitBack(b, latest, burners, busy));
    }
  }

  /// Chopping and soaking that keeps is pulled forward into idle hands, which
  /// leaves room for running late further on.
  void _prepEarly(
    List<_Block> blocks,
    int burners,
    _Busy fixed, {
    required bool cooking,
  }) {
    final order = [...blocks]..sort((a, b) => a.start.compareTo(b.start));
    final first = order.first.start;
    for (final b in order) {
      final last = b.steps.last;
      if (last.holds != null || b.steps.any((s) => s.burner || s.oven != null)) continue;
      final busy = _Busy.of(fixed);
      for (final o in blocks) {
        if (o != b) _reserve(o, busy);
      }
      var from = _readyTime(b);
      // Before cooking starts, never make the whole meal longer.
      if (!cooking) from = math.max(from, first);
      b.start = math.min(b.start, _fitForward(b, from, burners, busy));
    }
  }

  void _reserve(_Block b, _Busy busy) {
    for (var i = 0; i < b.steps.length; i++) {
      busy.take(b.steps[i], b.start + b.offsets[i], b.endOf(i));
    }
  }

  int _fitForward(
    _Block b,
    int from,
    int burners,
    _Busy busy,
  ) {
    var t = from;
    var moved = true;
    while (moved) {
      moved = false;
      for (var i = 0; i < b.steps.length; i++) {
        final step = b.steps[i];
        final s = t + b.offsets[i];
        final e = s + step.seconds;
        if (step.hands) {
          for (final r in busy.hands) {
            if (r.start < e && r.end > s) {
              t = r.end - b.offsets[i];
              moved = true;
              break;
            }
          }
          if (moved) break;
        }
        if (step.burner) {
          final crowd = _crowd(s, e, burners, busy.fire);
          if (crowd != null) {
            t = crowd.map((r) => r.end).reduce(math.min) - b.offsets[i];
            moved = true;
            break;
          }
        }
        if (step.oven != null) {
          final block = _ovenTaken(s, e, step.oven!, busy.oven);
          if (block != null) {
            t = block.map((r) => r.end).reduce(math.min) - b.offsets[i];
            moved = true;
            break;
          }
        }
      }
    }
    return t;
  }

  int _fitBack(
    _Block b,
    int from,
    int burners,
    _Busy busy,
  ) {
    var t = from;
    var moved = true;
    while (moved) {
      moved = false;
      for (var i = b.steps.length - 1; i >= 0; i--) {
        final step = b.steps[i];
        final s = t + b.offsets[i];
        final e = s + step.seconds;
        if (step.hands) {
          for (final r in busy.hands) {
            if (r.start < e && r.end > s) {
              t = r.start - b.offsets[i] - step.seconds;
              moved = true;
              break;
            }
          }
          if (moved) break;
        }
        if (step.burner) {
          final crowd = _crowd(s, e, burners, busy.fire);
          if (crowd != null) {
            t =
                crowd.map((r) => r.start).reduce(math.max) -
                b.offsets[i] -
                step.seconds;
            moved = true;
            break;
          }
        }
        if (step.oven != null) {
          final block = _ovenTaken(s, e, step.oven!, busy.oven);
          if (block != null) {
            t = block.map((r) => r.start).reduce(math.max) - b.offsets[i] - step.seconds;
            moved = true;
            break;
          }
        }
      }
    }
    return t;
  }

  /// What keeps a tray out of the oven in [s, e): one at another heat, or two
  /// at the same one.
  List<_Span>? _ovenTaken(int s, int e, int heat, List<_Span> oven) {
    for (final r in oven) {
      if (r.start < e && r.end > s && !sameHeat(r.heat, heat)) return [r];
    }
    return _crowd(s, e, ovenShelves, oven);
  }

  /// The pans that fill every burner at some moment in [s, e), or null.
  List<_Span>? _crowd(int s, int e, int burners, List<_Span> fire) {
    final over = [
      for (final r in fire)
        if (r.start < e && r.end > s) r,
    ];
    if (over.length < burners) return null;
    for (final at in [s, for (final r in over) math.max(s, r.start)]) {
      final here = [
        for (final r in over)
          if (r.start <= at && r.end > at) r,
      ];
      if (here.length >= burners) return here;
    }
    return null;
  }

  double _cost(
    List<_Block> blocks,
    int serve,
    int now,
    Map<String, StepRecord> records,
    Map<String, PlanStep> byKey,
  ) {
    var first = serve;
    var cost = 0.0;
    final leeway = records.isEmpty ? 0 : cookingLeeway;
    for (final b in blocks) {
      first = math.min(first, b.start);
      if (b.cap != null) cost += 12.0 * math.max(0, b.start - b.cap! - leeway);
      for (var i = 0; i < b.steps.length; i++) {
        final s = b.steps[i];
        if (s.isLast && s.servedHot) {
          final waits = serve - b.endOf(i);
          cost += .35 * waits;
          if (s.holds != null) cost += 12.0 * math.max(0, waits - s.holds! - leeway);
        }
      }
      for (final p in b.preds) {
        for (var i = 0; i < p.steps.length; i++) {
          final holds = p.steps[i].holds;
          // Only food waits. One dish waiting for another to leave the oven does not.
          if (holds == null || p.steps[i].dish != b.steps.first.dish) continue;
          for (var j = 0; j < b.steps.length; j++) {
            if (!b.steps[j].after.contains(p.steps[i].key)) continue;
            final waits = b.start + b.offsets[j] - p.endOf(i);
            cost += 12.0 * math.max(0, waits - holds - leeway);
          }
        }
      }
    }
    return cost + serve - (records.isEmpty ? first : now);
  }

  Plan _finish(
    List<_Block> blocks,
    Map<String, PlanStep> byKey,
    Map<String, StepRecord> records,
    int serve,
    int burners,
    int now,
  ) {
    final slots = <Slot>[
      for (final e in records.entries)
        if (byKey[e.key] case final step?)
          Slot(
            step,
            e.value.start,
            e.value.done ? e.value.end : math.max(e.value.end, now),
            burner: e.value.burner,
          ),
      for (final b in blocks)
        for (var i = 0; i < b.steps.length; i++)
          Slot(b.steps[i], b.start + b.offsets[i], b.endOf(i)),
    ];
    final placed = _assignBurners(slots, records, burners)
      ..sort((a, b) {
        final c = a.start.compareTo(b.start);
        return c != 0 ? c : a.end.compareTo(b.end);
      });

    final at = {for (final s in placed) s.step.key: s};
    final waits = <LongWait>[];
    final leeway = records.isEmpty ? 0 : cookingLeeway;
    for (final s in placed) {
      final holds = s.step.holds;
      if (holds == null) continue;
      if (s.step.isLast) {
        if (s.step.servedHot && serve - s.end > holds + leeway) {
          waits.add(LongWait(s.step, serve - s.end, holds));
        }
        continue;
      }
      for (final n in placed) {
        if (n.step.dish != s.step.dish || !n.step.after.contains(s.step.key)) continue;
        // What already happened cannot be planned better.
        if (records[n.step.key] != null) continue;
        final gap = at[n.step.key]!.start - s.end;
        if (gap > holds + leeway) waits.add(LongWait(s.step, gap, holds));
      }
    }
    return Plan(slots: placed, serveAt: serve, longWaits: waits);
  }

  /// Gives each pan a burner and keeps it there while it stays on the heat.
  List<Slot> _assignBurners(
    List<Slot> slots,
    Map<String, StepRecord> records,
    int burners,
  ) {
    final hot = [
      for (final s in slots)
        if (s.step.burner) s,
    ]..sort((a, b) => a.start.compareTo(b.start));
    final out = [
      for (final s in slots)
        if (!s.step.burner) s,
    ];
    final freeAt = List.filled(burners, _never);
    final home = <String, (int, int)>{};
    final fixed = [
      for (final s in hot)
        if (s.burner != null) s,
    ];
    for (final s in fixed) {
      if (s.burner! < burners) {
        freeAt[s.burner!] = math.max(freeAt[s.burner!], s.end);
        final pan = '${s.step.dish}/${s.step.pan}';
        if ((home[pan]?.$2 ?? _never) <= s.end) {
          home[pan] = (s.burner!, s.end);
        }
      }
      out.add(s);
    }
    var i = 0;
    final open = [
      for (final s in hot)
        if (s.burner == null) s,
    ];
    while (i < open.length) {
      // Everything that goes on the heat at this moment. Pans that are already
      // there keep their burner, the others take what is left.
      final at = open[i].start;
      final together = <Slot>[];
      while (i < open.length && open[i].start == at) {
        together.add(open[i++]);
      }
      String pan(Slot s) => '${s.step.dish}/${s.step.pan}';
      bool stays(Slot s) => home[pan(s)]?.$2 == at;
      for (final s in [...together.where(stays), ...together.where((s) => !stays(s))]) {
        final was = home[pan(s)]?.$1;
        final pick = was != null && freeAt[was] <= at
            ? was
            : freeAt.indexWhere((t) => t <= at);
        assert(pick >= 0, 'More pans than burners at $at.');
        freeAt[math.max(0, pick)] = s.end;
        home[pan(s)] = (math.max(0, pick), s.end);
        out.add(Slot(s.step, s.start, s.end, burner: math.max(0, pick)));
      }
    }
    return out;
  }
}
