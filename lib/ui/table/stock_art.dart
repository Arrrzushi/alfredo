import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../engine/dish.dart';
import 'bits.dart';
import 'food.dart';
import 'looks.dart';
import 'plating.dart';

typedef _Fill = void Function(FoodPainter f);

/// The bowl an ingredient stands in. Each shelf of the shop has its own glaze,
/// so a full fridge is easy to read.
Glaze bowlOf(Ingredient i) => switch (i.aisle) {
  Aisle.vegetables => const Glaze(4, Color(0xFF8FB3A6), Color(0xFFB98E5C)),
  Aisle.fruit => const Glaze(3, Color(0xFFF7F8F6), Color(0xFF12756D)),
  Aisle.dairy => const Glaze(3, Color(0xFFF7F8F6), Color(0xFF1F3F8C)),
  Aisle.meat => const Glaze(4, Color(0xFF50707A), Color(0xFFCFB48A)),
  Aisle.dals || Aisle.grains => const Glaze(4, Color(0xFF7B6E5C), Color(0xFFD8C09A)),
  Aisle.jars => const Glaze(4, Color(0xFF2E6C93), Color(0xFFC49A66)),
  _ => const Glaze(2, Color(0xFFF6EEDC), Color(0xFFB5482E)),
};

/// Puts an ingredient in its bowl. One that a recipe brought along, and that
/// nobody has drawn, looks like its neighbours in the shop.
void paintStock(FoodPainter f, Ingredient i) => (_stock[i.id] ??
    switch (i.aisle) {
      Aisle.vegetables => _some(Bit.lettuce, .32, 9),
      Aisle.fruit => _some(Bit.berry, .24, 14),
      Aisle.dairy => _paste(0xF3EAD2, 0xFFFBEE),
      Aisle.meat => _whole(0xC9685A, size: .32, n: 4, wobble: .14, stretch: 1.3),
      Aisle.dals => _beads(0xD9A24A, .06, 130),
      Aisle.grains => _powder(0xD9C298, 0xF3E5C4),
      Aisle.jars => _paste(0x8A4A22, 0xC27C42),
      _ => _powder(0x9A6A3A, 0xC9995E),
    })(f);

Color _c(int rgb) => Color(0xFF000000 | rgb);

/// A handful of one thing.
_Fill _some(Bit b, double size, int n, {double within = .62, double gap = .9}) => (f) {
  for (final p in f.scatter(n, within, size * gap)) {
    f.bit(b, p, size);
  }
};

/// Whole things with a skin, a few to a bowl.
_Fill _whole(int color, {int? low, double size = .31, int n = 5, double stretch = 1, double wobble = .035, double wet = .6, bool stalk = false}) => (f) {
  for (final p in f.scatter(n, .66 - size * .45, size * 1.55)) {
    final turn = f.rnd(0, 6.28);
    f.piece(
      f.blob(size, corners: 10, wobble: wobble, stretch: stretch),
      p,
      turn,
      Color.lerp(_c(color), _c(low ?? color), f.rnd(0, 1))!,
      depth: size * .2,
      contrast: .34,
      wet: wet,
    );
    if (stalk) f.leaf(p + const Offset(-.02, -.03), size * .42, color: const Color(0xFF4C7A2A));
  }
};

_Fill _sticks(int color, {double long = .5, double thick = .07, int n = 16, double wet = .4}) => (f) {
  for (final p in f.scatter(n, .56, thick * 1.3)) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: long * f.r, height: thick * f.r), Radius.circular(thick * f.r * .5)));
    f.piece(path, p, f.rnd(-.7, .7), FoodPainter.shade(_c(color), f.rnd(-.10, .12)), depth: .03, contrast: .3, wet: wet);
  }
};

_Fill _cubes(int top, int side, {double size = .30, int n = 9}) => (f) {
  for (final p in f.scatter(n, .60, size * .95)) {
    f.cube(p, size, _c(top), _c(side));
  }
};

/// Mince, flakes and crumbs.
_Fill _crumble(int color, {double size = .075, int n = 190}) => (f) {
  f.base(2, 3, FoodPainter.shade(_c(color), -.35), FoodPainter.shade(_c(color), -.12), gloss: .1);
  for (final p in f.scatter(n, .88, size * .8)) {
    f.piece(f.rock(size * f.rnd(.7, 1.3)), p, 0, FoodPainter.shade(_c(color), f.rnd(-.16, .18)), depth: .016, contrast: .28, wet: 0);
  }
};

/// Lentils and seeds, round and dry.
_Fill _beads(int color, double size, int n) => (f) {
  f.base(2, 5, FoodPainter.shade(_c(color), -.4), FoodPainter.shade(_c(color), -.2), gloss: .1);
  for (final p in f.scatter(n, .90, size * 1.25)) {
    f.ball(p, size, FoodPainter.shade(_c(color), f.rnd(-.12, .14)), wet: .35);
  }
};

_Fill _beans(int color, {double size = .125, int n = 46}) => (f) {
  f.base(2, 7, FoodPainter.shade(_c(color), -.5), FoodPainter.shade(_c(color), -.3), gloss: .1);
  for (final p in f.scatter(n, .86, size * 1.15)) {
    f.bean(p, size, FoodPainter.shade(_c(color), f.rnd(-.10, .14)));
  }
};

_Fill _grain(int dark, int pale, {double plump = 1}) => (f) => f.rice(grains: 1100, dark: _c(dark), pale: _c(pale), plump: plump);
_Fill _powder(int low, int high) => (f) => f.base(2, (low % 89) / 9, _c(low), _c(high), gloss: .14);
_Fill _paste(int low, int high) => (f) => f.base(1, (low % 83) / 9, _c(low), _c(high), gloss: .7);
_Fill _liquid(int low, int high) => (f) => f.base(6, (low % 79) / 9, _c(low), _c(high), oil: _c(high), oilAmount: .04, gloss: 1);
_Fill _strands(int color, double width) => (f) => f.noodles(_c(color), width: width, bundles: 14, within: .58);

/// Slices and sheets, one over the other.
_Fill _sheets(int color, {int? crust, double size = .74, double round = .10, int n = 4}) => (f) {
  for (var i = 0; i < n; i++) {
    final side = size * f.r;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: side, height: side * .92), Radius.circular(side * round)));
    final at = Offset(-.20 + i * .40 / math.max(1, n - 1), .16 - i * .30 / math.max(1, n - 1));
    f.piece(path, at, -.5 + i * .28, _c(color), depth: .05, contrast: .16, wet: 0, edge: crust == null ? null : _c(crust));
  }
};

/// Flatbreads and wrappers.
_Fill _rounds(int color, {double size = .56, int n = 4, int? spots}) => (f) {
  for (var i = 0; i < n; i++) {
    final at = Offset(-.14 + i * .28 / math.max(1, n - 1), .12 - i * .22 / math.max(1, n - 1));
    f.piece(f.blob(size, corners: 14, wobble: .025), at, 0, FoodPainter.shade(_c(color), i.isEven ? 0 : -.04), depth: .045, contrast: .15, wet: 0);
    if (spots != null && i == n - 1) {
      for (final p in f.scatter(12, size * .8, .14)) {
        f.canvas.drawPath(f.blob(f.rnd(.025, .06), wobble: .3).shift((at + p) * f.r), Paint()..color = _c(spots).withValues(alpha: .55));
      }
    }
  }
};

_Fill _herb(Bit b, double size, int n) => _some(b, size, n, within: .66, gap: .7);

_Fill _all(List<_Fill> fills) => (f) {
  for (final fill in fills) {
    fill(f);
  }
};

final _stock = <String, _Fill>{
  // Vegetables and herbs.
  'onion': _whole(0xD09548, low: 0xB8722E, size: .34, n: 4),
  'red_onion': _whole(0x94305F, low: 0x7A2450, size: .33, n: 4),
  'scallion': _all([_sticks(0x6BA53A, long: .9, thick: .06, n: 9), _some(Bit.scallion, .2, 12)]),
  'leek': _sticks(0xB5CF82, long: 1.0, thick: .18, n: 5),
  'tomato': _whole(0xDA3A22, low: 0xC42A1A, size: .35, n: 4, stalk: true),
  'cherry_tomato': _whole(0xDE3826, size: .19, n: 11, stalk: true),
  'potato': _whole(0xD9B06A, low: 0xC79A52, size: .29, n: 6, stretch: 1.25, wobble: .08, wet: .2),
  'sweet_potato': _whole(0xBF6A3E, low: 0xA9542E, size: .26, n: 5, stretch: 1.7, wobble: .07, wet: .2),
  'carrot': _some(Bit.carrot, .26, 18),
  'celery': _sticks(0xB4D07A, long: .9, thick: .12, n: 8),
  'cauliflower': _some(Bit.cauliflower, .27, 10),
  'broccoli': _some(Bit.broccoli, .30, 9),
  'cabbage': _some(Bit.cabbage, .24, 46, gap: .4),
  'bok_choy': _all([_sticks(0xEDF2D8, long: .7, thick: .16, n: 5), _some(Bit.spinach, .32, 7)]),
  'okra': (f) {
    for (final p in f.scatter(9, .5, .16)) {
      f.okraFinger(p, .34);
    }
  },
  'spinach': _some(Bit.spinach, .34, 16, gap: .55),
  'lettuce': _some(Bit.lettuce, .38, 9, gap: .6),
  'cucumber': _some(Bit.cucumber, .27, 10),
  'pepper': _whole(0xD93620, low: 0xE8A51E, size: .36, n: 3, wobble: .12, wet: .75, stalk: true),
  'aubergine': _whole(0x43204A, low: 0x321538, size: .27, n: 4, stretch: 1.7, wet: .75),
  'courgette': _whole(0x4E8032, low: 0x3B6A26, size: .18, n: 5, stretch: 2.4, wet: .5),
  'mushroom': _some(Bit.mushroom, .27, 11),
  'pumpkin': _cubes(0xF3A640, 0xCB741E),
  'green_beans': _sticks(0x62A038, long: .85, thick: .065),
  'bean_sprouts': _sticks(0xF3EED6, long: .5, thick: .04, n: 34),
  'ginger': _whole(0xD9B57E, low: 0xC79E62, size: .25, n: 5, stretch: 1.5, wobble: .26, wet: .15),
  'garlic': _whole(0xF8F0E4, low: 0xE8D4CC, size: .17, n: 11, stretch: 1.5, wet: .4),
  'green_chilli': _sticks(0x4E9A2E, long: .62, thick: .075, n: 12, wet: .7),
  'coriander': _herb(Bit.coriander, .26, 15),
  'parsley': _herb(Bit.parsley, .24, 16),
  'basil': _herb(Bit.basil, .18, 12),
  'mint': _herb(Bit.mint, .24, 15),
  'rosemary': _sticks(0x5C7A4E, long: .42, thick: .035, n: 40, wet: 0),
  'peas': _some(Bit.pea, .15, 64, within: .78),

  // Fruit.
  'lemon': _whole(0xF6D033, low: 0xF0BE22, size: .30, n: 4, stretch: 1.25),
  'lime': _whole(0x84B93C, low: 0x6BA22C, size: .27, n: 5, stretch: 1.12),
  'avocado': _some(Bit.avocado, .33, 5),
  'banana': _some(Bit.banana, .26, 10),
  'apple': _whole(0xC9342A, low: 0xDB8A34, size: .36, n: 4, stalk: true),
  'berries': _all([_some(Bit.berry, .24, 9), _some(Bit.strawberry, .20, 5, within: .5)]),
  'mango': _whole(0xF2A32E, low: 0xE4682C, size: .33, n: 3, stretch: 1.35),

  // Dairy and eggs.
  'egg': _whole(0xE8C49A, low: 0xF4E4CE, size: .28, n: 5, stretch: 1.28, wobble: .01),
  'milk': _liquid(0xE9E8E2, 0xFFFFFF),
  'curd': _paste(0xEDEADF, 0xFFFFFF),
  'paneer': _cubes(0xFCF3DC, 0xDCC79C),
  'cream': _liquid(0xF1E4C2, 0xFFFAEA),
  'butter': _cubes(0xFBE38A, 0xE3BE4E, size: .46, n: 4),
  'cheddar': _cubes(0xF7B640, 0xD98F1C, size: .40, n: 5),
  'mozzarella': _whole(0xFDFAF0, low: 0xF4EEDC, size: .34, n: 4, wobble: .06),
  'parmesan': _some(Bit.parmesan, .26, 18, gap: .6),
  'feta': _cubes(0xFFFDF6, 0xE2DCCB, size: .32, n: 8),
  'ricotta': _paste(0xEFE7D3, 0xFFFCF2),
  'ghee': _liquid(0xDE9F24, 0xF8D468),

  // Meat, fish and tofu. Raw, the way they come out of the fridge.
  'chicken': _whole(0xF1BCA8, low: 0xE7A48E, size: .34, n: 4, stretch: 1.35, wobble: .14, wet: .5),
  'whole_chicken': _whole(0xF0C0A4, low: 0xE8AE90, size: .48, n: 2, stretch: 1.2, wobble: .10, wet: .5),
  'beef_mince': _crumble(0xA83E36),
  'pork_mince': _crumble(0xE3A698),
  'steak': _whole(0xA5322E, low: 0x8E2624, size: .42, n: 2, stretch: 1.4, wobble: .12, wet: .45),
  'lamb': _cubes(0xB9514A, 0x842E2A, size: .31, n: 9),
  'bacon': _some(Bit.bacon, .32, 9),
  'sausage': _whole(0xCB7A5E, low: 0xB9634A, size: .15, n: 6, stretch: 2.8, wet: .6),
  'salmon': _whole(0xF28E60, low: 0xE87A4C, size: .30, n: 3, stretch: 1.8, wobble: .08, wet: .6),
  'white_fish': _whole(0xF4EAE0, low: 0xE6D6C8, size: .30, n: 3, stretch: 1.8, wobble: .08, wet: .6),
  'prawns': _some(Bit.prawn, .28, 9),
  'tuna': _crumble(0xD8AA90, size: .12, n: 80),
  'tofu': _cubes(0xFCF6E6, 0xDDCCA4, size: .38, n: 6),

  // Dals, grains, pasta and baking.
  'toor_dal': _beads(0xEBB63C, .055, 170),
  'red_lentils': _beads(0xE9743C, .045, 220),
  'rajma': _beans(0x6E1B16),
  'chickpeas': _some(Bit.chickpea, .13, 52, within: .80),
  'black_beans': _beans(0x2C2126, size: .105, n: 60),
  'white_beans': _beans(0xF0E3C4),
  'besan': _powder(0xDFB950, 0xF6E098),
  'rice': _grain(0xA89878, 0xFFFCF0),
  'short_rice': _grain(0xB0A58C, 0xFFFEF8, plump: 1.5),
  'risotto_rice': _grain(0xA8946C, 0xFAF0D6, plump: 1.6),
  'poha': _some(Bit.parmesan, .13, 110, within: .80, gap: .5),
  'atta': _powder(0xD3B486, 0xEEDDBD),
  'flour': _powder(0xE4DDD0, 0xFFFDF7),
  'sooji': _powder(0xE2CB90, 0xF9ECC6),
  'oats': _crumble(0xE0C596, size: .085, n: 170),
  'couscous': _crumble(0xEFCB7E, size: .04, n: 420),
  'spaghetti': _strands(0xF0CE74, .030),
  'penne': _sticks(0xF1CA6C, long: .34, thick: .13, n: 22, wet: .2),
  'lasagne_sheets': _sheets(0xF4DA90),
  'noodles': _strands(0xF3D996, .040),
  'rice_noodles': _strands(0xF8F3E8, .034),
  'bread': _sheets(0xF1D9AC, crust: 0xB2742E, n: 3, round: .18),
  'buns': _whole(0xD28C3E, low: 0xC27A30, size: .40, n: 3, wet: .35),
  'pita': _rounds(0xEFD6A8, spots: 0xB07C40),
  'tortilla': _rounds(0xF1CD74, spots: 0xB8843A),
  'flour_tortilla': _rounds(0xF6E9D0, spots: 0xC49A60),
  'breadcrumbs': _crumble(0xD9A452, size: .05, n: 320),
  'dumpling_wrappers': _rounds(0xF9F2E2, size: .48, n: 5),
  'puff_pastry': _sheets(0xF5E3B8, n: 3),
  'sugar': _powder(0xD9DFE1, 0xFFFFFF),
  'icing_sugar': _powder(0xE6E6E4, 0xFFFFFF),
  'cocoa': _powder(0x542C16, 0x8C5432),
  'chocolate': _some(Bit.chocolate, .26, 18),
  'ladyfingers': _sticks(0xECC682, long: .80, thick: .19, n: 6, wet: 0),
  'cashew': _beans(0xF0D6A2, size: .15, n: 28),
  'almond': _whole(0xA6642F, low: 0x8E5024, size: .095, n: 34, stretch: 1.6, wet: .15),
  'peanut': _whole(0xDDB078, low: 0xC9965A, size: .085, n: 40, stretch: 1.4, wet: .2),
  'raisin': _some(Bit.raisin, .15, 40, within: .76),

  // Jars and bottles.
  'tinned_tomato': _all([_paste(0xA8261A, 0xE04A30), _some(Bit.tomato, .26, 5, within: .5)]),
  'coconut_milk': _liquid(0xEDEBE4, 0xFFFFFC),
  'corn': _some(Bit.corn, .14, 84, within: .80),
  'olives': _some(Bit.olive, .14, 30, within: .74),
  'kimchi': _some(Bit.kimchi, .24, 40, gap: .45),
  'soy_sauce': _liquid(0x1C0A05, 0x4E2211),
  'fish_sauce': _liquid(0x8A4814, 0xCC802E),
  'miso': _paste(0x98602A, 0xCB924C),
  'gochujang': _paste(0x86140D, 0xC4301C),
  'curry_paste': _paste(0x4C7826, 0x88B04A),
  'tahini': _paste(0xC6A46A, 0xE8D2A4),
  'tamarind': _paste(0x36180D, 0x6C381E),
  'tomato_paste': _paste(0x8C180F, 0xCA3420),
  'mustard': _paste(0xC68E0C, 0xEFC236),
  'mayo': _paste(0xEEE0BA, 0xFFF8E2),
  'vinegar': _liquid(0xD6B472, 0xF4E6BC),
  'honey': _liquid(0xB4660E, 0xF2B23C),
  'stock': _cubes(0xDDAB4E, 0xA87424, size: .40, n: 5),
  'coffee': _powder(0x28130A, 0x5C3622),
  'nori': _sheets(0x22342A, round: .02, n: 3),

  // Oils, spices and the rest of the rack.
  'oil': _liquid(0xD6A21A, 0xF8DE70),
  'olive_oil': _liquid(0x96941A, 0xD4CE56),
  'sesame_oil': _liquid(0x9C5C18, 0xD69838),
  for (final e in spiceTones.entries) e.key: (f) => paintSpice(f, e.key),
  'black_pepper': _powder(0x2C241E, 0x74685E),
  'chilli_flakes': _crumble(0xC43C1E, size: .055, n: 260),
  'mustard_seeds': _beads(0x3C2C24, .035, 300),
  'dry_chilli': (f) {
    for (final p in f.scatter(7, .48, .2)) {
      f.dryChilli(p, .52, f.rnd(0, 6.28));
    }
  },
  'cardamom': _whole(0xA6B878, low: 0x8EA260, size: .10, n: 26, stretch: 1.7, wet: .1),
  'cinnamon': _sticks(0x9C5C2E, long: 1.0, thick: .12, n: 6, wet: 0),
  'paprika': _powder(0x9C2E18, 0xD25A2E),
  'oregano': _crumble(0x74843E, size: .05, n: 300),
  'sesame': (f) {
    f.base(2, 4, const Color(0xFFC9AE78), const Color(0xFFE6D0A0), gloss: .1);
    f.seeds(420, .94, color: const Color(0xFFF6E8C6), size: .055);
  },
  'curry_leaves': _some(Bit.basil, .15, 16),
  'cornflour': _powder(0xEAE6DA, 0xFFFFFA),
  'baking_powder': _powder(0xE8E8E6, 0xFFFFFF),
  'yeast': _crumble(0xC8A678, size: .035, n: 460),
  'vanilla': _liquid(0x2A1208, 0x6C381C),
};
