import 'package:alfredo/services/account.dart';
import 'package:alfredo/services/assistant.dart';
import 'package:alfredo/services/kitchen_store.dart';
import 'package:alfredo/services/spotter_stub.dart';
import 'package:alfredo/services/voice.dart';
import 'package:alfredo/state/kitchen.dart';
import 'package:alfredo/ui/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A clock the test moves by hand.
class _Clock {
  DateTime now = DateTime(2026, 5, 4, 18, 30);
}

void main() {
  late _Clock clock;

  Future<Kitchen> open(WidgetTester tester, {Size size = const Size(390, 844), double text = 1}) async {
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
          assistant: const NoAssistant(),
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

  testWidgets('from an empty plate to serving, in real time', (tester) async {
    final kitchen = await open(tester);
    expect(find.text('What goes on the thali tonight?'), findsOneWidget);
    await press(tester, find.text('Lay a simple dinner'));
    expect(kitchen.chosen, hasLength(5));
    await press(tester, find.text('See the plan'));
    await press(tester, find.text('Start cooking'));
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
    expect(clock.now.difference(end).inMinutes.abs(), lessThan(10));
    expect(kitchen.session, isNull);
    await press(tester, find.text('Back to the thali'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap on the plate opens the dish, a drag off it removes it', (tester) async {
    final kitchen = await open(tester);
    kitchen.setMenu(['dal', 'rice']);
    await settle(tester);
    final rice = find.bySemanticsLabel(RegExp('^Jeera rice, on the thali'));
    await tester.tapAt(tester.getCenter(rice));
    await settle(tester);
    expect(find.text('Take it off the thali'), findsOneWidget);
    await tester.tapAt(const Offset(195, 10));
    await settle(tester);
    expect(find.text('Take it off the thali'), findsNothing);
    await tester.timedDragFrom(tester.getCenter(rice), const Offset(0, 420), const Duration(milliseconds: 300));
    await settle(tester);
    expect(kitchen.has('rice'), isFalse);
  });

  testWidgets('a dish can be dragged from the shelf to the plate', (tester) async {
    final kitchen = await open(tester);
    await tester.timedDragFrom(tester.getCenter(find.text('Phulka')), const Offset(60, -420), const Duration(milliseconds: 400));
    await settle(tester);
    expect(kitchen.has('phulka'), isTrue);
  });

  testWidgets('a phone on its side shows the whole step and the way out', (tester) async {
    await open(tester, size: const Size(844, 390));
    await press(tester, find.text('Lay a simple dinner'));
    await press(tester, find.text('See the plan'));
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
    await press(tester, find.text('See the plan'));
    await press(tester, find.text('Start cooking'));
    await tester.tap(find.bySemanticsLabel('Leave the stove'));
    await settle(tester);
    await press(tester, find.text('Leave and keep the timers'));
    await tester.pageBack().catchError((_) async => tester.tap(find.bySemanticsLabel('Back to the thali')));
    await settle(tester);
    clock.now = clock.now.add(const Duration(minutes: 2));
    await press(tester, find.text('Back to the stove'));
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('the pantry decides what you can make tonight', (tester) async {
    final kitchen = await open(tester);
    await tester.tap(find.text('Pantry'));
    await settle(tester);
    await press(tester, find.text('Try a sample pantry'));
    expect(find.text('A sample pantry, not yours.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'bhindi');
    await settle(tester);
    await press(tester, find.text('Okra'));
    expect(kitchen.inPantry('okra'), isNotNull);
    await press(tester, find.text('Clear it'));
    expect(kitchen.hasSample, isFalse);
    expect(kitchen.inPantry('okra'), isNotNull, reason: 'what you added yourself stays');
  });

  testWidgets('questions are answered without a key, and say so', (tester) async {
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
      kitchen.trySample();
      await settle(tester);
      kitchen
        ..setMenu(['dal', 'aloo_gobi', 'palak', 'raita', 'halwa', 'rice', 'phulka'])
        ..people = 8
        ..burners = 4
        ..addNote('A very long reminder about something that has to be bought before the guests arrive');
      await settle(tester);
      for (final tab in ['Pantry', 'Shopping', 'Thali']) {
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
