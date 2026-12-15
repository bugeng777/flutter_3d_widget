import 'dart:convert';
import 'dart:math' as math;
import 'panel.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_spatial/flutter_spatial.dart';
import 'orbit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final model = Orbit(await rootBundle.load('assets/orbit.glb'));
  runApp(
    MaterialApp(debugShowCheckedModeBanner: false, home: Playground(model)),
  );
}

class Playground extends StatefulWidget {
  const Playground(this.model, {super.key});
  final Orbit model;
  @override
  State<Playground> createState() => PlaygroundState();
}

class PlaygroundState extends State<Playground> {
  double yaw = .12;
  int taps = 0;
  int? row;
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  SpatialLights lights = presets.values.first;
  bool expanded = true, studio = false;
  Projection? cache;
  void copy() async {
    await Clipboard.setData(ClipboardData(text: jsonEncode(lights.toJson())));
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('已复制灯光参数 JSON'),
            duration: Duration(seconds: 1),
          ),
        );
    }
  }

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
                      const Expanded(
                        child: Text(
                          'Orbit  /  布光',
                          style: TextStyle(
                            fontSize: 20,
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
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
                        tooltip: '复制参数',
                        onPressed: copy,
                        icon: const Icon(
                          Icons.content_copy_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          lights = presets.values.first;
                          yaw = .12;
                        }),
                        child: const Text(
                          '重置',
                          style: TextStyle(color: Color(0xff85e7ca)),
                        ),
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
                        widthFactor: .96,
                        heightFactor: .93,
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: LayoutBuilder(
                              builder: (context, box) {
                                if (cache?.angle != yaw ||
                                    cache?.side != box.maxWidth ||
                                    cache?.mesh != widget.model) {
                                  cache = Projection(
                                    widget.model,
                                    yaw,
                                    box.maxWidth,
                                  );
                                }
                                final projection = cache!;
                                return SpatialHitRegion(
                                  contains: (p, _) => projection.hitTest(p),
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => setState(() => taps++),
                                    dragStartBehavior: DragStartBehavior.down,
                                    onHorizontalDragUpdate: (d) => setState(
                                      () => yaw += d.delta.dx * .012,
                                    ),
                                    child: RepaintBoundary(
                                      key: const ValueKey('model-frame'),
                                      child: CustomPaint(
                                        painter: OrbitPainter(
                                          projection,
                                          lights,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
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
                          studio
                              ? '左右拖动机器人旋转'
                              : '模型 $taps  ·  列表 ${row ?? "—"}  ·  拖动旋转',
                          style: const TextStyle(
                            color: Color(0xffb5c9d9),
                            fontSize: 12,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => setState(() => expanded = !expanded),
                        icon: Icon(
                          expanded ? Icons.expand_more : Icons.tune,
                          size: 17,
                        ),
                        label: Text(expanded ? '收起' : '调光'),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xff85e7ca),
                        ),
                      ),
                    ],
                  ),
                ),
                if (expanded)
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
                                  foregroundColor: lights == preset.value
                                      ? ink
                                      : Colors.white,
                                  backgroundColor: lights == preset.value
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
            final panel = LightPanel(
              lights,
              (value) => setState(() => lights = value),
            );
            if (horizontal) {
              return Row(
                children: [
                  Expanded(child: preview),
                  if (expanded)
                    SizedBox(width: area.maxWidth * .48, child: panel),
                ],
              );
            }
            return Column(
              children: [
                Expanded(child: preview),
                if (expanded)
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
