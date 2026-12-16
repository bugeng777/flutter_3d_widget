import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:spatial_example/miniatures.dart';

// From tool/lab/, supply a local Chinese font such as Noto Sans SC.
// flutter test tool/weather_film.dart --dart-define=CJK_FONT=/path/to/font.ttf
// ffmpeg -framerate 30 -i build/weather/%03d.png -vf scale=1080:-2 -pix_fmt yuv420p -crf 16 weather.mp4
void main() {
  Directory('build/weather').createSync(recursive: true);
  testWidgets('Show transparent touches', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    final font = FontLoader('Demo')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File(const String.fromEnvironment('CJK_FONT')).readAsBytesSync(),
          ),
        ),
      );
    await font.load();
    final key = GlobalKey();
    final point = ValueNotifier<Offset?>(null);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Demo'),
          home: Stack(
            children: [
              const Miniatures(),
              ValueListenableBuilder<Offset?>(
                valueListenable: point,
                builder: (_, p, child) => p == null
                    ? const SizedBox.shrink()
                    : Positioned(
                        left: p.dx - 15,
                        top: p.dy - 15,
                        child: IgnorePointer(
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white38,
                              border: Border.all(color: Colors.white, width: 2),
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
    await tester.tap(find.byTooltip('天气页面'));
    final model = find.byType(SpatialView);
    Future<void> load() async {
      await tester.pump();
      for (int i = 0; i < 100 && model.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
    }

    await load();
    final rect = tester.getRect(model);
    TestGesture? g;
    Future<void> press(Offset p) async {
      point.value = p;
      g = await tester.startGesture(p);
    }

    Future<void> move(Offset p) async {
      point.value = p;
      await g!.moveTo(p);
    }

    Future<void> release() async {
      await g!.up();
      point.value = null;
    }

    // Scroll behind the island, select 13:00 through the viewport, then rotate each island.
    final start = rect.topLeft + const Offset(45, 290);
    for (int i = 0; i < 360; i++) {
      if (i == 22) await press(start);
      if (i > 22 && i <= 52) {
        await move(
          start.translate(0, -265 * Curves.easeInOut.transform((i - 22) / 30)),
        );
      }
      if (i == 55) await release();
      if (i == 68) {
        await press(
          tester
              .getCenter(find.byKey(const ValueKey('hour-1')))
              .translate(-117, 0),
        );
      }
      if (i == 75) await release();
      if (i == 82) {
        expect(
          find.textContaining('阵雨  ·  13:00', skipOffstage: false),
          findsOneWidget,
        );
      }
      if (i == 92) await press(start.translate(0, -245));
      if (i > 92 && i <= 120) {
        await move(
          start.translate(
            0,
            -245 + 285 * Curves.easeInOut.transform((i - 92) / 28),
          ),
        );
      }
      if (i == 122) await release();
      if (i == 132 || i == 215 || i == 304) await press(rect.center);
      for (int j in [132, 215, 304]) {
        if (i > j && i <= j + 37) {
          await move(
            rect.center.translate(
              98 * Curves.easeInOut.transform((i - j) / 37),
              13,
            ),
          );
        }
        if (i == j + 39) await release();
      }
      if (i == 179 || i == 269) {
        await press(tester.getCenter(find.text(i == 179 ? '雪山缆车' : '弹珠工坊')));
      }
      if (i == 185 || i == 275) {
        await release();
        await load();
      }
      await tester.pump(const Duration(microseconds: 33333));
      final b =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final frame = await b.toImage(pixelRatio: 3);
        final data = await frame.toByteData(format: ui.ImageByteFormat.png);
        File(
          'build/weather/${i.toString().padLeft(3, '0')}.png',
        ).writeAsBytesSync(data!.buffer.asUint8List());
        frame.dispose();
      });
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
