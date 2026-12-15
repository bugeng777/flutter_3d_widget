import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../mesh.dart';
import '../scene.dart';
import 'projection.dart';
import 'region.dart';

export 'projection.dart' show SpatialHit;

enum SpatialHitMode { mesh, bounds, none }

/// A controlled, transparent 3D overlay. Supply finite constraints and
/// persist [onChanged] in the parent to enable rotation and pinch zoom.
class SpatialView extends StatefulWidget {
  const SpatialView({
    super.key,
    required this.mesh,
    this.scene = const SpatialScene(),
    this.onChanged,
    this.onTap,
    this.hitMode = SpatialHitMode.mesh,
    this.frameKey,
  });
  final SpatialMesh mesh;
  final SpatialScene scene;
  final ValueChanged<SpatialScene>? onChanged;
  final ValueChanged<SpatialHit?>? onTap;
  final SpatialHitMode hitMode;
  final Key? frameKey;
  @override
  SpatialViewState createState() => SpatialViewState();
}

class SpatialViewState extends State<SpatialView>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController clock = AnimationController(vsync: this);
  Projection? _geometry;
  Object? _key;
  final _capture = GlobalKey();
  double _startZoom = 1;
  Offset _last = Offset.zero;
  bool _foreground = true;
  int _builds = 0, _lastMicros = 0;
  double get side => _geometry?.side ?? 0;
  int get projectionCount => _builds;
  int get lastProjectionMicros => _lastMicros;
  bool get running => clock.isAnimating;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sync();
  }

  @override
  void didUpdateWidget(SpatialView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.scene, now = widget.scene;
    if (old.animation != now.animation ||
        old.speed != now.speed ||
        old.paused != now.paused ||
        old.progress != now.progress ||
        oldWidget.mesh != widget.mesh) {
      _sync(
        reset: old.animation != now.animation || old.progress != now.progress,
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync({bool reset = false}) {
    clock.stop();
    final scene = widget.scene;
    if (scene.animation == 'none') {
      clock.value = 0;
      return;
    }
    if (scene.clip == null &&
        !SpatialScene.animations.contains(scene.animation)) {
      throw ArgumentError.value(scene.animation);
    }
    final duration = scene.clip == null ? 4.0 : widget.mesh.clips[scene.clip];
    if (duration == null || duration <= 0) {
      throw ArgumentError('Unknown or empty clip: ${scene.clip}');
    }
    if (scene.paused || reset) clock.value = scene.progress;
    if (_foreground && !scene.paused) {
      clock.repeat(
        period: Duration(
          milliseconds: math.max(1, (1000 * duration / scene.speed).round()),
        ),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clock.dispose();
    super.dispose();
  }

  SpatialHit? pick(Offset point) => _geometry?.pick(point, widget.scene);
  Future<Uint8List> capture({double pixelRatio = 1}) async {
    if (!pixelRatio.isFinite || pixelRatio <= 0 || pixelRatio > 4) {
      throw ArgumentError.value(pixelRatio);
    }
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) throw StateError('SpatialView disposed');
    final boundary =
        _capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      return bytes!.buffer.asUint8List(
        bytes.offsetInBytes,
        bytes.lengthInBytes,
      );
    } finally {
      image.dispose();
    }
  }

  void _gesture(ScaleUpdateDetails d) {
    final delta = d.localFocalPoint - _last;
    _last = d.localFocalPoint;
    final s = widget.scene;
    widget.onChanged?.call(
      s.copyWith(
        yaw: (s.yaw + delta.dx * .68755 + 180) % 360 - 180,
        pitch: (s.pitch + delta.dy * .45).clamp(-60, 60),
        zoom: (_startZoom * d.scale).clamp(.5, 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.biggest.shortestSide;
      if (!side.isFinite || side <= 0) return const SizedBox.shrink();
      return Center(
        child: SizedBox.square(
          dimension: side,
          child: AnimatedBuilder(
            animation: clock,
            builder: (context, _) {
              final s = widget.scene;
              final phase = clock.value * 2 * math.pi;
              final angle =
                  s.yaw * math.pi / 180 +
                  switch (s.animation) {
                    'spin' => phase,
                    'sway' => math.sin(phase) * .5,
                    _ => 0.0,
                  };
              final bob = s.animation == 'float' ? math.sin(phase) * .022 : 0.0;
              final key = (
                widget.mesh,
                angle,
                bob,
                side,
                s.pitch,
                s.zoom,
                s.perspective,
                s.fov,
                s.hidden,
                s.clip,
                s.clip == null ? 0.0 : clock.value,
              );
              if (key != _key) {
                final timer = Stopwatch()..start();
                _geometry = Projection(
                  widget.mesh,
                  s,
                  side,
                  angle,
                  bob,
                  clock.value,
                );
                _lastMicros = timer.elapsedMicroseconds;
                _builds++;
                _key = key;
              }
              return SpatialHitRegion(
                contains: (p, _) => switch (widget.hitMode) {
                  SpatialHitMode.none => false,
                  SpatialHitMode.bounds => true,
                  SpatialHitMode.mesh => pick(p) != null,
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  dragStartBehavior: DragStartBehavior.down,
                  onTapUp: widget.onTap == null
                      ? null
                      : (d) => widget.onTap!(pick(d.localPosition)),
                  onScaleStart: widget.onChanged == null
                      ? null
                      : (d) {
                          _startZoom = s.zoom;
                          _last = d.localFocalPoint;
                        },
                  onScaleUpdate: widget.onChanged == null ? null : _gesture,
                  child: RepaintBoundary(
                    key: _capture,
                    child: CustomPaint(
                      key: widget.frameKey,
                      painter: SpatialPainter(_geometry!, s),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    },
  );
}
