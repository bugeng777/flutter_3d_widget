/// Sampling limits for automatic model animation and weather, respectively.
///
/// Pass the same mode to a model and its surrounding `SpatialBlizzard` to
/// coordinate them. Camera edits and picking remain immediate. These presets
/// never change the host application's display settings.
enum SpatialPerformanceMode {
  /// Sample models up to 30 times and weather up to 15 times per second.
  powerSaving(30, 15),

  /// Sample models up to 60 times and weather up to 30 times per second.
  balanced(60, 30),

  /// Follow every available Flutter animation tick.
  ultra(null, null);

  const SpatialPerformanceMode(this.modelFps, this.weatherFps);

  /// Automatic model sampling limit. Null follows Flutter's frame clock.
  final int? modelFps;

  /// Weather sampling limit. Null follows Flutter's frame clock.
  final int? weatherFps;
}
