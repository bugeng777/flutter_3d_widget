import 'dart:ui' show FrameTiming;
import 'dart:convert';
import 'dart:developer';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

/// Uses the authenticated local Flutter debug VM connection. No HTTP server.
class OrbitTools {
  static OrbitTools? _active;
  static bool _registered = false;
  OrbitTools(this.scene, this.mesh, this.view, this.apply);
  final SpatialScene Function() scene;
  final SpatialMesh mesh;
  final GlobalKey<SpatialViewState> view;
  final void Function(Map<String, dynamic>, bool) apply;
  final frames = <FrameTiming>[];
  void _timings(List<FrameTiming> batch) {
    frames.addAll(batch);
    if (frames.length > 120) frames.removeRange(0, frames.length - 120);
  }

  int? _p95(int Function(FrameTiming) read) {
    if (frames.isEmpty) return null;
    final sorted = frames.map(read).toList()..sort();
    return sorted[(sorted.length * .95).ceil() - 1];
  }

  void attach() {
    if (!kDebugMode) return;
    WidgetsBinding.instance.addTimingsCallback(_timings);
    _active = this;
    if (_registered) return;
    registerExtension('ext.spatial.orbit', (method, parameters) async {
      try {
        final active = _active;
        if (active == null) throw StateError('Orbit is not mounted');
        final result = await active.run(parameters);
        return ServiceExtensionResponse.result(jsonEncode(result));
      } catch (e) {
        return ServiceExtensionResponse.error(
          ServiceExtensionResponse.extensionError,
          e.toString(),
        );
      }
    });
    _registered = true;
  }

  void detach() {
    if (kDebugMode) WidgetsBinding.instance.removeTimingsCallback(_timings);
    if (identical(_active, this)) _active = null;
  }

  Future<Map<String, Object?>> run(Map<String, String> parameters) async {
    final state = view.currentState!;
    switch (parameters['command']) {
      case 'inspect':
        return {
          'scene': scene().toJson(),
          'triangles': mesh.triangles.length,
          'nodes': mesh.triangles.map((t) => t.$6).toSet().toList(),
          'materials': mesh.triangles.map((t) => t.$5).toSet().toList(),
          'animations': [
            ...SpatialScene.animations,
            for (final name in mesh.clips.keys) 'clip:$name',
          ],
          'clipSeconds': mesh.clips,
        };
      case 'patch':
      case 'replace':
        final input = jsonDecode(parameters['json']!);
        if (input is! Map<String, dynamic>) {
          throw const FormatException('Need a JSON object');
        }
        apply(input, parameters['command'] == 'replace');
        await WidgetsBinding.instance.endOfFrame;
        return {'scene': scene().toJson()};
      case 'capture':
        return {'png': base64Encode(await state.capture(pixelRatio: 2))};
      case 'pick':
        final x = double.parse(parameters['x']!),
            y = double.parse(parameters['y']!);
        if (!x.isFinite || !y.isFinite || x < 0 || x > 1 || y < 0 || y > 1) {
          throw const FormatException('x/y must be 0..1');
        }
        final hit = state.pick(Offset(x, y) * state.side);
        return {'node': hit?.node, 'material': hit?.material};
      case 'metrics':
        final samples = <int>[];
        for (var i = 0; i < 512; i++) {
          final point =
              Offset((i * 37 % 509) / 509, (i * 59 % 503) / 503) * state.side;
          final watch = Stopwatch()..start();
          state.pick(point);
          samples.add(watch.elapsedMicroseconds);
        }
        samples.sort();
        return {
          'projectionCount': state.projectionCount,
          'lastProjectionUs': state.lastProjectionMicros,
          'logicalSize': state.side,
          'running': state.running,
          'pickSamples': samples.length,
          'frames': frames.length,
          'buildP95Us': _p95((f) => f.buildDuration.inMicroseconds),
          'rasterP95Us': _p95((f) => f.rasterDuration.inMicroseconds),
          'pickP95Us': samples[486],
        };
      default:
        throw const FormatException('Unknown command');
    }
  }
}
