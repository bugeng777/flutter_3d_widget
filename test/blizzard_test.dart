import 'package:flutter/widgets.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('existing callers keep the original blizzard settings', () {
    const weather = SpatialBlizzard(child: SizedBox());
    expect(weather.snowStyle, SpatialSnowStyle.streaks);
    expect(weather.fallSpeed, 1);
    expect(weather.flakeSize, 1);
    expect(
      () => SpatialBlizzard(fallSpeed: 0, child: const SizedBox()),
      throwsAssertionError,
    );
    expect(
      () =>
          SpatialBlizzard(flakeSize: double.infinity, child: const SizedBox()),
      throwsAssertionError,
    );
  });

  testWidgets('soft flakes switch styles and release their clock', (t) async {
    Future<void> show(
      SpatialSnowStyle style, {
      double density = 1,
      bool enabled = true,
    }) async {
      await t.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SpatialBlizzard(
            enabled: enabled,
            snowStyle: style,
            snowfall: density,
            fog: 0,
            wind: 0,
            fallSpeed: .12,
            flakeSize: 2,
            child: const SizedBox(),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 60));
      expect(t.takeException(), isNull);
    }

    await show(SpatialSnowStyle.softFlakes);
    expect(t.binding.transientCallbackCount, greaterThan(0));
    await show(SpatialSnowStyle.streaks);
    await show(SpatialSnowStyle.softFlakes);
    await show(SpatialSnowStyle.softFlakes, density: 0);
    expect(t.binding.transientCallbackCount, 0);
    await show(SpatialSnowStyle.softFlakes);
    await show(SpatialSnowStyle.softFlakes, enabled: false);
    expect(t.binding.transientCallbackCount, 0);
    await show(SpatialSnowStyle.softFlakes);
    await t.pumpWidget(const SizedBox.shrink());
    expect(t.binding.transientCallbackCount, 0);
  });

  testWidgets(
    'Fog and snow preserve taps in gaps, child identity and idle time',
    (t) async {
      var through = 0, picked = 0;
      final child = GlobalKey();
      Future<void> show({
        bool enabled = true,
        double fog = 1,
        double snow = 1,
        double wind = 1,
      }) async {
        await t.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => through++,
                ),
                SpatialBlizzard(
                  enabled: enabled,
                  snowfall: snow,
                  wind: wind,
                  fog: fog,
                  child: Center(
                    child: GestureDetector(
                      key: child,
                      behavior: HitTestBehavior.opaque,
                      onTap: () => picked++,
                      child: const SizedBox.square(dimension: 80),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      await show();
      final state = child.currentContext;
      expect(state, isNotNull);
      await t.pump(const Duration(milliseconds: 40));
      expect(t.binding.transientCallbackCount, greaterThan(0));
      await t.tapAt(const Offset(12, 12));
      await t.tap(find.byKey(child));
      expect([through, picked], [1, 1]);
      await show(snow: 0, wind: 0);
      expect(
        t.binding.transientCallbackCount,
        0,
        reason: 'Still fog is static',
      );
      await show(snow: 0, wind: -1);
      await t.pump(const Duration(milliseconds: 70));
      expect(t.binding.transientCallbackCount, greaterThan(0));
      await show(fog: 0, snow: 0);
      expect(t.binding.transientCallbackCount, 0);
      expect(child.currentContext, same(state));
      await show(fog: 0);
      await t.pump(const Duration(milliseconds: 70));
      expect(t.binding.transientCallbackCount, greaterThan(0));
      await show(enabled: false);
      expect(child.currentContext, same(state));
      expect(t.binding.transientCallbackCount, 0);
      await show();
      await t.pumpWidget(const SizedBox.shrink());
      expect(t.binding.transientCallbackCount, 0);
    },
  );
}
