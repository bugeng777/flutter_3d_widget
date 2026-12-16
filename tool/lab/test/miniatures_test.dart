import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spatial_example/miniatures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final island in Island.values) {
    test('${island.name} moves and closes the six-second loop', () async {
      final mesh = SpatialMesh(
        await rootBundle.load(island.path),
        normalize: true,
      );
      final clip = island.scene(mesh).clip!;
      expect(mesh.clips[clip], 6);
      final start = mesh.pose(clip, 0);
      final end = mesh.pose(clip, 6);
      final mid = mesh.pose(clip, 1.25);
      double delta((double, double, double) a, (double, double, double) b) =>
          (a.$1 - b.$1).abs() + (a.$2 - b.$2).abs() + (a.$3 - b.$3).abs();
      var moving = 0;
      for (var i = 0; i < start.length; i++) {
        if (delta(start[i], mid[i]) > .01) moving++;
        if (delta(start[i], end[i]) > .0001) {
          fail('Loop discontinuity at vertex $i');
        }
      }
      expect(moving, greaterThan(0));
    });
  }
  testWidgets('switch, pause, rotate and reset a miniature', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: Miniatures()));
    final model = find.byType(SpatialView);
    SpatialScene scene() => tester.widget<SpatialView>(model).scene;
    for (final island in Island.values) {
      await tester.tap(find.text(island.label));
      await tester.pump();
      for (int i = 0; i < 100 && model.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      expect(scene().id, island.name);
      await tester.tap(find.byTooltip('暂停'));
      await tester.pump();
      expect(scene().paused, isTrue);
      await tester.tap(find.byTooltip('播放'));
      await tester.pump();
      expect(scene().paused, isFalse);
    }
    final yaw = scene().yaw;
    await tester.drag(model, const Offset(65, 0));
    await tester.pump();
    expect(scene().yaw, isNot(yaw));
    await tester.tap(find.byTooltip('重置视角'));
    await tester.pump();
    expect(scene().yaw, yaw);
  });
}
