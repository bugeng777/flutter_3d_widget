# 场景 JSON v1

每个场景描述一个模型实例。宿主提供模型，场景记录其稳定标识、镜头、动作、材质和灯光。AI 可以读取当前配置，只返回需要改变的字段。

## 使用示例

默认正交视图，下面的输入打开透视，略微转动机器人并把外壳改为橙色。

```json
{
  "version": 1,
  "id": "orbit",
  "yaw": -25,
  "pitch": 8,
  "zoom": 1,
  "perspective": true,
  "fov": 38,
  "animation": "sway",
  "speed": 1,
  "colors": {"shell": 4294936644},
  "hidden": [],
  "lights": {"shape": "sun", "azimuth": -35, "temperature": 4200}
}
```

`SpatialScene.fromJson` 对省略的字段使用默认值。`patch` 保留未提及的设置，返回新对象。以下修改仅提高轮廓光强度并恢复模型自带的外壳颜色。

```dart
import 'dart:convert';
import 'package:flutter_3d_widget/scene.dart';

String edit(String source) {
  final scene = SpatialScene.fromJson(jsonDecode(source));
  final next = scene.patch({
    'id': scene.id,
    'lights': {'rim': 1.2},
    'colors': {'shell': null},
  });
  return jsonEncode(next);
}
```

## 字段

| 字段 | 默认值 | 范围与语义 |
| --- | --- | --- |
| version | 1 | 仅接受整数 1 |
| id | orbit | 非空字符串。更新已有场景时必须与原标识相同 |
| yaw / pitch | 0 / 0 | 水平 −180 到 180 度，俯仰 −60 到 60 度 |
| zoom | 1 | 0.5 到 2 |
| perspective / fov | false / 38 | 布尔值控制透视，视场角 20 到 75 度 |
| animation / speed | none / 1 | none、spin、float、sway 或 clip:动作名，例如 clip:Wave。速度倍率 0.25 到 3 |
| paused / progress | false / 0 | 是否暂停和归一化定格位置，范围 0 到 1。播放时 progress 是指定的起点，不会随帧回写 |
| colors | {} | 按材质名逐项合并。值为无符号 32 位 ARGB 整数，单项 null 删除覆盖 |
| hidden | [] | 材质名数组，整组替换，空数组恢复全部可见 |
| lights | 默认灯组 | 按字段合并。可单独导入旧版纯灯光 JSON |

使用 Dart 时，`copyWith(colors: ..., hidden: ...)` 会复制并替换传入的集合。材质名称区分大小写。配置层不读取模型，宿主可进一步检查材质名称是否存在。未知字段、类型不匹配、越界数值或不一致的标识会抛出 `FormatException`，原场景不受影响。

## 灯光范围

| 字段 | 允许值 |
| --- | --- |
| shape | sun、point、spot、area |
| tint / rimTint | 无符号 32 位 ARGB 整数 |
| power / azimuth / elevation | 0 到 3 / −180 到 180 度 / −90 到 90 度 |
| distance / cone / width | 1 到 10 / 5 到 130 度 / 0.1 到 10 |
| temperature / exposure | 2000 到 11000 K / −3 到 3 EV |
| softness / ambient / roughness / shadow | 0 到 1 |
| fill / shine | 0 到 1.5 |
| rim / emission | 0 到 2 |

运行 `flutter test test/scene_test.dart` 可验证序列化、旧灯光兼容、局部合并、集合不可变性和错误处理。
