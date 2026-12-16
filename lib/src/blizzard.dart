import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Wind-driven snow and fog painted behind and in front of [child].
///
/// Give this widget finite bounds. The two atmospheric layers ignore pointers
/// and do not drive the model clock. Transparent gaps keep passing taps through.
/// Set [snowfall] or [fog] to zero to disable either effect independently.
class SpatialBlizzard extends StatefulWidget {
  const SpatialBlizzard({
    super.key,
    required this.child,
    this.enabled = true,
    this.snowfall = .8,
    this.wind = .78,
    this.fog = .75,
    this.gusts = true,
    this.hazeColor = const Color(0xff61768c),
    this.maxFps = 30,
  }) : assert(snowfall >= 0 && snowfall <= 1),
       assert(wind >= -1 && wind <= 1),
       assert(fog >= 0 && fog <= 1),
       assert(maxFps > 0);

  /// Typically a SpatialModel or SpatialView over a transparent background.
  final Widget child;

  /// Disable both layers and stop their clock without unmounting the child.
  final bool enabled;

  /// Snow density and fog opacity, each in the range 0 to 1.
  final double snowfall, fog;

  /// Signed crosswind from -1 (left) to 1 (right).
  final double wind;

  /// Vary the crosswind over time, including occasional gusts at ground level.
  final bool gusts;

  /// Color of the distant haze. Foreground snow and mist stay pale.
  final Color hazeColor;

  /// Frame limit for weather only.
  final int maxFps;

  @override
  State<SpatialBlizzard> createState() => _BlizzardState();
}

class _BlizzardState extends State<SpatialBlizzard>
    with SingleTickerProviderStateMixin {
  // x integrates the wind so reversing direction never teleports a snow bank.
  final _phase = ValueNotifier(Offset.zero);
  late final _ticker = createTicker(_tick);
  int _last = 0, _slot = -1;
  ui.Image? _mist;

  void _tick(Duration elapsed) {
    final micros = elapsed.inMicroseconds;
    final slot = (micros + 500) * widget.maxFps ~/ 1000000;
    if (slot == _slot) return;
    _slot = slot;
    final dt = math.min((micros - _last) * .000001, 2 / widget.maxFps);
    _last = micros;
    final t = _phase.value;
    final breeze = widget.wind * _gust(t.dy, widget.gusts);
    _phase.value = Offset(t.dx + breeze * dt, t.dy + dt);
  }

  bool get _active => widget.enabled && (widget.snowfall > 0 || widget.fog > 0);

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(SpatialBlizzard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (_active && widget.fog > 0) {
      _mist ??= _makeMist();
    } else {
      _mist?.dispose();
      _mist = null;
    }
    final moving = _active && (widget.snowfall > 0 || widget.wind != 0);
    if (moving && !_ticker.isActive) {
      _last = 0;
      _slot = -1;
      _ticker.start();
    } else if (!moving && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _phase.dispose();
    _mist?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget layer(bool front) => Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _WeatherPainter(
              _phase,
              _mist,
              front,
              widget.snowfall,
              widget.fog,
              widget.wind,
              widget.gusts,
              widget.hazeColor,
            ),
          ),
        ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        if (_active) layer(false),
        RepaintBoundary(child: widget.child),
        if (_active) layer(true),
      ],
    );
  }
}

double _gust(double seconds, bool enabled) => enabled
    ? 1 + .37 * math.sin(seconds * 1.65) + .19 * math.sin(seconds * 3.84 + 1.8)
    : 1;

// Build a seamless bank of wind-blown mist once. Four scales of periodic
// value noise shape the opacity of a shared triangle mesh. During animation
// only the transforms and tint change, without a full-screen blur pass.
ui.Image _makeMist() {
  const cols = 96, rows = 40, stride = cols + 1;
  final coords = Float32List(stride * (rows + 1) * 2);
  final colors = Int32List(stride * (rows + 1));
  final triangles = Uint16List(cols * rows * 6);
  final rng = math.Random(71);
  final grid = List.generate(64 * 64, (_) => rng.nextDouble());
  double noise(double x, double y, int period) {
    final i = x.floor(), j = y.floor();
    double smooth(double v) => v * v * (3 - 2 * v);
    final u = smooth(x - i), v = smooth(y - j);
    double row(int k) {
      final start = (k & 63) * 64;
      return grid[start + i % period] * (1 - u) +
          grid[start + (i + 1) % period] * u;
    }

    return row(j) * (1 - v) + row(j + 1) * v;
  }

  int index = 0;
  for (int j = 0; j <= rows; j++) {
    for (int i = 0; i <= cols; i++) {
      final n = j * stride + i;
      final x = i / cols, y = j / rows;
      coords[2 * n] = x;
      coords[2 * n + 1] = y;
      final warped = y + .27 * (noise(x * 4, y * 3, 4) - .5);
      final f =
          .52 * noise(x * 4, warped * 5 + 7, 4) +
          .26 * noise(x * 8, warped * 9 + 13, 8) +
          .15 * noise(x * 16, warped * 17, 16) +
          .07 * noise(x * 32, warped * 30, 32);
      final opacity = ((f - .29) * 2.4).clamp(0.0, 1.0) * math.sin(math.pi * y);
      colors[n] = (opacity * 255).round() << 24 | 0xecf5ff;
      if (i == cols || j == rows) continue;
      triangles[index++] = n;
      triangles[index++] = n + 1;
      triangles[index++] = n + stride;
      triangles[index++] = n + stride;
      triangles[index++] = n + 1;
      triangles[index++] = n + stride + 1;
    }
  }
  final mesh = ui.Vertices.raw(
    ui.VertexMode.triangles,
    coords,
    colors: colors,
    indices: triangles,
  );
  const width = 512, height = 192;
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..scale(width.toDouble(), height.toDouble())
    ..drawVertices(mesh, BlendMode.src, Paint());
  final picture = recorder.endRecording();
  mesh.dispose();
  try {
    return picture.toImageSync(width, height);
  } finally {
    picture.dispose();
  }
}

class _WeatherPainter extends CustomPainter {
  _WeatherPainter(
    this.phase,
    this.mist,
    this.front,
    this.snowfall,
    this.fog,
    this.wind,
    this.gusts,
    this.haze,
  ) : super(repaint: phase);

  final ValueNotifier<Offset> phase;
  final ui.Image? mist;
  final bool front, gusts;
  final double snowfall, fog, wind;
  final Color haze;

  static final _random = math.Random(93);
  static final _seeds = List.generate(
    800,
    (i) => (
      x: _random.nextDouble(),
      y: _random.nextDouble(),
      speed: .74 + .52 * _random.nextDouble(),
      angle: _random.nextDouble() * 6.28,
    ),
  );
  // Reuse one scratch buffer for each batch of streaks at a similar depth.
  late final _points = Float32List(160 * 4);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = phase.value;
    final breeze = wind * _gust(t.dy, gusts);
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    if (mist != null) {
      final tile = mist!;
      final source = Rect.fromLTWH(
        0,
        0,
        tile.width.toDouble(),
        tile.height.toDouble(),
      );
      final paint = Paint();
      if (!front) {
        paint.shader = ui.Gradient.linear(
          Offset.zero,
          rect.bottomLeft,
          [
            haze.withAlpha(0),
            haze.withAlpha((135 * fog).round()),
            haze.withAlpha((228 * fog).round()),
            haze.withAlpha((160 * fog).round()),
            haze.withAlpha(0),
          ],
          const [0, .19, .44, .76, 1],
        );
        canvas.drawRect(rect, paint);
        paint.shader = null;
      }
      void bank(
        double top,
        double height,
        double width,
        double offset,
        double alpha,
      ) {
        final w = width * size.width;
        final x = ((offset % 1) - 1) * w;
        paint.color = const Color(
          0xffffffff,
        ).withAlpha((255 * fog * alpha).round());
        for (int i = 0; i < 2; i++) {
          final dest = Rect.fromLTWH(
            x + i * w,
            top * size.height,
            w,
            height * size.height,
          );
          canvas.drawImageRect(tile, source, dest, paint);
        }
      }

      if (front) {
        bank(.17, .69, 1.6, t.dx * .17 + .58, .34 + .1 * breeze.abs());
        bank(.54, .46, 1.2, t.dx * .32, .66 + .19 * breeze.abs());
        bank(.72, .28, 1.45, t.dx * .51 + .4, .34 * breeze.abs());
      } else {
        bank(.02, .88, 1.35, t.dx * .055, .61);
        bank(.32, .56, 1.12, t.dx * .115 + .26, .57);
      }
    }
    if (snowfall > 0) _snow(canvas, size, t, breeze);
    canvas.restore();
  }

  void _snow(Canvas canvas, Size size, Offset t, double breeze) {
    final paint = Paint()..strokeCap = StrokeCap.round;
    final scale = size.shortestSide / 390;
    for (int layer = front ? 3 : 0; layer < (front ? 5 : 3); layer++) {
      final depth = const [.26, .42, .61, .88, 1.45][layer];
      final count = (snowfall * const [160, 160, 160, 112, 44][layer]).round();
      final width = const [.8, 1.1, 1.45, 1.85, 2.8][layer] * scale;
      paint
        ..strokeWidth = width
        ..color = Color.fromARGB(
          const [125, 155, 190, 204, 142][layer],
          255,
          255,
          255,
        );
      for (int i = 0; i < count; i++) {
        final p = _seeds[layer * 160 + i];
        final speed = p.speed * depth;
        final a = t.dy * (1.4 + p.speed) + p.angle;
        final x = (p.x + t.dx * speed * .98 + .022 * math.sin(a)) % 1;
        final y =
            (p.y +
                t.dy * speed * .18 +
                .028 * math.sin(a * .84) +
                .025 * math.sin(x * 6.28 + t.dy + p.angle)) %
            1;
        final fade = math.min(1.0, math.min(y, 1 - y) * 10);
        final dx = (breeze * speed * .98 + .05 * math.cos(a)) * size.width;
        final dy =
            (speed * .18 +
                .05 * math.cos(a * .84) +
                .025 *
                    math.cos(x * 6.28 + t.dy + p.angle) *
                    (1 + 6.28 * dx / size.width)) *
            size.height;
        final exposure =
            fade * (.008 + .014 * depth) * (.78 + .32 * math.sin(p.angle));
        final n = 4 * i;
        _points[n] = x * size.width;
        _points[n + 1] = y * size.height;
        _points[n + 2] = _points[n] - dx * exposure;
        _points[n + 3] = _points[n + 1] - dy * exposure;
      }
      canvas.drawRawPoints(
        ui.PointMode.lines,
        Float32List.sublistView(_points, 0, count * 4),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WeatherPainter old) =>
      old.phase != phase ||
      old.mist != mist ||
      old.front != front ||
      old.fog != fog ||
      old.snowfall != snowfall ||
      old.wind != wind ||
      old.gusts != gusts ||
      old.haze != haze;
}
