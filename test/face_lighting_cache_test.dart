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
  }
}
