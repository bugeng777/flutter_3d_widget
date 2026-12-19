// Run from tool/lab with three baseline JSON paths, then three candidate paths.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

Never _invalid(String reason) => throw FormatException(reason);

typedef _Run = ({int ui, int raster, double over, int peakRss});

// Recompute from the raw samples so truncated or stale summaries cannot pass.
_Run _readRun(Map<String, dynamic> data, double hz, Set<String> seen) {
  final rows = data['vsyncUiRasterUs'];
  final memory = data['elapsedMsRssBytes'];
  if (rows is! List || rows.isEmpty || rows.length != data['frames']) {
    _invalid('Missing or incomplete frame data');
  }
  if (!seen.add(jsonEncode(rows))) _invalid('Repeated frame recording');
  final ui = <int>[], raster = <int>[];
  var last = -1, over = 0;
  final budget = 1000000 / hz;
  for (final row in rows) {
    if (row case [
      int t,
      int build,
      int paint,
    ] when t > last && t < 30000000 && build >= 0 && paint >= 0) {
      last = t;
      ui.add(build);
      raster.add(paint);
      if (build > budget || paint > budget) over++;
    } else {
      _invalid('Invalid frame or vsync order');
    }
  }

  int p95(List<int> values, String key) {
    values.sort();
    final p50 = values[(values.length * .5).ceil() - 1];
    final high = values[(values.length * .95).ceil() - 1];
    if (data[key] case [int a, int b] when a == p50 && b == high) return b;
    _invalid('Inconsistent $key');
  }

  final fraction = over / rows.length;
  if (over != data['overBudgetFrames'] ||
      fraction != data['overBudgetFraction']) {
    _invalid('Inconsistent over-budget count or fraction');
  }
  if (memory is! List || memory.isEmpty) _invalid('Missing RSS samples');
  var peak = 0;
  last = -1;
  for (final row in memory) {
    if (row case [int t, int bytes] when t > last && bytes > 0) {
      last = t;
      peak = math.max(peak, bytes);
    } else {
      _invalid('Invalid RSS sample');
    }
  }
  return (
    ui: p95(ui, 'uiP50P95Us'),
    raster: p95(raster, 'rasterP50P95Us'),
    over: fraction,
    peakRss: peak,
  );
}

Map<String, Object> comparePlayback(List<Map<String, dynamic>> reports) {
  if (reports.length != 6) _invalid('Expected three runs per revision');
  final first = reports.first;
  final ratio = first['pixelRatio'];
  if (!const {'android', 'ios'}.contains(first['os']) ||
      first['model'] is! String ||
      first['model'] == '' ||
      first['clip'] is! String ||
      first['clip'] == '' ||
      ratio is! num ||
      !ratio.isFinite ||
      ratio <= 0 ||
      first['side'] != 320 ||
      first['warmupUs'] != 5000000 ||
      first['durationUs'] != 30000000) {
    _invalid('Expected A1 fixed-camera playback metadata');
  }
  final seen = <String>{};
  final rates = <double>[];
  final runs = <_Run>[];
  for (final data in reports) {
    for (final key in [
      'os',
      'model',
      'clip',
      'side',
      'pixelRatio',
      'warmupUs',
      'durationUs',
    ]) {
      if (data[key] != first[key]) _invalid('Mismatched $key');
    }
    final hz = data['hz'];
    if (hz is! num || !hz.isFinite || hz <= 0) _invalid('Invalid display rate');
    rates.add(hz.toDouble());
    runs.add(_readRun(data, hz.toDouble(), seen));
  }
  if (rates.reduce(math.max) - rates.reduce(math.min) > .1) {
    _invalid('Mismatched display rates');
  }

  Map<String, Object> summarize(int offset) {
    final revision = reports[offset]['revision'];
    if (revision is! String ||
        !RegExp(r'^[a-f0-9]{7,40}$').hasMatch(revision) ||
        reports.skip(offset).take(3).any((r) => r['revision'] != revision)) {
      _invalid('Expected one revision per group of three');
    }
    num median(num Function(_Run) read) =>
        (runs.skip(offset).take(3).map(read).toList()..sort())[1];
    final ui = median((r) => r.ui), raster = median((r) => r.raster);
    return {
      'revision': revision,
      'uiP95Us': ui,
      'rasterP95Us': raster,
      'slowerP95Us': math.max(ui, raster),
      'overBudgetFraction': median((r) => r.over),
      'sampledPeakRssBytes': median((r) => r.peakRss),
    };
  }

  final baseline = summarize(0), candidate = summarize(3);
  final a = baseline['revision'] as String, b = candidate['revision'] as String;
  if (a.startsWith(b) || b.startsWith(a)) {
    _invalid('Ambiguous or same revision');
  }
  final before = baseline['slowerP95Us'] as num;
  final after = candidate['slowerP95Us'] as num;
  if (before == 0) _invalid('Zero baseline P95');
  return {
    for (final key in ['os', 'model', 'clip', 'side', 'pixelRatio'])
      key: first[key],
    'ratesHz': rates,
    'baseline': baseline,
    'candidate': candidate,
    'improvementPercent': (before - after) * 100 / before,
  };
}

void main(List<String> args) {
  if (args.length != 6) {
    stderr.writeln(
      'Usage: dart tool/compare_playback.dart BASE1 BASE2 BASE3 NEW1 NEW2 NEW3',
    );
    exitCode = 64;
    return;
  }
  try {
    final reports = <Map<String, dynamic>>[];
    for (final file in args) {
      final report = jsonDecode(File(file).readAsStringSync());
      if (report is! Map<String, dynamic>) {
        _invalid('Expected JSON object in $file');
      }
      reports.add(report);
    }
    stdout.writeln(
      const JsonEncoder.withIndent('  ').convert(comparePlayback(reports)),
    );
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exitCode = 65;
  } on FileSystemException catch (e) {
    stderr.writeln(e);
    exitCode = 66;
  }
}
