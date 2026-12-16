part of 'relay.dart';

extension _Stage on _Site {
  String get mode => switch (this) {
    _Site.echo => '白模',
    _Site.prism => '光影',
    _Site.mooring => '风雪',
  };

  IconData get symbol => switch (this) {
    _Site.echo => Icons.view_in_ar_outlined,
    _Site.prism => Icons.light_mode_outlined,
    _Site.mooring => Icons.ac_unit,
  };

  Color accent(bool night) => night ? _silver : _ink;

  Color sky(bool night) => switch (this) {
    _Site.echo => night ? _ink : _paper,
    _Site.prism => night ? const Color(0xff101216) : const Color(0xfffafbfc),
    _Site.mooring => night ? const Color(0xff1b2028) : const Color(0xfff0f3f7),
  };
}

class _PrismSettings {
  bool lighting = true, rim = true, shadow = true;
  double power = 1.08, azimuth = -58, ambient = .17;

  SpatialLights get lights => SpatialLights(
    power: power,
    azimuth: azimuth,
    elevation: 36,
    ambient: ambient,
    rimTint: _silver,
    fill: .12,
    rim: rim ? .52 : 0,
    shine: .38,
    roughness: .28,
    shadow: .68,
  );
}

class _DockSettings {
  bool snow = true, playing = true, gusts = true;
  double density = .85, wind = .8, fog = .8, speed = 1, progress = 0;
}

class _StationTabs extends StatelessWidget {
  const _StationTabs(this.site, this.night, this.tuned, this.select);
  final _Site site;
  final bool night;
  final Set<_Site> tuned;
  final ValueChanged<_Site> select;

  @override
  Widget build(BuildContext context) {
    final ink = night ? _paper : _ink;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in _Site.values)
          Expanded(
            child: Semantics(
              button: true,
              selected: s == site,
              child: InkWell(
                onTap: () => select(s),
                child: Column(
                  children: [
                    SizedBox(
                      height: 8,
                      child: Row(
                        children: [
                          for (int i = 0; i < 13; i++)
                            Expanded(
                              child: Center(
                                child: i == 6 && s == site
                                    ? Transform.rotate(
                                        angle: math.pi / 4,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: night ? _iceBlue : _blue,
                                            boxShadow: const [
                                              BoxShadow(
                                                color: _silver,
                                                blurRadius: 6,
                                                spreadRadius: 1,
                                              ),
                                            ],
                                          ),
                                          child: const SizedBox.square(
                                            dimension: 7,
                                          ),
                                        ),
                                      )
                                    : Container(
                                        width: 1,
                                        height: i % 3 == 0 ? 7 : 3,
                                        color: ink.withAlpha(105),
                                      ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        decoration: ShapeDecoration(
                          gradient: site == s
                              ? const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xffb9c2ce),
                                    _paper,
                                    Color(0xffd3d9e0),
                                    Color(0xfff4f6f9),
                                  ],
                                  stops: [0, .36, .73, 1],
                                )
                              : null,
                          shadows: site == s
                              ? [
                                  BoxShadow(
                                    color: night
                                        ? _silver.withAlpha(65)
                                        : _ink.withAlpha(29),
                                    blurRadius: 10,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                          shape: BeveledRectangleBorder(
                            side: BorderSide(
                              color: site == s
                                  ? (night ? _paper : const Color(0xffafb9c5))
                                  : Colors.transparent,
                            ),
                            borderRadius: const BorderRadius.only(
                              bottomRight: Radius.circular(12),
                            ),
                          ),
                        ),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Builder(
                            builder: (context) {
                              final color = site == s
                                  ? _ink
                                  : ink.withAlpha(190);
                              return Row(
                                children: [
                                  Icon(
                                    tuned.contains(s)
                                        ? Icons.check_circle_outlined
                                        : s.symbol,
                                    size: 22,
                                    color: color,
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _label(s.title, 14, color, 1),
                                      _label(
                                        '${s.number} / ${s.mode}',
                                        10,
                                        color.withAlpha(200),
                                        1,
                                      ),
                                    ],
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// Keep controls in the story slot, leaving the 3D view interactive.
class _Parameters extends StatelessWidget {
  const _Parameters({
    required this.site,
    required this.night,
    required this.prism,
    required this.dock,
    required this.update,
    required this.restore,
    required this.close,
    required this.progress,
  });
  final _Site site;
  final bool night;
  final _PrismSettings prism;
  final _DockSettings dock;
  final void Function(VoidCallback) update;
  final VoidCallback restore, close;
  final double Function() progress;

  @override
  Widget build(BuildContext context) {
    final fg = night ? _paper : _ink;
    final accent = site.accent(night);
    Widget toggle(
      String label,
      bool on,
      ValueChanged<bool> change, {
      bool enabled = true,
    }) {
      final color = !enabled
          ? fg.withAlpha(100)
          : on
          ? accent
          : fg;
      return Expanded(
        child: Semantics(
          toggled: enabled && on,
          child: TextButton.icon(
            style: TextButton.styleFrom(
              shape: const RoundedRectangleBorder(),
              foregroundColor: color,
              backgroundColor: color.withAlpha(on && enabled ? 32 : 9),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: Icon(
              enabled && on
                  ? Icons.check_box_outlined
                  : Icons.check_box_outline_blank,
              color: enabled && on ? (night ? _iceBlue : _blue) : color,
              size: 17,
            ),
            label: FittedBox(child: _label(label, 13, color, .5)),
            onPressed: enabled ? () => update(() => change(!on)) : null,
          ),
        ),
      );
    }

    Widget slider(
      String label,
      double value,
      double min,
      double max,
      String unit,
      ValueChanged<double>? change,
    ) {
      final readout = switch (unit) {
        '%' => (100 * value).round().toString(),
        '°' => value.round().toString(),
        _ => value.toStringAsFixed(2),
      };
      return Expanded(
        child: Row(
          children: [
            SizedBox(
              width: 62,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: _label(label, 13, fg, .5),
              ),
            ),
            Expanded(
              child: Slider(
                key: ValueKey(label),
                value: value,
                min: min,
                max: max,
                activeColor: accent,
                inactiveColor: fg.withAlpha(45),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                onChanged: change == null
                    ? null
                    : (v) => update(() => change(v)),
                semanticFormatterCallback: (_) => '$label $readout$unit',
              ),
            ),
            SizedBox(
              width: 54,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: _label(
                  '$readout$unit',
                  13,
                  change == null ? fg.withAlpha(120) : accent,
                  .2,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ColoredBox(
      color: site.sky(night).withAlpha(245),
      child: Column(
        children: [
          SizedBox(
            height: 40,
            child: Row(
              children: [
                Icon(site.symbol, color: accent, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: _label('${site.title} / ${site.mode}参数', 15, fg, .5),
                  ),
                ),
                TextButton(onPressed: restore, child: _label('重置', 13, accent)),
                IconButton(
                  tooltip: '收起参数',
                  onPressed: close,
                  icon: Icon(Icons.close, color: fg, size: 20),
                ),
              ],
            ),
          ),
          if (site == _Site.prism) ...[
            Row(
              children: [
                toggle('光照', prism.lighting, (v) => prism.lighting = v),
                const SizedBox(width: 6),
                toggle(
                  '轮廓光',
                  prism.rim,
                  (v) => prism.rim = v,
                  enabled: prism.lighting,
                ),
                const SizedBox(width: 6),
                toggle('投影', prism.shadow, (v) => prism.shadow = v),
              ],
            ),
            slider(
              '光源方位',
              prism.azimuth,
              -180,
              180,
              '°',
              prism.lighting || prism.shadow ? (v) => prism.azimuth = v : null,
            ),
            slider(
              '主光强度',
              prism.power,
              0,
              2,
              '×',
              prism.lighting ? (v) => prism.power = v : null,
            ),
            slider(
              '环境光',
              prism.ambient,
              0,
              1,
              '%',
              prism.lighting ? (v) => prism.ambient = v : null,
            ),
          ] else ...[
            Row(
              children: [
                toggle('降雪', dock.snow, (v) => dock.snow = v),
                const SizedBox(width: 6),
                toggle('阵风', dock.gusts, (v) => dock.gusts = v),
                const SizedBox(width: 6),
                toggle('飞艇动画', dock.playing, (v) {
                  if (!v) dock.progress = progress();
                  dock.playing = v;
                }),
              ],
            ),
            slider(
              '降雪量',
              dock.density,
              0,
              1,
              '%',
              dock.snow ? (v) => dock.density = v : null,
            ),
            slider('横向风力', dock.wind, -1, 1, '%', (v) => dock.wind = v),
            slider('冰雾浓度', dock.fog, 0, 1, '%', (v) => dock.fog = v),
            slider('动画速度', dock.speed, .25, 3, '×', (v) => dock.speed = v),
          ],
        ],
      ),
    );
  }
}
