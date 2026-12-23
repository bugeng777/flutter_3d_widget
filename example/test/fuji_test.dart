import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spatial_example/fuji.dart';
import 'package:spatial_example/snow_pavement.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Fuji is a closed mesh with consistently wound triangles', () async {
    final mesh = SpatialMesh(await rootBundle.load('assets/fuji.glb'));
    // Primitives with different materials share positions, not GLB indices.
    final ids = <(double, double, double), int>{};
    final vertices = [
      for (final p in mesh.points) ids.putIfAbsent(p, () => ids.length),
    ];
    final edges = <(int, int)>{};
    for (final (a, b, c, _, _, _) in mesh.triangles) {
      for (final (i, j) in [(a, b), (b, c), (c, a)]) {
        final u = vertices[i], v = vertices[j];
        if (u == v || !edges.add((u, v))) {
          fail('Invalid directed edge $u -> $v');
        }
      }
    }
    for (final (u, v) in edges) {
      if (!edges.contains((v, u))) fail('Open edge $u -> $v');
    }
    expect(ids.length - edges.length ~/ 2 + mesh.triangles.length, 2);
  });

  testWidgets('Fuji covers the ridge through a full revolution', (t) async {
    final data = await t.runAsync(() => rootBundle.load('assets/fuji.glb'));
    final mesh = SpatialMesh(data!);
    for (int yaw = -180; yaw < 180; yaw += 5) {
      await t.pumpWidget(
        Center(
          child: SizedBox.square(
            dimension: 400,
            child: SpatialView(
              mesh: mesh,
              scene: SpatialScene(yaw: yaw.toDouble(), zoom: .5),
              lightingEnabled: false,
              shadowEnabled: false,
              hitMode: SpatialHitMode.none,
            ),
          ),
        ),
      );
      final view = t.state<SpatialViewState>(find.byType(SpatialView));
      // Probe the cap, shoulders and both flanks in model-local coordinates.
      for (final (dy, span) in [(130.0, 12.0), (160.0, 38.0), (200.0, 104.0)]) {
        for (double dx = -span; dx <= span; dx += 4) {
          expect(
            view.pick(Offset(200 + dx, dy))?.node,
            'fuji',
            reason: 'yaw $yaw at $dx, $dy',
          );
        }
      }
    }
  });

  for (final size in [
    const Size(390, 844),
    const Size(320, 568),
    const Size(844, 390),
  ]) {
    testWidgets('solid store passes taps and drags to itinerary at $size', (
      t,
    ) async {
      await t.binding.setSurfaceSize(size);
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(const MaterialApp(home: FujiTrip()));
      final store = find.byKey(const ValueKey('storefront'));
      final list = find.byKey(const ValueKey('itinerary'));
      for (
        var i = 0;
        i < 100 && find.byType(SpatialView).evaluate().length < 3;
        i++
      ) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await t.pump();
      }
      await t.pumpAndSettle();
      expect(find.byType(SpatialView), findsNWidgets(3));
      expect(t.widget<SpatialView>(store).hitMode, SpatialHitMode.none);
      final state = t.state<SpatialViewState>(store);
      final rect = t.getRect(list).intersect(t.getRect(store));
      final origin = t.getTopLeft(store);
      // Require a triangle hit inside an unchecked row, not a bounding-box gap.
      Offset? pressed;
      int? row;
      for (int i = 2; i < 12 && pressed == null; i++) {
        final target = find.byKey(ValueKey('stop-$i'));
        if (target.evaluate().isEmpty) continue;
        final area = rect.intersect(t.getRect(target)).deflate(4);
        for (double y = area.top; y < area.bottom && pressed == null; y += 4) {
          for (double x = area.left; x < area.right; x += 4) {
            if (state.pick(Offset(x, y) - origin)?.node == 'sora') {
              pressed = Offset(x, y);
              row = i;
              break;
            }
          }
        }
      }
      expect(pressed, isNotNull);
      final peak = find.byKey(const ValueKey('mountain'));
      final initialShop = t.getRect(store);
      final initialPeak = t.getRect(peak);
      final yaw = t.widget<SpatialView>(store).scene.yaw;
      void expectCameraStill() {
        expect(t.getRect(store), initialShop);
        expect(t.getRect(peak), initialPeak);
        expect(t.widget<SpatialView>(store).scene.yaw, yaw);
      }

      final weather = find.byType(SpatialBlizzard);
      expect(t.widget<SpatialBlizzard>(weather).enabled, isFalse);
      await t.tap(find.byTooltip('开启飘雪'));
      await t.pump();
      final snow = t.widget<SpatialBlizzard>(weather);
      expect(snow.enabled, isTrue);
      expect(snow.snowStyle, SpatialSnowStyle.softFlakes);
      expect(snow.fallSpeed, lessThan(.2));
      expect(snow.flakeSize, greaterThan(1));
      expect(t.state<SpatialViewState>(store), same(state));
      await t.tapAt(pressed!);
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('3 / 12'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(ValueKey('stop-$row')),
          matching: find.byIcon(Icons.check_circle_rounded),
        ),
        findsOneWidget,
      );
      final view = t.widget<ListView>(list).controller!;
      expectCameraStill();
      // Horizontal drags starting in the panel must never reach the scene,
      // including on the heading or through a solid part of the shop.
      for (final point in [
        pressed,
        t.getCenter(find.text('今日行程')),
        t.getCenter(list),
      ]) {
        await t.dragFrom(point, Offset(size.width * .6, 0));
        await t.pump(const Duration(milliseconds: 400));
        expectCameraStill();
        expect(view.offset, 0);
        expect(find.text('3 / 12'), findsOneWidget);
      }
      await t.dragFrom(pressed, const Offset(0, -148));
      await t.pump(const Duration(milliseconds: 400));
      expect(view.offset, greaterThan(80));
      expectCameraStill();
      expect(find.text('3 / 12'), findsOneWidget);
      final snowyOffset = view.offset;
      final pavement = find.byType(SnowPavement);
      expect(t.getTopLeft(pavement).dy, closeTo(t.getBottomLeft(list).dy, .01));
      await t.dragFrom(t.getCenter(pavement), Offset(size.width * .22, 0));
      await t.pump(const Duration(milliseconds: 80));
      expectCameraStill();
      expect(view.offset, closeTo(snowyOffset, .01));
      await t.tap(find.byTooltip('关闭飘雪'));
      await t.pumpAndSettle();
      expect(t.widget<SpatialBlizzard>(weather).enabled, isFalse);
      expect(pavement, findsNothing);
      expect(t.state<SpatialViewState>(store), same(state));
      expect(view.offset, closeTo(snowyOffset, .01));
      expect(find.text('3 / 12'), findsOneWidget);
      final offset = view.offset;
      final reflection = find.byKey(const ValueKey('reflection'));
      Future<void> checkPan(Offset from, double dx) async {
        final near = t.getCenter(store).dx;
        final far = t.getCenter(peak).dx;
        final storeYaw = t.widget<SpatialView>(store).scene.yaw;
        await t.timedDragFrom(
          from,
          Offset(dx, 0),
          const Duration(milliseconds: 350),
        );
        await t.pumpAndSettle();
        final shopDx = (t.getCenter(store).dx - near) * dx.sign;
        final peakDx = (t.getCenter(peak).dx - far) * dx.sign;
        expect(shopDx, greaterThan(20));
        expect(peakDx, inExclusiveRange(0, shopDx * .02));
        expect(t.widget<SpatialModel>(peak).scene.yaw, 0);
        expect(t.widget<SpatialView>(store).scene.yaw, isNot(storeYaw));
        expect(t.getCenter(reflection).dx, closeTo(t.getCenter(store).dx, .01));
        expect(
          t.widget<SpatialView>(reflection).scene,
          same(t.widget<SpatialView>(store).scene),
        );
        expect(view.offset, closeTo(offset, .01));
      }

      // The uncovered backdrop remains interactive in list mode.
      await checkPan(Offset(size.width * .4, 56), size.width * .23);
      final peakY = t.getCenter(peak).dy;
      await t.tap(find.byTooltip('只看风景'));
      await t.pumpAndSettle();
      expect(t.getCenter(peak).dy, closeTo(peakY, .01));
      await checkPan(
        Offset(size.width * .7, size.height * .27),
        -size.width * .5,
      );
      await checkPan(
        Offset(size.width * .3, size.height * .64),
        size.width * .5,
      );
      final shopSize = t.getSize(store).width;
      final peakZoom = t.widget<SpatialModel>(peak).scene.zoom;
      final point = size.center(Offset.zero);
      await t.tapAt(point);
      await t.pump(const Duration(milliseconds: 90));
      await t.tapAt(point);
      await t.pumpAndSettle();
      final nearRatio = t.getSize(store).width / shopSize;
      final farRatio = t.widget<SpatialModel>(peak).scene.zoom / peakZoom;
      expect(nearRatio, greaterThan(1.5));
      expect(farRatio, inExclusiveRange(1, 1.01));
      await t.tap(find.byTooltip('显示行程'));
      await t.pumpAndSettle();
      expect(view.offset, closeTo(offset, .01));
      expect(find.text('3 / 12'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
