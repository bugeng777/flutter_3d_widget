# Flutter 3D Widget Playground

[在线体验](https://3d.tinyimage.space/)

这个 Flutter Web 示例使用 pub.dev 发布的 `flutter_3d_widget`。在自己的 Flutter 项目里执行 `flutter pub add flutter_3d_widget` 即可安装组件。

运行完整示例需要克隆本仓库。`assets` 软链接指向 `../tool/lab/assets`，打包三个微缩景观和三个普通精度角色，不含高模鹈鹕。`lib` 下的 `miniatures.dart` 和 `weather.dart` 通过软链接复用工具项目源码。

## 本地预览

在本目录执行以下命令。

```sh
flutter pub get
flutter run -d chrome
```

1. 默认打开灯塔港。切换到弹珠工坊或雪山缆车，拖动模型、滚轮或双指缩放。点击天气示例（窄屏为雷雨图标），在模型空白处操作底层列表。左上角菜单可以切换角色。
2. 在「交互」中切换「模型轮廓」和「整个方框」，分别点击底层按钮（景观左上角、角色左下角）。观察计数和接收方。按钮放在同一个 Stack 的 SpatialView 下方。
3. 点选模型部件，在「材质」中换色。暂停后拖动底部进度条可逐帧查看姿势。切换光影时保持相同姿势便于比较。
4. 点击「查看代码」复制当前模型配置。将对应 GLB 放入自己应用的 assets 目录并在 pubspec.yaml 中声明。代码生成的是独立的 SpatialModel.asset，示例页的背景、滚轮监听、控制面板和底层按钮由宿主实现。

顶部的 **模型 FPS** 每秒更新一次，统计实际完成的模型投影次数。暂停且不操作时会降到 0，拖动镜头会继续更新。「交互」里的 15 / 30 FPS 是动画采样上限。该读数不代表浏览器或屏幕的刷新率。

## 导出静态网页

```sh
flutter build web --release --no-web-resources-cdn
python3 -m http.server 8769 --bind 127.0.0.1 --directory build/web
```

打开 [本地网页](http://127.0.0.1:8769/)。发布时把整个 `build/web/` 放到静态服务器，保留目录结构和入口末尾的斜杠。更新本仓库的 GitHub Pages 时，请保留 `gh-pages` 分支根目录的 `CNAME` 文件（内容为 `3d.tinyimage.space`）和 `.nojekyll`。单独打开 index.html 无法加载所需的资源。浏览器复制功能建议在 HTTPS 或 localhost 使用。

网页使用 Flutter Web 的 CanvasKit，性能请以目标手机实测为准。界面使用 [Noto Sans SC](https://github.com/google/fonts/tree/main/ofl/notosanssc) 的字符子集，随附 [OFL 许可](fonts/OFL.txt)。新增中文文案时需补充相应字符。
