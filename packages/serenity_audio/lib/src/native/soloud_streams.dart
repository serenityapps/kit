import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';

/// Buffer-stream calls of the [SoLoud] adapter: released, auto-disposed,
/// 16-bit, playing after 50 ms of data.
mixin SoloudStreams {
  SoLoud get soloud;
  AudioSource setBufferStream({
    required int sampleRate,
    required Channels channels,
  }) => soloud.setBufferStream(
    sampleRate: sampleRate,
    channels: channels,
    bufferingType: BufferingType.released,
    bufferingTimeNeeds: 0.05,
    maxBufferSizeDuration: const Duration(seconds: 30),
    autoDispose: true,
  );
  void addAudioData(AudioSource s, Uint8List b) =>
      soloud.addAudioDataStream(s, b);
  void setDataIsEnded(AudioSource s) => soloud.setDataIsEnded(s);
}
