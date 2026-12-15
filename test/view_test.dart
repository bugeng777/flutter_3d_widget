import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_spatial/flutter_spatial.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final mesh = SpatialMesh(
    ByteData.sublistView(File('example/assets/orbit.glb').readAsBytesSync()),
  );
  testWidgets(
    'two independent overlays share one mesh, filter opacity and pause in background',
    (tester) async {
      final a = GlobalKey<SpatialViewState>(),
          b = GlobalKey<SpatialViewState>();
      Widget pair(SpatialScene scene) => Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            SizedBox.square(
              dimension: 320,
              child: SpatialView(key: a, mesh: mesh, scene: scene),
            ),
            SizedBox.square(
              dimension: 320,
              child: SpatialView(key: b, mesh: mesh),
            ),
          ],
        ),
      );
      const scene = SpatialScene();
      await tester.pumpWidget(pair(scene));
      const head = Offset(160, 85);
      expect(a.currentState!.pick(head)?.node, 'Visor');
      final all = {for (final f in mesh.triangles) f.$5: 0};
      await tester.pumpWidget(pair(scene.copyWith(colors: all)));
      expect(a.currentState!.pick(head), isNull);
      expect(a.currentState!.projectionCount, 1);
      expect(b.currentState!.pick(head)?.node, 'Visor');
      await tester.pumpWidget(pair(scene.copyWith(animation: 'sway')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(a.currentState!.running, isTrue);
      expect(b.currentState!.projectionCount, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      expect(a.currentState!.running, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(a.currentState!.running, isTrue);
      await tester.pumpWidget(const SizedBox());
      expect(a.currentState, isNull);
    },
  );

  testWidgets('bounds and none override silhouette hit testing', (
    tester,
  ) async {
    int hits = 0;
    for (final mode in SpatialHitMode.values) {
      await tester.pumpWidget(
        Center(
          child: SizedBox.square(
            dimension: 300,
            child: SpatialView(mesh: mesh, hitMode: mode, onTap: (_) => hits++),
          ),
        ),
      );
      final center = tester.getCenter(find.byType(SpatialHitRegion));
      final before = hits;
      await tester.tapAt(center);
      await tester.tapAt(center - const Offset(0, 72));
      expect(hits - before, switch (mode) {
        SpatialHitMode.mesh => 1,
        SpatialHitMode.none => 0,
        SpatialHitMode.bounds => 2,
      });
    }
  });
}
