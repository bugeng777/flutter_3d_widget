import 'dart:convert';
import 'package:flutter_3d_widget/lighting.dart';
import 'package:flutter_3d_widget/scene.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('named scene round trips through JSON with all override types', () {
    final scene = const SpatialScene(
      id: 'droid',
      yaw: -179.5,
      pitch: 60,
      zoom: .5,
      perspective: true,
      fov: 75,
      animation: 'float',
      speed: 3,
      lights: SpatialLights(shape: LightShape.spot, power: 1.24),
    ).copyWith(colors: {'trim': 0xff0044ff}, hidden: {'visor', 'arm'});
    final decoded = SpatialScene.fromJson(jsonDecode(jsonEncode(scene)));
    expect(decoded.toJson(), scene.toJson());
    expect(decoded.hidden, {'arm', 'visor'});
    expect(decoded.id, 'droid');
    expect(decoded.lights.shape, LightShape.spot);
    expect(() => decoded.patch({'id': 'orbit'}), throwsFormatException);
  });

  test('old light-only JSON supports import and incremental updates', () {
    const rig = SpatialLights(
      shape: LightShape.area,
      width: 6,
      temperature: 3300,
    );
    final scene = SpatialScene.fromJson(rig.toJson());
    expect(scene.lights.toJson(), rig.toJson());
    final next = scene.copyWith(animation: 'spin').patch({'temperature': 6400});
    expect(next.animation, 'spin');
    expect(next.lights.width, 6);
    expect(next.lights.temperature, 6400);
  });

  test('light and material patches merge atomically, hidden replaces', () {
    final original = const SpatialScene().copyWith(
      colors: {'trim': 1, 'shell': 2},
      hidden: {'eyes'},
    );
    final next = original.patch({
      'lights': {'rim': .2},
      'colors': {'trim': null, 'base': 3},
      'hidden': ['lamp'],
    });
    expect(next.lights.rim, .2);
    expect(next.lights.tint, original.lights.tint);
    expect(next.colors, {'shell': 2, 'base': 3});
    expect(next.hidden, {'lamp'});
    expect(original.hidden, {'eyes'});
    expect(original.colors, {'trim': 1, 'shell': 2});
    expect(next.patch({'hidden': []}).hidden, isEmpty);
    expect(next.patch({'zoom': 1.3}).colors, same(next.colors));
    expect(next.patch({}), same(next));
  });

  test('caller and serialized data cannot mutate a live scene', () {
    final colors = {'trim': 3};
    final hidden = {'eyes'};
    final scene = const SpatialScene().copyWith(colors: colors, hidden: hidden);
    colors.clear();
    hidden.clear();
    final json = scene.toJson();
    (json['colors'] as Map).clear();
    (json['hidden'] as List).clear();
    expect(scene.hidden, {'eyes'});
    expect(scene.colors, {'trim': 3});
    expect(() => scene.colors.clear(), throwsUnsupportedError);
    expect(() => scene.hidden.clear(), throwsUnsupportedError);
  });

  test('invalid patches never partially change the original', () {
    const original = SpatialScene();
    for (final change in <Map<String, dynamic>>[
      {'version': 2},
      {'version': 1.0},
      {'id': ' '},
      {'typo': 1},
      {'yaw': 181},
      {'pitch': -61},
      {'zoom': double.infinity},
      {'fov': 19},
      {'speed': .24},
      {'yaw': null},
      {'perspective': 'true'},
      {'animation': 'dance'},
      {
        'lights': {'shape': 'lamp'},
      },
      {
        'lights': {'speed': 4},
      },
      {
        'lights': {'temperature': double.nan},
      },
      {
        'lights': {'width': -1},
      },
      {
        'colors': {'trim': 0x100000000},
      },
      {
        'colors': {'trim': -1},
      },
      {
        'hidden': [1],
      },
      {
        'hidden': [' '],
      },
      {'hidden': null},
      {
        'zoom': 2,
        'lights': {'tint': '#fff'},
      },
      {'lights': 3},
    ]) {
      expect(
        () => original.patch(change),
        throwsFormatException,
        reason: '$change',
      );
    }
    expect(original.zoom, 1);
  });
}
