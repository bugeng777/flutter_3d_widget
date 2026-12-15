import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:spatial_example/main.dart';

void main() {
  testWidgets('Blender model routes taps, scroll and rotation', (tester) async {
    final bytes = await rootBundle.load('assets/orbit.glb');
    await tester.pumpWidget(MaterialApp(home: Playground(SpatialMesh(bytes))));
    final state = tester.state<PlaygroundState>(find.byType(Playground));
    final view = find.byType(SpatialHitRegion);
    final side = tester.getSize(view).width;
    final hole = tester.getCenter(view) + Offset(0, side * .4 / 5.3);
    final head = hole - Offset(0, side * 1.65 / 5.3);
    await tester.tapAt(head);
    await tester.pump();
    expect(state.taps, 1);
    expect(state.row, isNull);
    expect(state.selected?.node, 'Visor');
    await tester.tapAt(hole);
    await tester.pump();
    expect(state.row, isNotNull);
    expect(state.taps, 1);
    await tester.dragFrom(hole, const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(state.scroll.offset, greaterThan(0));
    final before = state.yaw;
    await tester.dragFrom(head, const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(state.yaw, greaterThan(before));
    await tester.tapAt(hole);
    await tester.pump();
    expect(state.taps, 2);
  });

  testWidgets('camera, animation, materials and safe JSON editing', (
    tester,
  ) async {
    final mesh = SpatialMesh(await rootBundle.load('assets/orbit.glb'));
    await tester.pumpWidget(MaterialApp(home: Playground(mesh)));
    await tester.pumpAndSettle();
    final state = tester.state<PlaygroundState>(find.byType(Playground));
    Future<void> tap(String name) async {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    await tap('镜头');
    await tap('透视');
    expect(state.scene.perspective, true);
    await tester.drag(find.byKey(const ValueKey('缩放')), const Offset(36, 0));
    await tester.pumpAndSettle();
    expect(state.scene.zoom, greaterThan(1));
    await tap('重置');
    await tap('动作');
    await tester.tap(find.text('自转'));
    await tester.pump();
    final n = state.cache!;
    await tester.pump(const Duration(milliseconds: 100));
    expect(state.cache, greaterThan(n));
    await tap('静止');
    final staticCount = state.cache;
    await tester.pump(const Duration(milliseconds: 200));
    expect(state.cache, staticCount);
    final view = state.view.currentState!;
    final oldGrip = const Offset(.78, .675) * view.side;
    expect(view.pick(oldGrip)?.node, 'Grip.R');
    await tester.tap(find.text('挥手'));
    await tester.pump();
    expect(state.scene.animation, 'clip:Wave');
    await tester.pump(const Duration(milliseconds: 120));
    await tap('暂停');
    expect(view.running, false);
    state.apply({'progress': .5, 'paused': true}, false);
    await tester.pumpAndSettle();
    expect(view.pick(oldGrip), isNull);
    expect(view.pick(const Offset(.89, .42) * view.side)?.node, 'Grip.R');
    await tester.tap(find.text('继续播放'));
    await tester.pump();
    expect(view.running, true);
    await tap('静止');
    await tap('材质');
    await tester.tap(find.byTooltip('#ff6255'));
    await tester.pumpAndSettle();
    expect(state.scene.colors['shell'], 0xffff6255);
    await tester.tap(find.byTooltip('隐藏材质'));
    await tester.pumpAndSettle();
    expect(state.scene.hidden, contains('shell'));
    await tap('还原材质');
    expect(state.scene.hidden, isEmpty);
    await tester.tap(find.byTooltip('编辑场景'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '{"zoom":-1}');
    await tap('增量更新');
    expect(state.scene.zoom, 1);
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(
      find.byType(TextField),
      '{"yaw":32,"lights":{"power":1.2}}',
    );
    await tap('增量更新');
    expect(state.scene.yaw, 32);
    expect(state.scene.lights.power, 1.2);
  });
}
