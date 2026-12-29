import 'package:flutter_soloud/flutter_soloud.dart';

/// The play call of the [SoLoud] adapter.
mixin SoloudVoices {
  SoLoud get soloud;
  SoundHandle play(
    AudioSource s, {
    required double volume,
    required bool looping,
    int? loopStartFrame,
    int? loopEndFrame,
    required Duration fadeIn,
  }) => soloud.play(
    s,
    volume: volume,
    looping: looping,
    fadeIn: fadeIn,
    loopingStartOffsetAt: loopStartFrame,
    loopingEndOffsetAt: loopEndFrame,
  );
}
