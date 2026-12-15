import 'dart:ui' show Color;

import 'lighting.dart';

/// A single named model's view, motion, lights and material overrides.
///
/// Use [copyWith] for typed changes or [patch] for untrusted partial JSON.
/// Angles are degrees. The initial model asset is supplied by the host.
final class SpatialScene {
  const SpatialScene({
    this.id = 'orbit',
    this.lights = const SpatialLights(),
    this.yaw = 0,
    this.pitch = 0,
    this.zoom = 1,
    this.perspective = false,
    this.fov = 38,
    this.animation = 'none',
    this.speed = 1,
    this.paused = false,
    this.progress = 0,
  }) : colors = const {},
       hidden = const {},
       assert(id != ''),
       assert(yaw >= -180 && yaw <= 180),
       assert(pitch >= -60 && pitch <= 60),
       assert(zoom >= .5 && zoom <= 2),
       assert(fov >= 20 && fov <= 75),
       assert(progress >= 0 && progress <= 1),
       assert(speed >= .25 && speed <= 3);

  SpatialScene._({
    required this.id,
    required this.lights,
    required this.yaw,
    required this.pitch,
    required this.zoom,
    required this.perspective,
    required this.fov,
    required this.animation,
    required this.speed,
    required this.paused,
    required this.progress,
    required this.colors,
    required this.hidden,
  });

  static const version = 1;
  static const animations = ['none', 'spin', 'float', 'sway'];
  final String id;
  final SpatialLights lights;
  final double yaw, pitch, zoom, fov, speed;
  final bool perspective, paused;
  final double progress;
  String? get clip =>
      animation.startsWith('clip:') ? animation.substring(5) : null;
  final String animation;
  final Map<String, int> colors;
  final Set<String> hidden;

  SpatialScene copyWith({
    SpatialLights? lights,
    double? yaw,
    double? pitch,
    double? zoom,
    bool? perspective,
    double? fov,
    String? animation,
    double? speed,
    bool? paused,
    double? progress,
    Map<String, int>? colors,
    Set<String>? hidden,
  }) {
    if (colors != null) {
      for (final entry in colors.entries) {
        _name(entry.key, 'colors');
        _argb(entry.value, 'colors.${entry.key}');
      }
    }
    if (hidden != null) {
      for (final key in hidden) {
        _name(key, 'hidden');
      }
    }
    return SpatialScene._(
      id: id,
      lights: lights ?? this.lights,
      yaw: _number(yaw ?? this.yaw, 'yaw', -180, 180),
      pitch: _number(pitch ?? this.pitch, 'pitch', -60, 60),
      zoom: _number(zoom ?? this.zoom, 'zoom', .5, 2),
      perspective: perspective ?? this.perspective,
      fov: _number(fov ?? this.fov, 'fov', 20, 75),
      animation: _animation(animation ?? this.animation),
      paused: paused ?? this.paused,
      progress: _number(progress ?? this.progress, 'progress', 0, 1),
      speed: _number(speed ?? this.speed, 'speed', .25, 3),
      colors: colors == null ? this.colors : Map.unmodifiable(colors),
      hidden: hidden == null ? this.hidden : Set.unmodifiable(hidden),
    );
  }

  Map<String, Object> toJson() => {
    'version': version,
    'id': id,
    'yaw': yaw,
    'pitch': pitch,
    'zoom': zoom,
    'perspective': perspective,
    'fov': fov,
    'animation': animation,
    'speed': speed,
    'progress': progress,
    'paused': paused,
    'lights': lights.toJson(),
    'colors': {...colors},
    'hidden': hidden.toList()..sort(),
  };

  factory SpatialScene.fromJson(Map<String, dynamic> input) {
    final id = input.containsKey('id') ? _name(input['id'], 'id') : 'orbit';
    return SpatialScene(id: id).patch(input);
  }

  /// Omitted fields survive. Hidden is a replacement list. A null color
  /// removes that specific override. A patch cannot change model identity.
  SpatialScene patch(Map<String, dynamic> change) {
    if (change.isEmpty) return this;
    final lightFields = lights.toJson();
    if (change.keys.every(lightFields.containsKey)) {
      return copyWith(lights: _lights({...lightFields, ...change}));
    }
    final fields = toJson();
    _known(change, fields, 'scene');
    if (change.containsKey('version') &&
        (change['version'] is! int || change['version'] != version)) {
      throw const FormatException('version 仅支持整数 1');
    }
    if (change.containsKey('id') && change['id'] != id) {
      throw FormatException('id 必须为 $id');
    }
    Map<String, int>? nextColors;
    if (change.containsKey('colors')) {
      nextColors = {...colors};
      final overrides = _object(change['colors'], 'colors');
      for (final entry in overrides.entries) {
        final key = _name(entry.key, 'colors');
        if (entry.value == null) {
          nextColors.remove(key);
        } else {
          nextColors[key] = _argb(entry.value, 'colors.$key');
        }
      }
    }
    Set<String>? nextHidden;
    if (change.containsKey('hidden')) {
      final keys = change['hidden'];
      if (keys is! List) throw const FormatException('hidden 应为材质名称数组');
      nextHidden = {for (final key in keys) _name(key, 'hidden')};
    }
    SpatialLights? nextLights;
    if (change.containsKey('lights')) {
      final patch = _object(change['lights'], 'lights');
      _known(patch, lightFields, 'lights');
      nextLights = _lights({...lightFields, ...patch});
    }
    final view = {...fields, ...change};
    final paused = view['paused'];
    if (paused is! bool) throw const FormatException('paused 应为布尔值');
    final perspective = view['perspective'];
    if (perspective is! bool) throw const FormatException('perspective 应为布尔值');
    return copyWith(
      yaw: _number(view['yaw'], 'yaw', -180, 180),
      pitch: _number(view['pitch'], 'pitch', -60, 60),
      zoom: _number(view['zoom'], 'zoom', .5, 2),
      perspective: perspective,
      fov: _number(view['fov'], 'fov', 20, 75),
      animation: _animation(view['animation']),
      paused: paused,
      progress: _number(view['progress'], 'progress', 0, 1),
      speed: _number(view['speed'], 'speed', .25, 3),
      colors: nextColors,
      hidden: nextHidden,
      lights: nextLights,
    );
  }
}

String _animation(Object? value) {
  if (value is String &&
      value.startsWith('clip:') &&
      value.substring(5).trim().isNotEmpty) {
    return value;
  }
  if (value is! String || !SpatialScene.animations.contains(value)) {
    throw FormatException('animation 可选 ${SpatialScene.animations.join(", ")}');
  }
  return value;
}

String _name(Object? value, String field) {
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('$field 名称不能为空');
  }
  return value;
}

Map<String, dynamic> _object(Object? value, String field) {
  if (value is! Map || value.keys.any((k) => k is! String)) {
    throw FormatException('$field 应为 JSON 对象');
  }
  return Map<String, dynamic>.from(value);
}

void _known(
  Map<String, dynamic> data,
  Map<String, Object> fields,
  String prefix,
) {
  for (final key in data.keys) {
    if (!fields.containsKey(key)) throw FormatException('未知字段 $prefix.$key');
  }
}

double _number(Object? value, String field, double min, double max) {
  if (value is! num || !value.isFinite || value < min || value > max) {
    throw FormatException('$field 必须在 $min 到 $max 之间');
  }
  return value.toDouble();
}

int _argb(Object? value, String field) {
  if (value is! int || value < 0 || value > 0xffffffff) {
    throw FormatException('$field 应为无符号 32 位 ARGB 整数');
  }
  return value;
}

SpatialLights _lights(Map<String, dynamic> data) {
  final shape = data['shape'];
  if (shape is! String || !LightShape.values.asNameMap().containsKey(shape)) {
    throw const FormatException('lights.shape 可选 sun, point, spot, area');
  }
  double read(String key, double min, double max) =>
      _number(data[key], 'lights.$key', min, max);
  return SpatialLights(
    shape: LightShape.values.byName(shape),
    tint: Color(_argb(data['tint'], 'lights.tint')),
    rimTint: Color(_argb(data['rimTint'], 'lights.rimTint')),
    power: read('power', 0, 3),
    azimuth: read('azimuth', -180, 180),
    elevation: read('elevation', -90, 90),
    distance: read('distance', 1, 10),
    cone: read('cone', 5, 130),
    softness: read('softness', 0, 1),
    width: read('width', .1, 10),
    temperature: read('temperature', 2000, 11000),
    exposure: read('exposure', -3, 3),
    ambient: read('ambient', 0, 1),
    fill: read('fill', 0, 1.5),
    rim: read('rim', 0, 2),
    shine: read('shine', 0, 1.5),
    roughness: read('roughness', 0, 1),
    emission: read('emission', 0, 2),
    shadow: read('shadow', 0, 1),
  );
}
