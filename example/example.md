# Pocket Worlds · 3D overlays with touch pass-through

Drag a miniature to rotate it. Start a scroll or tap a row in the gaps around the model, inside the same rectangular viewport. The list behind it still works.

[Beacon Bay](https://3d.tinyimage.space/?model=harbor) · [Pinwheel Run](https://3d.tinyimage.space/?model=marbles) · [Snowline](https://3d.tinyimage.space/?model=alpine)

![Three interactive miniatures with rain, fireflies and snow](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/docs/weather.png)

## Run the example

[Single-file Flutter app](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/example.dart) · [GLB assets](https://github.com/bugeng777/flutter_3d_widget/tree/main/example/assets) · [Weather overlay source](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/weather.dart)

```sh
git clone https://github.com/bugeng777/flutter_3d_widget.git
cd flutter_3d_widget/example
flutter create --no-pub --platforms=ios,android --org dev.flutterspatial --project-name spatial_example .
flutter pub get
flutter run -t lib/example.dart
```

For rain, snow and fireflies, select **天气示例** in the web playground or run the full demo with `flutter run --dart-define=START_ROUTE=/miniatures --dart-define=WEATHER=true`. The forecast is simulated.

## Use one scene in your project

Run `flutter pub add flutter_3d_widget`, download [harbor.glb](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/example/assets/harbor.glb) and add it to your existing Flutter assets.

```yaml
flutter:
  assets:
    - assets/harbor.glb
```

```dart
import 'package:flutter/material.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

Widget withHarbor(Widget page) => Stack(
  children: [
    page,
    Center(
      child: SpatialModel.asset(
        'assets/harbor.glb',
        size: 340,
        hitMode: SpatialHitMode.mesh,
        shadowEnabled: false,
        maxFps: 30,
        scene: const SpatialScene(
          id: 'harbor',
          animation: 'clip:Tide',
          pitch: 23,
          yaw: -12,
          zoom: .9,
        ),
      ),
    ),
  ],
);
```

For the other scenes, use [marbles.glb](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/example/assets/marbles.glb) with `clip:Pinwheel` or [alpine.glb](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/example/assets/alpine.glb) with `clip:Summit`. The models are separate downloads so the package stays small.
