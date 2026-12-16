import 'package:flutter/widgets.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
