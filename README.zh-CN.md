# Flutter 3D Widget

[English](README.md)

[**观看 19 秒介绍视频**](https://3d.tinyimage.space/fuji/intro.mp4) · [富士山示例源码](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/fuji.dart)

[![点穿便利店打卡，滑动列表查看刚选中的行，再从列表外横拖街景](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/docs/fuji.webp)](https://3d.tinyimage.space/fuji/intro.mp4)

**富士山下**　点一下便利店，给后面的行程打卡。手指从同一位置上滑，就能看到刚勾选的那一行。店面使用 `SpatialHitMode.none`，模型覆盖的区域也能穿透。列表会接住手势，横拖天空可以带动街景。

### 在富士山下的雪地画一颗心

[**观看 20 秒积雪互动演示**](https://3d.tinyimage.space/fuji/snow.mp4?v=0.4.5) · [路面积雪源码](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/snow_pavement.dart)

[![手指在雪地画心，痕迹跟着街景移动，随后被新雪填平](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/docs/snow.webp?v=0.4.5)](https://3d.tinyimage.space/fuji/snow.mp4?v=0.4.5)

点右上角的风景按钮，再点雪花。等路面铺上薄雪，用手指在便利店前画一颗心，就能看到雪下的湿路和倒影。横拖天空时，痕迹会留在路面原处，约 8 秒后被新雪盖住。

插件里的 `SpatialBlizzard` 负责飘雪和雾气。示例中的 [`SnowPavement`](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/snow_pavement.dart) 负责积雪和擦除，只在下雪时接收路面范围内的手势。关闭雪效后，路面恢复原来的拖动操作。

用 `SpatialBlizzard` 包住有明确宽高的组件。这里的 `snowing` 是开关状态，`scene` 是要展示的组件。

```dart
SpatialBlizzard(
  enabled: snowing,
  snowStyle: SpatialSnowStyle.softFlakes,
  snowfall: 1,
  fallSpeed: 0.12,
  flakeSize: 1.9,
  wind: 0.012,
  gusts: false,
  fog: 0.18,
  child: scene,
)
```

`fallSpeed` 控制下落速度，`flakeSize` 控制大小，默认都是 1。原有的风雪样式 `SpatialSnowStyle.streaks` 仍为默认值。只要雾气就设 `snowfall: 0`，只要雪就设 `fog: 0`。雨天可以参考[灯塔港的绘制代码](https://github.com/bugeng777/flutter_3d_widget/blob/main/tool/lab/lib/weather.dart)。

### 默认交互

**点到松鼠，就和松鼠互动。点到松鼠周围的空白，就能操作下面的页面。** 即使按钮和模型组件的矩形范围重叠，只要按下的位置没有被模型覆盖，就能直接点击按钮，也能从空白处起手滚动列表。

- **活动页**　让 3D 吉祥物探出抽奖卡片。点松鼠触发互动，点它旁边露出的「领取奖励」按钮照常领奖。
- **不规则布局**　让商品模型跨越两张卡片，或让角色悬浮在信息流上。模型轮廓外的入口仍可点击，无需为每个姿势手绘热区。

### 交互预览 · Flutter Web Playground

[**在线体验 · Live demo**](https://3d.tinyimage.space/) · [预览项目与网页导出说明](playground/README.md) · [查看 Flutter 实现](playground/lib/main.dart)

[**灯塔港**](https://3d.tinyimage.space/?model=harbor) · [**弹珠工坊**](https://3d.tinyimage.space/?model=marbles) · [**雪山缆车**](https://3d.tinyimage.space/?model=alpine) · [白昼中继](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/example.md)

默认打开灯塔港。点「天气示例」（手机上为雷雨图标），在模型空白处滚动预报列表，再点选时间行。左上角菜单可切换到 [甲虫松鼠](https://3d.tinyimage.space/?model=squirrel)、鹈鹕或机器人。

在仓库根目录运行 `cd playground && flutter pub get && flutter run -d chrome`。拖动模型、调整光源、切换材质，点「查看代码」复制当前 Dart 配置。

[![灯塔港交互预览，左侧是可旋转的景观，右侧可实时调整光影、材质、镜头与交互](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/docs/playground.png)](https://3d.tinyimage.space/)

**试一下穿透**　打开「交互」，点一次「底层按钮」（景观左上角、角色左下角）。切到「整个方框」再点同一位置，观察计数和点击接收方的变化。

### 点击穿透 · Touch Pass-Through

![每栏先点松鼠脸部，再点模型框内的空白，文字为两次点击的接收方](docs/squirrel/hit.png)

| `hitMode` | ① 点松鼠脸部 | ② 点左上角空白 | 适用场景 |
| --- | --- | --- | --- |
| **`SpatialHitMode.mesh`（默认）** | 模型响应 | **底层页面响应** | 可互动的活动吉祥物 |
| `SpatialHitMode.bounds` | 模型响应 | 组件接收，回调得到 `null` | 整块可点的商品预览 |
| `SpatialHitMode.none` | 底层页面响应 | 底层页面响应 | 纯装饰动画 |

[查看活动页 Stack 示例](docs/squirrel.md#campaign) · [对比点击和拖动](docs/squirrel.md#gesture)

[**甲虫松鼠功能图鉴 · 25 组 Flutter 渲染对照图**](docs/squirrel.md)　按画面选择中英文术语、Dart 参数和调用示例。截图来自 iOS 模拟器。

![从左到右为无光照、实时光照、外壳换色](docs/squirrel/overview.png)

| 想要的效果 | 调用入口 | 对照图 |
| --- | --- | --- |
| 材质原色、半透明、换色 | `lightingEnabled`、`scene.colors`、`scene.hidden` | [着色与材质](docs/squirrel.md#material) |
| 关闭阴影、椭圆阴影、网格投影 | `shadowEnabled`、`shadowMode` | [地面阴影](docs/squirrel.md#shadows) |
| 点击穿透、关闭旋转缩放 | `hitMode`、`gesturesEnabled` | [命中测试](docs/squirrel.md#touch) |
| 正交、透视、水平旋转、俯仰 | `scene.perspective`、`fov`、`yaw`、`pitch` | [镜头与构图](docs/squirrel.md#camera) |
| 主光、补光、轮廓光、粗糙度 | `scene.lights` | [布光](docs/squirrel.md#light) · [表面](docs/squirrel.md#surface) |
| 播放、暂停、变速、限帧 | `scene.animation`、`paused`、`speed`、`maxFps` | [动画](docs/squirrel.md#animation) · [限帧](docs/squirrel.md#fps) |

## 在自己的 App 里使用

通过 [pub.dev](https://pub.dev/packages/flutter_3d_widget) 安装稳定版。

```sh
flutter pub add flutter_3d_widget
```

如需试用 GitHub 主分支的开发版，可改用以下命令。

```sh
flutter pub add "flutter_3d_widget:{git: https://github.com/bugeng777/flutter_3d_widget.git}"
```

将自己的 GLB 放到应用的 `assets/pet.glb`，在 `pubspec.yaml` 已有的 `flutter` 节点中声明资源。示例松鼠可从 [squirrel.glb](https://github.com/bugeng777/flutter_3d_widget/blob/main/tool/lab/assets/squirrel.glb) 获取。

```yaml
flutter:
  assets:
    - assets/pet.glb
```

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

class Pet extends StatelessWidget {
  const Pet({super.key});

  @override
  Widget build(BuildContext context) =>
      const SpatialModel.asset('assets/pet.glb');
}
```

默认使用透明背景，自动适配模型尺寸，支持拖动旋转和双指缩放。空白区域的触摸会传到底层。组件只依赖 Flutter SDK，无需注册路由、初始化全局状态、声明系统权限或修改原生工程。模型由接入方提供。适用范围为平色三角网格和节点动画，不支持纹理或骨骼蒙皮。

### 自动保持完整入镜（0.4.1 起）

```dart
const SpatialModel.asset('assets/pet.glb', keepInFrame: true)
```

`SpatialModel.memory` 和 `SpatialView` 同样支持。默认关闭，允许放大局部。开启后，按当前姿态和镜头的投影范围等比缩小，四边各留至少 2% 空间。旋转和动画可能引起画面大小变化。隐藏部件也参与计算，切换可见性时构图不会跳动。点选与阴影跟随模型调整，阴影本身可能超出边界。此选项处理屏幕边缘裁切，不处理透视相机近裁面或父级额外遮挡。

### 常用参数

```dart
SpatialModel.asset(
  'assets/pet.glb',
  size: 240,
  scene: const SpatialScene(
    yaw: -12, pitch: 4, zoom: 1,
    animation: 'sway', speed: 1,
  ),
  maxFps: 30,
  lightingEnabled: true,
  shadowEnabled: false,
  gesturesEnabled: true,
  hitMode: SpatialHitMode.mesh,
  onTap: (hit) => debugPrint(hit?.node),
  placeholder: const SizedBox.shrink(),
  errorBuilder: (context, error, stack) => const Text('模型加载失败'),
)
```

- **来源** `SpatialModel.asset` 使用上层 `DefaultAssetBundle`，也可传 `bundle` 或提供资源的 `package` 名。对已获取的 `ByteData` 使用 `SpatialModel.memory(data)`。同一份数据在重建时保持实例不变，更新时替换实例。
- **布局** `size` 默认 200 逻辑像素，受父组件约束。放入铺满屏幕的 Stack 时可用 `Positioned` 或 `Align` 定位。`normalize` 默认开启，按初始姿态等比居中。需要保留原坐标时传 `false`。
- **动画与材质** 默认静止。支持 `spin`、`sway`、`float` 和 `clip:动作名`。使用仓库中的松鼠时将动画设为 `clip:Acorn`。可用 `scene.copyWith(colors: {'Shell': 0xff008577})` 修改具名材质。
- **状态** 默认由组件保管手势产生的镜头状态。传入 `onChanged: (next) => setState(() => scene = next)` 后由父组件控制，记得同时传 `scene: scene`。业务参数变更不会重新解析模型。更换来源或归一化方式会重新加载。重试同一来源时可更换组件 Key。
- **事件** `gesturesEnabled: false` 关闭旋转缩放，保留点按。`hitMode: SpatialHitMode.none` 让全部触摸穿透。仅包围盒命中时 `onTap` 可能得到 null。
- **异常** 加载中和失败时默认留空，推荐设置 `errorBuilder` 处理资源缺失、GLB 不受支持和动画名错误。加载完成前自定义占位控件的点击行为由业务方决定。
- **复用** 需要多处展示相同模型时，在页面加载阶段调用一次 `await SpatialMesh.loadAsset('assets/pet.glb')`，多个 `SpatialView(mesh: mesh)` 可以共享结果。组件不建立全局缓存。

### 网格地面阴影 · Planar Projected Shadow

![地面阴影关闭、默认椭圆与轮廓投影的对照](docs/squirrel/shadow.png)

给 `SpatialModel` 或 `SpatialView` 设置 `shadowMode: SpatialShadowMode.projected` 和 `shadowEnabled: true`。可将后者绑定到开关，关闭时跳过阴影计算与绘制。推荐从 `SpatialScene(pitch: 18, zoom: .735, lights: SpatialLights(azimuth: -35, elevation: 62, shadow: .32))` 开始。正交视角下俯角为零时地面侧对镜头，阴影会缩成一条线。给低角度侧光留出足够的画面边距。

阴影沿主光方向将当前姿势的三角面投射到初始最低点所在的水平面。所有灯型均按平行光方向近似，阴影边缘统一模糊。隐藏与全透明面不投影，其他面按实心处理。阴影不拦截触摸。仅支持地面投影，暂不支持模型自阴影。保留默认 `SpatialShadowMode.blob` 可减少开销。

## 示例应用

### 白昼中继 · Daylight Relay

运行示例后，点击「富士山下」左上角的网格按钮进入白昼中继。

极夜前，装着春播种子的浮空温室失去联系。作为值班员，你要在回声井接收呼叫，在折光塔送出引航光束，最后引导飞艇停靠浮标港。

三个 Tab 都可以直接体验，无需先调频。回声井展示静态白模。折光塔的「光影参数」可切换光照、轮廓光和投影，调整方位与亮度。在浮标港点「走近廊桥」，可以近看引航员和系泊工在拱桥上擦肩而过，巡桥员沿上层廊桥巡视。点「港口全景」能看到缆车往返、风机旋转和飞艇悬停。

浮标港的「风雪参数」可以调节雪量、横向风力、冰雾浓度和港口动画速度。降雪、阵风和港口动画可以分别关闭，切换站点会保留本次设置。

示例默认使用「极致」。点左上角的帧率面板可随时切换。建议在浮标港观察飞艇和风雪。面板中的 Hz 是屏幕刷新率，画面 FPS 统计 Flutter 完成光栅化的帧，模型 FPS 统计主模型每秒重新投影的次数。静止的白模可以显示 0 FPS。

| 档位 | 模型自动动画上限 | 风雪更新上限 |
| --- | --- | --- |
| 省电 `powerSaving` | 30 FPS | 15 FPS |
| 均衡 `balanced` | 60 FPS | 30 FPS |
| 极致 `ultra` | 跟随 Flutter 帧时钟 | 跟随 Flutter 帧时钟 |

将同一份 `performanceMode: SpatialPerformanceMode.balanced` 传给模型和外层 `SpatialBlizzard` 即可联动。该参数优先于 `maxFps`，省略时沿用原来的设置。手势和镜头调整仍即时响应。Android 示例在前台时，三档都向窗口请求屏幕支持的最高刷新率。Android 11 起还对 Flutter 绘图 Surface 发出相同请求。打开帧率面板可以对照请求值和当前刷新率，实际值由系统决定。省电档只减少模型和天气更新，不保证屏幕降频。组件本身不会修改宿主应用的刷新率。

从 0.4.1 起，[SpatialBlizzard](lib/src/blizzard.dart) 可以包裹 `SpatialView` 或 `SpatialModel`。它在模型前后分层绘制风雪和雾，保留透明区域的点击穿透。将 `wind` 设为负值可反转风向，将 `fog` 或 `snowfall` 设为 0 可单独关闭冰雾或降雪。设置 `enabled: false` 会停止天气刷新，释放雾纹缓存。

拖动模型或山景旋转视角，双指缩放，点选部件查看名称。[三层山脉](example/lib/terrain.dart) 随镜头产生视差，转动时能看到山峰逐渐遮住太阳。天线左侧的电台按钮位于模型下层，可从模型空白处点开。滑到目标频率后按「记录电文」，在「航行日志」回看每段消息。进度保留到本次应用退出。

点击山后的日期可以重播翻页，上下拖动数字可以控制纸页弯折，松手回到今天。[日历](example/lib/calendar.dart) 使用同一个 GLB 的 16 个相连节点带动纸张和数字，按设备当地日期更新。

[查看接入代码和模型](example/example.md) · [Flutter 场景](example/lib/relay.dart)

<img src="docs/relay.png" width="320" alt="回声井模拟器截图"> <img src="docs/blizzard.png" width="320" alt="浮标港风雪参数模拟器截图">

旧版渲染对照、控制面板和性能测试位于 [开发实验项目](tool/lab/)。以下涉及调试面板的操作均在该项目中进行。

## 已解析网格与受控视图

在加载阶段用 `await SpatialMesh.loadAsset('assets/orbit.glb', normalize: false)` 读入模型，在多个视图间复用该实例。将下方模型叠在 Stack 的列表上层，使用 State 保存场景。

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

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
- **场景** 右上角大括号打开 [JSON 编辑器](docs/scene.md)。可只提交变化，或恢复完整场景。切换到 Orbit 时读取 [orbit.json](tool/lab/assets/orbit.json)。[调试命令](docs/cli.md) 支持读取、增量调整、替换、透明 PNG 截图、命中查询及性能采样。
- **点击** SpatialHitMode.mesh 为默认值，按绘制顺序拾取节点与材质。bounds 拦截整个方形，none 允许全部穿透。完全透明和隐藏的面跳过拾取。

## 渲染开关

[渲染性能调研与 Fragment Shader 评估](https://github.com/bugeng777/flutter_3d_widget/blob/main/docs/render-performance.md) 记录了四个模型的 CPU 基准、点击穿透回归和真机验证计划。另见 [GPU 渲染路径与索引阴影实验](https://github.com/bugeng777/flutter_3d_widget/blob/main/docs/gpu-rendering.md)。

装饰性场景可以给模型设置 `maxFps: 30`，给外层 `SpatialBlizzard` 设置 `maxFps: 15`，分别减少模型和风雪的更新次数。拖动镜头时模型仍会立即响应。[镜头启停基准](https://github.com/bugeng777/flutter_3d_widget/blob/main/docs/render-performance.md#a2-transition)单独测量了停转后前两帧的 CPU 耗时。实验中的光照缓存仍默认关闭。

点示例底部的「性能」单独调整以下参数。它们属于 `SpatialView` 的运行选项，场景 JSON 不受影响。

| 参数 | 默认值 | 效果 |
| --- | --- | --- |
| `maxFps` | `null` | 设为 30 可减少自动动画的投影和绘制次数。动画时钟仍随屏幕刷新，手势和场景编辑可立即更新。 |
| `lightingEnabled` | `true` | 关闭后跳过法线和逐面光照计算，保留材质颜色与透明度。 |
| `shadowEnabled` | `true` | 关闭后跳过地面模糊阴影。 |
| `hitMode` | `SpatialHitMode.mesh` | 设为 `SpatialHitMode.none` 让所有触摸透传。开启拾取时也只在首次查询当前投影时构造索引。 |

展示静态角色时，可用 `scene.copyWith(paused: true, progress: 0.25)` 停在动作的四分之一处。[限帧对照图](docs/squirrel.md#fps)展示了三种采样频率。示例的 FPS 统计每秒模型重投影次数，包含手势与镜头变更。光照、阴影或材质颜色变化可复用静态投影。

## Lighting / 实时布光

[用松鼠对比光源类型](docs/squirrel.md#light)，或在 Orbit 示例中切换柔光棚、暖阳、霓虹、追光，左右旋转模型观察受光面。右上角可切换纯色背景、复制完整场景 JSON 或重置场景。收起面板会保留本次参数，重启应用恢复默认值。

| 分组 | 可调参数 |
| --- | --- |
| 主光 | 平行光、点光、聚光、面光。调节强度和角度，向上滑动查看更多灯型专属参数 |
| 光色 | 主光色、色温、全局曝光、轮廓色 |
| 辅光 | 环境光、补光、轮廓光、脚底接触阴影 |
| 表面 | 高光、粗糙度、眼睛与胸环自发光 |

[SpatialLights](lib/lighting.dart) 使用相机坐标，X 向右、Y 向上、Z 朝观察者。方位角与仰角使用度，局部灯位置以模型预览中心为原点，距离以模型单位表示。颜色导出为 ARGB 整数。投影不变时复用三角形位置与深度顺序，仅重新计算颜色。

这是 CPU 逐面着色的风格化预览。面光用四点采样，色温用冷暖插值，默认接触阴影用模糊椭圆，不计算物体间投影、光线反弹或真实光度。透明区域和阴影均允许下层列表接收触摸。

## Try it / 运行示例

Use Flutter 3.41.9 with Dart 3.11.5 (tested locally for widget tests).
Generate the standard platform runners once after cloning.

```sh
git clone https://github.com/bugeng777/flutter_3d_widget.git
cd flutter_3d_widget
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
flutter run -d <simulator-id>
```

在仓库根目录运行 `blender -b --factory-startup --python-exit-code 1 -P tool/robot.py` 可重新生成 [Orbit](tool/lab/assets/orbit.glb)。将脚本换成 `tool/squirrel.py` 或 `tool/pelican.py` 可生成对应的 GLB 和 models 目录中的可编辑 Blender 工程。模型使用 Blender 5.2.1 生成，脚本会覆盖对应的示例资产。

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

[开发排期与验收计划](https://github.com/bugeng777/flutter_3d_widget/blob/main/docs/roadmap.md) 包含后续性能优化的任务拆分、双端性能验收和后续版本窗口。

- 比较原生透明纹理和 Flutter 自绘的 GPU 成本、抗锯齿与遮挡精度。当前未引入 Filament。
- 用真机发布构建验证高刷新率、内存和持续运行功耗。
- 扩展动画、纹理和复杂材质支持。

[MIT](LICENSE)

[开发阶段与双端验证记录](docs/verification.md)

## 作者的其他作品 · Also by the same author

`flutter_3d_widget` 的作者也开发了 [tinyimage.space](https://tinyimage.space/)，一款免费的在线图片压缩工具。图片在浏览器本地压缩，无需上传。想体验 3D 组件，请访问 [3d.tinyimage.space](https://3d.tinyimage.space/)。

The author of `flutter_3d_widget` also built [tinyimage.space](https://tinyimage.space/), a free tool that compresses images in your browser without uploading them. The interactive 3D demo is at [3d.tinyimage.space](https://3d.tinyimage.space/).
