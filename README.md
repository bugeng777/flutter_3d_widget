# Flutter Spatial

Interactive 3D overlays for Flutter on iOS and Android. **Early prototype.**

第一版验证一个交互问题。立体圆环悬浮在列表上，手指点中圆环就操作模型，点到圆环中间的孔就操作下层列表。拖动圆环可以改变倾角，静止时无需动画循环。

## Try it / 运行示例

Use Flutter 3.41.9 with Dart 3.11.5 (tested locally for widget tests).
Generate the standard platform runners once after cloning.

```sh
git clone https://github.com/bugeng777/flutter_spatial.git
cd flutter_spatial
flutter pub get
flutter test
cd example
flutter create --no-pub --platforms=ios,android --org dev.flutterspatial --project-name spatial_example .
flutter pub get
flutter test
flutter run
```

## How it works / 实现

Place a SpatialHitRegion above a ListView in a Stack. Put gesture detectors
**inside** the region. The predicate receives local logical pixels and the
laid-out size. Returning false skips the entire subtree on pointer down.

```dart
SpatialHitRegion(
  contains: (point, size) => silhouette.contains(point),
  child: GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onModelTap,
    child: modelView,
  ),
)
```

示例在 [main.dart](example/lib/main.dart) 中用正交投影绘制环面。绘制和命中检测共用投影后的多边形，避免截图和异步事件转发。当前按面逐一检查，只适合小型示例。组件不会自动读取任意子控件的透明度，也不会更改无障碍语义区域。

## Roadmap / 后续验证

- Compare native transparent textures on iOS and Android with the same GLB asset. Check edge blending, resize and resume.
- Measure frame times, idle power and picking latency on physical devices before choosing a rendering backend.
- Add versioned, AI-editable scene data with stable node IDs and incremental updates.

Native model loading, GPU alpha picking and scene files are planned. No device performance claims yet.

[MIT](LICENSE)
