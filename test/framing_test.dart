import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_3d_widget/src/projection.dart';
import 'package:flutter_test/flutter_test.dart';

SpatialMesh load(String path) => SpatialMesh(
  ByteData.sublistView(File(path).readAsBytesSync()),
  normalize: true,
);

void main() {
  test('framing contains animated and static meshes across camera poses', () {
    for (final path in [
      'example/assets/echo.glb',
      'example/assets/prism.glb',
      'example/assets/mooring.glb',
      'tool/lab/assets/orbit.glb',
    ]) {
      final mesh = load(path);
      for (final pitch in [-60.0, 18.0, 50.0, 60.0]) {
        for (final perspective in [true, false]) {
          for (int i = 0; i < 6; i++) {
            final scene = SpatialScene(
              pitch: pitch,
              zoom: i.isOdd ? 2 : .9,
              perspective: perspective,
              animation: path.contains('orbit') ? 'none' : 'clip:Signal',
            );
            final p = Projection(
              mesh,
              scene,
              300,
              i * math.pi / 3,
              0,
              i / 6,
              keepInFrame: true,
            );
            expect(p.positions, isNotEmpty);
            final radius =
                p.positions.fold<double>(
                  0,
                  (r, x) => math.max(r, (x - 150).abs()),
                ) *
                p.frameScale;
            expect(radius, lessThanOrEqualTo(144.001));
          }
        }
      }
    }
  });
  testWidgets('steep camera restores clipped pixels with matching hit tests', (
    tester,
  ) async {
    final mesh = load('example/assets/echo.glb');
    const scene = SpatialScene(pitch: 52, zoom: 1.25, animation: 'clip:Signal');
    final original = Projection(mesh, scene, 300, -.3, 0, .3);
    final fitted = Projection(mesh, scene, 300, -.3, 0, .3, keepInFrame: true);
    expect(original.frameScale, 1);
    expect(original.positions.any((x) => x > 300), isTrue);
    expect(fitted.frameScale, lessThan(1));
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      SpatialPainter(
        fitted,
        scene,
        lightingEnabled: false,
        shadowEnabled: false,
        shadowMode: SpatialShadowMode.blob,
      ).paint(ui.Canvas(recorder), const ui.Size.square(300));
      final picture = recorder.endRecording();
      final image = await picture.toImage(300, 300);
      final data = (await image.toByteData())!;
      image.dispose();
      picture.dispose();
      int restored = 0;
      for (int y = 0; y < 300; y += 2) {
        for (int x = 0; x < 300; x += 2) {
          final point = ui.Offset(x + .5, y + .5);
          final opaque = data.getUint8(4 * (y * 300 + x) + 3) > 200;
          if (x < 5 || x > 294 || y < 5 || y > 294) expect(opaque, isFalse);
          if (!opaque || y < 150 + 150 * fitted.frameScale) continue;
          final hit = fitted.pick(point, scene);
          if (hit != null) restored++;
        }
      }
      expect(restored, greaterThan(30));
      expect(fitted.pick(const ui.Offset(1, 1), scene), isNull);
    });
  });
}
