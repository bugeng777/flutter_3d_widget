# 渲染实验项目

此目录保留开发调试、性能对照、截图脚本和 Web 预览需要的旧模型。它们不进入白昼中继的安装包。

在本目录运行 `flutter pub get` 和 `flutter test`。需要运行调试面板时，先执行以下命令生成平台工程。

```sh
flutter create --no-pub --platforms=ios,android --org dev.flutterspatial.lab --project-name spatial_example .
flutter pub get
flutter run
```
