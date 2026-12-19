/// The gate between a language model and the stove.
///
/// A model answers with JSON. This file reads it, repairs what can be repaired
/// and refuses the rest. What comes out is a [Dish] the planner can schedule on
/// any number of burners, with safe temperatures and honest allergens. Nothing
/// here trusts the answer, and nothing here needs a network.
library;

import 'dart:convert';
import 'dart:math' as math;

import '../engine/dish.dart';
import '../engine/measure.dart';
import '../engine/menu.dart';
import '../engine/planner.dart';
import 'ingredients.dart';
import 'looks.dart';

sealed class Verdict {
  const Verdict();
}

class Good extends Verdict {
  const Good(this.dish, this.learned, this.fixed);
  final Dish dish;

  /// Ingredients Alfredo did not know before this recipe.
  final List<Ingredient> learned;

  /// What had to be put right, in plain words.
  final List<String> fixed;
}

class Refused extends Verdict {
  const Refused(this.why);

  /// Said to the cook, and to the model when it gets a second try.
  final String why;
}

/// What the cook will not or must not eat.
class Limits {
  const Limits({this.diet = Diet.anything, this.avoid = const {}});
  final Diet diet;
  final Set<Holds> avoid;
}

Verdict checkRecipe(String answer, {Limits limits = const Limits(), String ownId = ''}) {
  final json = _read(answer);
  if (json == null) return const Refused('The answer was not a recipe Alfredo can read.');
  try {
    return _Checker(json, limits, ownId).run();
  } on _No catch (no) {
    return Refused(no.why);
  } catch (_) {
    // A shape nobody thought of. It must not get any further.
    return const Refused('The recipe came back broken.');
  }
}

class _No implements Exception {
  const _No(this.why);
  final String why;
}

/// Finds the object in the answer: in code fences, after a chat line, or
/// wrapped as {"recipe": {...}}.
Map<String, Object?>? _read(String answer) {
  if (answer.length > 60000) return null;
  final from = answer.indexOf('{');
  final to = answer.lastIndexOf('}');
  if (from < 0 || to <= from) return null;
  final body = answer.substring(from, to + 1);
  Object? parsed;
  for (final s in [body, body.replaceAll(RegExp(r',(\s*[}\]])'), r'$1').replaceAllMapped(RegExp(r',(\s*[}\]])'), (m) => m[1]!)]) {
    try {
      parsed = jsonDecode(s);
      break;
    } on FormatException {
      continue;
    }
  }
  if (parsed is! Map) return null;
  var map = parsed.cast<String, Object?>();
  for (final key in ['recipe', 'dish', 'result', 'data']) {
    if (!map.containsKey('steps') && map[key] is Map) map = (map[key]! as Map).cast<String, Object?>();
  }
  return map;
}

/// A step while it is being put right.
class _Step {
  _Step(this.id, this.title, this.say);
  String id;
  String title;
  String say;
  double minutes = 1;
  double perPerson = 0;
  bool hands = true;
  bool burner = false;
  int? oven;
  String pan = 'main';
  List<String> after = [];
  double? holds;
  bool get heated => burner || oven != null;

  StepDef get done => StepDef(id, title: title, say: say, minutes: minutes, perPerson: perPerson, hands: hands, burner: burner, oven: oven, pan: pan, after: after, holds: holds);
}

class _Checker {
  _Checker(this.json, this.limits, this.ownId);
  final Map<String, Object?> json;
  final Limits limits;
  final String ownId;
  final fixed = <String>[];
  final learned = <Ingredient>[];
  final byName = <String, String>{};
  final local = <String, Ingredient>{};
  var steps = <_Step>[];

  Ingredient known(String id) => local[id] ?? ingredients[id]!;

  Good run() {
    final name = _likeTheRest(_text(json['name'] ?? json['title'], 44));
    if (name.length < 2) throw const _No('The recipe had no name.');
    final needs = _needs();
    final contains = {
      for (final n in needs) ...known(n.ingredient).contains,
      for (final c in _list(json['contains'])) ?_pick(Holds.values, c),
    };
    _allowed(contains, needs);

    _readSteps();
    String? ahead = _orNull(_text(json['ahead'], 160));
    ahead = _dayBefore() ?? ahead;
    _noPreheat();
    _order();
    _times();
    _ovenHeat();
    _handsFirst();
    _waits(contains);
    _order();
    _holdsOnce();
    _words(needs);
    _safe(contains, needs);

    final cold = json['cold'] == true && !(steps.last.heated);
    final last = steps.last;
    last.holds = (last.holds ?? (cold ? 60 : 15)).clamp(cold ? 5 : 4, cold ? 720 : 60).toDouble();

    final slug = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    final course = _pick(Course.values, json['course']) ?? Course.main;
    final dish = Dish(
      id: ownId.isEmpty ? 'own_$slug' : ownId,
      name: name,
      cuisine: _pick(Cuisine.values, json['cuisine']) ?? Cuisine.european,
      course: course,
      moods: {for (final m in _list(json['moods'])) ?_pick(Mood.values, m)},
      served: _text(json['served'] ?? json['description'], 70),
      ware: _pick(Ware.values, json['ware']) ?? Ware.plate,
      look: readLook(json['look'], name: name, ingredients: [for (final n in needs) known(n.ingredient)], course: course),
      needs: needs,
      steps: [for (final s in steps) s.done],
      cold: cold,
      ahead: ahead,
      own: true,
      alsoContains: contains,
    );
    _dryRun(dish);
    return Good(dish, learned, fixed);
  }

  // ---- Small readers --------------------------------------------------------

  static List<Object?> _list(Object? o) => o is List ? o : const [];
  static String? _orNull(String s) => s.isEmpty ? null : s;

  static T? _pick<T extends Enum>(List<T> all, Object? o) {
    if (o is! String) return null;
    final want = o.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
    for (final v in all) {
      if (v.name.toLowerCase() == want) return v;
    }
    return null;
  }

  static double? _number(Object? o) {
    if (o is num) return o.isFinite ? o.toDouble() : null;
    if (o is String) return takeNumber(o).$1;
    return null;
  }

  /// Plain words only: no markup, links, emoji or long dashes, and not endless.
  static String _text(Object? o, int max) {
    if (o is! String) return '';
    var s = o
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'https?://\S+|www\.\S+'), '')
        .replaceAll(RegExp(r'\s*[\u2014\u2013]\s*(?!\d)'), ', ')
        .replaceAll(RegExp(r'[\u2014\u2013]'), '-')
        .replaceAll(RegExp('[*_`#\u200b\ufeff]'), '')
        .replaceAll(RegExp(r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}]', unicode: true), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[\s,;:]+|[\s,;]+$'), '')
        .trim();
    if (s.length > max) {
      final cut = s.substring(0, max);
      final stop = cut.lastIndexOf(RegExp('[.!?] '));
      s = stop > max * .5 ? cut.substring(0, stop + 1) : cut.substring(0, math.max(cut.lastIndexOf(' '), max ~/ 2));
    }
    return s;
  }

  // ---- Ingredients ----------------------------------------------------------

  List<Need> _needs() {
    final list = _list(json['ingredients'] ?? json['needs']);
    if (list.length < 2) throw const _No('The recipe had no real list of ingredients.');
    if (list.length > 30) throw const _No('The recipe needed more than thirty ingredients.');
    final serves = (_number(json['serves']) ?? 4).clamp(1, 24);
    final scale = Dish.baseServings / serves;
    final out = <String, Need>{};
    for (final o in list) {
      final m = o is Map ? o.cast<String, Object?>() : {'name': o};
      var raw = _text(m['name'] ?? m['ingredient'], 60).replaceAll(RegExp(r'[{}]'), '');
      var amount = _number(m['amount'] ?? m['quantity']);
      var unit = readUnit('${m['unit'] ?? ''}') ?? '';
      if (m['amount'] == null && raw.isNotEmpty) {
        // "200 g rice" all in one string.
        final (n, rest) = takeNumber(raw);
        final (u, name) = takeUnit(rest);
        if (n != null) (amount, unit, raw) = (n, u ?? '', name);
      }
      if (raw.isEmpty) continue;
      if (RegExp(r'^(tap |cold |warm |hot |boiling |ice )?(water|ice|ice cubes)$', caseSensitive: false).hasMatch(raw)) continue;
      var i = exactIngredient(raw);
      double? value;
      if (i != null) value = convert(amount ?? 0, unit, i);
      if (i == null || value == null && amount != null && amount > 0 && !i.basic) {
        // New to Alfredo, or measured in a way that does not fit what it knows.
        final kept = switch (unit) { 'kg' || 'oz' || 'lb' || 'handful' => 'g', 'l' || 'cup' || 'bottle' => 'ml', 'g' || 'ml' || 'tsp' || 'tbsp' => unit, 'pinch' => 'tsp', _ => '' };
        final fresh = inventIngredient(raw, unit: kept, contains: i?.contains ?? const {});
        value = convert(amount ?? 0, unit, fresh) ?? amount;
        if (!learned.any((l) => l.id == fresh.id)) learned.add(fresh);
        local[fresh.id] = fresh;
        i = fresh;
      }
      if (value == null || value <= 0) value = i.basic || i.unit == 'tsp' ? 1 : i.unit.isEmpty ? 1 : null;
      if (value == null) {
        fixed.add('Left out ${i.name.toLowerCase()}, it had no amount.');
        continue;
      }
      value *= scale;
      final most = switch (i.unit) { 'g' || 'ml' => 4000.0, 'tsp' => i.id == 'salt' ? 3.0 : 12.0, 'tbsp' => 16.0, _ => 40.0 };
      if (value > most) {
        fixed.add('${i.name} looked like far too much, so it is less now.');
        value = most;
      }
      byName[raw.toLowerCase()] = i.id;
      final spice = i.basic || i.unit == 'tsp' || i.unit == 'tbsp' || m['gentle'] == true;
      out.update(i.id, (n) => Need(n.ingredient, n.amount + value!, n.scaling), ifAbsent: () => Need(i!.id, value!, spice ? Scaling.gentle : Scaling.full));
    }
    if (out.length < 2) throw const _No('The recipe had no real list of ingredients.');
    final food = out.values.fold(0.0, (t, n) {
      final i = known(n.ingredient);
      return t + switch (i.unit) { 'g' || 'ml' => n.amount, '' => n.amount * (i.each ?? 60), _ => 0 };
    });
    if (food < 160) throw const _No('The recipe would not feed four people.');
    return [...out.values];
  }

  void _allowed(Set<Holds> contains, List<Need> needs) {
    String culprit(bool Function(Holds) bad) =>
        needs.map((n) => known(n.ingredient)).where((i) => i.contains.any(bad)).firstOrNull?.name.toLowerCase() ?? 'something in it';
    for (final a in limits.avoid) {
      if (contains.contains(a)) throw _No('It came back with ${culprit((c) => c == a)}, and you said no ${a.name}.');
    }
    if (!limits.diet.allows(contains)) {
      throw _No('It came back with ${culprit((c) => !limits.diet.allows({c}))}, which is not ${limits.diet.title.toLowerCase()}.');
    }
  }

  // ---- Steps ------------------------------------------------------------------

  void _readSteps() {
    final list = _list(json['steps'] ?? json['method']);
    if (list.length < 2) throw const _No('The recipe had no real steps.');
    if (list.length > 24) throw const _No('The recipe had too many steps to follow.');
    final ids = <String, String>{};
    final wanted = <_Step, List<Object?>>{};
    for (final (n, o) in list.indexed) {
      final m = o is Map ? o.cast<String, Object?>() : <String, Object?>{'say': o};
      final say = _text(m['say'] ?? m['instruction'] ?? m['text'], 360);
      var title = _text(m['title'] ?? m['name'], 46).replaceFirst(RegExp(r'^(step )?\d+[.:)]\s*', caseSensitive: false), '').replaceAll(RegExp(r'[{}.]'), '').trim();
      if (title.isEmpty) title = _text(say.replaceAll(RegExp('[{}]'), '').split(RegExp('[.,]')).first, 40);
      if (title.isEmpty) continue;
      title = title[0].toUpperCase() + title.substring(1);
      final given = '${m['id'] ?? ''}'.toLowerCase().replaceAll(RegExp('[^a-z0-9_]+'), '_');
      var id = given.isEmpty || given == ovenOn || given == ovenHot ? 's$n' : given;
      while (steps.any((s) => s.id == id)) {
        id = '${id}_$n';
      }
      if (given.isNotEmpty) ids.putIfAbsent(given, () => id);
      ids['#$n'] = id;
      final s = _Step(id, title, say.isEmpty ? '$title.' : say)
        ..minutes = _number(m['minutes'] ?? m['duration']) ?? 0
        ..hands = m['hands'] is bool ? m['hands']! as bool : !RegExp(r'\b(simmers?|bakes?|roasts?|rests?|chills?|cools?|soaks?|rises?|marinates?|stands?)$', caseSensitive: false).hasMatch(title);
      final heat = '${m['heat'] ?? ''}'.toLowerCase();
      final celsius = _number(m['celsius']);
      if (heat.contains('oven') || heat == 'grill' || heat == 'broiler') {
        s.oven = (celsius == null || celsius <= 0 ? 200 : celsius).round();
      } else if (heat.contains('burner') || heat.contains('stove') || heat.contains('hob') || m['burner'] == true) {
        s.burner = true;
      }
      final pan = '${m['pan'] ?? ''}'.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_');
      if (pan.isNotEmpty && pan != 'null' && pan != 'none') s.pan = pan;
      final waits = _number(m['waits'] ?? m['holds']);
      s.holds = waits == null || waits < 0 ? null : waits;
      wanted[s] = m['after'] == null ? [if (n > 0) '#${n - 1}'] : _list(m['after'] is String ? [m['after']] : m['after']);
      steps.add(s);
    }
    if (steps.length < 2) throw const _No('The recipe had no real steps.');
    wanted.forEach((s, after) {
      s.after = {
        for (final a in after)
          ?(a is num ? ids['#${a.toInt()}'] : ids['$a'.toLowerCase().replaceAll(RegExp('[^a-z0-9_#]+'), '_')]),
      }.where((a) => a != s.id).toList();
    });
  }

  /// A soak or a chill of many hours happens the day before, not tonight.
  String? _dayBefore() {
    final long = steps.where((s) => !s.hands && !s.heated && s.minutes > 240).firstOrNull;
    if (long == null) return null;
    final by = {for (final s in steps) s.id: s};
    final gone = <String>{};
    void back(String id) {
      if (by[id] == null || !gone.add(id)) return;
      by[id]!.after.forEach(back);
    }

    back(long.id);
    if (gone.length >= steps.length - 1) throw const _No('The recipe needs a day of waiting, and nothing is left for tonight.');
    final before = [for (final s in steps) if (gone.contains(s.id) && s != long) s.title];
    for (final s in steps) {
      s.after.removeWhere(gone.contains);
    }
    steps.removeWhere((s) => gone.contains(s.id));
    final hours = (long.minutes / 60).round().clamp(4, 48);
    fixed.add('Moved a long wait to the day before.');
    return 'The day before: ${[...before, long.title].join('. ')}. It needs about $hours hours.';
  }

  /// Alfredo heats the oven itself, and shares it between dishes.
  void _noPreheat() {
    final r = RegExp(r'\b(pre-?heat|heat (up )?(the |your )?oven|turn (the |your )?oven on|oven on)\b', caseSensitive: false);
    for (final s in [...steps]) {
      if (!r.hasMatch(s.title) || steps.length <= 2) continue;
      for (final o in steps) {
        if (o.after.remove(s.id)) o.after = {...o.after, ...s.after}.toList();
      }
      steps.remove(s);
    }
  }

  /// Puts every step after the ones it needs, breaks circles, and ends in one
  /// last step that everything leads to.
  void _order() {
    final by = {for (final s in steps) s.id: s};
    final at = {for (final (i, s) in steps.indexed) s.id: i};
    for (final s in steps) {
      s.after.removeWhere((a) => by[a] == null || a == s.id);
    }
    final out = <_Step>[];
    final state = <String, int>{};
    bool visit(_Step s) {
      state[s.id] = 1;
      for (final a in [...s.after]..sort((a, b) => at[a]!.compareTo(at[b]!))) {
        if (state[a] == 1 || state[a] == null && !visit(by[a]!)) return false;
      }
      state[s.id] = 2;
      out.add(s);
      return true;
    }

    if (!steps.every((s) => state[s.id] != null || visit(s))) {
      // Something waits for itself. The order it was written in is the truth.
      fixed.add('Two steps were waiting for each other.');
      for (final s in steps) {
        s.after.removeWhere((a) => at[a]! > at[s.id]!);
      }
      out.clear();
      state.clear();
      for (final s in steps) {
        if (state[s.id] == null) visit(s);
      }
    }
    final used = {for (final s in out) ...s.after};
    final ends = [for (final s in out) if (!used.contains(s.id)) s]..sort((a, b) => at[a.id]!.compareTo(at[b.id]!));
    final last = ends.last;
    for (final e in ends) {
      if (e != last) last.after.add(e.id);
    }
    steps = [for (final s in out) if (s != last) s, last];
  }

  void _times() {
    for (final s in steps) {
      final most = s.hands ? 45.0 : s.heated ? 300.0 : 240.0;
      final guess = s.hands ? 3.0 : 10.0;
      var m = s.minutes.isFinite && s.minutes > 0 ? s.minutes : guess;
      if (m > most) {
        fixed.add('"${s.title}" took too long to be true.');
        m = most;
      }
      s.minutes = (math.max(.5, m) * 2).round() / 2;
      // Chopping for eight takes longer than for four. Simmering hardly does.
      s.perPerson = s.hands && s.minutes >= 4 ? (s.minutes / 12 * 4).round() / 4 : 0;
    }
    if (steps.fold(0.0, (t, s) => t + (s.hands ? s.minutes : 0)) > 240) throw const _No('The recipe would keep your hands busy for hours.');
    if (steps.every((s) => s.hands && s.minutes <= .5)) throw const _No('The steps had no sensible times.');
  }

  void _ovenHeat() {
    final baked = [for (final s in steps) if (s.oven != null) s];
    if (baked.isEmpty) return;
    int sane(int t) {
      var c = t;
      if (c > 260) c = ((c - 32) * 5 / 9).round(); // That was Fahrenheit.
      return (c.clamp(80, 250) / 10).round() * 10;
    }

    final main = baked.reduce((a, b) => b.minutes > a.minutes ? b : a);
    final t = sane(main.oven!);
    if (baked.any((s) => sane(s.oven!) != t)) fixed.add('The oven stays at one heat, $t°C.');
    for (final s in baked) {
      s
        ..oven = t
        ..burner = false;
    }
    final heat = [
      for (final d in preheat(t))
        _Step(d.id, d.title, d.say)
          ..minutes = d.minutes
          ..hands = d.hands
          ..oven = d.oven
          ..after = [...d.after]
          ..holds = d.holds,
    ];
    for (final s in baked) {
      if (!_reaches(s, baked)) s.after.add(ovenHot);
    }
    steps = [...heat, ...steps];
  }

  /// True when something this step waits for is in the oven already.
  bool _reaches(_Step s, List<_Step> baked) {
    final by = {for (final o in steps) o.id: o};
    final seen = <String>{};
    bool up(String id) => seen.add(id) && by[id] != null && (by[id]!.oven != null || by[id]!.after.any(up));
    return s.after.any(up);
  }

  /// Nothing cooks by itself until hands have put it on the heat.
  void _handsFirst() {
    for (final s in [...steps]) {
      if (s.hands || !s.heated || s.id == ovenHot) continue;
      final by = {for (final o in steps) o.id: o};
      int followers(_Step p) => steps.where((o) => o.after.contains(p.id)).length;
      bool puts(_Step p) =>
          p.id != ovenHot && p.id != ovenOn && followers(p) == 1 && (s.oven != null ? p.oven != null : p.burner && p.pan == s.pan);
      final from = s.after.map((a) => by[a]!).where(puts).firstOrNull;
      if (from != null) {
        from.holds = 0;
        continue;
      }
      var id = '${s.id}_on';
      while (by.containsKey(id)) {
        id = '${id}_';
      }
      final start = _Step(id, s.oven != null ? 'Into the oven' : 'Put it on the heat', s.oven != null ? 'Middle shelf, door shut quickly.' : 'Get it going on a burner. The next step needs no hands.')
        ..minutes = .5
        ..burner = s.burner
        ..oven = s.oven
        ..pan = s.pan
        ..after = [...s.after]
        ..holds = 0;
      s.after = [id];
      steps.insert(steps.indexOf(s), start);
    }
  }

  void _waits(Set<Holds> contains) {
    final risky = contains.any((c) => c.isAnimal && c != Holds.honey);
    for (final s in steps) {
      if (s.holds == null) {
        // Cooked food does not sit on the side for hours.
        if (s.heated && s.id != ovenHot && s.id != ovenOn) s.holds = 60;
      } else if (s.holds != 0) {
        s.holds = s.holds!.clamp(1, s.heated && risky ? 90 : 720).toDouble();
      }
    }
  }

  /// Only one step can follow "at once", and only one can be followed.
  void _holdsOnce() {
    final by = {for (final s in steps) s.id: s};
    for (final s in steps.where((s) => s.holds == 0 && s != steps.last)) {
      final next = [for (final o in steps) if (o.after.contains(s.id)) o];
      if (next.length == 1) continue;
      s.holds = 3;
    }
    for (final s in steps) {
      final rushed = [for (final a in s.after) if (by[a]!.holds == 0) by[a]!];
      if (rushed.length < 2) continue;
      final keep = rushed.firstWhere((p) => !s.hands && s.heated && (s.oven != null ? p.oven != null : p.burner && p.pan == s.pan), orElse: () => rushed.last);
      for (final p in rushed) {
        if (p != keep) p.holds = 3;
      }
    }
  }

  // ---- Words --------------------------------------------------------------------

  void _words(List<Need> needs) {
    final have = {for (final n in needs) n.ingredient: n};
    String? find(String word) {
      final w = word.toLowerCase().trim();
      final direct = byName[w] ?? exactIngredient(w)?.id ?? 'own_${w.replaceAll(' ', '_')}';
      if (have.containsKey(direct)) return direct;
      for (final e in byName.entries) {
        if (e.key.contains(w) || w.contains(e.key)) return e.value;
      }
      return null;
    }

    for (final s in steps) {
      if (s.id == ovenOn || s.id == ovenHot) continue;
      // Amounts go through Alfredo, so they grow with the number of people.
      final used = <String>{};
      var say = s.say.replaceAllMapped(RegExp(r'\{([^{}]*)\}'), (m) {
        final id = find(m[1]!);
        if (id == null) return m[1]!;
        if (!used.add(id)) return known(id).name.toLowerCase();
        return '{$id}';
      });
      say = say.replaceAllMapped(RegExp(r'(\d[\d./½¼¾ ]*)\s*(g|kg|ml|l|tsp|tbsp|cups?|teaspoons?|tablespoons?|grams?|oz|lbs?)\s+(?:of\s+)?([a-z]+(?: [a-z]+)?)', caseSensitive: false), (m) {
        for (final words in [m[3]!, m[3]!.split(' ').first]) {
          final id = byName[words.toLowerCase()] ?? exactIngredient(words)?.id;
          if (id != null && have.containsKey(id) && used.add(id)) {
            final rest = m[3]!.substring(words.length);
            return '{$id}$rest';
          }
        }
        return m[0]!;
      });
      // Stray brackets would show up on screen, or worse, be read as a name.
      say = say.replaceAllMapped(RegExp(r'\{(\w+)\}|[{}]'), (m) => m[1] != null && have.containsKey(m[1]) ? m[0]! : m[1] ?? '');
      s.say = say[0].toUpperCase() + say.substring(1);
    }
  }

  // ---- Safety -------------------------------------------------------------------

  void _safe(Set<Holds> contains, List<Need> needs) {
    final rawMeat = contains.where((c) => c.isMeat || c == Holds.fish || c == Holds.shellfish).toSet();
    // A spoon of fish sauce is not a piece of fish.
    bool bought(Holds h) => needs.any((n) {
      final i = known(n.ingredient);
      if (!i.contains.contains(h) || i.basic) return false;
      return !RegExp(r'sauce|paste|stock|tinned|canned|kimchi|smoked|cured|ham\b|prosciutto|salami|cooked|anchov|gelatin|lard', caseSensitive: false).hasMatch(i.name);
    });
    final meat = rawMeat.where(bought).toSet();

    for (final s in steps) {
      // Washing raw meat spreads what you want to kill.
      s.say = s.say
          .split(RegExp(r'(?<=[.!]) '))
          .where((t) => !RegExp(r'^(rinse|wash) (the |your |\{)?(raw |whole )?(chicken|turkey|duck|meat|beef|pork|lamb|whole_chicken)', caseSensitive: false).hasMatch(t))
          .join(' ');
      if (s.say.isEmpty) s.say = '${s.title}.';
    }
    if (meat.isEmpty) return;

    final heated = [for (final s in steps) if (s.heated && s.id != ovenHot && s.id != ovenOn) s];
    final minutes = heated.fold(0.0, (t, s) => t + s.minutes);
    final least = meat.contains(Holds.poultry) ? 6 : meat.contains(Holds.mince) ? 5 : meat.any((c) => c.isMeat) ? 4 : 2;
    if (minutes < least) {
      throw _No(minutes == 0 ? 'It came back with raw ${_say(meat.first)}, and Alfredo does not plan that.' : 'It did not cook the ${_say(meat.first)} long enough to be safe.');
    }
    final temp = meat.contains(Holds.poultry) ? 74 : meat.contains(Holds.mince) ? 71 : 63;
    final reading = RegExp(r'(\d{2,3})\s*(?:°|º|degrees )\s*([CF])\b', caseSensitive: false);
    for (final s in steps) {
      s.say = s.say.replaceAllMapped(reading, (m) {
        var c = int.parse(m[1]!);
        if (m[2]!.toUpperCase() == 'F') c = ((c - 32) * 5 / 9).round();
        // Between warm and the safe line is the heat inside the meat, not of
        // an oven or a pan.
        if (c >= 40 && c < temp) {
          fixed.add('Raised a cooking temperature that was too low.');
          c = temp;
        }
        return '$c°C';
      });
    }
    final text = steps.map((s) => s.say).join(' ');
    if (!text.contains('$temp°C')) {
      final longest = heated.reduce((a, b) => b.minutes >= a.minutes ? b : a);
      final what = meat.every((c) => c == Holds.shellfish)
          ? 'They are done when they are firm and no longer see through, $temp°C in the middle.'
          : 'It is done at $temp°C in the thickest part.';
      longest.say = '${longest.say} $what';
    }
    final first = steps.where((s) => s.hands && !s.heated).firstOrNull;
    if (meat.any((c) => c.isMeat) && first != null && !RegExp(r'\b[Ww]ash (your|the) (hands|board)').hasMatch(text)) {
      first.say = '${first.say} Wash your hands and the board after raw meat.';
    }
  }

  static String _say(Holds h) => switch (h) { Holds.mince => 'mince', Holds.poultry => 'chicken', _ => h.name };

  // ---- Last proof ------------------------------------------------------------

  /// Plans it for one, four and eight people on one to four burners, and checks
  /// that nothing overlaps. If this fails, nobody gets to cook it.
  void _dryRun(Dish dish) {
    final all = {...ingredients, ...local};
    for (final people in [1, 4, 8]) {
      final menu = Menu(dishes: [dish], people: people, ingredients: all);
      for (final s in menu.steps) {
        if (menu.instruction(s).contains(RegExp('[{}]'))) throw const _No('The recipe came back broken.');
      }
      for (var burners = 1; burners <= 4; burners++) {
        final plan = const Planner(tries: 4).plan(menu.steps, burners: burners);
        if (plan.slots.length != menu.steps.length || plan.length <= 0) throw const _No('The steps did not add up to a plan.');
        if (plan.length > 9 * 3600) throw const _No('The recipe would take all day.');
        final hands = [for (final s in plan.slots) if (s.step.hands) s];
        for (var i = 1; i < hands.length; i++) {
          if (hands[i].start < hands[i - 1].end) throw const _No('The steps did not add up to a plan.');
        }
        for (final s in plan.slots) {
          for (final a in s.step.after) {
            if (plan.byKey[a]!.end > s.start) throw const _No('The steps did not add up to a plan.');
          }
        }
      }
    }
  }
}

/// Models like Capitals In Titles. The cookbook does not.
String _likeTheRest(String name) {
  final words = name.split(' ').where((w) => w.length > 3);
  if (words.length < 2 || words.any((w) => w[0] != w[0].toUpperCase())) return name;
  final low = inLine(name);
  return low[0].toUpperCase() + low.substring(1);
}
