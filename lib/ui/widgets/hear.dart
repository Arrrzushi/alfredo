import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../services/voice.dart';
import '../theme/tokens.dart';
import 'controls.dart';
import 'icons.dart';

/// Fills a text field with what you say.
class HearButton extends StatefulWidget {
  const HearButton({super.key, required this.label, required this.onWords, this.onDone, this.onListening});

  final String label;
  final ValueChanged<String> onWords;

  /// The last words are in.
  final VoidCallback? onDone;
  final ValueChanged<bool>? onListening;

  @override
  State<HearButton> createState() => _HearButtonState();
}

class _HearButtonState extends State<HearButton> {
  late final Microphone _mic = context.read<Microphone>();
  bool _on = false;

  void _set(bool on) {
    if (!mounted) return;
    setState(() => _on = on);
    widget.onListening?.call(on);
  }

  Future<void> _press() async {
    if (_on) {
      await _mic.stop();
      _set(false);
      return;
    }
    final problem = await _mic.start((words, done) {
      if (!mounted || !_on) return;
      widget.onWords(words);
      if (done && words.trim().isNotEmpty) {
        _mic.stop();
        _set(false);
        widget.onDone?.call();
      }
    });
    if (!mounted) return;
    problem == null ? _set(true) : tell(context, problem);
  }

  @override
  void dispose() {
    if (_on) _mic.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconPress(
    Glyph.mic,
    label: _on ? 'Stop listening' : widget.label,
    color: _on ? Tone.chilli : Tone.tamarind,
    onPressed: _press,
  );
}
