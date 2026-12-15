# Flutter Spatial

Interactive 3D overlays for Flutter on iOS and Android. **Experimental Flutter package.**

Blender 生成的机器人 Orbit 悬浮在列表上。点头部增加点击次数，从胸口圆环中间点选或滑动列表。左右拖动身体可以转动机器人，转到侧面时圆孔被遮住，同一位置会命中模型，静止时无需动画循环。

![Orbit on the iOS simulator](docs/orbit-scene.png)

## 可复用组件

在加载阶段用 `SpatialMesh(await rootBundle.load('assets/orbit.glb'))` 读入模型，在多个视图间复用该实例。其他尺寸的 GLB 可传 `normalize: true`。将下方模型叠在 Stack 的列表上层，使用 State 保存场景。

```dart
import 'package:flutter/material.dart';
import 'package:flutter_spatial/flutter_spatial.dart';

class ModelOverlay extends StatefulWidget {
  const ModelOverlay(this.mesh, {super.key});
  final SpatialMesh mesh;
  @override
  State<ModelOverlay> createState() => _ModelOverlayState();
}

class _ModelOverlayState extends State<ModelOverlay> {
  SpatialScene scene = const SpatialScene();
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 320,
    child: SpatialView(
      mesh: widget.mesh,
      scene: scene,
      onChanged: (next) => setState(() => scene = next),
      onTap: (hit) => debugPrint(hit?.node),
    ),
  );
}
```

- **镜头** 支持正交和透视、水平与俯仰旋转、双指缩放和视场角。按实际组件尺寸裁剪。
- **动作** 支持自转、悬浮、摇摆和从 Blender 导出的 Wave 节点动画。可调整速度、暂停、定格和继续播放。停播或应用进入后台时停止动画时钟。
- **材质** 点击可见部件选择材质，也能在下拉列表中选。相同材质的零件会一起变化。可设置颜色、透明度、隐藏或还原。
- **场景** 右上角大括号打开 [JSON 编辑器](docs/scene.md)。可只提交变化，或恢复完整场景。示例启动时读取 [orbit.json](example/assets/orbit.json)。[调试命令](docs/cli.md) 支持读取、增量调整、替换、透明 PNG 截图、命中查询及性能采样。
- **点击** SpatialHitMode.mesh 为默认值，按绘制顺序拾取节点与材质。bounds 拦截整个方形，none 允许全部穿透。完全透明和隐藏的面跳过拾取。

## Lighting / 实时布光

在 Orbit 示例中切换柔光棚、暖阳、霓虹、追光，左右旋转模型观察受光面。右上角可切换纯色背景、复制完整场景 JSON 或重置场景。收起面板会保留本次参数，重启应用恢复默认值。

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

[渲染组件](lib/src/view.dart) 使用 Flutter Canvas 和 CPU 几何计算，按三角形平均深度排序。显示和拾取共享同一投影，按水平分区减少每次触摸的候选面。局部交叠可能出现遮挡误差，未读取纹理像素透明度，未改变无障碍语义区域。支持的 [GLB 子集](docs/mesh.md) 包含节点 TRS 动画，未实现骨骼蒙皮和完整 PBR。

## Roadmap / 后续验证

- 比较原生透明纹理和 Flutter 自绘的 GPU 成本、抗锯齿与遮挡精度。当前未引入 Filament。
- 用真机发布构建验证高刷新率、内存和持续运行功耗。
- 扩展动画、纹理和复杂材质支持。

[MIT](LICENSE)

[开发阶段与双端验证记录](docs/verification.md)
