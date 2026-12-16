import 'package:flutter/material.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:widget_playground/main.dart' as app;

void main() {
  testWidgets('mobile scene presets, touch-through and weather page', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    app.main();
    final view = find.byType(SpatialView);
    Future<void> waitForModel([Finder? target]) async {
      await tester.pump();
      for (int i = 0; i < 100 && (target ?? view).evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
    }

    await waitForModel();
    for (final (name, clip) in [
      ('灯塔港', 'Tide'),
      ('弹珠工坊', 'Pinwheel'),
      ('雪山缆车', 'Summit'),
    ]) {
      await tester.tap(find.text(name));
      await waitForModel();
      expect(tester.widget<SpatialView>(view).scene.clip, clip);
      await tester.tap(find.text('底层按钮 · 0'));
      await tester.pump();
      expect(find.text('底层按钮 · 1'), findsOneWidget);
    }
    await tester.tap(find.byTooltip('天气示例'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    await waitForModel(find.text("Snowline"));
    expect(find.text('Snowline'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hour-1')));
    await tester.pump();
    expect(find.textContaining('小雪  ·  13:00'), findsOneWidget);
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    expect(tester.widget<SpatialView>(view).scene.clip, 'Summit');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
