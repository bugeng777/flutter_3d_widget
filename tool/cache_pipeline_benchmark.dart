// flutter test --no-pub -r expanded tool/cache_pipeline_benchmark.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_3d_widget/src/projection.dart';
import 'package:flutter_test/flutter_test.dart';

const _side = 390;
const _cycle = 48;
const _orders = [
  [0, 1, 2],
  [1, 2, 0],
  [2, 0, 1],
  [2, 1, 0],
  [1, 0, 2],
  [0, 2, 1],
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (name, clip, count) in [
    ('alpine', 'Summit', 10400),
    ('marbles', 'Pinwheel', 7394),
    ('squirrel', 'Acorn', 17212),
  ]) {
    test(name, () async {
      final mesh = SpatialMesh(
        ByteData.sublistView(
          File('tool/lab/assets/$name.glb').readAsBytesSync(),
        ),
        normalize: true,
      );
      expect(mesh.triangles, hasLength(count));
      expect(mesh.clips[clip], greaterThan(0));
      final scene = SpatialScene(animation: 'clip:$clip', pitch: 22);
      for (final orbit in [false, true]) {
        await _compare(name, mesh, scene, orbit);
      }
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}

class _Run {
  _Run(this.name, {this.light, this.order});
  final String name;
  final FaceLightingCache? light;
  final FaceOrderCache? order;
  final times = <int>[];
  int litFaces = 0, orderedFaces = 0;
  late Projection geometry;
  late ui.Picture picture;

  void record(SpatialMesh mesh, SpatialScene scene, double yaw, double t) {
    geometry = Projection(
      mesh,
      scene,
      _side.toDouble(),
      yaw,
      0,
      t,
      orderCache: order,
    );
    final recorder = ui.PictureRecorder();
    SpatialPainter(
      geometry,
      scene,
      lightingEnabled: true,
      lightingCache: light,
      shadowEnabled: false,
      shadowMode: SpatialShadowMode.blob,
    ).paint(ui.Canvas(recorder), ui.Size.square(_side.toDouble()));
    picture = recorder.endRecording();
  }

  Future<Uint8List> pixels() async {
    final image = await picture.toImage(_side, _side);
    try {
      return Uint8List.sublistView((await image.toByteData())!);
    } finally {
      image.dispose();
    }
  }
}

Future<void> _compare(
  String name,
  SpatialMesh mesh,
  SpatialScene scene,
  bool orbit,
) async {
  final runs = [
    _Run('full'),
    _Run('light', light: FaceLightingCache()),
    _Run('both', light: FaceLightingCache(), order: FaceOrderCache()),
  ];
  final camera = orbit ? 'orbit' : 'fixed';
  final watch = Stopwatch();
  // Each pose runs twice in every permutation, with independent cache state.
  final frames = 2 * _orders.length * _cycle;
  for (int i = -2 * _cycle; i < frames; i++) {
    final pose = i % _cycle;
    final t = pose / _cycle;
    final yaw = orbit ? .5 * math.sin(t * 2 * math.pi) : 0.0;
    for (final index in _orders[(pose + i ~/ _cycle) % _orders.length]) {
      final run = runs[index];
      watch
        ..reset()
        ..start();
      run.record(mesh, scene, yaw, t);
      watch.stop();
      if (i >= 0) {
        run.times.add(watch.elapsedMicroseconds);
        run.litFaces += run.light?.reused ?? 0;
        run.orderedFaces += run.order?.reused ?? 0;
      }
    }
    try {
      final reference = runs.first.geometry;
      for (final run in runs.skip(1)) {
        if (!listEquals(run.geometry.faces, reference.faces) ||
            !listEquals(run.geometry.positions, reference.positions)) {
          fail('$name/$camera ${run.name} geometry differs at $i');
        }
      }
      // Read back six warmed poses, then warm up for another full cycle.
      if (i < -_cycle && pose % 8 == 4) {
        await _checkOutput(runs, scene, '$name/$camera pose $pose');
      }
    } finally {
      for (final run in runs) {
        run.picture.dispose();
      }
    }
  }
  final shouldReuse = !orbit && name != 'squirrel';
  expect(runs[1].litFaces > 0, shouldReuse);
  expect(runs[2].litFaces, runs[1].litFaces);
  expect(runs[2].orderedFaces > 0, shouldReuse);
  for (final run in runs) {
    final sorted = run.times.toList()..sort();
    int rank(double p) => sorted[(p * frames).ceil() - 1];
    // ignore: avoid_print
    print(
      '$name/$camera ${run.name} total P50/P95 us: ${rank(.5)}/${rank(.95)}',
    );
  }
  if (const bool.fromEnvironment('BENCH_RAW')) {
    final data = {
      'model': name,
      'camera': camera,
      'us': {for (final run in runs) run.name: run.times},
    };
    // ignore: avoid_print
    print('BENCH_RAW ${jsonEncode(data)}');
  }
}

Future<void> _checkOutput(
  List<_Run> runs,
  SpatialScene scene,
  String label,
) async {
  final pixels = await runs.first.pixels();
  expect(pixels.any((byte) => byte != 0), isTrue, reason: label);
  for (final run in runs.skip(1)) {
    if (!listEquals(pixels, await run.pixels())) {
      fail('$label ${run.name} pixels differ');
    }
  }
  int hits = 0, misses = 0;
  for (double y = 5; y < _side; y += 10) {
    for (double x = 5; x < _side; x += 10) {
      final point = ui.Offset(x, y);
      final hit = runs.first.geometry.pick(point, scene);
      if (hit == null) {
        misses++;
      } else {
        hits++;
      }
      for (final run in runs.skip(1)) {
        if (run.geometry.pick(point, scene) != hit) {
          fail('$label ${run.name} pick differs at $point');
        }
      }
    }
  }
  expect(hits, greaterThan(0));
  expect(misses, greaterThan(0));
}
