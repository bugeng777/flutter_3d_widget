import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

/// A perpetual month/day calendar. Both the ink and paper are triangles
/// on the same chain of hinged GLB nodes. No texture or digit font required.
class RelayCalendar extends StatefulWidget {
  const RelayCalendar({
    super.key,
    required this.night,
    this.accent = const Color(0xff626b77),
    this.now = DateTime.now,
    this.showStamp = false,
  });
  final bool showStamp;
  final bool night;
  final Color accent;
  final DateTime Function() now;

  @override
  State<RelayCalendar> createState() => RelayCalendarState();
}

class RelayCalendarState extends State<RelayCalendar>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _turn;
  late final Future<SpatialMesh> _mesh = SpatialMesh.loadAsset(
    'assets/calendar.glb',
    normalize: false,
  );
  Timer? _midnight;
  late DateTime _day;
  late DateTime _previous;
  _Leaf? _resting;

  _Leaf _today(SpatialMesh mesh) {
    final leaf = _resting;
    if (leaf != null &&
        leaf.day == _day &&
        leaf.night == widget.night &&
        leaf.accent == widget.accent) {
      return leaf;
    }
    return _resting = _Leaf(
      mesh: mesh,
      day: _day,
      night: widget.night,
      accent: widget.accent,
    );
  }

  @override
  void initState() {
    super.initState();
    _turn = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
      value: 1,
    );
    WidgetsBinding.instance.addObserver(this);
    _day = DateUtils.dateOnly(widget.now());
    _previous = DateTime(_day.year, _day.month, _day.day - 1);
    _schedule();
    _mesh.then(
      (_) {
        if (mounted && !MediaQuery.disableAnimationsOf(context)) replay();
      },
      onError: (Object _) {},
    ); // FutureBuilder displays the date if loading fails.
  }

  void _schedule() {
    _midnight?.cancel();
    final now = widget.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now), _refresh);
  }

  void _refresh() {
    release();
    final today = DateUtils.dateOnly(widget.now());
    if (today != _day) {
      setState(() {
        _previous = _day;
        _day = today;
      });
      if (!MediaQuery.disableAnimationsOf(context)) _turn.forward(from: 0);
    }
    _schedule();
  }

  bool _scrubbing = false;
  void scrub(double delta) {
    if (!_scrubbing) {
      _previous = DateTime(_day.year, _day.month, _day.day - 1);
      _scrubbing = true;
      if (_turn.isCompleted) _turn.value = delta > 0 ? .15 : .7;
    }
    _turn.value = (_turn.value + delta).clamp(.02, .8);
  }

  void release() {
    if (!_scrubbing) return;
    _scrubbing = false;
    _turn.forward();
  }

  void replay() {
    if (_turn.isAnimating || _scrubbing) return;
    _previous = DateTime(_day.year, _day.month, _day.day - 1);
    _turn.forward(from: 0);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final night = widget.night;
    const weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    final paper = night ? const Color(0xff272b32) : const Color(0xffffffff);
    final edge = night ? const Color(0xff545c66) : const Color(0xffc5ccd4);
    final wire = night ? const Color(0xffb9c2cb) : const Color(0xff616973);
    return Semantics(
      label: '${_day.year}年${_day.month}月${_day.day}日',
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              if (widget.showStamp)
                Positioned(
                  right: 6,
                  top: -24,
                  child: Row(
                    children: [
                      Text(
                        '${_day.year}  /  ${weekdays[_day.weekday - 1]}',
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 1.3,
                          fontWeight: FontWeight.w700,
                          color: wire,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(Icons.flip_to_back, size: 13, color: wire),
                    ],
                  ),
                ),
              for (final i in [2, 1, 0])
                Positioned(
                  left: i * 1.8,
                  right: i * 1.8,
                  top: i * 2.6,
                  bottom: -i * 2.6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: paper,
                      border: Border.all(color: edge, width: .8),
                    ),
                  ),
                ),
              Positioned.fill(
                child: FutureBuilder<SpatialMesh>(
                  future: _mesh,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Text(
                          '${_day.month} / ${_day.day}',
                          style: TextStyle(fontSize: w * .19, color: wire),
                        ),
                      );
                    }
                    if (!snapshot.hasData) return const SizedBox.shrink();
                    return OverflowBox(
                      minWidth: w * 1.35,
                      maxWidth: w * 1.35,
                      minHeight: w * 1.35,
                      maxHeight: w * 1.35,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _today(snapshot.requireData),
                          AnimatedBuilder(
                            animation: _turn,
                            builder: (context, child) {
                              if (_turn.isCompleted) {
                                return const SizedBox.shrink();
                              }
                              return ClipRect(
                                clipper: const _BindingClip(),
                                child: _Leaf(
                                  mesh: snapshot.requireData,
                                  day: _previous,
                                  night: night,
                                  accent: widget.accent,
                                  progress: _turn.value,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              for (final anchor in [.17, .25, .75, .83])
                Positioned(
                  left: w * anchor - 3,
                  top: -5,
                  child: Container(
                    width: 6,
                    height: 16,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      gradient: LinearGradient(
                        colors: [wire, edge, wire],
                        stops: const [0, .35, 1],
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x40000000),
                          offset: Offset(1, 2),
                          blurRadius: 1,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// Let the curling leading edge project past both sides of the stack.
// Behind the top binding it disappears onto the back of the calendar.
class _BindingClip extends CustomClipper<Rect> {
  const _BindingClip();
  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    0,
    size.height * (.5 - .2 / 1.35) - 3,
    size.width,
    size.height,
  );
  @override
  bool shouldReclip(_BindingClip oldClipper) => false;
}

class _Leaf extends StatelessWidget {
  const _Leaf({
    required this.mesh,
    required this.day,
    required this.night,
    required this.accent,
    this.progress,
  });
  final SpatialMesh mesh;
  final DateTime day;
  final bool night;
  final Color accent;
  final double? progress;
  @override
  Widget build(BuildContext context) {
    final digits = [
      day.month ~/ 10,
      day.month % 10,
      day.day ~/ 10,
      day.day % 10,
    ];
    final paper = night ? 0xff272b32 : 0xffffffff;
    final ink = night ? 0xff9ba6b2 : 0xff949fae;
    final colors = <String, int>{
      'Base': paper,
      'Reverse': night ? 0xff747d88 : 0xffe4e9ee,
      'Slash': accent.toARGB32(),
    };
    final hidden = <String>{};
    for (int i = 0; i < 4; i++) {
      for (int j = 0; j < const [2, 10, 4, 10][i]; j++) {
        if (j == digits[i]) {
          colors['Ink$i$j'] = ink;
          colors['Sheet$i$j'] = paper;
        } else {
          hidden.add('Ink$i$j');
          hidden.add('Sheet$i$j');
        }
      }
    }
    // Match the 4.4-unit sheet to the 400:160 window at z=0.
    // Additional viewport width leaves room for the approaching free edge.
    final scene = SpatialScene(
      id: 'calendar',
      animation: progress == null ? 'none' : 'clip:Turn',
      progress: progress ?? 0,
      paused: true,
      perspective: true,
      fov: 38,
      zoom: 7.7 * 2 * math.tan(19 * math.pi / 180) / (4.4 * 1.35),
      lights: const SpatialLights(
        azimuth: 0,
        elevation: 21,
        ambient: .56,
        power: .47,
        fill: 0,
        shine: 0,
        rim: 0,
      ),
    ).copyWith(colors: colors, hidden: hidden);
    return SpatialView(
      mesh: mesh,
      scene: scene,
      hitMode: SpatialHitMode.none,
      lightingEnabled: progress != null,
      shadowEnabled: false,
    );
  }
}
