import 'dart:typed_data';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_spatial/flutter_spatial.dart';

/// Reader for the bundled, trusted Blender export only. One baked mesh,
/// tightly packed float positions, unsigned short indices and flat colors.
class Orbit {
  final points = <(double, double, double)>[];
  final emitters = <Color>{};
  final triangles = <(int, int, int, Color)>[];

  Orbit(ByteData bytes) {
    int word(int offset) => bytes.getUint32(offset, Endian.little);
    final length = word(12);
    final doc = jsonDecode(
      utf8.decode(bytes.buffer.asUint8List(bytes.offsetInBytes + 20, length)),
    );
    final binary = 28 + length;
    int start(Map a) {
      final view = doc['bufferViews'][a['bufferView']];
      return binary +
          ((view['byteOffset'] ?? 0) as int) +
          ((a['byteOffset'] ?? 0) as int);
    }

    for (final p in doc['meshes'].single['primitives']) {
      final pos = doc['accessors'][p['attributes']['POSITION']];
      final idx = doc['accessors'][p['indices']];
      if (pos['componentType'] != 5126 || idx['componentType'] != 5123) {
        throw const FormatException('Unexpected Orbit mesh layout');
      }
      final base = points.length;
      final rgb =
          doc['materials'][p['material']]['pbrMetallicRoughness']['baseColorFactor'];
      int channel(int i) => (255 * math.pow(rgb[i], 1 / 2.2)).round();
      final color = Color.fromARGB(255, channel(0), channel(1), channel(2));
      if (doc['materials'][p['material']]['name'] == 'glow') {
        emitters.add(color);
      }
      final offset = start(pos);
      double f(int i) => bytes.getFloat32(offset + i * 4, Endian.little);
      for (int i = 0; i < pos['count'] * 3; i += 3) {
        points.add((f(i), f(i + 1), f(i + 2)));
      }
      final indices = start(idx);
      int index(int i) =>
          base + bytes.getUint16(indices + i * 2, Endian.little);
      for (int i = 0; i < idx['count']; i += 3) {
        triangles.add((index(i), index(i + 1), index(i + 2), color));
      }
    }
  }
}

class Projection {
  Projection(this.mesh, this.angle, this.side) {
    final c = math.cos(angle), s = math.sin(angle), scale = side / 5.3;
    final xy = <Offset>[], z = <double>[];
    for (final (x, y, d) in mesh.points) {
      xy.add(
        Offset(side / 2 + (x * c + d * s) * scale, side / 2 + (.4 - y) * scale),
      );
      z.add((d * c - x * s) * scale);
    }

    for (final (i, j, k, color) in mesh.triangles) {
      final u = xy[j] - xy[i], v = xy[k] - xy[i];
      final nz = u.dy * v.dx - u.dx * v.dy;
      if (nz <= 0) continue;
      final nx = (z[j] - z[i]) * v.dy - u.dy * (z[k] - z[i]);
      final ny = u.dx * (z[k] - z[i]) - (z[j] - z[i]) * v.dx;
      final length = math.sqrt(nx * nx + ny * ny + nz * nz);
      final depth = z[i] + z[j] + z[k];
      final center = (xy[i] + xy[j] + xy[k]) / 3;
      faces.add(
        _Face(
          depth,
          i,
          j,
          k,
          color,
          (center.dx - side / 2) / scale,
          (side / 2 - center.dy) / scale,
          depth / (3 * scale),
          nx / length,
          -ny / length,
          nz / length,
          mesh.emitters.contains(color),
        ),
      );
    }
    faces.sort((a, b) => a.depth.compareTo(b.depth));
    for (final f in faces) {
      vertices.addAll([xy[f.i], xy[f.j], xy[f.k]]);
    }
    positions = Float32List(vertices.length * 2);
    for (var i = 0; i < vertices.length; i++) {
      positions[2 * i] = vertices[i].dx;
      positions[2 * i + 1] = vertices[i].dy;
    }
  }
  final Orbit mesh;
  final double angle, side;
  final vertices = <Offset>[];
  final faces = <_Face>[];
  late final Float32List positions;

  bool hitTest(Offset position) {
    final p = position;
    bool inside(Offset a, Offset b) =>
        (b.dx - a.dx) * (p.dy - a.dy) <= (b.dy - a.dy) * (p.dx - a.dx);
    for (int i = vertices.length - 3; i >= 0; i -= 3) {
      final a = vertices[i], b = vertices[i + 1], c = vertices[i + 2];
      if (inside(a, b) && inside(b, c) && inside(c, a)) return true;
    }
    return false;
  }
}

class _Face {
  const _Face(
    this.depth,
    this.i,
    this.j,
    this.k,
    this.color,
    this.x,
    this.y,
    this.z,
    this.nx,
    this.ny,
    this.nz,
    this.emissive,
  );
  final int i, j, k;
  final Color color;
  final double depth, x, y, z, nx, ny, nz;
  final bool emissive;
}

class OrbitPainter extends CustomPainter {
  OrbitPainter(this.geometry, this.settings);
  final Projection geometry;
  final SpatialLights settings;

  @override
  void paint(Canvas canvas, Size size) {
    if (geometry.faces.isEmpty) return;
    final light = SpatialLighting(settings);
    final side = geometry.side;
    if (settings.shadow > 0) {
      final bounds = Rect.fromCenter(
        center: Offset(side * (.5 - light.dx * .045), side * .967),
        width: side * .49,
        height: side * .045,
      );
      canvas.drawOval(
        bounds,
        Paint()
          ..color = Colors.black.withValues(alpha: settings.shadow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * .019),
      );
    }
    final colors = Int32List(geometry.vertices.length);
    var index = 0;
    for (final f in geometry.faces) {
      final value = light.shade(
        f.color,
        f.x,
        f.y,
        f.z,
        f.nx,
        f.ny,
        f.nz,
        emissive: f.emissive,
      );
      colors[index++] = value;
      colors[index++] = value;
      colors[index++] = value;
    }
    final batch = ui.Vertices.raw(
      ui.VertexMode.triangles,
      geometry.positions,
      colors: colors,
    );
    canvas.drawVertices(batch, BlendMode.src, Paint());
    batch.dispose();
  }

  @override
  bool shouldRepaint(OrbitPainter oldDelegate) =>
      oldDelegate.geometry != geometry || oldDelegate.settings != settings;
}
