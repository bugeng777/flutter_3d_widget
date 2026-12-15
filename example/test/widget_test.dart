import "package:flutter_spatial/flutter_spatial.dart";
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spatial_example/main.dart';

void main() {
  testWidgets('hole passes taps and scrolls, solid surface takes gestures', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Playground()));
    final view = find.byType(SpatialHitRegion);
    final center = tester.getCenter(view);
    final edge = center + Offset(tester.getSize(view).width * .34, 0);
    await tester.tapAt(edge);
    await tester.pump();
    expect(find.text('Ring 1   /   Row –'), findsOneWidget);
    await tester.tapAt(center);
    await tester.pump();
    expect(find.text('Ring 1   /   Row –'), findsNothing);
    final list = tester.state<ScrollableState>(find.byType(Scrollable));
    await tester.dragFrom(edge, const Offset(0, -70));
    await tester.pumpAndSettle();
    expect(list.position.pixels, 0);
    await tester.dragFrom(center, const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(list.position.pixels, greaterThan(0));
  });
}
