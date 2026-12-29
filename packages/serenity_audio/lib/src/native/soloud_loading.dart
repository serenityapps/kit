import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';

/// Loading calls of the [SoLoud] adapter.
mixin SoloudLoading {
  SoLoud get soloud;
  Future<AudioSource> loadAsset(String key) => soloud.loadAsset(key);
  Future<AudioSource> loadMem(String path, Uint8List bytes) =>
      soloud.loadMem(path, bytes);
  Future<AudioSource> loadWaveform(WaveForm w) =>
      soloud.loadWaveform(w, false, 1, 0);
  void setWaveformFreq(AudioSource s, double hz) =>
      soloud.setWaveformFreq(s, hz);
  Future<void> disposeSource(AudioSource s) => soloud.disposeSource(s);
}
