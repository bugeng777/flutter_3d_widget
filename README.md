# Flutter 3D Widget

[Live demo](https://3d.tinyimage.space/) | [中文文档](https://github.com/bugeng777/flutter_3d_widget/blob/main/README.zh-CN.md) | [Example app](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/example.md)

**Put a 3D model over a Flutter list and keep the list interactive.**
By default, the model responds to touches on its surface. Taps and swipes
through the gaps reach the widgets below.

[**Watch the 19-second demo**](https://3d.tinyimage.space/fuji/intro.mp4) | [Flutter source](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/fuji.dart)

[![Tap through the 3D shop, scroll the Flutter itinerary, then drag outside the list to pan the street.](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/docs/fuji.webp)](https://3d.tinyimage.space/fuji/intro.mp4)

In the Mount Fuji example, even the solid storefront lets touches through
with `SpatialHitMode.none`. Tap the shop to check off a hidden stop, then
swipe up from the same spot to reveal it. The list blocks gestures from
reaching the scenery. Drag the sky to move the street.

## Draw in the snow at Mount Fuji

[**Watch the 20-second demo**](https://3d.tinyimage.space/fuji/snow.mp4?v=0.4.5) | [SnowPavement source](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/snow_pavement.dart)

[![A finger draws a heart in fresh snow. The mark moves with the street and fills in again.](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/docs/snow.webp?v=0.4.5)](https://3d.tinyimage.space/fuji/snow.mp4?v=0.4.5)

Tap the scenery button at the top right, then the snowflake. Draw on the
road below the shop to reveal the wet pavement. Drag the sky to pan the
street. Your mark stays on the road and fills with fresh snow in about
eight seconds.

The package supplies `SpatialBlizzard` for falling snow and mist. The
example adds [`SnowPavement`](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/snow_pavement.dart) for the interactive ground.
It handles touches only on the road while snow is on.

Wrap a bounded widget in `SpatialBlizzard`. Here, `snowing` is a boolean
and `scene` is the widget you want to keep interactive.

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

Use `fallSpeed` for vertical motion and `flakeSize` for diameter. Both
default to 1. The default style remains `SpatialSnowStyle.streaks`.
Set `snowfall: 0` for fog alone or `fog: 0` for snow alone.
The [rain painter](https://github.com/bugeng777/flutter_3d_widget/blob/main/tool/lab/lib/weather.dart) lives in the example project.

## Live playground

[![Interactive lighthouse with controls for lighting, camera and materials](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/docs/playground.png)](https://3d.tinyimage.space/)

Try the [lighthouse](https://3d.tinyimage.space/?model=harbor),
[marble machine](https://3d.tinyimage.space/?model=marbles) or
[cable car](https://3d.tinyimage.space/?model=alpine).
Open the weather demo and swipe beside the island to move the forecast
behind it. Tap an exposed row to select an hour.

## Quick start

```sh
flutter pub add flutter_3d_widget
```

Save the [sample squirrel](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/tool/lab/assets/squirrel.glb)
as `assets/pet.glb` and register it in your app's `pubspec.yaml`.

```yaml
flutter:
  assets:
    - assets/pet.glb
```

Place this widget in a bounded area such as a page body. Drag the squirrel
to rotate it, pinch to zoom, or tap a visible row through the overlay.

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

class PetList extends StatelessWidget {
  const PetList({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        ListView.builder(
          itemCount: 50,
          itemBuilder: (context, index) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => debugPrint('Row $index'),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Row $index'),
            ),
          ),
        ),
        SpatialModel.asset(
          'assets/pet.glb',
          size: 240,
          scene: const SpatialScene(animation: 'clip:Acorn'),
          maxFps: 30,
          onTap: (hit) => debugPrint(hit?.node),
        ),
      ],
    );
  }
}
```

The sample uses the squirrel's named animation. Omit `scene` for a static
model or use `animation: 'spin'` for a turntable.

## Choose how touches work

| SpatialHitMode | On a triangle | In an empty area |
| --- | --- | --- |
| `mesh` (default) | Model | Underlying widget |
| `bounds` | Model | Overlay receives a null hit |
| `none` | Underlying widget | Underlying widget |

![Touch targets for the three hit modes](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/docs/squirrel/hit.png)

Use `gesturesEnabled: false` to keep taps while disabling rotation and zoom.
For decorative overlays, use `hitMode: SpatialHitMode.none`.

## Keep a rotating model in frame

Set `keepInFrame: true` on `SpatialModel.asset`, `SpatialModel.memory` or
`SpatialView` to shrink the current projection only when it reaches the
outer 2% of the viewport. This includes node animations and perspective.
Picking and shadows follow the transform. The fit includes hidden parts
for stability and excludes shadow extents. Leave it off (default) to zoom
past the edges for close-ups.

## Rendering and assets

- Use flat-colored GLB triangle meshes with node animations. Textures and
  skeletal skinning are unsupported. Models are supplied by your app.
- Set `lightingEnabled: false` to display original material colors.
  Use `shadowMode: SpatialShadowMode.projected` for a ground silhouette
  or `shadowEnabled: false` to skip shadows.
- Limit automatic animation updates with `maxFps`. To share geometry across
  views, load a mesh once with `SpatialMesh.loadAsset` and pass it to
  multiple `SpatialView` widgets.

[Visual guide with 25 comparisons](https://github.com/bugeng777/flutter_3d_widget/blob/main/docs/squirrel.md) |
[Weather example](https://github.com/bugeng777/flutter_3d_widget/blob/main/tool/lab/lib/weather.dart)

![Rain, snow and fireflies over a scrollable forecast](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/docs/weather.png)

Wrap a model in [SpatialBlizzard](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/example.md#wind-and-fog-around-a-model)
for gusts, drifting fog and layered snow. Weather ignores taps and has its own
frame limit. Use `enabled: false` to stop it without interrupting the model.

### Tuning animation cost

Pass the same `performanceMode` to a `SpatialModel` or `SpatialView` and
its surrounding `SpatialBlizzard` to coordinate their updates.

| SpatialPerformanceMode | Model animation | Snow and fog |
| --- | --- | --- |
| `powerSaving` | Up to 30 FPS | Up to 15 FPS |
| `balanced` | Up to 60 FPS | Up to 30 FPS |
| `ultra` | Every Flutter tick | Every Flutter tick |

A preset takes precedence over `maxFps` and leaves display settings alone.
Omit it to set your own limits. For a decorative scene, try `maxFps: 30` on the model and `maxFps: 15`
on the surrounding `SpatialBlizzard`. This reduces how often the animation
and snow update. Camera gestures still update the model immediately.
To freeze the model while snow continues to fall, set `paused: true` on
its `SpatialScene`.

The [camera benchmark](https://github.com/bugeng777/flutter_3d_widget/blob/main/docs/render-performance.md#a2-transition)
compares CPU time while dragging and after the camera stops. It uses an
experimental lighting cache that is disabled in the widgets.

## Daylight Relay

In the example app, tap the grid at the top left of Mount Fuji to open Daylight Relay.

Guide a missing airborne greenhouse home before polar night. Tune three radio
stations, steer the last sunlight through a prism and dock the airship.
Tap the radio control through the gaps in the antenna. Jump to any tab to
explore the white model, adjust the tower lights and projected shadows, or
watch three workers cross two bridges as a cable car passes below. Tap
the magnifying glass to move closer. Snowfall and port animation can be
paused independently.

Tap the upper-left FPS panel to switch between power saving,
balanced and ultra (default). Try Sky Dock to compare the animated model with
Flutter's frame rate and the display's refresh rate. See the
[performance presets](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/example.md#performance-presets) for sampling limits.

<img src="https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/docs/relay.png" width="320" alt="Echo Well on the iPhone simulator"> <img src="https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/docs/blizzard.png" width="320" alt="Snow and fog controls at Sky Dock">

[Scene source](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/relay.dart)

```sh
git clone https://github.com/bugeng777/flutter_3d_widget.git
cd flutter_3d_widget/example
flutter create --no-pub --platforms=ios,android --org dev.flutterspatial --project-name spatial_example .
flutter pub get
flutter run
```

## Also by the author

The author of `flutter_3d_widget` also built [tinyimage.space](https://tinyimage.space/), a free tool that compresses images in your browser without uploading them. The interactive 3D demo is at [3d.tinyimage.space](https://3d.tinyimage.space/).
