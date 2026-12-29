import 'package:flutter_soloud/flutter_soloud.dart';

/// Engine calls of the [SoLoud] adapter.
mixin SoloudLifecycle {
  SoLoud get soloud;
  Future<void> init({required int bufferFrames, required bool lowLatency}) =>
      soloud.init(bufferSize: bufferFrames, lowLatency: lowLatency);
  void setMaxActiveVoiceCount(int n) => soloud.setMaxActiveVoiceCount(n);
  void deinit() => soloud.deinit();
  Duration get engineTime => soloud.getEngineTime();
  Duration get outputLatency =>
      soloud.getOutputLatency() + soloud.getHardwareOutputLatency();
  void setAudioDeviceIdleTimeout(Duration? t) =>
      soloud.setAudioDeviceIdleTimeout(t);
}
