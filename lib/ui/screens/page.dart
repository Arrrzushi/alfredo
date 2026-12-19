import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/icons.dart';

/// A page with one long column on a phone and two on a wide screen.
class SplitPage extends StatelessWidget {
  const SplitPage({super.key, required this.title, required this.left, required this.right, this.bottom});

  final String title;
  final List<Widget> left;
  final List<Widget> right;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final heading = PageTitle(title);
    Widget column(List<Widget> children) => DefaultTextStyle.merge(
      style: anek(17, color: Tone.wet),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
    final body = wide
        ? SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(40, 36, 48, 48),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1060),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: column([heading, const SizedBox(height: 20), ...left])),
                    const SizedBox(width: 72),
                    Expanded(flex: 5, child: Padding(padding: const EdgeInsets.only(top: 40), child: column(right))),
                  ],
                ),
              ),
            ),
          )
        : ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [column([heading, const SizedBox(height: 14), ...left, ...right])],
          );
    return Column(
      children: [
        Expanded(child: body),
        if (bottom != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 620), child: bottom),
          ),
      ],
    );
  }
}

/// The name of a page. One word, so it gets smaller before it breaks.
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(text, style: anek(MediaQuery.sizeOf(context).width >= 900 ? 60 : 44, weight: 780, width: 112, height: 1, spacing: -.8)),
    ),
  );
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 4),
    child: Semantics(header: true, child: Text(text, style: anek(22, weight: 720, width: 96, height: 1.2))),
  );
}

/// A line you can tick, with the box big enough to hit.
class TickRow extends StatelessWidget {
  const TickRow({super.key, required this.text, required this.ticked, required this.onPressed, this.note, this.trailing});

  final String text;
  final String? note;
  final bool ticked;
  final VoidCallback onPressed;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final quick = Duration(milliseconds: calm(context) ? 0 : 160);
    return Container(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Tone.line, width: 1.2))),
      child: Row(
        children: [
          Expanded(
            child: Press(
              onPressed: onPressed,
              checked: ticked,
              radius: 10,
              give: .99,
              child: Container(
                constraints: const BoxConstraints(minHeight: 58),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: quick,
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: ticked ? Tone.leaf : Tone.bright,
                        shape: BoxShape.circle,
                        border: Border.all(color: ticked ? Tone.leaf : Tone.wet, width: 2),
                      ),
                      child: ticked ? const GlyphIcon(Glyph.check, size: 19, color: Tone.bright, weight: 3) : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            text,
                            style: anek(19, weight: 600, width: 96, height: 1.2, color: ticked ? Tone.wet : Tone.tamarind)
                                .copyWith(decoration: ticked ? TextDecoration.lineThrough : null),
                          ),
                          if (note != null) Text(note!, style: anek(15, height: 1.25, color: Tone.wet)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
