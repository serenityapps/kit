/// How the app shares the phone's audio with other apps: the one owner of the
/// iOS `AVAudioSession` and Android audio-focus configuration (PLATFORM §2.3,
/// SE-10). Data only: `serenity_audio` applies it through `audio_session`,
/// and `serenity_mic` asks for [measure] or [record] when it starts.
enum AudioSessionPolicy {
  /// The app's sound is the main audio: other media pauses (iOS `.playback`;
  /// Android takes audio focus). White noise, a metronome.
  playback,

  /// The app's sound plays over other apps' audio, which keeps playing (iOS
  /// `.playback` with `.mixWithOthers`; Android takes no audio focus). Cues
  /// over music.
  mixWithOthers,

  /// The microphone measures, with no voice processing (iOS
  /// `.playAndRecord` in `.measurement` mode, output on the speaker). Sound
  /// meter, tuner.
  measure,

  /// The microphone records (iOS `.playAndRecord`, default mode, Bluetooth
  /// input allowed, playback on the speaker after stop). Voice recorder.
  record,
}
