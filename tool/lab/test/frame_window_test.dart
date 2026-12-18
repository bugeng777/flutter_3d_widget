import 'dart:ui' show FrameTiming;

import 'package:flutter_test/flutter_test.dart';

import '../integration_test/frame_window.dart';

FrameTiming frame(int vsync, {int ui = 1000, int raster = 1000}) {
  return FrameTiming(
    vsyncStart: vsync,
    buildStart: vsync + 350,
    buildFinish: vsync + 350 + ui,
    rasterStart: vsync + 400 + ui,
    rasterFinish: vsync + 400 + ui + raster,
    rasterFinishWallTime: vsync + 400 + ui + raster + 100000000,
  );
}

void main() {
  const origin = 730000000;
  const start = origin + FrameWindow.warmupUs;
  const end = start + FrameWindow.durationUs;

  test('delayed batches preserve the half-open sample and original order', () {
    final frames = [
      frame(origin),
      frame(start - 1),
      frame(start, ui: 10000, raster: 10000),
      frame(start + 10000, ui: 10001, raster: 11000),
      frame(end - 1, ui: 300, raster: 10001),
      frame(end, ui: 50000),
      frame(end + 1),
    ];
    final split = FrameWindow()
      ..add(frames.sublist(0, 3))
      ..add(frames.sublist(3));
    final report = split.report(100);
    expect(report, (FrameWindow()..add(frames)).report(100));
    expect(report['vsyncUiRasterUs'], [
      [0, 10000, 10000],
      [10000, 10001, 11000],
      [FrameWindow.durationUs - 1, 300, 10001],
    ]);
    expect(report['uiP50P95Us'], [10000, 10001]);
    expect(report['rasterP50P95Us'], [10001, 11000]);
    expect(report['overBudgetFrames'], 2);
    expect(report['overBudgetFraction'], closeTo(2 / 3, .000001));
    expect(split.report(60)['overBudgetFrames'], 0);
    expect(split.report(120)['overBudgetFrames'], 3);
  });

  test('nearest rank P95 ignores the single worst of 20 frames', () {
    final window = FrameWindow()
      ..add([
        frame(origin),
        for (var i = 0; i < 20; i++)
          frame(start + i * 16000, ui: 20 - i, raster: i + 1),
        frame(end),
      ]);
    expect(window.report(90)['uiP50P95Us'], [10, 19]);
    expect(window.report(90)['rasterP50P95Us'], [10, 19]);
    for (final hz in [0.0, -1.0, double.nan, double.infinity]) {
      expect(() => window.report(hz), throwsArgumentError);
    }
  });

  test('reject incomplete, empty or duplicate samples', () {
    final partial = FrameWindow()..add([frame(origin), frame(start)]);
    expect(partial.complete, isFalse);
    expect(() => partial.report(60), throwsStateError);
    expect(() => partial.add([frame(start)]), throwsStateError);
    final empty = FrameWindow()..add([frame(origin), frame(end)]);
    expect(() => empty.report(60), throwsStateError);
  });
}
