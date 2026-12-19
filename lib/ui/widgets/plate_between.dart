import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A header, a plate, and the rest, with a cloth under the first two. The plate
/// takes the height the others leave over, but never less than [least]: then
/// the page grows and scrolls.
class PlateBetween extends MultiChildRenderObjectWidget {
  PlateBetween({
    super.key,
    required this.viewport,
    this.least = 232,
    required Widget behind,
    required Widget above,
    required Widget plate,
    required Widget below,
  }) : super(children: [behind, above, plate, below]);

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
    final behind = firstChild!, above = childAfter(behind)!, plate = childAfter(above)!, below = childAfter(plate)!;
    final wide = BoxConstraints.tightFor(width: width);
    above.layout(wide, parentUsesSize: true);
    below.layout(wide, parentUsesSize: true);
    final left = _viewport - above.size.height - below.size.height;
    final room = math.max(_least, left);
    plate.layout(BoxConstraints.tight(Size(width, room)));
    final cloth = above.size.height + room;
    behind.layout(BoxConstraints.tight(Size(width, cloth)));
    size = constraints.constrain(Size(width, cloth + below.size.height));
    (above.parentData! as _Slot).offset = Offset.zero;
    (behind.parentData! as _Slot).offset = Offset.zero;
    (plate.parentData! as _Slot).offset = Offset(0, above.size.height);
    (below.parentData! as _Slot).offset = Offset(0, cloth);
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => defaultHitTestChildren(result, position: position);
}
