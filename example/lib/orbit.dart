import 'dart:typed_data';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Reader for the bundled, trusted Blender export only. One baked mesh,
/// tightly packed float positions, unsigned short indices and flat colors.
class Orbit {
  final points = <(double, double, double)>[];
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

class Projection extends CustomPainter {
  Projection(Orbit mesh, double angle, double side) {
    final c = math.cos(angle), s = math.sin(angle), scale = side / 5.3;
    final xy = <Offset>[], z = <double>[];
    for (final (x, y, d) in mesh.points) {
      xy.add(
        Offset(side / 2 + (x * c + d * s) * scale, side / 2 + (.4 - y) * scale),
      );
      z.add((d * c - x * s) * scale);
    }
    final faces = <(double, int, int, int, Color)>[];
    for (final (i, j, k, color) in mesh.triangles) {
      final u = xy[j] - xy[i], v = xy[k] - xy[i];
      final nz = u.dy * v.dx - u.dx * v.dy;
      if (nz <= 0) continue;
      final nx = (z[j] - z[i]) * v.dy - u.dy * (z[k] - z[i]);
      final ny = u.dx * (z[k] - z[i]) - (z[j] - z[i]) * v.dx;
      final light =
          (-.45 * nx - .55 * ny + .7 * nz) /
          math.sqrt(nx * nx + ny * ny + nz * nz);
      final shade = Color.lerp(
        const Color(0xff101d44),
        color,
        (.68 + .42 * light).clamp(.22, 1),
      )!;
      faces.add((z[i] + z[j] + z[k], i, j, k, shade));
    }
    faces.sort((a, b) => a.$1.compareTo(b.$1));
    final colors = <Color>[];
    for (final (_, i, j, k, color) in faces) {
      vertices.addAll([xy[i], xy[j], xy[k]]);
      colors.addAll([color, color, color]);
    }
    batch = ui.Vertices(ui.VertexMode.triangles, vertices, colors: colors);
  }
  final vertices = <Offset>[];
  late final ui.Vertices batch;

  @override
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

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawVertices(batch, BlendMode.src, Paint());

  @override
  bool shouldRepaint(Projection oldDelegate) => oldDelegate != this;
}
