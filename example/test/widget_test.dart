import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_spatial/flutter_spatial.dart';
import 'package:spatial_example/main.dart';
import 'package:spatial_example/orbit.dart';

void main() {
  testWidgets('Blender model routes taps, scroll and rotation', (tester) async {
    final bytes = await rootBundle.load('assets/orbit.glb');
    await tester.pumpWidget(MaterialApp(home: Playground(Orbit(bytes))));
    final state = tester.state<PlaygroundState>(find.byType(Playground));
    final view = find.byType(SpatialHitRegion);
    final side = tester.getSize(view).width;
    final hole = tester.getCenter(view) + Offset(0, side * .4 / 5.3);
    final head = hole - Offset(0, side * 1.65 / 5.3);
    await tester.tapAt(head);
    await tester.pump();
    expect(state.taps, 1);
    expect(state.row, isNull);
    await tester.tapAt(hole);
    await tester.pump();
    expect(state.row, isNotNull);
    expect(state.taps, 1);
    await tester.dragFrom(hole, const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(state.scroll.offset, greaterThan(0));
    final before = state.yaw;
    await tester.dragFrom(head, const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(state.yaw, greaterThan(before));
    await tester.tapAt(hole);
    await tester.pump();
    expect(state.taps, 2);
  });
}
