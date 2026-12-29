import 'dart:typed_data';

import 'package:flutter/foundation.dart' show internal;
import 'package:serenity_core/serenity_core.dart';

/// What an engine is for; it decides the [AudioSessionPolicy] the engine
/// applies when it starts and how the output device is opened.
enum AudioProfile {
  /// Short cues over other apps' audio (interval and breathing cues): low
  /// latency output, session [AudioSessionPolicy.mixWithOthers].
  cues(AudioSessionPolicy.mixWithOthers, bufferFrames: 512, lowLatency: true),

  /// The app's sound is the main audio (white noise, a metronome): other
  /// media pauses, session [AudioSessionPolicy.playback]. Output tuned for
  /// battery.
  playback(AudioSessionPolicy.playback, bufferFrames: 2048, lowLatency: false),

  /// Continuous sound over other apps' audio (white noise with "Play with
  /// other apps' audio"): session [AudioSessionPolicy.mixWithOthers], output
  /// tuned for battery.
  mixWithOthers(
    AudioSessionPolicy.mixWithOthers,
    bufferFrames: 2048,
    lowLatency: false,
  );

  const AudioProfile(
    this.sessionPolicy, {
    required this.bufferFrames,
    required this.lowLatency,
  });

  /// The session policy the engine applies at init.
  final AudioSessionPolicy sessionPolicy;

  /// SoLoud's mix buffer, in frames.
  final int bufferFrames;

  /// Whether the output stream asks for the platform's low-latency path.
  final bool lowLatency;
}

/// Opens the one audio engine of the process. Injected through the app's
/// dependencies (PLATFORM §2, SE-01); `FakeAudioEngineFactory` in
/// `package:serenity_audio/testing.dart` stands in for it in tests.
abstract interface class AudioEngineFactory {
  /// Applies [profile]'s session policy, starts the engine with at most
  /// [maxVoices] active voices and returns it. Fails with
  /// [AudioEngineInUse] while an engine from this factory is still open, and
  /// with [AudioEngineUnavailable] when the session or the output device
  /// can't start.
  Future<Result<AudioEngine>> init(AudioProfile profile);
}

/// The most voices that sound at once (PLATFORM §2.3). SoLoud's default is
/// 16; scheduled voices count against it, so `CueScheduler` keeps headroom
/// (`maxPending`).
const maxVoices = 64;

/// A started audio engine (SoLoud). Every [Voice] it returns stays valid
/// until it ends or is stopped; calls on an ended voice do nothing.
abstract interface class AudioEngine {
  /// The profile it was opened with.
  AudioProfile get profile;

  /// Loads and decodes a bundled asset: WAV, MP3 or FLAC. Ogg, Vorbis and
  /// Opus don't load, since the engine is built without the Xiph codecs
  /// (`no_xiph_libs`, kit ADR 0010).
  Future<Result<Sound>> loadAsset(String path);

  /// Loads generated audio: [bytes] is a whole WAV (or MP3, FLAC) file in
  /// memory.
  Future<Result<Sound>> loadBytes(Uint8List bytes);

  /// Frees [sound]; its voices stop.
  Future<void> unload(Sound sound);

  /// Starts [sound] now. With [loop], it repeats; [loopFrames] narrows the
  /// loop to the frames from the first value (included) to the second
  /// (excluded), so a recorded loop can step over encoder padding.
  /// [protect] keeps the voice from being stolen when every voice is busy.
  /// Returns [Voice.none] when no voice could start.
  Voice play(
    Sound sound, {
    double volume = 1,
    bool loop = false,
    (int, int)? loopFrames,
    Duration fadeIn = Duration.zero,
    bool protect = false,
  });

  /// Starts [sound] at [engineTime] on the engine clock, sample-accurately.
  /// A time already past plays at once.
  Voice playAt(Sound sound, Duration engineTime, {double volume = 1});

  /// A continuous tone at [hz] until stopped. One tone per [waveform] sounds
  /// at a time: a new tone of the same waveform replaces the previous one.
  Voice tone(
    double hz, {
    double volume = 1,
    ToneWaveform waveform = ToneWaveform.sine,
  });

  /// Opens a stream of 16-bit PCM that plays as it is pushed.
  PcmSink openPcmSink({int sampleRate = 44100, int channels = 1});

  /// The engine clock: how much audio has been mixed since the engine
  /// started. It only advances while the output device runs.
  Duration get engineTime;

  /// The delay from the mix to the speaker (engine cushion plus the
  /// platform's reported output latency); [Duration.zero] if unknown.
  Duration get outputLatency;

  /// Keeps the output device rendering (silence between sounds) while [on],
  /// so the engine clock keeps running through the gaps of a cue plan and
  /// the platform keeps the app's audio alive in the background. Off, the
  /// device stops about 500 ms after the last voice ends.
  ///
  /// PLATFORM §7.2: only while a session with audible output runs, and
  /// never to keep an app alive otherwise. `AudibleSession` (PLT-31b) is its
  /// only caller, so the rule lives in one place: it is internal to this
  /// package, and a call from an app or another package is an analyzer
  /// warning (`invalid_use_of_internal_member`), which fails CI.
  @internal
  void keepAlive(bool on);

  /// Lowers other apps' audio for [d] (a cue's length plus a margin), then
  /// lets it back up. Android: transient may-duck audio focus, requested
  /// only when the profile mixes with other audio (a [AudioProfile.playback]
  /// engine already holds focus). iOS: does nothing until the INT-0 spike
  /// shows per-cue ducking keeps the session alive (interval-timer risk R3).
  /// A call while others are lowered extends the time; it never shortens it.
  Future<void> duckOthersDuring(Duration d);

  /// Sets [voice]'s volume, over [fade].
  void setVolume(Voice voice, double volume, {Duration fade = Duration.zero});

  /// Stops [voice], over [fade]; a scheduled voice that hasn't started never
  /// sounds.
  void stop(Voice voice, {Duration fade = Duration.zero});

  /// Stops every voice, scheduled ones included, over [fade] (each fades to
  /// silence, then stops). A voice started during the fade is not stopped.
  /// `AudibleSession.stop(fade:)` uses it for the stop fade; a
  /// `CueScheduler` still counts its voices until it is cancelled.
  void stopAll({Duration fade = Duration.zero});

  /// Calls, alarms and other apps taking the audio. Not emitted for
  /// [AudioSessionPolicy.mixWithOthers] on Android, which takes no focus.
  Stream<AudioInterruption> get interruptions;

  /// Audio is about to come out of the speaker because headphones (wired,
  /// Bluetooth, USB, a hearing aid) went away (PLATFORM §2.3, round 3b,
  /// audio request 1). From `audio_session`'s becoming-noisy stream, and on
  /// Android also from a headphone output being removed, since Android sends
  /// its becoming-noisy broadcast only while the app holds audio focus and
  /// mixing profiles never take it. One event per unplug.
  Stream<void> get becomingNoisy;

  /// Stops every voice, closes the output device and releases the session.
  Future<void> dispose();
}

/// A loaded sound.
final class Sound {
  const Sound(this.id, {this.source = ''});

  /// The engine's id for it.
  final int id;

  /// Where it came from (asset path, or a label for generated audio).
  final String source;

  @override
  bool operator ==(Object other) => other is Sound && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Sound($id, $source)';
}

/// One playing (or scheduled) instance of a sound.
final class Voice {
  const Voice(this.id);

  /// No voice: nothing started. Calls on it do nothing.
  static const none = Voice(-1);

  /// The engine's id for it.
  final int id;

  /// Whether this is [none].
  bool get isNone => id < 0;

  @override
  bool operator ==(Object other) => other is Voice && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Voice($id)';
}

/// The shape of a [AudioEngine.tone].
enum ToneWaveform {
  /// Pure tone.
  sine,

  /// Soft odd harmonics; easier to hear for low notes (tuner).
  triangle,

  /// Band-limited saw: bright, every harmonic.
  saw,
}

/// Whether an [AudioInterruption] starts or ends.
enum InterruptionPhase { began, ended }

/// Another app or the system took the audio ([InterruptionPhase.began]) or
/// gave it back ([InterruptionPhase.ended]).
final class AudioInterruption {
  const AudioInterruption({
    required this.phase,
    this.duckOnly = false,
    this.shouldResume = false,
  });

  final InterruptionPhase phase;

  /// The other audio only asks us to play quieter, not to stop.
  final bool duckOnly;

  /// At [InterruptionPhase.ended]: the system says playback may resume
  /// (false after an interruption of unknown length, such as another media
  /// app starting).
  final bool shouldResume;

  @override
  bool operator ==(Object other) =>
      other is AudioInterruption &&
      other.phase == phase &&
      other.duckOnly == duckOnly &&
      other.shouldResume == shouldResume;

  @override
  int get hashCode => Object.hash(phase, duckOnly, shouldResume);

  @override
  String toString() =>
      'AudioInterruption(${phase.name}, duckOnly: $duckOnly, '
      'shouldResume: $shouldResume)';
}

/// 16-bit PCM pushed as it is generated, playing on [voice].
abstract interface class PcmSink {
  /// The voice the stream plays on.
  Voice get voice;

  /// Appends interleaved samples.
  void add(Int16List samples);

  /// No more samples: the voice ends when what was added has played.
  void close();
}

/// The engine is already open; dispose it before opening another.
final class AudioEngineInUse implements Exception {
  const AudioEngineInUse();

  @override
  String toString() => 'AudioEngineInUse';
}

/// The audio session or the output device didn't start.
final class AudioEngineUnavailable implements Exception {
  const AudioEngineUnavailable(this.message);

  final String message;

  @override
  String toString() => 'AudioEngineUnavailable: $message';
}

/// A sound didn't load: missing, or a format the engine can't decode.
final class AudioLoadFailed implements Exception {
  const AudioLoadFailed(this.source, this.message);

  final String source;
  final String message;

  @override
  String toString() => 'AudioLoadFailed($source): $message';
}
