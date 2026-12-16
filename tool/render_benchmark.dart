// flutter test --no-pub -r expanded tool/render_benchmark.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_3d_widget/src/projection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final name in ['harbor', 'squirrel', 'pelican', 'pelican_high']) {
    test(name, () {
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
      final samples = [for (int i = 0; i < 4; i++) <int>[]];
      final watch = Stopwatch();
      for (int i = -12; i < 48; i++) {
        final t = i / 48;
        watch
          ..reset()
          ..start();
        final g = Projection(
          mesh,
          scene,
          390,
          .5 * math.sin(t * 2 * math.pi),
          0,
          t % 1,
        );
        final projected = watch.elapsedMicroseconds;
        final recorder = PictureRecorder();
        SpatialPainter(
          g,
          scene,
          lightingEnabled: true,
          shadowEnabled: false,
          shadowMode: SpatialShadowMode.blob,
        ).paint(Canvas(recorder), const Size.square(390));
        recorder.endRecording().dispose();
        final recorded = watch.elapsedMicroseconds;
        g.pick(const Offset(195, 195), scene);
        final picked = watch.elapsedMicroseconds;
        if (i >= 0) {
          samples[0].add(projected);
          samples[1].add(recorded - projected);
          samples[2].add(recorded);
          samples[3].add(picked - recorded);
        }
      }
      String stats(List<int> s) {
        s.sort();
        return '${s[23]}/${s[45]}';
      }

      // ignore: avoid_print
      print(
        '$name projection,paint,total,first_pick (p50/p95 us): ${samples.map(stats).join(" ")}',
      );
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}
