import 'dart:async';
import 'dart:typed_data';

import 'package:audio_session/audio_session.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_audio/src/audio_session_applier.dart';
import 'package:serenity_audio/src/soloud_calls.dart';

/// A SoLoud source for tests; only its identity matters.
class FakeSource extends Fake implements AudioSource {
  FakeSource(this.label);

  final String label;

  @override
  String toString() => 'FakeSource($label)';
}

/// A SoLoud stand-in: records calls in [log], fails where told to.
class FakeSoloud implements SoloudCalls {
  final List<String> log = [];
  final List<AudioSource> sources = [];
  final Map<String, Exception> failures = {};
  int _nextHandle = 1;

  /// When true, play and playScheduled return an error handle.
  bool errorHandles = false;

  /// When set, `stop` returns a future failing with it.
  Exception? stopFutureError;

  Duration time = Duration.zero;
  Duration latency = Duration.zero;
  final List<Uint8List> pushed = [];

  void _call(String entry) {
    log.add(entry);
    final name = entry.split('(').first;
    final e = failures[name];
    if (e != null) throw e;
  }

  AudioSource _source(String label) {
    final s = FakeSource(label);
    sources.add(s);
    return s;
  }

  SoundHandle _handle() =>
      errorHandles ? -1 as SoundHandle : SoundHandle(_nextHandle++);

  @override
  Future<void> init({
    required int bufferFrames,
    required bool lowLatency,
  }) async => _call('init($bufferFrames, $lowLatency)');

  @override
  void setMaxActiveVoiceCount(int count) => _call('maxVoices($count)');

  @override
  void deinit() => _call('deinit');

  @override
  void setAudioDeviceIdleTimeout(Duration? timeout) =>
      _call('idleTimeout(${timeout?.inMilliseconds})');

  @override
  Duration get engineTime => time;

  @override
  Duration get outputLatency => latency;

  @override
  Future<AudioSource> loadAsset(String key) async {
    _call('loadAsset($key)');
    return _source(key);
  }

  @override
  Future<AudioSource> loadMem(String path, Uint8List bytes) async {
    _call('loadMem($path, ${bytes.length})');
    return _source(path);
  }

  @override
  Future<AudioSource> loadWaveform(WaveForm waveform) async {
    _call('loadWaveform(${waveform.name})');
    return _source(waveform.name);
  }

  @override
  void setWaveformFreq(AudioSource source, double hz) =>
      _call('freq($source, $hz)');

  @override
  Future<void> disposeSource(AudioSource source) async =>
      _call('dispose($source)');

  @override
  AudioSource setBufferStream({
    required int sampleRate,
    required Channels channels,
  }) {
    _call('bufferStream($sampleRate, ${channels.name})');
    return _source('pcm');
  }

  @override
  void addAudioData(AudioSource source, Uint8List bytes) {
    _call('addAudioData($source, ${bytes.length})');
    pushed.add(bytes);
  }

  @override
  void setDataIsEnded(AudioSource source) => _call('ended($source)');

  @override
  SoundHandle play(
    AudioSource source, {
    required double volume,
    required bool looping,
    int? loopStartFrame,
    int? loopEndFrame,
    required Duration fadeIn,
  }) {
    _call(
      'play($source, $volume, $looping, $loopStartFrame, $loopEndFrame, '
      '${fadeIn.inMilliseconds})',
    );
    return _handle();
  }

  @override
  SoundHandle playScheduled(
    AudioSource source,
    Duration at, {
    required double volume,
  }) {
    _call('playScheduled($source, ${at.inMicroseconds}, $volume)');
    return _handle();
  }

  @override
  void setProtectVoice(SoundHandle handle, bool on) =>
      _call('protect(${handle.id}, $on)');

  @override
  void setVolume(SoundHandle handle, double volume) =>
      _call('volume(${handle.id}, $volume)');

  @override
  void fadeVolume(SoundHandle handle, double volume, Duration fade) =>
      _call('fade(${handle.id}, $volume, ${fade.inMilliseconds})');

  @override
  Future<void> stop(SoundHandle handle, Duration fade) {
    _call('stop(${handle.id}, ${fade.inMilliseconds})');
    final e = stopFutureError;
    return e == null ? Future.value() : Future.error(e);
  }

  @override
  void stopAll(Duration fade) => _call('stopAll(${fade.inMilliseconds})');
}

/// An `audio_session` stand-in.
class FakeSessionPort implements SessionPort {
  final List<String> log = [];
  final List<AudioSessionConfiguration> configurations = [];
  final interruptionEvents = StreamController<AudioInterruptionEvent>.broadcast(
    sync: true,
  );

  /// What setActive answers.
  bool activates = true;

  /// When set, configure throws it.
  Exception? configureError;

  /// When set, setActive(false) throws it.
  Exception? deactivateError;

  @override
  Future<void> configure(AudioSessionConfiguration configuration) async {
    log.add('configure');
    final e = configureError;
    if (e != null) throw e;
    configurations.add(configuration);
  }

  /// When set, a may-duck request throws it.
  Exception? duckError;

  /// What a may-duck request answers.
  bool ducks = true;

  @override
  Future<bool> setActive(bool active, {AndroidAudioFocusGainType? gain}) async {
    if (gain != null) {
      log.add(
        'setActive($active, '
        '${gain == AndroidAudioFocusGainType.gainTransientMayDuck ? 'mayDuck' : gain})',
      );
      final e = duckError;
      if (e != null) throw e;
      return ducks;
    }
    log.add('setActive($active)');
    final e = deactivateError;
    if (!active && e != null) throw e;
    return activates;
  }

  @override
  Stream<AudioInterruptionEvent> get interruptions => interruptionEvents.stream;

  final noisyEvents = StreamController<void>.broadcast(sync: true);
  final removedEvents = StreamController<Set<AudioDevice>>.broadcast(
    sync: true,
  );

  @override
  Stream<void> get becomingNoisy => noisyEvents.stream;

  @override
  Stream<Set<AudioDevice>> get devicesRemoved => removedEvents.stream;

  Future<void> close() async {
    await interruptionEvents.close();
    await noisyEvents.close();
    await removedEvents.close();
  }
}
