import 'package:alfredo/data/dishes.dart';
import 'package:alfredo/data/ingredients.dart';
import 'package:alfredo/data/kitchen_items.dart';
import 'package:alfredo/engine/dish.dart';
import 'package:alfredo/engine/menu.dart';
import 'package:alfredo/engine/suggest.dart';
import 'package:alfredo/services/kitchen_store.dart';
import 'package:alfredo/state/kitchen.dart';
import 'package:alfredo/state/talk.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 5, 4, 18);

Future<Kitchen> kitchen([KitchenStore? store]) async {
  final k = Kitchen(store ?? MemoryKitchenStore(), clock: () => _now);
  await k.load();
  return k;
}

void main() {
  test('shopping is what the table needs minus what is in the kitchen', () async {
    final k = await kitchen();
    k.setMenu(['raita']);
    Missing? curd() => k.shopping.where((m) => m.ingredient.id == 'curd').firstOrNull;
    final all = curd()!.amount;
    k.put('curd', amount: all / 2);
    expect(curd()!.amount, closeTo(all / 2, 1));
    k.put('curd', amount: all);
    expect(curd(), isNull);
    k.people = 8;
    expect(curd(), isNotNull, reason: 'more people need more');
  });

  test('ticked shopping moves into the kitchen', () async {
    final k = await kitchen();
    k.setMenu(['kachumber']);
    final before = k.shopping.length;
    k
      ..tick('cucumber')
      ..tick('tomato')
      ..addNote('matches');
    expect(k.unpack(), 2);
    expect(k.shopping, hasLength(before - 2));
    expect(k.inPantry('tomato')!.bestBefore, isNotNull);
    expect(k.data.notes.single.text, 'matches');
  });

  test('with everything in the house, a dish comes first', () async {
    final k = await kitchen();
    for (final id in ['okra', 'onion', 'oil', 'salt', 'turmeric', 'chilli_powder', 'coriander_powder', 'cumin', 'amchur']) {
      k.put(id, amount: ingredients[id]!.basic ? null : 2000);
    }
    final (dish, missing) = k.canMake.first;
    expect(dish.id, 'bhindi');
    expect(missing, isEmpty);
  });

  test('food that will not wait is found, oldest first', () async {
    final k = await kitchen();
    k
      ..put('rice', amount: 500)
      ..put('curd', amount: 400, bestBefore: _now.add(const Duration(days: 2)))
      ..put('spinach', amount: 400, bestBefore: _now);
    expect([for (final p in k.useSoon) p.ingredient], ['spinach', 'curd']);
    expect(answer(LocalQuestion.useFirst, k), contains('spinach'));
  });

  test('cooking takes the food out of the kitchen, and it can be put back', () async {
    final k = await kitchen();
    k
      ..setMenu(['raita'])
      ..put('curd', amount: 5000)
      ..put('cucumber', amount: 1);
    final needs = k.menu.totals['curd']!;
    final used = k.useUp(k.menu);
    expect(k.inPantry('curd')!.amount, closeTo(5000 - needs, 1));
    expect(k.inPantry('cucumber'), isNull, reason: 'nothing is left of it');
    k.putBack(used);
    expect(k.inPantry('curd')!.amount, 5000);
    expect(k.inPantry('cucumber')!.amount, 1);
  });

  test('a table holds six dishes, with the main one in front', () async {
    final k = await kitchen();
    for (final id in ['rice', 'dal', 'raita', 'phulka', 'aloo_gobi', 'kachumber']) {
      expect(k.toggle(id), AddResult.added, reason: id);
    }
    expect(k.chosen.first.id, 'dal', reason: 'rice was picked first, but it goes beside');
    expect(k.toggle('halwa'), AddResult.full);
    expect(k.toggle('rice'), AddResult.removed);
    expect(k.toggle('halwa'), AddResult.added);
  });

  test('a typed line is put away where it belongs', () async {
    final k = await kitchen();
    k.addLine('6 eggs, half a cabbage, peas in the freezer, 500 g rice, dragon fruit');
    expect(k.inPantry('egg')!.amount, 6);
    expect(k.inPlace(Place.fridge).map((p) => p.ingredient), containsAll(['egg', 'cabbage']));
    expect(k.inPantry('peas')!.where, Place.freezer);
    expect(k.inPantry('rice')!.where, Place.cupboard);
    expect(k.pantry, hasLength(5), reason: 'what Alfredo has never heard of is kept too');
    k.addLine('2 eggs');
    expect(k.inPantry('egg')!.amount, 8);
  });

  test('the freezer stops the clock', () async {
    final k = await kitchen();
    k.put('chicken', amount: 500, bestBefore: _now.add(const Duration(days: 1)));
    expect(k.useSoon.single.ingredient, 'chicken');
    k.change('chicken', place: Place.freezer);
    expect(k.useSoon, isEmpty);
    expect(k.inPantry('chicken')!.daysLeft(_now), greaterThan(30));
  });

  test('a swap changes the shopping, and can be undone', () async {
    final k = await kitchen();
    final d = dishes.firstWhere((d) => d.needs.any((n) => n.ingredient == 'cream'));
    k.setMenu([d.id]);
    bool needs(String id) => k.shopping.any((m) => m.ingredient.id == id);
    expect(needs('cream'), isTrue);
    k.swap(d.id, 'cream', 'coconut_milk');
    expect(needs('cream'), isFalse);
    expect(needs('coconut_milk'), isTrue);
    k.swap(d.id, 'cream', null);
    expect(needs('cream'), isTrue);
  });

  test('hunger and people change what has to be bought', () async {
    final k = await kitchen();
    k.setMenu(['rice']);
    double rice() => k.shopping.firstWhere((m) => m.ingredient.id == 'rice').amount;
    final normal = rice();
    k.taste = const Taste(hunger: Hunger.starving);
    expect(rice(), greaterThan(normal * 1.25));
    k.taste = const Taste(hunger: Hunger.nibble);
    expect(rice(), lessThan(normal * .7));
  });

  test('a later dinner moves the start', () async {
    final k = await kitchen();
    k
      ..setMenu(['dal', 'rice'])
      ..wanted = _now.add(const Duration(hours: 3));
    expect(k.tooSoon, isFalse);
    expect(k.startBy.add(Duration(seconds: k.plan.length)), k.serveAt);
    k.wanted = _now.add(const Duration(minutes: 5));
    expect(k.tooSoon, isTrue);
  });

  test('everything survives a restart', () async {
    final store = MemoryKitchenStore();
    final k = await kitchen(store);
    k
      ..setMenu(['dal', 'rice'])
      ..people = 6
      ..put('rice', amount: 750)
      ..taste = const Taste(hunger: Hunger.starving, moods: {Mood.spicy}, cuisines: {Cuisine.thai}, minutes: 30, avoid: {Holds.nuts})
      ..ware = Ware.bento
      ..addLine('dragon fruit')
      ..addNote('milk');
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final again = await kitchen(store);
    expect(again.data.menu, ['dal', 'rice']);
    expect(again.people, 6);
    expect(again.inPantry('rice')!.amount, 750);
    expect(again.data.notes.single.text, 'milk');
    expect(again.taste.toJson(), k.taste.toJson());
    expect(again.ware, Ware.bento);
    expect(again.pantry, hasLength(2));
  });

  test('one cucumber, two cucumbers', () {
    expect(nameFor(ingredients['cucumber']!, 1), 'Cucumber');
    expect(nameFor(ingredients['tomato']!, 1), 'Tomato');
    expect(nameFor(ingredients['green_chilli']!, 1), 'Green chilli');
    expect(nameFor(ingredients['cucumber']!, 2), 'Cucumbers');
    expect(nameFor(ingredients['rice']!, 1), 'Basmati rice');
  });

  test('days left are calendar days', () {
    final late_ = PantryItem(ingredient: 'curd', bestBefore: DateTime(2026, 5, 5, 1));
    expect(late_.daysLeft(DateTime(2026, 5, 4, 23)), 1);
  });
}
