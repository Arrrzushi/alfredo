import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Reads a step out loud.
abstract interface class Speaker {
  Future<void> say(String text);
  Future<void> stop();

  /// Completes when nothing is being said.
  bool get speaking;
}

/// Hears a command or a question.
abstract interface class Microphone {
  /// Null when listening works, otherwise why it does not.
  Future<String?> start(void Function(String words, bool done) heard);
  Future<void> stop();
  ValueListenable<bool> get listening;
}

class DeviceSpeaker implements Speaker {
  DeviceSpeaker() {
    _ready = _setUp();
  }

  final _tts = FlutterTts();
  late final Future<void> _ready;
  bool _speaking = false;

  Future<void> _setUp() async {
    try {
      _tts
        ..setCompletionHandler(() => _speaking = false)
        ..setCancelHandler(() => _speaking = false)
        ..setErrorHandler((_) => _speaking = false);
      await _tts.setSpeechRate(kIsWeb ? .95 : .48);
      // An Indian English voice says "tadka" properly. Fall back quietly.
      if (await _tts.isLanguageAvailable('en-IN') == true) await _tts.setLanguage('en-IN');
    } catch (e) {
      debugPrint('Alfredo: voice set-up failed. $e');
    }
  }

  @override
  bool get speaking => _speaking;

  @override
  Future<void> say(String text) async {
    try {
      await _ready;
      await _tts.stop();
      _speaking = true;
      await _tts.speak(text);
    } catch (e) {
      _speaking = false;
      debugPrint('Alfredo: could not speak. $e');
    }
  }

  @override
  Future<void> stop() async {
    _speaking = false;
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

class DeviceMicrophone implements Microphone {
  final _stt = SpeechToText();
  final _listening = ValueNotifier(false);
  bool _wanted = false;
  bool _set = false;
  void Function(String, bool)? _heard;
  Timer? _again;

  @override
  ValueListenable<bool> get listening => _listening;

  @override
  Future<String?> start(void Function(String, bool) heard) async {
    _heard = heard;
    try {
      _set = _set || await _stt.initialize(onStatus: _status, onError: (e) => _failed(e.errorMsg, e.permanent));
    } catch (_) {
      _set = false;
    }
    if (!_set) {
      return kIsWeb
          ? 'This browser cannot listen, or the microphone is blocked. The buttons do the same things.'
          : 'Alfredo is not allowed to use the microphone. You can change that in the phone settings.';
    }
    _wanted = true;
    _listening.value = true;
    await _listen();
    return null;
  }

  Future<void> _listen() async {
    if (!_wanted || _stt.isListening) return;
    try {
      await _stt.listen(
        onResult: (r) => _heard?.call(r.recognizedWords, r.finalResult),
        listenFor: const Duration(minutes: 1),
        pauseFor: const Duration(seconds: 4),
        listenOptions: SpeechListenOptions(partialResults: true, cancelOnError: false),
      );
    } catch (e) {
      debugPrint('Alfredo: listening stopped. $e');
    }
  }

  /// Phones stop listening after a silence. Start again while it is wanted.
  void _status(String status) {
    if (_wanted && (status == 'done' || status == 'notListening')) {
      _again?.cancel();
      _again = Timer(const Duration(milliseconds: 350), _listen);
    }
  }

  void _failed(String error, bool permanent) {
    if (permanent && error.contains('permission') || error.contains('not-allowed')) {
      _wanted = false;
      _listening.value = false;
    } else {
      _status('done');
    }
  }

  @override
  Future<void> stop() async {
    _wanted = false;
    _again?.cancel();
    _listening.value = false;
    try {
      await _stt.stop();
    } catch (_) {}
  }
}

class SilentSpeaker implements Speaker {
  final said = <String>[];
  @override
  bool get speaking => false;
  @override
  Future<void> say(String text) async => said.add(text);
  @override
  Future<void> stop() async {}
}

class NoMicrophone implements Microphone {
  NoMicrophone([this.problem = 'There is no microphone here.']);
  final String? problem;
  void Function(String, bool)? heard;
  final _on = ValueNotifier(false);
  @override
  ValueListenable<bool> get listening => _on;
  @override
  Future<String?> start(void Function(String, bool) heard) async {
    this.heard = heard;
    _on.value = problem == null;
    return problem;
  }

  @override
  Future<void> stop() async => _on.value = false;
}
