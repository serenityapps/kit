import 'dart:async';
import 'dart:typed_data';

import 'package:serenity_core/serenity_core.dart';

import '../audio_engine.dart';

/// An [AudioEngineFactory] for tests. [init] gives a [FakeAudioEngine] on
/// [clock], or fails with [failWith]; like the real factory it refuses a
/// second engine while one is open.
class FakeAudioEngineFactory implements AudioEngineFactory {
  FakeAudioEngineFactory({required this.clock, this.failWith});

  final Clock clock;

  /// When set, [init] fails with it.
  Exception? failWith;

  /// Every engine [init] made, oldest first.
  final List<FakeAudioEngine> engines = [];

  /// The last engine [init] made.
  FakeAudioEngine? get engine => engines.isEmpty ? null : engines.last;

  @override
  Future<Result<AudioEngine>> init(AudioProfile profile) async {
    final error = failWith;
    if (error != null) return Result.error(error);
    if (engine case final open? when !open.disposed) {
      return const Result.error(AudioEngineInUse());
    }
    final made = FakeAudioEngine(profile: profile, clock: clock);
    engines.add(made);
    return Result.ok(made);
  }
}

/// One call that started a voice on a [FakeAudioEngine].
final class FakeVoiceStart {
  FakeVoiceStart({
    required this.voice,
    required this.startedAt,
    this.sound,
    this.at,
    this.volume = 1,
    this.loop = false,
    this.loopFrames,
    this.fadeIn = Duration.zero,
    this.protect = false,
    this.hz,
    this.waveform,
    this.pcm = false,
  });

  final Voice voice;

  /// The engine time of the call.
  final Duration startedAt;

  /// The sound played; null for a tone or a PCM stream.
  final Sound? sound;

  /// The engine time it was scheduled for ([AudioEngine.playAt]).
  final Duration? at;

  final double volume;
  final bool loop;
  final (int, int)? loopFrames;
  final Duration fadeIn;
  final bool protect;

  /// Frequency and waveform of a tone.
  final double? hz;
  final ToneWaveform? waveform;

  /// Started by [AudioEngine.openPcmSink].
  final bool pcm;

  /// The engine time it starts sounding: [at], or the call time.
  Duration get soundsAt => at ?? startedAt;

  /// Its volume now (after [AudioEngine.setVolume]), 0 once stopped.
  double currentVolume = 1;

  /// Whether [AudioEngine.stop] was called on it.
  bool stopped = false;
}

/// An [AudioEngine] that plays nothing and records everything.
///
/// [engineTime] is the [Clock] stopwatch since the engine was made, so cue
/// tests and display tests share one time source (PLATFORM §2.3, SE-54):
/// `FakeClock.elapse` moves both.
class FakeAudioEngine implements AudioEngine {
  FakeAudioEngine({required this.profile, required Clock clock})
    : _stopwatch = clock.stopwatch()..start();

  @override
  final AudioProfile profile;

  final Stopwatch _stopwatch;
  final _interruptions = StreamController<AudioInterruption>.broadcast(
    sync: true,
  );
  int _nextId = 0;

  /// Asset paths that fail to load (as if missing or Ogg).
  final Set<String> missingAssets = {};

  /// When set, [loadBytes] fails with it.
  Exception? bytesError;

  /// Every loaded sound, by id; [unload] removes it.
  final Map<int, Sound> loaded = {};

  /// Every voice start, in call order.
  final List<FakeVoiceStart> starts = [];

  /// The [starts] made by [AudioEngine.playAt].
  List<FakeVoiceStart> get scheduled => [
    for (final s in starts)
      if (s.at != null) s,
  ];

  /// What [outputLatency] reports.
  Duration latency = Duration.zero;

  /// Whether [dispose] ran.
  bool disposed = false;

  /// The PCM sinks opened, oldest first.
  final List<FakePcmSink> sinks = [];

  /// Sends [interruption] to [interruptions] listeners.
  void interrupt(AudioInterruption interruption) =>
      _interruptions.add(interruption);

  final _noisy = StreamController<void>.broadcast(sync: true);

  /// Sends an event to [becomingNoisy] listeners (headphones unplugged).
  void becomeNoisy() => _noisy.add(null);

  /// Every [stopAll] call's fade, in order.
  final List<Duration> stopAllCalls = [];

  /// The start of [voice], or null.
  FakeVoiceStart? startOf(Voice voice) {
    for (final s in starts) {
      if (s.voice == voice) return s;
    }
    return null;
  }

  void _checkOpen() {
    if (disposed) throw StateError('FakeAudioEngine used after dispose');
  }

  @override
  Future<Result<Sound>> loadAsset(String path) async {
    _checkOpen();
    if (missingAssets.contains(path)) {
      return Result.error(AudioLoadFailed(path, 'missing'));
    }
    return Result.ok(_add(path));
  }

  @override
  Future<Result<Sound>> loadBytes(Uint8List bytes) async {
    _checkOpen();
    final error = bytesError;
    if (error != null) return Result.error(error);
    return Result.ok(_add('generated-${bytes.length}'));
  }

  Sound _add(String source) {
    final sound = Sound(_nextId++, source: source);
    loaded[sound.id] = sound;
    return sound;
  }

  @override
  Future<void> unload(Sound sound) async {
    loaded.remove(sound.id);
  }

  Voice _record(FakeVoiceStart Function(Voice voice) start) {
    _checkOpen();
    final s = start(Voice(_nextId++));
    s.currentVolume = s.volume;
    starts.add(s);
    return s.voice;
  }

  @override
  Voice play(
    Sound sound, {
    double volume = 1,
    bool loop = false,
    (int, int)? loopFrames,
    Duration fadeIn = Duration.zero,
    bool protect = false,
  }) {
    if (!loaded.containsKey(sound.id)) return Voice.none;
    return _record(
      (v) => FakeVoiceStart(
        voice: v,
        startedAt: engineTime,
        sound: sound,
        volume: volume,
        loop: loop || loopFrames != null,
        loopFrames: loopFrames,
        fadeIn: fadeIn,
        protect: protect,
      ),
    );
  }

  @override
  Voice playAt(Sound sound, Duration engineTime, {double volume = 1}) {
    if (!loaded.containsKey(sound.id)) return Voice.none;
    return _record(
      (v) => FakeVoiceStart(
        voice: v,
        startedAt: this.engineTime,
        sound: sound,
        at: engineTime,
        volume: volume,
      ),
    );
  }

  @override
  Voice tone(
    double hz, {
    double volume = 1,
    ToneWaveform waveform = ToneWaveform.sine,
  }) {
    for (final s in starts) {
      if (s.waveform == waveform && !s.stopped) stop(s.voice);
    }
    return _record(
      (v) => FakeVoiceStart(
        voice: v,
        startedAt: engineTime,
        volume: volume,
        hz: hz,
        waveform: waveform,
      ),
    );
  }

  @override
  PcmSink openPcmSink({int sampleRate = 44100, int channels = 1}) {
    if (channels != 1 && channels != 2) {
      throw ArgumentError.value(channels, 'channels', 'must be 1 or 2');
    }
    final voice = _record(
      (v) => FakeVoiceStart(voice: v, startedAt: engineTime, pcm: true),
    );
    final sink = FakePcmSink(voice, sampleRate: sampleRate, channels: channels);
    sinks.add(sink);
    return sink;
  }

  @override
  Duration get engineTime => _stopwatch.elapsed;

  @override
  Duration get outputLatency => latency;

  /// Whether [keepAlive] is on now.
  bool keptAlive = false;

  /// Every [keepAlive] call, in order.
  final List<bool> keepAliveCalls = [];

  /// Every [duckOthersDuring] call: when (engine time) and for how long.
  final List<({Duration at, Duration duration})> ducks = [];

  @override
  void keepAlive(bool on) {
    _checkOpen();
    keptAlive = on;
    keepAliveCalls.add(on);
  }

  @override
  Future<void> duckOthersDuring(Duration d) async {
    _checkOpen();
    ducks.add((at: engineTime, duration: d));
  }

  @override
  void setVolume(Voice voice, double volume, {Duration fade = Duration.zero}) {
    final s = startOf(voice);
    if (s == null || s.stopped) return;
    s.currentVolume = volume;
  }

  @override
  void stop(Voice voice, {Duration fade = Duration.zero}) {
    final s = startOf(voice);
    if (s == null) return;
    s
      ..stopped = true
      ..currentVolume = 0;
  }

  @override
  void stopAll({Duration fade = Duration.zero}) {
    _checkOpen();
    stopAllCalls.add(fade);
    for (final s in starts) {
      stop(s.voice, fade: fade);
    }
  }

  @override
  Stream<AudioInterruption> get interruptions => _interruptions.stream;

  @override
  Stream<void> get becomingNoisy => _noisy.stream;

  @override
  Future<void> dispose() async {
    disposed = true;
    _stopwatch.stop();
    await _interruptions.close();
    await _noisy.close();
  }
}

/// A [PcmSink] that keeps what was pushed.
class FakePcmSink implements PcmSink {
  FakePcmSink(this.voice, {required this.sampleRate, required this.channels});

  @override
  final Voice voice;
  final int sampleRate;
  final int channels;

  /// Every sample added, in order.
  final List<int> samples = [];

  /// Whether [close] was called.
  bool closed = false;

  @override
  void add(Int16List samples) {
    if (closed) throw StateError('PCM sink used after close');
    this.samples.addAll(samples);
  }

  @override
  void close() => closed = true;
}
