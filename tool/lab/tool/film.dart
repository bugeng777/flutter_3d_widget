// Run from tool/lab with flutter test tool/film.dart --dart-define=FILM=harbor
// Pass --dart-define=STILL=true for a single preview frame.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spatial_example/miniatures.dart';

void main() {
  const id = String.fromEnvironment('FILM', defaultValue: 'harbor');
  const still = bool.fromEnvironment('STILL');
  final island = Island.values.byName(id);
  testWidgets('Render $id', (tester) async {
    await tester.binding.setSurfaceSize(const Size(432, 576));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final font = FontLoader('Poster')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File('../playground/fonts/ui.ttf').readAsBytesSync(),
          ),
        ),
      );
    await font.load();
    final mesh = SpatialMesh(
      await rootBundle.load(island.path),
      normalize: true,
    );
    final scene = island.scene(mesh);
    final out = Directory('build/films/$id')..createSync(recursive: true);
    final key = GlobalKey();
    for (int i = 0; i < (still ? 1 : 180); i++) {
      final t = i / 180;
      final angle = math.pi * 2 * t;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: key,
            child: DecoratedBox(
              decoration: island.backdrop,
              child: DefaultTextStyle(
                style: TextStyle(color: island.ink, fontFamily: 'Poster'),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      top: 36,
                      child: Text(
                        'POCKET WORLDS   /   0${island.index + 1}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2.8,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 52,
                      child: Text(
                        island.title,
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1.2,
                        ),
                      ),
                    ),
                    Positioned.fill(
                      top: 18,
                      child: SpatialView(
                        mesh: mesh,
                        shadowEnabled: false,
                        scene: scene.copyWith(
                          paused: true,
                          zoom: scene.zoom * .94,
                          progress: t,
                          yaw: scene.yaw + 32 * math.sin(angle),
                          pitch: scene.pitch + 3 * (1 - math.cos(angle)),
                        ),
                      ),
                    ),
                    const Positioned(
                      bottom: 30,
                      child: Text(
                        'flutter_3d_widget',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final frame = await boundary.toImage(pixelRatio: still ? 1.5 : 5);
        try {
          final bytes = await frame.toByteData(format: ui.ImageByteFormat.png);
          File(
            '${out.path}/${still ? "preview" : i.toString().padLeft(3, "0")}.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
        } finally {
          frame.dispose();
        }
      });
    }
  }, timeout: const Timeout(Duration(minutes: 6)));
}
