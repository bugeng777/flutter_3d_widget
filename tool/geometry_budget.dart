// flutter test --no-pub -r expanded tool/geometry_budget.dart
// Counts Dart-side geometry payload, not GPU traffic or execution time.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_3d_widget/src/projection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final name in [
    'harbor',
    'alpine',
    'marbles',
    'squirrel',
    'pelican',
    'pelican_high',
  ]) {
    test(name, () async {
      final mesh = SpatialMesh(
        ByteData.sublistView(
          File('tool/lab/assets/$name.glb').readAsBytesSync(),
        ),
        normalize: true,
      );
      final scene = SpatialScene(
        animation: 'clip:${mesh.clips.keys.first}',
        pitch: 22,
      );
      final light = SpatialLighting(scene.lights);
      final counts = <int>[];
      for (int i = 0; i < 48; i++) {
        final t = i / 48;
        final frame = Projection(
          mesh,
          scene,
          390,
          .5 * math.sin(t * 2 * math.pi),
          0,
          t,
        );
        counts.add(frame.faces.length);
        expect(frame.positions.lengthInBytes, frame.faces.length * 24);
        if (i != 0) continue;
        final mask = frame.groundShadow(scene, light);
        // Repack this frame for validation only. A production implementation
        // should cache the topology and project directly into compact points.
        final remap = <int, int>{};
        final points = <double>[];
        final corners = <int>[];
        final batches = <Batch>[];
        int cursor = 0, indexed = 0;
        void flush() {
          if (corners.isEmpty) return;
          final xy = Float32List.fromList(points);
          final ids = Uint16List.fromList(corners);
          indexed += xy.lengthInBytes + ids.lengthInBytes;
          batches.add((xy, ids));
          remap.clear();
          points.clear();
          corners.clear();
        }

        for (final (a, b, c, color, _, _) in mesh.triangles) {
          if (color.toARGB32() >>> 24 == 0) continue;
          // Leave room for a whole triangle under the 16-bit index limit.
          if (remap.length + 3 > 65536) flush();
          for (final id in [a, b, c]) {
            corners.add(
              remap.putIfAbsent(id, () {
                points
                  ..add(mask[cursor])
                  ..add(mask[cursor + 1]);
                return remap.length;
              }),
            );
            cursor += 2;
          }
        }
        flush();
        expect(cursor, mask.length);
        final original = await raster([(mask, null)]);
        final compact = await raster(batches);
        expect(compact, orderedEquals(original));
        // ignore: avoid_print
        print(
          '$name faces=${mesh.triangles.length} batches=${batches.length} shadowBytes=${mask.lengthInBytes} indexedShadowBytes=$indexed',
        );
      }
      counts.sort();
      // ignore: avoid_print
      print(
        '$name visibleP50=${counts[23]} visibleP95=${counts[45]} mainBytesP50=${counts[23] * 36}',
      );
    });
  }
}

typedef Batch = (Float32List, Uint16List?);

// Compare the hard mask before the common blur and opacity pass.
Future<Uint32List> raster(List<Batch> batches) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  for (final (points, indices) in batches) {
    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      points,
      indices: indices,
    );
    canvas.drawVertices(vertices, ui.BlendMode.srcOver, ui.Paint());
    vertices.dispose();
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(390, 390);
  picture.dispose();
  try {
    final pixels = Uint32List.sublistView((await image.toByteData())!);
    expect(pixels.any((pixel) => pixel != 0), isTrue);
    return pixels;
  } finally {
    image.dispose();
  }
}
