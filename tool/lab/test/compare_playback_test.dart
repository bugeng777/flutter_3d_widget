import 'dart:convert';
import 'dart:ui' show FrameTiming;

import 'package:flutter_test/flutter_test.dart';

import '../integration_test/frame_window.dart';
import '../tool/compare_playback.dart';

Map<String, dynamic> recording(int id, int ui, int raster) {
  FrameTiming frame(int t) => FrameTiming(
    vsyncStart: t,
    buildStart: t,
    buildFinish: t + ui,
    rasterStart: t + ui,
    rasterFinish: t + ui + raster,
    rasterFinishWallTime: t + ui + raster,
  );
  final sample = FrameWindow()
    ..add([
      frame(0),
      for (int i = 0; i < 1000; i++)
        frame(FrameWindow.warmupUs + i * 30000 + id),
      frame(FrameWindow.warmupUs + FrameWindow.durationUs),
    ]);
  // Round trip through the probe's JSON format, including per-frame samples.
  return jsonDecode(
        jsonEncode({
          'revision': id < 3 ? 'abcdef0' : '123abcd',
          'os': 'android',
          'model': 'alpine',
          'clip': 'Summit',
          'side': 320.0,
          'pixelRatio': 3.5,
          'elapsedMsRssBytes': [
            [1000, 100 + id],
            [2000, 200 + id],
          ],
          ...sample.report(100),
        }),
      )
      as Map<String, dynamic>;
}

void main() {
  late List<Map<String, dynamic>> reports;
  setUp(() {
    reports = [
      recording(0, 17000, 2000),
      recording(1, 10000, 14000),
      recording(2, 8000, 6000),
      recording(3, 8000, 7000),
      recording(4, 8500, 9000),
      recording(5, 7000, 15000),
    ];
  });

  test('compares medians per thread before choosing the slower thread', () {
    final result = comparePlayback(reports);
    expect(result['baseline'], {
      'revision': 'abcdef0',
      'uiP95Us': 10000,
      'rasterP95Us': 6000,
      'slowerP95Us': 10000,
      'overBudgetFraction': 1.0,
      'sampledPeakRssBytes': 201,
    });
    expect(result['candidate'], {
      'revision': '123abcd',
      'uiP95Us': 8000,
      'rasterP95Us': 9000,
      'slowerP95Us': 9000,
      'overBudgetFraction': 0.0,
      'sampledPeakRssBytes': 204,
    });
    expect(result['improvementPercent'], 10);
    expect(
      comparePlayback(reports.reversed.toList())['improvementPercent'],
      lessThan(0),
    );
  });

  test('rejects duplicate or missing recordings and ambiguous revisions', () {
    expect(() => comparePlayback(reports.sublist(1)), throwsFormatException);
    expect(
      () => comparePlayback([...reports.take(5), reports[4]]),
      throwsFormatException,
    );
    reports[5]['revision'] = 'abcdef0';
    expect(() => comparePlayback(reports), throwsFormatException);
    for (final r in reports.skip(3)) {
      r['revision'] = 'abcdef01234';
    }
    expect(() => comparePlayback(reports), throwsFormatException);
  });

  test('rejects mismatched conditions and inconsistent summaries', () {
    for (final entry in <String, Object>{
      'model': 'marbles',
      'clip': 'Ride',
      'os': 'ios',
      'side': 390,
      'pixelRatio': 2,
      'durationUs': 10000000,
      'warmupUs': 0,
      'hz': 120,
      'frames': 1,
      'uiP50P95Us': [7000, 1],
      'rasterP50P95Us': [15000, 1],
      'overBudgetFrames': 0,
      'overBudgetFraction': .3,
      'elapsedMsRssBytes': [],
    }.entries) {
      final altered = {...reports.last, entry.key: entry.value};
      expect(
        () => comparePlayback([...reports.take(5), altered]),
        throwsFormatException,
        reason: entry.key,
      );
    }
  });

  test('rejects bad raw data even with unchanged aggregate counts', () {
    final rows = reports.last['vsyncUiRasterUs'] as List;
    rows[1] = rows.first;
    expect(() => comparePlayback(reports), throwsFormatException);
  });
}
