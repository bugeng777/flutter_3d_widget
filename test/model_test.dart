import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';

class _Assets extends CachingAssetBundle {
  final requests = <String>[];
  final pending = Completer<ByteData>();

  @override
  Future<ByteData> load(String key) async {
    requests.add(key);
    if (key == 'slow.glb') return pending.future;
    if (key == 'invalid.glb') return ByteData(4);
    return _bytes;
  }
}

final _bytes = ByteData.sublistView(
  File('tool/lab/assets/orbit.glb').readAsBytesSync(),
);

Future<void> _waitFor(WidgetTester tester, Finder target) async {
  // Native compute() finishes in a real isolate outside the test clock.
  for (var i = 0; i < 100 && target.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(target, findsOneWidget);
}

void main() {
  testWidgets('asset loading, package paths, camera state and live options', (
    tester,
  ) async {
    final bundle = _Assets();
    Widget host({bool lite = false}) => DefaultAssetBundle(
      bundle: bundle,
      child: Center(
        child: SpatialModel.asset(
          'orbit.glb',
          package: 'toys',
          size: 320,
          normalize: false,
          scene: SpatialScene(animation: lite ? 'clip:Wave' : 'none'),
          lightingEnabled: !lite,
          shadowEnabled: !lite,
          hitMode: lite ? SpatialHitMode.none : SpatialHitMode.mesh,
          maxFps: lite ? 30 : null,
        ),
      ),
    );
    await tester.pumpWidget(host());
    final target = find.byType(SpatialView);
    await _waitFor(tester, target);
    SpatialView view() => tester.widget<SpatialView>(target);
    final mesh = view().mesh;
    expect(tester.getSize(target), const Size.square(320));
    await tester.dragFrom(
      tester.getCenter(target) - const Offset(0, 75),
      const Offset(45, 0),
    );
    await tester.pump();
    final angle = view().scene.yaw;
    expect(angle, isNot(0));
    await tester.pumpWidget(host(lite: true));
    expect(view().mesh, same(mesh));
    expect(view().scene.yaw, angle);
    expect(view().scene.clip, 'Wave');
    expect(view().lightingEnabled, isFalse);
    expect(view().shadowEnabled, isFalse);
    expect(view().hitMode, SpatialHitMode.none);
    expect(view().maxFps, 30);
    expect(bundle.requests, ['packages/toys/orbit.glb']);
  });

  testWidgets(
    'replacing sources ignores late completion and removes stale hits',
    (tester) async {
      final bundle = _Assets();
      Widget host(String path) => Center(
        child: SpatialModel.asset(
          path,
          bundle: bundle,
          placeholder: const SizedBox(key: Key('loading')),
          errorBuilder: (_, error, stack) => const SizedBox(key: Key('error')),
        ),
      );
      await tester.pumpWidget(host('slow.glb'));
      expect(find.byKey(const Key('loading')), findsOneWidget);
      await tester.pumpWidget(host('fast.glb'));
      final target = find.byType(SpatialView);
      await _waitFor(tester, target);
      final mesh = tester.widget<SpatialView>(target).mesh;
      bundle.pending.completeError(StateError('obsolete'));
      await tester.pump();
      expect(tester.widget<SpatialView>(target).mesh, same(mesh));
      await tester.pumpWidget(host('invalid.glb'));
      expect(target, findsNothing);
      await _waitFor(tester, find.byKey(const Key('error')));
      await tester.pumpWidget(host('fast.glb'));
      await _waitFor(tester, target);
    },
  );

  testWidgets('memory model handles invalid clip and controlled scene', (
    tester,
  ) async {
    SpatialScene? next;
    Widget host(SpatialScene scene) => Center(
      child: SpatialModel.memory(
        _bytes,
        scene: scene,
        onChanged: (s) => next = s,
        errorBuilder: (_, error, stack) => const SizedBox(key: Key('missing')),
      ),
    );
    await tester.pumpWidget(
      host(const SpatialScene(animation: 'clip:NotFound')),
    );
    await _waitFor(tester, find.byKey(const Key('missing')));
    await tester.pumpWidget(host(const SpatialScene()));
    final target = find.byType(SpatialView);
    final view = tester.widget<SpatialView>(target);
    view.onChanged!(view.scene.copyWith(yaw: 42));
    expect(view.scene.yaw, 0);
    await tester.pumpWidget(host(next!));
    expect(tester.widget<SpatialView>(target).scene.yaw, 42);
  });
}
