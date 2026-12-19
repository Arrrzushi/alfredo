import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';
import 'icons.dart';

bool calm(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// Anything you can press. Gives way a little under the finger, shows a ring
/// for the keyboard, and always has a name for a screen reader.
class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.onPressed,
    required this.child,
    this.label,
    this.selected,
    this.checked,
    this.radius = 14,
    this.give = .97,
    this.excludeChild = false,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final String? label;
  final bool? selected;
  final bool? checked;
  final double radius;
  final double give;

  /// Reads only [label], not the text inside.
  final bool excludeChild;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool _down = false;
  bool _focus = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onPressed != null;
    void fire() {
      if (!on) return;
      HapticFeedback.selectionClick();
      widget.onPressed!();
    }

    return Semantics(
      button: widget.checked == null,
      enabled: on,
      label: widget.label,
      selected: widget.selected,
      checked: widget.checked,
      excludeSemantics: widget.excludeChild,
      onTap: on ? fire : null,
      child: FocusableActionDetector(
        enabled: on,
        mouseCursor: on ? SystemMouseCursors.click : MouseCursor.defer,
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => fire())},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: on ? (_) => _set(true) : null,
          onTapUp: on ? (_) => _set(false) : null,
          onTapCancel: on ? () => _set(false) : null,
          onTap: on ? fire : null,
          child: AnimatedScale(
            scale: _down && !calm(context) ? widget.give : 1,
            duration: Duration(milliseconds: _down ? 70 : 220),
            curve: Curves.easeOutCubic,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.radius + 3),
                border: _focus ? Border.all(color: Tone.tamarind, width: 3, strokeAlign: BorderSide.strokeAlignOutside) : null,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// The one thing to do next. Turmeric, full width, big enough for an elbow.
class MainButton extends StatelessWidget {
  const MainButton(this.text, {super.key, required this.onPressed, this.height = 58, this.size = 21, this.glyph});

  final String text;
  final VoidCallback? onPressed;
  final double height;
  final double size;
  final Glyph? glyph;

  @override
  Widget build(BuildContext context) {
    final on = onPressed != null;
    return Press(
      onPressed: onPressed,
      radius: 16,
      give: .985,
      child: Container(
        constraints: BoxConstraints(minHeight: height, minWidth: double.infinity),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? Tone.turmeric : Tone.pressed,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (glyph != null) ...[
              GlyphIcon(glyph!, size: size * 1.2, weight: 2.4, color: Tone.tamarind),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: anek(size, weight: 700, width: 108, height: 1.1, color: on ? Tone.tamarind : Tone.wet),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Everything else you can press.
class QuietButton extends StatelessWidget {
  const QuietButton(
    this.text, {
    super.key,
    required this.onPressed,
    this.glyph,
    this.color = Tone.tamarind,
    this.fill = false,
    this.label,
  });

  final String text;
  final VoidCallback? onPressed;
  final Glyph? glyph;
  final Color color;
  final bool fill;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final tone = onPressed == null ? Tone.wet.withValues(alpha: .6) : color;
    return Press(
      onPressed: onPressed,
      label: label,
      excludeChild: label != null,
      radius: 13,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: fill ? Tone.bright : null,
          borderRadius: BorderRadius.circular(13),
          border: fill ? null : Border.all(color: Tone.line, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (glyph != null) ...[GlyphIcon(glyph!, size: 21, color: tone), const SizedBox(width: 8)],
            Flexible(child: Text(text, style: anek(17, weight: 620, height: 1.15, color: tone))),
          ],
        ),
      ),
    );
  }
}

class IconPress extends StatelessWidget {
  const IconPress(
    this.glyph, {
    super.key,
    required this.label,
    required this.onPressed,
    this.size = 48,
    this.iconSize = 25,
    this.color = Tone.tamarind,
    this.fill,
    this.selected,
  });

  final Glyph glyph;
  final String label;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final Color color;
  final Color? fill;
  final bool? selected;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    excludeFromSemantics: true,
    waitDuration: const Duration(milliseconds: 500),
    child: Press(
      onPressed: onPressed,
      label: label,
      selected: selected,
      radius: size / 2,
      give: .9,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
        child: GlyphIcon(
          glyph,
          size: iconSize,
          color: onPressed == null ? color.withValues(alpha: .35) : color,
        ),
      ),
    ),
  );
}

/// Minus, a value, plus.
class StepDial extends StatelessWidget {
  const StepDial({super.key, required this.text, required this.what, this.less, this.more});

  final String text;

  /// Read out with the buttons: "Fewer people".
  final String what;
  final VoidCallback? less;
  final VoidCallback? more;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconPress(Glyph.minus, label: 'Less $what', onPressed: less, fill: Tone.steel),
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 76),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(text, textAlign: TextAlign.center, style: anek(text.length > 5 ? 21 : 24, weight: 700, width: text.length > 5 ? 96 : 110, height: 1.1, tabular: true)),
        ),
      ),
      IconPress(Glyph.plus, label: 'More $what', onPressed: more, fill: Tone.steel),
    ],
  );
}

/// A sheet of brighter steel that slides up from the bottom, or a panel in the
/// middle on a wide screen.
Future<T?> showSheet<T>(BuildContext context, WidgetBuilder builder) {
  final wide = MediaQuery.sizeOf(context).width >= 700;
  if (wide) {
    return showDialog<T>(
      context: context,
      barrierColor: const Color(0x66182126),
      builder: (context) => Dialog(
        backgroundColor: Tone.bright,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500, maxHeight: 760),
          child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(26, 26, 26, 24), child: builder(context)),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // A strip of the page stays in sight, to tap your way back.
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .92),
    backgroundColor: Tone.bright,
    barrierColor: const Color(0x66182126),
    elevation: 0,
    sheetAnimationStyle: calm(context) ? AnimationStyle.noAnimation : null,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.paddingOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(color: Tone.pressed, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            builder(context),
          ],
        ),
      ),
    ),
  );
}

/// One short line at the bottom, with a way back where it makes sense.
void tell(BuildContext context, String text, {String? action, VoidCallback? onAction}) {
  final wide = MediaQuery.sizeOf(context).width >= 700;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text, style: anek(16.5, weight: 520, color: Tone.bright)),
        backgroundColor: Tone.tamarind,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        width: wide ? 440 : null,
        margin: wide ? null : const EdgeInsets.fromLTRB(16, 0, 16, 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: Duration(seconds: action == null ? 3 : 5),
        persist: false,
        action: action == null ? null : SnackBarAction(label: action, textColor: Tone.turmeric, onPressed: onAction!),
      ),
    );
}

/// A field pressed into the steel.
class TextBar extends StatelessWidget {
  const TextBar({
    super.key,
    required this.controller,
    required this.hint,
    this.onSubmitted,
    this.onChanged,
    this.trailing,
    this.focusNode,
    this.keyboard,
    this.secret = false,
    this.action = TextInputAction.done,
    this.fill = Tone.bright,
    this.autofill,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final Widget? trailing;
  final FocusNode? focusNode;
  final TextInputType? keyboard;
  final bool secret;
  final TextInputAction action;
  final Color fill;
  final Iterable<String>? autofill;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    focusNode: focusNode,
    onSubmitted: onSubmitted,
    onChanged: onChanged,
    keyboardType: keyboard,
    obscureText: secret,
    autofillHints: autofill,
    textInputAction: action,
    cursorColor: Tone.tamarind,
    style: anek(18, weight: 500),
    decoration: InputDecoration(
      labelText: hint,
      floatingLabelBehavior: FloatingLabelBehavior.never,
      labelStyle: anek(18, color: Tone.wet),
      filled: true,
      fillColor: fill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      suffixIcon: trailing,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Tone.line, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Tone.tamarind, width: 2),
      ),
    ),
  );
}
