part of 'relay.dart';

// Three concentric mountain ranges. Heights, folds and snow lines are fixed
// in world space, so returning to an earlier camera restores the same peaks.
class _Terrain {
  static const count = 180, rows = 7;
  final points = <({double x, double y, double z})>[];
  final faces = <({int a, int b, int c, double light, bool snow, int layer})>[];

  // Reuse the projection buffers throughout a drag.
  late final xy = Float32List(points.length * 2);
  late final depth = Float32List(points.length);
  late final positions = Float32List(faces.length * 6);
  late final colors = Int32List(faces.length * 3);

  final _Site site;
  _Terrain(this.site) {
    final rng = math.Random(712 + site.index * 71);
    for (int layer = 0; layer < 3; layer++) {
      final start = points.length;
      final radius = [1250.0, 620.0, 320.0][layer];
      final phase = site.index * 2.7 + layer * 1.1;
      final columns = <double>[];
      for (int i = 0; i < count; i++) {
        final t = 2 * math.pi * i / count;
        final ridge =
            math.sin(7 * t + phase) * .105 +
            math.sin(15 * t - phase) * .052 +
            math.cos(31 * t) * .026;
        final peak = math.pow(math.cos(3 * t + phase), 6) * .23;
        columns.add(.48 + ridge + peak + rng.nextDouble() * .084);
      }
      for (int j = 0; j < rows; j++) {
        final v = j / (rows - 1);
        for (int i = 0; i < count; i++) {
          final t =
              (i + rng.nextDouble() * .34 + v * 3 * math.sin(i * .21)) *
              2 *
              math.pi /
              count;
          final r =
              radius *
              (1 - .35 * v + .06 * rng.nextDouble() + .025 * math.sin(i * 1.7));
          final height =
              (columns[i] * (1 - v) + .055 * (rng.nextDouble() - .5) - .23 * v);
          final y =
              (height * [.62, .58, .54][layer] - [-.078, .125, .335][layer]) *
              (radius + 300);
          points.add((x: r * math.sin(t), y: y, z: r * math.cos(t)));
        }
      }
      void face(int a, int b, int c) {
        final p = points[a], q = points[b], r = points[c];
        final u = q.x - p.x, v = q.y - p.y, w = q.z - p.z;
        final x = r.x - p.x, y = r.y - p.y, z = r.z - p.z;
        final nx = v * z - w * y, ny = w * x - u * z, nz = u * y - v * x;
        final length = math.sqrt(nx * nx + ny * ny + nz * nz);
        final light = ((nx * .74 + ny * .59 + nz * .32) / length).clamp(
          -1.0,
          1.0,
        );
        final snow =
            (p.y + q.y + r.y) / 3 > (radius + 300) * [.25, .15, -.04][layer] &&
            ny.abs() / length > .2;
        faces.add((a: a, b: b, c: c, light: light, snow: snow, layer: layer));
      }

      for (int j = 0; j < rows - 1; j++) {
        for (int i = 0; i < count; i++) {
          final a = start + j * count + i,
              b = start + j * count + (i + 1) % count;
          face(a, b, a + count);
          face(b, b + count, a + count);
        }
      }
    }
  }
}

class _MountainView extends CustomPainter {
  const _MountainView(
    this.model,
    this.center,
    this.side,
    this.night,
    this.yaw,
    this.pitch,
    this.zoom,
  );
  final _Terrain model;
  final Offset center;
  final double side, yaw, pitch, zoom;
  final bool night;
  @override
  void paint(Canvas canvas, Size size) {
    final angle = yaw * math.pi / 180;
    final c = math.cos(angle), s = math.sin(angle);
    final tilt = pitch * math.pi / 180;
    final focal = 286 * zoom.clamp(.84, 1.14);
    final lift = .17 * math.sin(tilt);
    final xy = model.xy;
    final depth = model.depth;
    for (int i = 0; i < model.points.length; i++) {
      final p = model.points[i];
      final z = p.z * c + p.x * s;
      depth[i] = z;
      final ratio = focal / (300 + math.max(0, z));
      xy[i * 2] = (p.x * c - p.z * s) * ratio;
      xy[i * 2 + 1] = 22 - (p.y + z * lift) * ratio;
    }
    final positions = model.positions;
    final colors = model.colors;
    final paper = model.site.sky(night);
    final edge = math.min(380.0, size.width * .5 * 400 / side + 72);
    int n = 0;
    for (final f in model.faces) {
      final a = f.a, b = f.b, d = f.c;
      if (depth[a] < 0 || depth[b] < 0 || depth[d] < 0) continue;
      final x = xy[2 * a];
      if (x.abs() > edge + 100) continue;
      final contrast = const [.42, .66, .88][f.layer];
      final shade = (.5 + .5 * f.light).clamp(0.0, 1.0);
      final rock = Color.lerp(
        night ? const Color(0xff252930) : const Color(0xff606873),
        night ? const Color(0xff6c737c) : const Color(0xffcfd4da),
        shade,
      )!;
      final snow = Color.lerp(
        night ? const Color(0xff525c68) : const Color(0xffb8c2cf),
        night ? const Color(0xff9da9b7) : Colors.white,
        shade,
      )!;
      final tone = f.snow ? snow : rock;
      void vertex(int i) {
        final x = xy[i * 2], y = xy[i * 2 + 1];
        final fog = ((169 - y) / 125).clamp(0.0, 1.0);
        final fade = ((edge - x.abs()) / 115).clamp(0.0, 1.0);
        final sky = ((y + 210) / 48).clamp(0.0, 1.0);
        final opacity = (fade * sky * ((190 - y) / 75).clamp(0.0, 1.0) * 255)
            .round();
        positions[n * 2] = x;
        positions[n * 2 + 1] = y;
        colors[n++] = Color.lerp(
          paper,
          tone,
          contrast * fog * fade * sky,
        )!.withAlpha(opacity).toARGB32();
      }

      vertex(a);
      vertex(b);
      vertex(d);
    }
    if (n == 0) return;
    final mesh = ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.sublistView(positions, 0, 2 * n),
      colors: Int32List.sublistView(colors, 0, n),
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(side / 400);
    canvas.drawVertices(mesh, BlendMode.src, Paint());
    canvas.restore();
    mesh.dispose();
  }

  @override
  bool shouldRepaint(_MountainView old) =>
      model != old.model ||
      side != old.side ||
      center != old.center ||
      night != old.night ||
      yaw != old.yaw ||
      pitch != old.pitch ||
      zoom != old.zoom;
}
