import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/rendering.dart';
import '../lighting.dart';
import '../mesh.dart';
import '../scene.dart';

/// A cheap oval or a directional silhouette on the horizontal ground plane.
enum SpatialShadowMode { blob, projected }

typedef SpatialHit = ({String node, String material});

typedef _Point = (double, double, double);
typedef _ProjectedPose = ({
  List<_Point> points,
  Float64List xy,
  Float64List world,
});

// Signed zeros can affect the depth tie-breaker.
bool _samePoint(_Point a, _Point b) =>
    identical(a, b) ||
    (a.$1.compareTo(b.$1) == 0 &&
        a.$2.compareTo(b.$2) == 0 &&
        a.$3.compareTo(b.$3) == 0);

/// Optional one-frame cache for clip playback. Pose sampling still runs for
/// every frame. Only the camera transform of unchanged vertices is reusable.
class VertexProjectionCache {
  _ProjectedPose? _previous;
  Record? _key;
  int reused = 0;

  _ProjectedPose? _match(
    SpatialMesh mesh,
    String? clip,
    double side,
    double yaw,
    double bob,
    SpatialScene scene,
    List<_Point> points,
  ) {
    reused = 0;
    final previous = _previous;
    _previous = null;
    // Only pose() returns a fresh snapshot. Never retain mutable mesh.points.
    if (clip == null) {
      _key = null;
      return null;
    }
    final key = (
      mesh,
      clip,
      side,
      yaw,
      yaw.isNegative,
      bob,
      scene.pitch,
      scene.pitch.isNegative,
      scene.zoom,
      scene.perspective,
      scene.fov,
    );
    final sameCamera = _key == key;
    _key = key;
    if (!sameCamera ||
        previous == null ||
        previous.points.length != points.length) {
      return null;
    }
    // Avoid copying the world buffer for fully animated meshes. A missed
    // opportunity here is harmless; every reused vertex is checked again.
    final stride = math.max(1, points.length ~/ 16);
    for (int i = 0; i < points.length; i += stride) {
      if (_samePoint(points[i], previous.points[i])) return previous;
    }
    return null;
  }
}

/// Screen-space geometry shared by painting and picking. Each horizontal
/// band holds a subset of faces in the same back-to-front order as painting.
class Projection {
  static const bands = 32;
  bool _queried = false;
  late final _rows = _indexRows();
  final SpatialMesh mesh;
  late final Float64List _world;
  late final List<int> faces;
  final double side, scale, baseline;
  late final double frameScale;
  late final Float32List positions;
  int band(double y) => (y * bands / side).floor().clamp(0, bands - 1);
  Projection(
    this.mesh,
    SpatialScene scene,
    this.side,
    double yaw,
    double bob,
    double progress, {
    bool keepInFrame = false,
    FaceOrderCache? orderCache,
    VertexProjectionCache? vertexCache,
  }) : scale = side * scene.zoom / 5.3,
       baseline = side * (.5 + bob) {
    final c = math.cos(yaw), s = math.sin(yaw);
    final tilt = scene.pitch * math.pi / 180;
    final cp = math.cos(tilt), sp = math.sin(tilt);
    final focal = side * .5 * scene.zoom / math.tan(scene.fov * math.pi / 360);
    final clip = scene.clip;
    final points = clip == null
        ? mesh.points
        : mesh.pose(clip, progress * mesh.clips[clip]!);
    // Keep screen positions in double precision until culling is complete.
    // Flat buffers avoid an Offset, a record and a face object per frame.
    final previous = vertexCache?._match(
      mesh,
      clip,
      side,
      yaw,
      bob,
      scene,
      points,
    );
    // Projection keeps its own packed positions and world coordinates.
    // Only the temporary xy buffer is safe to update in place.
    final xy = previous?.xy ?? Float64List(points.length * 2);
    final world = _world = previous == null
        ? Float64List(points.length * 3)
        : Float64List.fromList(previous.world);
    final half = side / 2;
    final limit = side * .48;
    double extent = limit;
    int reused = 0;
    for (int i = 0; i < points.length; i++) {
      final u = i * 3, v = i * 2;
      final point = points[i];
      if (previous != null && _samePoint(point, previous.points[i])) {
        reused++;
      } else {
        final (x, y, z) = point;
        final a = x * c + z * s,
            d = z * c - x * s,
            b = (y - .4) * cp - d * sp,
            h = (y - .4) * sp + d * cp;
        world[u] = a;
        world[u + 1] = b;
        world[u + 2] = h;
        final ratio = scene.perspective
            ? focal / math.max(.01, 7.7 - h)
            : scale;
        xy[v] = half + a * ratio;
        xy[v + 1] = baseline - b * ratio;
      }
      // Include the entire posed mesh so that hiding a part does not
      // change framing. No additional vertex pass or bounds allocation.
      if (keepInFrame) {
        extent = math.max(extent, (xy[v] - half).abs());
        extent = math.max(extent, (xy[v + 1] - half).abs());
      }
    }
    if (vertexCache != null && clip != null) {
      vertexCache
        .._previous = (points: points, xy: xy, world: world)
        ..reused = reused;
    }
    frameScale = extent > limit ? limit / extent : 1;
    final triangles = mesh.triangles;
    final visible = <int>[];
    final depth = Float64List(triangles.length);
    for (int n = 0; n < triangles.length; n++) {
      final (i, j, k, _, material, _) = triangles[n];
      if (scene.hidden.isNotEmpty && scene.hidden.contains(material)) continue;
      final a = i * 2, b = j * 2, d = k * 2;
      if ((xy[b] - xy[a]) * (xy[d + 1] - xy[a + 1]) >=
          (xy[d] - xy[a]) * (xy[b + 1] - xy[a + 1])) {
        continue;
      }
      final z = world[i * 3 + 2], z2 = world[j * 3 + 2], z3 = world[k * 3 + 2];
      if (scene.perspective && (z >= 7.69 || z2 >= 7.69 || z3 >= 7.69)) {
        continue;
      }
      depth[n] = z + z2 + z3;
      visible.add(n);
    }
    faces = orderCache?.sort(visible, depth) ?? sortFaces(visible, depth);
    positions = Float32List(faces.length * 6);
    int index = 0;
    for (final n in faces) {
      final (i, j, k, _, _, _) = triangles[n];
      positions[index++] = xy[i * 2];
      positions[index++] = xy[i * 2 + 1];
      positions[index++] = xy[j * 2];
      positions[index++] = xy[j * 2 + 1];
      positions[index++] = xy[k * 2];
      positions[index++] = xy[k * 2 + 1];
    }
  }

  /// Project every opaque caster along the key direction onto the bind-pose
  /// floor. Camera-space ground normal is (0, cos(pitch), sin(pitch)).
  /// Camera back faces can cast shadows too, so use the original triangles.
  Float32List groundShadow(SpatialScene scene, SpatialLighting light) {
    final tilt = scene.pitch * math.pi / 180;
    final cp = math.cos(tilt), sp = math.sin(tilt);
    final incidence = cp * light.dy + sp * light.dz;
    if (incidence <= 1e-5 || light.lights.power == 0) return Float32List(0);
    final focal = side * .5 * scene.zoom / math.tan(scene.fov * math.pi / 360);
    final floor = mesh.groundY - .4;
    final shift = (side * .5 - baseline) / scale;
    final xy = Float32List(_world.length ~/ 3 * 2);
    for (int i = 0, j = 0; i < _world.length; i += 3, j += 2) {
      final x = _world[i], y = _world[i + 1], z = _world[i + 2];
      final distance = (cp * y + sp * z + shift - floor) / incidence;
      final sx = x - distance * light.dx;
      final sy = y + shift * cp - distance * light.dy;
      final sz = z + shift * sp - distance * light.dz;
      final ratio = scene.perspective ? focal / math.max(.01, 7.7 - sz) : scale;
      xy[j] = side * .5 + sx * ratio;
      xy[j + 1] = side * .5 - sy * ratio;
    }
    final mask = Float32List(mesh.triangles.length * 6);
    int n = 0;
    for (final (i, j, k, color, material, _) in mesh.triangles) {
      if (scene.hidden.contains(material) ||
          (scene.colors[material] ?? color.toARGB32()) >>> 24 == 0) {
        continue;
      }
      final a = i * 2, b = j * 2, c = k * 2;
      mask[n++] = xy[a];
      mask[n++] = xy[a + 1];
      mask[n++] = xy[b];
      mask[n++] = xy[b + 1];
      mask[n++] = xy[c];
      mask[n++] = xy[c + 1];
    }
    return Float32List.sublistView(mask, 0, n);
  }

  // A moving frame usually receives at most one pointer query. Build the
  // full row index only when the same projection is queried again.
  List<List<int>> _indexRows() {
    final result = List.generate(bands, (_) => <int>[]);
    for (int n = 0; n < faces.length; n++) {
      final i = n * 6;
      final a = positions[i + 1], b = positions[i + 3], c = positions[i + 5];
      final lo = band(math.min(a, math.min(b, c)));
      final hi = band(math.max(a, math.max(b, c)));
      for (int r = lo; r <= hi; r++) {
        result[r].add(n);
      }
    }
    return result;
  }

  SpatialHit? pick(Offset p, SpatialScene scene) {
    if (!(Offset.zero & Size.square(side)).contains(p)) return null;
    // Invert the same centered transform used by the painter. The row
    // index clamps outlying geometry into its first and last buckets.
    if (frameScale < 1) {
      final center = Offset(side / 2, side / 2);
      p = center + (p - center) / frameScale;
    }
    final candidates = _queried ? _rows[band(p.dy)] : null;
    _queried = true;
    final v = positions;
    bool inside(int a, int b) =>
        (v[b] - v[a]) * (p.dy - v[a + 1]) <=
        (v[b + 1] - v[a + 1]) * (p.dx - v[a]);
    for (int i = (candidates?.length ?? faces.length) - 1; i >= 0; i--) {
      final index = candidates == null ? i : candidates[i], a = index * 6;
      final y = v[a + 1], y2 = v[a + 3], y3 = v[a + 5];
      if ((p.dy < y && p.dy < y2 && p.dy < y3) ||
          (p.dy > y && p.dy > y2 && p.dy > y3)) {
        continue;
      }
      if (!inside(a, a + 2) || !inside(a + 2, a + 4) || !inside(a + 4, a)) {
        continue;
      }
      final (_, _, _, color, material, node) = mesh.triangles[faces[index]];
      if ((scene.colors[material] ?? color.toARGB32()) >>> 24 == 0) {
        continue;
      }
      return (node: node, material: material);
    }
    return null;
  }
}

/// Internal opt-in cache for one painter stream. Keep one reference pose
/// rather than copying colors into a new face table on each frame.
class FaceLightingCache {
  Float64List? _probe;
  _LitPose? _pose;
  int reused = 0;

  _LitPose? _prepare(Projection g, SpatialScene scene, bool enabled) {
    reused = 0;
    final previous = _pose?.world ?? _probe;
    final world = g._world;
    _probe = null;
    // Defer allocating a face table until some geometry appears stationary.
    // The probe only decides whether to try. Each face is checked below.
    if (enabled && previous != null && previous.length == world.length) {
      final stride = math.max(1, world.length ~/ 48) * 3;
      for (int i = 0; i < world.length; i += stride) {
        if (!_sameVertex(previous, world, i)) continue;
        if (_pose == null || !_pose!.matches(g, scene)) {
          _pose = _LitPose(g, scene);
        }
        return _pose;
      }
    }
    _probe = enabled ? world : null;
    _pose = null;
    return null;
  }
}

bool _sameVertex(Float64List a, Float64List b, int i) =>
    a[i] == b[i] && a[i + 1] == b[i + 1] && a[i + 2] == b[i + 2];

class _LitPose {
  _LitPose(Projection g, SpatialScene scene)
    : mesh = g.mesh,
      world = g._world,
      lights = scene.lights,
      overrides = scene.colors,
      emitters = Set.of(g.mesh.emitters),
      triangles = List.of(g.mesh.triangles, growable: false),
      colors = Uint32List(g.mesh.triangles.length);

  final SpatialMesh mesh;
  final Float64List world;
  final SpatialLights lights;
  final Map<String, int> overrides;
  final Set<String> emitters;
  final List<(int, int, int, Color, String, String)> triangles;
  bool recording = true;

  // Zero marks a missing or transparent face. Original mesh indices remain
  // stable across changes in visibility and back-to-front order.
  final Uint32List colors;

  bool matches(Projection g, SpatialScene scene) =>
      identical(mesh, g.mesh) &&
      identical(lights, scene.lights) &&
      identical(overrides, scene.colors) &&
      world.length == g._world.length &&
      triangles.length == mesh.triangles.length &&
      setEquals(emitters, mesh.emitters);

  int lookup(int n, Float64List current) {
    final value = colors[n];
    if (value == 0) return 0;
    final face = mesh.triangles[n];
    if (face != triangles[n] ||
        !_sameVertex(world, current, 3 * face.$1) ||
        !_sameVertex(world, current, 3 * face.$2) ||
        !_sameVertex(world, current, 3 * face.$3)) {
      return 0;
    }
    return value;
  }
}

class SpatialPainter extends CustomPainter {
  SpatialPainter(
    this.geometry,
    this.scene, {
    required this.lightingEnabled,
    required this.shadowEnabled,
    required this.shadowMode,
    this.lightingCache,
  });
  final SpatialShadowMode shadowMode;
  final bool lightingEnabled, shadowEnabled;
  final Projection geometry;
  final SpatialScene scene;
  final FaceLightingCache? lightingCache;
  late final _light = SpatialLighting(scene.lights);

  /// Build the packed colors separately so benchmarks can exclude recording.
  Int32List? buildColors() {
    final pose = lightingCache?._prepare(geometry, scene, lightingEnabled);
    final colors = Int32List(geometry.faces.length * 3);
    var index = 0;
    final values = scene.colors.map((k, v) => MapEntry(k, Color(v)));
    bool visible = false;
    final mesh = geometry.mesh, world = geometry._world;
    for (final n in geometry.faces) {
      if (pose != null && !pose.recording) {
        final cached = pose.lookup(n, world);
        if (cached != 0) {
          lightingCache!.reused++;
          visible = true;
          colors[index++] = cached;
          colors[index++] = cached;
          colors[index++] = cached;
          continue;
        }
      }
      final (a, b, c, color, material, _) = mesh.triangles[n];
      final base = values.isEmpty ? color : values[material] ?? color;
      // Lit faces replace RGB, so only quantize opacity up front.
      int value = lightingEnabled
          ? (base.a * 255).round().clamp(0, 255) << 24
          : base.toARGB32();
      final alpha = value & 0xff000000;
      if (alpha != 0) visible = true;
      if (lightingEnabled && alpha != 0) {
        final i = 3 * a, j = 3 * b, k = 3 * c;
        final x = world[i], y = world[i + 1], z = world[i + 2];
        final x2 = world[j], y2 = world[j + 1], z2 = world[j + 2];
        final x3 = world[k], y3 = world[k + 1], z3 = world[k + 2];
        final nx = (y2 - y) * (z3 - z) - (z2 - z) * (y3 - y);
        final ny = (z2 - z) * (x3 - x) - (x2 - x) * (z3 - z);
        final nz = (x2 - x) * (y3 - y) - (y2 - y) * (x3 - x);
        final norm = math.sqrt(nx * nx + ny * ny + nz * nz);
        if (norm > 0) {
          final rgb = _light.shade(
            base,
            (x + x2 + x3) / 3,
            (y + y2 + y3) / 3,
            (z + z2 + z3) / 3,
            nx / norm,
            ny / norm,
            nz / norm,
            emissive:
                mesh.emitters.isNotEmpty && mesh.emitters.contains(material),
          );
          value = alpha | (rgb & 0xffffff);
        } else {
          value = base.toARGB32();
        }
      }
      if (pose != null && pose.recording) pose.colors[n] = value;
      colors[index++] = value;
      colors[index++] = value;
      colors[index++] = value;
    }
    pose?.recording = false;
    return visible ? colors : null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (geometry.faces.isEmpty) return;
    final colors = buildColors();
    if (colors == null) return;
    final settings = scene.lights;
    final side = geometry.side;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final fit = geometry.frameScale;
    final inset = side * (1 - fit) / 2;
    if (fit < 1) {
      canvas.translate(inset, inset);
      canvas.scale(fit);
    }
    if (shadowEnabled && settings.shadow > 0) {
      final light = _light;
      if (shadowMode == SpatialShadowMode.projected) {
        final mask = geometry.groundShadow(scene, light);
        if (mask.isNotEmpty) {
          // Union opaque triangles first. Apply opacity and penumbra only
          // once, otherwise deeper parts of the mesh darken the same pixel.
          final sigma = side * .006;
          canvas.saveLayer(
            (Offset.zero & size).inflate(inset / fit),
            Paint()
              ..color = const Color(
                0xff000000,
              ).withValues(alpha: settings.shadow)
              ..imageFilter = ui.ImageFilter.blur(
                sigmaX: sigma,
                sigmaY: sigma,
                tileMode: TileMode.decal,
              ),
          );
          final shape = ui.Vertices.raw(ui.VertexMode.triangles, mask);
          canvas.drawVertices(
            shape,
            BlendMode.srcOver,
            Paint()..color = const Color(0xff000000),
          );
          shape.dispose();
          canvas.restore();
        }
      } else {
        final bounds = Rect.fromCenter(
          center: Offset(
            side * (.5 - light.dx * .045),
            side * .5 + geometry.scale * 2.48,
          ),
          width: geometry.scale * 2.6,
          height: side * .045,
        );
        canvas.drawOval(
          bounds,
          Paint()
            ..color = const Color(0xff000000).withValues(alpha: settings.shadow)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * .019),
        );
      }
    }
    final batch = ui.Vertices.raw(
      ui.VertexMode.triangles,
      geometry.positions,
      colors: colors,
    );
    canvas.drawVertices(batch, BlendMode.src, Paint());
    batch.dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(SpatialPainter oldDelegate) =>
      oldDelegate.geometry != geometry ||
      oldDelegate.scene != scene ||
      oldDelegate.lightingEnabled != lightingEnabled ||
      oldDelegate.shadowEnabled != shadowEnabled ||
      oldDelegate.shadowMode != shadowMode;
}

/// Experimental, one per projection stream. Only depth order is reused.
/// Inputs are fresh per-frame buffers and must not be mutated after sorting.
class FaceOrderCache {
  Float64List? _depth;
  Uint8List? _visibility;
  List<int> _order = const [];

  /// Number of faces carried forward by the last merge, for benchmarks.
  int reused = 0;

  List<int> sort(List<int> visible, Float64List depth) {
    final previous = _depth;
    final prior = _visibility;
    _visibility = null;
    _depth = depth;
    reused = 0;
    if (previous == null ||
        previous.length != depth.length ||
        visible.length < 512 ||
        _order.isEmpty) {
      return _order = sortFaces(visible, depth);
    }

    // Rotating cameras and fully animated meshes usually change every key.
    // This probe can only choose a full sort, never approve a cached face.
    var match = false;
    for (int i = 0; i < 16; i++) {
      final id = visible[i * visible.length ~/ 16];
      if (depth[id] == previous[id]) {
        match = true;
        break;
      }
    }
    if (!match) return _order = sortFaces(visible, depth);

    // Zero depth is valid. Track visibility separately so a newly exposed
    // face with that depth is sorted even if its old slot was zero-filled.
    // After a full sort, reconstruct membership once on the next merge.
    final wasVisible = prior ?? Uint8List(depth.length);
    if (prior == null) {
      for (final id in _order) {
        wasVisible[id] = 1;
      }
    }
    final state = Uint8List(depth.length);
    final changed = <int>[];
    for (final id in visible) {
      if (wasVisible[id] != 0 && depth[id].compareTo(previous[id]) == 0) {
        state[id] = 2;
      } else {
        state[id] = 1;
        changed.add(id);
        if (changed.length * 2 > visible.length) {
          return _order = sortFaces(visible, depth);
        }
      }
    }

    _visibility = state;
    reused = visible.length - changed.length;
    final moving = sortFaces(changed, depth);
    final merged = Uint32List(visible.length);
    int out = 0, next = 0;
    for (final id in _order) {
      if (state[id] != 2) continue;
      while (next < moving.length) {
        final other = moving[next];
        final byDepth = depth[other].compareTo(depth[id]);
        if (byDepth > 0 || (byDepth == 0 && other > id)) break;
        merged[out++] = other;
        next++;
      }
      merged[out++] = id;
    }
    merged.setRange(out, merged.length, moving, next);
    return _order = merged;
  }
}

// Input faces are emitted in increasing mesh index order.
// Distribute visible faces by depth, then order each small range at full
// precision. Buckets never quantize the final order or the hit test.
List<int> sortFaces(List<int> faces, Float64List depth) {
  int compare(int a, int b) {
    final result = depth[a].compareTo(depth[b]);
    return result == 0 ? a.compareTo(b) : result;
  }

  final n = faces.length;
  if (n < 512) {
    faces.sort(compare);
    return faces;
  }
  double low = depth[faces.first], high = low;
  for (final face in faces) {
    low = math.min(low, depth[face]);
    high = math.max(high, depth[face]);
  }
  final count = n ~/ 4;
  final factor = (count - 1) / (high - low);
  if (!factor.isFinite || factor <= 0) {
    faces.sort(compare);
    return faces;
  }
  // Reuse cumulative end offsets as start offsets during the reverse scatter.
  final offsets = Uint32List(count);
  final ordered = Uint32List(n);
  for (final face in faces) {
    offsets[((depth[face] - low) * factor).toInt()]++;
  }
  for (int i = 1; i < count; i++) {
    offsets[i] += offsets[i - 1];
  }
  for (int i = n - 1; i >= 0; i--) {
    final face = faces[i];
    final bin = ((depth[face] - low) * factor).toInt();
    ordered[--offsets[bin]] = face;
  }
  for (int i = 0; i < count; i++) {
    final start = offsets[i], end = i + 1 < count ? offsets[i + 1] : n;
    if (end - start > 32) {
      // Bound the worst case for clustered or coplanar geometry.
      Uint32List.sublistView(ordered, start, end).sort(compare);
      continue;
    }
    for (int j = start + 1; j < end; j++) {
      final face = ordered[j];
      int k = j;
      while (k > start && depth[ordered[k - 1]].compareTo(depth[face]) > 0) {
        ordered[k] = ordered[k - 1];
        k--;
      }
      ordered[k] = face;
    }
  }
  return ordered;
}
