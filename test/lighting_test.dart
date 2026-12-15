import 'dart:ui';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const base = SpatialLights(
    azimuth: 0,
    elevation: 0,
    power: .4,
    ambient: 0,
    fill: 0,
    shine: 0,
    rim: 0,
  );
  int sample(
    SpatialLights l, {
    double x = 0,
    double z = 0,
    bool glow = false,
  }) =>
      SpatialLighting(
        l,
      ).shade(const Color(0xffffffff), x, 0, z, 0, 0, 1, emissive: glow) &
      0xffffff;
  test('key angle, exposure and emission', () {
    expect(sample(base), 0x666666);
    expect(sample(base.copyWith(azimuth: 180)), 0);
    expect(sample(base.copyWith(exposure: 1)), 0xcccccc);
    expect(sample(base.copyWith(power: 0), glow: true), greaterThan(0));
    expect(sample(base.copyWith(power: 0)), 0);
  });
  test('local falloff, spotlight cutoff and area spread', () {
    final point = base.copyWith(shape: LightShape.point);
    expect(sample(point, z: 1), greaterThan(sample(point, z: -1)));
    expect(sample(point, z: 5), 0);
    final spot = point.copyWith(shape: LightShape.spot, cone: 30);
    expect(sample(spot, x: 3), 0);
    expect(sample(spot), sample(point));
    final area = point.copyWith(shape: LightShape.area);
    expect(sample(area), greaterThan(sample(area.copyWith(width: 9))));
  });
}
