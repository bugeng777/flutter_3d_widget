import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:spatial_example/miniatures.dart';

void main() {
  testWidgets('rain passes taps and scrolling through the mesh viewport', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: Miniatures()));
    await tester.tap(find.byTooltip('天气页面'));
    final model = find.byType(SpatialView);
    for (int i = 0; i < 100 && model.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    final rect = tester.getRect(model);
    final list = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    final start = rect.topLeft + const Offset(45, 290);
    await tester.dragFrom(start, const Offset(0, -265));
    await tester.pump();
    expect(list.pixels, greaterThan(200));
    final row = find.byKey(const ValueKey('hour-1'));
    final target = tester.getCenter(row).translate(-117, 0);
    expect(rect.contains(target), isTrue);
    await tester.tapAt(target);
    await tester.pump();
    expect(
      find.textContaining('阵雨  ·  13:00', skipOffstage: false),
      findsOneWidget,
    );
    final yaw = tester.widget<SpatialView>(model).scene.yaw;
    await tester.dragFrom(rect.center, const Offset(60, 0));
    await tester.pump();
    expect(tester.widget<SpatialView>(model).scene.yaw, isNot(yaw));
  });
}
