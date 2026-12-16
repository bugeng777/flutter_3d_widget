import 'package:flutter/material.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:widget_playground/main.dart' as app;

void main() {
  testWidgets('The button is inside the overlay and respects its hit mode', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      app.main();
      await tester.pump();
      for (
        var i = 0;
        i < 100 && find.byType(SpatialView).evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    final button = find.text('底层按钮 · 0');
    final point = tester.getCenter(button);
    expect(tester.getRect(find.byType(SpatialView)).contains(point), isTrue);
    await tester.tapAt(point);
    await tester.pump();
    expect(find.text('底层按钮 · 1'), findsOneWidget);
    await tester.tap(find.text('交互'));
    await tester.pump();
    await tester.tap(find.text('整个方框'));
    await tester.pump();
    await tester.tapAt(point);
    await tester.pump();
    expect(find.text('底层按钮 · 1'), findsOneWidget);
    expect(find.text('组件接收了空白处的点击'), findsOneWidget);
    await tester.tap(find.text('全部穿透'));
    await tester.pump();
    await tester.tapAt(point);
    await tester.pump();
    expect(find.text('底层按钮 · 2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
