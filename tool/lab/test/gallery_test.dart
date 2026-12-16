import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:spatial_example/gallery.dart';
import 'package:spatial_example/main.dart';
import 'package:spatial_example/miniatures.dart';

void main() {
  testWidgets('squirrel uses the bundled Acorn clip and editable shell', (
    tester,
  ) async {
    final mesh = SpatialMesh(await rootBundle.load('assets/squirrel.glb'));
    expect(mesh.clips['Acorn'], greaterThan(0));
    expect(mesh.triangles.any((face) => face.$5 == 'Shell'), isTrue);
    await tester.pumpWidget(
      MaterialApp(
        home: Playground(
          mesh,
          initial: const SpatialScene(id: 'squirrel', animation: 'clip:Acorn'),
        ),
      ),
    );
    final state = tester.state<PlaygroundState>(find.byType(Playground));
    expect(state.material, 'Shell');
    final initialCount = state.cache!;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(state.cache, greaterThan(initialCount));
    await tester.tap(find.text('暂停动作'));
    await tester.pump();
    expect(state.view.currentState!.running, isFalse);
  });

  testWidgets('narrow gallery loads one model and switches debug targets', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final mesh = SpatialMesh(await rootBundle.load('assets/orbit.glb'));
    final loads = <DemoModel>[];
    await tester.pumpWidget(
      MaterialApp(
        home: ModelGallery(
          load: (model) async {
            loads.add(model);
            // Use a small animated fixture for switching and playback.
            return (
              mesh: mesh,
              scene: SpatialScene(
                id: model.asset,
                animation: model == DemoModel.orbit ? 'none' : 'clip:Wave',
              ),
            );
          },
          builder: (asset) => Playground(asset.mesh, initial: asset.scene),
        ),
      ),
    );
    await tester.pump();
    PlaygroundState state() =>
        tester.state<PlaygroundState>(find.byType(Playground));
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pump();
      await tester.pump();
    }

    expect(loads, isEmpty);
    expect(find.byType(Miniatures), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    expect(
      tester.getCenter(find.text('微缩景观')).dx,
      lessThan(tester.getCenter(find.text('甲虫松鼠')).dx),
    );
    await tap('甲虫松鼠');
    expect(find.byType(Miniatures), findsNothing);
    expect(loads, [DemoModel.squirrel]);
    expect(state().playing, isTrue);
    expect(state().studio, isTrue);
    expect(find.text('${mesh.triangles.length} 三角面'), findsOneWidget);
    expect(find.byType(FrameRate), findsOneWidget);
    await tap('暂停动作');
    expect(state().view.currentState!.running, isFalse);
    await tap('调试面板');
    expect(find.text('挥手'), findsOneWidget);
    await tap('播放动作');
    expect(state().view.currentState!.running, isTrue);
    SpatialView view() => tester.widget<SpatialView>(find.byType(SpatialView));
    await tap('性能');
    expect(find.byType(SwitchListTile), findsNWidgets(4));
    await tap('限制 30 帧');
    expect(view().maxFps, 30);
    await tap('实时光照');
    expect(view().lightingEnabled, isFalse);
    expect(view().shadowEnabled, isTrue);
    await tap('地面投影');
    expect(view().shadowEnabled, isFalse);
    await tap('全部触摸穿透');
    expect(view().hitMode, SpatialHitMode.none);
    await tester.binding.setSurfaceSize(const Size(844, 390));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tap('重置');
    expect(view().maxFps, isNull);
    expect(view().lightingEnabled, isTrue);
    expect(view().shadowEnabled, isTrue);
    expect(view().hitMode, SpatialHitMode.mesh);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pump();
    await tap('鹈鹕轻量');
    expect(state().scene.id, 'pelican');
    final previous = state();
    await tap('鹈鹕高模');
    expect(previous.mounted, isFalse);
    expect(state().playing, isTrue);
    expect(state().expanded, isFalse);
    expect(state().scene.id, 'pelican_high');
    await tap('Orbit');
    expect(loads, DemoModel.values);
    expect(state().scene.id, 'orbit');
    expect(find.text('布光'), findsOneWidget);
    await tap('微缩景观');
    expect(find.byType(Playground), findsNothing);
    expect(find.byType(Miniatures), findsOneWidget);
    expect(loads, DemoModel.values);
  });
}
