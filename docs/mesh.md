# GLB 网格和节点动画

```dart
import 'package:flutter/services.dart';
import 'package:flutter_3d_widget/mesh.dart';

Future<SpatialMesh> loadModel(String path) async {
  final bytes = await rootBundle.load(path);
  return SpatialMesh(bytes, normalize: true);
}
```

使用 [Khronos glTF 2.0 规范](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html) 的网格与节点动画子集。建议提前把模型转成带纯色材质的三角网格，再从 Blender 导出 GLB。读取后请复用网格，避免在 build 中反复解析。模型坐标默认保留，开启 normalize 后，所有展开顶点的包围盒最长边缩放到 5，中心移至 (0, 0.4, 0)。

- 读取内嵌 BIN 中的 float32 POSITION、可选的无符号 8/16/32 位三角索引、字节偏移与交错顶点。选择默认场景，未指定默认场景时取第一个，无场景列表时从根节点遍历。
- 支持多节点、多网格、多图元。按父子层级合成矩阵或 TRS，负行列式时翻转绕序。同一网格的各实例会展开为独立顶点。
- triangles 的六个字段依次为三个顶点序号、基色、材质名和节点名。可在 Blender 里为每个部件及材质指定唯一名称。空名称使用类型和索引，重名用索引后缀区分，重新排序可能导致自动命名变化。
- 读取 baseColorFactor 的 RGB，沿用 Orbit 的 1/2.2 幂转换。无材质时用不透明白色。材质名 glow 或非零 emissiveFactor 会启用示例自发光标记。
- 不还原纹理、材质透明度、顶点色、PBR 细节、双面标志、骨骼及形态键。仅适合预检查过的本地素材。外部几何缓冲区、稀疏属性、压缩数据和非三角图元不在支持范围内。
- 解析器检查二进制范围、索引、节点重复访问、非有限坐标等。展开预算为 200 万顶点、100 万三角形，仅作为保护上限，远超移动端实时绘制建议规模。格式不支持或主要结构错误时抛出 FormatException，不能代替完整的 glTF 验证器。

## 节点动作

```dart
final seconds = mesh.clips['Wave']!;
final positions = mesh.pose('Wave', seconds * .25);
```

`clips` 将动作名映射到最末关键帧时间（秒）。时间原点为零，首帧之前和末帧之后分别保持首尾姿态。采样不会改变 `mesh.points`，直接复用三角形索引。归一化沿用静止姿态的包围盒，避免动作期间自动缩放。未加载动作时不会保留第二套局部顶点。

支持节点的平移、旋转和缩放轨道，逐级应用父节点变换。STEP 保持上个关键帧，LINEAR 对平移和缩放做线性插值，对四元数做最短弧球面插值，接近重合时用归一化线性插值。动画数据只在导入时解码，采样时通过二分查找定位关键帧。

仅支持浮点访问器。权重轨道、CUBICSPLINE 插值和对矩阵节点直接做 TRS 动画会在加载时抛出 FormatException。请将曲线烘焙为 LINEAR 节点关键帧再导出。三角形绕序取自静止姿态，请避免动画期间改变缩放符号。未知动作名或非有限时间抛出 ArgumentError。

在包根目录运行 `flutter test test/mesh_test.dart` 可复验内置模型、不同索引位宽、TRS、矩阵、归一化及错误输入。
