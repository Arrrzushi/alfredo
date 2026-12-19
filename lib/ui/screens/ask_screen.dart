import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../services/assistant.dart' show Assistant;
import '../../services/voice.dart';
import '../../state/cooking.dart';
import '../../state/kitchen.dart';
import '../../state/talk.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/icons.dart';
import 'settings_sheet.dart';

/// Ask anything. Four questions are answered on the device, the rest needs AI.
class AskScreen extends StatelessWidget {
  const AskScreen({super.key, this.cooking});
  final Cooking? cooking;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => Talk(context.read<Kitchen>(), context.read<Assistant>()),
    child: _Ask(cooking),
  );
}

class _Ask extends StatefulWidget {
  const _Ask(this.cooking);
  final Cooking? cooking;

  @override
  State<_Ask> createState() => _AskState();
}

class _AskState extends State<_Ask> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  Uint8List? _photo;
  late final Microphone _mic = context.read<Microphone>();
  late final Speaker _speaker = context.read<Speaker>();
  bool _listening = false;

  @override
  void dispose() {
    if (_listening) _mic.stop();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!_scroll.hasClients) return;
    final end = _scroll.position.maxScrollExtent;
    calm(context) ? _scroll.jumpTo(end) : _scroll.animateTo(end, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  });

  Future<void> _send({bool aloud = false}) async {
    final talk = context.read<Talk>();
    final speaks = context.read<Kitchen>().speaks;
    final text = _text.text;
    final photo = _photo;
    if (text.trim().isEmpty && photo == null) return;
    _text.clear();
    setState(() => _photo = null);
    final asked = talk.ask(text, photo: photo, cooking: widget.cooking);
    _toEnd();
    final reply = await asked;
    if (!mounted) return;
    _toEnd();
    if (aloud && speaks && reply != null) await _speaker.say(reply);
  }

  Future<void> _pick() async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, maxHeight: 1280, imageQuality: 85);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (mounted) setState(() => _photo = bytes);
    } catch (_) {
      if (mounted) tell(context, 'That photo could not be opened');
    }
  }

  Future<void> _speak() async {
    if (_listening) {
      await _mic.stop();
      setState(() => _listening = false);
      return;
    }
    final problem = await _mic.start((words, done) {
      if (!mounted) return;
      setState(() => _text.text = words);
      if (done && words.trim().isNotEmpty) {
        _mic.stop();
        setState(() => _listening = false);
        _send(aloud: true);
      }
    });
    if (!mounted) return;
    if (problem != null) {
      tell(context, problem);
    } else {
      setState(() => _listening = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final talk = context.watch<Talk>();
    return Scaffold(
      backgroundColor: Tone.steel,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 20, 0),
                  child: Row(
                    children: [
                      IconPress(Glyph.back, label: 'Back', onPressed: () => Navigator.maybePop(context)),
                      const SizedBox(width: 4),
                      Expanded(child: Text('Ask Alfredo', style: anek(26, weight: 740, width: 104, height: 1.2))),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    children: [
                      Text(
                        talk.canChat
                            ? 'Ask about a step, a swap or a mistake${talk.seesPhotos ? ', or send a photo of the pan' : ''}. Questions go to ${talk.who}, with your menu and what is in your kitchen.'
                            : 'Without AI, Alfredo answers the four questions below. They are worked out on this device from your kitchen and plan.',
                        style: anek(17.5, height: 1.38, color: Tone.wet),
                      ),
                      if (!talk.canChat)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Align(alignment: Alignment.centerLeft, child: QuietButton('Set up AI to ask anything', glyph: Glyph.key, onPressed: () => showSettings(context, ai: true))),
                        ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final q in LocalQuestion.values)
                            QuietButton(
                              q.text,
                              fill: true,
                              onPressed: () {
                                talk.askLocal(q);
                                _toEnd();
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      for (final l in talk.lines) _Line(l),
                      if (talk.busy)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Semantics(liveRegion: true, child: Text('Thinking it over', style: anek(19, weight: 560, color: Tone.wet))),
                        ),
                    ],
                  ),
                ),
                if (talk.canChat)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    child: Column(
                      children: [
                        if (_photo != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.memory(_photo!, width: 64, height: 64, fit: BoxFit.cover, semanticLabel: 'Photo to send'),
                                ),
                                IconPress(Glyph.close, label: 'Remove the photo', onPressed: () => setState(() => _photo = null)),
                              ],
                            ),
                          ),
                        Row(
                          children: [
                            if (talk.seesPhotos) IconPress(Glyph.camera, label: 'Add a photo', onPressed: _pick),
                            Expanded(
                              child: TextBar(
                                controller: _text,
                                hint: _listening ? 'Listening' : 'The sauce is too thin',
                                action: TextInputAction.send,
                                onChanged: (_) => setState(() {}),
                                onSubmitted: (_) => _send(),
                              ),
                            ),
                            if (_text.text.trim().isEmpty && _photo == null)
                              IconPress(Glyph.mic, label: _listening ? 'Stop listening' : 'Ask out loud', color: _listening ? Tone.chilli : Tone.tamarind, onPressed: _speak)
                            else
                              IconPress(Glyph.send, label: 'Send', onPressed: talk.busy ? null : _send),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.line);
  final TalkLine line;

  @override
  Widget build(BuildContext context) {
    if (line.mine) {
      return Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (line.photo != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(line.photo!, width: 160, height: 120, fit: BoxFit.cover, semanticLabel: 'Your photo'),
                ),
              ),
            if (line.text.isNotEmpty) Text(line.text, style: anek(18, weight: 560, color: Tone.wet)),
          ],
        ),
      );
    }
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(line.text, style: anek(23, weight: 560, width: 94, height: 1.3, color: line.problem ? Tone.chilli : Tone.tamarind)),
            if (line.local) Text('Worked out on this device', style: anek(14.5, color: Tone.wet)),
          ],
        ),
      ),
    );
  }
}
