import 'package:flutter/services.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (name, count) in [('pelican', 19128), ('pelican_high', 177860)]) {
    test('$name has a seamless cycling and wind animation', () async {
      final mesh = SpatialMesh(await rootBundle.load('assets/$name.glb'));
      expect(mesh.triangles, hasLength(count));
      expect(mesh.clips, {'Ride': 2.0});
      final start = mesh.pose('Ride', 0);
      final middle = mesh.pose('Ride', .135);
      final end = mesh.pose('Ride', 2);
      for (final node in [
        'Crest',
        'Tail',
        'Spoke',
        'Webbed toe',
        'Mic barrel',
        'Silk',
      ]) {
        final index = mesh.triangles.firstWhere((t) => t.$6 == node).$1;
        final (x, y, z) = start[index];
        double offset((double, double, double) p) =>
            (p.$1 - x).abs() + (p.$2 - y).abs() + (p.$3 - z).abs();
        expect(offset(middle[index]), greaterThan(.0001), reason: node);
        expect(offset(end[index]), lessThan(.0001), reason: node);
      }
    });
  }
}
