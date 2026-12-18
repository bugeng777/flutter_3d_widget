import 'dart:ui' show FramePhase, FrameTiming;

/// A fixed-length playback sample. Flutter delivers timings in delayed batches,
/// so only the engine's vsync timestamps decide which frames belong to it.
class FrameWindow {
  static const warmupUs = 5000000;
  static const durationUs = 30000000;
  int? _first, _last;
  final _frames = <List<int>>[];
  bool _complete = false;
  bool get complete => _complete;

  void add(List<FrameTiming> batch) {
    for (final frame in batch) {
      if (_complete) return;
      final vsync = frame.timestampInMicroseconds(FramePhase.vsyncStart);
      if (_last != null && vsync <= _last!) {
        throw StateError('Non-increasing vsync timestamp');
      }
      _last = vsync;
      _first ??= vsync;
      final t = vsync - _first! - warmupUs;
      if (t < 0) continue;
      if (t >= durationUs) {
        _complete = true;
        return;
      }
      _frames.add([
        t,
        frame.buildDuration.inMicroseconds,
        frame.rasterDuration.inMicroseconds,
      ]);
    }
  }

  Map<String, Object> report(double hz) {
    if (!complete || _frames.isEmpty) {
      throw StateError('No complete playback window');
    }
    if (!hz.isFinite || hz <= 0) throw ArgumentError.value(hz, 'hz');
    final budget = 1000000 / hz;
    final over = _frames.where((f) => f[1] > budget || f[2] > budget).length;
    List<int> quantiles(int index) {
      final values = _frames.map((f) => f[index]).toList()..sort();
      return [
        for (final p in [.50, .95]) values[(values.length * p).ceil() - 1],
      ];
    }

    return {
      'warmupUs': warmupUs,
      'durationUs': durationUs,
      'hz': hz,
      'frames': _frames.length,
      'uiP50P95Us': quantiles(1),
      'rasterP50P95Us': quantiles(2),
      'overBudgetFrames': over,
      'overBudgetFraction': over / _frames.length,
      'vsyncUiRasterUs': _frames,
    };
  }
}
