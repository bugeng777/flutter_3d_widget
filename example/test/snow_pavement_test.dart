import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spatial_example/snow_pavement.dart';

void main() {
  testWidgets('snow builds, wipes in street coordinates and refills at rest', (
    t,
  ) async {
    final key = GlobalKey();
    Future<void> show(double center) => t.pumpWidget(
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 400,
          height: 200,
          child: RepaintBoundary(
            key: key,
            child: SnowPavement(center: center, span: 400),
          ),
        ),
      ),
    );
    Future<int> opacity(int x) async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await t.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          return bytes.getUint8((140 * image.width + x) * 4 + 3);
        } finally {
          image.dispose();
        }
      }))!;
    }

    await show(200);
    final dusting = await opacity(200);
    await t.pump(const Duration(seconds: 10));
    final full = await opacity(200);
    expect(full, greaterThan(dusting + 100));
    expect(t.binding.transientCallbackCount, 0);

    await t.dragFrom(const Offset(170, 140), const Offset(60, 0));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(await opacity(200), lessThan(40));
    await show(280);
    expect(await opacity(280), lessThan(40));
    expect(await opacity(200), greaterThan(100));
    await t.pump(const Duration(seconds: 9));
    expect(await opacity(280), closeTo(full, 2));
    expect(t.binding.transientCallbackCount, 0);

    await t.tapAt(const Offset(280, 140));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(await opacity(280), lessThan(40));
    await t.pumpWidget(const SizedBox.shrink());
    expect(t.binding.transientCallbackCount, 0);
  });
}
