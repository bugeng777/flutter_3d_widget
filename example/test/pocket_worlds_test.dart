import 'package:flutter/material.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spatial_example/example.dart' as demo;

void main() {
  testWidgets('standalone example plays each scene over a working list', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    demo.main();
    await tester.pump();
    final view = find.byType(SpatialView);
    for (final (name, clip) in [
      ('Harbor', 'Tide'),
      ('Marbles', 'Pinwheel'),
      ('Alpine', 'Summit'),
    ]) {
      await tester.tap(find.text(name));
      await tester.pump();
      for (var i = 0; i < 100 && view.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      expect(tester.widget<SpatialView>(view).scene.clip, clip);
      final corner = tester.getTopLeft(view) + const Offset(22, 32);
      await tester.tapAt(corner);
      await tester.pump();
      expect(find.textContaining('List received tap'), findsOneWidget);
      await tester.dragFrom(corner, const Offset(0, -75));
      await tester.pump();
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        greaterThan(0),
      );
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
