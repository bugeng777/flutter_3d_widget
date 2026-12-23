import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

import 'relay.dart';
import 'snow_pavement.dart';

part 'dusk.dart';

const _stops = [
  ('08:10', '河口湖站', Icons.train_outlined),
  ('08:45', '天上山缆车', Icons.tram_outlined),
  ('09:30', '富士山观景台', Icons.landscape_outlined),
  ('10:20', '河口湖游船', Icons.directions_boat_outlined),
  ('11:40', '湖畔咖啡馆', Icons.local_cafe_outlined),
  ('12:30', '吉田乌冬面', Icons.ramen_dining),
  ('13:40', '音乐森林美术馆', Icons.piano_outlined),
  ('14:30', '枫叶回廊', Icons.park_outlined),
  ('15:20', '大石公园', Icons.local_florist_outlined),
  ('16:50', '长崎公园日落', Icons.wb_twilight),
  ('17:30', '空之便利店', Icons.storefront_outlined),
  ('18:10', '湖畔温泉', Icons.hot_tub_outlined),
];

const _peach = Color(0xffffbf93);
const _milk = Color(0xfffff9f2);

/// A real Flutter list sandwiched between two depth layers of the same landscape.
class FujiTrip extends StatefulWidget {
  const FujiTrip({super.key});

  @override
  State<FujiTrip> createState() => _FujiTripState();
}

// One lateral camera move and one dolly. Depth is inverse distance,
// relative to the shop. Distant layers move and magnify less.
class _DuskCamera {
  _DuskCamera(this.center, this.ground, this.scale, this.pan, this.zoom);
  final double center, ground, scale, pan, zoom;

  double zoomAt(double depth) => 1 / (1 - depth * (1 - 1 / zoom));
  double shiftAt(double depth) => scale * pan * depth * zoomAt(depth);
  double get side => scale * zoom;
  double get x => center + scale * .006 + shiftAt(1);
  late final shop = SpatialScene(
    id: 'sora',
    perspective: true,
    yaw: 2 + math.atan(pan / 1.45) * 180 / math.pi,
  );
}

class _FujiTripState extends State<FujiTrip>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  final _visited = {0, 1};
  final _shop = SpatialMesh.loadAsset('assets/sora.glb', normalize: false);
  bool _scenic = false;
  bool _snowing = false;
  int? _last;
  final _pan = ValueNotifier(0.0);
  late final _zoom = AnimationController(
    vsync: this,
    lowerBound: 1,
    upperBound: 2.2,
    value: 1,
  );
  late final _motion = Listenable.merge([_pan, _zoom]);
  double _startZoom = 1;

  void _drag(double dx, double scale) {
    _pan.value = (_pan.value + dx / scale).clamp(-.23, .23);
  }

  @override
  void dispose() {
    _zoom.dispose();
    _pan.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toggle(int i) {
    setState(() {
      if (!_visited.add(i)) _visited.remove(i);
      _last = i;
    });
  }

  void _relay() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('白昼中继'), toolbarHeight: 44),
          body: const RelayHome(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xff151834),
        body: TweenAnimationBuilder<double>(
          tween: Tween(end: _scenic ? 1 : 0),
          duration: const Duration(milliseconds: 740),
          curve: Curves.easeInOutCubic,
          builder: (context, close, _) => LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth, h = box.maxHeight;
              final wide = w > h;
              final panel = math.min(438.0, wide ? w * .47 : w - 32);
              final listTop = wide
                  ? safe.top + 66
                  : math.max(safe.top + 83, h * .347);
              final ground = h * (.838 - (wide ? .05 : .13) * close);
              final scale = wide
                  ? math.min(w * .63, h * 1.23)
                  : math.min(w * 1.05, h * .64);
              final ridge = math.min(w * 1.52, h * .79);
              final center = wide ? w * (.646 - close * .146) : w * .5;
              final left = wide
                  ? math.max(safe.left + 12, w * .48 - panel)
                  : (w - panel) / 2;
              final list = Positioned(
                top: listTop,
                left: left,
                width: panel,
                bottom: h * .162,
                child: IgnorePointer(
                  ignoring: _scenic,
                  child: AnimatedOpacity(
                    opacity: _scenic ? 0 : 1,
                    duration: const Duration(milliseconds: 320),
                    // Stop hit testing at the panel, including its header
                    // and padding, without competing with child recognizers.
                    child: Listener(
                      behavior: HitTestBehavior.opaque,
                      child: _Itinerary(
                        scroll: _scroll,
                        visited: _visited,
                        toggle: _toggle,
                        tail: scale * .29,
                      ),
                    ),
                  ),
                ),
              );
              return AnimatedBuilder(
                animation: _motion,
                builder: (context, _) {
                  final camera = _DuskCamera(
                    center,
                    ground,
                    scale,
                    _pan.value,
                    1 + close * (_zoom.value * 1.14 - 1),
                  );
                  // The distant summit keeps its orientation. Only the
                  // sightline shifts, by less than 2% of the shop's travel.
                  const far = .018;
                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      const Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(painter: _Sky()),
                        ),
                      ),
                      // The mesh radius is about .86 of the authored width.
                      // Double the paint bounds at half zoom so the flanks are
                      // clipped by the screen, never by a moving model viewport.
                      Positioned(
                        left:
                            center - ridge + ridge * .03 + camera.shiftAt(far),
                        top: (wide ? h * .534 : listTop + ridge * .123) - ridge,
                        width: ridge * 2,
                        height: ridge * 2,
                        child: SpatialModel.asset(
                          'assets/fuji.glb',
                          key: const ValueKey('mountain'),
                          size: ridge * 2,
                          normalize: false,
                          lightingEnabled: false,
                          shadowEnabled: false,
                          gesturesEnabled: false,
                          hitMode: SpatialHitMode.none,
                          scene: SpatialScene(
                            id: 'fuji',
                            zoom: .5 * camera.zoomAt(far),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(painter: _Valley(listTop, camera)),
                        ),
                      ),
                      Positioned.fill(
                        child: SpatialBlizzard(
                          enabled: _snowing,
                          snowStyle: SpatialSnowStyle.softFlakes,
                          snowfall: 1,
                          fallSpeed: .12,
                          flakeSize: 1.9,
                          wind: .012,
                          gusts: false,
                          fog: .18,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Positioned.fill(
                                child: !_scenic
                                    ? GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onHorizontalDragUpdate: (d) =>
                                            _drag(d.delta.dx, scale),
                                      )
                                    : GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onScaleStart: (_) {
                                          _zoom.stop();
                                          _startZoom = _zoom.value;
                                        },
                                        onScaleUpdate: (d) {
                                          _drag(
                                            d.focalPointDelta.dx,
                                            scale * _zoom.value * 1.14,
                                          );
                                          _zoom.value = _startZoom * d.scale;
                                        },
                                        onDoubleTap: () => _zoom.animateTo(
                                          _zoom.value > 1 ? 1 : 1.75,
                                          duration: const Duration(
                                            milliseconds: 340,
                                          ),
                                          curve: Curves.easeInOutCubic,
                                        ),
                                      ),
                              ),
                              list,
                              if (!wide)
                                Positioned(
                                  top: ground - scale * .272,
                                  height: scale * .272,
                                  left: 0,
                                  right: 0,
                                  child: const IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Color(0x00191a2c),
                                            Color(0xff191a2c),
                                          ],
                                          stops: [0, .55],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: RepaintBoundary(
                                    child: CustomPaint(painter: _Road(camera)),
                                  ),
                                ),
                              ),
                              Positioned.fill(
                                child: FutureBuilder<SpatialMesh>(
                                  future: _shop,
                                  builder: (context, snapshot) {
                                    if (snapshot.hasError) {
                                      return const Center(
                                        child: Icon(
                                          Icons.broken_image_outlined,
                                          color: _milk,
                                        ),
                                      );
                                    }
                                    if (!snapshot.hasData) {
                                      return const SizedBox.shrink();
                                    }
                                    return _Storefront(
                                      snapshot.requireData,
                                      camera,
                                    );
                                  },
                                ),
                              ),
                              if (_snowing)
                                Positioned(
                                  top: camera.ground,
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: SnowPavement(
                                    center: camera.x,
                                    span: camera.side,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        top: safe.top + 6,
                        left: safe.left + 18,
                        right: safe.right + 18,
                        child: Row(
                          children: [
                            _control(Icons.grid_view_rounded, '白昼中继', _relay),
                            const Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    '富士山下',
                                    style: TextStyle(
                                      fontSize: 19,
                                      height: 1.3,
                                      letterSpacing: 3,
                                      fontWeight: FontWeight.w700,
                                      color: _milk,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'KAWAGUCHIKO',
                                    style: TextStyle(
                                      fontSize: 9,
                                      letterSpacing: 2.6,
                                      color: _milk,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _control(
                              _scenic
                                  ? Icons.format_list_bulleted_rounded
                                  : Icons.panorama_outlined,
                              _scenic ? '显示行程' : '只看风景',
                              () => setState(() => _scenic = !_scenic),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        top: safe.top + 6,
                        right: safe.right + 68,
                        child: Semantics(
                          toggled: _snowing,
                          child: _control(
                            Icons.ac_unit_rounded,
                            _snowing ? '关闭飘雪' : '开启飘雪',
                            () => setState(() => _snowing = !_snowing),
                            active: _snowing,
                          ),
                        ),
                      ),
                      if (!wide && !_scenic)
                        Positioned(
                          bottom: safe.bottom + 9,
                          left: 0,
                          right: 0,
                          child: IgnorePointer(
                            child: Center(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 230),
                                child: Text(
                                  _last == null
                                      ? '滑动店面，浏览行程'
                                      : '${_visited.contains(_last) ? '已打卡' : '取消打卡'}  ·  ${_stops[_last!].$2}',
                                  key: ValueKey((_last, _visited.length)),

                                  style: const TextStyle(
                                    color: _milk,
                                    fontSize: 13,
                                    letterSpacing: 1,
                                    shadows: [
                                      Shadow(
                                        blurRadius: 6,
                                        color: Colors.black,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _control(
    IconData icon,
    String tooltip,
    VoidCallback onTap, {
    bool active = false,
  }) => IconButton(
    tooltip: tooltip,
    onPressed: onTap,
    icon: Icon(icon, color: active ? const Color(0xff263655) : _milk, size: 21),
    style: IconButton.styleFrom(
      backgroundColor: active
          ? const Color(0xffe3f3ff)
          : const Color(0x44222748),
      side: const BorderSide(color: Color(0x44ffffff)),
      fixedSize: const Size.square(42),
    ),
  );
}

class _Itinerary extends StatelessWidget {
  const _Itinerary({
    required this.scroll,
    required this.visited,
    required this.toggle,
    required this.tail,
  });
  final ScrollController scroll;
  final Set<int> visited;
  final ValueChanged<int> toggle;
  final double tail;

  @override
  Widget build(BuildContext context) {
    const muted = Color(0xffc0c6dc);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0x50fff3ef), width: .8),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xf62a304e), Color(0xf0171e39)],
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 13),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    '今日行程',
                    style: TextStyle(
                      fontSize: 20,
                      color: _milk,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                Text(
                  '${visited.length} / ${_stops.length}',
                  key: const ValueKey('check-count'),
                  style: const TextStyle(
                    color: _peach,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    value: visited.length / _stops.length,
                    strokeWidth: 2.5,
                    strokeCap: StrokeCap.round,
                    backgroundColor: Colors.white24,
                    color: _peach,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0x23ffffff)),
          Expanded(
            child: ListView.builder(
              key: const ValueKey('itinerary'),
              controller: scroll,
              padding: EdgeInsets.only(bottom: tail),
              itemCount: _stops.length,
              itemBuilder: (context, i) {
                final (time, name, icon) = _stops[i];
                final done = visited.contains(i);
                return Semantics(
                  checked: done,
                  button: true,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: ValueKey('stop-$i'),
                      onTap: () => toggle(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 62),
                          child: Row(
                            children: [
                              Text(
                                time,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: muted,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              const SizedBox(width: 15),
                              Icon(
                                icon,
                                size: 21,
                                color: done ? _peach : muted,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: done ? _peach : _milk,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                done
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                size: 21,
                                color: done ? _peach : Colors.white38,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Storefront extends StatelessWidget {
  const _Storefront(this.mesh, this.camera);
  final SpatialMesh mesh;
  final _DuskCamera camera;
  @override
  Widget build(BuildContext context) {
    final x = camera.x, ground = camera.ground, side = camera.side;
    Widget model(String id) => SpatialView(
      key: ValueKey(id),
      mesh: mesh,
      scene: camera.shop,
      lightingEnabled: false,
      shadowEnabled: false,
      hitMode: SpatialHitMode.none,
    );
    // The authored eye is 90 units above the pavement.
    final eye = ground - .09 * side;
    return Stack(
      children: [
        Positioned(
          left: x - side / 2,
          top: eye - side / 2,
          width: side,
          height: side,
          child: model('storefront'),
        ),
        Positioned(
          left: x - side / 2,
          top: ground,
          width: side,
          height: side * .39,
          child: IgnorePointer(
            child: ClipPath(
              clipper: const _Puddles(),
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x96ffffff), Color(0x12ffffff)],
                ).createShader(r),
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 1.2, sigmaY: .75),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        top: -side * .41,
                        left: 0,
                        width: side,
                        height: side,
                        child: Transform.flip(
                          flipY: true,
                          child: model('reflection'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(child: CustomPaint(painter: _Glow(camera))),
        ),
      ],
    );
  }
}
