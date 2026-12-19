import 'dart:convert';
import 'dart:io';

import 'package:alfredo/data/dishes.dart';
import 'package:alfredo/engine/dish.dart';
import 'package:alfredo/engine/suggest.dart';
import 'package:alfredo/services/account.dart';
import 'package:alfredo/services/assistant.dart';
import 'package:alfredo/services/kitchen_store.dart';
import 'package:alfredo/services/spotter_stub.dart';
import 'package:alfredo/services/voice.dart';
import 'package:alfredo/state/kitchen.dart';
import 'package:alfredo/ui/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A clock the test moves by hand.
class _Clock {
  DateTime now = DateTime(2026, 5, 4, 18, 30);
}

void main() {
  late _Clock clock;

  Future<Kitchen> open(WidgetTester tester, {Size size = const Size(390, 844), double text = 1, Assistant? ai}) async {
    SharedPreferences.setMockInitialValues({});
    clock = _Clock();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    // Motion never settles on a steaming plate, so the tests run without it.
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final kitchen = Kitchen(MemoryKitchenStore(), clock: () => clock.now);
    await kitchen.load();
    addTearDown(kitchen.dispose);
    await tester.pumpWidget(
      AlfredoApp(
        kitchen: kitchen,
        services: Services(
          account: const NoAccount(),
          assistant: ai ?? KitchenAssistant(server: '', texts: () => File('assets/ai.json').readAsString()),
          spotter: deviceSpotter(),
          speaker: SilentSpeaker(),
          microphone: NoMicrophone(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    return kitchen;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> press(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pump();
    await tester.tap(what);
    await settle(tester);
  }

  Finder button(String text) => find.text(text).hitTestable();

  testWidgets('the table is full when you come in, and one tap cooks', (tester) async {
    final kitchen = await open(tester);
    expect(kitchen.chosen, isEmpty);
    final first = kitchen.meals.first;
    expect(find.text(first.main.name), findsOneWidget);
    await press(tester, button('Cook this'));
    expect(kitchen.data.menu, [for (final d in first.dishes) d.id]);
    expect(find.text('Start cooking'), findsOneWidget);
  });

  testWidgets('plates can be flicked through', (tester) async {
    final kitchen = await open(tester);
    final meals = kitchen.meals;
    for (var i = 1; i < 4; i++) {
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1400);
      await settle(tester);
      expect(find.text(meals[i].main.name), findsOneWidget);
    }
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1400);
    await settle(tester);
    expect(find.text(meals[2].main.name), findsOneWidget);
  });

  testWidgets('from a plate to serving, in real time', (tester) async {
    final kitchen = await open(tester);
    kitchen
      ..setMenu(['dal', 'rice', 'raita'])
      ..put('curd', amount: 2000);
    await settle(tester);
    await press(tester, button('See the plan'));
    await press(tester, button('Start cooking'));
    expect(kitchen.session, isNotNull, reason: 'a meal on the stove survives a restart');

    final plan = kitchen.plan;
    final end = clock.now.add(Duration(seconds: plan.length));
    var guard = 0;
    while (find.text('Serve now').evaluate().isEmpty && guard++ < 900) {
      clock.now = clock.now.add(const Duration(seconds: 10));
      await tester.pump(const Duration(milliseconds: 250));
      final left = find.text('0:00').evaluate().isNotEmpty || find.text('over').evaluate().isNotEmpty;
      if (left) await press(tester, find.text('Done'));
    }
    expect(find.text('Serve now'), findsOneWidget);
    expect(find.text(Cuisine.indian.hello), findsOneWidget);
    expect(clock.now.difference(end).inMinutes.abs(), lessThan(10));
    expect(kitchen.session, isNull);

    // What was eaten leaves the kitchen, and the table is free again.
    await press(tester, find.text('Take it out of the kitchen'));
    expect(kitchen.inPantry('curd')!.amount, lessThan(2000));
    expect(kitchen.chosen, isEmpty);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(kitchen.inPantry('curd')!.amount, 2000);
    expect(tester.takeException(), isNull);
  });

  testWidgets('something from the oven, start to finish', (tester) async {
    final kitchen = await open(tester);
    final baked = dishes.firstWhere((d) => d.needsOven && d.course == Course.main);
    kitchen.setMenu([baked.id]);
    await settle(tester);
    await press(tester, button('See the plan'));
    expect(find.bySemanticsLabel(RegExp('in the oven at')), findsWidgets);
    await press(tester, button('Watch a practice run, about a minute'));
    var seen = false;
    for (var i = 0; i < 900 && find.text('Serve now').evaluate().isEmpty; i++) {
      clock.now = clock.now.add(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
      seen |= find.bySemanticsLabel(RegExp('^Oven at ')).evaluate().isNotEmpty;
    }
    expect(seen, isTrue);
    expect(find.text('Serve now'), findsOneWidget);
    await press(tester, find.text('Back to the plan'));
    expect(kitchen.chosen, hasLength(1), reason: 'a practice run eats nothing');
  });

  testWidgets('a tap on the plate opens the dish, a pull takes it off', (tester) async {
    final kitchen = await open(tester);
    kitchen.setMenu(['dal', 'rice']);
    await settle(tester);
    final rice = find.bySemanticsLabel(RegExp('^Jeera rice, on the table'));
    await tester.tapAt(tester.getCenter(rice));
    await settle(tester);
    expect(find.text('Take it off the table'), findsOneWidget);
    await tester.tapAt(const Offset(195, 10));
    await settle(tester);
    expect(find.text('Take it off the table'), findsNothing);
    await tester.timedDragFrom(tester.getCenter(rice), const Offset(0, 420), const Duration(milliseconds: 300));
    await settle(tester);
    expect(kitchen.has('rice'), isFalse);
  });

  testWidgets('a dish can be dragged from the shelf to the plate', (tester) async {
    final kitchen = await open(tester);
    kitchen.setMenu(['dal']);
    await settle(tester);
    await tester.timedDragFrom(tester.getCenter(button('Phulka')), const Offset(60, -420), const Duration(milliseconds: 400));
    await settle(tester);
    expect(kitchen.has('phulka'), isTrue);
  });

  testWidgets('the same food on another plate', (tester) async {
    final kitchen = await open(tester);
    kitchen.setMenu(['dal', 'rice']);
    await settle(tester);
    await press(tester, find.bySemanticsLabel('Serve it on something else'));
    await press(tester, find.text('Bento box'));
    expect(kitchen.ware, Ware.bento);
  });

  testWidgets('what you feel like changes what is on the table', (tester) async {
    final kitchen = await open(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^What do you feel like')));
    await settle(tester);
    await press(tester, find.text('Starving'));
    await press(tester, find.text('Soupy'));
    await press(tester, find.text('Vegetarian'));
    await press(tester, find.textContaining(RegExp('^Show me')));
    expect(kitchen.taste.hunger, Hunger.starving);
    expect(kitchen.portion, greaterThan(1));
    for (final m in kitchen.meals) {
      expect(m.main.moods, contains(Mood.soupy));
      expect(m.dishes.every((d) => Diet.vegetarian.allows(contentsOf(d))), isTrue);
    }
    expect(find.text(kitchen.meals.first.main.name), findsOneWidget);
  });

  testWidgets('a dish nobody has heard of is written, checked and put on the table', (tester) async {
    final ramen = File('test/recorded/ramen.json').readAsStringSync();
    final ai = KitchenAssistant(
      server: '',
      texts: () async => File('assets/ai.json').readAsStringSync(),
      key: const OwnKey(Provider.groq, 'test-key', 'openai/gpt-oss-120b'),
      client: MockClient((_) async => http.Response.bytes(
        utf8.encode(jsonEncode({
          'choices': [
            {
              'message': {'content': ramen},
            },
          ],
        })),
        200,
      )),
    );
    final kitchen = await open(tester, ai: ai);
    await tester.tap(find.bySemanticsLabel(RegExp('^What do you feel like')));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'grandmother zzyzx');
    await settle(tester);
    await press(tester, find.text('Write me this recipe'));
    await settle(tester);
    expect(kitchen.own, hasLength(1));
    expect(kitchen.chosen.map((d) => d.id), contains(kitchen.own.single.id));
    expect(find.textContaining('nobody has cooked it yet'), findsOneWidget);
    forgetDish(kitchen.own.single.id);
  });

  testWidgets('without AI it says so, and shows the way', (tester) async {
    await open(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^What do you feel like')));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'grandmother zzyzx');
    await settle(tester);
    expect(find.textContaining('has no recipe for "grandmother zzyzx"'), findsOneWidget);
    await press(tester, find.text('Let AI write any dish'));
    expect(find.text('Get a free key'), findsOneWidget);
    await press(tester, find.text('Check and use it'));
    expect(find.text('Paste the key first.'), findsOneWidget);
  });

  testWidgets('the cookbook finds dishes, and one can be cooked from there', (tester) async {
    final kitchen = await open(tester);
    await tester.tap(find.text('Cookbook'));
    await settle(tester);
    expect(find.text('Italian'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'carbonara');
    await settle(tester);
    final found = kitchen.suggester.search(text: 'carbonara').first;
    await press(tester, find.text(found.name).last);
    expect(find.text('How it goes'), findsOneWidget);
    await press(tester, find.text('Cook this'));
    expect(kitchen.data.menu, [found.id]);
    expect(find.text('Start cooking'), findsOneWidget);
  });

  testWidgets('the kitchen reads a line and says what you can make', (tester) async {
    final kitchen = await open(tester);
    await tester.tap(find.text('Kitchen'));
    await settle(tester);
    await press(tester, find.text('Try a sample kitchen'));
    expect(find.text('A sample kitchen, not yours.'), findsOneWidget);
    expect(find.textContaining(RegExp('You can make|Closest to')), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '2 aubergines, half a cabbage');
    await settle(tester);
    expect(find.textContaining('Puts away', findRichText: true), findsOneWidget);
    await press(tester, find.bySemanticsLabel('Put it away'));
    expect(kitchen.inPantry('aubergine')!.amount, 2);
    expect(kitchen.inPantry('cabbage'), isNotNull);
    await press(tester, find.text('Clear it'));
    expect(kitchen.hasSample, isFalse);
    expect(kitchen.inPantry('aubergine'), isNotNull, reason: 'what you added yourself stays');
  });

  testWidgets('a phone on its side shows the whole step and the way out', (tester) async {
    final kitchen = await open(tester, size: const Size(844, 390));
    kitchen.setMenu(['dal', 'rice', 'raita', 'phulka']);
    await settle(tester);
    await press(tester, button('See the plan'));
    await press(tester, find.text('Watch a practice run, about a minute'));

    var steps = 0;
    for (var i = 0; i < 600 && find.text('Serve now').evaluate().isEmpty; i++) {
      for (final e in find.byType(SingleChildScrollView).evaluate()) {
        final scroll = find.descendant(of: find.byWidget(e.widget), matching: find.byType(Scrollable));
        final position = tester.state<ScrollableState>(scroll.first).position;
        if (position.axis != Axis.vertical) continue;
        steps++;
        expect(position.maxScrollExtent, 0, reason: 'nothing is cut off at ${clock.now}');
      }
      clock.now = clock.now.add(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(steps, greaterThan(50));
    await settle(tester);
    expect(tester.getRect(find.text('Back to the plan')).bottom, lessThan(390));
    await press(tester, find.text('Back to the plan'));
    expect(find.text('Start cooking'), findsOneWidget);
  });

  testWidgets('leaving the stove keeps the timers', (tester) async {
    final kitchen = await open(tester);
    kitchen.setMenu(['dal', 'rice']);
    await settle(tester);
    await press(tester, button('See the plan'));
    await press(tester, find.text('Start cooking'));
    await tester.tap(find.bySemanticsLabel('Leave the stove'));
    await settle(tester);
    await press(tester, find.text('Leave and keep the timers'));
    await tester.tap(find.bySemanticsLabel('Back to the table'));
    await settle(tester);
    clock.now = clock.now.add(const Duration(minutes: 2));
    await press(tester, button('Back to the stove'));
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('questions are answered without AI, and say so', (tester) async {
    final kitchen = await open(tester);
    kitchen.setMenu(['dal', 'rice', 'phulka']);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Ask Alfredo'));
    await settle(tester);
    await press(tester, find.text('Why this order?'));
    expect(find.text('Worked out on this device'), findsOneWidget);
  });

  // Overflow throws in tests, so walking through every screen is the check.
  for (final (size, text) in const [
    (Size(360, 740), 1.0),
    (Size(390, 844), 1.3),
    (Size(390, 844), 2.0),
    (Size(320, 568), 1.0),
    (Size(844, 390), 1.0),
    (Size(844, 390), 1.3),
    (Size(834, 1194), 1.0),
    (Size(1440, 900), 1.0),
    (Size(1440, 900), 1.5),
  ]) {
    testWidgets('fits ${size.width.round()} by ${size.height.round()} at text size $text', (tester) async {
      final kitchen = await open(tester, size: size, text: text);
      await tester.tap(find.bySemanticsLabel(RegExp('^What do you feel like')));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'a very long wish that no library in the world could ever grant');
      await settle(tester);
      await press(tester, find.bySemanticsLabel('Close'));
      kitchen.trySample();
      await settle(tester);
      kitchen
        ..setMenu(['dal', 'aloo_gobi', 'palak', 'raita', 'rice', 'phulka'])
        ..people = 8
        ..burners = 4
        ..addNote('A very long reminder about something that has to be bought before the guests arrive');
      await settle(tester);
      for (final tab in ['Cookbook', 'Kitchen', 'Shopping', 'Table']) {
        await tester.tap(find.text(tab).last);
        await settle(tester);
      }
      await tester.tap(find.bySemanticsLabel('Settings'));
      await settle(tester);
      await tester.tapAt(const Offset(4, 4));
      await settle(tester);
      await tester.tap(find.bySemanticsLabel(RegExp('^Dinner at .* Change')));
      await settle(tester);
      await press(tester, find.text('Done'));
      await press(tester, find.text('See the plan'));
      await press(tester, find.text('Start cooking'));
      for (var i = 0; i < 12; i++) {
        clock.now = clock.now.add(const Duration(seconds: 170));
        await tester.pump(const Duration(milliseconds: 250));
        final done = find.text('Done');
        if (done.evaluate().isNotEmpty) await press(tester, done);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
