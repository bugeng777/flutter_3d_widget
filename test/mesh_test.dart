import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_3d_widget/mesh.dart';
import 'package:flutter_test/flutter_test.dart';

ByteData fixture({
  int width = 2,
  int last = 2,
  int count = 3,
  bool cycle = false,
  String? animation,
}) {
  final size = animation == null ? 72 : 160;
  final json = utf8.encode(
    jsonEncode({
      'asset': {'version': '2.0'},
      'nodes': [
        {
          'name': 'body',
          'translation': [2, 0, 0],
          'children': [1, 2],
        },
        {
          'name': 'wing',
          'mesh': 0,
          'scale': [2, 1, 1],
          'rotation': [0, 0, .70710678, .70710678],
          if (cycle) 'children': [0],
        },
        {
          'name': 'wing',
          'mesh': 0,
          'matrix': [-1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 1, 0, 1],
        },
      ],
      'scenes': [
        {
          'nodes': [0],
        },
      ],
      'meshes': [
        {
          'primitives': [
            {
              'attributes': {'POSITION': 0},
              if (width > 0) 'indices': 1,
            },
          ],
        },
      ],
      'buffers': [
        {'byteLength': size},
      ],
      'bufferViews': [
        {'buffer': 0, 'byteOffset': 4, 'byteLength': 48, 'byteStride': 16},
        {'buffer': 0, 'byteOffset': 52, 'byteLength': 20},
        if (animation != null)
          {'buffer': 0, 'byteOffset': 72, 'byteLength': 88},
      ],
      'accessors': [
        {
          'bufferView': 0,
          'componentType': 5126,
          'type': 'VEC3',
          'count': count,
          'byteOffset': 4,
        },
        {
          'bufferView': 1,
          'componentType': {1: 5121, 2: 5123, 4: 5125}[width],
          'type': 'SCALAR',
          'count': 3,
          'byteOffset': 4,
        },
        if (animation != null)
          for (final (o, t) in [
            (0, 'SCALAR'),
            (8, 'VEC3'),
            (32, 'VEC4'),
            (64, 'VEC3'),
          ])
            {
              'bufferView': 2,
              'byteOffset': o,
              'type': t,
              'count': 2,
              'componentType': 5126,
            },
      ],
      if (animation != null)
        'animations': [
          {
            'name': 'walk',
            'channels': [
              for (final (i, path) in [
                (0, 'translation'),
                (1, 'rotation'),
                (2, 'scale'),
              ])
                {
                  'sampler': i,
                  'target': {'node': i == 0 ? 0 : 1, 'path': path},
                },
            ],
            'samplers': [
              for (int i = 0; i < 3; i++)
                {
                  'input': 2,
                  'output': 3 + i,
                  'interpolation': i == 2 ? 'STEP' : animation,
                },
            ],
          },
        ],
    }),
  );
  final n = (json.length + 3) ~/ 4 * 4;
  final bytes = Uint8List(n + 28 + size);
  final b = ByteData.sublistView(bytes);
  void put(int i, int value) => b.setUint32(i, value, Endian.little);
  put(0, 0x46546c67);
  put(4, 2);
  put(8, b.lengthInBytes);
  put(12, n);
  put(16, 0x4e4f534a);
  bytes.setRange(20, 20 + json.length, json);
  bytes.fillRange(20 + json.length, 20 + n, 32);
  put(20 + n, size);
  put(24 + n, 0x004e4942);
  final start = n + 28;
  b.setFloat32(start + 24, 1, Endian.little);
  b.setFloat32(start + 44, 1, Endian.little);
  if (width > 0) {
    bytes[start + 56 + width] = 1;
    bytes[start + 56 + 2 * width] = last;
  }
  if (animation != null) {
    final frames = [
      0,
      2,
      2,
      0,
      0,
      6,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
      0,
      1,
      0,
      2,
      1,
      1,
      4,
      1,
      1,
    ];
    for (int i = 0; i < frames.length; i++) {
      b.setFloat32(start + 72 + 4 * i, frames[i].toDouble(), Endian.little);
    }
  }
  return b;
}

void main() {
  test('TRS clip uses parent motion, slerp, STEP, hold and rest-pose fit', () {
    final bytes = fixture(animation: 'LINEAR');
    final mesh = SpatialMesh(bytes);
    expect(mesh.clips, {'walk': 2.0});
    final mid = mesh.pose('walk', 1);
    expect(mid[1].$1, closeTo(4, 1e-6));
    expect(mid[1].$2, closeTo(2, 1e-6));
    expect(mid[3], (4.0, 1.0, 0.0));
    expect(mesh.pose('walk', -1)[1], (4.0, 0.0, 0.0));
    expect(mesh.pose('walk', 3)[1], (2.0, 0.0, 0.0));
    expect(mesh.pose('walk', .5)[1].$2, closeTo(1.41421356, 1e-5));
    final fit = SpatialMesh(bytes, normalize: true);
    expect(fit.pose('walk', 1)[0].$1 - fit.points[0].$1, closeTo(5, 1e-6));
    expect(() => mesh.pose('missing', 0), throwsArgumentError);
    expect(() => mesh.pose('walk', double.nan), throwsArgumentError);
    expect(
      () => SpatialMesh(fixture(animation: 'CUBICSPLINE')),
      throwsFormatException,
    );
  });
  test('Orbit GLB Wave changes real geometry', () {
    final mesh = SpatialMesh(
      ByteData.sublistView(File('tool/lab/assets/orbit.glb').readAsBytesSync()),
    );
    final duration = mesh.clips['Wave']!;
    expect(duration, greaterThan(0));
    final rest = mesh.pose('Wave', 0);
    expect(mesh.pose('Wave', duration * .25), isNot(equals(rest)));
  });
  test('Orbit material identity and byte slices', () {
    final raw = File('tool/lab/assets/orbit.glb').readAsBytesSync();
    final padded = Uint8List(raw.length + 8)..setRange(4, 4 + raw.length, raw);
    final mesh = SpatialMesh(ByteData.sublistView(padded, 4, 4 + raw.length));
    expect(mesh.triangles.length, 8244);
    expect(mesh.emitters, {'glow'});
    final trim = mesh.triangles.firstWhere((face) => face.$5 == 'trim');
    expect(trim.$4.toARGB32(), 0xff5261ea);
    expect(trim.$6, isNotEmpty);
  });
  for (final width in [0, 1, 2, 4]) {
    test('TRS and matrix, stride and offsets, index width $width', () {
      final mesh = SpatialMesh(fixture(width: width));
      expect(mesh.points[1].$1, closeTo(2, 1e-6));
      expect(mesh.points[1].$2, closeTo(2, 1e-6));
      expect(mesh.points[4], (1.0, 1.0, 0.0));
      expect(mesh.triangles.last.$6, 'wing#2');
      expect(mesh.triangles.last.$2, 5);
      expect(mesh.triangles.last.$3, 4);
    });
  }
  test('normalization recenters model and preserves proportions', () {
    final mesh = SpatialMesh(fixture(), normalize: true);
    expect(mesh.points[0].$2, closeTo(-2.1, 1e-6));
    expect(mesh.points[1].$2, closeTo(2.9, 1e-6));
    expect(mesh.points[0].$1, closeTo(1.25, 1e-6));
  });
  test('invalid input fails before reading beyond byte ranges', () {
    for (final bytes in [
      ByteData(8),
      fixture(count: 4),
      fixture(last: 3),
      fixture(cycle: true),
      fixture()..setUint32(8, 1, Endian.little),
    ]) {
      expect(() => SpatialMesh(bytes), throwsFormatException);
    }
  });
}
