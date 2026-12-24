// flutter test --no-pub -r expanded tool/cache_pipeline_benchmark.dart
// Add --dart-define=BENCH_TRANSITIONS=true for fixed/drag/stop cycles.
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
      if (const bool.fromEnvironment('BENCH_TRANSITIONS')) {
        await _transitions(name, mesh, scene);
        return;
      }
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

  int measure(
    Stopwatch watch,
    SpatialMesh mesh,
    SpatialScene scene,
    double yaw,
    double t,
  ) {
    watch
      ..reset()
      ..start();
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
    watch.stop();
    return watch.elapsedMicroseconds;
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
      final elapsed = run.measure(watch, mesh, scene, yaw, t);
      if (i >= 0) {
        run.times.add(elapsed);
        run.litFaces += run.light?.reused ?? 0;
        run.orderedFaces += run.order?.reused ?? 0;
      }
    }
    try {
      _checkGeometry(runs, '$name/$camera frame $i');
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

void _checkGeometry(List<_Run> runs, String label) {
  final reference = runs.first.geometry;
  for (final run in runs.skip(1)) {
    if (!listEquals(run.geometry.faces, reference.faces) ||
        !listEquals(run.geometry.positions, reference.positions)) {
      fail('$label ${run.name} geometry differs');
    }
  }
}

// The last moving frame is already at the target angle. Repeat that angle
// to record a reference, then check reuse on the second stationary frame.
enum _Stage { steady, start, drag, rebuild, resume }

_Stage _stage(int pose) => switch (pose) {
  12 => _Stage.start,
  > 12 && < 28 => _Stage.drag,
  28 => _Stage.rebuild,
  29 => _Stage.resume,
  _ => _Stage.steady,
};

Future<void> _transitions(
  String name,
  SpatialMesh mesh,
  SpatialScene scene,
) async {
  const cycles = 96;
  const warmup = 4;
  final full = _Run('full');
  final cache = FaceLightingCache();
  final light = _Run('light', light: cache);
  final runs = [full, light];
  final reverse = [light, full];
  final watch = Stopwatch();
  final reused = <int>[];
  // Reverse the drag each cycle, keeping the camera still across the seam.
  // Alternate the first path independently of both direction and pose.
  for (int cycle = -warmup; cycle < cycles; cycle++) {
    for (int pose = 0; pose < _cycle; pose++) {
      final stage = _stage(pose);
      final yaw =
          ((pose - 11).clamp(0, 16) / 32 - .25) * (cycle.isEven ? 1 : -1);
      final order = (pose + (cycle / 2).floor()).isEven ? runs : reverse;
      for (final run in order) {
        final elapsed = run.measure(watch, mesh, scene, yaw, pose / _cycle);
        if (cycle >= 0) run.times.add(elapsed);
      }
      try {
        final label = '$name/transition cycle $cycle pose $pose';
        _checkGeometry(runs, label);
        final count = cache.reused;
        final ready = cycle != -warmup || pose >= 2;
        final expected =
            ready &&
            name != 'squirrel' &&
            (stage == _Stage.steady || stage == _Stage.resume);
        if ((count > 0) != expected) {
          fail('$label expected reuse=$expected, got $count faces');
        }
        if (cycle >= 0) reused.add(count);
        // Exercise both directions, then warm two more cycles without readback.
        if (cycle < -2 && const {11, 12, 19, 27, 28, 29, 30}.contains(pose)) {
          await _checkOutput(runs, scene, label);
        }
      } finally {
        for (final run in runs) {
          run.picture.dispose();
        }
      }
    }
  }
  expect(reused, hasLength(_cycle * cycles));
  for (final stage in _Stage.values) {
    for (final run in runs) {
      final sorted = [
        for (int i = 0; i < run.times.length; i++)
          if (_stage(i % _cycle) == stage) run.times[i],
      ]..sort();
      int rank(double p) => sorted[(p * sorted.length).ceil() - 1];
      // ignore: avoid_print
      print(
        '$name/${stage.name} ${run.name} n=${sorted.length} P50/P95 us: ${rank(.5)}/${rank(.95)}',
      );
    }
  }
  if (const bool.fromEnvironment('BENCH_RAW')) {
    final data = {
      'model': name,
      'camera': 'transition',
      'stages': [for (int i = 0; i < _cycle; i++) _stage(i).name],
      'us': {for (final run in runs) run.name: run.times},
      'reused': reused,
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
