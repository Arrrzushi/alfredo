import 'package:flutter/widgets.dart';
import 'package:path_drawing/path_drawing.dart';

/// One set of icons, one pen: 24 grid, 2 wide, round ends.
enum Glyph {
  thali('M12 2.8a9.2 9.2 0 1 0 .01 0Z M12 5.6a2.3 2.3 0 1 0 .01 0Z M7.7 12.3a2.3 2.3 0 1 0 .01 0Z M16.3 12.3a2.3 2.3 0 1 0 .01 0Z'),
  jar('M7 8.5h10c1 1.2 1.5 2.4 1.5 4V18a2.5 2.5 0 0 1-2.5 2.5H8A2.5 2.5 0 0 1 5.500 18v-5.500c0-1.600.5-2.800 1.500-4Z M7.500 8.500v-4h9v4 M5.800 14.500h12.400'),
  bag('M5 9h14l1.200 9.200a2.200 2.200 0 0 1-2.200 2.500H6a2.200 2.200 0 0 1-2.200-2.500Z M8.500 12V7.500a3.500 3.500 0 0 1 7 0V12'),
  ask('M4 6.500A2.500 2.500 0 0 1 6.500 4h11A2.500 2.500 0 0 1 20 6.500v8a2.500 2.500 0 0 1-2.500 2.500H11l-4.500 3.500V17A2.500 2.500 0 0 1 4 14.500Z M8.500 9h7 M8.500 12.500h4'),
  dials('M4 7h8 M18 7h2 M15 4.500a2.500 2.500 0 1 0 .01 0Z M4 17h2 M12 17h8 M9 14.500a2.500 2.500 0 1 0 .01 0Z'),
  back('M14.500 5.500 8 12l6.500 6.500'),
  down('M6 9.500l6 6 6-6'),
  close('M6 6l12 12 M18 6L6 18'),
  plus('M12 5v14 M5 12h14'),
  minus('M5 12h14'),
  check('M5 12.800l4.600 4.600L19 7.500'),
  mic('M12 3.500a3 3 0 0 1 3 3v5a3 3 0 0 1-6 0v-5a3 3 0 0 1 3-3Z M5.500 11.500a6.500 6.500 0 0 0 13 0 M12 18v3'),
  speaker('M4 9.500v5h3.500L12.500 19V5L7.500 9.500Z M16 9a4.200 4.200 0 0 1 0 6 M18.600 6.400a8 8 0 0 1 0 11.200'),
  mute('M4 9.500v5h3.500L12.500 19V5L7.500 9.500Z M16.500 9.500l5 5 M21.500 9.500l-5 5'),
  pause('M8.500 5.500v13 M15.500 5.500v13'),
  play('M8 5.500v13l10.500-6.500Z'),
  repeat('M19 12a7 7 0 1 1-2.300-5.200 M19 3.800v4h-4'),
  undo('M8.500 5L4.500 9l4 4 M4.500 9H14a5 5 0 0 1 0 10h-3.500'),
  camera('M4 8.500A2 2 0 0 1 6 6.500h2L9.500 4h5L16 6.500h2a2 2 0 0 1 2 2v8.500a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2Z M12 9.300a3.500 3.500 0 1 0 .01 0Z'),
  photo('M4 5.500h16v13H4Z M4 16l4.500-4.500 4 4 2.500-2.500 5 4.500 M15.500 8.500a1 1 0 1 0 .01 0Z'),
  flame('M12 3c.800 3.500 5.500 5.600 5.500 11a5.500 5.500 0 0 1-11 0c0-2.600 1.500-4.200 2.600-5.400.400 1.700 1.100 2.400 2 2.700C10.700 8.500 10.900 5.500 12 3Z'),
  hand('M7.500 12.500V6.800a1.500 1.500 0 0 1 3 0V11 M10.500 11V5a1.500 1.500 0 0 1 3 0v6 M13.500 11V6.300a1.500 1.500 0 0 1 3 0V14a6.500 6.500 0 0 1-6.500 6.500c-2.500 0-3.900-1.300-5-3.400l-1.700-3.200a1.500 1.500 0 0 1 2.600-1.500l1.600 2.300'),
  send('M4.500 12h14 M12.500 5.800 18.700 12l-6.200 6.200'),
  copy('M8.500 8.500h11v11h-11Z M15.500 8.500v-4h-11v11h4'),
  moon('M19.500 14A8 8 0 1 1 10 4.500a6.500 6.500 0 0 0 9.500 9.500Z');

  const Glyph(this.data);
  final String data;
}

final _paths = <Glyph, Path>{};

class GlyphIcon extends StatelessWidget {
  const GlyphIcon(this.glyph, {super.key, this.size = 24, this.color, this.weight = 2});

  final Glyph glyph;
  final double size;
  final Color? color;
  final double weight;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(
      glyph,
      color ?? DefaultTextStyle.of(context).style.color ?? const Color(0xFF000000),
      weight,
    ),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color, this.weight);
  final Glyph glyph;
  final Color color;
  final double weight;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      _paths.putIfAbsent(glyph, () => parseSvgPathData(glyph.data)),
      Paint()
        ..style = glyph == Glyph.play ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = weight
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.color != color || old.weight != weight;
}
