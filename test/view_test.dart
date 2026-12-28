import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final mesh = SpatialMesh(
    ByteData.sublistView(File('tool/lab/assets/orbit.glb').readAsBytesSync()),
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

  testWidgets(
    'capped sampling preserves time and accepts immediate camera edits',
    (tester) async {
      final key = GlobalKey<SpatialViewState>();
      Widget model(int? fps, {double yaw = 0}) => SpatialView(
        key: key,
        mesh: mesh,
        maxFps: fps,
        scene: SpatialScene(animation: 'spin', yaw: yaw),
      );
      await tester.pumpWidget(model(30));
      await tester.pump();
      final view = key.currentState!;
      final before = view.projectionCount;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(view.projectionCount - before, 6);
      expect(view.clock.value, closeTo(.05, .00001));
      await tester.pumpWidget(model(30, yaw: 20));
      expect(view.projectionCount - before, 7);
      await tester.pumpWidget(model(null, yaw: 20));
      final full = view.projectionCount;
      await tester.pump(const Duration(milliseconds: 10));
      await tester.pump(const Duration(milliseconds: 10));
      expect(view.projectionCount - full, 2);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'lighting and shadow can change independently without reprojection or lost hits',
    (tester) async {
      final key = GlobalKey<SpatialViewState>();
      CustomPainter? previous;
      for (final flags in [
        (true, true),
        (false, true),
        (false, false),
        (true, false),
      ]) {
        await tester.pumpWidget(
          Center(
            child: SizedBox.square(
              dimension: 320,
              child: SpatialView(
                key: key,
                mesh: mesh,
                lightingEnabled: flags.$1,
                shadowEnabled: flags.$2,
                frameKey: const ValueKey('model'),
              ),
            ),
          ),
        );
        final painter = tester
            .widget<CustomPaint>(find.byKey(const ValueKey('model')))
            .painter!;
        if (previous != null) expect(painter.shouldRepaint(previous), isTrue);
        previous = painter;
        expect(key.currentState!.projectionCount, 1);
        expect(key.currentState!.pick(const Offset(160, 85))?.node, 'Visor');
        expect(key.currentState!.pick(const Offset(5, 5)), isNull);
      }
    },
  );

  for (final capped in [false, true]) {
    testWidgets(
      'fixed taps follow the visible spinning arm (capped: $capped)',
      (tester) async {
        final key = GlobalKey<SpatialViewState>();
        final events = <String>[];
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox.square(
                dimension: 300,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => events.add('back'),
                    ),
                    SpatialView(
                      key: key,
                      mesh: mesh,
                      scene: const SpatialScene(animation: 'spin'),
                      maxFps: capped ? 1 : null,
                      onTap: (hit) => events.add(hit?.node ?? 'miss'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final view = key.currentState!;
        final point =
            tester.getTopLeft(find.byKey(key)) + const Offset(65, 165);
        // Orbit turns once in four seconds. Each quarter-turn alternates
        // between an arm and empty space at this fixed screen coordinate.
        const turns = ['Arm.L', 'back', 'Arm.R', 'back', 'Arm.L'];
        Future<void> tap(String target) async {
          events.clear();
          await tester.tapAt(point);
          expect(events, [target], reason: 'phase ${view.clock.value}');
        }

        await tap(turns.first);
        for (var i = 1; i < turns.length; i++) {
          final before = view.projectionCount;
          await tester.pump(const Duration(milliseconds: 750));
          // The clock advances even when the last projection is held.
          expect(view.clock.value, closeTo((i - .25) / 4, .00001));
          await tap(capped ? turns[i - 1] : turns[i]);
          expect(view.projectionCount - before, capped ? 0 : 1);
          await tester.pump(const Duration(milliseconds: 250));
          await tap(turns[i]);
          expect(view.projectionCount - before, capped ? 1 : 2);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final startOnArm in [false, true]) {
    testWidgets('drag stays with its initial target (on arm: $startOnArm)', (
      tester,
    ) async {
      final key = GlobalKey<SpatialViewState>();
      final scroll = ScrollController(initialScrollOffset: 200);
      addTearDown(scroll.dispose);
      final changes = <SpatialScene>[];
      final taps = <String>[];
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox.square(
              dimension: 300,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ListView.builder(
                    controller: scroll,
                    physics: const ClampingScrollPhysics(),
                    itemExtent: 50,
                    itemCount: 30,
                    itemBuilder: (_, _) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => taps.add('list'),
                    ),
                  ),
                  SpatialView(
                    key: key,
                    mesh: mesh,
                    scene: const SpatialScene(animation: 'spin'),
                    onChanged: changes.add,
                    onTap: (hit) => taps.add(hit?.node ?? 'miss'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      if (!startOnArm) await tester.pump(const Duration(seconds: 1));
      final view = key.currentState!;
      const local = Offset(65, 165);
      final point = tester.getTopLeft(find.byKey(key)) + local;
      expect(view.pick(local)?.node, startOnArm ? 'Arm.L' : null);
      final drag = await tester.startGesture(point);
      // Cross touch slop and return to the exact same pixel before the
      // model rotates. Only the animation can change its coverage now.
      await drag.moveBy(const Offset(0, 36));
      await drag.moveBy(const Offset(0, -36));
      await tester.pump();
      expect(changes.isNotEmpty, startOnArm);
      expect(scroll.offset != 200, !startOnArm);
      final before = scroll.offset;
      changes.clear();
      await tester.pump(const Duration(seconds: 1));
      expect(view.pick(local)?.node, startOnArm ? null : 'Arm.R');
      await drag.moveBy(const Offset(0, -8));
      await tester.pump();
      expect(scroll.offset, before + (startOnArm ? 0 : 8));
      if (startOnArm) {
        expect(changes.single.pitch, lessThan(0));
      } else {
        expect(changes, isEmpty);
      }
      await drag.up();
      await tester.pump();
      expect(taps, isEmpty);
      // A fresh pointer must use the new silhouette.
      await tester.tapAt(point);
      expect(taps, [startOnArm ? 'list' : 'Arm.R']);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
