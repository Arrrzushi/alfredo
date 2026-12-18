import 'package:alfredo/data/ingredients.dart';
import 'package:alfredo/data/kitchen_items.dart';
import 'package:alfredo/engine/menu.dart';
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
  test('shopping is what the thali needs minus the pantry', () async {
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

  test('ticked shopping moves into the pantry', () async {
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
    final (dish, missing) = k.tonight.first;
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

  test('cooking takes the food out of the pantry', () async {
    final k = await kitchen();
    k
      ..setMenu(['raita'])
      ..put('curd', amount: 5000);
    final used = k.menu.totals['curd']!;
    k.useUp(k.menu);
    expect(k.inPantry('curd')!.amount, closeTo(5000 - used, 1));
  });

  test('five bowls is all a thali holds', () async {
    final k = await kitchen();
    for (final id in ['dal', 'aloo_gobi', 'palak', 'bhindi', 'rajma']) {
      expect(k.toggle(id), isNot(AddResult.full));
    }
    expect(k.toggle('halwa'), AddResult.full);
    expect(k.toggle('rice'), isNot(AddResult.full), reason: 'rice needs no bowl');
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
      ..addNote('milk');
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final again = await kitchen(store);
    expect(again.data.menu, ['dal', 'rice']);
    expect(again.people, 6);
    expect(again.inPantry('rice')!.amount, 750);
    expect(again.data.notes.single.text, 'milk');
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
