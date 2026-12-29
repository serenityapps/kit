import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';

/// The calls [SoloudAudioEngine] makes on `flutter_soloud`; the adapter in
/// `native/` forwards each one to `SoLoud.instance` (PLATFORM §2 port rule).
/// `loadUrl` is never among them (`policy.yaml banned_entry_points`).
abstract interface class SoloudCalls {
  Future<void> init({required int bufferFrames, required bool lowLatency});
  void setMaxActiveVoiceCount(int count);
  void deinit();
  Duration get engineTime;
  Duration get outputLatency;

  /// How long the device keeps rendering once idle; null keeps it running.
  void setAudioDeviceIdleTimeout(Duration? timeout);

  Future<AudioSource> loadAsset(String key);
  Future<AudioSource> loadMem(String path, Uint8List bytes);
  Future<AudioSource> loadWaveform(WaveForm waveform);
  void setWaveformFreq(AudioSource source, double hz);
  Future<void> disposeSource(AudioSource source);

  /// A released, auto-disposed 16-bit buffer stream for generated PCM.
  AudioSource setBufferStream({
    required int sampleRate,
    required Channels channels,
  });
  void addAudioData(AudioSource source, Uint8List bytes);
  void setDataIsEnded(AudioSource source);

  SoundHandle play(
    AudioSource source, {
    required double volume,
    required bool looping,
    int? loopStartFrame,
    int? loopEndFrame,
    required Duration fadeIn,
  });
  SoundHandle playScheduled(
    AudioSource source,
    Duration at, {
    required double volume,
  });
  void setProtectVoice(SoundHandle handle, bool on);
  void setVolume(SoundHandle handle, double volume);
  void fadeVolume(SoundHandle handle, double volume, Duration fade);
  Future<void> stop(SoundHandle handle, Duration fade);
  void stopAll(Duration fade);
}
