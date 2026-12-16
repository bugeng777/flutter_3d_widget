import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_3d_widget/src/projection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'depth distribution matches full precision sort with mesh index ties',
    () {
      final rng = Random(42);
      for (final n in [0, 1, 511, 512, 513, 4096]) {
        for (final data in <double Function(int)>[
          (_) => 0,
          (i) => (i % 4 == 1) ? -0.0 : 0.0,
          (i) => i == 1 ? -1e8 : rng.nextDouble(),
          (i) => (i % 17).toDouble() - 8,
          (_) => rng.nextDouble() * 2 - 1,
          (i) => i == 1 ? double.nan : 1.0,
        ]) {
          final depths = Float64List.fromList(List.generate(n * 2, data));
          final visible = List.generate(n, (i) => i * 2 + 1);
          final reference = List.of(visible)
            ..sort((a, b) {
              final c = depths[a].compareTo(depths[b]);
              return c == 0 ? a.compareTo(b) : c;
            });
          expect(sortFaces(visible, depths), orderedEquals(reference));
        }
      }
    },
  );
  test(
    'first scan agrees with indexed picking, including transparent overrides',
    () {
      final mesh = SpatialMesh(
        ByteData.sublistView(
          File('tool/lab/assets/harbor.glb').readAsBytesSync(),
        ),
        normalize: true,
      );
      final scene = SpatialScene(
        animation: 'clip:${mesh.clips.keys.single}',
        pitch: 23,
      );
      Projection frame() => Projection(mesh, scene, 390, -.2, 0, .3);
      final indexed = frame()..pick(Offset.zero, scene);
      var hits = 0, misses = 0;
      for (int x = 0; x < 390; x += 39) {
        for (int y = 0; y < 390; y += 39) {
          final point = Offset(x.toDouble(), y.toDouble());
          final hit = indexed.pick(point, scene);
          expect(frame().pick(point, scene), hit);
          if (hit == null) {
            misses++;
            continue;
          }
          hits++;
          final hidden = scene.copyWith(colors: {hit.material: 0});
          expect(frame().pick(point, hidden), indexed.pick(point, hidden));
        }
      }
      expect(hits, greaterThan(0));
      expect(misses, greaterThan(0));
    },
  );
}
