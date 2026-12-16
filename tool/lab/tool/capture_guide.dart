// Run this separate entry point on an iOS simulator. See docs/squirrel.md.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

const base = SpatialScene(
  id: 'squirrel',
  yaw: -12,
  pitch: 4,
  zoom: .94,
  animation: 'clip:Acorn',
  paused: true,
  progress: .25,
  lights: SpatialLights(
    power: .7,
    ambient: .32,
    fill: .24,
    rim: .21,
    shine: .08,
  ),
);

class Shot {
  Shot(
    this.title,
    this.label, {
    this.scene = base,
    this.lit = true,
    this.shadow = false,
    this.mode = SpatialShadowMode.blob,
    this.hit = SpatialHitMode.mesh,
    this.drag = true,
    this.fps,
  });
  final String title, label;
  SpatialScene scene;
  final bool lit, shadow, drag;
  final SpatialShadowMode mode;
  final SpatialHitMode hit;
  final int? fps;
  final key = GlobalKey<SpatialViewState>();
  String result = '';
}

Map<String, List<Shot>> comparisons() {
  final sun = base.lights;
  final floor = base.copyWith(
    pitch: 18,
    zoom: .735,
    lights: sun.copyWith(
      azimuth: -35,
      elevation: 62,
      ambient: .49,
      fill: .29,
      shadow: .32,
    ),
  );
  Shot lamp(String title, String label, SpatialLights lights) =>
      Shot(title, label, scene: base.copyWith(lights: lights));
  Shot cast(String label, SpatialScene scene) => Shot(
    '网格投影',
    label,
    scene: scene,
    shadow: true,
    mode: SpatialShadowMode.projected,
  );
  final purple = base.copyWith(colors: {'Shell': 0xff9952cd});
  final glossy = sun.copyWith(shine: .72);
  final spot = sun.copyWith(
    shape: LightShape.spot,
    azimuth: -8,
    elevation: 12,
    cone: 42,
    ambient: .1,
    fill: .08,
  );
  return {
    'overview': [
      Shot('材质原色', 'Unlit', lit: false),
      Shot('实时光照', 'Lit'),
      Shot('外壳换色', 'Color override', scene: purple),
    ],
    'shadow': [
      Shot('关闭阴影', 'Off', scene: floor),
      Shot('椭圆阴影', 'Blob', scene: floor, shadow: true),
      cast('Projected', floor),
    ],
    'sun': [
      for (final a in [-35.0, 35.0])
        cast(
          'azimuth ${a.toInt()}°',
          floor.copyWith(lights: floor.lights.copyWith(azimuth: a)),
        ),
    ],
    'backdrop': [Shot('浅色背景', 'Light'), Shot('深色背景', 'Dark')],
    'power': [
      for (final p in [0.0, .7, 1.4])
        lamp('主光强度', 'power $p', sun.copyWith(power: p)),
    ],
    'elevation': [
      for (final a in [-25.0, 10.0, 70.0])
        lamp('仰角', 'elevation ${a.toInt()}°', sun.copyWith(elevation: a)),
    ],
    'local': [
      for (final d in [4.0, 8.0])
        lamp(
          '点光距离',
          'distance ${d.toInt()}',
          sun.copyWith(shape: LightShape.point, distance: d),
        ),
      for (final w in [1.0, 10.0])
        lamp(
          '面光宽度',
          'width ${w.toInt()}',
          sun.copyWith(shape: LightShape.area, width: w),
        ),
    ],
    'color': [
      lamp('白色主光', 'FFFFFF', sun),
      lamp('粉色主光', 'FF6A9B', sun.copyWith(tint: const Color(0xffff6a9b))),
      lamp('蓝色主光', '61AFFF', sun.copyWith(tint: const Color(0xff61afff))),
    ],
    'shape': [
      lamp('平行光', 'sun', sun),
      lamp('点光', 'point', sun.copyWith(shape: LightShape.point)),
      lamp('聚光', 'spot', sun.copyWith(shape: LightShape.spot)),
      lamp('面光', 'area', sun.copyWith(shape: LightShape.area)),
    ],
    'spot': [
      lamp('窄光束', 'cone 24°', spot.copyWith(cone: 24)),
      lamp('硬边', 'softness 0', spot.copyWith(softness: 0)),
      lamp('柔边', 'softness 0.8', spot.copyWith(softness: .8)),
    ],
    'tint': [
      lamp('暖色', '2600 K', sun.copyWith(temperature: 2600)),
      lamp('中性', '6500 K', sun),
      lamp('冷色', '10500 K', sun.copyWith(temperature: 10500)),
    ],
    'exposure': [
      for (final e in [-1.0, 0.0, 1.0])
        lamp('曝光', '${e.toInt()} EV', sun.copyWith(exposure: e)),
    ],
    'fill': [
      lamp('仅主光', 'Key', sun.copyWith(ambient: 0, fill: 0, rim: 0)),
      lamp('加环境光', 'ambient 0.32', sun.copyWith(fill: 0, rim: 0)),
      lamp('再加补光', 'fill 0.65', sun.copyWith(fill: .65, rim: 0)),
    ],
    'rim': [
      lamp('无轮廓光', 'rim 0', sun.copyWith(rim: 0)),
      lamp('冰蓝轮廓', 'rim 1.4', sun.copyWith(rim: 1.4)),
      lamp(
        '暖橙轮廓',
        'rimTint',
        sun.copyWith(rim: 1.4, rimTint: const Color(0xffff8339)),
      ),
    ],
    'specular': [
      lamp('无高光', 'shine 0', sun.copyWith(shine: 0)),
      lamp('集中高光', 'roughness 0.1', glossy.copyWith(roughness: .1)),
      lamp('宽高光', 'roughness 1', glossy.copyWith(roughness: 1)),
    ],
    'orbit': [
      for (final a in [-65.0, -12.0, 60.0])
        Shot('水平旋转', 'yaw ${a.toInt()}°', scene: base.copyWith(yaw: a)),
    ],
    'pitch': [
      for (final a in [-24.0, 0.0, 24.0])
        Shot('俯仰', 'pitch ${a.toInt()}°', scene: base.copyWith(pitch: a)),
    ],
    'lens': [
      Shot('正交投影', 'Orthographic', scene: base.copyWith(zoom: .8)),
      for (final f in [38.0, 55.0])
        Shot(
          '透视投影',
          'FOV ${f.toInt()}°',
          scene: base.copyWith(perspective: true, zoom: .8, fov: f),
        ),
    ],
    'zoom': [
      for (final z in [.65, 1.0, 1.4])
        Shot('缩放', 'zoom $z', scene: base.copyWith(zoom: z)),
    ],
    'material': [
      Shot('不透明', 'Alpha 255', scene: purple),
      Shot(
        '半透明',
        'Alpha 96',
        scene: base.copyWith(colors: {'Shell': 0x609952cd}),
      ),
      Shot('隐藏外壳', 'hidden', scene: base.copyWith(hidden: {'Shell'})),
    ],
    'pose': [
      for (final p in [.25, .70, .85])
        Shot('动作定格', 'progress $p', scene: base.copyWith(progress: p)),
    ],
    'motion': [
      for (final name in ['none', 'spin', 'float', 'sway'])
        Shot(
          const {
            'none': '静止',
            'spin': '自转',
            'float': '悬浮',
            'sway': '摇摆',
          }[name]!,
          name,
          scene: base.copyWith(animation: name),
        ),
    ],
    'hit': [for (final m in SpatialHitMode.values) Shot(m.name, '', hit: m)],
    'drag': [Shot('禁止拖动', '', drag: false), Shot('允许拖动', '')],
    'rate': [
      Shot('暂停', '', scene: base),
      Shot('模型限帧', '', scene: base.copyWith(paused: false), fps: 30),
      Shot('随屏幕刷新', '', scene: base.copyWith(paused: false)),
    ],
  };
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final mesh = await SpatialMesh.loadAsset('assets/squirrel.glb');
  runApp(MaterialApp(debugShowCheckedModeBanner: false, home: Guide(mesh)));
}

class Guide extends StatefulWidget {
  const Guide(this.mesh, {super.key});
  final SpatialMesh mesh;
  @override
  State<Guide> createState() => _GuideState();
}

class _GuideState extends State<Guide> {
  final frame = GlobalKey();
  final groups = comparisons();
  String name = '';
  int pointer = 0;
  List<Shot> get shots => groups[name] ?? [];
  double get side => shots.length == 4
      ? 96
      : shots.length == 3
      ? 128
      : 192;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => capture());
  }

  Future<void> gesture(Shot shot, Offset fraction, {bool drag = false}) async {
    final box = shot.key.currentContext!.findRenderObject()! as RenderBox;
    final p = box.localToGlobal(fraction * side);
    final send = GestureBinding.instance.handlePointerEvent;
    final id = ++pointer;
    send(PointerDownEvent(position: p, pointer: id));
    final delta = Offset(drag ? side * .45 : 0, 0);
    if (drag) {
      for (int j = 1; j <= 5; j++) {
        send(
          PointerMoveEvent(
            pointer: id,
            position: p + delta * (j / 5),
            delta: delta / 5,
          ),
        );
        await WidgetsBinding.instance.endOfFrame;
      }
    }
    send(PointerUpEvent(position: p + delta, pointer: id));
  }

  Future<void> capture() async {
    final output = Directory('${Directory.systemTemp.path}/squirrel-guide')
      ..createSync();
    final done = File('${output.path}/done');
    if (done.existsSync()) done.deleteSync();
    final binding = WidgetsBinding.instance;
    for (final group in groups.keys) {
      setState(() => name = group);
      await binding.endOfFrame;
      if (name == 'hit' || name == 'drag') {
        for (final shot in shots) {
          await gesture(shot, const Offset(.5, .5), drag: name == 'drag');
          if (name == 'hit') await gesture(shot, const Offset(.13, .14));
        }
        await binding.endOfFrame;
      }
      if (name == 'rate') {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        final counts = [
          for (final s in shots) s.key.currentState!.projectionCount,
        ];
        final watch = Stopwatch()..start();
        await Future<void>.delayed(const Duration(seconds: 3));
        final us = watch.elapsedMicroseconds;
        for (int i = 0; i < shots.length; i++) {
          final n = shots[i].key.currentState!.projectionCount - counts[i];
          shots[i].result = '${(n * 1e6 / us).toStringAsFixed(1)} FPS';
        }
      }
      setState(() {});
      await binding.endOfFrame;
      final boundary =
          frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await File(
        '${output.path}/$group.png',
      ).writeAsBytes(data!.buffer.asUint8List());
    }
    await done.writeAsString(groups.length.toString());
    setState(() => name = 'overview');
  }

  Widget tile(Shot s) {
    final gesture = name == 'drag';
    final tap = name == 'hit';
    final scene = s.scene;
    final label = gesture
        ? 'yaw ${s.scene.yaw.round()}°'
        : s.result.isEmpty
        ? s.label
        : s.result;
    return SizedBox(
      width: side,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: side,
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => s.result += '底层 ',
                    child: ColoredBox(
                      color: name == 'backdrop'
                          ? (s.label == 'Light'
                                ? const Color(0xfffff2d9)
                                : const Color(0xff132739))
                          : Colors.transparent,
                    ),
                  ),
                ),
                SpatialView(
                  key: s.key,
                  mesh: widget.mesh,
                  scene: scene,
                  shadowEnabled: s.shadow,
                  shadowMode: s.mode,
                  lightingEnabled: s.lit,
                  hitMode: s.hit,
                  maxFps: s.fps,
                  onTap: (hit) => s.result += hit == null ? '空白 ' : '模型 ',
                  onChanged: s.drag
                      ? (next) => setState(() => s.scene = next)
                      : null,
                ),
                if (tap)
                  for (final (p, text) in [
                    (const Offset(.5, .5), '1'),
                    (const Offset(.13, .14), '2'),
                  ])
                    Positioned(
                      left: p.dx * side - 7,
                      top: p.dy * side - 7,
                      child: IgnorePointer(
                        child: Container(
                          width: 14,
                          height: 14,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xff953345),
                            border: Border.all(color: Colors.white),
                          ),
                          child: Text(
                            text,
                            style: const TextStyle(
                              fontSize: 9,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            s.title,
            style: const TextStyle(
              color: Color(0xff143936),
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label.trim(),
            style: const TextStyle(
              color: Color(0xff246e62),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: FittedBox(
        child: RepaintBoundary(
          key: frame,
          child: ColoredBox(
            color: const Color(0xfff0f5f3),
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: shots.map(tile).toList(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
