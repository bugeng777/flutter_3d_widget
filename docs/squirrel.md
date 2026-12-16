# 甲虫松鼠 · Flutter 3D Widget 功能图鉴

先看图选效果，再看图下的 Dart 参数。图片来自 iPhone 18 Pro 模拟器上实际运行的 Flutter 组件，使用同一个 [松鼠 GLB](../tool/lab/assets/squirrel.glb)。每组从左到右对照，图中的数值是演示值。组件默认值另行标明。

![同一只松鼠，依次使用材质原色、实时光照和紫色甲壳](squirrel/overview.png)

| 想实现的效果 | 从哪里改 |
| --- | --- |
| 吉祥物叠在领奖按钮上，空白处仍能点击、滚动 | [活动页示例](#campaign) · [点击穿透](#touch) |
| 切换模型轮廓、整块方框和纯装饰模式 | [命中测试与事件穿透](#touch) · `hitMode` |
| 能点松鼠，禁止拖动和缩放 | [手势控制](#gesture) · `gesturesEnabled` |
| 做成扁平贴纸，或换一套衣服颜色 | [着色与材质](#material) · `lightingEnabled`、`colors` |
| 关闭阴影、只留脚底阴影、投出尾巴轮廓 | [地面阴影](#shadows) · `shadowEnabled`、`shadowMode` |
| 改变光源、塑造明暗和高光 | [灯型](#light) · [颜色](#color) · [补光和表面](#surface) |
| 转到侧面、俯拍、拉近、切透视 | [镜头与构图](#camera) · `yaw`、`pitch`、`zoom`、`perspective` |
| 让松鼠眨眼，停在某一帧 | [动画与定格](#animation) · `animation`、`paused`、`progress` |
| 减少重绘但保持动作速度 | [动画采样与限帧](#fps) · `maxFps` |

<a id="start"></a>
## 从这段代码开始

将 `squirrel.glb` 放进应用的 `assets/` 并[声明资源和依赖](../README.zh-CN.md#在自己的-app-里使用)。把下面的组件放进页面，即可得到第一组中间的效果。

```dart
import 'package:flutter/material.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

const base = SpatialScene(
  id: 'squirrel', yaw: -12, pitch: 4, zoom: .94,
  animation: 'clip:Acorn', paused: true, progress: .25,
  lights: SpatialLights(
    power: .7, ambient: .32, fill: .24, rim: .21, shine: .08,
  ),
);

class Squirrel extends StatelessWidget {
  const Squirrel({super.key});

  @override
  Widget build(BuildContext context) => const SpatialModel.asset(
    'assets/squirrel.glb',
    scene: base,
    lightingEnabled: true,
    shadowEnabled: false,
  );
}
```

下文沿用 `base`。使用 `copyWith` 时，去掉 `SpatialModel.asset` 前的 `const`。下表按参数生效的位置分成三层。

| 写在哪里 | 管什么 | 例子 |
| --- | --- | --- |
| `SpatialModel.asset(...)` | 组件开关、尺寸、交互 | `shadowEnabled: false` |
| `scene: base.copyWith(...)` | 镜头、动作、材质 | `scene: base.copyWith(yaw: 60)` |
| `scene: base.copyWith(lights: base.lights.copyWith(...))` | 光源和明暗 | `scene: base.copyWith(lights: base.lights.copyWith(rim: 1.4))` |

已加载网格时可用 `SpatialView(mesh: mesh, scene: base)`。下文组件开关也适用于它，手势改用 `onChanged` 控制。场景可[序列化为 JSON](scene.md)，组件开关留给宿主按设备或页面单独设置。

<a id="touch"></a>
## 透明背景与命中测试

**点击穿透 · Touch Pass-Through**　默认的 `SpatialHitMode.mesh` 根据按下那一刻的投影三角形判断是否命中。点到松鼠可以互动，从松鼠旁边的空白处起手可以滚动下层列表。即使模型随后转过来盖住手指，这次手势仍由原来的接收方处理。

**透明合成 · Alpha Compositing**　松鼠背后的杏色和深蓝色来自下层 Flutter 控件。组件本身有透明背景，无需额外开启透明模式。

![同一个透明组件叠在浅色和深色背景上](squirrel/backdrop.png)

**命中测试 · Hit Testing**　下图每栏都按顺序点击了 ① 脸部和 ② 左上角空白处。下方文字显示两次实际点击的结果。可见区域由投影三角形判定，地面阴影不属于网格。

![mesh 命中模型和底层，bounds 命中模型和空白，none 两次都命中底层](squirrel/hit.png)

| `hitMode` | ① 脸部 | ② 空白处 | 适合 |
| --- | --- | --- | --- |
| `SpatialHitMode.mesh`（默认） | `onTap(hit)` | 底层收到点击 | 可互动桌宠、列表浮层 |
| `SpatialHitMode.bounds` | `onTap(hit)` | `onTap(null)` | 方形商品预览区 |
| `SpatialHitMode.none` | 底层收到点击 | 底层收到点击 | 纯装饰动画 |

**部件拾取 · Picking**　读取命中节点和材质时，要处理方框模式的空结果。

```dart
SpatialModel.asset(
  'assets/squirrel.glb',
  scene: base,
  hitMode: SpatialHitMode.mesh,
  onTap: (hit) {
    if (hit != null) debugPrint('${hit.node} / ${hit.material}');
  },
)
```

<a id="campaign"></a>
### 活动页示例 · 让吉祥物和领奖按钮共用一块区域

用 `Stack` 先放奖励按钮，再用 `Positioned.fill` 把松鼠铺在上层。**整个按钮都位于模型组件的矩形范围内**。点左下角露出的按钮触发 `onClaim`，点松鼠触发 `onPetTap`。沿用上面的 Material 和 Flutter 3D Widget 导入。

```dart
Widget campaignBanner(VoidCallback onClaim, VoidCallback onPetTap) {
  return SizedBox.square(
    dimension: 300,
    child: Stack(
      children: [
        Positioned(
          left: 8, bottom: 8,
          child: FilledButton(onPressed: onClaim, child: const Text('领取奖励')),
        ),
        Positioned.fill(
          child: SpatialModel.asset(
            'assets/squirrel.glb',
            scene: const SpatialScene(yaw: -12, zoom: .78),
            hitMode: SpatialHitMode.mesh, // 默认值，可省略
            onTap: (_) => onPetTap(),
          ),
        ),
      ],
    ),
  );
}
```

**用于特殊布局时，注意三个细节。**

- 角色跨卡片或悬浮在列表上时，把两层放进同一个足够大的 `Stack`。在模型旁边可从空白处起手滑动列表。避免额外叠一层拦截触摸的全屏手势控件。
- 地面阴影、隐藏面和完全透明的面不拦截触摸。半透明面仍可命中。判定按网格几何进行，暂不读取贴图逐像素的透明度。
- 如果动画、旋转或缩放可能挡住关键按钮，给按钮预留空间或把按钮放到最上层。纯装饰模型可直接用 `SpatialHitMode.none`。只关掉 `gesturesEnabled` 仍会保留模型点按。

<a id="gesture"></a>
### 拖动旋转与双指缩放 · Orbit and Pinch Zoom

![从同一角度向右拖动，左边保持原角度，右边转到侧面](squirrel/drag.png)

两次操作都从 `yaw: -12` 开始，向右拖动同样的距离。`gesturesEnabled: false` 停用旋转和缩放，仍保留点按。要把所有触摸交给底层，请用 `hitMode: SpatialHitMode.none`。底层 `SpatialView` 通过省略或提供 `onChanged` 实现图中的对照。

<a id="material"></a>
## 着色与材质

**无光照着色 · Unlit**　首页左图设置 `lightingEnabled: false`，直接显示材质原色。中图开启实时光照，按三角面计算明暗（Flat Shading）。想做贴纸时，同时设置 `shadowEnabled: false`。

**材质覆盖 · Material Override**　首页右图把 `Shell` 换成紫色。模型按材质名匹配，头套和鞋子会一起变色。名称区分大小写。

![紫色甲壳，依次为不透明、半透明和隐藏](squirrel/material.png)

| 从左到右 | 传给 `scene` 的表达式 |
| --- | --- |
| 不透明 · Opaque | `base.copyWith(colors: {'Shell': 0xff9952cd})` |
| 半透明 · Alpha Blending | `base.copyWith(colors: {'Shell': 0x609952cd})` |
| 隐藏 · Visibility | `base.copyWith(hidden: {'Shell'})` |

颜色用 `0xAARRGGBB`。`0x60` 表示约 38% 不透明度。隐藏或 Alpha 为零的面不参与拾取和网格投影；半透明面仍可点中，并按实心投影。外壳里面还有其他网格，隐藏外壳后仍可能点到里面的部件。

<a id="shadows"></a>
## 地面阴影

![相同姿势下关闭阴影、椭圆阴影和随尾巴轮廓变化的地面投影](squirrel/shadow.png)

| 想要的效果 | 组件参数 | 取舍 |
| --- | --- | --- |
| 无阴影 · Off | `shadowEnabled: false` | 跳过阴影计算与绘制 |
| 椭圆阴影 · Blob Shadow | `shadowEnabled: true, shadowMode: SpatialShadowMode.blob` | 默认，绘制模糊椭圆 |
| 平面投影阴影 · Planar Projected Shadow | `shadowEnabled: true, shadowMode: SpatialShadowMode.projected` | 将当前姿势的几何轮廓投到地面，增加计算与合成成本 |

![左侧光和右侧光投下方向相反的尾巴阴影](squirrel/sun.png)

对照时只改 `azimuth` 的正负号。`shadow` 控制阴影不透明度，`shadowEnabled` 是组件总开关。

```dart
SpatialModel.asset(
  'assets/squirrel.glb',
  shadowEnabled: true,
  shadowMode: SpatialShadowMode.projected,
  scene: base.copyWith(
    pitch: 18, zoom: .735,
    lights: base.lights.copyWith(
      azimuth: -35, elevation: 62, ambient: .49, fill: .29, shadow: .32,
    ),
  ),
)
```

正交镜头在 `pitch: 0` 时正对地面侧边，影子会缩成线。先给镜头一个向下的俯角，再缩小模型，为侧光的长影子留白。地面取初始姿态最低点，所有灯型都用主光方向近似平行投影，暂不计算自阴影。

<a id="light"></a>
## 灯型与方向

下面的照明参数都写在 `SpatialLights`，需要 `lightingEnabled: true`。例如要在松鼠脸上打一个边缘柔和的光斑，按下面的方式传入 `scene`。

```dart
final spotlight = base.copyWith(
  lights: base.lights.copyWith(
    shape: LightShape.spot,
    azimuth: -8, elevation: 12, cone: 42, softness: .8,
    ambient: .1, fill: .08,
  ),
);
```

### 光源类型 · Light Type

![同方向、同功率，分别使用平行光、点光、聚光和面光](squirrel/shape.png)

| 光源 | `shape` | 观察位置 |
| --- | --- | --- |
| 平行光 · Directional Light | `LightShape.sun` | 各部位受光方向一致 |
| 点光 · Point Light | `LightShape.point` | 靠近光源的尾巴更亮 |
| 聚光 · Spot Light | `LightShape.spot` | 只有光锥内获得主光照明 |
| 面光 · Area Light | `LightShape.area` | 方形光源以四点采样近似，明暗过渡改变 |

![左两图对比点光距离，右两图对比面光宽度](squirrel/local.png)

点光与聚光的 `distance` 表示光源距原点的距离（Light Distance），数值越大通常越暗。面光还可以用 `width` 控制发光面宽度（Emitter Width）。两者使用场景单位。`sun` 不读取这两个参数。

### 光束角与柔边 · Cone Angle and Falloff

![聚光从窄光束到宽光束硬边，再到宽光束柔边](squirrel/spot.png)

第一张和第二张将 `cone` 从 24° 扩到 42°，同时把 `softness` 从 .4 改为 0。要单独观察柔边，看第二、三张，光束角都为 42°，只有 `softness` 从 0 变成 .8。它作用于聚光边缘，地面阴影不会随之变软。

### 主光强度与仰角 · Key Light Intensity and Elevation

![主光强度 0、0.7 和 1.4](squirrel/power.png)

`power` 只调主光。设为 0 后环境光、补光和轮廓光仍然有效。要直接显示材质原色，使用 `lightingEnabled: false`。

![光源仰角从低处向上移动，脸部由亮转暗](squirrel/elevation.png)

`elevation` 控制光源高低，`azimuth` 控制左右方位（Azimuth）。灯光角度相对相机。若想看到松鼠下巴的底面，应改镜头的 `pitch`，见[镜头与构图](#camera)。

<a id="color"></a>
## 光色与曝光

![同一场景使用白色、粉色、蓝色主光](squirrel/color.png)

**主光颜色 · Light Tint**　传 `tint: const Color(0xffff6a9b)` 让受光处偏粉。只想改变衣服的颜色时，使用[材质覆盖](#material)。

![从 2600 K 暖色到 10500 K 冷色](squirrel/tint.png)

**色温 · Color Temperature**　`temperature` 以开尔文（K）为单位，6500 为中性值。组件以暖冷插值模拟色温。

![曝光依次为负一、零和正一 EV](squirrel/exposure.png)

**曝光补偿 · Exposure Compensation**　`exposure` 每增加 1 EV，着色结果的 RGB 数值在截断前乘 2。注意右图的浅色毛发，高亮区域过曝后会失去细节。

<a id="surface"></a>
## 补光与表面

![主光、添加环境光、再增加补光](squirrel/fill.png)

**三种照明贡献**　左图把 `ambient`、`fill`、`rim` 全部设为 0，仅保留主光（Key Light）。中图加 `ambient: .32`，环境光（Ambient Light）整体提亮暗部。右图再加 `fill: .65`，补光（Fill Light）让背光侧脸颊更清楚。

![轮廓光关闭、冰蓝轮廓光、暖橙轮廓光](squirrel/rim.png)

**轮廓光 · Rim Lighting**　`rim` 控制边缘亮度。中图和右图都是 `rim: 1.4`，右图将 `rimTint` 改为 `const Color(0xffff8339)`。可用于区分角色和深色页面背景。

![关闭高光、低粗糙度集中高光、高粗糙度宽高光](squirrel/specular.png)

**镜面高光 · Specular Highlight**　`shine: 0` 关闭高光。中图和右图都用 `shine: .72`，把粗糙度（Roughness）`roughness` 从 .1 提到 1，高光由小变大。这是风格化逐面着色，不能直接映射为 Blender 的完整 PBR 材质。

**自发光 · Emission**　`emission` 仅影响已标记为自发光的材质。松鼠没有这类材质，所以没有附一组无变化的对比图。要观察该参数，可切换到 [Orbit](../tool/lab/assets/orbit.glb) 的眼睛或胸环。

<a id="camera"></a>
## 镜头与构图

![水平旋转，左侧、正面和右侧](squirrel/orbit.png)

**水平旋转 · Yaw**　`base.copyWith(yaw: 60)` 转到侧面。松鼠的卷尾会被身体部分遮住。

![负俯角、平视、正俯角](squirrel/pitch.png)

**俯仰 · Pitch**　`base.copyWith(pitch: 24)` 从上往下看，更容易看清头套。负值可看见鞋底。

![正交投影和两种透视视场角](squirrel/lens.png)

**正交投影 · Orthographic Projection**　`perspective: false` 是默认值。远近不改变物体在画面中的比例，适合贴纸。

**透视投影 · Perspective Projection**　`base.copyWith(perspective: true, zoom: .8, fov: 38)` 打开近大远小。三张图都用 `zoom: .8`。视场角（Field of View，FOV）从 38° 增至 55°，可见范围变广，松鼠变小。正交模式忽略 `fov`。

![固定组件尺寸下，模型缩小、原比例、放大后局部裁切](squirrel/zoom.png)

**缩放 · Zoom**　`size` 控制 Flutter 布局占用的逻辑像素，`zoom` 控制方框里的模型大小。右图 `zoom: 1.4` 演示超出边界的裁剪。新资产初始比例不合适时，可先使用 `SpatialModel.asset` 默认的 `normalize: true`，根据初始姿态居中适配。

<a id="animation"></a>
## 动画与定格

![松鼠在动作进度 25%、70%、85% 的姿态，70% 时眨眼](squirrel/pose.png)

**动画片段 · Animation Clip**　松鼠的 `Acorn` 是 GLB 中的两秒循环。`progress` 是 0 到 1 的归一化时间（Normalized Time），`paused` 决定是否停在指定位置。

```dart
final blink = base.copyWith(paused: true, progress: .70);
final play = base.copyWith(paused: false, progress: 0, speed: 1);
final slow = play.copyWith(speed: .5); // 四秒一轮
```

<details>
<summary>查看松鼠完整动作（循环动图）</summary>

![松鼠眨眼、摆尾并抱紧橡果](../models/Acorn.gif)

</details>

![相同进度下，静止、自转、悬浮与摇摆](squirrel/motion.png)

**内置运动 · Procedural Animation**　没有内嵌动作的 GLB 也能直接使用。图中取一轮的 25% 位置。自动播放时使用 `base.copyWith(animation: 'spin', paused: false)`。

| `animation` | 运动 | 观察点 |
| --- | --- | --- |
| `'none'` | 静止 · Static | 显示模型初始姿势 |
| `'spin'` | 自转 · Turntable | 环绕竖轴转一圈 |
| `'float'` | 悬浮 · Bobbing | 轻微上下移动，对比鞋底位置 |
| `'sway'` | 摇摆 · Sway | 水平往返转动 |
| `'clip:Acorn'` | 节点动画 · Node Animation | 耳朵、眼睛、尾巴等随片段运动 |

一次选择一种运动。`progress` 是指定起点，播放时不会自动回写。需要精确暂停当前帧时，可在 `SpatialView` 上使用 `GlobalKey<SpatialViewState>` 读取 `clock.value`，同时写入 `progress` 和 `paused: true`。

<a id="fps"></a>
## 动画采样与限帧 · Frame Rate Cap

![同一模型同时运行暂停、限制 30 帧和跟随刷新三种模式，下面是实测更新率](squirrel/rate.png)

图中三个实例共享一份网格。预热 0.5 秒后统计 3 秒内 `SpatialViewState.projectionCount` 的增量，除以实际秒数。数值反映模型重新投影的频率。屏幕刷新率、实际合成帧率和耗电量需要分别测量。采样边界和调度会引起小幅波动。

| 目标 | 设置 |
| --- | --- |
| 保留姿态，停止自动更新 | `scene: base.copyWith(paused: true)` |
| 降低自动更新频率，动作时长不变 | `scene: play, maxFps: 30` |
| 按屏幕节奏更新 | `scene: play, maxFps: null`（默认） |
| 动作本身慢一倍 | `scene: play.copyWith(speed: .5)` |

镜头调整和触摸可以触发额外更新。图中的 Debug 模拟器结果仅用于理解开关，真机数据见 [Profile 测量记录](verification.md)。

## 复现截图

[独立截图入口](../tool/lab/tool/capture_guide.dart) 使用 `SpatialView` 展示同一份归一化网格，从 `RepaintBoundary` 直接导出 PNG。除特别标注的对照项外，统一使用[开头的参数](#start)，关闭阴影并定格在 25%。点击和拖动由 Flutter 指针事件触发。对照图中的文字、标记和背景只由截图入口绘制。

在已生成 iOS Runner 的 `tool/lab/` 目录中执行 `flutter run -d <模拟器ID> -t tool/capture_guide.dart`。直到显示第一组对照图且输出目录出现本次生成的 `done` 文件，再在另一终端运行下面的命令。若修改过包名，请替换命令中的应用标识。

```sh
device="<模拟器ID>"
data=$(xcrun simctl get_app_container "$device" dev.flutterspatial.spatialExample data)
ls "$data/tmp/squirrel-guide/"
```

25 组对照图保存在文档目录中，循环动图来自模型目录。应用接入时无需复制这些截图或截图入口。
