import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spatial_example/main.dart';
import '../test/widget_test.dart' as suite;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  suite.main();
  testWidgets('lighting controls repaint Orbit on device', (tester) async {
    final bytes = await rootBundle.load('assets/orbit.glb');
    await tester.pumpWidget(MaterialApp(home: Playground(SpatialMesh(bytes))));
    await tester.pumpAndSettle();
    final state = tester.state<PlaygroundState>(find.byType(Playground));
    final initial = state.lights;
    final geometry = state.cache;

    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    Future<int> brightness() async {
      final frame = tester.renderObject<RenderRepaintBoundary>(
        find
            .ancestor(
              of: find.byKey(const ValueKey('model-frame')),
              matching: find.byType(RepaintBoundary),
            )
            .first,
      );
      final image = await frame.toImage(pixelRatio: .5);
      final pixels = (await image.toByteData())!.buffer.asUint8List();
      image.dispose();
      int sum = 0;
      for (int i = 0; i < pixels.length; i += 4) {
        sum += pixels[i] + pixels[i + 1] + pixels[i + 2];
      }
      return sum;
    }

    Future<void> slide(String label, double dx) async {
      final control = find.byKey(ValueKey(label));
      await tester.ensureVisible(control);
      await tester.pumpAndSettle();
      await tester.drag(control, Offset(dx, 0));
      await tester.pumpAndSettle();
    }

    final before = await brightness();
    await slide('强度', -120);
    final dim = await brightness();
    debugPrint('Orbit RGB sum before=$before dim=$dim');
    expect(dim, lessThan(before * .9));
    expect(state.cache, same(geometry));
    await tap('霓虹');
    expect(state.lights.shape, LightShape.point);
    expect(await brightness(), isNot(before));
    await tap('追光');
    expect(state.lights.shape, LightShape.spot);
    await tester.drag(find.text('方位角'), const Offset(0, -170));
    await tester.pumpAndSettle();
    await slide('柔边', 52);
    expect(state.lights.softness, greaterThan(.48));
    await tester.drag(find.byKey(const ValueKey('柔边')), const Offset(0, 240));
    await tester.pumpAndSettle();
    await tap('面光');
    expect(state.lights.shape, LightShape.area);
    await slide('灯面宽度', 50);
    expect(state.lights.width, greaterThan(4));
    await tap('光色');
    await slide('色温', -65);
    expect(state.lights.temperature, lessThan(6500));
    await tap('辅光');
    await slide('轮廓光', 65);
    expect(state.lights.rim, greaterThan(.18));
    await tap('表面');
    await slide('自发光', 65);
    expect(state.lights.emission, greaterThan(.65));
    await tap('收起');
    expect(find.text('调光'), findsOneWidget);
    await tap('调光');
    await tap('重置');
    expect(state.lights, same(initial));
    expect(await brightness(), before);
  });
}
