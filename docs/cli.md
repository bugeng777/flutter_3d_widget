# 用本地工具调整 Orbit

调试入口只在示例的 Debug 构建中注册，复用 Flutter VM 服务。工具仅连接本机回环地址，不需要 API Key，也不会开新的 HTTP 端口。不要公开 VM 地址、转发端口或关闭认证。

在仓库根目录用两个终端操作。先按 [实验项目说明](../tool/lab/README.md) 生成平台工程。在终端一选择模拟器并启动，保留当前进程。Apple Silicon + Xcode 27.2 可以在启动前设置 README 中的 XCODE_XCCONFIG_FILE。

```sh
cd tool/lab
flutter devices
flutter run -d <模拟器ID> --vmservice-out-file="$PWD/.dart_tool/orbit-vm"
```

在终端二执行。场景文件可以纳入版本管理，临时 VM 地址不要提交。capture 会拒绝覆盖已有文件。

```sh
export SPATIAL_VM="$(cat tool/lab/.dart_tool/orbit-vm)"
dart tool/spatial.dart inspect
dart tool/spatial.dart patch '{"perspective":true,"yaw":-24,"colors":{"shell":4294936644}}'
dart tool/spatial.dart patch '{"animation":"clip:Wave","paused":true,"progress":0.5}'
dart tool/spatial.dart capture /tmp/orbit-wave.png
dart tool/spatial.dart metrics
dart tool/spatial.dart replace "$(cat tool/lab/assets/orbit.json)"
dart tool/spatial.dart pick 0.50 0.265
dart tool/spatial.dart pick 0.50 0.575
```

- inspect 提供完整配置、可用动作与时长、节点、材质和三角形数量。先读取它，再让 AI 生成需要的字段。
- patch 局部合并，replace 用完整配置替换，未给的字段取默认值。无效输入会失败，保留原场景。修改只在本次运行生效。需要保留的配置可在示例中复制后保存到 tool/lab/assets/orbit.json。
- capture 只输出透明模型层和接触阴影，按逻辑尺寸的两倍采样。要可重复地对比请指定 paused 和 progress。
- pick 使用模型正方形内的归一化坐标，左上角为原点。默认视图下以上两点依次对应面罩和胸口空洞。
- metrics 报告最近一次投影耗时、投影构建累计次数、动画状态、最近最多 120 帧的 Flutter 构建与光栅化时间 P95，以及当前投影 512 个坐标的同步拾取 P95，单位微秒。帧数据来自整个示例，窗口会包含切换操作。模拟器 Debug 数值仅供本地定位，不代表真机发布性能。
