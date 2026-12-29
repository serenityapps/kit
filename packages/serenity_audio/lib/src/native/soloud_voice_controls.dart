import 'package:flutter_soloud/flutter_soloud.dart';

/// Scheduling and voice calls of the [SoLoud] adapter.
mixin SoloudVoiceControls {
  SoLoud get soloud;
  SoundHandle playScheduled(
    AudioSource s,
    Duration at, {
    required double volume,
  }) => soloud.playScheduled(s, at, volume: volume);
  void setProtectVoice(SoundHandle h, bool on) => soloud.setProtectVoice(h, on);
  void setVolume(SoundHandle h, double v) => soloud.setVolume(h, v);
  void fadeVolume(SoundHandle h, double v, Duration t) =>
      soloud.fadeVolume(h, v, t);
  Future<void> stop(SoundHandle h, Duration fade) =>
      soloud.stop(h, fadeOut: fade);
  void stopAll(Duration fade) => soloud.stopAll(fadeOut: fade);
}
