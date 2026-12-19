import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:alfredo/data/dishes.dart';
import 'package:alfredo/engine/dish.dart';
import 'package:alfredo/engine/menu.dart';
import 'package:alfredo/engine/planner.dart';
import 'package:alfredo/data/ingredients.dart';
import 'package:alfredo/engine/suggest.dart';
import 'package:alfredo/services/assistant.dart';
import 'package:alfredo/services/kitchen_store.dart';
import 'package:alfredo/state/kitchen.dart';
import 'package:alfredo/state/recipes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Nothing here reaches the internet. Every answer is recorded or made up.

http.Response json_(Object body, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), status);

http.Response geminiSays(String text) => json_({
  'candidates': [
    {
      'content': {
        'parts': [
          {'text': text},
        ],
      },
    },
  ],
});

http.Response openAiSays(String text) => json_({
  'choices': [
    {
      'message': {'role': 'assistant', 'content': text},
    },
  ],
});

Future<String> texts() => File('assets/ai.json').readAsString();

typedef Answer = Future<http.Response> Function(http.Request);

KitchenAssistant withKey(Provider p, Answer on) => KitchenAssistant(client: MockClient(on), server: '', texts: texts, key: OwnKey(p, 'test-key', p.models.first));

Future<AssistantProblem?> problem(Future<Object?> Function() job) async {
  try {
    await job();
    return null;
  } on AssistantProblem catch (e) {
    return e;
  }
}

void main() {
  final ramen = File('test/recorded/ramen.json').readAsStringSync();

  group('Gemini', () {
    test('gets the question, the kitchen and the key in a header', () async {
      late http.Request sent;
      final answer = await withKey(Provider.gemini, (r) async {
        sent = r;
        return geminiSays('Add hot water, half a cup at a time.');
      }).ask(const [ChatTurn('The dal is too thick', mine: true)], kitchen: 'On the table: Dal tadka.');
      expect(answer, 'Add hot water, half a cup at a time.');
      expect(sent.url.host, 'generativelanguage.googleapis.com');
      expect(sent.url.path, contains('gemini-3.5-flash-lite'));
      expect(sent.headers['x-goog-api-key'], 'test-key');
      expect(sent.url.toString(), isNot(contains('test-key')));
      expect(sent.body, allOf(contains('too thick'), contains('Dal tadka')));
    });

    test('is held to the recipe schema, and asked without it when it refuses one', () async {
      final bodies = <Map<String, Object?>>[];
      final text = await withKey(Provider.gemini, (r) async {
        bodies.add((jsonDecode(r.body) as Map).cast());
        return bodies.length == 1 ? json_({'error': {'message': 'schema too large'}}, 400) : geminiSays(ramen);
      }).writeRecipe('ramen');
      expect(text, ramen.trim());
      expect((bodies[0]['generationConfig']! as Map)['responseJsonSchema'], isNotNull);
      expect((bodies[1]['generationConfig']! as Map)['responseJsonSchema'], isNull);
      expect(bodies[1]['systemInstruction'].toString(), contains('"properties"'));
    });

    test('reads ingredients from a photo', () async {
      final found = await withKey(Provider.gemini, (r) async {
        expect(r.body, contains('inlineData'));
        return geminiSays('{"names": ["Okra", "Onions"]}');
      }).ingredientsIn(Uint8List.fromList([1, 2, 3]), known: ['Okra', 'Onions']);
      expect(found, ['Okra', 'Onions']);
    });
  });

  group('the OpenAI way of asking', () {
    for (final (p, at) in const [
      (Provider.groq, 'https://api.groq.com/openai/v1/chat/completions'),
      (Provider.openRouter, 'https://openrouter.ai/api/v1/chat/completions'),
    ]) {
      test('works for ${p.title}', () async {
        late http.Request sent;
        final text = await withKey(p, (r) async {
          sent = r;
          return openAiSays(ramen);
        }).writeRecipe('ramen');
        expect(text, ramen.trim());
        expect(sent.url.toString(), at);
        expect(sent.headers['authorization'], 'Bearer test-key');
        final body = jsonDecode(sent.body) as Map;
        expect(body['model'], p.models.first);
        expect((body['response_format'] as Map)['type'], 'json_schema');
        expect((body['messages'] as List).first['role'], 'system');
      });
    }

    test('drops to plain JSON for a model that knows no schema', () async {
      var n = 0;
      final text = await withKey(Provider.openRouter, (r) async {
        n++;
        if (n == 1) return json_({'error': 'response_format not supported'}, 400);
        expect((jsonDecode(r.body)['response_format'] as Map)['type'], 'json_object');
        return openAiSays('{}');
      }).writeRecipe('ramen');
      expect(text, '{}');
    });

    test('Groq cannot see, and says who can', () async {
      final p = await problem(() => withKey(Provider.groq, (_) async => openAiSays('')).ingredientsIn(Uint8List(3), known: const []));
      expect(p!.message, contains('Gemini'));
    });
  });

  group('the server', () {
    test('needs no key and gets no instructions', () async {
      late http.Request sent;
      final a = KitchenAssistant(
        client: MockClient((r) async {
          sent = r;
          return json_({'text': 'Off the heat now.'});
        }),
        server: 'https://kitchen.example/api/ask',
        texts: texts,
      );
      expect(a.available, isTrue);
      expect(await a.ask(const [ChatTurn('It is catching', mine: true)], kitchen: 'On the table: Dal.'), 'Off the heat now.');
      final body = (jsonDecode(sent.body) as Map).cast<String, Object?>();
      expect(body.keys, unorderedEquals(['task', 'kitchen', 'turns']));
      expect(body['kitchen'], 'On the table: Dal.');
      expect(sent.headers.keys.map((k) => k.toLowerCase()), isNot(contains('authorization')));
    });

    test('comes first, and your own key steps in when it is busy', () async {
      final asked = <String>[];
      final a = KitchenAssistant(
        client: MockClient((r) async {
          asked.add(r.url.host);
          return r.url.host == 'kitchen.example' ? http.Response('', 429) : openAiSays('Yes, curd works.');
        }),
        server: 'https://kitchen.example/api/ask',
        texts: texts,
        key: const OwnKey(Provider.groq, 'test-key', 'openai/gpt-oss-120b'),
      );
      expect(await a.ask(const [ChatTurn('Can I use curd?', mine: true)], kitchen: ''), 'Yes, curd works.');
      expect(asked, ['kitchen.example', 'api.groq.com']);
    });
  });

  test('says in plain words what went wrong', () async {
    Future<String> message(Answer on) async => (await problem(() => withKey(Provider.gemini, on).ask(const [ChatTurn('Hello', mine: true)], kitchen: '')))?.message ?? 'no problem';
    expect(await message((_) async => http.Response('', 403)), contains('key'));
    expect(await message((_) async => http.Response('', 404)), contains('model'));
    expect(await message((_) async => http.Response('', 429)), contains('limit'));
    expect(await message((_) async => http.Response('', 503)), contains('503'));
    expect(await message((_) async => http.Response('{}', 200)), contains('nothing'));
    expect(await message((_) async => http.Response('<html>', 200)), contains('cannot read'));
    expect(await message((_) async => throw http.ClientException('offline')), contains('No connection'));
  });

  test('with no server and no key there is nobody to ask', () async {
    final a = KitchenAssistant(server: '', texts: texts);
    expect(a.available, isFalse);
    expect((await problem(() => a.ask(const [ChatTurn('Hello', mine: true)], kitchen: '')))!.message, contains('settings'));
  });

  test('a key is kept on the device, apart from the kitchen, and can be forgotten', () async {
    SharedPreferences.setMockInitialValues({});
    final a = KitchenAssistant(server: '', texts: texts);
    await a.setKey(const OwnKey(Provider.openRouter, 'secret-1', 'openrouter/free'));
    final b = KitchenAssistant(server: '', texts: texts);
    await b.load();
    expect(b.key!.key, 'secret-1');
    final store = MemoryKitchenStore();
    final k = Kitchen(store);
    await k.load();
    k.people = 3;
    expect(jsonEncode(store.data!.toJson()), isNot(contains('secret-1')));
    await b.setKey(null);
    final c = KitchenAssistant(server: '', texts: texts);
    await c.load();
    expect(c.available, isFalse);
  });

  group('writing any dish', () {
    Future<(Kitchen, Recipes, List<String>)> with_(List<String> answers, {Taste taste = const Taste()}) async {
      final k = Kitchen(MemoryKitchenStore());
      await k.load();
      k.taste = taste;
      final asked = <String>[];
      final left = [...answers];
      final a = withKey(Provider.gemini, (r) async {
        asked.add(r.body);
        return geminiSays(left.removeAt(0));
      });
      return (k, Recipes(k, a), asked);
    }

    test('a good answer becomes a dish that can be planned and cooked', () async {
      final (k, r, asked) = await with_([ramen]);
      k
        ..put('egg', amount: 6)
        ..put('spinach', amount: 200, bestBefore: DateTime.now());
      final d = await r.write('ramen');
      expect(r.problem, isNull);
      expect(d, isNotNull);
      expect(k.own.single.id, d!.id);
      expect(asked.single, allOf(contains('ramen'), contains('Eggs'), contains('Goes off soon')));
      k.setMenu([d.id]);
      expect(k.plan.length, greaterThan(0));
      expect(k.menu.steps.map(k.menu.instruction), everyElement(isNot(contains('{'))));
      forgetDish(d.id);
    });

    test('a bad answer is sent back once, with the reason', () async {
      final (k, r, asked) = await with_(['Here you go! Boil some water.', ramen]);
      final d = await r.write('ramen');
      expect(d, isNotNull);
      expect(asked, hasLength(2));
      expect(asked.last, contains('cannot be used'));
      forgetDish(d!.id);
      expect(k.own, hasLength(1));
    });

    test('two bad answers never reach the kitchen', () async {
      final (k, r, _) = await with_(['{}', '{"name": "Soup"}']);
      expect(await r.write('soup'), isNull);
      expect(r.problem, contains('Nothing was saved'));
      expect(k.own, isEmpty);
    });

    test('when its own instructions do not load, the cook is told', () async {
      final k = Kitchen(MemoryKitchenStore());
      await k.load();
      var tries = 0;
      final a = KitchenAssistant(
        client: MockClient((_) async => geminiSays(ramen)),
        server: '',
        texts: () async => ++tries == 1 ? '{"choices": []}' : await texts(),
        key: OwnKey(Provider.gemini, 'test-key', Provider.gemini.models.first),
      );
      final r = Recipes(k, a);
      expect(await r.write('ramen'), isNull);
      expect(r.problem, contains('could not load'));
      expect(r.busy, isFalse);
      // And the next try starts afresh.
      final d = await r.write('ramen');
      expect(d, isNotNull);
      forgetDish(d!.id);
    });

    test('an answer with what you cannot eat is refused', () async {
      final (k, r, _) = await with_([ramen, ramen], taste: const Taste(avoid: {Holds.egg}));
      expect(await r.write('ramen'), isNull);
      expect(r.problem, isNotNull);
      expect(k.own, isEmpty);
    });

    test('a dish that was written is still there after a restart', () async {
      final store = MemoryKitchenStore();
      final k = Kitchen(store);
      await k.load();
      final r = Recipes(k, withKey(Provider.gemini, (_) async => geminiSays(ramen)));
      final d = (await r.write('ramen'))!;
      forgetDish(d.id);
      final again = Kitchen(store);
      await again.load();
      expect(again.own.single.name, d.name);
      expect(dishById[d.id], isNotNull);
      forgetDish(d.id);
    });
  });

  test('the words in ai.json are the words the app knows', () async {
    final schema = (jsonDecode(await texts()) as Map)['recipe']['schema']['properties'] as Map;
    List<Object?> words(Object? at) => ((at! as Map)['enum'] ?? ((at as Map)['items'] as Map)['enum']) as List;
    List<String> names(List<Enum> all) => [for (final e in all) e.name];
    expect(words(schema['cuisine']), names(Cuisine.values));
    expect(words(schema['course']), names(Course.values));
    expect(words(schema['moods']), names(Mood.values));
    expect(words(schema['ware']), names(Ware.values));
    expect(words(schema['contains']), names(Holds.values));
    final look = schema['look']['properties'] as Map;
    expect(words(look['base']), names(Base.values));
    expect(words(look['bits']), names(Bit.values));
    expect(words(look['top']), names(Bit.values));
  });

  test('every plan on every stove holds for the recorded dish', () async {
    final k = Kitchen(MemoryKitchenStore());
    await k.load();
    final d = (await Recipes(k, withKey(Provider.gemini, (_) async => geminiSays(ramen))).write('ramen'))!;
    for (var burners = 1; burners <= 4; burners++) {
      final menu = Menu(dishes: [d, dishById['garlic_greens']!], people: 3, ingredients: ingredients);
      expect(const Planner(tries: 10).plan(menu.steps, burners: burners).slots, hasLength(menu.steps.length));
    }
    forgetDish(d.id);
  });
}
