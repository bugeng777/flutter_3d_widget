import 'dart:math' as math;
import 'dart:ui';

/// The key light is aimed at the origin. Coordinates are camera-relative:
/// X right, Y up, Z toward the viewer. Angles are in degrees.
enum LightShape { sun, point, spot, area }

/// Immutable settings for a small, stylized lighting rig. Intensities are
/// relative artistic controls, not physical photometric units.
class SpatialLights {
  const SpatialLights({
    this.shape = LightShape.sun,
    this.tint = const Color(0xffffffff),
    this.rimTint = const Color(0xff75cbff),
    this.power = .76,
    this.azimuth = -38,
    this.elevation = 32,
    this.distance = 5,
    this.cone = 46,
    this.softness = .4,
    this.width = 4,
    this.temperature = 6500,
    this.exposure = 0,
    this.ambient = .19,
    this.fill = .26,
    this.rim = .45,
    this.shine = .16,
    this.roughness = .48,
    this.emission = .65,
    this.shadow = .6,
  });
  final LightShape shape;
  final Color tint, rimTint;
  final double power, azimuth, elevation, distance, cone, softness, width;
  final double temperature, exposure, ambient, fill, rim;
  final double shine, roughness, emission, shadow;

  SpatialLights copyWith({
    LightShape? shape,
    Color? tint,
    Color? rimTint,
    double? power,
    double? azimuth,
    double? elevation,
    double? distance,
    double? cone,
    double? softness,
    double? width,
    double? temperature,
    double? exposure,
    double? ambient,
    double? fill,
    double? rim,
    double? shine,
    double? roughness,
    double? emission,
    double? shadow,
  }) => SpatialLights(
    shape: shape ?? this.shape,
    tint: tint ?? this.tint,
    rimTint: rimTint ?? this.rimTint,
    power: power ?? this.power,
    azimuth: azimuth ?? this.azimuth,
    elevation: elevation ?? this.elevation,
    distance: distance ?? this.distance,
    cone: cone ?? this.cone,
    softness: softness ?? this.softness,
    width: width ?? this.width,
    temperature: temperature ?? this.temperature,
    exposure: exposure ?? this.exposure,
    ambient: ambient ?? this.ambient,
    fill: fill ?? this.fill,
    rim: rim ?? this.rim,
    shine: shine ?? this.shine,
    roughness: roughness ?? this.roughness,
    emission: emission ?? this.emission,
    shadow: shadow ?? this.shadow,
  );

  Map<String, Object> toJson() => {
    'shape': shape.name,
    'tint': tint.toARGB32(),
    'rimTint': rimTint.toARGB32(),
    'power': power,
    'azimuth': azimuth,
    'elevation': elevation,
    'distance': distance,
    'cone': cone,
    'softness': softness,
    'width': width,
    'temperature': temperature,
    'exposure': exposure,
    'ambient': ambient,
    'fill': fill,
    'rim': rim,
    'shine': shine,
    'roughness': roughness,
    'emission': emission,
    'shadow': shadow,
  };
}

/// Precomputes directions and color once per rig update. The area light
/// samples a square emitter. No occlusion rays or scene shadow maps.
class SpatialLighting {
  SpatialLighting(this.lights) {
    final a = lights.azimuth * math.pi / 180,
        b = lights.elevation * math.pi / 180;
    final sa = math.sin(a),
        ca = math.cos(a),
        sb = math.sin(b),
        cb = math.cos(b);
    dx = sa * cb;
    dy = sb;
    dz = ca * cb;
    final half = lights.cone * math.pi / 360;
    outer = math.cos(half);
    inner = math.cos(half * (1 - lights.softness));
    gain = math.pow(2, lights.exposure).toDouble();
    // Artistic warm/neutral/cool interpolation, not a black-body spectrum.
    final warmth = ((6500 - lights.temperature) / 4500).clamp(-1.0, 1.0);
    red = lights.tint.r * (1 + .65 * math.min(0.0, warmth));
    green = lights.tint.g * (1 - .39 * warmth.abs());
    blue = lights.tint.b * (1 - .84 * math.max(0.0, warmth));
    if (lights.shape == LightShape.area) {
      final r = lights.width * .29;
      for (final u in [-r, r]) {
        for (final v in [-r, r]) {
          sources.add((
            dx * lights.distance + u * ca - v * sa * sb,
            dy * lights.distance + v * cb,
            dz * lights.distance - u * sa - v * ca * sb,
          ));
        }
      }
    } else {
      final d = lights.shape == LightShape.sun ? 1.0 : lights.distance;
      sources.add((dx * d, dy * d, dz * d));
    }
    gloss = 4 + 100 * math.pow(1 - lights.roughness, 2).toDouble();
  }
  final SpatialLights lights;
  final sources = <(double, double, double)>[];
  late final double dx, dy, dz, outer, inner, gain, red, green, blue, gloss;

  /// Shade a surface with a unit normal. Returns an opaque ARGB vertex color.
  int shade(
    Color base,
    double x,
    double y,
    double z,
    double nx,
    double ny,
    double nz, {
    bool emissive = false,
  }) {
    final l = lights;
    double direct = 0, highlight = 0;
    for (final (sx, sy, sz) in sources) {
      double lx = sx, ly = sy, lz = sz, weight = 1;
      if (l.shape != LightShape.sun) {
        lx -= x;
        ly -= y;
        lz -= z;
        final d2 = lx * lx + ly * ly + lz * lz;
        final inv = 1 / math.sqrt(math.max(d2, 1e-9));
        lx *= inv;
        ly *= inv;
        lz *= inv;
        weight = 25 / (1 + d2);
        if (l.shape == LightShape.spot) {
          final t =
              ((lx * dx + ly * dy + lz * dz - outer) /
                      math.max(inner - outer, 1e-7))
                  .clamp(0.0, 1.0);
          weight *= t * t * (3 - 2 * t);
        }
      }
      final diffuse = nx * lx + ny * ly + nz * lz;
      if (diffuse <= 0 || weight <= 0) continue;
      direct += diffuse * weight;
      if (l.shine == 0) continue;
      final h = (diffuse + nz) / math.sqrt(math.max(2 + 2 * lz, 1e-8));
      highlight += weight * math.pow(h.clamp(0.0, 1.0), gloss);
    }
    final intensity = l.power / sources.length;
    final fill = math.max(0.0, -nx * dx + ny * .25 + nz * .56);
    final indirect = l.ambient + l.fill * fill + (emissive ? l.emission : 0);
    final edge = l.rim * (1 - nz) * (1 - nz);
    int channel(double albedo, double tint, double rim) {
      final value =
          (albedo * (indirect + direct * intensity * tint) +
              highlight * l.shine * tint * intensity +
              edge * rim) *
          gain;
      return (255 * value.clamp(0.0, 1.0)).round();
    }

    return 0xff000000 |
        (channel(base.r, red, l.rimTint.r) << 16) |
        (channel(base.g, green, l.rimTint.g) << 8) |
        channel(base.b, blue, l.rimTint.b);
  }
}
