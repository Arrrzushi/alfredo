import 'package:alfredo/data/ingredients.dart';
import 'package:alfredo/engine/commands.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('what you shout across the kitchen', () {
    for (final (said, type) in const [
      ('next', Next),
      ('Done!', Next),
      ('ho gaya', Next),
      ('aage', Next),
      ('say that again', Repeat),
      ('phir se bolo', Repeat),
      ('how long is left', HowLong),
      ('how much time', HowLong),
      ('kitna time', HowLong),
      ('pause', Pause),
      ('ruko', Pause),
      ('carry on', Resume),
      ('go back', GoBack),
    ]) {
      test('"$said" is $type', () => expect(parseCommand(said).runtimeType, type));
    }

    test('more time, in numbers and words', () {
      int? minutes(String s) => switch (parseCommand(s)) {
        NeedMore(:final minutes) => minutes,
        _ => null,
      };
      expect(minutes('I need 5 more minutes'), 5);
      expect(minutes('ten minutes more'), 10);
      expect(minutes('give me two more minutes please'), 2);
    });

    test('talk that is not for Alfredo does nothing', () {
      for (final s in ['', 'pass me the salt', 'the phone is ringing']) {
        expect(parseCommand(s), isNull, reason: s);
      }
    });
  });

  group('finding an ingredient', () {
    for (final (typed, id) in const [
      ('2 bhindi', 'okra'),
      ('tamatar', 'tomato'),
      ('Yogurt', 'curd'),
      ('red chilli powder', 'chilli_powder'),
      ('dried red chillies', 'dry_chilli'),
      ('onions', 'onion'),
    ]) {
      test('"$typed" is $id', () => expect(matchIngredient(typed)?.id, id));
    }
    test('something else is nothing', () => expect(matchIngredient('bicycle'), isNull));
  });
}
