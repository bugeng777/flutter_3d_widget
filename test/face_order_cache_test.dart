import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_3d_widget/src/projection.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Uint8List> pixels(Projection g, SpatialScene scene) async {
  final recorder = ui.PictureRecorder();
  SpatialPainter(
    g,
    scene,
    lightingEnabled: true,
    shadowEnabled: false,
    shadowMode: SpatialShadowMode.blob,
  ).paint(ui.Canvas(recorder), ui.Size.square(g.side));
  final picture = recorder.endRecording();
  final image = await picture.toImage(g.side.toInt(), g.side.toInt());
  picture.dispose();
  final bytes = await image.toByteData();
  image.dispose();
  return Uint8List.sublistView(bytes!);
}

void main() {
  test(
    'depth ties, signed zeros, newly visible faces and full-sort fallback',
    () {
      final cache = FaceOrderCache();
      final rng = Random(41);
      var merges = 0;
      for (final size in [0, 511, 512, 1024, 4096]) {
        var depths = Float64List(size);
        for (int step = 0; step < 18; step++) {
          final previous = depths;
          depths = Float64List(size);
          final visible = <int>[];
          for (int i = 0; i < size; i++) {
            if (step > 0 && i % 23 == step) continue;
            visible.add(i);
            if (step == 17) {
              depths[i] = i + 1.5;
            } else if (rng.nextInt(5) == 0) {
              depths[i] = [0.0, -0.0, -.5, .5][rng.nextInt(4)];
            } else {
              depths[i] = previous[i];
            }
          }
          final reference = List.of(visible)
            ..sort((a, b) {
              final d = depths[a].compareTo(depths[b]);
              return d == 0 ? a.compareTo(b) : d;
            });
          final ordered = cache.sort(visible, depths);
          expect(ordered, orderedEquals(reference));
          if (cache.reused > 0) merges++;
          if (step == 17 || size < 512) expect(cache.reused, 0);
        }
      }
      expect(merges, greaterThan(0));
    },
  );

  test('a full sort refreshes membership for the next merge', () {
    final cache = FaceOrderCache();
    List<int> visible() => List.generate(800, (i) => i);
    cache.sort(visible()..remove(7), Float64List(800));
    final changed = Float64List(800)..fillRange(1, 700, -1);
    // Face zero passes the probe, then the majority changes.
    final full = cache.sort(visible(), changed);
    expect(cache.reused, 0);
    final next = cache.sort(visible(), Float64List.fromList(changed));
    expect(cache.reused, 800);
    expect(next, orderedEquals(full));
    final exposed = Float64List.fromList(changed)..[7] = 0;
    cache.sort(visible()..remove(7), Float64List.fromList(exposed));
    expect(
      cache.sort(visible(), exposed),
      orderedEquals(sortFaces(visible(), exposed)),
    );
    expect(cache.reused, 799);
  });

  for (final name in ['alpine', 'marbles', 'squirrel']) {
    testWidgets('$name matches full sorting for pixels and picking', (t) async {
      final mesh = SpatialMesh(
        ByteData.sublistView(
          File('tool/lab/assets/$name.glb').readAsBytesSync(),
        ),
        normalize: true,
      );
      final base = SpatialScene(
        animation: 'clip:${mesh.clips.keys.single}',
        pitch: 22,
      );
      final cache = FaceOrderCache();
      final first = Projection(mesh, base, 256, 0, 0, 0, orderCache: cache);
      final saved = List.of(first.faces);
      final material = mesh.triangles[first.faces.last].$5;
      var hits = 0, misses = 0, reused = 0;
      for (int i = 1; i <= 6; i++) {
        final scene = base.copyWith(
          zoom: i >= 4 ? 1.6 : 1,
          perspective: i >= 4,
          hidden: i == 3 ? {material} : {},
          colors: i == 2 ? {material: 0} : {},
        );
        Projection render(FaceOrderCache? order) => Projection(
          mesh,
          scene,
          256,
          i >= 4 ? .45 : 0,
          0,
          i / 6,
          orderCache: order,
          keepInFrame: true,
        );
        final full = render(null), cached = render(cache);
        reused += cache.reused;
        expect(cached.faces, orderedEquals(full.faces));
        expect(cached.frameScale, full.frameScale);
        await t.runAsync(() async {
          expect(
            listEquals(await pixels(full, scene), await pixels(cached, scene)),
            isTrue,
          );
        });
        for (int x = 4; x < 256; x += 8) {
          for (int y = 4; y < 256; y += 8) {
            final point = ui.Offset(x.toDouble(), y.toDouble());
            final hit = full.pick(point, scene);
            expect(cached.pick(point, scene), hit);
            if (hit == null) {
              misses++;
            } else {
              hits++;
            }
          }
        }
        final transparent = scene.copyWith(
          colors: {for (final face in mesh.triangles) face.$5: 0},
        );
        expect(cached.pick(const ui.Offset(128, 128), transparent), isNull);
      }
      expect(first.faces, orderedEquals(saved));
      expect(hits, greaterThan(0));
      expect(misses, greaterThan(0));
      if (name != 'squirrel') expect(reused, greaterThan(0));
    });
  }
}
