import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spatial_example/relay.dart';

void main() {
  testWidgets(
    'White model, live light rig and independent snow and clip controls',
    (t) async {
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final station = find.byWidgetPredicate(
        (w) => w is SpatialView && w.scene.id != 'calendar',
      );
      SpatialView view() => t.widget<SpatialView>(station);
      SpatialViewState state() => t.state<SpatialViewState>(station);

      Future<void> advance() async {
        await t.pump();
        for (int i = 0; i < 100 && station.evaluate().isEmpty; i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await t.pump();
        }
        await t.pump(const Duration(milliseconds: 350));
      }

      Future<void> tap(String text) async {
        await t.tap(find.text(text).last);
        await advance();
      }

      Future<void> slide(String name, double fraction) async {
        final rect = t.getRect(find.byKey(ValueKey(name)));
        await t.tapAt(
          Offset(rect.left + rect.width * fraction, rect.center.dy),
        );
        await advance();
      }

      await t.pumpWidget(const MaterialApp(home: RelayHome()));
      await advance();
      expect(
        view().scene.colors.keys.toSet(),
        view().mesh.triangles.map((t) => t.$5).toSet(),
      );
      expect(view().scene.colors.values, everyElement(0xffffffff));
      expect(view().scene.lights.emission, 0);
      expect(state().running, isFalse);
      expect(find.byType(Slider), findsNothing);

      await tap('折光塔');
      expect(find.byTooltip('日间'), findsOneWidget);
      expect(view().shadowMode, SpatialShadowMode.projected);
      expect(state().running, isFalse);
      await tap('光影参数');
      final initialPower = view().scene.lights.power;
      await slide('主光强度', .8);
      final power = view().scene.lights.power;
      expect(power, greaterThan(initialPower));
      await slide('光源方位', .7);
      expect(view().scene.lights.azimuth, greaterThan(0));
      await tap('轮廓光');
      expect(view().scene.lights.rim, 0);
      await tap('投影');
      expect(view().shadowEnabled, isFalse);
      await tap('光照');
      expect(view().lightingEnabled, isFalse);
      expect(
        t.widget<Slider>(find.byKey(const ValueKey('主光强度'))).onChanged,
        isNull,
      );

      await tap('浮标港');
      expect(view().lightingEnabled, isTrue);
      expect(view().scene.clip, 'Signal');
      expect(find.byTooltip('夜间'), findsOneWidget);
      expect(state().running, isTrue);
      SpatialBlizzard weather() =>
          t.widget<SpatialBlizzard>(find.byType(SpatialBlizzard));
      expect(weather().enabled, isTrue);
      expect(weather().snowfall, greaterThan(0));
      await t.tap(find.byTooltip('查看航线'));
      await advance();
      expect(find.byTooltip('关闭'), findsOneWidget);
      await t.tap(find.byTooltip('关闭'));
      await advance();
      final portState = state();
      await tap('走近廊桥');
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('港口全景'), findsOneWidget);
      expect(state(), same(portState));
      expect(state().running, isTrue);
      await t.tap(find.byTooltip('复位视角'));
      await advance();
      expect(find.text('走近廊桥'), findsOneWidget);
      await tap('风雪参数');
      expect(weather().gusts, isTrue);
      await tap('阵风');
      expect(weather().gusts, isFalse);
      await slide('冰雾浓度', .35);
      final mist = weather().fog;
      expect(mist, inExclusiveRange(0, .5));
      await slide('动画速度', .8);
      expect(view().scene.speed, greaterThan(2));
      await slide('横向风力', .1);
      expect(
        t.widget<Slider>(find.byKey(const ValueKey('横向风力'))).value,
        lessThan(0),
      );
      final phase = state().clock.value;
      await tap('港口动画');
      expect(state().running, isFalse);
      expect(view().scene.progress, closeTo(phase, .001));
      final count = state().projectionCount;
      await t.pump(const Duration(milliseconds: 500));
      expect(
        state().projectionCount,
        count,
        reason: 'Snow should not re-project the GLB',
      );
      expect(state().clock.value, closeTo(phase, .001));
      await tap('降雪');
      expect(weather().snowfall, 0);
      expect(weather().fog, mist);
      expect(state().clock.value, closeTo(phase, .001));
      await tap('折光塔');
      expect(weather().enabled, isFalse);
      expect(view().scene.lights.power, power);
      expect(view().lightingEnabled, isFalse);
      await tap('光影参数');
      await tap('重置');
      expect(view().lightingEnabled, isTrue);
      expect(view().shadowEnabled, isTrue);
      expect(view().scene.lights.power, initialPower);
      await tap('浮标港');
      expect(state().clock.value, closeTo(phase, .001));
      expect(weather().snowfall, 0);
      expect(weather().fog, mist);
      await tap('风雪参数');
      await tap('港口动画');
      expect(state().running, isTrue);
      expect(state().clock.value, isNot(phase));
      await tap('重置');
      expect(view().scene.speed, 1);
      expect(weather().snowfall, greaterThan(0));
      expect(weather().fog, greaterThan(mist));
      expect(weather().gusts, isTrue);
      for (final size in [
        const Size(320, 568),
        const Size(844, 340),
        const Size(1280, 800),
      ]) {
        await t.binding.setSurfaceSize(size);
        await advance();
        expect(
          t
              .getRect(station)
              .overlaps(t.getRect(find.byKey(const ValueKey('动画速度')))),
          isFalse,
        );
      }
      await t.tap(find.byTooltip('收起参数'));
      await advance();
      expect(find.text('风雪参数'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('Performance switch starts at ultra and follows the station', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => t.binding.setSurfaceSize(null));
    const display = MethodChannel('dev.flutterspatial.relay/display');
    final requests = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(display, (call) async {
      requests.add(call.method);
      return [90.0, 120.0];
    });
    addTearDown(() => messenger.setMockMethodCallHandler(display, null));
    await t.pumpWidget(const MaterialApp(home: RelayHome()));
    await t.pump();
    expect(requests, ['rates']);
    expect(find.text('极致'), findsOneWidget);
    expect(find.text('90 Hz'), findsOneWidget);
    await t.tap(find.text('浮标港').last);
    await t.pump();
    final model = find.byWidgetPredicate(
      (w) => w is SpatialView && w.scene.id == 'mooring',
    );
    for (var n = 0; n < 100 && model.evaluate().isEmpty; n++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await t.pump();
    }
    final state = t.state<SpatialViewState>(model);
    for (final (label, mode) in [
      ('省电', SpatialPerformanceMode.powerSaving),
      ('均衡', SpatialPerformanceMode.balanced),
      ('极致', SpatialPerformanceMode.ultra),
    ]) {
      await t.tap(find.byTooltip('性能模式'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('请求 120 Hz  /  当前 90 Hz'), findsOneWidget);
      await t.tap(find.text(label).last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(requests, everyElement('rates'));
      expect(t.widget<SpatialView>(model).effectiveMaxFps, mode.modelFps);
      expect(
        t.widget<SpatialBlizzard>(find.byType(SpatialBlizzard)).effectiveMaxFps,
        mode.weatherFps,
      );
      expect(t.state<SpatialViewState>(model), same(state));
    }
    await t.pumpWidget(const SizedBox.shrink());
    expect(requests, everyElement('rates'));
  });
  testWidgets('Leaving before the calendar loads stops display sampling', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => t.binding.setSurfaceSize(null));
    const display = MethodChannel('dev.flutterspatial.relay/display');
    final requests = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(display, (call) async {
      requests.add(call.method);
      return [90.0, 120.0];
    });
    addTearDown(() => messenger.setMockMethodCallHandler(display, null));
    await t.pumpWidget(const MaterialApp(home: RelayHome()));
    await t.pump();
    expect(requests, ['rates']);
    expect(find.text('极致'), findsOneWidget);
    expect(find.text('90 Hz'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 2));
    expect(requests, ['rates']);
  });
}
