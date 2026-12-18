import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A header, a round plate, and the rest. The plate takes the height the other
/// two leave over, but never less than [least]: then the page grows and scrolls.
class PlateBetween extends MultiChildRenderObjectWidget {
  PlateBetween({
    super.key,
    required this.viewport,
    this.least = 232,
    required Widget above,
    required Widget plate,
    required Widget below,
  }) : super(children: [above, plate, below]);

  /// The height that can be seen at once.
  final double viewport;
  final double least;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPlateBetween(viewport, least);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) =>
      (renderObject as _RenderPlateBetween).update(viewport, least);
}

class _Slot extends ContainerBoxParentData<RenderBox> {}

class _RenderPlateBetween extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _Slot>, RenderBoxContainerDefaultsMixin<RenderBox, _Slot> {
  _RenderPlateBetween(this._viewport, this._least);

  double _viewport;
  double _least;

  void update(double viewport, double least) {
    if (viewport == _viewport && least == _least) return;
    _viewport = viewport;
    _least = least;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Slot) child.parentData = _Slot();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final above = firstChild!, plate = childAfter(above)!, below = childAfter(plate)!;
    final wide = BoxConstraints.tightFor(width: width);
    above.layout(wide, parentUsesSize: true);
    below.layout(wide, parentUsesSize: true);
    const gap = 8.0;
    final left = _viewport - above.size.height - below.size.height - gap * 2;
    final side = math.min(width - 24, math.max(_least, left));
    plate.layout(BoxConstraints.tight(Size.square(side)));
    final height = math.max(_viewport, above.size.height + side + below.size.height + gap * 2);
    size = constraints.constrain(Size(width, height));
    final spare = height - above.size.height - side - below.size.height;
    (above.parentData! as _Slot).offset = Offset.zero;
    (plate.parentData! as _Slot).offset = Offset((width - side) / 2, above.size.height + spare / 2);
    (below.parentData! as _Slot).offset = Offset(0, height - below.size.height);
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => defaultHitTestChildren(result, position: position);
}
