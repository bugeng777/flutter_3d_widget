import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_3d_widget/src/projection.dart';
import 'package:flutter_test/flutter_test.dart';

SpatialMesh load(String name) => SpatialMesh(
  ByteData.sublistView(File('tool/lab/assets/$name.glb').readAsBytesSync()),
  normalize: true,
);

SpatialPainter painter(
  Projection g,
  SpatialScene scene, {
  FaceLightingCache? cache,
  bool lit = true,
}) => SpatialPainter(
  g,
  scene,
  lightingCache: cache,
  lightingEnabled: lit,
  shadowEnabled: true,
  shadowMode: SpatialShadowMode.projected,
);

Future<Uint8List> pixels(SpatialPainter painter) async {
  final recorder = ui.PictureRecorder();
  painter.paint(ui.Canvas(recorder), const ui.Size.square(192));
  final picture = recorder.endRecording();
  final image = await picture.toImage(192, 192);
  picture.dispose();
  final bytes = await image.toByteData();
  image.dispose();
  return Uint8List.sublistView(bytes!);
}

void main() {
  test('repainting a modified mesh never poisons the reference colors', () {
    final mesh = load('alpine');
    const scene = SpatialScene(pitch: 22);
    final g = Projection(mesh, scene, 192, 0, 0, 0);
    final cache = FaceLightingCache();
    void check() {
      final full = painter(g, scene).buildColors();
      final cached = painter(g, scene, cache: cache).buildColors();
      expect(full, isNotNull);
      expect(listEquals(cached, full), isTrue);
    }

    check();
    check();
    check();
    expect(cache.reused, greaterThan(0));
    final n = g.faces.last;
    final original = mesh.triangles[n];
    final (a, b, c, _, material, node) = original;
    mesh.triangles[n] = (a, b, c, const ui.Color(0x80112233), material, node);
    check();
    mesh.triangles[n] = original;
    check();
    if (!mesh.emitters.add(material)) mesh.emitters.remove(material);
    check();
    expect(cache.reused, 0);
    check();
    expect(cache.reused, greaterThan(0));
    final other = Projection(load('alpine'), scene, 192, 0, 0, 0);
    painter(other, scene, cache: cache).buildColors();
    expect(cache.reused, 0);
  });

  for (final name in ['alpine', 'marbles', 'squirrel']) {
    testWidgets('$name lighting matches during playback and scene edits', (
      tester,
    ) async {
      final mesh = load(name);
      final base = SpatialScene(
        animation: 'clip:${mesh.clips.keys.single}',
        pitch: 22,
      );
      final cache = FaceLightingCache();
      // Keep paint and packed-color checks on independent frame streams.
      final paintCache = FaceLightingCache();
      var step = 0;
      Future<void> check(
        SpatialScene scene, {
        double yaw = 0,
        bool lit = true,
        bool reuse = false,
        bool clear = false,
      }) async {
        final g = Projection(
          mesh,
          scene,
          192,
          yaw,
          0,
          step++ / 32,
          keepInFrame: true,
        );
        final full = painter(g, scene, lit: lit);
        final cached = painter(g, scene, cache: cache, lit: lit);
        final expected = full.buildColors();
        expect(expected == null, clear);
        expect(listEquals(cached.buildColors(), expected), isTrue);
        expect(
          cache.reused > 0,
          reuse && name != 'squirrel',
          reason: 'step $step',
        );
        await tester.runAsync(() async {
          final reference = await pixels(full);
          final actual = await pixels(
            painter(g, scene, cache: paintCache, lit: lit),
          );
          expect(listEquals(actual, reference), isTrue);
          expect(paintCache.reused, cache.reused);
          if (clear) expect(reference.every((byte) => byte == 0), isTrue);
        });
        if (clear) {
          expect(g.pick(const ui.Offset(96, 96), scene), isNull);
        }
      }

      await check(base);
      await check(base);
      await check(base, reuse: true);
      final material =
          mesh.triangles[Projection(mesh, base, 192, 0, 0, 0).faces.last].$5;
      final tinted = base.copyWith(colors: {material: 0x806699cc});
      await check(tinted);
      await check(tinted.copyWith(hidden: {material}), reuse: true);
      await check(tinted, reuse: true);
      for (final shape in LightShape.values) {
        final relit = tinted.copyWith(
          lights: SpatialLights(shape: shape, azimuth: 57),
        );
        await check(relit);
        await check(relit, reuse: true);
      }
      await check(base, lit: false);
      await check(base);
      await check(base);
      await check(base, reuse: true);
      await check(base, yaw: .42);
      await check(
        base.copyWith(colors: {for (final f in mesh.triangles) f.$5: 0}),
        clear: true,
      );
      await check(base);
    });

    testWidgets('$name keeps picking and shading across a one-frame stop', (
      tester,
    ) async {
      final mesh = load(name);
      final clip = SpatialScene(
        animation: 'clip:${mesh.clips.keys.single}',
        pitch: 22,
      );
      final light = FaceLightingCache();
      final combined = FaceLightingCache();
      final order = FaceOrderCache();
      final vertices = VertexProjectionCache();
      final grid = [
        for (double y = 4; y < 192; y += 8)
          for (double x = 4; x < 192; x += 8) ui.Offset(x, y),
      ];
      var frame = 0;
      Future<List<SpatialHit?>> check(
        SpatialScene scene,
        double yaw, {
        bool? reuse,
      }) async {
        final label = '$name frame $frame at yaw $yaw';
        final phase = frame++ / 32;
        Projection project({bool useCaches = false}) => Projection(
          mesh,
          scene,
          192,
          yaw,
          0,
          phase,
          keepInFrame: true,
          orderCache: useCaches ? order : null,
          vertexCache: useCaches ? vertices : null,
        );
        final full = project(), cached = project(useCaches: true);
        expect(listEquals(cached.faces, full.faces), isTrue, reason: label);
        expect(
          listEquals(cached.positions, full.positions),
          isTrue,
          reason: label,
        );
        expect(cached.frameScale, full.frameScale, reason: label);
        if (scene.hidden.isNotEmpty) {
          expect(
            cached.faces.any(
              (i) => scene.hidden.contains(mesh.triangles[i].$5),
            ),
            isFalse,
            reason: label,
          );
        }
        await tester.runAsync(() async {
          final reference = await pixels(painter(full, scene));
          for (final (g, cache) in [(full, light), (cached, combined)]) {
            final actual = await pixels(painter(g, scene, cache: cache));
            expect(listEquals(actual, reference), isTrue, reason: label);
          }
        });
        expect(combined.reused, light.reused, reason: label);
        if (reuse != null) {
          expect(light.reused > 0, reuse, reason: label);
        }
        final hits = [for (final p in grid) full.pick(p, scene)];
        final actual = [for (final p in grid) cached.pick(p, scene)];
        expect(listEquals(actual, hits), isTrue, reason: label);
        expect(hits, contains(null), reason: label);
        expect(hits.whereType<SpatialHit>(), isNotEmpty, reason: label);
        return hits;
      }

      // Warm both streams, reverse after exactly one stationary frame, then
      // return to the original angle at a different point in the clip.
      final hasStaticFaces = name != 'squirrel';
      await check(clip, 0);
      await check(clip, 0);
      await check(clip, 0, reuse: hasStaticFaces);
      for (final yaw in [.125, .25, .25, .125, 0.0, 0.0]) {
        await check(clip, yaw, reuse: false);
      }
      await check(clip, 0, reuse: hasStaticFaces);

      // Remove a material that actually covers a probe. The same point must
      // now reach a deeper face or pass through, even with warm caches.
      final still = clip.copyWith(animation: 'none');
      final before = await check(still, 0);
      expect(vertices.reused, 0);
      final index = before.indexWhere((hit) => hit != null);
      final material = before[index]!.material;
      final tinted = still.copyWith(colors: {material: 0x806699cc});
      final translucent = await check(tinted, 0, reuse: false);
      expect(listEquals(translucent, before), isTrue);
      await check(tinted, 0, reuse: true);
      expect(order.reused, greaterThan(0));
      final clear = still.copyWith(colors: {material: 0});
      final behind = await check(clear, 0, reuse: false);
      expect(behind[index]?.material, isNot(material));
      expect(
        behind.whereType<SpatialHit>().any((hit) => hit.material == material),
        isFalse,
      );
      final hidden = await check(still.copyWith(hidden: {material}), 0);
      expect(listEquals(hidden, behind), isTrue);
      final restored = await check(still, 0, reuse: true);
      expect(listEquals(restored, before), isTrue);
      await check(still, 0, reuse: true);
      await check(clip, 0);
      expect(vertices.reused, 0);
      await check(clip, 0, reuse: hasStaticFaces);
      expect(vertices.reused > 0, hasStaticFaces);
    });

    testWidgets(
      '$name preserves overlapping picks through lens and light edits',
      (tester) async {
        final mesh = load(name);
        final order = FaceOrderCache();
        final vertices = VertexProjectionCache();
        final lighting = FaceLightingCache();
        final base = SpatialScene(
          animation: 'clip:${mesh.clips.keys.single}',
          pitch: 22,
        );
        // Freeze one pose so only the camera, lighting and occluder change.
        Projection project(SpatialScene scene, {bool cached = false}) =>
            Projection(
              mesh,
              scene,
              192,
              .3,
              0,
              .375,
              keepInFrame: true,
              orderCache: cached ? order : null,
              vertexCache: cached ? vertices : null,
            );

        // Find a ray crossing two distinct materials. A miss alone would not
        // prove that the rear surface is still selectable.
        (ui.Offset, SpatialHit, SpatialHit) overlap(SpatialScene scene) {
          final g = project(scene);
          for (double y = 4; y < 192; y += 8) {
            for (double x = 4; x < 192; x += 8) {
              final point = ui.Offset(x, y);
              final front = g.pick(point, scene);
              if (front == null) continue;
              final behind = g.pick(
                point,
                scene.copyWith(colors: {front.material: 0}),
              );
              if (behind != null) return (point, front, behind);
            }
          }
          fail('No overlapping materials for $name');
        }

        for (final lens in [
          base,
          base.copyWith(zoom: 1.9),
          base.copyWith(zoom: 1.9, perspective: true),
          base.copyWith(zoom: 1.9, perspective: true, fov: 65),
          base,
        ]) {
          final (point, front, behind) = overlap(lens);
          expect(front.material, isNot(behind.material));
          Future<Uint8List> check(
            SpatialScene scene,
            SpatialHit? expected,
          ) async {
            final full = project(scene), cached = project(scene, cached: true);
            expect(listEquals(cached.faces, full.faces), isTrue);
            expect(listEquals(cached.positions, full.positions), isTrue);
            expect(cached.frameScale, full.frameScale);
            // First query scans faces, second uses the row index.
            for (final g in [full, cached]) {
              expect(g.pick(point, scene), expected);
              expect(g.pick(point, scene), expected);
            }
            final result = await tester.runAsync(() async {
              final reference = await pixels(painter(full, scene));
              final actual = await pixels(
                painter(cached, scene, cache: lighting),
              );
              expect(listEquals(actual, reference), isTrue);
              return actual;
            });
            return result!;
          }

          final original = await check(lens, front);
          expect(vertices.reused, 0);
          final relit = lens.copyWith(
            lights: const SpatialLights(shape: LightShape.point, azimuth: 60),
          );
          final changed = await check(relit, front);
          expect(listEquals(original, changed), isFalse);
          expect(lighting.reused, 0);
          expect(vertices.reused, mesh.points.length);
          await check(relit, front);
          expect(lighting.reused, greaterThan(0));
          await check(relit.copyWith(colors: {front.material: 0}), behind);
          await check(relit.copyWith(hidden: {front.material}), behind);
          final clear = await check(
            relit.copyWith(
              colors: {for (final face in mesh.triangles) face.$5: 0},
            ),
            null,
          );
          expect(clear.every((v) => v == 0), isTrue);
          expect(listEquals(await check(lens, front), original), isTrue);
        }
      },
    );
  }
}
