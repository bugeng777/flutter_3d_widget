import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:spatial_example/relay.dart';

void main() {
  testWidgets('Date tap and vertical swipe turn the sheet behind the station', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(const MaterialApp(home: RelayHome()));
    final leaf = find.byWidgetPredicate(
      (w) => w is SpatialView && w.scene.id == 'calendar',
    );
    final turning = find.byWidgetPredicate(
      (w) => w is SpatialView && w.scene.clip == 'Turn',
    );
    await t.pump();
    for (int i = 0; i < 100 && leaf.evaluate().isEmpty; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await t.pump();
    }
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(leaf, findsOneWidget);
    final date = find.bySemanticsLabel('重播日历翻页');
    await t.tapAt(t.getCenter(date));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(turning, findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    final drag = await t.startGesture(t.getCenter(date));
    await drag.moveBy(const Offset(0, -32));
    await t.pump();
    await drag.moveBy(const Offset(0, -22));
    await t.pump();
    final progress = t.widget<SpatialView>(turning).scene.progress;
    expect(progress, inExclusiveRange(0, 1));
    await drag.up();
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(turning, findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Relay, navigation and three transmissions', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(const MaterialApp(home: RelayHome()));
    Future<void> advance() async {
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.pump();
    }

    Future<void> tap(String name) async {
      await t.tap(find.text(name).last);
      await advance();
    }

    await advance();
    await tap('浮标港');
    await tap('前往回声井');
    for (final (id, freq) in [('echo', 93), ('prism', 107), ('mooring', 98)]) {
      final view = find.byWidgetPredicate(
        (w) => w is SpatialView && w.scene.id != 'calendar',
      );
      for (int i = 0; i < 100 && view.evaluate().isEmpty; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await t.pump();
      }
      final model = t.widget<SpatialView>(view);
      expect(model.scene.id, id);
      expect(model.mesh.clips['Signal'], closeTo(6, .01));
      expect(model.mesh.triangles.length, greaterThan(8000));
      final state = t.state<SpatialViewState>(view);
      final size = t.getSize(view);
      final point = [
        for (final dy in [0, .12, .23, -.12])
          size.center(Offset.zero) + Offset(0, size.height * dy),
      ].firstWhere((p) => state.pick(p) != null);
      final touch = t.getTopLeft(view) + point;
      await t.tapAt(touch);
      await advance();
      expect(find.textContaining('[ '), findsOneWidget);
      await t.dragFrom(touch, const Offset(40, 10));
      await advance();
      final rotated = t.widget<SpatialView>(view).scene;
      expect(rotated.yaw, isNot(model.scene.yaw));
      await t.dragFrom(
        t.getTopLeft(view) + const Offset(8, 60),
        const Offset(65, 25),
      );
      await advance();
      expect(t.widget<SpatialView>(view).scene.yaw, isNot(rotated.yaw));
      await t.tap(find.byTooltip('复位视角'));
      await advance();
      for (int i = 0; i < 100 && view.evaluate().isEmpty; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await t.pump();
      }
      expect(t.widget<SpatialView>(view).scene.yaw, model.scene.yaw);
      await t.tap(
        find.byTooltip('夜间').evaluate().isEmpty
            ? find.byTooltip('日间')
            : find.byTooltip('夜间'),
      );
      await advance();
      if (id == 'echo') {
        final beacon = find.byTooltip('电台');
        expect(t.getRect(view).contains(t.getCenter(beacon)), isTrue);
        await t.tap(beacon);
        await advance();
      } else {
        await tap('接通信号');
      }
      final slider = find.byType(Slider);
      final box = t.getRect(slider);
      await t.tapAt(
        Offset(
          box.left + 24 + (box.width - 48) * (freq - 88) / 20,
          box.center.dy,
        ),
      );
      await advance();
      expect(find.text('信号锁定'), findsOneWidget);
      await tap('记录电文');
    }
    expect(find.text('温室已归港'), findsOneWidget);
    await tap('航行日志');
    await tap('重新值班');
    expect(find.text('已接通  00 / 03'), findsOneWidget);
    for (final size in [
      const Size(320, 568),
      const Size(844, 340),
      const Size(1280, 800),
    ]) {
      await t.binding.setSurfaceSize(size);
      await advance();
    }
    await t.pumpWidget(const SizedBox.shrink());
  });
}
