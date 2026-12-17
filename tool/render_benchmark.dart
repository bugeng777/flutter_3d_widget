// flutter test --no-pub -r expanded tool/render_benchmark.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_3d_widget/src/projection.dart';
import 'package:flutter_test/flutter_test.dart';

const _warmup = 12;
const _frames = 48;
const _side = 390.0;
const _metrics = ['projection', 'paint', 'total', 'first_pick'];

// Keep the animated branches and triangle counts identical across revisions.
const _fixtures = {
  'harbor': ('Tide', 7107),
  'alpine': ('Summit', 10400),
  'marbles': ('Pinwheel', 7394),
  'squirrel': ('Acorn', 17212),
  'pelican': ('Ride', 19128),
  'pelican_high': ('Ride', 177860),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The same script can run in 0.3.0, before the demo assets moved.
  final assets = Directory('tool/lab/assets').existsSync()
      ? 'tool/lab/assets'
      : 'example/assets';
  _fixtures.forEach((name, fixture) {
    final (clip, triangles) = fixture;
    test(name, () {
      final mesh = SpatialMesh(
        ByteData.sublistView(File('$assets/$name.glb').readAsBytesSync()),
        normalize: true,
      );
      expect(mesh.triangles, hasLength(triangles));
      expect(mesh.clips[clip], greaterThan(0));
      final scene = SpatialScene(animation: 'clip:$clip', pitch: 22);
      for (final orbit in [false, true]) {
        final samples = _measure(mesh, scene, orbit);
        final camera = orbit ? 'orbit' : 'fixed';
        final stats = samples.map(_stats).join(' ');
        // ignore: avoid_print
        print('$name/$camera ${_metrics.join(",")} (p50/p95 us): $stats');
        if (const bool.fromEnvironment('BENCH_RAW')) {
          final data = {
            'model': name,
            'camera': camera,
            'us': Map.fromIterables(_metrics, samples),
          };
          // ignore: avoid_print
          print('BENCH_RAW ${jsonEncode(data)}');
        }
      }
    }, timeout: const Timeout(Duration(minutes: 2)));
  });
}

List<List<int>> _measure(SpatialMesh mesh, SpatialScene scene, bool orbit) {
  final samples = [for (final _ in _metrics) <int>[]];
  final watch = Stopwatch();
  for (int i = -_warmup; i < _frames; i++) {
    final t = i / _frames;
    final yaw = orbit ? .5 * math.sin(t * 2 * math.pi) : 0.0;
    watch
      ..reset()
      ..start();
    final g = Projection(mesh, scene, _side, yaw, 0, t % 1);
    final projected = watch.elapsedMicroseconds;
    final recorder = PictureRecorder();
    SpatialPainter(
      g,
      scene,
      lightingEnabled: true,
      shadowEnabled: false,
      shadowMode: SpatialShadowMode.blob,
    ).paint(Canvas(recorder), const Size.square(_side));
    recorder.endRecording().dispose();
    final recorded = watch.elapsedMicroseconds;
    g.pick(const Offset(_side / 2, _side / 2), scene);
    final picked = watch.elapsedMicroseconds;
    if (i >= 0) {
      samples[0].add(projected);
      samples[1].add(recorded - projected);
      samples[2].add(recorded);
      samples[3].add(picked - recorded);
    }
  }
  return samples;
}

String _stats(List<int> samples) {
  // Nearest rank. Keep raw timings in frame order for paired analysis.
  final sorted = samples.toList()..sort();
  int rank(double p) => sorted[(p * sorted.length).ceil() - 1];
  return '${rank(.5)}/${rank(.95)}';
}
