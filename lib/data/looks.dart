/// How a dish nobody has drawn before should look. A recipe may say it itself,
/// and what is missing or odd is worked out from its name and ingredients.
library;

import '../engine/dish.dart';

/// A believable colour for each kind of food, and for its second part.
(int, int) usualTones(Base b) => switch (b) {
  Base.gravy => (0xC9762A, 0x8A4414),
  Base.soup => (0xD98A3A, 0xA85E1C),
  Base.noodleSoup => (0xC68A3C, 0xF0D592),
  Base.creamy => (0xF3EAD2, 0xD9C79C),
  Base.dip => (0xE2C894, 0xB8935A),
  Base.stew => (0xA64A20, 0x6A260E),
  Base.rice => (0xFBF6E9, 0xD9A93A),
  Base.friedRice => (0xEBC878, 0xC4902E),
  Base.risotto => (0xEAD7A8, 0xC9A668),
  Base.noodles => (0xD09A4C, 0x8A5218),
  Base.spaghetti => (0xF0CF88, 0xC23A1C),
  Base.pasta => (0xF0CC80, 0xC44420),
  Base.lasagne => (0xC7431E, 0xF3D58C),
  Base.stirFry => (0xB5702A, 0x6E3A10),
  Base.salad => (0x8FBF4A, 0xD8452E),
  Base.beans => (0xA84E22, 0x6E2A10),
  Base.crumble => (0xCB9144, 0x94581E),
  Base.scramble => (0xF4C94C, 0xD89A24),
  Base.roast => (0xC98A34, 0x8A5218),
  Base.fries => (0xEDB440, 0xC07E1E),
  Base.steak => (0x6E3A1E, 0xB84A3A),
  Base.chicken => (0xBE7A2A, 0x7A4212),
  Base.fish => (0xE9C28A, 0xB8752E),
  Base.meatballs => (0x7E3E1C, 0xB83A1C),
  Base.skewers => (0xA85A22, 0x5E2A0C),
  Base.fritters => (0xCB8628, 0x8A4B12),
  Base.dumplings => (0xF3E2BE, 0xB87428),
  Base.sushi => (0xFCFAF3, 0x22301F),
  Base.tacos => (0xE9BE62, 0x7A3A18),
  Base.wrap => (0xE6C38C, 0xB0702C),
  Base.burger => (0xC98538, 0x5A2C12),
  Base.sandwich => (0xD09A50, 0xF2AE2C),
  Base.toast => (0xBE7E3C, 0xE6C080),
  Base.pizza => (0xC93A1C, 0xE3B877),
  Base.flatbread => (0xE6C48F, 0x8A5526),
  Base.friedEggs => (0xC9401E, 0xE6BE68),
  Base.omelette => (0xF4C94C, 0xE0A22E),
  Base.pancakes => (0xD99A48, 0x9C5A1C),
  Base.cake => (0x8A5228, 0xF3E3C4),
  Base.cookies => (0xC98C46, 0x8A5420),
  Base.iceCream => (0xF6E7C4, 0xD97A8A),
};

/// The first word that fits decides. Order matters: "noodle soup" is a soup
/// with noodles, "fried rice" is not plain rice.
const _byName = <(String, Base)>[
  ('ramen|noodle soup|pho\\b|laksa|udon|soba soup', Base.noodleSoup),
  ('fried rice|biryani|pilaf|pilau|jambalaya|paella|poha|nasi goreng|bibimbap', Base.friedRice),
  ('risotto|congee|khichdi|polenta|grits', Base.risotto),
  ('lasagn|moussaka|gratin|casserole|cottage pie|shepherd|tiramisu|enchilada', Base.lasagne),
  ('mac and cheese|penne|rigatoni|fusilli|gnocchi|ravioli|tortellini|orzo|macaroni|pasta bake', Base.pasta),
  ('spaghetti|linguine|tagliatelle|fettuccine|carbonara|bolognese|pasta|alfredo', Base.spaghetti),
  ('noodle|chow mein|pad thai|lo mein|yakisoba|japchae|stir.?fried udon', Base.noodles),
  ('pizza|flammkuchen|tarte', Base.pizza),
  ('burger|slider', Base.burger),
  ('taco|tostada', Base.tacos),
  ('burrito|wrap|quesadilla|crepe|dosa|spring roll|kathi', Base.wrap),
  ('dumpling|gyoza|wonton|momo|pierogi|bao|dim sum', Base.dumplings),
  ('sushi|onigiri|maki|nigiri|kimbap', Base.sushi),
  ('shakshuka|huevos|fried egg|eggs? in', Base.friedEggs),
  ('omelette|omelet|frittata|tortilla espa', Base.omelette),
  ('scrambled', Base.scramble),
  ('pancake|waffle|blini|hotcake', Base.pancakes),
  ('cookie|biscuit|shortbread|macaroon', Base.cookies),
  ('ice cream|sorbet|gelato|kulfi|granita', Base.iceCream),
  ('crumble|cobbler|halwa|granola|crisp\\b', Base.crumble),
  ('cake|brownie|muffin|pie\\b|tart\\b|cheesecake|pudding|loaf|bread\\b', Base.cake),
  ('toast|bruschetta|crostini', Base.toast),
  ('sandwich|toastie|panini|blt|sub\\b', Base.sandwich),
  ('naan|roti|paratha|flatbread|phulka|chapati|focaccia', Base.flatbread),
  ('steak|chops?\\b|brisket|lamb rack|roast beef', Base.steak),
  ('meatball|falafel|kofta|arancini|croquette', Base.meatballs),
  ('skewer|kebab|satay|tikka|yakitori|souvlaki', Base.skewers),
  ('fritter|pakora|tempura|fried chicken|wings|nugget|bhaji|karaage|popcorn', Base.fritters),
  ('fries|wedges|chips', Base.fries),
  ('salmon|cod\\b|fish|trout|tuna steak|sea bass|mackerel', Base.fish),
  ('salad|slaw|tabbouleh|ceviche|poke', Base.salad),
  ('hummus|guacamole|dip|baba|pesto|raita|tzatziki', Base.dip),
  ('porridge|oatmeal|yog|custard|kheer|panna cotta|mousse|chia', Base.creamy),
  ('soup|broth|bisque|chowder|gazpacho|rasam', Base.soup),
  ('curry|masala|korma|dal\\b|daal|tikka masala|vindaloo|gravy|paneer', Base.gravy),
  ('chilli|chili|beans|chole|rajma', Base.beans),
  ('stew|tagine|goulash|ragu|ragout|bourguignon|casserole|jjigae|hotpot|ratatouille', Base.stew),
  ('roast chicken|roast|chicken thigh|chicken breast|schnitzel|katsu|shawarma', Base.chicken),
  ('potato|roasted veg|tray bake|vegetables', Base.roast),
  ('rice', Base.rice),
  ('stir.?fry|wok|chicken|beef|pork|tofu|prawn|greens', Base.stirFry),
];

const _byIngredient = <String, Bit>{
  'chicken': Bit.chicken, 'whole_chicken': Bit.chicken, 'beef_mince': Bit.beef, 'steak': Bit.beef, 'lamb': Bit.beef, 'pork_mince': Bit.pork,
  'bacon': Bit.bacon, 'sausage': Bit.sausage, 'prawns': Bit.prawn, 'salmon': Bit.fish, 'white_fish': Bit.fish, 'tofu': Bit.tofu, 'paneer': Bit.paneer,
  'broccoli': Bit.broccoli, 'carrot': Bit.carrot, 'peas': Bit.pea, 'corn': Bit.corn, 'pepper': Bit.redPepper, 'mushroom': Bit.mushroom,
  'tomato': Bit.tomato, 'cherry_tomato': Bit.cherryTomato, 'cucumber': Bit.cucumber, 'onion': Bit.onion, 'red_onion': Bit.redOnion, 'potato': Bit.potato,
  'cauliflower': Bit.cauliflower, 'okra': Bit.okra, 'black_beans': Bit.kidneyBean, 'rajma': Bit.kidneyBean, 'chickpeas': Bit.chickpea, 'olives': Bit.olive,
  'cheddar': Bit.cheese, 'feta': Bit.feta, 'mozzarella': Bit.mozzarella, 'lettuce': Bit.lettuce, 'spinach': Bit.spinach, 'bok_choy': Bit.spinach,
  'cabbage': Bit.cabbage, 'avocado': Bit.avocado, 'kimchi': Bit.kimchi, 'berries': Bit.berry, 'banana': Bit.banana, 'chocolate': Bit.chocolate,
};
const _topIngredient = <String, Bit>{
  'basil': Bit.basil, 'coriander': Bit.coriander, 'parsley': Bit.parsley, 'mint': Bit.mint, 'scallion': Bit.scallion, 'sesame': Bit.sesame,
  'parmesan': Bit.parmesan, 'lemon': Bit.lemon, 'lime': Bit.lime, 'green_chilli': Bit.chilli, 'chilli_flakes': Bit.chilli, 'nori': Bit.nori,
  'peanut': Bit.nuts, 'cashew': Bit.nuts, 'almond': Bit.nuts, 'cream': Bit.cream, 'black_pepper': Bit.pepper, 'honey': Bit.syrup, 'icing_sugar': Bit.sugar,
};

Look readLook(Object? json, {required String name, required List<Ingredient> ingredients, Course course = Course.main}) {
  final m = json is Map ? json.cast<String, Object?>() : const <String, Object?>{};
  final low = name.toLowerCase();
  final base = _named(Base.values, m['base']) ??
      _byName.where((e) => RegExp(e.$1).hasMatch(low)).firstOrNull?.$2 ??
      switch (course) {
        Course.dessert => Base.cake,
        Course.salad => Base.salad,
        Course.rice => Base.rice,
        Course.bread => Base.flatbread,
        _ => Base.stew,
      };
  final (one, two) = usualTones(base);
  List<Bit> bits(String key, Map<String, Bit> from, int most) {
    final said = [for (final b in (m[key] is List ? m[key]! as List : const [])) ?_named(Bit.values, b)];
    final out = said.isNotEmpty ? said : [for (final i in ingredients) ?from[i.id]];
    return out.toSet().take(most).toList();
  }

  return Look(base, _tone(m['tone']) ?? one, _tone(m['tone2']) ?? two, bits('bits', _byIngredient, 5), bits('top', _topIngredient, 4));
}

T? _named<T extends Enum>(List<T> all, Object? o) {
  if (o is! String) return null;
  final want = o.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
  return all.where((v) => v.name.toLowerCase() == want).firstOrNull;
}

/// A colour food can have. Blue soup is a misreading, not a dish.
int? _tone(Object? o) {
  if (o is! String) return null;
  final hex = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(o.trim());
  if (hex == null) return null;
  final v = int.parse(hex[1]!, radix: 16);
  final r = v >> 16, g = v >> 8 & 255, b = v & 255;
  if (b > r + 25 && b > g + 10) return null;
  if (r + g + b < 60) return 0x33231A;
  return v;
}
