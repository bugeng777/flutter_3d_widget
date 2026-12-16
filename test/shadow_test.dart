import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_3d_widget/src/projection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final mesh = SpatialMesh(
    ByteData.sublistView(File('tool/lab/assets/squirrel.glb').readAsBytesSync()),
    normalize: true,
  );
  const scene = SpatialScene(
    pitch: 18,
    zoom: .735,
    animation: 'clip:Acorn',
    lights: SpatialLights(azimuth: -35, elevation: 62, shadow: .32),
  );
  final light = SpatialLighting(scene.lights);
  final geometry = Projection(mesh, scene, 300, -.21, 0, 0);
  test('ground mask follows light, pose and visibility', () {
    final mask = geometry.groundShadow(scene, light);
    expect(mask.length, mesh.triangles.length * 6);
    final opposite = geometry.groundShadow(
      scene,
      SpatialLighting(scene.lights.copyWith(azimuth: 35)),
    );
    expect(mask.first, greaterThan(opposite.first));
    final moving = Projection(mesh, scene, 300, -.21, 0, .19);
    expect(moving.groundShadow(scene, light), isNot(orderedEquals(mask)));
    final hidden = geometry.groundShadow(
      scene.copyWith(hidden: {'Shell'}),
      light,
    );
    final clear = geometry.groundShadow(
      scene.copyWith(colors: {'Shell': 0}),
      light,
    );
    expect(hidden.length, lessThan(mask.length));
    expect(clear, orderedEquals(hidden));
  });
  testWidgets(
    'switch removes shadow pixels and shadow never intercepts touches',
    (tester) async {
      await tester.runAsync(() async {
        Future<ByteData> paint(bool enabled) async {
          final recorder = ui.PictureRecorder();
          SpatialPainter(
            geometry,
            scene,
            lightingEnabled: false,
            shadowEnabled: enabled,
            shadowMode: SpatialShadowMode.projected,
          ).paint(ui.Canvas(recorder), const ui.Size.square(300));
          final picture = recorder.endRecording();
          final image = await picture.toImage(300, 300);
          final data = await image.toByteData();
          image.dispose();
          picture.dispose();
          return data!;
        }

        final on = await paint(true), off = await paint(false);
        int count = 0;
        for (int y = 0; y < 300; y++) {
          for (int x = 0; x < 300; x++) {
            final index = (y * 300 + x) * 4 + 3;
            if (off.getUint8(index) == 0 && on.getUint8(index) > 30) {
              expect(on.getUint8(index), lessThanOrEqualTo(84));
              if (geometry.pick(ui.Offset(x + .5, y + .5), scene) == null) {
                count++;
              }
            }
          }
        }
        expect(count, greaterThan(100));
      });
    },
  );
}
