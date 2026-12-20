// flutter test --no-pub -r expanded tool/face_order_benchmark.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_3d_widget/src/projection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (name, clip) in [
    ('alpine', 'Summit'),
    ('marbles', 'Pinwheel'),
    ('squirrel', 'Acorn'),
  ]) {
    test(name, () {
      final mesh = SpatialMesh(
        ByteData.sublistView(
          File('tool/lab/assets/$name.glb').readAsBytesSync(),
        ),
        normalize: true,
      );
      final scene = SpatialScene(animation: 'clip:$clip', pitch: 22);
      for (final orbit in [false, true]) {
        final full = <int>[], cached = <int>[];
        final cache = FaceOrderCache();
        final watch = Stopwatch();
        int reused = 0, visible = 0;
        // Repeat the A1 orbit to reduce sensitivity to JIT warmup and GC.
        const frames = 48;
        for (int i = -2 * frames; i < 10 * frames; i++) {
          final t = (i % frames) / frames;
          final yaw = orbit ? .5 * math.sin(t * 2 * math.pi) : 0.0;
          Projection project(FaceOrderCache? order) {
            watch
              ..reset()
              ..start();
            final g = Projection(
              mesh,
              scene,
              390,
              yaw,
              0,
              t,
              orderCache: order,
            );
            watch.stop();
            if (i >= 0) {
              (order == null ? full : cached).add(watch.elapsedMicroseconds);
            }
            return g;
          }

          // Reverse the order on alternate cycles so every pose runs
          // equally often first and second on each path.
          final fullFirst = i.isEven == (i ~/ frames).isEven;
          final a = project(fullFirst ? null : cache);
          final b = project(fullFirst ? cache : null);
          if (!listEquals(a.faces, b.faces)) fail('Face order differs at $i');
          if (i >= 0) {
            reused += cache.reused;
            visible += a.faces.length;
          }
        }
        String stats(List<int> times) {
          times.sort();
          int rank(double p) => times[(times.length * p).ceil() - 1];
          return '${rank(.5)}/${rank(.95)}';
        }

        // ignore: avoid_print
        print(
          '$name/${orbit ? "orbit" : "fixed"} projection P50/P95 us: '
          '${stats(full)} -> ${stats(cached)}, reused $reused/$visible',
        );
      }
    });
  }
}
