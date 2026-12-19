import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../engine/commands.dart';
import '../engine/menu.dart';
import '../engine/session.dart';
import '../services/voice.dart';
import 'kitchen.dart';

/// Runs a cooking session against the clock and lets Alfredo speak and listen.
class Cooking extends ChangeNotifier {
  Cooking._(
    this._kitchen,
    this._speaker,
    this._listener,
    this.session,
    this.speed,
    int from,
  ) : _base = from,
      _began = _kitchen.now,
      startedAt = _kitchen.now.subtract(Duration(seconds: from)) {
    _listener.listening.addListener(notifyListeners);
    _timer = Timer.periodic(Duration(milliseconds: practice ? 100 : 250), (_) => _beat());
    if (!practice) unawaited(_awake(true));
    _beat();
  }

  factory Cooking.start(Kitchen k, {required Speaker speaker, required Microphone listener, int speed = 1}) =>
      Cooking._(
        k,
        speaker,
        listener,
        CookSession(menu: k.menu, burners: k.burners, plan: k.plan),
        speed,
        0,
      );

  /// Picks up a meal after the app was closed. The pans kept cooking, so the
  /// clock has moved on by the real time that passed.
  static Cooking? resume(Kitchen k, {required Speaker speaker, required Microphone listener}) {
    final saved = k.session;
    if (saved == null) return null;
    try {
      // For the people and the appetite it was started for.
      final Menu menu = k.menuFor(
        (saved['dishes']! as List).cast(),
        people: (saved['people'] as num?)?.toInt(),
        portion: (saved['portion'] as num?)?.toDouble(),
      );
      final session = CookSession.restore(
        (saved['session']! as Map).cast(),
        menu: menu,
        burners: (saved['burners']! as num).toInt(),
      );
      final at = DateTime.parse(saved['at']! as String);
      final away = k.now.difference(at).inSeconds;
      return Cooking._(k, speaker, listener, session, 1, session.now + (away > 0 ? away : 0));
    } catch (e) {
      debugPrint('Alfredo: the meal could not be picked up again. $e');
      k.saveSession(null);
      return null;
    }
  }

  final Kitchen _kitchen;
  final Speaker _speaker;
  final Microphone _listener;
  final CookSession session;

  /// 1 is real time. The practice run is 60: one minute each second.
  final int speed;
  bool get practice => speed != 1;

  final int _base;
  final DateTime _began;
  late final Timer _timer;
  int _savedAt = -999;

  /// Seconds since cooking started, with fractions, for smooth drawing.
  /// Taken from the wall clock, because a stopwatch sleeps when the phone does.
  double get seconds => _base + _kitchen.now.difference(_began).inMicroseconds / 1e6 * speed;

  /// The clock on the wall when cooking started.
  final DateTime startedAt;
  DateTime clockAt(int second) => startedAt.add(Duration(seconds: second));

  /// A line about what just changed, shown for a few seconds.
  String? notice;
  Timer? _noticeTimer;

  String? micProblem;
  String heard = '';

  bool get listening => _listener.listening.value;
  bool get speaks => _kitchen.speaks;

  static Future<void> _awake(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (_) {
      // Some browsers refuse. The screen then follows its own settings.
    }
  }

  void _beat() {
    final to = seconds.floor();
    if (practice && !session.paused) {
      // The practice run has a perfect cook: every step ends on time.
      for (var h = session.hands; h != null && h.end <= to + 1; h = session.hands) {
        _tell(session.tick(h.end - 1));
        _tell(session.done());
      }
    }
    _tell(session.tick(to));
    if (!practice && session.now - _savedAt > 10) _save();
    notifyListeners();
  }

  void _save() {
    if (practice || _over || session.finished) return;
    _savedAt = session.now;
    _kitchen.saveSession({
      'dishes': [for (final d in session.menu.dishes) d.id],
      'burners': session.burners,
      'people': session.menu.people,
      'portion': session.menu.portion,
      'at': _kitchen.now.toIso8601String(),
      'session': session.toJson(),
    });
  }

  void _tell(List<CookEvent> events) {
    final say = <String>[];
    for (final e in events) {
      switch (e) {
        case StepFinished(:final step):
          final dish = session.menu.dish(step.dish);
          if (step.isLast) {
            say.add('${dish.name} is ready.');
            _show('${dish.name} is ready');
          }
        case HandsNeeded(:final slot):
          final def = session.menu.def(slot.step);
          say.add('${def.title}. ${session.menu.instruction(slot.step)}');
        case ServingMoved(:final seconds):
          final m = (seconds.abs() / 60).round();
          if (m > 0) {
            _show('Serving moves ${m == 1 ? 'a minute' : '$m minutes'} ${seconds > 0 ? 'later' : 'earlier'}');
            if (seconds > 0) say.add('No problem. Everything else moves with you.');
          }
        case HandsFree(:final next):
          if (next != null) {
            final wait = next.start - session.now;
            if (wait >= 60) say.add('Your hands are free for ${spokenTime(wait)}.');
          }
        case MealReady():
          say.add('Everything is hot. Serve now.');
          if (!practice) {
            _over = true;
            _kitchen.saveSession(null);
          }
      }
    }
    if (say.isNotEmpty) _say(say.join(' '));
  }

  void _say(String text) {
    if (speaks && !practice) unawaited(_speaker.say(text));
  }

  void _show(String text) {
    notice = text;
    _noticeTimer?.cancel();
    _noticeTimer = Timer(const Duration(seconds: 4), () {
      notice = null;
      notifyListeners();
    });
  }

  void _act(List<CookEvent> events) {
    _tell(events);
    _save();
    notifyListeners();
  }

  void next() => _act(session.done());

  void repeat() {
    final h = session.hands;
    if (h == null) return howLong();
    unawaited(_speaker.say('${session.menu.def(h.step).title}. ${session.menu.instruction(h.step)}'));
  }

  /// "How long?" out loud and on screen.
  void howLong() {
    final h = session.hands;
    final left = session.plan.serveAt - session.now;
    final String text;
    if (h != null) {
      text = '${spokenTime(h.end - session.now)} for this. Ready in ${spokenTime(left)}.';
    } else if (session.next case final n?) {
      text = '${spokenTime(n.start - session.now)} until ${session.menu.def(n.step).title.toLowerCase()}. Ready in ${spokenTime(left)}.';
    } else {
      text = 'Ready in ${spokenTime(left)}.';
    }
    _show(text);
    unawaited(_speaker.say(text));
    notifyListeners();
  }

  void needMore([int minutes = 5]) {
    final before = session.plan.serveAt;
    _act(session.needMore(minutes * 60));
    if (session.plan.serveAt - before < 30) {
      _show('There was room for that. You are still on time');
      _say('Fine. There was room for that.');
      notifyListeners();
    }
  }

  void undo() => _act(session.undo());

  void pause() {
    session.pause();
    unawaited(_speaker.stop());
    notifyListeners();
  }

  void resumeCooking() => _act(session.resume());

  Future<void> toggleMic() async {
    if (listening) {
      await _listener.stop();
      heard = '';
      return;
    }
    micProblem = await _listener.start(_onWords);
    if (micProblem != null) _show(micProblem!);
    notifyListeners();
  }

  void _onWords(String words, bool done) {
    // Do not obey the sound of our own voice.
    if (_speaker.speaking) return;
    heard = words;
    if (done) {
      final c = parseCommand(words);
      if (c != null) {
        obey(c);
        heard = '';
      }
    }
    notifyListeners();
  }

  void obey(Command c) {
    switch (c) {
      case Next():
        if (session.paused) resumeCooking();
        next();
      case Repeat():
        repeat();
      case HowLong():
        howLong();
      case Pause():
        pause();
      case Resume():
        resumeCooking();
      case GoBack():
        undo();
      case NeedMore(:final minutes):
        needMore(minutes);
    }
  }

  void toggleVoice() {
    _kitchen.speaks = !_kitchen.speaks;
    if (!_kitchen.speaks) unawaited(_speaker.stop());
    notifyListeners();
  }

  /// Lets the table know there is, or is no longer, a meal on the stove.
  void refreshKitchen() {
    _save();
    _kitchen.touch();
  }

  /// Leave without finishing.
  void abandon() {
    if (practice) return;
    _over = true;
    _kitchen.saveSession(null);
  }

  bool _over = false;

  @override
  void dispose() {
    _timer.cancel();
    _noticeTimer?.cancel();
    _listener.listening.removeListener(notifyListeners);
    unawaited(_listener.stop());
    unawaited(_speaker.stop());
    if (!practice) unawaited(_awake(false));
    super.dispose();
  }
}

/// "7 minutes", "a minute and a half", "40 seconds".
String spokenTime(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  if (s < 55) return s <= 10 ? 'a few seconds' : '${(s / 10).round() * 10} seconds';
  if (s < 75) return 'a minute';
  if (s < 105) return 'a minute and a half';
  final m = (s / 60).round();
  if (m < 60) return '$m minutes';
  final h = m ~/ 60, rest = m % 60;
  final hours = h == 1 ? 'an hour' : '$h hours';
  return rest == 0 ? hours : '$hours and $rest minutes';
}
