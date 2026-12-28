## 1.1.4

- Add [drag regression tests](https://github.com/bugeng777/flutter_3d_widget/blob/main/docs/verification.md#a3-drag) for a spinning model over a Flutter list. A drag stays with its initial target as the model moves under or away from the finger. The next tap follows the updated silhouette.
- No changes to the public API, runtime behavior or dependencies.

## 1.1.3

- Add [widget regression tests](https://github.com/bugeng777/flutter_3d_widget/blob/main/docs/verification.md#a3-moving) for taps at a fixed point as a rotating model covers and uncovers a Flutter control. With animation sampling capped, taps follow the last displayed pose.
- No changes to the public API, runtime behavior or dependencies.

## 1.1.2

- Add [regression tests](https://github.com/bugeng777/flutter_3d_widget/blob/main/docs/verification.md#a3-layers) for picking through overlapping materials while changing zoom, perspective, field of view and lighting. The tests cover first and repeated taps, transparent foregrounds and restoring the original view.
- No changes to the public API, runtime behavior or dependencies.

## 1.1.1

- Add [regression coverage](https://github.com/bugeng777/flutter_3d_widget/blob/main/docs/verification.md#a3-reversal) for camera reversals after a one-frame pause, switching animations and changing material visibility. Cached and uncached rendering matched in all 114 image comparisons and 32,832 hit tests.
- The experimental caches remain disabled. The public API and runtime behavior are unchanged.

## 1.1.0

- Add optional `SpatialPerformanceMode.powerSaving`, `.balanced` and `.ultra` presets to `SpatialModel`, `SpatialView` and `SpatialBlizzard`. A preset overrides `maxFps`. Omit it to keep existing limits.
- Switch presets from the Daylight Relay frame rate panel without restarting the animation. The example starts in ultra mode.

## 1.0.3

- Compare display refresh rate, completed Flutter frames and model projections in the Daylight Relay example.
- Request the highest supported refresh rate while the Android example is in the foreground. The library leaves the host window unchanged.
- Fix a calendar disposal error when leaving Daylight Relay before the model finishes loading.

## 1.0.2

- Explore Sky Dock up close in the example. Watch the crew cross the bridges, follow the cable car and pause the port independently of the snow.
- Document independent model and weather sampling limits and link the [camera motion benchmark](https://github.com/bugeng777/flutter_3d_widget/blob/main/docs/render-performance.md#a2-transition). The experimental lighting cache remains disabled.

## 1.0.1

- Move to the 1.x release line with the same public API, rendering behavior and dependencies as 0.4.5.
- To upgrade from 0.4.x, run `flutter pub add flutter_3d_widget:^1.0.1`. No Dart code changes are required for apps using 0.4.5.

## 0.4.5

- Draw in the snow outside the shop in the Mount Fuji example. Marks move with the road and fill in as new snow falls.
- Replace the [snow demo](https://3d.tinyimage.space/fuji/snow.mp4?v=0.4.5) and animated previews. Add tests for clearing, refilling and gesture routing.
- The interactive pavement lives in the example. The library API and dependencies are unchanged.

## 0.4.4

- Add `SpatialSnowStyle.softFlakes` to `SpatialBlizzard` with five depth layers. The default streaks remain unchanged.
- Adjust `fallSpeed` and `flakeSize` independently of the weather frame limit.
- Try the snowflake toggle in the Mount Fuji example or [watch the snowfall walkthrough](https://3d.tinyimage.space/fuji/snow.mp4). The list remains interactive while it snows.

## 0.4.3

- Add the [Mount Fuji walkthrough](https://3d.tinyimage.space/fuji/intro.mp4) and an animated preview of touch pass-through.
- Open the example on a Flutter itinerary between two 3D models. Tap or scroll through the shop and pan the street outside the list. Daylight Relay remains available from the grid button.
- No library API or runtime dependency changes.

## 0.4.2

- Separate vertex color generation from Canvas recording so the two stages can be measured independently.
- Add internal experiments for reusing face order, projected vertices and lighting across animation frames. These caches remain disabled in the public widgets. The public API and runtime dependencies are unchanged.
- Add [rendering benchmarks and regression checks](https://github.com/bugeng777/flutter_3d_widget/blob/main/docs/render-performance.md#a2-combined) for pixels, shadows and touch pass-through in the repository.

## 0.4.1

- Add `SpatialBlizzard` with adjustable snowfall, wind, gusts, fog and a separate weather frame limit. Both weather layers let pointer events pass through.
- Add opt-in `keepInFrame` on `SpatialModel` and `SpatialView` to fit rotating and animated models within their bounds. Picking and shadows follow the fitted model.
- Introduce Daylight Relay, a three-station example with a white model, adjustable lighting and projected shadows, an animated airship, mountain parallax and a turning calendar.
- Move the original examples and their assets to `tool/lab`. Keep model assets out of the published package.
- Split the English and Chinese guides and remove Material imports from the library. No new runtime dependencies.

## 0.3.0

- Add Pocket Worlds to the example app with three animated GLB scenes, camera gestures and playback controls.
- Demonstrate touch pass-through with an interactive forecast list behind rain, snow and fireflies. Drag the model to rotate it or scroll through uncovered areas.
- Include Blender generation scripts, Flutter frame exporters and tests for animation loops and gesture routing.
- Feature the three miniatures in the web playground and add a runnable list overlay example with a pub.dev guide.
- Optimize visible face ordering and first-touch picking.
- The new assets and effects live in the GitHub example. The published library API and runtime dependencies are unchanged.

## 0.2.2

- Update the live demo link to [3d.tinyimage.space](https://3d.tinyimage.space/). No API or rendering changes.

## 0.2.1

- Update the GitHub repository and live demo links after the rename to flutter_3d_widget. No API or rendering changes.

## 0.2.0

- Add transparent GLB overlays for Flutter with asset and memory loading.
- Support rotation, pinch zoom, mesh picking and touch pass-through.
- Add node animation playback, camera controls, lighting, projected shadows and material overrides.
- Support per-view animation sampling limits and shared meshes.
