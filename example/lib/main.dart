import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_spatial/flutter_spatial.dart';

void main() => runApp(const MaterialApp(home: Playground()));

class Playground extends StatefulWidget {
  const Playground({super.key});
  @override
  State<Playground> createState() => _PlaygroundState();
}

class _PlaygroundState extends State<Playground> {
  double tilt = .48;
  int taps = 0;
  int? row;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Flutter Spatial')),
    body: SafeArea(
      child: Column(
        children: [
          const Text(
            'Drag the ring to tilt it. Tap or scroll through the hole.',
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text('Ring $taps   /   Row ${row ?? "–"}'),
          ),
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                ListView.builder(
                  itemCount: 60,
                  itemExtent: 72,
                  itemBuilder: (context, i) => ListTile(
                    title: Text('Layer ${i + 1}'),
                    selected: row == i + 1,
                    selectedTileColor: const Color(0xffdcf5ed),
                    onTap: () => setState(() => row = i + 1),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: .88,
                  heightFactor: .9,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final ring = Ring(tilt, constraints.biggest.shortestSide);
                      return Center(
                        child: SizedBox.square(
                          dimension: ring.side,
                          child: SpatialHitRegion(
                            contains: (p, _) => ring.hitTest(p),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setState(() => taps++),
                              onPanUpdate: (d) => setState(
                                () => tilt = (tilt + d.delta.dy * .012).clamp(
                                  -1.5,
                                  1.5,
                                ),
                              ),
                              child: RepaintBoundary(
                                child: CustomPaint(painter: ring),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

// Orthographic torus. Paint and picking share one projected mesh.
class Ring extends CustomPainter {
  Ring(this.tilt, this.side) {
    if (side <= 0) return;
    final c = math.cos(tilt), s = math.sin(tilt);
    const slices = 56, stacks = 16;
    (Offset, double) vertex(int i, int j) {
      final u = i * 2 * math.pi / slices, v = j * 2 * math.pi / stacks;
      final radius = .34 + .12 * math.cos(v);
      final x = radius * math.cos(u), y = radius * math.sin(u);
      final z = .12 * math.sin(v);
      return (Offset(.5 + x, .5 + y * c - z * s) * side, y * s + z * c);
    }

    for (var i = 0; i < slices; i++) {
      for (var j = 0; j < stacks; j++) {
        final (a, z) = vertex(i, j);
        final (b, z2) = vertex(i + 1, j);
        final (d, z3) = vertex(i, j + 1);
        final (e, z4) = vertex(i + 1, j + 1);
        final u = b - a, v = d - a;
        if (u.dx * v.dy - u.dy * v.dx <= 0) continue;
        final light = (.58 - (a.dy / side - .5) * .32 + (z3 - z) * 7).clamp(
          .25,
          .87,
        );
        faces.add((
          Path()..addPolygon([a, b, e, d], true),
          z + z2 + z3 + z4,
          HSLColor.fromAHSL(1, 224, .85, light).toColor(),
        ));
      }
    }
    faces.sort((a, b) => a.$2.compareTo(b.$2));
  }

  final double tilt, side;
  final faces = <(Path, double, Color)>[];

  @override
  bool hitTest(Offset position) => faces.any((f) => f.$1.contains(position));

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = false;
    for (final face in faces) {
      canvas.drawPath(face.$1, paint..color = face.$3);
    }
  }

  @override
  bool shouldRepaint(Ring old) => old.tilt != tilt || old.side != side;
}
