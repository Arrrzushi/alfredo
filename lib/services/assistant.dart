import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'backends.dart';
import 'config.dart';

export 'backends.dart' show AssistantProblem, ChatTurn;

/// Where a free key comes from, and what its owner does with your words. From
/// the official pages, checked in December 2026.
enum Provider {
  gemini(
    'Google Gemini',
    page: 'https://aistudio.google.com/apikey',
    models: ['gemini-3.5-flash-lite', 'gemini-3.8-flash'],
    privacy: 'On the free plan, Google uses what you send, and the answers, to improve its products.',
    seesPhotos: true,
  ),
  groq(
    'Groq',
    page: 'https://console.groq.com/keys',
    models: ['openai/gpt-oss-120b', 'openai/gpt-oss-20b', 'llama-3.3-70b-versatile'],
    privacy: 'Groq says it does not keep what you send, apart from short logs when something goes wrong.',
  ),
  openRouter(
    'OpenRouter',
    page: 'https://openrouter.ai/settings/keys',
    models: ['openrouter/free', 'z-ai/glm-5.3:free', 'google/gemma-4-31b-it:free'],
    privacy: 'Free models come from different companies, and some train on what you send.',
    seesPhotos: true,
  );

  const Provider(this.title, {required this.page, required this.models, required this.privacy, this.seesPhotos = false});
  final String title;
  final String page;
  final List<String> models;
  final String privacy;
  final bool seesPhotos;

  Backend backend(String key, String model, {http.Client? client}) => switch (this) {
    gemini => GeminiBackend(apiKey: key, model: model, client: client),
    groq => OpenAiBackend(name: 'Groq', base: Uri.parse('https://api.groq.com/openai/v1'), apiKey: key, model: model, client: client),
    openRouter => OpenAiBackend(name: 'OpenRouter', base: Uri.parse('https://openrouter.ai/api/v1'), apiKey: key, model: model, seesPhotos: true, client: client),
  };
}

/// A key the cook pasted in. Kept apart from the kitchen, so that it is never
/// synced anywhere.
class OwnKey {
  const OwnKey(this.provider, this.key, this.model);
  final Provider provider;
  final String key;
  final String model;

  static const _slot = 'ai.key';

  static Future<OwnKey?> load() async {
    final text = (await SharedPreferences.getInstance()).getString(_slot);
    if (text == null) return null;
    try {
      final j = jsonDecode(text) as Map;
      final p = Provider.values.byName(j['provider'] as String);
      final model = j['model'] as String? ?? '';
      return OwnKey(p, j['key'] as String, model.isEmpty ? p.models.first : model);
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(OwnKey? k) async {
    final prefs = await SharedPreferences.getInstance();
    if (k == null) {
      await prefs.remove(_slot);
    } else {
      await prefs.setString(_slot, jsonEncode({'provider': k.provider.name, 'key': k.key, 'model': k.model}));
    }
  }
}

/// Writes recipes, answers questions about cooking and looks at photos.
abstract interface class Assistant implements Listenable {
  /// True when there is somebody to ask.
  bool get available;
  bool get seesPhotos;

  /// Who answers, for the line under the question.
  String get who;

  /// The raw answer. It has to go through checkRecipe before anyone sees it.
  /// [correction] is what was wrong with [before], the answer it replaces.
  Future<String> writeRecipe(String wish, {String? before, String? correction});

  /// [kitchen] says what is on the plate, in the kitchen and on the stove.
  Future<String> ask(List<ChatTurn> talk, {required String kitchen});

  /// Names of the ingredients in a photo, chosen from [known].
  Future<List<String>> ingredientsIn(Uint8List jpeg, {required List<String> known});
}

/// Tries the ways in, in order: the server function when this build has one,
/// then the cook's own key. With neither, the app works without AI.
class KitchenAssistant extends ChangeNotifier implements Assistant {
  KitchenAssistant({http.Client? client, String server = Config.aiServer, Future<String> Function()? texts, OwnKey? key})
    : _client = client,
      _server = server,
      _texts = texts ?? (() => rootBundle.loadString('assets/ai.json')),
      _key = key;

  final http.Client? _client;
  final String _server;
  final Future<String> Function() _texts;
  Map<String, Object?>? _jobs;

  OwnKey? _key;
  OwnKey? get key => _key;
  bool get hasServer => _server.isNotEmpty;

  Future<void> load() async {
    _key = await OwnKey.load();
    notifyListeners();
  }

  Future<void> setKey(OwnKey? k) async {
    _key = k;
    notifyListeners();
    await OwnKey.save(k);
  }

  List<Backend> get _ways => [
    if (hasServer) ServerBackend(Uri.base.resolve(_server), client: _client),
    if (_key case final k?) k.provider.backend(k.key, k.model, client: _client),
  ];

  @override
  bool get available => hasServer || _key != null;
  @override
  bool get seesPhotos => _ways.any((w) => w.seesPhotos);
  @override
  String get who => hasServer ? 'the kitchen server' : _key?.provider.title ?? 'nobody';

  Future<AiRequest> _job(String task, List<ChatTurn> turns, {String more = '', double warmth = .5}) async {
    final Map<String, Object?> j;
    try {
      final all = _jobs ?? (jsonDecode(await _texts()) as Map).cast<String, Object?>();
      j = (all[task]! as Map).cast<String, Object?>();
      _jobs = all;
    } catch (_) {
      // On the web this file comes over the network, the first time it is needed.
      throw const AssistantProblem('Alfredo could not load its own instructions. Check your connection and try again.');
    }
    return AiRequest(
      task,
      turns,
      system: '${j['system']}$more',
      schema: (j['schema'] as Map?)?.cast<String, Object?>(),
      maxTokens: (j['maxTokens']! as num).toInt(),
      warmth: warmth,
    );
  }

  Future<String> _send(AiRequest r) async {
    var ways = _ways;
    if (r.turns.any((t) => t.photo != null)) ways = [for (final w in ways) if (w.seesPhotos) w];
    if (ways.isEmpty) {
      throw AssistantProblem(available ? '${_key!.provider.title} cannot look at photos here. Gemini and OpenRouter can.' : 'There is no AI set up. Add a free key in settings.');
    }
    AssistantProblem? last;
    for (final w in ways) {
      try {
        return await w.send(r);
      } on AssistantProblem catch (e) {
        last = e;
        if (!e.passing) rethrow;
      }
    }
    throw last!;
  }

  @override
  Future<String> writeRecipe(String wish, {String? before, String? correction}) async => _send(
    await _job('recipe', [
      ChatTurn(wish, mine: true),
      if (before != null) ChatTurn(before.length > 6000 ? before.substring(0, 6000) : before, mine: false),
      if (correction != null) ChatTurn('That cannot be used: $correction Write the whole recipe again, with this put right.', mine: true),
    ], warmth: .6),
  );

  @override
  Future<String> ask(List<ChatTurn> talk, {required String kitchen}) async => _send(
    await _job('talk', [
      for (final t in talk) t.text.isEmpty ? ChatTurn('What do you see, and what should I do?', mine: t.mine, photo: t.photo) : t,
    ], more: '$kitchenMark$kitchen'),
  );

  @override
  Future<List<String>> ingredientsIn(Uint8List jpeg, {required List<String> known}) async {
    final text = await _send(await _job('photo', [ChatTurn('The list: ${known.join(', ')}.', mine: true, photo: jpeg)], warmth: 0));
    try {
      final from = text.indexOf('{'), to = text.lastIndexOf('}');
      final j = jsonDecode(text.substring(from, to + 1)) as Map;
      return [for (final n in j['names'] as List) if (n is String) n];
    } catch (_) {
      throw const AssistantProblem('The answer could not be read. Try another photo.');
    }
  }

  /// Asks for one word, to see whether a key works. Throws when it does not.
  static Future<void> tryKey(OwnKey k, {http.Client? client}) => k.provider
      .backend(k.key, k.model, client: client)
      .send(const AiRequest('talk', [ChatTurn('Say: ready', mine: true)], system: 'Answer with one word.', maxTokens: 400, warmth: 0));
}
