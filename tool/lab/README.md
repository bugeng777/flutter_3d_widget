# 渲染实验项目

此目录保留开发调试、性能对照、截图脚本和 Web 预览需要的旧模型。它们不进入白昼中继的安装包。

在本目录运行 `flutter pub get` 和 `flutter test`。需要运行调试面板时，先执行以下命令生成平台工程。

```sh
flutter create --no-pub --platforms=ios,android --org dev.flutterspatial.lab --project-name spatial_example .
flutter pub get
flutter run
```

## A1 固定镜头播放采集

在单独的源码副本里按上面的命令生成平台工程。使用已解锁的真机和独立的实验应用，iOS 需配置可用的开发签名。复测 0.3.0 时，将本目录下的 `integration_test/frame_window.dart`、`integration_test/playback_test.dart` 和 `test_driver/playback.dart` 按相对路径复制到 8d0fcb2 的 `example/` 目录，在该目录生成工程并执行同一命令。

Xcode 27.2 拒绝 Flutter 3.41.9 模板的 iOS 13 部署目标时，可在下方 iOS 命令前加 `XCODE_XCCONFIG_FILE="$PWD/../ios-simulator.xcconfig"`。该文件只指定 iOS 15 和 arm64。旧版副本需使用本版 [配置文件](../ios-simulator.xcconfig) 的绝对路径。

将 `DEVICE` 设为目标设备 ID，`REV` 设为所测渲染库的 Git 提交短哈希。每次启动采一轮，在同一台手机上交替测试两个版本，各跑三轮。保持亮度、屏幕刷新率、后端及模型一致，不触摸、不切到后台。先跑高模，再将 `A1_MODEL` 改为 `alpine` 或 `marbles` 测固定镜头的缓存候选场景。

```sh
flutter drive --profile -d "${DEVICE:?}" \
  --driver=test_driver/playback.dart \
  --target=integration_test/playback_test.dart \
  --dart-define="A1_REV=${REV:?}" \
  --dart-define=A1_MODEL=pelican_high
```

视图为 320 × 320 逻辑像素，正交镜头，俯角 22°，偏航 0°，光照开启，阴影关闭，动画不限帧。以 [Flutter 帧时序](https://api.flutter.dev/flutter/scheduler/SchedulerBinding/addTimingsCallback.html) 中的 vsync 时间戳分组，预热 5 秒，采集随后 30 秒。进入后台或回调时发现刷新率偏移超过 0.1 Hz 会使测试失败。记录系统和设备、实际显示模式、后端与热状态，排除不匹配的轮次。

[采集驱动](https://api.flutter.dev/flutter/package-integration_test_integration_test_driver/integrationDriver.html)在主机的 `build/a1/playback-*.json` 逐轮保存结果。清理构建目录前先保存原始记录。

- `vsyncUiRasterUs` 每项依次为相对采样起点的 vsync 时间、UI 构建和光栅化耗时，单位为微秒。`uiP50P95Us` 与 `rasterP50P95Us` 使用最近秩法。分别取三轮 P95 的中位数。
- `overBudgetFraction` 为 UI 或光栅化耗时超过单帧预算的帧数占比，两者同时超时只计一次。预算取 Flutter 报告的显示刷新率倒数。实际丢失的显示帧还需系统侧数据确认。
- `elapsedMsRssBytes` 约每秒记录一次启动采集后的毫秒数和进程驻留内存字节数，含预热与收尾。长时内存、静止、拖动和列表滚动另测。

### 比较两版的三轮结果

同一台手机、同一个模型的六份 JSON 按版本分组，前三份为基线，后三份为候选。在 `tool/lab` 运行以下命令，用实际文件名替换示例路径。

```sh
dart tool/compare_playback.dart \
  build/a1/base-1.json build/a1/base-2.json build/a1/base-3.json \
  build/a1/new-1.json build/a1/new-2.json build/a1/new-3.json
```

工具从逐帧数据复算分位数和超预算帧比例，核对采集摘要。重复的帧序列、同组混入不同提交、平台或场景参数不一致，以及六轮刷新率极差超过 0.1 Hz 时会报错退出。采集文件没有设备标识、系统版本、图形后端、亮度和热状态，这些条件需对照实验记录另行确认。iOS 和 Android 分开比较。

每版先分别取三轮 UI 和光栅化 P95 的中位数，再取两者的较大值 `slowerP95Us`。`improvementPercent` 为该值相对基线的降幅，负数表示回退。`overBudgetFraction` 为三轮超预算帧比例的中位数。`sampledPeakRssBytes` 为各轮最高 RSS 采样值的中位数，含预热和收尾，可能遗漏采样间隔内的短时峰值。
