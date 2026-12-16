import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

import 'miniatures.dart';

const teal = Color(0xff007969),
    ink = Color(0xff172e32),
    muted = Color(0xff52696e);
const line = Color(0xffe2e9e8);
final islands = {for (final island in Island.values) island.name: island};
const characters = {'squirrel': '甲虫松鼠', 'pelican': '骑行鹈鹕', 'orbit': '机器人'};
const defaultPaper = 1; // 杏色
const papers = [
  Color(0xffe1f2ed),
  Color(0xffffefd9),
  Color(0xffe6ecfc),
  Color(0xff22333e),
];
const paints = [
  0xff098d86,
  0xff337bea,
  0xff8452d8,
  0xffe55367,
  0xffed9331,
  0xff37475a,
];

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      fontFamily: 'Playground',
      colorScheme: ColorScheme.fromSeed(
        seedColor: teal,
      ).copyWith(primary: teal, onSurface: ink, surface: Colors.white),
      sliderTheme: const SliderThemeData(
        trackHeight: 4,
        thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
        inactiveTrackColor: line,
      ),
      dividerTheme: const DividerThemeData(color: line),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    ),
    home: const Playground(),
  ),
);

class Playground extends StatefulWidget {
  const Playground({super.key});
  @override
  State<Playground> createState() => _PlaygroundState();
}

class _PlaygroundState extends State<Playground> {
  final view = GlobalKey<SpatialViewState>();
  final cache = <String, Future<SpatialMesh>>{};
  SpatialMesh? mesh;
  late SpatialScene s;
  String model = Island.harbor.name, material = '', message = '';
  bool light = true, gestures = true, failed = false;
  int paper = defaultPaper, tab = 0, taps = 0, fps = 30, shadow = 2;
  SpatialHitMode hit = SpatialHitMode.mesh;
  SpatialLights get l => s.lights;
  SpatialShadowMode get mode =>
      shadow == 2 ? SpatialShadowMode.projected : SpatialShadowMode.blob;
  @override
  void initState() {
    super.initState();
    final requested = Uri.base.queryParameters['model'];
    load(
      requested != null &&
              (islands.containsKey(requested) ||
                  characters.containsKey(requested))
          ? requested
          : model,
    );
  }

  Future<void> load(String id) async {
    setState(() {
      model = id;
      mesh = null;
      failed = false;
      message = '';
      taps = 0;
      shadow = islands.containsKey(id) ? 0 : 2;
      material = switch (id) {
        'harbor' => 'Coral',
        'marbles' => 'Mint',
        'alpine' => 'Cherry',
        'squirrel' => 'Shell',
        'pelican' => 'Ivory',
        _ => 'shell',
      };
      s = SpatialScene(
        id: id,
        yaw: -12,
        pitch: 15,
        zoom: .86,
        lights: const SpatialLights(
          power: .72,
          ambient: .46,
          fill: .24,
          rim: .21,
          shine: .08,
          shadow: .34,
          azimuth: -21,
          elevation: 71,
        ),
      );
    });
    try {
      final data = await (cache[id] ??= SpatialMesh.loadAsset(
        'assets/$id.glb',
      ));
      if (!mounted || id != model) return;
      setState(() {
        mesh = data;
        if (!data.triangles.any((face) => face.$5 == material)) {
          material = data.triangles.first.$5;
        }
        s =
            islands[id]?.scene(data) ??
            s.copyWith(animation: 'clip:${data.clips.keys.first}');
      });
    } catch (e) {
      cache.remove(id);
      debugPrint('$e');
      if (mounted && id == model) setState(() => failed = true);
    }
  }

  void update(SpatialScene value) => setState(() => s = value);
  void lights(SpatialLights value) => update(s.copyWith(lights: value));
  void reset() {
    setState(() {
      light = gestures = true;
      paper = defaultPaper;
      fps = 30;
      hit = SpatialHitMode.mesh;
    });
    load(model);
  }

  void touch(SpatialHit? h) => setState(() {
    message = h == null ? '组件接收了空白处的点击' : '选中 ${h.node} · ${h.material}';
    if (h != null) material = h.material;
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, c) {
          final narrow = c.maxWidth < 790;
          final tiny = c.maxWidth < 520;
          final stage = preview(narrow);
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: tiny ? 12 : 24,
                  vertical: tiny ? 8 : 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: teal,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.view_in_ar_outlined,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              c.maxWidth < 365
                                  ? 'Flutter 3D'
                                  : 'Flutter 3D Widget',
                              style: TextStyle(
                                fontSize: tiny ? 15 : 19,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -.6,
                              ),
                            ),
                            if (!narrow)
                              const Text(
                                '    /    Playground',
                                style: TextStyle(color: muted, fontSize: 16),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (tiny)
                      IconButton(
                        tooltip: '天气示例',
                        onPressed: openWeather,
                        icon: const Icon(Icons.thunderstorm_outlined),
                      )
                    else
                      TextButton.icon(
                        onPressed: openWeather,
                        icon: const Icon(Icons.thunderstorm_outlined),
                        label: const Text('天气示例'),
                      ),
                    if (tiny)
                      IconButton(
                        tooltip: '重置',
                        onPressed: reset,
                        icon: const Icon(Icons.restart_alt),
                      )
                    else
                      TextButton.icon(
                        onPressed: reset,
                        icon: const Icon(Icons.restart_alt),
                        label: const Text('重置'),
                      ),
                    if (!tiny) const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: mesh == null ? null : code,
                      icon: const Icon(Icons.code, size: 19),
                      label: Text(tiny ? '代码' : '查看代码'),
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.symmetric(
                          horizontal: tiny ? 10 : 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: narrow
                    ? ListView(
                        children: [
                          SizedBox(
                            height: (c.maxWidth + 110).clamp(388, 566),
                            child: stage,
                          ),
                          panel(),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(child: stage),
                          SizedBox(
                            height: double.infinity,
                            width: c.maxWidth > 1200 ? 380 : 340,
                            child: SingleChildScrollView(child: panel()),
                          ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    ),
  );

  void openWeather() {
    final island = islands[model] ?? Island.harbor;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ColoredBox(
          color: ink,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Miniatures(initial: island, showWeather: true),
            ),
          ),
        ),
      ),
    );
  }

  Widget preview(bool small) {
    final fg = paper == 3 ? Colors.white : ink;
    return ColoredBox(
      color: papers[paper],
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(child: CustomPaint(painter: _Dots(fg))),
          ),
          Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  small ? 14 : 26,
                  small ? 8 : 16,
                  small ? 14 : 26,
                  0,
                ),
                child: Row(
                  children: [
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: islands.containsKey(model) ? 'worlds' : model,
                        dropdownColor: papers[paper],
                        iconEnabledColor: fg,
                        style: TextStyle(
                          fontFamily: 'Playground',
                          fontWeight: FontWeight.w700,
                          fontSize: small ? 17 : 21,
                          color: fg,
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: 'worlds',
                            child: Text('微缩景观'),
                          ),
                          for (final e in characters.entries)
                            DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ),
                        ],
                        onChanged: (v) =>
                            load(v == 'worlds' ? Island.harbor.name : v!),
                      ),
                    ),
                    if (!small && mesh != null)
                      Text(
                        '    ${mesh!.triangles.length} 三角面',
                        style: TextStyle(
                          color: fg.withValues(alpha: .7),
                          fontSize: 12,
                        ),
                      ),
                    if (mesh != null)
                      Expanded(
                        child: Align(
                          alignment: small
                              ? Alignment.center
                              : Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _ModelFps(
                              key: ObjectKey(mesh),
                              view: view,
                              foreground: fg,
                              compact: small,
                            ),
                          ),
                        ),
                      )
                    else
                      const Spacer(),
                    for (final (i, color) in papers.indexed)
                      dot(
                        color,
                        i == paper,
                        () => setState(() => paper = i),
                        ['薄荷背景', '杏色背景', '浅蓝背景', '深色背景'][i],
                        fg,
                      ),
                  ],
                ),
              ),
              if (islands.containsKey(model))
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    small ? 14 : 26,
                    4,
                    small ? 14 : 26,
                    0,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: choices(
                      [for (final island in Island.values) island.label],
                      islands[model]?.index ?? -1,
                      (i) => load(Island.values[i].name),
                    ),
                  ),
                ),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned(
                          left: small && islands.containsKey(model) ? 0 : 6,
                          top: islands.containsKey(model) ? 6 : null,
                          bottom: islands.containsKey(model) ? null : 6,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: teal,
                              padding: EdgeInsets.symmetric(
                                horizontal: small ? 5 : 12,
                              ),
                            ),
                            onPressed: () => setState(() {
                              taps++;
                              message = '底层按钮收到点击 · $taps 次';
                            }),
                            icon: const Icon(
                              Icons.touch_app_outlined,
                              size: 17,
                            ),
                            label: Text('底层按钮 · $taps'),
                          ),
                        ),
                        if (mesh != null)
                          Listener(
                            onPointerSignal: (e) {
                              if (e is PointerScrollEvent &&
                                  gestures &&
                                  hit != SpatialHitMode.none) {
                                GestureBinding.instance.pointerSignalResolver
                                    .register(
                                      e,
                                      (_) => update(
                                        s.copyWith(
                                          zoom:
                                              (s.zoom - e.scrollDelta.dy * .001)
                                                  .clamp(.5, 2),
                                        ),
                                      ),
                                    );
                              }
                            },
                            child: SpatialView(
                              key: view,
                              mesh: mesh!,
                              scene: s,
                              onChanged: gestures ? update : null,
                              onTap: touch,
                              hitMode: hit,
                              lightingEnabled: light,
                              shadowEnabled: shadow != 0,
                              shadowMode: mode,
                              maxFps: fps == 0 ? null : fps,
                            ),
                          )
                        else
                          Center(
                            child: failed
                                ? FilledButton(
                                    onPressed: () => load(model),
                                    child: const Text('加载失败，重试'),
                                  )
                                : const CircularProgressIndicator(),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: small ? 4 : 10,
                ),
                child: Text(
                  message.isNotEmpty
                      ? message
                      : hit == SpatialHitMode.none
                      ? '模型已穿透，点击底层按钮试试'
                      : gestures
                      ? '拖动模型旋转  ·  滚轮或双指缩放  ·  点击选材质'
                      : '点击选材质',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg.withValues(alpha: .78),
                    fontSize: 12,
                  ),
                ),
              ),
              Container(
                color: Colors.white.withValues(alpha: .94),
                padding: EdgeInsets.symmetric(
                  horizontal: small ? 10 : 24,
                  vertical: small ? 2 : 10,
                ),
                child: Row(
                  children: [
                    IconButton.filled(
                      tooltip: s.paused ? '播放' : '暂停',
                      onPressed: mesh == null || s.animation == 'none'
                          ? null
                          : () => update(
                              s.copyWith(
                                paused: !s.paused,
                                progress: view.currentState?.clock.value ?? 0,
                              ),
                            ),
                      icon: Icon(s.paused ? Icons.play_arrow : Icons.pause),
                    ),
                    const SizedBox(width: 10),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: s.animation,
                        style: const TextStyle(
                          fontFamily: 'Playground',
                          color: ink,
                          fontSize: 14,
                        ),
                        items: [
                          for (final e in {
                            'none': '静止',
                            'spin': '旋转',
                            'float': '浮动',
                            'sway': '摇摆',
                            if (mesh != null)
                              for (final a in mesh!.clips.keys) 'clip:$a': a,
                          }.entries)
                            DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ),
                        ],
                        onChanged: (v) => update(
                          s.copyWith(animation: v, paused: false, progress: 0),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _Timeline(
                        view: view,
                        scene: s,
                        seek: (x) =>
                            update(s.copyWith(paused: true, progress: x)),
                      ),
                    ),
                    if (!small) const SizedBox(width: 16),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<double>(
                        value: s.speed,
                        items: [
                          for (final speed in [.5, 1.0, 1.5, 2.0])
                            DropdownMenuItem(
                              value: speed,
                              child: Text('$speed×'),
                            ),
                        ],
                        onChanged: (v) => update(s.copyWith(speed: v)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget dot(
    Color color,
    bool active,
    VoidCallback action,
    String name,
    Color border,
  ) => Tooltip(
    message: name,
    child: InkWell(
      onTap: action,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 30,
        height: 30,
        padding: const EdgeInsets.all(3),
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: active ? border : Colors.transparent,
            width: 2,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(color: Colors.black12),
          ),
        ),
      ),
    ),
  );
  Widget toggle(String label, bool value, ValueChanged<bool> changed) => Row(
    children: [
      Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
      const Spacer(),
      Switch(value: value, onChanged: changed),
    ],
  );
  Widget range(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> changed, {
    String unit = '',
  }) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Column(
      children: [
        Row(
          children: [
            Text(label),
            const Spacer(),
            Text(
              '${value.toStringAsFixed(max > 10 ? 0 : 2)}$unit',
              style: const TextStyle(color: teal, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          onChanged: changed,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ],
    ),
  );
  Widget choices(List<String> labels, int selected, ValueChanged<int> change) =>
      Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: const Color(0xffeff3f3),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            for (final (i, label) in labels.indexed)
              Expanded(
                child: Material(
                  color: selected == i ? Colors.white : Colors.transparent,
                  elevation: selected == i ? 1 : 0,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    onTap: () => change(i),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: selected == i ? teal : muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
  Widget title(String t) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 12),
    child: Text(
      t,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
    ),
  );
  Widget note(String t) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Text(
      t,
      style: const TextStyle(fontSize: 13, height: 1.65, color: muted),
    ),
  );
  Widget panel() => Padding(
    padding: const EdgeInsets.all(22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        choices(['光影', '材质', '镜头', '交互'], tab, (v) => setState(() => tab = v)),
        const SizedBox(height: 12),
        if (tab == 0) ...[
          toggle('实时光照', light, (v) => setState(() => light = v)),
          if (light) ...[
            choices(
              ['太阳', '点光', '聚光', '面光'],
              l.shape.index,
              (v) => lights(l.copyWith(shape: LightShape.values[v])),
            ),
            range('光照强度', l.power, 0, 2, (v) => lights(l.copyWith(power: v))),
          ],
          range(
            '水平角度',
            l.azimuth,
            -180,
            180,
            (v) => lights(l.copyWith(azimuth: v)),
            unit: '°',
          ),
          range(
            '光源高度角',
            l.elevation,
            5,
            90,
            (v) => lights(l.copyWith(elevation: v)),
            unit: '°',
          ),
          if (light) ...[
            range(
              '环境光',
              l.ambient,
              0,
              1,
              (v) => lights(l.copyWith(ambient: v)),
            ),
            range('轮廓光', l.rim, 0, 1, (v) => lights(l.copyWith(rim: v))),
          ],
          const Divider(height: 22),
          choices(
            ['关闭阴影', '椭圆阴影', '模型投影'],
            shadow,
            (v) => setState(() => shadow = v),
          ),
          if (shadow != 0)
            range('阴影浓度', l.shadow, 0, 1, (v) => lights(l.copyWith(shadow: v))),
          if (shadow == 2) note('拖动光源角度，观察地面投影随模型轮廓变化。俯视时更明显。'),
        ],
        if (tab == 1 && mesh != null) ...materials(),
        if (tab == 2) ...[
          toggle(
            '透视投影',
            s.perspective,
            (v) => update(s.copyWith(perspective: v)),
          ),
          if (s.perspective)
            range(
              '视场角',
              s.fov,
              20,
              75,
              (v) => update(s.copyWith(fov: v)),
              unit: '°',
            ),
          range(
            '水平旋转',
            s.yaw,
            -180,
            180,
            (v) => update(s.copyWith(yaw: v)),
            unit: '°',
          ),
          range(
            '俯仰角',
            s.pitch,
            -60,
            60,
            (v) => update(s.copyWith(pitch: v)),
            unit: '°',
          ),
          range(
            '缩放',
            s.zoom,
            .5,
            2,
            (v) => update(s.copyWith(zoom: v)),
            unit: '×',
          ),
          TextButton(
            onPressed: () => update(
              s.copyWith(
                yaw: islands[model]?.yaw ?? -12,
                pitch: islands[model]?.pitch ?? 15,
                zoom: islands[model]?.zoom ?? .86,
                perspective: false,
                fov: 38,
              ),
            ),
            child: const Text('恢复初始镜头'),
          ),
        ],
        if (tab == 3) ...[
          title('点击命中区域'),
          choices(
            ['模型轮廓', '整个方框', '全部穿透'],
            hit.index,
            (v) => setState(() {
              hit = SpatialHitMode.values[v];
              message = '';
            }),
          ),
          note(
            [
              '试点底层按钮。模型周围的空白可穿透，点到模型则选中材质。',
              '模型的方形区域会接收所有点击，包括底层按钮所在的空白。',
              '所有点击交给底层页面，模型也不再响应拖动。',
            ][hit.index],
          ),
          const Divider(height: 32),
          toggle('拖动与缩放', gestures, (v) => setState(() => gestures = v)),
          title('动画采样上限'),
          choices(
            ['15 FPS', '30 FPS', '不限'],
            [15, 30, 0].indexOf(fps),
            (i) => setState(() => fps = [15, 30, 0][i]),
          ),
          note('限制动画采样频率可减少计算量，播放速度保持不变。'),
        ],
      ],
    ),
  );
  List<Widget> materials() {
    final originals = <String, Color>{
      for (final face in mesh!.triangles) face.$5: face.$4,
    };
    final argb = s.colors[material] ?? originals[material]!.toARGB32();
    void paint(int color) =>
        update(s.copyWith(colors: {...s.colors, material: color}));
    return [
      title('当前材质'),
      DropdownButton<String>(
        isExpanded: true,
        value: material,
        items: [
          for (final m in originals.keys)
            DropdownMenuItem(value: m, child: Text(m)),
        ],
        onChanged: (v) => setState(() => material = v!),
      ),
      note('也可以直接点击模型上的部件来选取材质。'),
      title('材质颜色'),
      Wrap(
        spacing: 6,
        children: [
          for (final p in paints)
            dot(
              Color(p),
              argb % 0x1000000 == p % 0x1000000,
              () => paint((argb ~/ 0x1000000) * 0x1000000 + p % 0x1000000),
              Color(p).toString(),
              teal,
            ),
        ],
      ),
      range(
        '不透明度',
        (argb ~/ 0x1000000) / 255,
        0,
        1,
        (v) => paint((v * 255).round() * 0x1000000 + argb % 0x1000000),
      ),
      toggle(
        '隐藏材质',
        s.hidden.contains(material),
        (v) => update(
          s.copyWith(
            hidden: v
                ? ({...s.hidden, material})
                : ({...s.hidden}..remove(material)),
          ),
        ),
      ),
      TextButton(
        onPressed: () => update(s.copyWith(colors: {}, hidden: {})),
        child: const Text('还原所有材质'),
      ),
    ];
  }

  String f(double v) => v.toStringAsFixed(4);
  void code() {
    final snippet =
        """import 'package:flutter/material.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

Widget buildModel() => SpatialModel.asset(
  'assets/$model.glb',
  size: 360,
  gesturesEnabled: $gestures,
  hitMode: SpatialHitMode.${hit.name},
  lightingEnabled: $light,
  shadowEnabled: ${shadow != 0},
  shadowMode: SpatialShadowMode.${mode.name},
  maxFps: ${fps == 0 ? 'null' : fps},
  onTap: (hit) => debugPrint(hit?.material),
  scene: const SpatialScene(
    id: '$model',
    yaw: ${f(s.yaw)}, pitch: ${f(s.pitch)},
    zoom: ${f(s.zoom)},
    perspective: ${s.perspective}, fov: ${f(s.fov)},
    animation: '${s.animation}',
    speed: ${s.speed}, paused: ${s.paused},
    progress: ${f(s.progress)},
    lights: SpatialLights(
      shape: LightShape.${l.shape.name},
      power: ${f(l.power)}, ambient: ${f(l.ambient)},
      azimuth: ${f(l.azimuth)}, elevation: ${f(l.elevation)},
      fill: ${l.fill}, rim: ${f(l.rim)},
      shine: ${l.shine}, shadow: ${f(l.shadow)},
    ),
  )${s.colors.isEmpty && s.hidden.isEmpty ? '' : """.copyWith(
    colors: {${s.colors.entries.map((e) => "'${e.key}': 0x${e.value.toRadixString(16).padLeft(8, '0')}").join(', ')}},
    hidden: {${s.hidden.map((e) => "'$e'").join(', ')}},
  )"""},
);""";
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(14),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 640),
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Dart',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () async {
                      try {
                        await Clipboard.setData(ClipboardData(text: snippet));
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已复制 Dart 代码')),
                          );
                        }
                      } catch (_) {
                        if (ctx.mounted) {
                          showDialog<void>(
                            context: ctx,
                            builder: (_) => const AlertDialog(
                              content: Text('无法访问剪贴板，请手动选择代码复制。'),
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.copy, size: 16),
                    label: const Text('复制代码'),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              note('将 $model.glb 放到 assets/ 并在 pubspec.yaml 中声明。背景和底层按钮由页面提供。'),
              const SizedBox(height: 14),
              Flexible(
                child: Container(
                  color: ink,
                  padding: const EdgeInsets.all(14),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      snippet,
                      style: const TextStyle(
                        color: Color(0xffcef3e8),
                        fontSize: 13,
                        height: 1.6,
                        fontFamily: 'Playground',
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Timeline extends StatefulWidget {
  const _Timeline({
    required this.view,
    required this.scene,
    required this.seek,
  });
  final GlobalKey<SpatialViewState> view;
  final SpatialScene scene;
  final ValueChanged<double> seek;
  @override
  State<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<_Timeline> {
  AnimationController? clock;
  void bind() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final next = widget.view.currentState?.clock;
      if (next != clock) setState(() => clock = next);
    });
  }

  @override
  void initState() {
    super.initState();
    bind();
  }

  @override
  void didUpdateWidget(_Timeline old) {
    super.didUpdateWidget(old);
    bind();
  }

  @override
  Widget build(BuildContext context) => clock == null
      ? const SizedBox()
      : AnimatedBuilder(
          animation: clock!,
          builder: (_, _) => Slider(
            value: clock!.value,
            onChanged: widget.scene.animation == 'none' ? null : widget.seek,
          ),
        );
}

class _Dots extends CustomPainter {
  const _Dots(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: .105);
    for (double x = 12; x < size.width; x += 24) {
      for (double y = 12; y < size.height; y += 24) {
        canvas.drawCircle(Offset(x, y), .9, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dots old) => color != old.color;
}

/// Count actual model projections, independent of the animation sampling cap.
class _ModelFps extends StatefulWidget {
  const _ModelFps({
    super.key,
    required this.view,
    required this.foreground,
    required this.compact,
  });
  final GlobalKey<SpatialViewState> view;
  final Color foreground;
  final bool compact;

  @override
  State<_ModelFps> createState() => _ModelFpsState();
}

class _ModelFpsState extends State<_ModelFps> {
  late final Timer timer;
  final elapsed = Stopwatch();
  int previous = 0;
  int? rate;

  @override
  void initState() {
    super.initState();
    elapsed.start();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final count = widget.view.currentState?.projectionCount ?? 0;
      final micros = elapsed.elapsedMicroseconds;
      elapsed.reset();
      final next = count < previous || micros <= 0
          ? null
          : ((count - previous) * Duration.microsecondsPerSecond / micros)
                .round();
      previous = count;
      if (next != rate) setState(() => rate = next);
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Tooltip(
    message: '最近一秒模型重新投影的次数，静止时可为 0。与屏幕刷新率不同。',
    child: Container(
      margin: EdgeInsets.only(left: widget.compact ? 0 : 16),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: widget.foreground.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        "${widget.compact ? '' : '模型 '}${rate ?? '--'} FPS",
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: widget.foreground,
        ),
      ),
    ),
  );
}
