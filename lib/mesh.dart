import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter/rendering.dart' show Color, Matrix4;

typedef _Map = Map<String, dynamic>;

/// A flat-color triangle snapshot of the default scene of a GLB 2.0.
///
/// The last two fields of a triangle are material and node identifiers.
/// See docs/mesh.md for supported features and limitations.
class SpatialMesh {
  /// Loads a GLB once. Keep the result to share it across views.
  /// For assets provided by another package, pass its name as [package].
  static Future<SpatialMesh> loadAsset(
    String path, {
    AssetBundle? bundle,
    String? package,
    bool normalize = true,
  }) async {
    final key = package == null ? path : 'packages/$package/$path';
    return decode(await (bundle ?? rootBundle).load(key), normalize: normalize);
  }

  /// Decodes off the UI isolate on native platforms. The synchronous
  /// constructor defaults to original coordinates for backwards compatibility.
  static Future<SpatialMesh> decode(ByteData data, {bool normalize = true}) =>
      compute(_decodeMesh, (data, normalize), debugLabel: 'SpatialMesh.decode');

  final points = <(double, double, double)>[];
  final triangles = <(int, int, int, Color, String, String)>[];
  final emitters = <String>{};

  /// Lowest bind-pose vertex. Animated poses keep the same receiving plane.
  late final double groundY = points.map((p) => p.$2).reduce(math.min);

  final _durations = <String, double>{};
  late final Map<String, double> clips = Map.unmodifiable(_durations);
  final _tracks = <String, Map<int, List<_Track>>>{};
  final _nodes = <_Node>[];
  final _vertices = <(double, double, double)>[];
  Matrix4 _fitMatrix = Matrix4.identity();

  /// Sample a clip in seconds. Outside its time range the end pose is held.
  /// The returned vertices use the same indices as [points].
  List<(double, double, double)> pose(String name, double seconds) {
    final clip = _tracks[name];
    if (clip == null) {
      throw ArgumentError.value(name, 'name', 'Unknown GLB clip');
    }
    if (!seconds.isFinite) throw ArgumentError.value(seconds, 'seconds');
    final worlds = <int, Matrix4>{};
    final result = List.of(points, growable: false);
    // Unanimated branches already have their bind-pose world positions.
    final moving = <int>{};
    for (final node in _nodes) {
      final channels = clip[node.id];
      final local = channels == null
          ? node.local
          : _local({
              ...node.bind,
              for (final track in channels) track.path: track.sample(seconds),
            });
      final parent = node.parent == null ? _fitMatrix : worlds[node.parent]!;
      final world = parent * local as Matrix4;
      worlds[node.id] = world;
      if (channels == null && !moving.contains(node.parent)) continue;
      moving.add(node.id);
      final m = world.storage;
      for (var i = node.start; i < node.end; i++) {
        final (x, y, z) = _vertices[i];
        double axis(int j) =>
            m[j] * x + m[j + 4] * y + m[j + 8] * z + m[j + 12];
        result[i] = (axis(0), axis(1), axis(2));
      }
    }
    return result;
  }

  SpatialMesh(ByteData bytes, {bool normalize = false}) {
    try {
      _Reader(bytes, this).read();
      if (normalize) _fit();
    } on TypeError {
      throw const FormatException('Invalid GLB field type or missing field');
    } on RangeError {
      throw const FormatException('GLB index or byte range out of bounds');
    }
  }

  void _fit() {
    var (x0, y0, z0) = points.first;
    var (x1, y1, z1) = points.first;
    for (final (x, y, z) in points) {
      x0 = math.min(x0, x);
      y0 = math.min(y0, y);
      z0 = math.min(z0, z);
      x1 = math.max(x1, x);
      y1 = math.max(y1, y);
      z1 = math.max(z1, z);
    }
    final size = math.max(x1 - x0, math.max(y1 - y0, z1 - z0));
    _check(size > 0 && size.isFinite, 'Invalid mesh extent');
    final factor = 5 / size;
    _fitMatrix = Matrix4.diagonal3Values(factor, factor, factor)
      ..setTranslationRaw(
        -(x0 + x1) * factor / 2,
        .4 - (y0 + y1) * factor / 2,
        -(z0 + z1) * factor / 2,
      );
    for (var i = 0; i < points.length; i++) {
      final (x, y, z) = points[i];
      points[i] = (
        ((x - x0) / size - (x1 - x0) / size / 2) * 5,
        ((y - y0) / size - (y1 - y0) / size / 2) * 5 + .4,
        ((z - z0) / size - (z1 - z0) / size / 2) * 5,
      );
    }
  }
}

void _check(bool ok, String why) {
  if (!ok) throw FormatException(why);
}

List<double> _vector(dynamic raw, List<double> fallback) {
  if (raw == null) return fallback;
  final v = (raw as List).cast<num>().map((n) => n.toDouble()).toList();
  _check(
    v.length == fallback.length && v.every((n) => n.isFinite),
    'Invalid transform or material vector',
  );
  return v;
}

Matrix4 _local(_Map node) {
  if (node.containsKey('matrix')) {
    _check(
      !['rotation', 'translation', 'scale'].any(node.containsKey),
      'Mixed matrix and TRS',
    );
    final m = _vector(node['matrix'], Matrix4.identity().storage);
    _check(
      m[3] == 0 && m[7] == 0 && m[11] == 0 && m[15] == 1,
      'Invalid affine matrix',
    );
    return Matrix4.fromList(m);
  }
  final [tx, ty, tz] = _vector(node['translation'], [0, 0, 0]);
  final [sx, sy, sz] = _vector(node['scale'], [1, 1, 1]);
  final [x, y, z, w] = _vector(node['rotation'], [0, 0, 0, 1]);
  _check(
    (x * x + y * y + z * z + w * w - 1).abs() < .001,
    'Invalid node quaternion',
  );
  // glTF quaternions are XYZW. Each column of R is scaled by its own axis.
  return Matrix4(
    (1 - 2 * (y * y + z * z)) * sx,
    2 * (x * y + w * z) * sx,
    2 * (x * z - w * y) * sx,
    0,
    2 * (x * y - w * z) * sy,
    (1 - 2 * (x * x + z * z)) * sy,
    2 * (y * z + w * x) * sy,
    0,
    2 * (x * z + w * y) * sz,
    2 * (y * z - w * x) * sz,
    (1 - 2 * (x * x + y * y)) * sz,
    0,
    tx,
    ty,
    tz,
    1,
  );
}

List<String> _names(List items, String prefix) {
  final used = <String>{};
  return List.generate(items.length, (i) {
    final raw = (items[i]['name'] as String?)?.trim();
    var id = raw == null || raw.isEmpty ? '$prefix-$i' : raw;
    while (!used.add(id)) {
      id = '$id#$i';
    }
    return id;
  });
}

class _Node {
  _Node(this.id, this.parent, this.start, this.end, this.local, this.bind);
  final int id, start, end;
  final int? parent;
  final Matrix4 local;
  final _Map bind;
}

class _Track {
  _Track(this.path, this.step, this.times, this.values);
  final String path;
  final bool step;
  final List<double> times;
  final List<List<double>> values;
  List<double> sample(double t) {
    if (t <= times.first) return values.first;
    if (t >= times.last) return values.last;
    int lo = 0, hi = times.length - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) ~/ 2;
      if (times[mid] <= t) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final a = values[lo], b = values[hi];
    if (step) return a;
    final u = (t - times[lo]) / (times[hi] - times[lo]);
    double left = 1 - u, right = u;
    if (path == 'rotation') {
      double dot = 0;
      for (int i = 0; i < 4; i++) {
        dot += a[i] * b[i];
      }
      // q and -q represent the same pose. Choose the shorter arc and
      // use normalized linear interpolation near coincident endpoints.
      if (dot.abs() < .9995) {
        final angle = math.acos(dot.abs());
        left = math.sin((1 - u) * angle) / math.sin(angle);
        right = math.sin(u * angle) / math.sin(angle);
      }
      if (dot < 0) right = -right;
    }
    final result = List<double>.generate(
      a.length,
      (i) => left * a[i] + right * b[i],
    );
    if (path == 'rotation') {
      final length = math.sqrt(result.fold<double>(0, (sum, v) => sum + v * v));
      for (int i = 0; i < 4; i++) {
        result[i] /= length;
      }
    }
    return result;
  }
}

class _Reader {
  _Reader(this.bytes, this.out);
  final ByteData bytes;
  final SpatialMesh out;
  late final _Map doc;
  late final int bin, capacity;
  late final List<String> materialNames;
  int word(int i) => bytes.getUint32(i, Endian.little);

  void read() {
    _check(
      word(0) == 0x46546c67 && word(4) == 2 && word(8) == bytes.lengthInBytes,
      'Invalid GLB header',
    );
    final n = word(12);
    _check(
      n % 4 == 0 && n + 28 <= bytes.lengthInBytes && word(16) == 0x4e4f534a,
      'Invalid JSON chunk',
    );
    doc = jsonDecode(
      utf8.decode(bytes.buffer.asUint8List(bytes.offsetInBytes + 20, n)),
    );
    _check(doc['asset']['version'] == '2.0', 'Expected glTF 2.0');
    final length = word(20 + n);
    bin = 28 + n;
    _check(
      word(24 + n) == 0x004e4942 &&
          length % 4 == 0 &&
          bin + length <= bytes.lengthInBytes,
      'Invalid BIN chunk',
    );
    final buffer = doc['buffers'][0];
    capacity = buffer['byteLength'];
    _check(
      buffer['uri'] == null &&
          capacity > 0 &&
          capacity <= length &&
          length - capacity < 4,
      'Invalid embedded buffer',
    );
    materialNames = _names(doc['materials'] ?? [], 'material');
    final nodes = doc['nodes'] as List;
    final names = _names(nodes, 'node');
    final List roots;
    if (doc.containsKey('scenes')) {
      roots = doc['scenes'][doc['scene'] ?? 0]['nodes'] ?? [];
    } else {
      final children = {
        for (final node in nodes) ...(node['children'] as List? ?? []),
      };
      roots = [
        for (int i = 0; i < nodes.length; i++)
          if (!children.contains(i)) i,
      ];
    }
    _animations(nodes);
    final stack = <(int, Matrix4, int?)>[
      for (final i in roots.reversed) (i as int, Matrix4.identity(), null),
    ];
    final visited = <int>{};
    while (stack.isNotEmpty) {
      final (id, parent, parentId) = stack.removeLast();
      _check(visited.add(id), 'Repeated or cyclic glTF node');
      final _Map node = nodes[id];
      final local = _local(node);
      final world = parent * local as Matrix4;
      final start = out.points.length;
      if (node.containsKey('mesh')) {
        final primitives = doc['meshes'][node['mesh']]['primitives'] as List;
        final mirrored = world.determinant() < 0;
        for (final p in primitives) {
          _primitive(p, world.storage, names[id], mirrored);
        }
      }
      if (out._tracks.isNotEmpty) {
        out._nodes.add(
          _Node(id, parentId, start, out.points.length, local, {
            for (final field in ['translation', 'scale', 'rotation'])
              if (node.containsKey(field)) field: node[field],
          }),
        );
      }
      for (final child in (node['children'] as List? ?? []).reversed) {
        stack.add((child as int, world, id));
      }
    }
    _check(out.triangles.isNotEmpty, 'No triangle geometry in scene');
  }

  void _animations(List nodes) {
    final List animations = doc['animations'] ?? [];
    final names = _names(animations, 'animation');
    for (int i = 0; i < animations.length; i++) {
      final name = names[i];
      final _Map animation = animations[i];
      final tracks = <int, List<_Track>>{};
      double duration = 0;
      for (final channel in animation['channels'] as List) {
        final _Map sampler = animation['samplers'][channel['sampler']];
        final String mode = sampler['interpolation'] ?? 'LINEAR';
        final String path = channel['target']['path'];
        _check(
          mode == 'LINEAR' || mode == 'STEP',
          'Unsupported GLB interpolation: $mode',
        );
        _check(
          ['rotation', 'translation', 'scale'].contains(path),
          'Unsupported GLB channel: $path',
        );
        final int node = channel['target']['node'];
        _check(
          nodes[node]['matrix'] == null,
          'TRS channel targets a matrix node',
        );
        final input = _accessor(
          sampler['input'],
          positions: true,
          components: 1,
        );
        final width = path == 'rotation' ? 4 : 3;
        final output = _accessor(
          sampler['output'],
          positions: true,
          components: width,
        );
        _check(input.count == output.count, 'Mismatched GLB key counts');
        final times = <double>[], values = <List<double>>[];
        for (int k = 0; k < input.count; k++) {
          final time = bytes.getFloat32(
            input.offset + k * input.stride,
            Endian.little,
          );
          _check(
            time.isFinite && time >= 0 && (k == 0 || time > times.last),
            'Invalid GLB key times',
          );
          times.add(time);
          final v = List<double>.generate(
            width,
            (j) => bytes.getFloat32(
              output.offset + k * output.stride + j * 4,
              Endian.little,
            ),
          );
          _check(v.every((x) => x.isFinite), 'Invalid GLB animation output');
          if (width == 4) {
            final norm = v.fold<double>(0, (s, x) => s + x * x);
            _check((norm - 1).abs() < .001, 'Invalid animation quaternion');
          }
          values.add(v);
        }
        final channels = tracks.putIfAbsent(node, () => []);
        _check(!channels.any((t) => t.path == path), 'Duplicate GLB channel');
        channels.add(_Track(path, mode == 'STEP', times, values));
        duration = math.max(duration, times.last);
      }
      _check(tracks.isNotEmpty, 'Empty GLB animation');
      out._tracks[name] = tracks;
      out._durations[name] = duration;
    }
  }

  ({int count, int offset, int stride, int width}) _accessor(
    int id, {
    required bool positions,
    int components = 3,
  }) {
    final _Map a = doc['accessors'][id];
    _check(
      !a.containsKey('sparse') &&
          a['normalized'] != true &&
          a['type'] ==
              (positions && components > 1 ? 'VEC$components' : 'SCALAR'),
      'Unsupported accessor layout',
    );
    final component = a['componentType'];
    final width = positions
        ? (component == 5126 ? components * 4 : 0)
        : switch (component) {
            5121 => 1,
            5123 => 2,
            5125 => 4,
            _ => 0,
          };
    _check(width > 0, 'Expected float32 positions or unsigned indices');
    final _Map view = doc['bufferViews'][a['bufferView']];
    final int base = view['byteOffset'] ?? 0,
        offset = a['byteOffset'] ?? 0,
        length = view['byteLength'],
        count = a['count'],
        stride = view['byteStride'] ?? width;
    _check(
      view['buffer'] == 0 &&
          base >= 0 &&
          length > 0 &&
          length <= capacity - base &&
          count > 0 &&
          offset >= 0 &&
          stride >= width &&
          stride <= 252 &&
          offset <= length - width &&
          count - 1 <= (length - width - offset) ~/ stride,
      'Invalid accessor range',
    );
    return (
      count: count,
      offset: bin + base + offset,
      stride: stride,
      width: width,
    );
  }

  void _primitive(_Map p, Float64List m, String node, bool mirrored) {
    _check((p['mode'] ?? 4) == 4, 'Only TRIANGLES primitives are supported');
    final int? mat = p['material'];
    final _Map material = mat == null ? {} : doc['materials'][mat];
    final name = mat == null ? 'default' : materialNames[mat];
    final rgb = _vector(material['pbrMetallicRoughness']?['baseColorFactor'], [
      1,
      1,
      1,
      1,
    ]);
    _check(
      rgb.every((v) => v >= 0 && v <= 1),
      'Invalid material baseColorFactor',
    );
    int channel(int i) => (255 * math.pow(rgb[i], 1 / 2.2)).round();
    final color = Color.fromARGB(255, channel(0), channel(1), channel(2));
    if (material['name'] == 'glow' ||
        _vector(material['emissiveFactor'], [0, 0, 0]).any((v) => v > 0)) {
      out.emitters.add(name);
    }
    final pos = _accessor(p['attributes']['POSITION'], positions: true);
    final idx = p['indices'] == null
        ? null
        : _accessor(p['indices'], positions: false);
    final count = idx?.count ?? pos.count;
    _check(count % 3 == 0, 'Triangle count is not integral');
    final start = out.points.length;
    _check(
      pos.count <= 2000000 - start &&
          count ~/ 3 <= 1000000 - out.triangles.length,
      'Static mesh budget exceeded',
    );
    for (int i = 0; i < pos.count; i++) {
      final o = pos.offset + i * pos.stride;
      final x = bytes.getFloat32(o, Endian.little),
          y = bytes.getFloat32(o + 4, Endian.little),
          z = bytes.getFloat32(o + 8, Endian.little);
      double axis(int j) => m[j] * x + m[j + 4] * y + m[j + 8] * z + m[j + 12];
      final a = axis(0), b = axis(1), c = axis(2);
      _check(a.isFinite && b.isFinite && c.isFinite, 'Invalid vertex');
      if (out._tracks.isNotEmpty) out._vertices.add((x, y, z));
      out.points.add((a, b, c));
    }
    int index(int i) {
      if (idx == null) return start + i;
      final o = idx.offset + i * idx.stride;
      final value = switch (idx.width) {
        1 => bytes.getUint8(o),
        2 => bytes.getUint16(o, Endian.little),
        _ => word(o),
      };
      _check(value < pos.count, 'Index exceeds vertex count');
      return start + value;
    }

    for (int i = 0; i < count; i += 3) {
      final a = index(i), b = index(i + 1), c = index(i + 2);
      out.triangles.add((
        a,
        mirrored ? c : b,
        mirrored ? b : c,
        color,
        name,
        node,
      ));
    }
  }
}

SpatialMesh _decodeMesh((ByteData, bool) input) =>
    SpatialMesh(input.$1, normalize: input.$2);
