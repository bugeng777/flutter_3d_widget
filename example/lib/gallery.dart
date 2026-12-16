import 'dart:convert';
import 'dart:ui' show FrameTiming;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

enum DemoModel {
  squirrel('甲虫松鼠', 'squirrel'),
  pelican('鹈鹕轻量', 'pelican'),
  high('鹈鹕高模', 'pelican_high'),
  orbit('Orbit', 'orbit');

  const DemoModel(this.label, this.asset);
  final String label, asset;
}

typedef DemoAsset = ({SpatialMesh mesh, SpatialScene scene});

Future<DemoAsset> _load(DemoModel model) async {
  final mesh = await SpatialMesh.loadAsset(
    'assets/${model.asset}.glb',
    normalize: false,
  );
  if (model == DemoModel.orbit) {
    return (
      mesh: mesh,
      scene: SpatialScene.fromJson(
        jsonDecode(await rootBundle.loadString('assets/orbit.json')),
      ),
    );
  }
  final clip = model == DemoModel.squirrel ? 'Acorn' : 'Ride';
  if (!mesh.clips.containsKey(clip)) {
    throw FormatException('缺少 $clip 动画');
  }
  return (
    mesh: mesh,
    scene: SpatialScene(
      id: model.asset,
      yaw: -12,
      pitch: model == DemoModel.squirrel ? 4 : 5,
      animation: 'clip:$clip',
      lights: const SpatialLights(
        power: .63,
        ambient: .32,
        fill: .22,
        shine: .08,
        rim: .22,
        shadow: .52,
      ),
    ),
  );
}

/// Holds only one decoded mesh. Disable the picker during loading to prevent
/// multiple heavy parses from competing for memory.
class ModelGallery extends StatefulWidget {
  const ModelGallery({super.key, required this.builder, this.load = _load});
  final Widget Function(DemoAsset asset) builder;
  final Future<DemoAsset> Function(DemoModel model) load;
  @override
  State<ModelGallery> createState() => _ModelGalleryState();
}

class _ModelGalleryState extends State<ModelGallery> {
  // Keep the high-poly stress test opt-in on slower devices.
  DemoModel active = DemoModel.squirrel;
  DemoAsset? asset;
  String? error;
  bool get busy => asset == null && error == null;
  @override
  void initState() {
    super.initState();
    _loadSelected();
  }

  Future<void> _loadSelected() async {
    try {
      // First unmount the old renderer, including its active VM extension target.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final next = await widget.load(active);
      if (mounted) setState(() => asset = next);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  void select(DemoModel model) {
    if (busy) return;
    setState(() {
      active = model;
      asset = null;
      error = null;
    });
    _loadSelected();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Material(
      color: const Color(0xff101d2c),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(14, 6, 14, 2),
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xff223449),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: "微缩景观",
                    onPressed: () =>
                        Navigator.pushNamed(context, "/miniatures"),
                    color: const Color(0xff85e7ca),
                    icon: const Icon(Icons.landscape_outlined),
                  ),
                  for (final m in DemoModel.values)
                    Expanded(
                      child: Semantics(
                        selected: active == m,
                        child: TextButton(
                          onPressed: busy
                              ? null
                              : () {
                                  if (m != active) select(m);
                                },
                          style: TextButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                            minimumSize: const Size(0, 40),
                            padding: EdgeInsets.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            foregroundColor: active == m
                                ? const Color(0xff102b35)
                                : Colors.white,
                            backgroundColor: active == m
                                ? const Color(0xff85e7ca)
                                : Colors.transparent,
                            disabledForegroundColor: active == m
                                ? const Color(0xff102b35)
                                : Colors.white54,
                            disabledBackgroundColor: active == m
                                ? const Color(0xff85e7ca)
                                : Colors.transparent,
                          ),
                          child: Text(
                            m.label,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: asset != null
                  ? KeyedSubtree(
                      key: ValueKey(active),
                      child: widget.builder(asset!),
                    )
                  : Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (busy)
                              const CircularProgressIndicator(
                                color: Color(0xff85e7ca),
                              ),
                            const SizedBox(height: 16),
                            Text(
                              busy ? '正在读取${active.label}…' : '模型读取失败\n$error',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white),
                            ),
                            if (!busy)
                              TextButton(
                                onPressed: () => select(active),
                                child: const Text(
                                  '重试',
                                  style: TextStyle(color: Color(0xff85e7ca)),
                                ),
                              ),
                          ],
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

/// Sample actual model projections, even when Flutter runs at a higher rate.
/// This widget schedules no timer or ticker while the model is stationary.
class FrameRate extends StatefulWidget {
  const FrameRate({super.key, required this.playing, required this.view});
  final GlobalKey<SpatialViewState> view;
  final bool playing;
  @override
  State<FrameRate> createState() => _FrameRateState();
}

class _FrameRateState extends State<FrameRate> {
  final elapsed = Stopwatch();
  int count = 0;
  String rate = '—';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addTimingsCallback(record);
  }

  @override
  void didUpdateWidget(FrameRate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playing != widget.playing) {
      elapsed
        ..stop()
        ..reset();
      count = 0;
      rate = '—';
    }
  }

  void record(List<FrameTiming> timings) {
    if (!mounted || !widget.playing) return;
    final current = widget.view.currentState?.projectionCount;
    if (current == null) return;
    if (!elapsed.isRunning || current < count) {
      count = current;
      elapsed
        ..reset()
        ..start();
      return;
    }
    final us = elapsed.elapsedMicroseconds;
    if (us < 1000000) return;
    final next = ((current - count) * 1000000 / us).toStringAsFixed(1);
    count = current;
    elapsed.reset();
    if (rate != next) setState(() => rate = next);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeTimingsCallback(record);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    widget.playing ? '$rate FPS' : '已停止',
    style: const TextStyle(
      color: Color(0xff85e7ca),
      fontSize: 12,
      fontFeatures: [FontFeature.tabularFigures()],
    ),
  );
}
