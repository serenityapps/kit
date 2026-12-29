import 'package:serenity_core/serenity_core.dart';

import 'audio_engine.dart';

/// A sound bundled with serenity_audio: a WAV under its `assets/sounds/`.
final class SoundAsset {
  const SoundAsset(this.name, this.length);

  /// The file name without `.wav`.
  final String name;

  /// How long it sounds, for `duckOthersDuring(length + margin)` and for
  /// spacing cues.
  final Duration length;

  /// The asset key an app loads it by ([AudioEngine.loadAsset]).
  String get path => 'packages/serenity_audio/assets/sounds/$name.wav';

  /// Loads it into [engine].
  Future<Result<Sound>> load(AudioEngine engine) => engine.loadAsset(path);

  @override
  bool operator ==(Object other) =>
      other is SoundAsset && other.name == name && other.length == length;

  @override
  int get hashCode => Object.hash(name, length);

  @override
  String toString() => 'SoundAsset($name, $length)';
}

/// The kit's cue sounds (PLATFORM §2.3): tiny 22.05 kHz mono WAVs that
/// `tool/generate_sounds.dart` synthesises deterministically. Our own work,
/// Apache-2.0, listed in `assets/ASSETS.yaml`.
abstract final class SerenitySounds {
  /// Metronome beat: a short bright tick.
  static const click = SoundAsset('click', Duration(milliseconds: 25));

  /// Metronome downbeat: higher and louder than [click].
  static const accent = SoundAsset('accent', Duration(milliseconds: 25));

  /// Metronome subdivision: lower and quieter than [click].
  static const sub = SoundAsset('sub', Duration(milliseconds: 25));

  /// Metronome wood block.
  static const woodblock = SoundAsset('woodblock', Duration(milliseconds: 60));

  /// Short 880 Hz beep (countdown).
  static const beepShort = SoundAsset(
    'beep_short',
    Duration(milliseconds: 120),
  );

  /// Long 880 Hz beep (the last count).
  static const beepLong = SoundAsset('beep_long', Duration(milliseconds: 500));

  /// Two rising tones: work starts.
  static const workStart = SoundAsset(
    'work_start',
    Duration(milliseconds: 300),
  );

  /// Two falling tones: rest starts.
  static const restStart = SoundAsset(
    'rest_start',
    Duration(milliseconds: 300),
  );

  /// Three rising notes: the run is over.
  static const finish = SoundAsset('finish', Duration(milliseconds: 700));

  /// A soft bell (breathe's end, focus-timer's end).
  static const chime = SoundAsset('chime', Duration(milliseconds: 1200));

  /// Every bundled sound.
  static const all = [
    click,
    accent,
    sub,
    woodblock,
    beepShort,
    beepLong,
    workStart,
    restStart,
    finish,
    chime,
  ];

  /// Loads [sounds] (every one by default) into [engine]; fails with the
  /// first sound that doesn't load, after freeing the ones that did.
  static Future<Result<Map<SoundAsset, Sound>>> load(
    AudioEngine engine, [
    Iterable<SoundAsset> sounds = all,
  ]) async {
    final loaded = <SoundAsset, Sound>{};
    for (final s in sounds) {
      switch (await s.load(engine)) {
        case Ok(:final value):
          loaded[s] = value;
        case Error(:final error, :final stackTrace):
          for (final sound in loaded.values) {
            await engine.unload(sound);
          }
          return Result.error(error, stackTrace);
      }
    }
    return Result.ok(loaded);
  }
}
