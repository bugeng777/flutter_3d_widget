import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:spatial_example/calendar.dart';

void main() {
  testWidgets('Printed mesh turns at midnight, on resume and on demand', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 31, 23, 59, 56);
    final key = GlobalKey<RelayCalendarState>();
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 360,
            height: 144,
            child: RelayCalendar(key: key, night: false, now: () => now),
          ),
        ),
      ),
    );
    final views = find.byType(SpatialView);
    for (int i = 0; i < 100 && views.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    String printDate(Finder v) {
      final view = tester.widget<SpatialView>(v);
      expect(view.hitMode, SpatialHitMode.none);
      final labels =
          view.mesh.triangles
              .map((f) => f.$5)
              .where(
                (m) => m.startsWith('Ink') && !view.scene.hidden.contains(m),
              )
              .toSet()
              .toList()
            ..sort();
      return labels.map((s) => s[4]).join();
    }

    expect(printDate(views), '1231');
    now = DateTime(2027);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 520));
    expect(views, findsNWidgets(2));
    expect(printDate(views.first), '0101');
    expect(printDate(views.last), '1231');
    final turn = tester.widget<SpatialView>(views.last);
    expect(turn.scene.clip, 'Turn');
    final posed = turn.mesh.pose('Turn', turn.scene.progress);
    expect(posed.any((v) => v.$3 > .2), isTrue);
    await tester.pumpAndSettle();
    expect(views, findsOneWidget);
    expect(tester.state<SpatialViewState>(views).running, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = DateTime(2028, 2, 29, 11);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(printDate(views), '0229');
    key.currentState!.scrub(.25);
    await tester.pump();
    expect(printDate(views.last), '0228');
    key.currentState!.release();
    await tester.pumpAndSettle();
    expect(printDate(views), '0229');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
