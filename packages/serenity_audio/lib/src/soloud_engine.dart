import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:serenity_core/serenity_core.dart';

import 'audio_engine.dart';
import 'audio_session_applier.dart';
import 'native/soloud_adapter.dart';
import 'soloud_calls.dart';
import 'soloud_notices.dart';

/// The real [AudioEngineFactory]: SoLoud through `flutter_soloud`, built
/// without the Xiph codecs, with the session applied by
/// [AudioSessionApplier]. Registers the notices of SoLoud's bundled sources
/// with the licence page when constructed.
class SoloudAudioEngineFactory implements AudioEngineFactory {
  SoloudAudioEngineFactory({SoloudCalls? soloud, AudioSessionApplier? session})
    : _soloud = soloud,
      _session = session ?? AudioSessionApplier() {
    registerSoloudNotices();
  }

  SoloudCalls? _soloud;
  final AudioSessionApplier _session;
  bool _open = false;

  SoloudCalls get _calls => _soloud ??= SoloudAdapter.shared();

  @override
  Future<Result<AudioEngine>> init(AudioProfile profile) async {
    if (_open) return const Result.error(AudioEngineInUse());
    _open = true;
    final applied = await _session.apply(profile.sessionPolicy);
    if (applied case Error(:final error, :final stackTrace)) {
      _open = false;
      return Result.error(error, stackTrace);
    }
    final calls = _calls;
    try {
      await calls.init(
        bufferFrames: profile.bufferFrames,
        lowLatency: profile.lowLatency,
      );
      calls.setMaxActiveVoiceCount(maxVoices);
      final tones = <ToneWaveform, AudioSource>{
        for (final w in ToneWaveform.values)
          w: await calls.loadWaveform(waveFormOf(w)),
      };
      return Result.ok(
        SoloudAudioEngine(
          profile: profile,
          calls: calls,
          session: _session,
          tones: tones,
          onDispose: () => _open = false,
        ),
      );
    } on Exception catch (e, s) {
      Log.warn('Audio engine did not start', e, s);
      calls.deinit();
      await _session.release();
      _open = false;
      return Result.error(AudioEngineUnavailable('$e'), s);
    }
  }
}

/// How long SoLoud keeps the output device running once idle, unless
/// [AudioEngine.keepAlive] is on: its default (flutter_soloud 5.6.1
/// `setAudioDeviceIdleTimeout`).
const soloudIdleTimeout = Duration(milliseconds: 500);

/// SoLoud's waveform for [w] (PLATFORM §2.3: sine, triangle, band-limited
/// saw).
WaveForm waveFormOf(ToneWaveform w) => switch (w) {
  ToneWaveform.sine => WaveForm.sin,
  ToneWaveform.triangle => WaveForm.triangle,
  ToneWaveform.saw => WaveForm.fSaw,
};

/// [AudioEngine] on SoLoud. Made by [SoloudAudioEngineFactory].
class SoloudAudioEngine implements AudioEngine {
  SoloudAudioEngine({
    required this.profile,
    required SoloudCalls calls,
    required AudioSessionApplier session,
    required Map<ToneWaveform, AudioSource> tones,
    required void Function() onDispose,
  }) : _calls = calls,
       _session = session,
       _tones = tones,
       _onDispose = onDispose;

  @override
  final AudioProfile profile;

  final SoloudCalls _calls;
  final AudioSessionApplier _session;
  final Map<ToneWaveform, AudioSource> _tones;
  final void Function() _onDispose;
  final Map<int, AudioSource> _sources = {};
  final Map<ToneWaveform, Voice> _toneVoices = {};
  int _generated = 0;
  int _nextSoundId = 1;

  @override
  Future<Result<Sound>> loadAsset(String path) =>
      _load(path, () => _calls.loadAsset(path));

  @override
  Future<Result<Sound>> loadBytes(Uint8List bytes) {
    final label = 'generated-${_generated++}';
    return _load(label, () => _calls.loadMem(label, bytes));
  }

  Future<Result<Sound>> _load(
    String label,
    Future<AudioSource> Function() load,
  ) async {
    try {
      final source = await load();
      final id = _nextSoundId++;
      _sources[id] = source;
      return Result.ok(Sound(id, source: label));
    } on Exception catch (e, s) {
      Log.warn('Sound not loaded: $label', e, s);
      return Result.error(AudioLoadFailed(label, '$e'), s);
    }
  }

  @override
  Future<void> unload(Sound sound) async {
    final source = _sources.remove(sound.id);
    if (source == null) return;
    try {
      await _calls.disposeSource(source);
    } on Exception catch (e, s) {
      Log.warn('Sound not freed: ${sound.source}', e, s);
    }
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
    final source = _sources[sound.id];
    if (source == null) return _missing(sound);
    return _start(sound.source, () {
      final handle = _calls.play(
        source,
        volume: volume,
        looping: loop || loopFrames != null,
        loopStartFrame: loopFrames?.$1,
        loopEndFrame: loopFrames?.$2,
        fadeIn: fadeIn,
      );
      if (protect) _calls.setProtectVoice(handle, true);
      return handle;
    });
  }

  @override
  Voice playAt(Sound sound, Duration engineTime, {double volume = 1}) {
    final source = _sources[sound.id];
    if (source == null) return _missing(sound);
    return _start(
      sound.source,
      () => _calls.playScheduled(source, engineTime, volume: volume),
    );
  }

  @override
  Voice tone(
    double hz, {
    double volume = 1,
    ToneWaveform waveform = ToneWaveform.sine,
  }) {
    final previous = _toneVoices.remove(waveform);
    if (previous != null) stop(previous);
    final source = _tones[waveform]!;
    final voice = _start('tone ${waveform.name}', () {
      _calls.setWaveformFreq(source, hz);
      return _calls.play(
        source,
        volume: volume,
        looping: false,
        fadeIn: Duration.zero,
      );
    });
    if (!voice.isNone) _toneVoices[waveform] = voice;
    return voice;
  }

  @override
  PcmSink openPcmSink({int sampleRate = 44100, int channels = 1}) {
    final layout = switch (channels) {
      1 => Channels.mono,
      2 => Channels.stereo,
      _ => throw ArgumentError.value(channels, 'channels', 'must be 1 or 2'),
    };
    final source = _calls.setBufferStream(
      sampleRate: sampleRate,
      channels: layout,
    );
    final voice = _start(
      'pcm',
      () =>
          _calls.play(source, volume: 1, looping: false, fadeIn: Duration.zero),
    );
    return _SoloudPcmSink(_calls, source, voice);
  }

  Voice _start(String label, SoundHandle Function() start) {
    try {
      final handle = start();
      return handle.isError ? Voice.none : Voice(handle.id);
    } on Exception catch (e, s) {
      Log.warn('Voice not started: $label', e, s);
      return Voice.none;
    }
  }

  Voice _missing(Sound sound) {
    Log.warn('Play of a sound that is not loaded: $sound');
    return Voice.none;
  }

  @override
  Duration get engineTime => _calls.engineTime;

  @override
  Duration get outputLatency => _calls.outputLatency;

  bool _keptAlive = false;

  @override
  void keepAlive(bool on) {
    _keptAlive = on;
    _guard(
      'keepAlive',
      () => _calls.setAudioDeviceIdleTimeout(on ? null : soloudIdleTimeout),
    );
  }

  @override
  Future<void> duckOthersDuring(Duration d) => _session.duckOthersDuring(d);

  @override
  void setVolume(Voice voice, double volume, {Duration fade = Duration.zero}) {
    if (voice.isNone) return;
    final handle = SoundHandle(voice.id);
    _guard('setVolume', () {
      if (fade > Duration.zero) {
        _calls.fadeVolume(handle, volume, fade);
      } else {
        _calls.setVolume(handle, volume);
      }
    });
  }

  @override
  void stop(Voice voice, {Duration fade = Duration.zero}) {
    if (voice.isNone) return;
    _guard('stop', () {
      unawaited(
        _calls
            .stop(SoundHandle(voice.id), fade)
            .catchError(
              (Object e, StackTrace s) => Log.warn('Voice not stopped', e, s),
            ),
      );
    });
  }

  @override
  void stopAll({Duration fade = Duration.zero}) {
    _toneVoices.clear();
    _guard('stopAll', () => _calls.stopAll(fade));
  }

  void _guard(String what, void Function() call) {
    try {
      call();
    } on Exception catch (e, s) {
      Log.warn('$what failed', e, s);
    }
  }

  @override
  Stream<AudioInterruption> get interruptions => _session.interruptions;

  @override
  Stream<void> get becomingNoisy => _session.becomingNoisy;

  @override
  Future<void> dispose() async {
    _sources.clear();
    _toneVoices.clear();
    // SoLoud keeps the idle timeout across deinit and init.
    if (_keptAlive) keepAlive(false);
    _guard('deinit', _calls.deinit);
    await _session.release();
    _onDispose();
  }
}

class _SoloudPcmSink implements PcmSink {
  _SoloudPcmSink(this._calls, this._source, this.voice);

  final SoloudCalls _calls;
  final AudioSource _source;

  @override
  final Voice voice;

  @override
  void add(Int16List samples) => _calls.addAudioData(
    _source,
    samples.buffer.asUint8List(samples.offsetInBytes, samples.lengthInBytes),
  );

  @override
  void close() => _calls.setDataIsEnded(_source);
}
