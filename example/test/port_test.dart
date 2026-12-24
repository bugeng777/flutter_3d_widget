import 'package:flutter/services.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Sky Dock crew and machinery move and return to their starting poses',
    () async {
      final mesh = SpatialMesh(await rootBundle.load('assets/mooring.glb'));
      final duration = mesh.clips['Signal']!;
      final start = mesh.pose('Signal', 0);
      final mid = mesh.pose('Signal', duration * .25);
      final end = mesh.pose('Signal', duration);
      double distance(int i, List<(double, double, double)> pose) {
        final (x, y, z) = start[i];
        final (a, b, c) = pose[i];
        return (x - a).abs() + (y - b).abs() + (z - c).abs();
      }

      for (final name in [
        'Pilot',
        'Rigger',
        'Lookout',
        'Tram',
        'Vane',
        'Envelope',
      ]) {
        final vertices = mesh.triangles
            .where((face) => face.$6.startsWith(name))
            .map((face) => face.$1);
        expect(
          vertices.any((i) => distance(i, mid) > .05),
          isTrue,
          reason: name,
        );
      }
      for (var i = 0; i < start.length; i++) {
        expect(
          distance(i, end),
          lessThan(.0001),
          reason: 'Loop seam at vertex $i',
        );
      }
    },
  );
}
