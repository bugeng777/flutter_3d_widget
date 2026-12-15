import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'panel.dart';

class SceneControls extends StatelessWidget {
  const SceneControls(
    this.tab,
    this.scene,
    this.change,
    this.material,
    this.choose,
    this.materials,
    this.clips,
    this.currentProgress, {
    super.key,
  });
  final int tab;
  final SpatialScene scene;
  final ValueChanged<SpatialScene> change;
  final String material;
  final ValueChanged<String> choose;
  final Map<String, Color> materials;
  final Map<String, double> clips;
  final double Function() currentProgress;

  Widget slider(
    String name,
    double value,
    double min,
    double max,
    SpatialScene Function(double) next,
    String unit,
  ) {
    return SizedBox(
      height: 47,
      child: Row(
        children: [
          SizedBox(width: 65, child: Text(name)),
          Expanded(
            child: Slider(
              key: ValueKey(name),
              value: value,
              min: min,
              max: max,
              activeColor: accent,
              onChanged: (v) => change(next(v)),
            ),
          ),
          SizedBox(
            width: 58,
            child: Text(
              '${value.toStringAsFixed(unit == '°' ? 0 : 2)}$unit',
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: accent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buttons(
    Map<String, String> choices,
    String active,
    ValueChanged<String> select,
  ) => Row(
    children: [
      for (final e in choices.entries)
        Expanded(
          child: TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              backgroundColor: e.key == active ? ink : Colors.transparent,
              foregroundColor: e.key == active ? Colors.white : ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => select(e.key),
            child: Text(e.value),
          ),
        ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final s = scene;
    final color = Color(
      scene.colors[material] ?? materials[material]!.toARGB32(),
    );
    final hidden = s.hidden.contains(material);
    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: ListView(
        primary: false,
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        children: [
          if (tab == 1) ...[
            buttons(
              {'ortho': '正交', 'persp': '透视'},
              s.perspective ? 'persp' : 'ortho',
              (v) => change(s.copyWith(perspective: v == 'persp')),
            ),
            slider('水平角', s.yaw, -180, 180, (v) => s.copyWith(yaw: v), '°'),
            slider('俯仰角', s.pitch, -60, 60, (v) => s.copyWith(pitch: v), '°'),
            slider('缩放', s.zoom, .5, 2, (v) => s.copyWith(zoom: v), '×'),
            if (s.perspective)
              slider('视场角', s.fov, 20, 75, (v) => s.copyWith(fov: v), '°'),
            const Text(
              '拖动模型调整角度，双指捏合缩放。',
              style: TextStyle(color: Colors.blueGrey),
            ),
          ],
          if (tab == 2) ...[
            buttons(
              {
                'none': '静止',
                'spin': '自转',
                'float': '悬浮',
                'sway': '摇摆',
                for (final clip in clips.keys)
                  'clip:$clip': clip == 'Wave'
                      ? '挥手'
                      : clip == 'Ride'
                      ? '骑行'
                      : clip == 'Acorn'
                      ? '松鼠'
                      : clip,
              },
              s.animation,
              (v) =>
                  change(s.copyWith(animation: v, paused: false, progress: 0)),
            ),
            slider('速度', s.speed, .25, 3, (v) => s.copyWith(speed: v), '×'),
            if (s.animation != 'none') ...[
              slider(
                '定格',
                s.progress,
                0,
                1,
                (v) => s.copyWith(paused: true, progress: v),
                '',
              ),
              TextButton.icon(
                onPressed: () => change(
                  s.copyWith(
                    paused: !s.paused,
                    progress: s.paused ? s.progress : currentProgress(),
                  ),
                ),
                icon: Icon(s.paused ? Icons.play_arrow : Icons.pause),
                label: Text(s.paused ? '继续播放' : '暂停'),
              ),
            ],
            Text(
              '每轮 ${((clips[s.clip] ?? 4) / s.speed).toStringAsFixed(2)} 秒',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const Text('拖动定格滑杆查看动作，静止会回到基础姿态。'),
          ],
          if (tab == 3) ...[
            Row(
              children: [
                Expanded(
                  child: DropdownButton<String>(
                    value: material,
                    isExpanded: true,
                    items: [
                      for (final name in materials.keys)
                        DropdownMenuItem(value: name, child: Text(name)),
                    ],
                    onChanged: (v) => choose(v!),
                  ),
                ),
                IconButton(
                  tooltip: hidden ? '显示材质' : '隐藏材质',
                  onPressed: () {
                    final h = {...s.hidden};
                    hidden ? h.remove(material) : h.add(material);
                    change(s.copyWith(hidden: h));
                  },
                  icon: Icon(hidden ? Icons.visibility_off : Icons.visibility),
                ),
                TextButton(
                  onPressed: () => change(
                    s.patch({
                      'colors': {material: null},
                      'hidden': s.hidden.where((x) => x != material).toList(),
                    }),
                  ),
                  child: const Text('还原材质'),
                ),
              ],
            ),
            Row(
              children: [
                for (final rgb in [
                  0xf4f8ff,
                  0xffb83d,
                  0xff6255,
                  0xfc73cc,
                  0x8b77ff,
                  0x425ffa,
                  0x3ceac9,
                  0x192835,
                ])
                  Expanded(
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      tooltip: '#${rgb.toRadixString(16)}',
                      onPressed: () => change(
                        s.copyWith(
                          colors: {...s.colors, material: 0xff000000 | rgb},
                        ),
                      ),
                      icon: Container(
                        width: 29,
                        height: 29,
                        decoration: BoxDecoration(
                          color: Color(0xff000000 | rgb),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: (color.toARGB32() & 0xffffff) == rgb
                                ? accent
                                : Colors.black12,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            slider(
              '不透明度',
              color.a,
              0,
              1,
              (v) => s.copyWith(
                colors: {
                  ...s.colors,
                  material: color.withValues(alpha: v).toARGB32(),
                },
              ),
              '',
            ),
            const Text(
              '点模型选材质。共享同一材质的零件会一起变化。隐藏或完全透明时允许点击穿透。',
              style: TextStyle(color: Colors.blueGrey),
            ),
          ],
        ],
      ),
    );
  }
}

class SceneEditor extends StatefulWidget {
  const SceneEditor(this.scene, this.apply, {super.key});
  final SpatialScene scene;
  final void Function(Map<String, dynamic>, bool) apply;
  @override
  State<SceneEditor> createState() => _SceneEditorState();
}

class _SceneEditorState extends State<SceneEditor> {
  late final input = TextEditingController(
    text: const JsonEncoder.withIndent('  ').convert(widget.scene.toJson()),
  );
  String? error;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void apply(bool replace) {
    try {
      final value = jsonDecode(input.text);
      if (value is! Map<String, dynamic>) {
        throw const FormatException('需要 JSON 对象');
      }
      widget.apply(value, replace);
      Navigator.pop(context);
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('场景 JSON')),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Expanded(
              child: TextField(
                controller: input,
                expands: true,
                maxLines: null,
                minLines: null,
                autocorrect: false,
                smartQuotesType: SmartQuotesType.disabled,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
            ),
            if (error != null)
              Text(
                error!,
                style: const TextStyle(color: Colors.red),
                maxLines: 2,
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(onPressed: input.clear, child: const Text('清空')),
                OutlinedButton(
                  onPressed: () => apply(false),
                  child: const Text('增量更新'),
                ),
                FilledButton(
                  onPressed: () => apply(true),
                  child: const Text('替换场景'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
