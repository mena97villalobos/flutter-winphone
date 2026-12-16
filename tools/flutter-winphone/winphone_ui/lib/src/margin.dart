import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Insets [child] by [margin] the way a XAML Margin does, negative sides
/// included: a negative side moves the child past the box's edge and makes
/// the box that much smaller, so what follows moves closer.
///
/// The Windows Phone templates use negative margins to trim Segoe's line
/// box (a page title's -7 top, a pivot title's -7 bottom), and [Padding]
/// takes no negative insets. The child is painted outside the box, unclipped,
/// as XAML draws it.
class XamlMargin extends SingleChildRenderObjectWidget {
  /// Insets [child] by [margin].
  const XamlMargin({super.key, required this.margin, super.child});

  /// The margin; any side may be negative.
  final EdgeInsets margin;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderXamlMargin(margin);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderXamlMargin).margin = margin;
  }
}

class _RenderXamlMargin extends RenderShiftedBox {
  _RenderXamlMargin(this._margin) : super(null);

  EdgeInsets _margin;

  set margin(EdgeInsets value) {
    if (value == _margin) {
      return;
    }
    _margin = value;
    markNeedsLayout();
  }

  BoxConstraints _inner(BoxConstraints constraints) {
    double shrink(double value, double by) => value.isFinite ? math.max(0, value - by) : value;
    return BoxConstraints(
      minWidth: shrink(constraints.minWidth, _margin.horizontal),
      maxWidth: shrink(constraints.maxWidth, _margin.horizontal),
      minHeight: shrink(constraints.minHeight, _margin.vertical),
      maxHeight: shrink(constraints.maxHeight, _margin.vertical),
    );
  }

  Size _outer(BoxConstraints constraints, Size child) {
    return constraints.constrain(
      Size(math.max(0, child.width + _margin.horizontal), math.max(0, child.height + _margin.vertical)),
    );
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(0, (child?.getMinIntrinsicWidth(math.max(0, height - _margin.vertical)) ?? 0) + _margin.horizontal);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(0, (child?.getMaxIntrinsicWidth(math.max(0, height - _margin.vertical)) ?? 0) + _margin.horizontal);

  @override
  double computeMinIntrinsicHeight(double width) =>
      math.max(0, (child?.getMinIntrinsicHeight(math.max(0, width - _margin.horizontal)) ?? 0) + _margin.vertical);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      math.max(0, (child?.getMaxIntrinsicHeight(math.max(0, width - _margin.horizontal)) ?? 0) + _margin.vertical);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final RenderBox? child = this.child;
    return _outer(constraints, child == null ? Size.zero : child.getDryLayout(_inner(constraints)));
  }

  @override
  void performLayout() {
    final RenderBox? child = this.child;
    if (child == null) {
      size = _outer(constraints, Size.zero);
      return;
    }
    child.layout(_inner(constraints), parentUsesSize: true);
    size = _outer(constraints, child.size);
    (child.parentData! as BoxParentData).offset = Offset(_margin.left, _margin.top);
  }
}
