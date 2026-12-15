import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../lighting.dart';
import '../mesh.dart';
import '../scene.dart';

typedef SpatialHit = ({String node, String material});

class _Face {
  const _Face(
    this.depth,
    this.i,
    this.j,
    this.k,
    this.color,
    this.material,
    this.node,
    this.x,
    this.y,
    this.z,
    this.nx,
    this.ny,
    this.nz,
    this.emissive,
  );
  final int i, j, k;
  final String material, node;
  final Color color;
  final double depth, x, y, z, nx, ny, nz;
  final bool emissive;
}

/// Screen-space geometry shared by painting and picking. Each horizontal
/// band holds a subset of faces in the same back-to-front order as painting.
class Projection {
  static const bands = 32;
  final rows = List.generate(bands, (_) => <int>[]);
  final faces = <_Face>[];
  final double side, scale, baseline;
  late final Float32List positions;
  int band(double y) => (y * bands / side).floor().clamp(0, bands - 1);
  Projection(
    SpatialMesh mesh,
    SpatialScene scene,
    this.side,
    double yaw,
    double bob,
    double progress,
  ) : scale = side * scene.zoom / 5.3,
      baseline = side * (.5 + bob) {
    final c = math.cos(yaw), s = math.sin(yaw);
    final tilt = scene.pitch * math.pi / 180;
    final cp = math.cos(tilt), sp = math.sin(tilt);
    final focal = side * .5 * scene.zoom / math.tan(scene.fov * math.pi / 360);
    final xy = <Offset>[], xyz = <(double, double, double)>[];
    final clip = scene.clip;
    final points = clip == null
        ? mesh.points
        : mesh.pose(clip, progress * mesh.clips[clip]!);
    for (final (x, y, z) in points) {
      final a = x * c + z * s,
          d = z * c - x * s,
          b = (y - .4) * cp - d * sp,
          h = (y - .4) * sp + d * cp;
      xyz.add((a, b, h));
      final ratio = scene.perspective ? focal / math.max(.01, 7.7 - h) : scale;
      xy.add(Offset(side / 2 + a * ratio, baseline - b * ratio));
    }
    for (final (i, j, k, color, material, node) in mesh.triangles) {
      if (scene.hidden.contains(material)) continue;
      final a = xy[i], b = xy[j], d = xy[k];
      if ((b.dx - a.dx) * (d.dy - a.dy) >= (d.dx - a.dx) * (b.dy - a.dy)) {
        continue;
      }
      final (x, y, z) = xyz[i];
      final (x2, y2, z2) = xyz[j];
      final (x3, y3, z3) = xyz[k];
      if (scene.perspective && (z >= 7.69 || z2 >= 7.69 || z3 >= 7.69)) {
        continue;
      }
      final nx = (y2 - y) * (z3 - z) - (z2 - z) * (y3 - y);
      final ny = (z2 - z) * (x3 - x) - (x2 - x) * (z3 - z);
      final nz = (x2 - x) * (y3 - y) - (y2 - y) * (x3 - x);
      final norm = math.sqrt(nx * nx + ny * ny + nz * nz);
      if (norm < 1e-12) continue;
      faces.add(
        _Face(
          z + z2 + z3,
          i,
          j,
          k,
          color,
          material,
          node,
          (x + x2 + x3) / 3,
          (y + y2 + y3) / 3,
          (z + z2 + z3) / 3,
          nx / norm,
          ny / norm,
          nz / norm,
          mesh.emitters.contains(material),
        ),
      );
    }
    faces.sort((a, b) => a.depth.compareTo(b.depth));
    positions = Float32List(faces.length * 6);
    var index = 0;
    void vertex(Offset p) {
      positions[index++] = p.dx;
      positions[index++] = p.dy;
    }

    for (int n = 0; n < faces.length; n++) {
      final f = faces[n], a = xy[f.i], b = xy[f.j], d = xy[f.k];
      vertex(a);
      vertex(b);
      vertex(d);
      final lo = band(math.min(a.dy, math.min(b.dy, d.dy)));
      final hi = band(math.max(a.dy, math.max(b.dy, d.dy)));
      for (int r = lo; r <= hi; r++) {
        rows[r].add(n);
      }
    }
  }

  SpatialHit? pick(Offset p, SpatialScene scene) {
    if (!(Offset.zero & Size.square(side)).contains(p)) return null;
    final candidates = rows[band(p.dy)], v = positions;
    bool inside(int a, int b) =>
        (v[b] - v[a]) * (p.dy - v[a + 1]) <=
        (v[b + 1] - v[a + 1]) * (p.dx - v[a]);
    for (int i = candidates.length - 1; i >= 0; i--) {
      final index = candidates[i], a = index * 6;
      if (!inside(a, a + 2) || !inside(a + 2, a + 4) || !inside(a + 4, a)) {
        continue;
      }
      final f = faces[index];
      if ((scene.colors[f.material] ?? f.color.toARGB32()) >>> 24 == 0) {
        continue;
      }
      return (node: f.node, material: f.material);
    }
    return null;
  }
}

class SpatialPainter extends CustomPainter {
  SpatialPainter(this.geometry, this.scene);
  final Projection geometry;
  final SpatialScene scene;
  @override
  void paint(Canvas canvas, Size size) {
    if (geometry.faces.isEmpty) return;
    final settings = scene.lights, light = SpatialLighting(settings);
    final side = geometry.side;
    final colors = Int32List(geometry.faces.length * 3);
    var index = 0;
    final values = scene.colors.map((k, v) => MapEntry(k, Color(v)));
    bool visible = false;
    for (final f in geometry.faces) {
      final base = values[f.material] ?? f.color;
      final alpha = base.toARGB32() & 0xff000000;
      if (alpha != 0) visible = true;
      final rgb = light.shade(
        base,
        f.x,
        f.y,
        f.z,
        f.nx,
        f.ny,
        f.nz,
        emissive: f.emissive,
      );
      final value = alpha | (rgb & 0xffffff);
      colors[index++] = value;
      colors[index++] = value;
      colors[index++] = value;
    }
    if (!visible) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (settings.shadow > 0) {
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
          ..color = Colors.black.withValues(alpha: settings.shadow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * .019),
      );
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
      oldDelegate.geometry != geometry || oldDelegate.scene != scene;
}
