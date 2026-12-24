import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

import 'calendar.dart';

part 'survey.dart';
part 'performance.dart';
part 'stages.dart';
part 'terrain.dart';

const _ink = Color(0xff171b21),
    _paper = Color(0xffffffff),
    _muted = Color(0xff515962),
    _silver = Color(0xffdbe1e8),
    _red = Color(0xffe33240),
    _blue = Color(0xff2662d9),
    _iceBlue = Color(0xff8fbaff);

enum _Site {
  echo(
    '回声井',
    'ECHO WELL',
    '71°24′ N   018°32′ E',
    93,
    '极夜将至，浮空温室失联了。每隔六秒，井底天线就会收到一声呼叫。',
    '听见了种子舱的心跳。它还在往北漂，需要一道光为它指路。',
    -10,
    18,
    .9,
  ),
  prism(
    '折光塔',
    'PRISM ARRAY',
    '73°09′ N   021°56′ E',
    107,
    '太阳正从山脊背后沉下去。把峡谷里的镜阵调到同一频率，送出最后一束日光。',
    '冰雾里亮起三次闪光。温室看到了航标，正在向浮标港下降。',
    -17,
    21,
    .92,
  ),
  mooring(
    '浮标港',
    'SKY DOCK',
    '74°38′ N   026°11′ E',
    98,
    '风把系泊索吹离了塔顶。让港口的引导灯跟上飞艇的脉冲，接住这座花园。',
    '系泊锁已闭合。第一片叶子贴上舷窗，港口留住了这个冬天的绿色。',
    -11,
    16,
    1.04,
  );

  const _Site(
    this.title,
    this.code,
    this.coords,
    this.band,
    this.clue,
    this.log,
    this.yaw,
    this.pitch,
    this.zoom,
  );
  final String title, code, coords, clue, log;
  final int band;
  final double yaw, pitch, zoom;
  String get number => '0${index + 1}';
}

Text _label(
  String text, [
  double size = 11,
  Color color = _ink,
  double space = 1.3,
]) => Text(
  text,
  style: TextStyle(
    fontSize: size,
    color: color,
    fontWeight: FontWeight.w700,
    letterSpacing: space,
    height: 1.22,
    fontFeatures: const [FontFeature.tabularFigures()],
  ),
);

class RelayHome extends StatefulWidget {
  const RelayHome({super.key});
  @override
  State<RelayHome> createState() => _RelayHomeState();
}

class _RelayHomeState extends State<RelayHome> {
  _Site site = _Site.echo;
  var performance = SpatialPerformanceMode.ultra;
  final tuned = <_Site>{};
  final nightSites = {_Site.prism};
  bool get night => nightSites.contains(site);
  bool editing = false;
  bool nearBridge = false;
  var prism = _PrismSettings();
  var dockSettings = _DockSettings();
  final meshes = <_Site, Future<SpatialMesh>>{};
  final station = GlobalKey<SpatialViewState>();

  // Derive the white material set once, including antenna cables and lights.
  SpatialScene? clay;
  SpatialScene white(SpatialMesh mesh) => clay ??=
      const SpatialScene(
        id: 'echo',
        lights: SpatialLights(
          power: .62,
          ambient: .38,
          fill: .16,
          elevation: 50,
          rim: .06,
          rimTint: Colors.white,
          emission: 0,
          shine: .04,
          shadow: .24,
        ),
      ).copyWith(
        colors: {
          for (final name in mesh.triangles.map((t) => t.$5).toSet())
            name: 0xffffffff,
        },
      );

  String? node;
  SpatialScene? camera;
  final calendar = GlobalKey<RelayCalendarState>();
  late _Terrain terrain = _Terrain(site);

  void changeSite(_Site next) {
    if (site != next) {
      editing = false;
      nearBridge = false;
      site = next;
      terrain = _Terrain(site);
      camera = null;
    }
    node = null;
  }

  Widget buildStation() {
    final future = meshes.putIfAbsent(
      site,
      () => SpatialMesh.loadAsset('assets/${site.name}.glb'),
    );
    return RepaintBoundary(
      child: FutureBuilder<SpatialMesh>(
        key: ObjectKey(future),
        future: future,
        builder: (context, data) {
          if (data.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => meshes.remove(site)),
                child: _label('载入失败 · 点击重试', 13, site.accent(night)),
              ),
            );
          }
          final mesh = data.data;
          if (mesh == null) {
            return Center(
              child: CircularProgressIndicator(color: site.accent(night)),
            );
          }
          final base = switch (site) {
            _Site.echo => white(mesh),
            _Site.prism => SpatialScene(id: site.name, lights: prism.lights),
            _Site.mooring => SpatialScene(
              id: site.name,
              animation: 'clip:Signal',
              speed: dockSettings.speed,
              paused: !dockSettings.playing,
              progress: dockSettings.progress,
              lights: SpatialLights(
                power: .69,
                ambient: night ? .22 : .41,
                elevation: 52,
                fill: .22,
                rim: night ? .48 : .16,
                rimTint: _silver,
                shine: .46,
                roughness: .30,
                shadow: .27,
              ),
            ),
          };
          return SpatialView(
            key: station,
            mesh: mesh,
            performanceMode: performance,
            keepInFrame: true,
            lightingEnabled: site != _Site.prism || prism.lighting,
            shadowEnabled: site != _Site.prism || prism.shadow,
            shadowMode: site == _Site.prism
                ? SpatialShadowMode.projected
                : SpatialShadowMode.blob,
            scene: base.copyWith(
              yaw: camera?.yaw ?? site.yaw,
              pitch: camera?.pitch ?? site.pitch,
              zoom: camera?.zoom ?? site.zoom,
            ),
            onChanged: (next) => setState(() => camera = next),
            onTap: (hit) => setState(() => node = hit?.node),
          );
        },
      ),
    );
  }

  String _part(String name) {
    const parts = {
      'Dish': '深空天线',
      'Receiver': '馈源接收器',
      'Cableway': '缆车轨道',
      'Cable': '悬索',
      'Tower': '支撑塔',
      'Lab': '值班室',
      'Strata': '冻土层',
      'Prism': '导光晶体',
      'Halo': '聚焦环',
      'Mirror': '追光镜',
      'Envelope': '温室气囊',
      'Rudder': '方向舵',
      'Gondola': '种子舱',
      'Rotor': '推进器',
      'Blade': '桨叶',
      'Landing': '系泊平台',
      'Observation': '观测舱',
      'Pilot': '引航员',
      'Rigger': '系泊工',
      'Lookout': '巡桥员',
      'Tram': '跨谷缆车',
      'Canopy': '廊桥雪顶',
      'Gallery': '高架廊桥',
      'Promenade': '下层步道',
      'Viaduct': '跨谷拱桥',
      'Abutment': '桥台',
      'Stair': '站房台阶',
      'Lantern': '引航灯',
      'Vane': '风机叶片',
      'Turbine': '风力发电机',
      'Fir': '雪松',
      'Fjord': '峡湾岩柱',
      'Warehouse': '仓库',
    };
    for (final entry in parts.entries) {
      if (name.startsWith(entry.key)) return entry.value;
    }
    return name.split('.').first;
  }

  void select(_Site next) => setState(() => changeSite(next));

  Future<void> journal() async {
    final next = await showModalBottomSheet<_Site>(
      context: context,
      backgroundColor: _ink,
      shape: const RoundedRectangleBorder(),
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  _label('航行日志', 23, _paper),
                  const Spacer(),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: _paper),
                  ),
                ],
              ),
              _label('RELAY / 07     ·     ${tuned.length} / 3', 11, _silver),
              const SizedBox(height: 18),
              const Text(
                '极夜将持续 86 天。北境最后一座浮空温室带着春播的种子，消失在日落前的雪雾里。你是今晚唯一的值班员。',
                style: TextStyle(color: _paper, height: 1.6),
              ),
              for (final s in _Site.values) ...[
                const Divider(color: Colors.white24),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: _label(
                    '${s.number}    ${s.title}',
                    16,
                    tuned.contains(s) ? _silver : _paper,
                  ),
                  subtitle: Text(
                    tuned.contains(s)
                        ? s.log
                        : s == _Site.values[tuned.length]
                        ? '等待接通'
                        : '等待上游信号',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  trailing: const Icon(Icons.arrow_forward, color: _paper),
                  onTap: () => Navigator.pop(context, s),
                ),
              ],
              if (tuned.length == 3)
                TextButton(
                  onPressed: () {
                    setState(() => tuned.clear());
                    Navigator.pop(context, _Site.echo);
                  },
                  child: _label('重新值班', 14, _silver),
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted && next != null) select(next);
  }

  Future<void> tune() async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: _ink,
      shape: const RoundedRectangleBorder(),
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _Receiver(site, tuned.contains(site)),
    );
    if (!mounted || result == null) return;
    setState(() {
      tuned.add(site);
      if (result) {
        changeSite(
          _Site.values.firstWhere(
            (s) => !tuned.contains(s),
            orElse: () => site,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = site.accent(night);
    final sky = site.sky(night);
    final fg = night ? _paper : _ink,
        muted = night ? const Color(0xffbcc3cc) : _muted;
    final linked = tuned.contains(site);
    final locked = site.index > tuned.length;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: night ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: sky,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth, h = c.maxHeight;
              final wide = w >= 650 && w > h;
              final pad = wide ? w * .045 : 20.0;
              final short = h < 650;
              final top = wide ? 62.0 : 54.0;
              final dock = short ? 62.0 : 84.0;
              final body = math.max(h, wide ? 345.0 : 570.0);
              final infoWidth = wide ? math.min(370.0, w * .39) : w - 2 * pad;
              final head = wide
                  ? math.min(180.0, body * .22)
                  : short
                  ? 86.0
                  : 119.0;
              final panelHeight = site == _Site.mooring
                  ? (short ? 202.0 : 242.0)
                  : (short ? 180.0 : 210.0);
              final bottom = wide
                  ? dock + 6
                  : dock +
                        (editing
                            ? panelHeight + 8
                            : short
                            ? 123
                            : 150);
              final stage = wide
                  ? body - top - dock
                  : body - top - bottom - head;
              final port = site == _Site.mooring;
              final expandPort = port && !wide && !editing;
              final side = math.min(
                w * (wide ? .54 : .99),
                stage *
                    (wide
                        ? .81
                        : expandPort
                        ? 1.10
                        : .94),
              );
              final cx = wide ? w * .706 : w * .5;
              final cy = wide
                  ? top + stage * .595
                  : top + head + stage * (expandPort ? .465 : .545);
              final compact = wide && h < 480;
              final pageWidth = math.min(
                wide ? w * .46 : w - pad * 1.45,
                side * (wide ? 1.13 : 1.17),
              );
              final pageTop = wide
                  ? top + 5
                  : math.max(top + (short ? 50 : 83), cy - side * .675);
              final pageLeft = cx - pageWidth / 2;
              final snowWidth = wide ? w * .56 : w;
              final snowTop = math.min(cy - side / 2, pageTop);
              final snowBottom = math.max(cy + side / 2, body - bottom);
              return SingleChildScrollView(
                physics: h >= body
                    ? const NeverScrollableScrollPhysics()
                    : null,
                child: SizedBox(
                  height: body,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: _Survey(Offset(cx, cy), side, site, night),
                          ),
                        ),
                      ),
                      // Drags that miss the mesh can still orbit the landscape.
                      Positioned(
                        left: wide ? cx - side / 2 : 0,
                        right: 0,
                        top: cy - stage / 2,
                        height: stage,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanUpdate: (d) {
                            final current =
                                camera ??
                                SpatialScene(
                                  id: site.name,
                                  yaw: site.yaw,
                                  pitch: site.pitch,
                                  zoom: site.zoom,
                                );
                            setState(
                              () => camera = current.copyWith(
                                yaw:
                                    (current.yaw + d.delta.dx * .68755 + 180) %
                                        360 -
                                    180,
                                pitch: (current.pitch + d.delta.dy * .45).clamp(
                                  -60,
                                  60,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      Positioned(
                        left: pageLeft,
                        top: pageTop,
                        width: pageWidth,
                        height: pageWidth * .4,
                        child: IgnorePointer(
                          child: RepaintBoundary(
                            child: RelayCalendar(
                              key: calendar,
                              accent: night ? _silver : const Color(0xff626b77),
                              night: night,
                              showStamp: !short && !wide,
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _Orbit(
                                Offset(cx, cy),
                                side,
                                site,
                                night,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _MountainView(
                                terrain,
                                Offset(cx, cy),
                                side,
                                night,
                                (camera?.yaw ?? site.yaw) - site.yaw,
                                (camera?.pitch ?? site.pitch) - site.pitch,
                                (camera?.zoom ?? site.zoom) / site.zoom,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: pageLeft,
                        top: pageTop,
                        width: pageWidth,
                        height: pageWidth * .31,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => calendar.currentState?.replay(),
                          onVerticalDragUpdate: (details) => calendar
                              .currentState
                              ?.scrub(-details.delta.dy / (pageWidth * .4)),
                          onVerticalDragEnd: (_) =>
                              calendar.currentState?.release(),
                          onVerticalDragCancel: () =>
                              calendar.currentState?.release(),
                          child: Semantics(
                            container: true,
                            button: true,
                            label: '重播日历翻页',
                          ),
                        ),
                      ),
                      Positioned(
                        left: pad,
                        top: 0,
                        right: pad,
                        height: top,
                        child: Row(
                          children: [
                            Expanded(
                              child: _PerformanceBar(
                                mode: performance,
                                night: night,
                                site: site,
                                station: station,
                                select: (mode) =>
                                    setState(() => performance = mode),
                              ),
                            ),
                            IconButton(
                              tooltip: night ? '日间' : '夜间',
                              onPressed: () => setState(() {
                                if (!nightSites.remove(site)) {
                                  nightSites.add(site);
                                }
                              }),
                              icon: Icon(
                                night
                                    ? Icons.light_mode_outlined
                                    : Icons.dark_mode_outlined,
                                color: fg,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                backgroundColor: fg,
                                foregroundColor: night ? _ink : _paper,
                                shape: const RoundedRectangleBorder(),
                                minimumSize: const Size(100, 36),
                              ),
                              onPressed: () => journal(),
                              icon: const Icon(
                                Icons.menu_book_outlined,
                                size: 15,
                              ),
                              label: const Text('航行日志'),
                            ),
                          ],
                        ),
                      ),
                      if (!(wide && editing && h < 600))
                        Positioned(
                          left: pad,
                          top: top + (wide && !compact ? stage * .09 : 6),
                          width: infoWidth,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (wide && !compact)
                                Row(
                                  children: [
                                    Container(
                                      color: accent,
                                      width: 22,
                                      height: 3,
                                    ),
                                    const SizedBox(width: 9),
                                    _label('POLAR / SURVEY', 10, muted, 1.8),
                                  ],
                                ),
                              SizedBox(height: wide ? 8 : 0),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '白昼中继',
                                  style: TextStyle(
                                    height: 1.06,
                                    fontSize: compact
                                        ? 34
                                        : wide
                                        ? 76
                                        : short
                                        ? 32
                                        : 42,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -2,
                                    color: fg,
                                  ),
                                ),
                              ),
                              if (!short)
                                Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: _label(site.coords, 10, muted, 1.3),
                                ),
                            ],
                          ),
                        ),
                      if (port)
                        Positioned(
                          right: pad + 48,
                          top: wide ? top + 6 : top,
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: fg,
                              backgroundColor: fg.withAlpha(18),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                              ),
                              shape: const RoundedRectangleBorder(),
                            ),
                            onPressed: () => setState(() {
                              nearBridge = !nearBridge;
                              camera = null;
                              node = null;
                            }),
                            icon: Icon(
                              nearBridge ? Icons.zoom_out : Icons.zoom_in,
                              size: 17,
                            ),
                            label: _label(
                              nearBridge ? '港口全景' : '走近廊桥',
                              12,
                              fg,
                              .4,
                            ),
                          ),
                        ),
                      Positioned(
                        right: pad,
                        top: wide ? top + 6 : top,
                        child: IconButton(
                          tooltip: '复位视角',
                          onPressed: () => setState(() {
                            nearBridge = false;
                            camera = null;
                            node = null;
                          }),
                          icon: Icon(
                            Icons.center_focus_strong_outlined,
                            color: fg,
                          ),
                        ),
                      ),
                      Positioned(
                        left: cx - snowWidth / 2,
                        top: snowTop,
                        width: snowWidth,
                        height: snowBottom - snowTop,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            SpatialBlizzard(
                              performanceMode: performance,
                              enabled: site == _Site.mooring,
                              wind: dockSettings.wind,
                              snowfall: dockSettings.snow
                                  ? dockSettings.density
                                  : 0,
                              fog: dockSettings.fog,
                              gusts: dockSettings.gusts,
                              hazeColor: night
                                  ? const Color(0xff192534)
                                  : const Color(0xff4c6279),
                              child: Stack(
                                children: [
                                  // Flutter receives a tap on the beacon only where the
                                  // mesh above it leaves a gap, even after camera changes.
                                  Positioned(
                                    left:
                                        snowWidth / 2 -
                                        side * (port ? .385 : .37) -
                                        23,
                                    top:
                                        cy -
                                        snowTop -
                                        side * (port ? .3 : .21) -
                                        23,
                                    child: IconButton(
                                      tooltip: locked ? '查看航线' : '电台',
                                      onPressed: locked ? journal : tune,
                                      style: IconButton.styleFrom(
                                        backgroundColor: fg,
                                        foregroundColor: night ? _ink : _paper,
                                        fixedSize: const Size.square(46),
                                      ),
                                      icon: Icon(
                                        locked
                                            ? Icons.route
                                            : linked
                                            ? Icons.done
                                            : Icons.sensors,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: cy - snowTop - side / 2,
                                    // Let the bridge extend to the edges in close-up.
                                    // SpatialView still uses the shorter side for its square.
                                    left: port ? 0 : (snowWidth - side) / 2,
                                    width: port ? snowWidth : side,
                                    height: side,
                                    child: port
                                        ? ClipRect(
                                            child: AnimatedScale(
                                              scale: nearBridge ? 2.15 : 1,
                                              alignment: const Alignment(
                                                0,
                                                .72,
                                              ),
                                              duration: const Duration(
                                                milliseconds: 480,
                                              ),
                                              curve: Curves.easeInOutCubic,
                                              child: buildStation(),
                                            ),
                                          )
                                        : buildStation(),
                                  ),
                                ],
                              ),
                            ),
                            if (wide && site == _Site.mooring)
                              IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        sky,
                                        sky.withAlpha(0),
                                        sky.withAlpha(0),
                                        sky,
                                      ],
                                      stops: const [0, .11, .89, 1],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Positioned(
                        right: pad,
                        bottom: bottom + 3,
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 4,
                            ),
                            color: night
                                ? _ink.withAlpha(205)
                                : _paper.withAlpha(205),
                            child: _label(
                              node == null
                                  ? '拖动旋转  /  点选部件'
                                  : '[ ${_part(node!)} ]',
                              10,
                              fg,
                              1,
                            ),
                          ),
                        ),
                      ),
                      if (editing)
                        Positioned(
                          left: pad,
                          bottom: dock + 4,
                          width: infoWidth,
                          height: panelHeight,
                          child: _Parameters(
                            site: site,
                            night: night,
                            prism: prism,
                            dock: dockSettings,
                            update: setState,
                            progress: () =>
                                station.currentState?.clock.value ?? 0,
                            close: () => setState(() => editing = false),
                            restore: () => setState(() {
                              if (site == _Site.prism) {
                                prism = _PrismSettings();
                              } else {
                                dockSettings = _DockSettings();
                              }
                            }),
                          ),
                        )
                      else
                        Positioned(
                          left: pad,
                          bottom: dock + 8,
                          width: infoWidth,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _label(site.number, 22, accent, 0),
                                  const SizedBox(width: 10),
                                  _label(site.title, 21, fg),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FittedBox(
                                      alignment: Alignment.centerLeft,
                                      fit: BoxFit.scaleDown,
                                      child: _label(
                                        site == _Site.echo
                                            ? site.code
                                            : tuned.length == 3
                                            ? '温室已归港'
                                            : '${site.code}  ·  0${tuned.length}/03',
                                        10,
                                        muted,
                                      ),
                                    ),
                                  ),
                                  _label(
                                    '${site.band} MHz',
                                    11,
                                    night ? _iceBlue : _blue,
                                    0,
                                  ),
                                ],
                              ),
                              SizedBox(height: short ? 4 : 8),
                              Text(
                                linked
                                    ? site.log
                                    : locked
                                    ? "${site == _Site.prism ? "转动光源，观察塔影的变化。" : "沿廊桥找找巡桥员，看看桥下的缆车。"}\n接通${_Site.values[tuned.length].title}后可继续调频。"
                                    : site.clue,
                                style: TextStyle(
                                  fontSize: short ? 12 : 14,
                                  height: 1.48,
                                  fontWeight: FontWeight.w500,
                                  color: fg,
                                ),
                              ),
                              SizedBox(height: short ? 7 : 13),
                              Row(
                                children: [
                                  FilledButton.icon(
                                    onPressed: locked
                                        ? () =>
                                              select(_Site.values[tuned.length])
                                        : tune,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: locked
                                          ? accent.withAlpha(24)
                                          : accent,
                                      foregroundColor: locked ? accent : sky,
                                      shape: const BeveledRectangleBorder(
                                        borderRadius: BorderRadius.only(
                                          bottomRight: Radius.circular(13),
                                        ),
                                      ),
                                      minimumSize: Size(
                                        short ? 140 : 165,
                                        short ? 38 : 46,
                                      ),
                                    ),
                                    label: _label(
                                      linked
                                          ? '查看电文'
                                          : locked
                                          ? '前往${_Site.values[tuned.length].title}'
                                          : '接通信号',
                                      14,
                                      locked ? accent : sky,
                                    ),
                                    icon: Icon(
                                      linked
                                          ? Icons.article_outlined
                                          : Icons.sensors,
                                    ),
                                  ),
                                  if (site != _Site.echo) ...[
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: Size(0, short ? 38 : 46),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          backgroundColor: locked
                                              ? accent
                                              : null,
                                          foregroundColor: locked
                                              ? sky
                                              : accent,
                                          side: BorderSide(color: accent),
                                          shape: const RoundedRectangleBorder(),
                                        ),
                                        onPressed: () =>
                                            setState(() => editing = true),
                                        icon: const Icon(Icons.tune, size: 18),
                                        label: FittedBox(
                                          child: _label(
                                            '${site.mode}参数',
                                            14,
                                            locked ? sky : accent,
                                            .5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ] else
                                    Expanded(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerRight,
                                        child: _label(
                                          tuned.length == 3
                                              ? '温室已归港'
                                              : '已接通  0${tuned.length} / 03',
                                          11,
                                          fg,
                                          1,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      Positioned(
                        left: pad,
                        right: pad,
                        bottom: 6,
                        height: dock - 14,
                        child: _StationTabs(site, night, tuned, select),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Receiver extends StatefulWidget {
  const _Receiver(this.site, this.linked);
  final _Site site;
  final bool linked;
  @override
  State<_Receiver> createState() => _ReceiverState();
}

class _ReceiverState extends State<_Receiver> {
  late int band = widget.linked ? widget.site.band : 88;
  @override
  Widget build(BuildContext context) {
    final site = widget.site;
    final locked = band == site.band;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _label('RX / ${site.number}   ${site.title}', 16, _paper),
                const Spacer(),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: _paper),
                ),
              ],
            ),
            const Divider(color: Colors.white24),
            const SizedBox(height: 16),
            _label(locked ? '信号锁定' : '滑动调频至 ${site.band} MHz', 14, _silver),
            _label('$band.0 MHz', 38, _paper, 0),
            SizedBox(
              height: 62,
              width: double.infinity,
              child: CustomPaint(painter: _Wave(band, site.band)),
            ),
            if (!widget.linked)
              Slider(
                activeColor: _silver,
                inactiveColor: Colors.white24,
                value: band.toDouble(),
                min: 88,
                max: 108,
                divisions: 20,
                onChanged: (v) => setState(() => band = v.round()),
              ),
            const SizedBox(height: 10),
            Text(
              locked ? site.log : '[ 等待载波 ]  ${site.clue}',
              style: const TextStyle(fontSize: 16, height: 1.6, color: _paper),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: _silver,
                disabledBackgroundColor: Colors.white12,
                disabledForegroundColor: Colors.white60,
                foregroundColor: _ink,
                shape: const RoundedRectangleBorder(),
              ),
              onPressed: locked
                  ? () => Navigator.pop(context, !widget.linked)
                  : null,
              child: Text(
                widget.linked
                    ? '返回地景'
                    : locked
                    ? '记录电文'
                    : '等待锁定',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
