import 'package:flutter/material.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

const presets = {
  '柔光棚': SpatialLights(),
  '暖阳': SpatialLights(
    azimuth: 54,
    elevation: 20,
    temperature: 3200,
    power: 1.28,
    ambient: .16,
    fill: .22,
    rim: .65,
    rimTint: Color(0xffffb277),
  ),
  '霓虹': SpatialLights(
    shape: LightShape.point,
    azimuth: -52,
    elevation: 10,
    power: 1.65,
    tint: Color(0xff638cff),
    rimTint: Color(0xffff4ab8),
    ambient: .09,
    fill: .08,
    rim: 1.4,
    shine: .6,
    emission: 1.3,
  ),
  '追光': SpatialLights(
    shape: LightShape.spot,
    cone: 38,
    azimuth: 24,
    elevation: 42,
    ambient: .06,
    fill: .04,
    power: 1.75,
    softness: .48,
    rim: .18,
  ),
};
const accent = Color(0xff16645a);
const ink = Color(0xff172d36);

class LightPanel extends StatefulWidget {
  const LightPanel(this.lights, this.change, {super.key});
  final SpatialLights lights;
  final ValueChanged<SpatialLights> change;
  @override
  State<LightPanel> createState() => _PanelState();
}

class _PanelState extends State<LightPanel> {
  int tab = 0;
  Widget options(
    List<String> labels,
    int active,
    ValueChanged<int> set, {
    bool tabs = false,
  }) => Row(
    children: [
      for (int i = 0; i < labels.length; i++)
        Expanded(
          child: Semantics(
            selected: active == i,
            button: true,
            child: InkWell(
              onTap: () => set(i),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active == i
                      ? (tabs ? ink : const Color(0xffd6f3e9))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: active == i
                        ? (tabs ? Colors.white : accent)
                        : const Color(0xff61727d),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget knob(
    String label,
    double value,
    double min,
    double max,
    SpatialLights Function(double) update, {
    String unit = '',
    int digits = 2,
  }) => SizedBox(
    height: 46,
    child: Row(
      children: [
        SizedBox(
          width: 68,
          child: Text(label, style: const TextStyle(fontSize: 14, color: ink)),
        ),
        Expanded(
          child: Slider(
            key: ValueKey(label),
            value: value,
            min: min,
            max: max,
            activeColor: accent,
            inactiveColor: const Color(0xffe1e9e9),
            onChanged: (v) => widget.change(update(v)),
            semanticFormatterCallback: (v) =>
                '$label ${v.toStringAsFixed(digits)}$unit',
          ),
        ),
        SizedBox(
          width: 64,
          child: Text(
            '${value.toStringAsFixed(digits)}$unit',
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: accent,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );

  Widget palette(
    String label,
    Color current,
    SpatialLights Function(Color) update,
  ) {
    const colors = {
      '白': 0xffffffff,
      '金': 0xffffb277,
      '红': 0xffff6454,
      '粉': 0xffff4ab8,
      '紫': 0xffae78ff,
      '蓝': 0xff638cff,
      '天蓝': 0xff75cbff,
      '青': 0xff48efd1,
    };
    return Row(
      children: [
        SizedBox(width: 62, child: Text(label)),
        for (final e in colors.entries)
          Expanded(
            child: Semantics(
              label: '$label${e.key}',
              selected: current == Color(e.value),
              button: true,
              child: InkWell(
                onTap: () => widget.change(update(Color(e.value))),
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  child: Container(
                    width: 27,
                    height: 27,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(e.value),
                      border: Border.all(
                        color: current == Color(e.value) ? ink : Colors.black12,
                        width: current == Color(e.value) ? 2.5 : 1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.lights;
    final mode = l.shape;
    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
        child: Column(
          children: [
            options(
              ['主光', '光色', '辅光', '表面'],
              tab,
              (i) => setState(() => tab = i),
              tabs: true,
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Scrollbar(
                thumbVisibility: true,
                child: ListView(
                  key: ValueKey((tab, mode)),
                  primary: true,
                  padding: const EdgeInsets.only(bottom: 14),
                  children: [
                    if (tab == 0) ...[
                      options(
                        ['平行光', '点光', '聚光', '面光'],
                        mode.index,
                        (i) => widget.change(
                          l.copyWith(shape: LightShape.values[i]),
                        ),
                      ),
                      knob('强度', l.power, 0, 3, (v) => l.copyWith(power: v)),
                      knob(
                        '方位角',
                        l.azimuth,
                        -180,
                        180,
                        (v) => l.copyWith(azimuth: v),
                        unit: '°',
                        digits: 0,
                      ),
                      knob(
                        '仰角',
                        l.elevation,
                        -90,
                        90,
                        (v) => l.copyWith(elevation: v),
                        unit: '°',
                        digits: 0,
                      ),
                      if (mode != LightShape.sun)
                        knob(
                          '距离',
                          l.distance,
                          1,
                          10,
                          (v) => l.copyWith(distance: v),
                        ),
                      if (mode == LightShape.spot) ...[
                        knob(
                          '锥角',
                          l.cone,
                          5,
                          130,
                          (v) => l.copyWith(cone: v),
                          unit: '°',
                          digits: 0,
                        ),
                        knob(
                          '柔边',
                          l.softness,
                          0,
                          1,
                          (v) => l.copyWith(softness: v),
                        ),
                      ],
                      if (mode == LightShape.area)
                        knob(
                          '灯面宽度',
                          l.width,
                          .1,
                          10,
                          (v) => l.copyWith(width: v),
                        ),
                    ],
                    if (tab == 0)
                      Text(
                        switch (mode) {
                          LightShape.sun => '方位角 0° 为正面，±180° 为背光。',
                          LightShape.point => '光源越近，近处和远处的亮度差异越明显。',
                          LightShape.spot => '锥角控制照亮范围，柔边控制明暗过渡。',
                          LightShape.area => '灯面越宽，照明方向越分散。',
                        },
                        style: const TextStyle(
                          color: Colors.blueGrey,
                          fontSize: 13,
                        ),
                      ),
                    if (tab == 1) ...[
                      palette('主光色', l.tint, (v) => l.copyWith(tint: v)),
                      knob(
                        '色温',
                        l.temperature,
                        2000,
                        11000,
                        (v) => l.copyWith(temperature: v),
                        unit: ' K',
                        digits: 0,
                      ),
                      knob(
                        '曝光',
                        l.exposure,
                        -3,
                        3,
                        (v) => l.copyWith(exposure: v),
                        unit: ' EV',
                        digits: 1,
                      ),
                      palette('轮廓色', l.rimTint, (v) => l.copyWith(rimTint: v)),
                    ],
                    if (tab == 2) ...[
                      knob(
                        '环境光',
                        l.ambient,
                        0,
                        1,
                        (v) => l.copyWith(ambient: v),
                      ),
                      knob('补光', l.fill, 0, 1.5, (v) => l.copyWith(fill: v)),
                      knob('轮廓光', l.rim, 0, 2, (v) => l.copyWith(rim: v)),
                      knob(
                        '接触阴影',
                        l.shadow,
                        0,
                        1,
                        (v) => l.copyWith(shadow: v),
                      ),
                    ],
                    if (tab == 3) ...[
                      knob('高光', l.shine, 0, 1.5, (v) => l.copyWith(shine: v)),
                      knob(
                        '粗糙度',
                        l.roughness,
                        0,
                        1,
                        (v) => l.copyWith(roughness: v),
                      ),
                      knob(
                        '自发光',
                        l.emission,
                        0,
                        2,
                        (v) => l.copyWith(emission: v),
                      ),
                      const Text(
                        '自发光作用于眼睛和胸环，不会照亮其他部件。',
                        style: TextStyle(color: Colors.blueGrey, fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
