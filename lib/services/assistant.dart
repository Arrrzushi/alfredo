import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'config.dart';

class ChatTurn {
  const ChatTurn(this.text, {required this.mine, this.photo});
  final String text;
  final bool mine;
  final Uint8List? photo;
}

class AssistantProblem implements Exception {
  const AssistantProblem(this.message);
  final String message;
}

/// Answers questions about cooking and looks at photos.
abstract interface class Assistant {
  bool get available;

  /// [kitchen] says what is on the thali, in the pantry and on the stove.
  Future<String> ask(List<ChatTurn> talk, {required String kitchen});

  /// Names of the ingredients in a photo, chosen from [known].
  Future<List<String>> ingredientsIn(Uint8List jpeg, {required List<String> known});
}

class NoAssistant implements Assistant {
  const NoAssistant();
  static const _off = AssistantProblem('This build has no Gemini key.');
  @override
  bool get available => false;
  @override
  Future<String> ask(List<ChatTurn> talk, {required String kitchen}) async => throw _off;
  @override
  Future<List<String>> ingredientsIn(Uint8List jpeg, {required List<String> known}) async => throw _off;
}

class GeminiAssistant implements Assistant {
  GeminiAssistant({http.Client? client, this.apiKey = Config.geminiKey, this.model = Config.geminiModel})
    : _client = client ?? http.Client();

  final http.Client _client;
  final String apiKey;
  final String model;

  @override
  bool get available => apiKey.isNotEmpty;

  static const _rules = '''
You are Alfredo, a calm cook standing next to someone in an Indian home kitchen.
They hear your answer read aloud with wet hands, so use at most three short sentences.
No lists, no markdown, no emoji. Give amounts and times. Mention safety only when it matters.
Use the kitchen state below and never claim to have changed the plan, a timer or the pantry.
If you cannot tell something from a photo, say what you can see and what you cannot.''';

  Map<String, Object?> _photo(Uint8List jpeg) => {
    'inline_data': {'mime_type': _mime(jpeg), 'data': base64Encode(jpeg)},
  };

  static String _mime(Uint8List b) {
    if (b.length > 3 && b[0] == 0x89 && b[1] == 0x50) return 'image/png';
    if (b.length > 11 && b[8] == 0x57 && b[9] == 0x45) return 'image/webp';
    return 'image/jpeg';
  }

  Future<String> _send(Map<String, Object?> body) async {
    final http.Response res;
    try {
      res = await _client
          .post(
            Uri.https('generativelanguage.googleapis.com', '/v1beta/models/$model:generateContent'),
            // In a header, so the key never ends up in a logged address.
            headers: {'content-type': 'application/json', 'x-goog-api-key': apiKey},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw const AssistantProblem('Gemini took too long. Ask again.');
    } on http.ClientException {
      throw const AssistantProblem('No connection. The plan and the timers still work.');
    }
    if (res.statusCode != 200) {
      throw AssistantProblem(switch (res.statusCode) {
        400 || 401 || 403 => 'Gemini did not accept the key this app was built with.',
        404 => 'Gemini has no model called $model.',
        429 => 'Gemini is over its limit for now. Try again in a minute.',
        _ => 'Gemini is not answering (${res.statusCode}). Try again in a minute.',
      });
    }
    final json = jsonDecode(utf8.decode(res.bodyBytes));
    if (json case {'candidates': [{'content': {'parts': final List<Object?> parts}}, ...]}) {
      final text = [
        for (final p in parts)
          if (p case {'text': final String t}) t,
      ].join().trim();
      if (text.isNotEmpty) return text;
    }
    throw const AssistantProblem('Gemini sent back nothing. Try asking in another way.');
  }

  @override
  Future<String> ask(List<ChatTurn> talk, {required String kitchen}) => _send({
    'system_instruction': {
      'parts': [
        {'text': '$_rules\n\nKitchen right now:\n$kitchen'},
      ],
    },
    'contents': [
      for (final t in talk)
        {
          'role': t.mine ? 'user' : 'model',
          'parts': [
            if (t.photo != null) _photo(t.photo!),
            {'text': t.text.isEmpty ? 'What do you see, and what should I do?' : t.text},
          ],
        },
    ],
    'generationConfig': {'temperature': .5, 'maxOutputTokens': 1200},
  });

  @override
  Future<List<String>> ingredientsIn(Uint8List jpeg, {required List<String> known}) async {
    final text = await _send({
      'contents': [
        {
          'role': 'user',
          'parts': [
            _photo(jpeg),
            {
              'text':
                  'Which of these ingredients are clearly visible in the photo? '
                  'Only use names from this list: ${known.join(', ')}. '
                  'Leave out anything you are not sure about.',
            },
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0,
        'response_mime_type': 'application/json',
        'response_schema': {
          'type': 'ARRAY',
          'items': {'type': 'STRING'},
        },
      },
    });
    try {
      return (jsonDecode(text) as List).cast<String>();
    } catch (_) {
      throw const AssistantProblem('Gemini answered in a way Alfredo cannot read. Try another photo.');
    }
  }
}
