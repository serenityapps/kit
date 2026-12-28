import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_audio/serenity_audio.dart';
import 'package:serenity_audio/testing.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_time/testing.dart';

void main() {
  late FakeClock clock;
  late FakeAudioEngineFactory factory;

  setUp(() {
    clock = FakeClock();
    factory = FakeAudioEngineFactory(clock: clock);
  });

  Future<FakeAudioEngine> open([AudioProfile p = AudioProfile.cues]) async {
    final r = await factory.init(p);
    return (r as Ok<AudioEngine>).value as FakeAudioEngine;
  }

  group('factory', () {
    test('makes one engine at a time', () async {
      expect(factory.engine, isNull);
      final e = await open(AudioProfile.playback);
      expect(factory.engine, same(e));
      expect(e.profile, AudioProfile.playback);
      final again = await factory.init(AudioProfile.cues);
      expect((again as Error<AudioEngine>).error, isA<AudioEngineInUse>());
      await e.dispose();
      await open();
      expect(factory.engines, hasLength(2));
    });

    test('fails with failWith', () async {
      factory.failWith = const AudioEngineUnavailable('no device');
      final r = await factory.init(AudioProfile.cues);
      expect((r as Error<AudioEngine>).error, isA<AudioEngineUnavailable>());
    });
  });

  test('engine time is the clock stopwatch since init (SE-54)', () async {
    clock.elapse(const Duration(seconds: 5));
    final e = await open();
    expect(e.engineTime, Duration.zero);
    clock.elapse(const Duration(milliseconds: 1250));
    expect(e.engineTime, const Duration(milliseconds: 1250));
    e.latency = const Duration(milliseconds: 30);
    expect(e.outputLatency, const Duration(milliseconds: 30));
  });

  test('loads, records starts and the scheduled log', () async {
    final e = await open();
    final missing = await e.loadAsset('assets/x.ogg');
    expect(missing, isA<Ok<Sound>>());
    e.missingAssets.add('assets/y.ogg');
    final failed = await e.loadAsset('assets/y.ogg');
    expect((failed as Error<Sound>).error, isA<AudioLoadFailed>());
    final bytes = ((await e.loadBytes(Uint8List(8))) as Ok<Sound>).value;
    expect(bytes.source, 'generated-8');
    e.bytesError = Exception('bad wav');
    expect(await e.loadBytes(Uint8List(1)), isA<Error<Sound>>());

    final s = (missing as Ok<Sound>).value;
    clock.elapse(const Duration(seconds: 1));
    final now = e.play(
      s,
      volume: 0.4,
      loopFrames: (10, 20),
      fadeIn: const Duration(milliseconds: 5),
      protect: true,
    );
    final later = e.playAt(s, const Duration(seconds: 4), volume: 0.6);
    final start = e.startOf(now)!;
    expect(start.startedAt, const Duration(seconds: 1));
    expect(start.soundsAt, const Duration(seconds: 1));
    expect(start.loop, isTrue);
    expect(start.loopFrames, (10, 20));
    expect(start.fadeIn, const Duration(milliseconds: 5));
    expect(start.protect, isTrue);
    expect(start.currentVolume, 0.4);
    expect(e.scheduled.single.voice, later);
    expect(e.scheduled.single.soundsAt, const Duration(seconds: 4));
    expect(e.startOf(const Voice(999)), isNull);

    await e.unload(s);
    expect(e.play(s), Voice.none);
    expect(e.playAt(s, Duration.zero), Voice.none);
  });

  test('tones replace their waveform; volume and stop are recorded', () async {
    final e = await open();
    final a = e.tone(110, waveform: ToneWaveform.triangle);
    final b = e.tone(220, waveform: ToneWaveform.triangle, volume: 0.5);
    final c = e.tone(440);
    expect(e.startOf(a)!.stopped, isTrue);
    expect(e.startOf(b)!.hz, 220);
    expect(e.startOf(c)!.waveform, ToneWaveform.sine);
    e
      ..setVolume(b, 0.2)
      ..setVolume(const Voice(999), 1)
      ..stop(const Voice(999))
      ..stop(b);
    expect(e.startOf(b)!.currentVolume, 0);
    e.setVolume(b, 1);
    expect(e.startOf(b)!.currentVolume, 0);
  });

  test('PCM sinks keep their samples', () async {
    final e = await open();
    final sink = e.openPcmSink(sampleRate: 22050, channels: 2) as FakePcmSink;
    sink.add(Int16List.fromList([1, 2]));
    sink.close();
    expect(sink.samples, [1, 2]);
    expect(sink.closed, isTrue);
    expect(sink.sampleRate, 22050);
    expect(sink.channels, 2);
    expect(e.startOf(sink.voice)!.pcm, isTrue);
    expect(e.sinks.single, same(sink));
    expect(() => sink.add(Int16List(1)), throwsStateError);
    expect(() => e.openPcmSink(channels: 3), throwsArgumentError);
  });

  test('keepAlive and duckOthersDuring are recorded', () async {
    final e = await open();
    expect(e.keptAlive, isFalse);
    e.keepAlive(true);
    expect(e.keptAlive, isTrue);
    e.keepAlive(false);
    expect(e.keepAliveCalls, [true, false]);
    clock.elapse(const Duration(seconds: 2));
    await e.duckOthersDuring(const Duration(milliseconds: 450));
    expect(e.ducks.single.at, const Duration(seconds: 2));
    expect(e.ducks.single.duration, const Duration(milliseconds: 450));
    await e.dispose();
    expect(() => e.keepAlive(true), throwsStateError);
    expect(() => e.duckOthersDuring(Duration.zero), throwsStateError);
  });

  test('stopAll stops every voice and is recorded; becomeNoisy reaches '
      'listeners', () async {
    final e = await open();
    final s = ((await e.loadAsset('a.wav')) as Ok<Sound>).value;
    final a = e.play(s, loop: true);
    final b = e.playAt(s, const Duration(seconds: 5));
    var noisy = 0;
    e.becomingNoisy.listen((_) => noisy++);
    e
      ..becomeNoisy()
      ..stopAll(fade: const Duration(seconds: 1));
    expect(noisy, 1);
    expect(e.stopAllCalls, [const Duration(seconds: 1)]);
    expect(e.startOf(a)!.stopped, isTrue);
    expect(e.startOf(b)!.stopped, isTrue);
    await e.dispose();
    expect(e.stopAll, throwsStateError);
  });

  test('interrupt reaches listeners; dispose closes the engine', () async {
    final e = await open();
    final seen = <AudioInterruption>[];
    e.interruptions.listen(seen.add);
    e.interrupt(const AudioInterruption(phase: InterruptionPhase.began));
    expect(seen, hasLength(1));
    await e.dispose();
    expect(e.disposed, isTrue);
    expect(() => e.loadAsset('a.wav'), throwsStateError);
    expect(() => e.tone(1), throwsStateError);
  });
}
