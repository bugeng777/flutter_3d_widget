import 'dart:convert';
import 'dart:math' as math;
import 'panel.dart';
import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'controls.dart';
import 'debug_tools.dart';
import 'gallery.dart';
import 'miniatures.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      initialRoute: const String.fromEnvironment(
        "START_ROUTE",
        defaultValue: "/",
      ),
      routes: {"/miniatures": (_) => const Miniatures()},
      home: ModelGallery(
        builder: (asset) => Playground(asset.mesh, initial: asset.scene),
      ),
    ),
  );
}

class Playground extends StatefulWidget {
  const Playground(
    this.model, {
    super.key,
    this.initial = const SpatialScene(yaw: 6.875),
  });
  final SpatialMesh model;
  final SpatialScene initial;
  @override
  State<Playground> createState() => PlaygroundState();
}

class PlaygroundState extends State<Playground> {
  late SpatialScene scene = widget.initial;
  double get yaw => scene.yaw;
  int tab = 0;
  bool get squirrel => widget.initial.id == 'squirrel';
  bool get character => squirrel || widget.initial.id.startsWith('pelican');
  bool performance = false;
  bool lighting = true, shadow = true, limit = false, passthrough = false;
  bool get panelOpen => expanded || performance;
  bool get playing => scene.animation != 'none' && !scene.paused;
  String get defaultMaterial {
    final name = squirrel
        ? 'Shell'
        : character
        ? 'Ivory'
        : 'shell';
    return materials.containsKey(name) ? name : materials.keys.first;
  }

  late String material = defaultMaterial;
  void toggleMotion() {
    if (scene.animation == 'none') {
      update(
        scene.copyWith(
          animation: widget.initial.animation,
          paused: false,
          progress: 0,
        ),
      );
    } else {
      update(
        scene.copyWith(
          paused: !scene.paused,
          progress: view.currentState?.clock.value ?? scene.progress,
        ),
      );
    }
  }

  SpatialHit? selected;
  late final materials = {for (final f in widget.model.triangles) f.$5: f.$4};
  final view = GlobalKey<SpatialViewState>();
  int? get cache => view.currentState?.projectionCount;
  void update(SpatialScene next) => setState(() => scene = next);
  void apply(Map<String, dynamic> json, bool replace) {
    final next = replace ? SpatialScene.fromJson(json) : scene.patch(json);
    if (next.id != widget.initial.id) throw const FormatException('模型 ID 不匹配');
    if (next.clip != null && !widget.model.clips.containsKey(next.clip)) {
      throw FormatException('模型没有动作 ${next.clip}');
    }
    for (final key in [...next.colors.keys, ...next.hidden]) {
      if (!materials.containsKey(key)) throw FormatException('找不到材质 $key');
    }
    update(next);
  }

  int taps = 0;
  int? row;
  final scroll = ScrollController();
  late final tools = OrbitTools(() => scene, widget.model, view, apply);
  @override
  void initState() {
    super.initState();
    if (character) {
      expanded = false;
      studio = true;
      tab = 2;
    }
    tools.attach();
  }

  @override
  void dispose() {
    tools.detach();
    scroll.dispose();
    super.dispose();
  }

  bool active(SpatialLights preset) =>
      mapEquals(lights.toJson(), preset.toJson());
  SpatialLights get lights => scene.lights;
  set lights(SpatialLights value) => scene = scene.copyWith(lights: value);
  bool expanded = true, studio = false;

  void copy() async {
    await Clipboard.setData(ClipboardData(text: jsonEncode(scene.toJson())));
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('已复制场景 JSON'),
            duration: Duration(seconds: 1),
          ),
        );
    }
  }

  Widget option(
    IconData icon,
    String title,
    String note,
    bool value,
    ValueChanged<bool> change,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Material(
      color: const Color(0xff1b2d41),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        secondary: Icon(
          icon,
          color: value ? const Color(0xff85e7ca) : Colors.white54,
          size: 21,
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          note,
          style: const TextStyle(color: Color(0xffb5c9d9), fontSize: 12),
        ),
        activeTrackColor: const Color(0xff85e7ca),
        activeThumbColor: ink,
        value: value,
        onChanged: (v) => setState(() => change(v)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: const Color(0xff101d2c),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, area) {
            final horizontal = area.maxWidth > area.maxHeight * 1.25;
            final preview = Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 8, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          squirrel
                              ? '甲虫松鼠'
                              : character
                              ? '鹈鹕电台'
                              : 'Orbit',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 20,
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '编辑场景',
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SceneEditor(scene, apply),
                          ),
                        ),
                        icon: const Icon(
                          Icons.data_object,
                          color: Colors.white,
                        ),
                      ),
                      IconButton(
                        tooltip: studio ? '显示列表' : '纯色背景',
                        onPressed: () => setState(() => studio = !studio),
                        icon: Icon(
                          studio ? Icons.layers_outlined : Icons.contrast,
                          color: Colors.white,
                        ),
                      ),
                      IconButton(
                        tooltip: '复制场景',
                        onPressed: copy,
                        icon: const Icon(
                          Icons.content_copy_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          scene = widget.initial;
                          lighting = shadow = true;
                          limit = passthrough = false;
                          selected = null;
                          material = defaultMaterial;
                        }),
                        child: const Text(
                          '重置',
                          style: TextStyle(color: Color(0xff85e7ca)),
                        ),
                      ),
                    ],
                  ),
                ),
                if (character)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Row(
                      children: [
                        Text(
                          '${widget.model.triangles.length} 三角面',
                          style: const TextStyle(
                            color: Color(0xffb5c9d9),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 12),
                        FrameRate(playing: playing, view: view),
                        const Spacer(),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xff85e7ca),
                            padding: EdgeInsets.zero,
                          ),
                          onPressed: toggleMotion,
                          icon: Icon(
                            playing ? Icons.pause_circle : Icons.play_circle,
                            size: 20,
                          ),
                          label: Text(playing ? '暂停动作' : '播放动作'),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (!studio)
                        ListView.builder(
                          primary: false,
                          controller: scroll,
                          itemCount: 60,
                          itemExtent: 74,
                          itemBuilder: (context, i) => Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            child: Material(
                              color: row == i + 1
                                  ? const Color(0xff196354)
                                  : const Color(0xff19293b),
                              borderRadius: BorderRadius.circular(16),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => setState(() => row = i + 1),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${i + 1}'.padLeft(2, '0'),
                                        style: const TextStyle(
                                          color: Color(0xff96adbf),
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Icon(
                                        row == i + 1
                                            ? Icons.check_circle
                                            : Icons.radio_button_unchecked,
                                        color: const Color(0xff688096),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      FractionallySizedBox(
                        widthFactor: character ? 1 : .96,
                        heightFactor: character ? 1 : .93,
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: SpatialView(
                              key: view,
                              mesh: widget.model,
                              lightingEnabled: lighting,
                              shadowEnabled: shadow,
                              maxFps: limit ? 30 : null,
                              hitMode: passthrough
                                  ? SpatialHitMode.none
                                  : SpatialHitMode.mesh,
                              scene: scene,
                              onChanged: update,
                              onTap: (hit) => setState(() {
                                taps++;
                                selected = hit;
                                if (hit != null) material = hit.material;
                              }),
                              frameKey: const ValueKey('model-frame'),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 8, 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          passthrough
                              ? '全部触摸穿透'
                              : studio
                              ? (selected?.node ?? '拖动旋转  ·  双指缩放')
                              : '${selected?.node ?? "模型"} $taps  ·  列表 ${row ?? "—"}  ·  拖动旋转',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xffb5c9d9),
                            fontSize: 12,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => setState(() {
                          expanded = false;
                          performance = !performance;
                        }),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xff85e7ca),
                          backgroundColor: performance
                              ? const Color(0xff204441)
                              : null,
                        ),
                        icon: const Icon(Icons.speed, size: 18),
                        label: Text(performance ? '收起性能' : '性能'),
                      ),
                      TextButton.icon(
                        onPressed: () => setState(() {
                          performance = false;
                          expanded = !expanded;
                        }),
                        icon: Icon(
                          expanded ? Icons.expand_more : Icons.tune,
                          size: 17,
                        ),
                        label: Text(
                          expanded
                              ? '收起'
                              : character
                              ? '调试面板'
                              : '调光',
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xff85e7ca),
                        ),
                      ),
                    ],
                  ),
                ),
                if (expanded)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        for (final (index, label) in [
                          '布光',
                          '镜头',
                          '动作',
                          '材质',
                        ].indexed)
                          Expanded(
                            child: TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: tab == index
                                    ? const Color(0xff85e7ca)
                                    : Colors.white70,
                              ),
                              onPressed: () => setState(() => tab = index),
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontWeight: tab == index
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (expanded && tab == 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    child: Row(
                      children: [
                        for (final preset in presets.entries)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: TextButton(
                                onPressed: () =>
                                    setState(() => lights = preset.value),
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(0, 38),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  foregroundColor: active(preset.value)
                                      ? ink
                                      : Colors.white,
                                  backgroundColor: active(preset.value)
                                      ? const Color(0xff85e7ca)
                                      : const Color(0xff253447),
                                ),
                                child: Text(preset.key),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            );
            final panel = performance
                ? ListView(
                    primary: false,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    children: [
                      option(
                        Icons.timelapse,
                        '限制 30 帧',
                        '减少动画重绘，动作时长不变',
                        limit,
                        (v) => limit = v,
                      ),
                      option(
                        Icons.light_mode_outlined,
                        '实时光照',
                        '关闭后使用材质原色',
                        lighting,
                        (v) => lighting = v,
                      ),
                      option(
                        Icons.blur_on,
                        '地面投影',
                        '关闭后跳过阴影模糊',
                        shadow,
                        (v) => shadow = v,
                      ),
                      option(
                        Icons.touch_app_outlined,
                        '全部触摸穿透',
                        '停用模型点选、旋转与缩放',
                        passthrough,
                        (v) => passthrough = v,
                      ),
                    ],
                  )
                : tab != 0
                ? SceneControls(
                    tab,
                    scene,
                    update,
                    material,
                    (v) => setState(() => material = v),
                    materials,
                    widget.model.clips,
                    () => view.currentState?.clock.value ?? 0,
                  )
                : LightPanel(lights, (value) => setState(() => lights = value));
            if (horizontal) {
              return Row(
                children: [
                  Expanded(child: preview),
                  if (panelOpen)
                    SizedBox(width: area.maxWidth * .48, child: panel),
                ],
              );
            }
            return Column(
              children: [
                Expanded(child: preview),
                if (panelOpen)
                  SizedBox(
                    height: math.min(300.0, area.maxHeight * .4),
                    child: panel,
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
