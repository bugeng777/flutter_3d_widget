part of 'miniatures.dart';

BoxDecoration _sky(Island island) => BoxDecoration(
  gradient: RadialGradient(
    center: const Alignment(.48, -.43),
    radius: 1.02,
    colors: switch (island) {
      Island.harbor => const [
        Color(0xff476d84),
        Color(0xff132b41),
        Color(0xff0b182b),
      ],
      Island.marbles => const [
        Color(0xffac5d57),
        Color(0xff412647),
        Color(0xff211932),
      ],
      Island.alpine => const [
        Color(0xff7b95c0),
        Color(0xff2b4367),
        Color(0xff142540),
      ],
    },
  ),
);

class _Weather extends StatefulWidget {
  const _Weather(this.island, this.mesh);
  final Island island;
  final SpatialMesh mesh;
  @override
  State<_Weather> createState() => _WeatherState();
}

class _WeatherState extends State<_Weather>
    with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();
  late SpatialScene scene = widget.island
      .scene(widget.mesh)
      .copyWith(zoom: .76);
  int hour = 0;
  bool effects = true;
  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  Widget layer(bool near) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(painter: _Precipitation(clock, widget.island, near)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final island = widget.island;
    final (weather, temp, icon) = switch (island) {
      Island.harbor => ('阵雨', 16, Icons.water_drop_outlined),
      Island.marbles => ('流萤', 24, Icons.auto_awesome),
      Island.alpine => ('小雪', -3, Icons.ac_unit),
    };
    final temperatures = [
      for (final d in [0, -1, -1, -2, -3, -3, -4, -3, -3, -4, -5, -4]) temp + d,
    ];
    return ClipRect(
      child: LayoutBuilder(
        builder: (context, size) {
          final side = math.min(size.maxHeight * .56, size.maxWidth);
          return Stack(
            fit: StackFit.expand,
            children: [
              ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          island.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: effects ? '关闭粒子' : '开启粒子',
                        color: Colors.white,
                        icon: Icon(
                          effects
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () => setState(() {
                          effects = !effects;
                          if (effects) {
                            clock.repeat();
                          } else {
                            clock.stop();
                          }
                        }),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: math.max(112, side * .94),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${temperatures[hour]}°',
                            style: const TextStyle(
                              fontSize: 54,
                              color: Colors.white,
                              fontWeight: FontWeight.w300,
                            ),
                          ),
                          Text(
                            '$weather  ·  ${12 + hour}:00',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Text(
                    '逐小时预报   /   模拟数据',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (int i = 0; i < temperatures.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: hour == i
                            ? const Color(0x443fbedd)
                            : Colors.white.withValues(alpha: .09),
                        borderRadius: BorderRadius.circular(18),
                        child: ListTile(
                          key: ValueKey('hour-$i'),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          onTap: () => setState(() => hour = i),
                          leading: Icon(icon, color: Colors.white),
                          title: Text(
                            '${12 + i}:00',
                            style: const TextStyle(color: Colors.white),
                          ),
                          trailing: Text(
                            '${temperatures[i]}°',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (effects) layer(false),
              Positioned(
                top: 48,
                right: -side * .075,
                width: side,
                height: side,
                child: SpatialView(
                  mesh: widget.mesh,
                  scene: scene,
                  shadowEnabled: false,
                  maxFps: 30,
                  onChanged: (next) => setState(() => scene = next),
                  onTap: (_) => setState(
                    () => scene = scene.copyWith(
                      yaw: island.yaw,
                      pitch: island.pitch,
                      zoom: .76,
                    ),
                  ),
                ),
              ),
              if (effects) layer(true),
            ],
          );
        },
      ),
    );
  }
}

// Two independent depth planes. The Flutter list retains all uncovered hits.
class _Precipitation extends CustomPainter {
  _Precipitation(this.clock, this.island, this.near) : super(repaint: clock);
  final Animation<double> clock;
  final Island island;
  final bool near;
  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final rng = math.Random(near ? 45 : 12);
    final rain = island == Island.harbor;
    final glow = island == Island.marbles;
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = near ? 1.3 : .8;
    final count = glow
        ? 38
        : near
        ? 55
        : 130;
    for (int i = 0; i < count; i++) {
      final x = rng.nextDouble() * size.width;
      final seed = rng.nextDouble();
      final depth = (near ? .65 : .2) + rng.nextDouble() * .34;
      final phase =
          (seed +
              t *
                  (rain
                      ? (depth * 7).round() + 4
                      : near
                      ? 2
                      : 1)) %
          1;
      final y = phase * (size.height + 40) - 20;
      final a = (seed + t) * math.pi * 2;
      if (rain) {
        final p = Offset((x - y * .19) % size.width, y);
        final length = depth * 22;
        paint.color = const Color(0xffcdeeff).withValues(alpha: depth * .54);
        canvas.drawLine(p, p + Offset(-length * .19, length), paint);
      } else if (glow) {
        final p = Offset(
          x + math.sin(a) * 16,
          (seed * size.height) + math.cos(2 * a) * 13,
        );
        paint.color = const Color(
          0xffffdf79,
        ).withValues(alpha: depth * (.64 + .34 * math.sin(3 * a)));
        canvas.drawCircle(p, depth * 2, paint);
        paint.color = paint.color.withValues(alpha: .07);
        canvas.drawCircle(p, depth * 6, paint);
      } else {
        paint.color = Colors.white.withValues(alpha: depth * .85);
        canvas.drawCircle(
          Offset(x + math.sin(2 * a) * 21, y),
          depth * 3.1,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Precipitation old) =>
      old.island != island || old.near != near || old.clock != clock;
}
