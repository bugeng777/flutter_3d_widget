import 'package:flutter/services.dart' show AssetBundle, ByteData;
import 'package:flutter/widgets.dart';
import '../mesh.dart';
import '../performance.dart';
import '../scene.dart';
import 'view.dart';

/// A transparent GLB widget with local gesture state and asynchronous loading.
///
/// Without [onChanged], the camera follows gestures locally. Supply [onChanged]
/// to control the scene yourself, passing the updated scene back on rebuild.
/// Use [SpatialView] directly to share a preloaded mesh across many instances.
class SpatialModel extends StatefulWidget {
  /// Load an asset from [bundle] or the nearest [DefaultAssetBundle].
  const SpatialModel.asset(
    String path, {
    super.key,
    this.package,
    this.bundle,
    this.size = 200,
    this.normalize = true,
    this.scene = const SpatialScene(),
    this.gesturesEnabled = true,
    this.hitMode = SpatialHitMode.mesh,
    this.keepInFrame = false,
    this.onTap,
    this.onChanged,
    this.lightingEnabled = true,
    this.shadowEnabled = true,
    this.shadowMode = SpatialShadowMode.blob,
    this.performanceMode,
    this.maxFps,
    this.placeholder,
    this.errorBuilder,
  }) : assert(path != ''),
       assert(size > 0 && size < double.infinity),
       assert(maxFps == null || maxFps > 0),
       _path = path,
       _data = null;

  /// The caller owns the bytes. Keep the same [data] instance across rebuilds
  /// and replace it rather than mutating its buffer when the model changes.
  const SpatialModel.memory(
    ByteData data, {
    super.key,
    this.size = 200,
    this.normalize = true,
    this.scene = const SpatialScene(),
    this.gesturesEnabled = true,
    this.hitMode = SpatialHitMode.mesh,
    this.keepInFrame = false,
    this.onTap,
    this.onChanged,
    this.lightingEnabled = true,
    this.shadowEnabled = true,
    this.shadowMode = SpatialShadowMode.blob,
    this.performanceMode,
    this.maxFps,
    this.placeholder,
    this.errorBuilder,
  }) : assert(size > 0 && size < double.infinity),
       assert(maxFps == null || maxFps > 0),
       _path = null,
       _data = data,
       package = null,
       bundle = null;

  final String? _path;
  final ByteData? _data;
  final String? package;
  final AssetBundle? bundle;

  /// Preferred square side in logical pixels, subject to parent constraints.
  final double size;

  /// Fit the bind pose to the standard viewport. Disable for authored units.
  final bool normalize;
  final SpatialScene scene;

  /// Disable drag and pinch independently of taps. To pass every pointer
  /// through the model, use [SpatialHitMode.none].
  final bool gesturesEnabled;

  /// Shrink the projection around its center only when required to keep
  /// the model inside the viewport with a 2% inset. Limits visible zoom.
  /// Shadows can still extend beyond the viewport.
  final bool keepInFrame;
  final SpatialHitMode hitMode;
  final ValueChanged<SpatialHit?>? onTap;
  final ValueChanged<SpatialScene>? onChanged;
  final bool lightingEnabled, shadowEnabled;

  /// When provided, the preset takes precedence over [maxFps].
  final SpatialPerformanceMode? performanceMode;
  final int? maxFps;

  /// Projected mode uses the key direction. Use a positive camera pitch.
  final SpatialShadowMode shadowMode;

  /// Shown inside the same bounds during loading. Defaults to empty.
  final Widget? placeholder;
  final Widget Function(BuildContext, Object, StackTrace?)? errorBuilder;

  @override
  State<SpatialModel> createState() => _SpatialModelState();
}

class _SpatialModelState extends State<SpatialModel> {
  Object? _source;
  late Future<SpatialMesh> _future;
  SpatialScene? _camera;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(SpatialModel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.scene, next = widget.scene;
    if (old.yaw != next.yaw ||
        old.pitch != next.pitch ||
        old.zoom != next.zoom ||
        old.id != next.id ||
        widget.onChanged != null) {
      _camera = null;
    }
    _resolve();
  }

  void _resolve() {
    final data = widget._data;
    final bundle = data == null
        ? widget.bundle ?? DefaultAssetBundle.of(context)
        : null;
    final source = (
      widget._path,
      widget.package,
      bundle,
      data,
      widget.normalize,
    );
    if (source == _source) return;
    _source = source;
    _camera = null;
    _future = data == null
        ? SpatialMesh.loadAsset(
            widget._path!,
            package: widget.package,
            bundle: bundle,
            normalize: widget.normalize,
          )
        : SpatialMesh.decode(data, normalize: widget.normalize);
  }

  Widget _error(BuildContext context, Object error, StackTrace? trace) =>
      widget.errorBuilder?.call(context, error, trace) ??
      const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    final scene = widget.scene;
    return SizedBox.square(
      dimension: widget.size,
      child: FutureBuilder<SpatialMesh>(
        // A replaced source must never display or hit-test the previous mesh.
        key: ObjectKey(_future),
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _error(context, snapshot.error!, snapshot.stackTrace);
          }
          final mesh = snapshot.data;
          if (mesh == null) {
            return widget.placeholder ?? const SizedBox.shrink();
          }
          final clip = scene.clip;
          if (clip != null && (mesh.clips[clip] ?? 0) <= 0 ||
              clip == null &&
                  !SpatialScene.animations.contains(scene.animation)) {
            return _error(
              context,
              ArgumentError.value(
                scene.animation,
                'animation',
                'Unknown or empty animation',
              ),
              null,
            );
          }
          final camera = _camera;
          final effectiveScene = camera == null
              ? widget.scene
              : widget.scene.copyWith(
                  yaw: camera.yaw,
                  pitch: camera.pitch,
                  zoom: camera.zoom,
                );
          return SpatialView(
            mesh: mesh,
            scene: effectiveScene,
            onChanged: widget.gesturesEnabled
                ? widget.onChanged ?? (next) => setState(() => _camera = next)
                : null,
            onTap: widget.onTap,
            hitMode: widget.hitMode,
            keepInFrame: widget.keepInFrame,
            lightingEnabled: widget.lightingEnabled,
            shadowEnabled: widget.shadowEnabled,
            shadowMode: widget.shadowMode,
            performanceMode: widget.performanceMode,
            maxFps: widget.maxFps,
          );
        },
      ),
    );
  }
}
