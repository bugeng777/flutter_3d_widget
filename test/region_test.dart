import 'package:flutter/widgets.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('updates the filter and keeps the original pointer route', (
    tester,
  ) async {
    final events = <String>[];
    Widget build(bool enabled) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Listener(
            behavior: HitTestBehavior.opaque,
            onPointerUp: (_) => events.add('back'),
          ),
          SpatialHitRegion(
            contains: (p, size) => enabled && p.dx < size.width / 2,
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerUp: (_) => events.add('front'),
            ),
          ),
        ],
      ),
    );
    await tester.pumpWidget(build(true));
    await tester.tapAt(const Offset(600, 10));
    final pointer = await tester.startGesture(const Offset(10, 10));
    await tester.pumpWidget(build(false));
    await pointer.up();
    await tester.tapAt(const Offset(10, 10));
    expect(events, ['back', 'front', 'back']);
  });
}
