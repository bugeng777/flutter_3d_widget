import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Snow on the shop's forecourt. A swipe clears only the snow, revealing
/// the actual road, lamps and mirrored model underneath.
class SnowPavement extends StatefulWidget {
  const SnowPavement({super.key, required this.center, required this.span})
    : assert(span > 0);

  /// Horizontal origin and projected width of the storefront, in pixels.
  final double center, span;

  @override
  State<SnowPavement> createState() => _SnowPavementState();
}

const _settle = 9.0;
const _refill = 8.0;

class _Track {
  _Track(this.last, this.time) {
    path.moveTo(last.dx, last.dy);
    // A tap alone also leaves an impression.
    path.relativeLineTo(.1, 0);
  }

  final path = Path(), powder = Path();
  Offset last;
  double time;
  int samples = 0;

  void extend(Offset point, double now, math.Random random) {
    final delta = point - last;
    path.lineTo(point.dx, point.dy);
    // Leave a loose ridge of displaced snow on either side of the finger.
    final steps = (delta.distance / 6).ceil().clamp(1, 12);
    final normal = Offset.fromDirection(delta.direction + math.pi / 2);
    for (int i = 1; i <= steps; i++) {
      final side = random.nextBool() ? 1 : -1;
      final spread = 19 + random.nextDouble() * 16;
      final center = last + delta * (i / steps) + normal * (side * spread);
      powder.addOval(
        Rect.fromCircle(center: center, radius: 1 + random.nextDouble() * 4),
      );
    }
    last = point;
    time = now;
    samples++;
  }
}

class _SnowPavementState extends State<SnowPavement>
    with SingleTickerProviderStateMixin {
  final _seconds = ValueNotifier(0.0);
  final _random = math.Random(107);
  final _tracks = <_Track>[];
  final _active = <int, _Track>{};
  late final _texture = _snowTexture();
  late final _ticker = createTicker(_tick);
  double _start = 0;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    final now = _start + elapsed.inMicroseconds / 1e6;
    if (now - _seconds.value < 1 / 30 - .001) return;
    _tracks.removeWhere((t) => now - t.time >= _refill);
    _seconds.value = now;
    // Static snow needs no frames until the next touch.
    if (now >= _settle && _tracks.isEmpty) _ticker.stop();
  }

  void _wipe(PointerEvent event) {
    // Store marks in shop coordinates so camera moves carry the marks along.
    final point =
        (event.localPosition - Offset(widget.center, 0)) * (1000 / widget.span);
    var track = _active[event.pointer];
    if (track != null && (point - track.last).distanceSquared < 9) return;
    if (track == null || track.samples >= 128 || !_tracks.contains(track)) {
      track = _Track(track?.last ?? point, _seconds.value);
      _active[event.pointer] = track;
      if (_tracks.length == 24) _tracks.removeAt(0);
      _tracks.add(track);
    }
    track.extend(point, _seconds.value, _random);
    if (!_ticker.isActive) {
      _start = _seconds.value;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _seconds.dispose();
    _texture.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: _wipe,
    onPointerMove: _wipe,
    onPointerUp: (e) => _active.remove(e.pointer),
    onPointerCancel: (e) => _active.remove(e.pointer),
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _SnowCover(
          widget.center,
          widget.span,
          _texture,
          _tracks,
          _seconds,
        ),
      ),
    ),
  );
}

// Bake a tile of patchy, wind-swept snow once. Shorter, thinner patches
// near the curb leave the illuminated windows visible in the wet pavement.
ui.Image _snowTexture() {
  const w = 1000, h = 740;
  final recorder = ui.PictureRecorder();
  final c = Canvas(recorder);
  final random = math.Random(72);
  final paint = Paint();
  const area = Rect.fromLTWH(0, 0, 1000, 740);
  c.drawRect(
    area,
    paint
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0x007f91ba),
          Color(0x4a9eb1df),
          Color(0xc4bed1f1),
          Color(0xdd819ccf),
        ],
        stops: [0, .16, .51, 1],
      ).createShader(area),
  );
  paint.shader = null;
  for (int i = 0; i < 3600; i++) {
    final x = random.nextDouble() * w, y = random.nextDouble() * h;
    final depth = (y / 330).clamp(0.0, 1.0);
    final width = (12 + 95 * random.nextDouble()) * (.35 + depth);
    final rect = Rect.fromCenter(
      center: Offset(x, y),
      width: width,
      height: width * (.035 + random.nextDouble() * .115),
    );
    final shade = i.isEven ? const Color(0xffebf5ff) : const Color(0xff7188b9);
    paint.color = shade.withAlpha((depth * (8 + random.nextInt(38))).round());
    c.drawOval(rect, paint);
    if (rect.left < 0) c.drawOval(rect.shift(const Offset(1000, 0)), paint);
    if (rect.right > w) c.drawOval(rect.shift(const Offset(-1000, 0)), paint);
  }
  final crystals = Float32List(9000);
  for (int i = 0; i < crystals.length; i += 2) {
    crystals[i] = random.nextDouble() * w;
    crystals[i + 1] = random.nextDouble() * h;
  }
  c.drawRawPoints(
    ui.PointMode.points,
    crystals,
    paint
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.3
      ..color = const Color(0x98f5fbff),
  );
  final picture = recorder.endRecording();
  try {
    return picture.toImageSync(w, h);
  } finally {
    picture.dispose();
  }
}

class _SnowCover extends CustomPainter {
  _SnowCover(this.x, this.span, this.texture, this.tracks, this.seconds)
    : super(repaint: seconds);
  final double x, span;
  final ui.Image texture;
  final List<_Track> tracks;
  final ValueNotifier<double> seconds;

  static final _landings = () {
    final rng = math.Random(417);
    return List.generate(
      120,
      (_) =>
          (rng.nextDouble() * 1800 - 900, rng.nextDouble(), rng.nextDouble()),
    );
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final now = seconds.value;
    final scale = span / 1000;
    final bounds = Rect.fromLTWH(
      -x / scale,
      0,
      size.width / scale,
      size.height / scale,
    );
    canvas.save();
    canvas.translate(x, 0);
    canvas.scale(scale);
    canvas.clipRect(bounds);
    // Only isolate the road while it has cutouts. Erasing never touches
    // the underlying Flutter scene or the mirrored model.
    if (tracks.isNotEmpty) canvas.saveLayer(bounds, Paint());
    final paint = Paint()
      ..filterQuality = FilterQuality.low
      ..color = Color.fromRGBO(
        255,
        255,
        255,
        .1 + .9 * Curves.easeOut.transform((now / _settle).clamp(0.0, 1.0)),
      );
    canvas.save();
    canvas.scale(1, math.max(1.0, bounds.height / texture.height));
    for (
      double left = (bounds.left / 1000).floor() * 1000.0;
      left < bounds.right;
      left += 1000
    ) {
      canvas.drawImage(texture, Offset(left, 0), paint);
    }
    canvas.restore();
    if (tracks.isNotEmpty) {
      paint
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      for (final track in tracks) {
        final age = (now - track.time) / _refill;
        final strength = 1 - Curves.easeInOut.transform(age.clamp(0.0, 1.0));
        final width = 22 + 20 * strength;
        canvas.drawPath(
          track.path,
          paint
            ..style = PaintingStyle.stroke
            ..blendMode = BlendMode.srcOver
            ..strokeWidth = width + 9
            ..color = Color.fromRGBO(241, 248, 255, .36 * strength),
        );
        canvas.drawPath(
          track.path,
          paint
            ..blendMode = BlendMode.dstOut
            ..strokeWidth = width
            ..color = Color.fromRGBO(0, 0, 0, strength),
        );
        canvas.drawPath(
          track.powder,
          paint
            ..style = PaintingStyle.fill
            ..blendMode = BlendMode.srcOver
            ..color = Color.fromRGBO(245, 249, 255, .78 * strength),
        );
      }
      canvas.restore();
    }
    // A short fall ending in a flat crystal ties the airborne snow to
    // the pavement. Fade the last landings as it reaches full coverage.
    final remaining = tracks.isEmpty
        ? _settle - now
        : math.max(_settle - now, _refill + tracks.last.time - now);
    if (remaining > 0) {
      paint.style = PaintingStyle.fill;
      for (final (u, h, delay) in _landings) {
        final phase = (now * .48 + delay) % 1;
        final landing = h * 650;
        final flight = math.max(0.0, 1 - phase / .63);
        final opacity =
            math.min(1.0, math.min(phase, 1 - phase) * 5) *
            remaining.clamp(0.0, 1.0);
        final radius = (1.6 + h * 2.5) * (1 + flight);
        paint.color = Color.fromRGBO(246, 251, 255, .8 * opacity);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(u - 12 * flight, landing - 64 * flight),
            width: radius * 2,
            height: radius * (flight > 0 ? 2 : .68),
          ),
          paint,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SnowCover old) =>
      old.x != x || old.span != span || old.texture != texture;
}
