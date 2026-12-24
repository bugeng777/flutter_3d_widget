import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/widgets.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Switching presets changes both clocks without resetting the pose',
    (t) async {
      final data = ByteData.sublistView(
        File('tool/lab/assets/orbit.glb').readAsBytesSync(),
      );
      final mesh = SpatialMesh(data);
      final key = GlobalKey<SpatialViewState>();
      for (final (mode, models, snow) in [
        (SpatialPerformanceMode.ultra, 24, 24),
        (SpatialPerformanceMode.balanced, 12, 6),
        (SpatialPerformanceMode.powerSaving, 6, 3),
        (null, 24, 6),
      ]) {
        await t.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SpatialBlizzard(
              performanceMode: mode,
              fog: 0,
              child: SpatialView(
                key: key,
                mesh: mesh,
                performanceMode: mode,
                scene: const SpatialScene(animation: 'spin'),
              ),
            ),
          ),
        );
        await t.pump();
        final view = key.currentState!;
        final count = view.projectionCount;
        final start = view.clock.value;
        var updates = 0;
        void record() => updates++;
        final painter = t
            .widget<CustomPaint>(find.byType(CustomPaint).last)
            .painter!;
        painter.addListener(record);
        // Simulate 200 ms at 120 Hz, independent of the host monitor.
        for (var i = 0; i < 24; i++) {
          await t.pump(const Duration(microseconds: 8333));
        }
        painter.removeListener(record);
        expect(view.projectionCount - count, models, reason: '$mode model');
        expect(updates, snow, reason: '$mode snow');
        expect(view.clock.value - start, closeTo(.05, .0001));
      }
      await t.pumpWidget(const SizedBox());
    },
  );
}
