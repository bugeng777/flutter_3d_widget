# Fuji itinerary · 富士山下

The example opens on a trip to Kawaguchiko at dusk. Tap the convenience
store to check off the stop behind it. Swipe up from the same spot to reveal
the row. The count changes immediately, even if the building hides the row.

[**Watch the 19-second demo**](https://3d.tinyimage.space/fuji/intro.mp4) | [Flutter source](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/fuji.dart)

[![Tap through the 3D shop, scroll the Flutter itinerary, then drag outside the list to pan the street.](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/docs/fuji.webp)](https://3d.tinyimage.space/fuji/intro.mp4)

The Flutter `ListView` sits between a mountain and a storefront in a `Stack`.
Both GLBs use `SpatialHitMode.none` so even opaque triangles let touches
through. The reflection shares the store mesh. Decorative effects ignore
pointers. The itinerary panel stops touches before they reach the scenery.
Tapping a row or scrolling the list leaves the camera still.

Drag horizontally on the sky to pan the scene. The shop
and its reflection travel together, the town moves less, and the distant
peak stays facing the same way. It moves less than two pixels for every
100 pixels the shop travels.

Use the top-right button for the scenery view. Pinch or double-tap to
zoom. Switch back to keep your place. Check-ins last for the session.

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

This is the configuration used in the recording. Put the sky and distant
terrain behind this widget. Pass the shop and itinerary as `scene` and
toggle the boolean `snowing` with the snowflake button.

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

Three layers fall behind the child and two in front. Both painters ignore
pointers. Setting `enabled: false` stops the weather clock and releases the
flake and mist images without unmounting the child.

## Rebuild and test

Rebuild the two meshes with `python3 tool/fuji.py` from the repository root.
Run `flutter test test/fuji_test.dart test/snow_pavement_test.dart` inside
`example` to check gesture routing and snow coverage.
Open the grid button at the top left for Daylight Relay.

# Daylight Relay · 白昼中继

The last airborne greenhouse has vanished just before polar night. You're on radio watch.
Find its distress call at Echo Well, turn the last sunlight into a beacon at Prism Array,
and bring the seed vault home to Sky Dock.

<img src="https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/docs/relay.png" width="320" alt="Echo Well on the iPhone simulator">

## Try the three rendering stages

Open any tab before tuning the radio. You can keep rotating the scene with the
controls open. Each station remembers its settings until the app exits.

| Station | What to try |
| --- | --- |
| 01 Echo Well | Rotate the static white model to study the silhouette. One white override per material and zero emission keep the original GLB intact. |
| 02 Prism Array | Open **光影参数** to toggle lighting, rim light and projected shadows. Sweep the key light around the tower, then adjust its strength and the ambient level. |
| 03 Sky Dock | Open **风雪参数** to change snow density, gusts, crosswind, fog and playback speed. Pause **港口动画** while the storm continues. |

Tap **走近廊桥** for a closer view of the two workers passing on the arch
bridge and the lookout patrolling the covered walkway. Tap **港口全景**
to see the wind turbine, cable car and airship. The six-second `Signal`
clip drives the whole port. Rebuild the GLB from the repository root with
`blender -b --factory-startup --python-exit-code 1 -P tool/mooring.py`.

### Performance presets

Tap the upper-left panel to change modes across all three tabs. The example
starts in ultra. For a moving reference, watch the airship at Sky Dock.

| Mode | Automatic model animation | Weather |
| --- | --- | --- |
| Power saving (`powerSaving`) | Up to 30 FPS | Up to 15 FPS |
| Balanced (`balanced`) | Up to 60 FPS | Up to 30 FPS |
| Ultra (`ultra`) | Every Flutter tick | Every Flutter tick |

The panel reports display refresh rate (Hz), completed Flutter raster frames
per second and main model projections per second. A still model can show zero
while the weather keeps moving. Camera gestures can trigger extra projections.
In all three presets, the Android example requests the highest refresh rate
in the display's supported modes for its window and, on Android 11 and later,
the Flutter rendering surface. Open the menu to compare the request with the
actual rate chosen by Android. The presets only change model and weather
sampling. The package itself never changes the host window's refresh rate.

Pass the same `performanceMode` to the model and weather
as shown below. The preset overrides `maxFps` on each widget. Omit it to keep
your existing limits.

### Wind and fog around a model

The [controls](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/stages.dart)
drive [SpatialBlizzard](https://github.com/bugeng777/flutter_3d_widget/blob/main/lib/src/blizzard.dart)
in this checkout. The widget paints distant mist and fine snow behind the GLB,
then adds blowing snow in front. The weather layers ignore pointer events.
The model and its surrounding Flutter controls stay interactive.

```dart
SizedBox.square(
  dimension: 320,
  child: SpatialBlizzard(
    snowfall: .85,
    wind: .8,
    fog: .8,
    gusts: true,
    performanceMode: SpatialPerformanceMode.balanced,
    child: SpatialModel.asset(
      'assets/mooring.glb',
      scene: const SpatialScene(animation: 'clip:Signal', pitch: 18),
      keepInFrame: true,
      performanceMode: SpatialPerformanceMode.balanced,
    ),
  ),
)
```

Use negative wind for leftward gusts, or set wind to zero for falling snow.
Set `fog` and `snowfall` independently from 0 to 1. Set `enabled: false` to
stop the weather clock and release the cached fog texture.

<img src="https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/docs/blizzard.png" width="320" alt="Snow and fog controls at Sky Dock in the iOS simulator">

## Play the story

1. Drag the antenna or the mountains to orbit the station. Watch the peaks move across the sun at different speeds. Pinch the model to zoom or tap a part to identify it.
2. Tap the radio icon to the left of the antenna. It sits **under** a transparent
   Flutter 3D widget. The tap reaches the button wherever the mesh leaves a gap.
3. Slide to the frequency shown at each station and tap **记录电文** to log the message.
   **航行日志** shows your collected messages. After docking, **重新值班** starts a new shift.

## The calendar behind the mountains

Tap the date to replay the turn from yesterday to today, or drag vertically
on the digits and release. The calendar tracks the device's local day and
checks again when the app resumes. Only the turning sheet animates.

[RelayCalendar](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/calendar.dart)
shares one GLB across two `SpatialView` instances during a turn. The paper
and ink bend together through 16 linked nodes. `SpatialScene.hidden` selects
the four digits and `progress` drives the `Turn` clip. Rebuild the asset with
`python3 tool/relay_calendar.py` from the repository root.

## Run locally

```sh
git clone https://github.com/bugeng777/flutter_3d_widget.git
cd flutter_3d_widget/example
flutter create --no-pub --platforms=ios,android --org dev.flutterspatial --project-name spatial_example .
flutter pub get
flutter run
```

## Add the antenna to your app

Run `flutter pub add flutter_3d_widget`. Save [echo.glb](https://raw.githubusercontent.com/bugeng777/flutter_3d_widget/main/example/assets/echo.glb)
as `assets/echo.glb` and declare it under `flutter.assets` in your pubspec.

```dart
import 'package:flutter/material.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

Widget receiver(VoidCallback onRadio) => Stack(
  children: [
    Positioned(
      left: 16, top: 36,
      child: IconButton(onPressed: onRadio, icon: const Icon(Icons.sensors)),
    ),
    SpatialModel.asset(
      'assets/echo.glb',
      size: 320,
      scene: const SpatialScene(
        yaw: -10, pitch: 18, zoom: .9, animation: 'clip:Signal',
      ),
      maxFps: 30,
      onTap: (hit) => debugPrint(hit?.node),
    ),
  ],
);
```

[Flutter scene and receiver](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/relay.dart) ·
[Mountain geometry and parallax](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/terrain.dart) ·
[Survey graphics](https://github.com/bugeng777/flutter_3d_widget/blob/main/example/lib/survey.dart) ·
[Station and calendar GLBs](https://github.com/bugeng777/flutter_3d_widget/tree/main/example/assets)

The Blender scripts in `tool/echo.py`, `tool/prism.py` and `tool/mooring.py`
rebuild the respective assets. From the repository root, for example,
`blender -b --factory-startup --python-exit-code 1 -P tool/echo.py` replaces the antenna GLB.
