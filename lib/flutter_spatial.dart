import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
export 'lighting.dart';

/// Filters the entire child subtree before any gesture recognizer participates.
///
/// Place gesture detectors inside this widget. Return false in [contains] to
/// let a Stack test the siblings below it. Coordinates are local logical pixels.
class SpatialHitRegion extends SingleChildRenderObjectWidget {
  const SpatialHitRegion({
    super.key,
    required this.contains,
    required Widget child,
  }) : super(child: child);

  final bool Function(Offset position, Size size) contains;

  @override
  RenderProxyBox createRenderObject(BuildContext context) => _Region(contains);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderProxyBox renderObject,
  ) {
    (renderObject as _Region).contains = contains;
  }
}

class _Region extends RenderProxyBox {
  _Region(this.contains);
  bool Function(Offset, Size) contains;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      size.contains(position) &&
      contains(position, size) &&
      super.hitTest(result, position: position);
}
