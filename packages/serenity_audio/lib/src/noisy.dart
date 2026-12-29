// audio_session 0.2.4 marks AudioDeviceType @experimental. Only the becoming-
// noisy fallback reads it (Android sends its broadcast only while the app
// holds audio focus); a type change in an audio_session bump shows up here
// and in noisy_test.dart.
// ignore_for_file: experimental_member_use

import 'package:audio_session/audio_session.dart';

/// Output types whose removal sends audio to the speaker: what Android's
/// becoming-noisy broadcast covers (headphones and headsets, Bluetooth A2DP
/// and LE audio, USB audio, hearing aids).
const headphoneTypes = {
  AudioDeviceType.wiredHeadset,
  AudioDeviceType.wiredHeadphones,
  AudioDeviceType.bluetoothA2dp,
  AudioDeviceType.bluetoothLe,
  AudioDeviceType.usbAudio,
  AudioDeviceType.hearingAid,
};

/// Whether [removed] holds a headphone output ([headphoneTypes]).
bool headphonesRemoved(Set<AudioDevice> removed) =>
    removed.any((d) => d.isOutput && headphoneTypes.contains(d.type));
