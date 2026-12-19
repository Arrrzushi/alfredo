import 'package:alfredo/data/ingredients.dart';
import 'package:alfredo/data/quick_add.dart';
import 'package:alfredo/engine/dish.dart';
import 'package:alfredo/engine/measure.dart';
import 'package:flutter_test/flutter_test.dart';

final friday = DateTime(2026, 12, 18, 18);

Entry read(String s) => readPantryLine(s, friday).single;

void main() {
  test('numbers the way people write them', () {
    for (final (text, n) in [
      ('6 eggs', 6.0), ('1½ onions', 1.5), ('1 1/2 cups', 1.5), ('half a cabbage', .5), ('half a dozen eggs', 6.0), ('a dozen eggs', 12.0),
      ('two and a half kilos', 2.5), ('2-3 carrots', 2.5), ('500g rice', 500.0), ('1,5 l milk', 1.5), ('a couple of limes', 2.0), ('2 x tins', 2.0),
    ]) {
      expect(takeNumber(text).$1, n, reason: text);
    }
    expect(takeNumber('eggs').$1, isNull);
  });

  test('the line from the brief', () {
    final e = readPantryLine('6 eggs, half a cabbage', friday);
    expect([for (final x in e) (x.ingredient.id, x.amount)], [('egg', 6.0), ('cabbage', 450.0)]);
  });

  test('units become the ones the pantry uses', () {
    for (final (text, id, amount) in [
      ('1.5 kg potatoes', 'potato', 8.75), ('3 chicken thighs', 'chicken', 360.0), ('2 tins of tomatoes', 'tinned_tomato', 800.0),
      ('a bunch of coriander', 'coriander', 40.0), ('1 litre of milk', 'milk', 1000.0), ('a loaf of bread', 'bread', 16.0),
      ('2 cups of rice', 'rice', 384.0), ('a tin of coconut milk', 'coconut_milk', 400.0), ('a bulb of garlic', 'garlic', 10.0),
      ('200g leftover paneer', 'paneer', 200.0), ('4 slices of bread', 'bread', 4.0), ('2 onions', 'onion', 2.0),
    ]) {
      final e = read(text);
      expect((e.ingredient.id, e.amount), (id, amount), reason: text);
    }
    expect(read('spinach').amount, isNull);
  });

  test('places and dates', () {
    final e = readPantryLine('500 g chicken in the freezer, milk until monday; yoghurt in 3 days\nprawns by 24 dec and salad tomorrow', friday);
    expect([for (final x in e) x.ingredient.id], ['chicken', 'milk', 'curd', 'prawns', 'lettuce']);
    expect(e[0].place, Place.freezer);
    expect(e[1].bestBefore, DateTime(2026, 12, 21));
    expect(e[2].bestBefore, DateTime(2026, 12, 21));
    expect(e[3].bestBefore, DateTime(2026, 12, 24));
    expect(e[4].bestBefore, DateTime(2026, 12, 19));
  });

  test('what it does not know is kept, not guessed wrong', () {
    final e = read('300 ml almond milk');
    expect(e.ingredient.own, isTrue);
    expect(e.ingredient.name, 'Almond milk');
    expect(e.ingredient.contains, {Holds.nuts});
    expect(read('2 jackfruit').ingredient.own, isTrue);
    expect(exactIngredient('rice flour'), isNull);
    expect(exactIngredient('fresh basil leaves')!.id, 'basil');
    expect(readPantryLine(' , ,and ', friday), isEmpty);
  });
}
