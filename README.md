# Flutter Spatial

Interactive 3D overlays for Flutter on iOS and Android. **Early prototype.**

第一版验证一个交互问题。Blender 生成的机器人 Orbit 悬浮在列表上。点头部增加点击次数，从胸口圆环中间点选或滑动列表。左右拖动身体可以转动机器人，转到侧面时圆孔被遮住，同一位置会命中模型，静止时无需动画循环。

![Orbit on the iOS simulator](docs/orbit-lighting.png)

## Lighting / 实时布光

在 Orbit 示例中切换柔光棚、暖阳、霓虹、追光，左右旋转模型观察受光面。右上角可切换纯色背景、复制灯光 JSON 或重置灯光及视角。收起面板会保留本次参数，重启应用恢复默认值。

| 分组 | 可调参数 |
| --- | --- |
| 主光 | 平行光、点光、聚光、面光。调节强度和角度，向上滑动查看更多灯型专属参数 |
| 光色 | 主光色、色温、全局曝光、轮廓色 |
| 辅光 | 环境光、补光、轮廓光、脚底接触阴影 |
| 表面 | 高光、粗糙度、眼睛与胸环自发光 |

[SpatialLights](lib/lighting.dart) 使用相机坐标，X 向右、Y 向上、Z 朝观察者。方位角与仰角使用度，局部灯位置以模型预览中心为原点，距离以模型单位表示。颜色导出为 ARGB 整数。投影不变时复用三角形位置与深度顺序，仅重新计算颜色。

这是 CPU 逐面着色的风格化预览。面光用四点采样，色温用冷暖插值，接触阴影用模糊椭圆，不计算物体间投影、光线反弹或真实光度。透明区域和阴影均允许下层列表接收触摸。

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

## Simulator / 模拟器

在 example 目录执行。Xcode 27.2 搭配 Apple Silicon 模拟器时，使用以下临时构建配置将示例的最低 iOS 版本设为 15，架构设为 arm64。其他环境可跳过 export。

```sh
export XCODE_XCCONFIG_FILE="$PWD/../tool/ios-simulator.xcconfig"
flutter devices
flutter test -d <simulator-id> integration_test/orbit_test.dart
flutter run -d <simulator-id>
```

在仓库根目录运行 `blender -b --factory-startup --python-exit-code 1 -P tool/robot.py` 可重新生成 [Orbit](example/assets/orbit.glb)。模型使用 Blender 5.2.1 生成，脚本会覆盖该示例资产。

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

[示例渲染器](example/lib/orbit.dart) 只读取随附 GLB 的单网格、已烘焙变换、紧密排列的浮点顶点、16 位索引和纯色材质。它用正交投影和三角形平均深度排序绘制模型，局部遮挡可能有误差。绘制和命中检测共用投影后的多边形，避免截图和异步事件转发。当前按面逐一检查，只适合小型示例。组件不会自动读取任意子控件的透明度，也不会更改无障碍语义区域。

## Roadmap / 后续验证

- Compare native transparent textures on iOS and Android with the same GLB asset. Check edge blending, resize and resume.
- Measure frame times, idle power and picking latency on physical devices before choosing a rendering backend.
- Add versioned, AI-editable scene data with stable node IDs and incremental updates.

Native model loading, GPU alpha picking and scene files are planned. No device performance claims yet.

[MIT](LICENSE)
