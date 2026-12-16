import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

part 'weather.dart';

enum Island {
  harbor(
    '灯塔港',
    'Beacon Bay',
    Color(0xffa6dcd9),
    Color(0xff12535b),
    -12,
    23,
    .96,
  ),
  marbles(
    '弹珠工坊',
    'Pinwheel Run',
    Color(0xffffca9e),
    Color(0xff763624),
    -12,
    25,
    .89,
  ),
  alpine(
    '雪山缆车',
    'Snowline',
    Color(0xffb5c9ee),
    Color(0xff283c68),
    -12,
    24,
    .94,
  );

  const Island(
    this.label,
    this.title,
    this.sky,
    this.ink,
    this.yaw,
    this.pitch,
    this.zoom,
  );
  final String label, title;
  final Color sky, ink;
  final double yaw, pitch, zoom;
  String get path => 'assets/$name.glb';

  SpatialScene scene(SpatialMesh mesh) => SpatialScene(
    id: name,
    yaw: yaw,
    pitch: pitch,
    zoom: zoom,
    animation: 'clip:${mesh.clips.keys.single}',
    lights: const SpatialLights(
      ambient: .42,
      power: .56,
      elevation: 50,
      fill: .24,
      rim: .16,
      shine: .06,
      shadow: .25,
    ),
  );

  BoxDecoration get backdrop => BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color.lerp(sky, Colors.white, .35)!,
        const Color(0xfffffaf1),
        sky,
      ],
      stops: const [0, .58, 1],
    ),
  );
}

class Miniatures extends StatefulWidget {
  const Miniatures({
    super.key,
    this.navigation,
    this.initial = Island.harbor,
    this.showWeather = const bool.fromEnvironment('WEATHER'),
  });
  final Widget? navigation;
  final Island initial;
  final bool showWeather;
  @override
  State<Miniatures> createState() => _MiniaturesState();
}

class _MiniaturesState extends State<Miniatures> {
  late bool weather = widget.showWeather;
  late Island island = widget.initial;
  late Future<SpatialMesh> future = SpatialMesh.loadAsset(island.path);
  void select(Island next) => setState(() {
    island = next;
    future = SpatialMesh.loadAsset(next.path);
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    body: AnnotatedRegion<SystemUiOverlayStyle>(
      value: weather ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: DecoratedBox(
        decoration: weather ? _sky(island) : island.backdrop,
        child: SafeArea(
          child: Column(
            children: [
              if (widget.navigation != null) widget.navigation!,
              Row(
                children: [
                  if (widget.navigation == null)
                    BackButton(color: weather ? Colors.white : island.ink)
                  else
                    const SizedBox(width: 48),
                  Expanded(
                    child: Text(
                      'POCKET WORLDS   /   0${island.index + 1}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        letterSpacing: 2,
                        fontWeight: FontWeight.w700,
                        color: weather ? Colors.white : island.ink,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: weather ? '纯景观' : '天气页面',
                    color: weather ? Colors.white : island.ink,
                    icon: Icon(
                      weather
                          ? Icons.landscape_outlined
                          : Icons.thunderstorm_outlined,
                    ),
                    onPressed: () => setState(() => weather = !weather),
                  ),
                ],
              ),
              Expanded(
                child: FutureBuilder<SpatialMesh>(
                  key: ValueKey(island),
                  future: future,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: TextButton(
                          onPressed: () => select(island),
                          child: const Text('加载失败，点此重试'),
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (weather) return _Weather(island, snapshot.requireData);
                    return _Viewer(island, snapshot.requireData);
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final item in Island.values)
                      Flexible(
                        child: Semantics(
                          selected: item == island,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              backgroundColor: item == island
                                  ? (weather ? Colors.white : island.ink)
                                  : Colors.transparent,
                              foregroundColor: item == island
                                  ? (weather ? island.ink : Colors.white)
                                  : (weather ? Colors.white : island.ink),
                              minimumSize: const Size(102, 44),
                            ),
                            onPressed: () {
                              if (item != island) select(item);
                            },
                            child: Text(item.label),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Viewer extends StatefulWidget {
  const _Viewer(this.island, this.mesh);
  final Island island;
  final SpatialMesh mesh;
  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  final view = GlobalKey<SpatialViewState>();
  late SpatialScene scene = widget.island.scene(widget.mesh);
  void toggle() => setState(
    () => scene = scene.copyWith(
      paused: !scene.paused,
      progress: view.currentState!.clock.value,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final island = widget.island;
    return LayoutBuilder(
      builder: (context, size) {
        final tall = size.maxHeight > 440;
        return Column(
          children: [
            if (tall) ...[
              const SizedBox(height: 22),
              Text(
                island.title,
                style: TextStyle(
                  color: island.ink,
                  fontSize: 37,
                  letterSpacing: -1.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '拖动旋转 · 双指缩放',
                style: TextStyle(color: island.ink, fontSize: 13),
              ),
            ],
            Expanded(
              child: SpatialView(
                key: view,
                mesh: widget.mesh,
                scene: scene,
                maxFps: 30,
                shadowEnabled: false,
                onChanged: (next) => setState(() => scene = next),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: island.ink),
                  tooltip: scene.paused ? '播放' : '暂停',
                  onPressed: toggle,
                  icon: Icon(
                    scene.paused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                  ),
                ),
                IconButton(
                  tooltip: '重置视角',
                  color: island.ink,
                  onPressed: () => setState(
                    () => scene = scene.copyWith(
                      yaw: island.yaw,
                      pitch: island.pitch,
                      zoom: island.zoom,
                    ),
                  ),
                  icon: const Icon(Icons.restart_alt_rounded),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
