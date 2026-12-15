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

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xffeff3fa),
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'FLUTTER  /  SPATIAL',
                  style: TextStyle(
                    color: Color(0xff4254ce),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Orbit',
                  style: TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.4,
                  ),
                ),
                const Text(
                  '拖动机器人旋转，穿过胸口圆环点选或滑动列表。',
                  style: TextStyle(fontSize: 14, color: Color(0xff42516b)),
                ),
                const SizedBox(height: 16),
                Text(
                  '模型点击  $taps      /      列表选中  ${row ?? "—"}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                ListView.builder(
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
                          ? const Color(0xffa2f6e4)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => setState(() => row = i + 1),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${i + 1}'.padLeft(2, '0'),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Icon(
                                row == i + 1
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked,
                                color: const Color(0xff6275ae),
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
                          final projection = Projection(
                            widget.model,
                            yaw,
                            box.maxWidth,
                          );
                          return SpatialHitRegion(
                            contains: (p, _) => projection.hitTest(p),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setState(() => taps++),
                              dragStartBehavior: DragStartBehavior.down,
                              onHorizontalDragUpdate: (d) =>
                                  setState(() => yaw += d.delta.dx * .012),
                              child: RepaintBoundary(
                                child: CustomPaint(painter: projection),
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
        ],
      ),
    ),
  );
}
