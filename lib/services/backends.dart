import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class ChatTurn {
  const ChatTurn(this.text, {required this.mine, this.photo});
  final String text;
  final bool mine;
  final Uint8List? photo;
}

class AssistantProblem implements Exception {
  const AssistantProblem(this.message, {this.passing = false});
  final String message;

  /// Somebody else might still answer: a limit, an outage, no reply.
  final bool passing;
}

/// What is asked of a model. [task] names one of the jobs in assets/ai.json.
class AiRequest {
  const AiRequest(this.task, this.turns, {required this.system, this.schema, this.maxTokens = 1200, this.warmth = .5});
  final String task;
  final List<ChatTurn> turns;
  final String system;
  final Map<String, Object?>? schema;
  final int maxTokens;
  final double warmth;
}

/// One way to reach a language model.
abstract interface class Backend {
  String get name;
  bool get seesPhotos;
  Future<String> send(AiRequest request);
}

String _mime(Uint8List b) {
  if (b.length > 3 && b[0] == 0x89 && b[1] == 0x50) return 'image/png';
  if (b.length > 11 && b[8] == 0x57 && b[9] == 0x45) return 'image/webp';
  return 'image/jpeg';
}

mixin _Posting {
  String get name;
  http.Client get client;

  Future<http.Response> post(Uri to, Map<String, String> headers, Object body) async {
    try {
      return await client
          .post(to, headers: {'content-type': 'application/json', ...headers}, body: jsonEncode(body))
          .timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw AssistantProblem('$name took too long. Try again.', passing: true);
    } on http.ClientException {
      throw const AssistantProblem('No connection. Everything else in Alfredo still works.', passing: true);
    }
  }

  Object? read(http.Response r) {
    try {
      return jsonDecode(utf8.decode(r.bodyBytes));
    } on FormatException {
      throw AssistantProblem('$name answered in a way Alfredo cannot read.', passing: true);
    }
  }

  Never refuse(int status, {String? model}) => throw AssistantProblem(
    switch (status) {
      400 || 401 || 403 => '$name did not accept the key. Check it in settings.',
      404 => '$name has no model called ${model ?? 'that'}. Pick another one in settings.',
      402 || 429 => '$name is at its free limit for now. Wait a minute, or try tomorrow.',
      _ => '$name is not answering ($status). Try again in a minute.',
    },
    passing: status == 429 || status == 402 || status >= 500,
  );

  Never silent() => throw AssistantProblem('$name sent back nothing. Try it in other words.', passing: true);
}

/// Google's own API.
class GeminiBackend with _Posting implements Backend {
  GeminiBackend({required this.apiKey, required this.model, http.Client? client}) : client = client ?? http.Client();
  @override
  final http.Client client;
  final String apiKey;
  final String model;

  @override
  String get name => 'Gemini';
  @override
  bool get seesPhotos => true;

  Map<String, Object?> _body(AiRequest r, {required bool strict}) => {
    'systemInstruction': {
      'parts': [
        {'text': strict || r.schema == null ? r.system : '${r.system}\n\nAnswer with JSON only, in this shape:\n${jsonEncode(r.schema)}'},
      ],
    },
    'contents': [
      for (final t in r.turns)
        {
          'role': t.mine ? 'user' : 'model',
          'parts': [
            if (t.photo case final p?)
              {
                'inlineData': {'mimeType': _mime(p), 'data': base64Encode(p)},
              },
            {'text': t.text},
          ],
        },
    ],
    'generationConfig': {
      'temperature': r.warmth,
      'maxOutputTokens': r.maxTokens,
      if (r.schema != null) 'responseMimeType': 'application/json',
      if (r.schema != null && strict) 'responseJsonSchema': r.schema,
    },
  };

  @override
  Future<String> send(AiRequest r) async {
    final to = Uri.https('generativelanguage.googleapis.com', '/v1beta/models/$model:generateContent');
    // In a header, so the key never ends up in a logged address.
    final headers = {'x-goog-api-key': apiKey};
    var res = await post(to, headers, _body(r, strict: true));
    if (res.statusCode == 400 && r.schema != null && !res.body.contains('API_KEY_INVALID') && !res.body.contains('API key')) {
      // Some models turn down a schema of this size. Alfredo checks the answer anyway.
      res = await post(to, headers, _body(r, strict: false));
    }
    if (res.statusCode != 200) refuse(res.statusCode, model: model);
    if (read(res) case {'candidates': [{'content': {'parts': final List<Object?> parts}}, ...]}) {
      final text = [
        for (final p in parts)
          if (p case {'text': final String t} when p['thought'] != true) t,
      ].join().trim();
      if (text.isNotEmpty) return text;
    }
    silent();
  }
}

/// Anything that speaks the chat completions API: Groq, OpenRouter, and most
/// others, also one on your own computer.
class OpenAiBackend with _Posting implements Backend {
  OpenAiBackend({required this.name, required this.base, required this.apiKey, required this.model, this.seesPhotos = false, http.Client? client})
    : client = client ?? http.Client();
  @override
  final http.Client client;
  @override
  final String name;

  /// Up to and including /v1.
  final Uri base;
  final String apiKey;
  final String model;
  @override
  final bool seesPhotos;

  Map<String, Object?> _body(AiRequest r, {required bool strict}) => {
    'model': model,
    'temperature': r.warmth,
    'max_tokens': r.maxTokens,
    'messages': [
      {
        'role': 'system',
        'content': strict || r.schema == null ? r.system : '${r.system}\n\nAnswer with JSON only, in this shape:\n${jsonEncode(r.schema)}',
      },
      for (final t in r.turns)
        {
          'role': t.mine ? 'user' : 'assistant',
          'content': t.photo == null
              ? t.text
              : [
                  {'type': 'text', 'text': t.text},
                  {
                    'type': 'image_url',
                    'image_url': {'url': 'data:${_mime(t.photo!)};base64,${base64Encode(t.photo!)}'},
                  },
                ],
        },
    ],
    if (r.schema != null)
      'response_format': strict
          ? {
              'type': 'json_schema',
              'json_schema': {'name': r.task, 'strict': true, 'schema': r.schema},
            }
          : {'type': 'json_object'},
  };

  @override
  Future<String> send(AiRequest r) async {
    final to = base.replace(path: '${base.path}/chat/completions');
    final headers = {if (apiKey.isNotEmpty) 'authorization': 'Bearer $apiKey'};
    var res = await post(to, headers, _body(r, strict: true));
    if (r.schema != null && (res.statusCode == 400 || res.statusCode == 404 || res.statusCode == 422) && !res.body.contains('invalid_api_key')) {
      // Not every free model can be held to a schema.
      res = await post(to, headers, _body(r, strict: false));
    }
    if (res.statusCode != 200) refuse(res.statusCode, model: model);
    if (read(res) case {'choices': [{'message': {'content': final String text}}, ...]} when text.trim().isNotEmpty) {
      return text.trim();
    }
    silent();
  }
}

/// The small function in server/. It keeps the key, so whoever opens the app
/// needs none. It knows the jobs by name and writes the instructions itself.
class ServerBackend with _Posting implements Backend {
  ServerBackend(this.address, {http.Client? client}) : client = client ?? http.Client();
  final Uri address;
  @override
  final http.Client client;
  @override
  String get name => 'The kitchen server';
  @override
  bool get seesPhotos => true;

  @override
  Future<String> send(AiRequest r) async {
    final res = await post(address, const {}, {
      'task': r.task,
      // For a chat, the system text ends with the state of this kitchen.
      if (r.task == 'talk') 'kitchen': r.system.split(kitchenMark).last,
      'turns': [
        for (final t in r.turns) {'mine': t.mine, 'text': t.text, if (t.photo != null) 'photo': base64Encode(t.photo!)},
      ],
    });
    if (res.statusCode == 429) {
      throw const AssistantProblem('The free kitchen server is busy. Wait a minute, or paste a key of your own in settings.', passing: true);
    }
    if (res.statusCode != 200) {
      throw AssistantProblem('The kitchen server is not answering (${res.statusCode}).', passing: true);
    }
    if (read(res) case {'text': final String text} when text.trim().isNotEmpty) return text.trim();
    silent();
  }
}

const kitchenMark = '\n\nKitchen right now:\n';
