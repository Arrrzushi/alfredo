import 'dart:math' as math;
import 'dart:ui';

import '../../engine/dish.dart';
import 'food.dart';

/// What stands between a dish and whatever it is served on.
enum Holder {
  /// It lies on the plate itself.
  none,
  katori,
  bowl,
  saucer,

  /// A room of a lacquer box.
  room,
}

/// One surface of [ware.frag] with its colours.
class Glaze {
  const Glaze(this.kind, this.tone, this.edge);
  final int kind;
  final Color tone;
  final Color edge;
}

/// How each ware is drawn and how much of it the food covers.
class WareSpec {
  const WareSpec(this.glaze, {required this.side, this.food = .7, this.shared = false, this.lie = Lie.plate, this.sticks = false, this.fork = false});

  /// Null is the steel thali, which has a shader of its own.
  final Glaze? glaze;

  /// The little bowls that go with it.
  final Glaze side;
  final double food;

  /// Everything lies on it together, instead of one dish on it and the others
  /// in bowls beside it.
  final bool shared;
  final Lie lie;
  final bool sticks;
  final bool fork;
}

const _white = Color(0xFFF7F6F2);
const _cream = Color(0xFFF3EAD6);

const wareSpecs = <Ware, WareSpec>{
  Ware.thali: WareSpec(null, side: Glaze(0, _white, _white), shared: true),
  Ware.plate: WareSpec(Glaze(0, _white, Color(0xFFDAD5C8)), side: Glaze(1, _white, Color(0xFFDAD5C8)), food: .74),
  Ware.pastaBowl: WareSpec(Glaze(1, _cream, Color(0xFFB65A34)), side: Glaze(1, _cream, Color(0xFFB65A34)), food: .70, lie: Lie.bowl, fork: true),
  Ware.ramenBowl: WareSpec(Glaze(2, _cream, Color(0xFF1E3A5C)), side: Glaze(2, _cream, Color(0xFF8E2A1E)), food: .85, lie: Lie.bowl, sticks: true),
  Ware.bento: WareSpec(Glaze(8, Color(0xFF8E1F18), Color(0xFF17110F)), side: Glaze(2, Color(0xFF8E1F18), Color(0xFF17110F)), shared: true, sticks: true),
  Ware.board: WareSpec(Glaze(7, Color(0xFFCB9258), Color(0xFF6E4420)), side: Glaze(4, Color(0xFF50707A), Color(0xFFCFB48A)), food: .80, shared: true),
  Ware.skillet: WareSpec(Glaze(5, Color(0xFF2B2A2A), Color(0xFF111111)), side: Glaze(4, Color(0xFF7B6E5C), Color(0xFFD8C09A)), food: .84, lie: Lie.bowl),
  Ware.tray: WareSpec(Glaze(9, Color(0xFFF8F1DF), Color(0xFF12756D)), side: Glaze(3, _white, Color(0xFF12756D)), food: .80, shared: true),
  Ware.enamel: WareSpec(Glaze(3, _white, Color(0xFF1F3F8C)), side: Glaze(3, _white, Color(0xFF1F3F8C)), food: .78),
  Ware.steamer: WareSpec(Glaze(6, Color(0xFFD3A662), Color(0xFF8C6330)), side: Glaze(2, _cream, Color(0xFF2D6B58)), food: .76, sticks: true),
  Ware.blue: WareSpec(Glaze(4, Color(0xFF2E6C93), Color(0xFFC49A66)), side: Glaze(4, Color(0xFF8FB3A6), Color(0xFFB98E5C)), food: .76, sticks: true),
};

/// Where a dish sits on the table, in half table widths from the middle.
class Seat {
  const Seat(this.at, this.radius, {this.holder = Holder.none, this.lie = Lie.plate, this.room = Size.zero});
  final Offset at;

  /// Of the bowl, or of the food itself when it lies on the plate.
  final double radius;
  final Holder holder;
  final Lie lie;

  /// Half the size of its room, when it is in a box.
  final Size room;
}

/// A laid table: one big ware and a seat for every dish.
class Setting {
  const Setting(this.ware, this.at, this.size, this.seats);
  final Ware ware;
  final Offset at;
  final double size;
  final Map<String, Seat> seats;
}

/// Food that keeps its shape. Cutting off its edges would look wrong.
bool solid(Base b) => switch (b) {
  Base.burger || Base.sandwich || Base.toast || Base.pizza || Base.omelette || Base.pancakes || Base.cake || Base.cookies || Base.sushi || Base.dumplings || Base.fish || Base.steak || Base.skewers || Base.tacos || Base.wrap || Base.fritters || Base.meatballs || Base.chicken || Base.flatbread || Base.lasagne || Base.iceCream || Base.fries || Base.roast => true,
  _ => false,
};

bool _heaped(Dish d) => d.look.base == Base.rice || d.look.base == Base.friedRice;

Setting lay(List<Dish> dishes, Ware ware) {
  final spec = wareSpecs[ware]!;
  return switch (ware) {
    Ware.thali => Setting(ware, Offset.zero, 1, _thali(dishes)),
    Ware.bento => Setting(ware, Offset.zero, 1, _bento(dishes)),
    _ when spec.shared => Setting(ware, Offset.zero, ware == Ware.board ? .94 : .98, _together(dishes, spec)),
    _ => _beside(dishes, ware, spec),
  };
}

/// Bowls around the far side of the rim, rice and bread in front of you.
Map<String, Seat> _thali(List<Dish> all) {
  bool lies(Dish d) => solid(d.look.base) || _heaped(d);
  final bowls = [for (final d in all) if (!lies(d)) d.id];
  final flat = [for (final d in all) if (lies(d)) d.id];
  final out = <String, Seat>{};
  Seat bowl(Offset at, double r) => Seat(at, r, holder: Holder.katori, lie: Lie.bowl);

  if (flat.length > 2) {
    // A crowd: one in the middle, the rest around it.
    final middle = all.firstWhere((d) => flat.contains(d.id) && _heaped(d), orElse: () => all.firstWhere((d) => d.id == flat.first)).id;
    final ids = [middle, ...bowls, ...flat.where((f) => f != middle)];
    out[ids.first] = Seat(Offset.zero, .28);
    for (var i = 1; i < ids.length; i++) {
      final a = -math.pi / 2 + (i - 1) * math.pi * 2 / (ids.length - 1);
      final at = Offset(math.cos(a), math.sin(a)) * .565;
      out[ids[i]] = flat.contains(ids[i]) ? Seat(at, .255) : bowl(at, .235);
    }
    return out;
  }

  final n = bowls.length;
  final size = n <= 3 ? .262 : n == 4 ? .238 : .222;
  final ring = .817 - size;
  final open = flat.isEmpty;
  if (n == 1 && open) {
    out[bowls.first] = bowl(Offset.zero, .60);
  } else {
    final gap = open ? math.pi * 2 / n : (n <= 3 ? 1.0 : n == 4 ? .85 : .80);
    for (var i = 0; i < n; i++) {
      final a = -math.pi / 2 + (open ? i * gap : (i - (n - 1) / 2) * gap);
      out[bowls[i]] = bowl(Offset(math.cos(a), math.sin(a)) * ring, size);
    }
  }
  if (flat.length == 2) {
    final (left, right) = switch (n) {
      0 => (const Seat(Offset(-.37, .05), .34), const Seat(Offset(.33, .0), .38)),
      <= 3 => (const Seat(Offset(-.335, .315), .31), const Seat(Offset(.275, .30), .345)),
      4 => (const Seat(Offset(-.325, .35), .295), const Seat(Offset(.29, .345), .33)),
      _ => (const Seat(Offset(-.315, .43), .265), const Seat(Offset(.265, .425), .30)),
    };
    final bread = all.firstWhere((d) => flat.contains(d.id) && d.look.base == Base.flatbread, orElse: () => all.firstWhere((d) => d.id == flat[1])).id;
    out[flat.firstWhere((f) => f != bread)] = left;
    out[bread] = right;
  } else if (flat.length == 1) {
    out[flat.first] = switch (n) {
      0 => const Seat(Offset.zero, .62),
      <= 3 => const Seat(Offset(0, .27), .41),
      4 => const Seat(Offset(0, .30), .38),
      _ => const Seat(Offset(0, .34), .36),
    };
  }
  return out;
}

/// On a board or a tray everything lies together, and runny things get a bowl.
Map<String, Seat> _together(List<Dish> all, WareSpec spec) {
  final places = switch (all.length) {
    0 => const <(double, double, double)>[],
    1 => [(0.0, 0.0, spec.food)],
    2 => const [(-.27, .06, .58), (.53, -.24, .37)],
    3 => const [(-.29, .10, .56), (.42, -.42, .35), (.50, .34, .28)],
    4 => const [(-.22, .02, .44), (.44, -.42, .28), (.52, .22, .27), (.08, .60, .24)],
    5 => const [(0.0, 0.0, .36), (-.48, -.44, .25), (.48, -.44, .25), (.48, .44, .25), (-.48, .44, .25)],
    _ => const [(0.0, 0.0, .33), (0.0, -.60, .23), (.57, -.20, .23), (.36, .50, .23), (-.36, .50, .23), (-.57, -.20, .23)],
  };
  return {
    for (final (i, d) in all.take(6).indexed)
      // Anything that would run or roll off gets a bowl.
      d.id: !solid(d.look.base) && d.look.base != Base.friedRice
          ? Seat(Offset(places[i].$1, places[i].$2), places[i].$3 * (all.length == 1 ? .90 : 1), holder: Holder.bowl, lie: Lie.bowl)
          : Seat(Offset(places[i].$1, places[i].$2), places[i].$3 * (all.length == 1 || !_round(d) ? 1 : .96)),
  };
}

bool _round(Dish d) => d.look.base == Base.pizza || d.look.base == Base.flatbread;

/// Rooms of a lacquer box, the main dish in the biggest one.
Map<String, Seat> _bento(List<Dish> all) {
  const w = .86;
  final rooms = switch (all.length) {
    0 => const <Rect>[],
    1 => const [Rect.fromLTRB(-w, -w, w, w)],
    2 => const [Rect.fromLTRB(-w, -w, w, .16), Rect.fromLTRB(-w, .22, w, w)],
    3 => const [Rect.fromLTRB(-w, -w, w, .10), Rect.fromLTRB(-w, .16, -.03, w), Rect.fromLTRB(.03, .16, w, w)],
    4 => const [Rect.fromLTRB(-w, -w, .22, .06), Rect.fromLTRB(-w, .12, .02, w), Rect.fromLTRB(.28, -w, w, .06), Rect.fromLTRB(.08, .12, w, w)],
    5 => const [Rect.fromLTRB(-w, -w, .16, .06), Rect.fromLTRB(-w, .12, -.03, w), Rect.fromLTRB(.22, -w, w, -.10), Rect.fromLTRB(.22, -.04, w, .40), Rect.fromLTRB(.03, .46, w, w)],
    _ => const [Rect.fromLTRB(-w, -w, -.03, -.32), Rect.fromLTRB(.03, -w, w, -.32), Rect.fromLTRB(-w, -.26, -.03, .26), Rect.fromLTRB(.03, -.26, w, .26), Rect.fromLTRB(-w, .32, -.03, w), Rect.fromLTRB(.03, .32, w, w)],
  };
  return {
    for (final (i, d) in all.take(6).indexed)
      d.id: () {
        final r = rooms[i];
        final half = Size(r.width / 2, r.height / 2);
        final keep = solid(d.look.base);
        // Loose food fills its room to the corners. A fillet is not cut off.
        if (d.look.base.wet) return Seat(r.center, half.shortestSide * .94, holder: Holder.bowl, lie: Lie.bowl, room: half);
        final radius = keep ? half.shortestSide * .98 : math.sqrt(half.width * half.width + half.height * half.height) * .97;
        return Seat(r.center, radius, holder: Holder.room, lie: keep ? Lie.plate : Lie.bowl, room: half);
      }(),
  };
}

/// One dish on the big plate, the others in little bowls around it.
Setting _beside(List<Dish> all, Ware ware, WareSpec spec) {
  final n = all.length;
  final (at, size, sides) = switch (n) {
    0 || 1 => (Offset.zero, .97, const <(double, double, double)>[]),
    2 => (const Offset(-.16, .17), .80, const [(.62, -.62, .345)]),
    3 => (const Offset(0, .25), .73, const [(-.64, -.64, .325), (.64, -.64, .325)]),
    4 => (const Offset(0, .32), .655, const [(-.69, -.52, .295), (0.0, -.69, .295), (.69, -.52, .295)]),
    5 => (const Offset(0, .33), .60, const [(-.73, -.30, .262), (-.31, -.72, .262), (.31, -.72, .262), (.73, -.30, .262)]),
    _ => (const Offset(0, .20), .55, const [(-.75, -.22, .24), (-.40, -.73, .24), (.15, -.78, .22), (.62, -.62, .24), (.77, -.10, .22)]),
  };
  final seats = <String, Seat>{};
  for (final (i, d) in all.take(6).indexed) {
    if (i == 0) {
      final runny = d.look.base.wet || d.look.base == Base.beans;
      final lie = runny || (spec.lie == Lie.bowl && !solid(d.look.base)) ? Lie.bowl : Lie.plate;
      // Sauce stops where the wall of the plate begins.
      final food = !runny || spec.lie == Lie.bowl ? spec.food : ware == Ware.steamer ? .74 : spec.food * .94;
      seats[d.id] = Seat(at, size * food, lie: lie);
    } else {
      final (x, y, r) = sides[i - 1];
      seats[d.id] = solid(d.look.base) || _heaped(d) && ware == Ware.enamel
          ? Seat(Offset(x, y), r, holder: Holder.saucer)
          : Seat(Offset(x, y), r, holder: Holder.bowl, lie: Lie.bowl);
    }
  }
  return Setting(ware, at, size, seats);
}
