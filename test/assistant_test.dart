import 'dart:convert';
import 'dart:typed_data';

import 'package:alfredo/services/assistant.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response reply(String text) => http.Response.bytes(
  utf8.encode(
    jsonEncode({
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': text},
            ],
          },
        },
      ],
    }),
  ),
  200,
);

GeminiAssistant gemini(Future<http.Response> Function(http.Request) on) =>
    GeminiAssistant(apiKey: 'test-key', client: MockClient(on));

void main() {
  test('sends the question, the kitchen and the key in a header', () async {
    late http.Request sent;
    final answer = await gemini((r) async {
      sent = r;
      return reply('Add hot water, half a cup at a time.');
    }).ask(const [ChatTurn('The dal is too thick', mine: true)], kitchen: 'On the thali: Dal tadka.');
    expect(answer, 'Add hot water, half a cup at a time.');
    expect(sent.headers['x-goog-api-key'], 'test-key');
    expect(sent.url.toString(), isNot(contains('test-key')));
    expect(sent.body, allOf(contains('too thick'), contains('Dal tadka')));
  });

  test('reads ingredients from a photo', () async {
    final found = await gemini((r) async => reply('["Okra", "Onions"]')).ingredientsIn(Uint8List.fromList([1, 2, 3]), known: ['Okra', 'Onions']);
    expect(found, ['Okra', 'Onions']);
  });

  Future<String> problem(Future<http.Response> Function(http.Request) on) async {
    try {
      await gemini(on).ask(const [ChatTurn('Hello', mine: true)], kitchen: '');
    } on AssistantProblem catch (e) {
      return e.message;
    }
    return 'no problem';
  }

  test('says in plain words what went wrong', () async {
    expect(await problem((_) async => http.Response('', 403)), contains('key'));
    expect(await problem((_) async => http.Response('', 429)), contains('limit'));
    expect(await problem((_) async => http.Response('{}', 200)), contains('nothing'));
    expect(await problem((_) async => throw http.ClientException('offline')), contains('No connection'));
  });

  test('without a key there is no assistant', () {
    expect(const NoAssistant().available, isFalse);
    expect(const NoAssistant().ask(const [], kitchen: ''), throwsA(isA<AssistantProblem>()));
  });
}
