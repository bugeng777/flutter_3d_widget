import 'dart:async';
import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'frame_window.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets('A1 fixed-camera playback', (tester) async {
    const revision = String.fromEnvironment('A1_REV');
    const model = String.fromEnvironment(
      'A1_MODEL',
      defaultValue: 'pelican_high',
    );
    const fixtures = {
      'alpine': ('Summit', 10400),
      'marbles': ('Pinwheel', 7394),
      'pelican_high': ('Ride', 177860),
    };
    expect(kProfileMode, isTrue, reason: 'Run flutter drive --profile');
    expect(revision, matches(RegExp(r'^[a-f0-9]{7,40}$')));
    expect(fixtures, contains(model));
    final (clip, count) = fixtures[model]!;
    final mesh = await SpatialMesh.loadAsset('assets/$model.glb');
    expect(mesh.triangles, hasLength(count));
    expect(mesh.clips[clip], greaterThan(0));
    final key = GlobalKey<SpatialViewState>();
    await tester.pumpWidget(
      Center(
        child: SizedBox.square(
          dimension: 320,
          child: SpatialView(
            key: key,
            mesh: mesh,
            scene: SpatialScene(animation: 'clip:$clip', pitch: 22),
            shadowEnabled: false,
          ),
        ),
      ),
    );
    final view = View.of(key.currentContext!);
    expect(key.currentState!.side, 320);
    final sample = FrameWindow();
    final done = Completer<void>();
    final memory = <List<int>>[];
    final watch = Stopwatch()..start();
    final hz = view.display.refreshRate;
    final lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed && !done.isCompleted) {
          done.completeError(StateError('Interrupted by $state'));
        }
      },
    );

    void record(List<FrameTiming> timings) {
      if (done.isCompleted) return;
      try {
        if ((view.display.refreshRate - hz).abs() > .1) {
          throw StateError('Display rate changed during playback');
        }
        sample.add(timings);
        if (sample.complete) done.complete();
      } catch (error, stack) {
        done.completeError(error, stack);
      }
    }

    binding.addTimingsCallback(record);
    final timer = Timer.periodic(const Duration(seconds: 1), (_) {
      memory.add([watch.elapsedMilliseconds, ProcessInfo.currentRss]);
    });
    try {
      await done.future.timeout(const Duration(seconds: 50));
    } finally {
      timer.cancel();
      binding.removeTimingsCallback(record);
      lifecycle.dispose();
    }
    expect(memory, isNotEmpty);
    binding.reportData = {
      'revision': revision,
      'os': Platform.operatingSystem,
      'model': model,
      'clip': clip,
      'side': key.currentState!.side,
      'pixelRatio': view.devicePixelRatio,
      'elapsedMsRssBytes': memory,
      ...sample.report(hz),
    };
  });
}
