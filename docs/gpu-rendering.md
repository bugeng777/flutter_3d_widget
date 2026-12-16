# GPU 渲染路径与优化实验

2026-12-16 · flutter_3d_widget 0.3.0 工作区 · Flutter 3.41.9 · 引擎 42d3d75a56

## 结论与证据

当前示例已经通过 Flutter 使用 GPU。模型在 Dart 里完成 3D 运算，交给引擎的是排好序的二维三角形以及颜色。GPU 负责这些图元的光栅化、着色和混合，Flutter 还会合成底层页面。自定义 .frag 不是开启硬件加速的前提。上一份 [CPU 测量](render-performance.md) 只计到绘制指令录制结束。

| 范围 | 证据 | 结论边界 |
|---|---|---|
| 运行中的 iOS 示例 | iPhone 17 Pro Max 模拟器、iOS 27.0，在 Mac 上对示例进程按 1 ms 间隔采样 5 秒，命中下列调用 | 确认该进程走 Impeller 和 Metal。采样的是 CPU 调用栈，只能识别后端，不能得出 GPU 利用率或真机帧率 |
| iOS 真机 | [Flutter 官方后端说明](https://docs.flutter.dev/perf/impeller) 和 [iOS 引擎选择逻辑](https://github.com/flutter/flutter/blob/42d3d75a56efe1a2e9902f52dc8006099c45d937/engine/src/flutter/shell/platform/darwin/ios/rendering_api_selection.mm#L20-L56) | 该版本真机走 Metal，模拟器存在软件回退。本轮没有真机 GPU 抓帧 |
| Android | 本地生成的示例 Activity 设置 hardwareAccelerated=true，未显式关闭 Impeller。[Android 引擎选择逻辑](https://github.com/flutter/flutter/blob/42d3d75a56efe1a2e9902f52dc8006099c45d937/engine/src/flutter/shell/platform/android/flutter_main.cc#L270-L302) | 默认 API 29+ 优先 Impeller，具体受设备、Vulkan 支持和引擎配置影响，可能回退 OpenGL ES。清单不能证明具体图形 API。本轮未在 Android 上运行示例 |

运行时采样中观察到的符号，按职责分组，不代表同一条完整调用栈。

```text
impeller::CanvasDlDispatcher::drawVertices
impeller::DlVerticesGeometry::GetPositionUVColorBuffer
impeller::VerticesSimpleBlendContents::Render
flutter::GPUSurfaceMetalImpeller::AcquireFrameFromCAMetalLayer
-[_MTLCommandBuffer didCompleteWithStartTime:endTime:error:]
```

## 一帧在哪里花时间

1. **Dart / UI**。[Projection 与 SpatialPainter](../lib/src/projection.dart) 执行动画姿态采样、相机变换、剔除、排序、光照和缓冲填充。主体用一次 drawVertices 调用提交。命中测试沿用当前屏幕坐标和遮挡顺序，透明处继续传给 Flutter。一次 Canvas 调用不保证底层仅一条 GPU 指令。
2. **引擎 / CPU**。[Canvas 录制入口](https://github.com/flutter/flutter/blob/42d3d75a56efe1a2e9902f52dc8006099c45d937/engine/src/flutter/lib/ui/painting/canvas.cc#L559-L575) 写入 DisplayList。[Impeller 顶点整理](https://github.com/flutter/flutter/blob/42d3d75a56efe1a2e9902f52dc8006099c45d937/engine/src/flutter/impeller/display_list/dl_vertices_geometry.cc#L147-L198) 还会遍历顶点，处理 UV、颜色预乘并填充临时缓冲。减少重复顶点可能同时节省 Dart 和引擎开销。
3. **图形管线**。[顶点绘制实现](https://github.com/flutter/flutter/blob/42d3d75a56efe1a2e9902f52dc8006099c45d937/engine/src/flutter/impeller/entity/contents/vertices_contents.cc#L99-L179) 绑定缓冲和管线并调用 Draw。当前没有提交模型空间 Z 值供 GPU 处理 3D 遮挡，给 Paint 添加 shader 无法替代 Dart 排序。
4. **额外开销**。开启 projected 阴影后，额外提交所有投影面并使用 saveLayer 和模糊，包含摄像机背面的投影面。天气页和微缩景观页当前关闭模型阴影，优化这一步不会加速它们。见 [Flutter 离屏层成本](https://docs.flutter.dev/perf/best-practices#use-savelayer-thoughtfully)。
5. **Shader 取舍**。[当前引擎的 DrawVertices 分支](https://github.com/flutter/flutter/blob/42d3d75a56efe1a2e9902f52dc8006099c45d937/engine/src/flutter/impeller/display_list/canvas.cc#L1203-L1316) 对有顶点色且没有颜色源的绘制有直接路径。额外引入非图像颜色源可能先 RenderToSnapshot。先验证实际渲染通道，避免为了“开启 GPU”反而多一次离屏绘制。

## 索引阴影实验

运行 [几何数据实验](../tool/geometry_budget.dart)。

```sh
flutter test --no-pub -r expanded tool/geometry_budget.dart
```

归一化 GLB，边长 390，俯角 22°，第一条动画取 48 个时刻，偏航角随时间变化。主体每个可见三角形含 6 个 float32 坐标和 3 个 32 位颜色，共 36 B。投影阴影取首帧，现状每面 24 B，实验按共享顶点存 8 B 坐标，每面再用 6 B 索引。以下是 Dart 提供给 [Vertices.raw](https://api.flutter.dev/flutter/dart-ui/Vertices/Vertices.raw.html) 的逻辑数据量，未计临时对象、引擎重排、像素填充和模糊。不能换算成 GPU 带宽或帧率。

| 模型 | 主体 P50（B） | 投影阴影（B） | 索引阴影（B） | 阴影批次 |
|---|---:|---:|---:|---:|
| 灯塔港 | 144468 | 170568 | 84970 | 1 |
| 雪山 | 201240 | 249600 | 116024 | 1 |
| 弹珠工坊 | 140256 | 177456 | 91820 | 1 |
| 松鼠 | 314748 | 413088 | 177880 | 1 |
| 轻量鹈鹕 | 344592 | 459072 | 194112 | 1 |
| 高模鹈鹕 | 3194136 | 4268640 | 1781840 | 2 |

六个首帧的 390 × 390 硬阴影遮罩均逐像素一致。高模按 Uint16 索引范围拆成两批，共减少约 58.3% 的阴影输入字节。实验先将旧遮罩重新打包以验证等价性，存在额外 CPU 成本，未合入默认渲染器。测试环境与真机 Metal 和 Vulkan 的细节可能不同。主体的相邻三角面可能有不同光照颜色，不能直接按位置合并主体顶点。

## 后续实验顺序

1. **真机归因**。在 iOS、Android 使用相同模型和镜头，profile 模式记录实际后端。预热后每组运行三次 30 秒。分开观察 [DevTools UI / raster](https://docs.flutter.dev/tools/devtools/performance) 的 P50、P95、超预算比例和设备热状态。[rasterDuration](https://api.flutter.dev/flutter/dart-ui/FrameTiming/rasterDuration.html) 反映栅格线程耗时。另用 Xcode Metal 抓帧或 Android 支持的 GPU 工具核对通道、GPU 时间和过度绘制。
2. **默认场景**。对比高低模、不同显示尺寸、动画采样上限和粒子开关。若 UI 线程主导，优先 LOD、静态节点复用和几何计算。若 GPU 成本随像素面积显著增长，优先检查重叠图元和离屏层。几何改变时同步命中网格。
3. **开启投影的场景**。依次比较关闭、椭圆、现有投影、缓存索引投影。按网格与可见性缓存批次，隐藏材质或透明度跨零时失效。动画每帧只更新坐标，所有批次共享同一模糊层。再单独测试收紧图层边界，预留模糊半径。验证多角度、透视、动效、透明覆盖和点击穿透。
4. **采用条件**。建议以两端目标场景较慢线程 P95 改善至少 10%、无新增异常掉帧或视觉和命中回归为门槛。若目标是 GPU 节能，另需硬件测量佐证。若主要瓶颈持续在顶点处理和排序，再验证带深度缓冲的独立 3D 后端，并保留 Canvas 路径。
