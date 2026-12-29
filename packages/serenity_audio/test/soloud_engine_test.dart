import 'dart:typed_data';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_audio/serenity_audio.dart';
import 'package:serenity_audio/src/soloud_engine.dart';
import 'package:serenity_audio/src/soloud_notices.dart';
import 'package:serenity_core/serenity_core.dart';

import 'support.dart';

void main() {
  late FakeSoloud soloud;
  late FakeSessionPort port;
  late SoloudAudioEngineFactory factory;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    soloud = FakeSoloud();
    port = FakeSessionPort();
    factory = SoloudAudioEngineFactory(
      soloud: soloud,
      session: AudioSessionApplier(open: () async => port),
    );
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await port.close();
  });

  Future<SoloudAudioEngine> open([
    AudioProfile profile = AudioProfile.cues,
  ]) async {
    final r = await factory.init(profile);
    return (r as Ok<AudioEngine>).value as SoloudAudioEngine;
  }

  group('factory', () {
    test(
      'applies the session, starts SoLoud with 64 voices and the tones',
      () async {
        final engine = await open(AudioProfile.playback);
        expect(engine.profile, AudioProfile.playback);
        expect(port.log, ['configure', 'setActive(true)']);
        expect(soloud.log, [
          'init(2048, false)',
          'maxVoices(64)',
          'loadWaveform(sin)',
          'loadWaveform(triangle)',
          'loadWaveform(fSaw)',
        ]);
      },
    );

    test('cues: low latency, small buffer, no focus on Android', () async {
      await open();
      expect(soloud.log.first, 'init(512, true)');
      expect(port.log, ['configure']);
      expect(
        port.configurations.single.avAudioSessionCategoryOptions,
        AVAudioSessionCategoryOptions.mixWithOthers,
      );
    });

    test('refuses a second engine until the first is disposed', () async {
      final engine = await open();
      final second = await factory.init(AudioProfile.cues);
      expect((second as Error<AudioEngine>).error, isA<AudioEngineInUse>());
      await engine.dispose();
      expect(await factory.init(AudioProfile.cues), isA<Ok<AudioEngine>>());
    });

    test('a refused session fails without starting SoLoud', () async {
      port.activates = false;
      final r = await factory.init(AudioProfile.playback);
      expect((r as Error<AudioEngine>).error, isA<AudioEngineUnavailable>());
      expect(soloud.log, isEmpty);
      port.activates = true;
      expect(await factory.init(AudioProfile.playback), isA<Ok<AudioEngine>>());
    });

    test(
      'a device that does not start fails and releases the session',
      () async {
        soloud.failures['init'] = Exception('no device');
        final r = await factory.init(AudioProfile.playback);
        expect(
          (r as Error<AudioEngine>).error,
          isA<AudioEngineUnavailable>().having(
            (e) => e.message,
            'message',
            contains('no device'),
          ),
        );
        expect(soloud.log, ['init(2048, false)', 'deinit']);
        expect(port.log.last, 'setActive(false)');
        soloud.failures.clear();
        expect(
          await factory.init(AudioProfile.playback),
          isA<Ok<AudioEngine>>(),
        );
      },
    );

    test('registers the bundled-source notices once', () async {
      SoloudAudioEngineFactory(soloud: soloud);
      final entries = await LicenseRegistry.licenses
          .where((e) => e.packages.contains('flutter_soloud'))
          .toList();
      expect(entries, hasLength(soloudNotices.length));
      final text = entries
          .map((e) => e.paragraphs.map((p) => p.text).join('\n'))
          .join('\n');
      for (final name in ['SoLoud', 'pffft', 'Sonic', 'signalsmith-stretch']) {
        expect(text, contains(name));
      }
      expect(text, contains('Apache License'));
    });
  });

  test('waveFormOf maps every tone shape', () {
    expect(ToneWaveform.values.map(waveFormOf), [
      WaveForm.sin,
      WaveForm.triangle,
      WaveForm.fSaw,
    ]);
  });

  group('engine', () {
    late SoloudAudioEngine engine;

    setUp(() async {
      engine = await open();
      soloud.log.clear();
    });

    test('loads assets and bytes', () async {
      final a = await engine.loadAsset('assets/sounds/in.wav');
      final b = await engine.loadBytes(Uint8List(44));
      final c = await engine.loadBytes(Uint8List(46));
      expect((a as Ok<Sound>).value.source, 'assets/sounds/in.wav');
      expect((b as Ok<Sound>).value.source, 'generated-0');
      expect((c as Ok<Sound>).value.source, 'generated-1');
      expect(a.value.id, isNot(b.value.id));
      expect(soloud.log, [
        'loadAsset(assets/sounds/in.wav)',
        'loadMem(generated-0, 44)',
        'loadMem(generated-1, 46)',
      ]);
    });

    test('a sound that does not decode fails with AudioLoadFailed', () async {
      soloud.failures['loadAsset'] = Exception('unsupported format');
      final r = await engine.loadAsset('assets/loop.ogg');
      expect(
        (r as Error<Sound>).error,
        isA<AudioLoadFailed>()
            .having((e) => e.source, 'source', 'assets/loop.ogg')
            .having((e) => e.message, 'message', contains('unsupported')),
      );
    });

    test('play passes volume, loop frames, fade and protect', () async {
      final s = ((await engine.loadAsset('a.mp3')) as Ok<Sound>).value;
      soloud.log.clear();
      final v = engine.play(
        s,
        volume: 0.5,
        loopFrames: (1024, 88200),
        fadeIn: const Duration(milliseconds: 20),
        protect: true,
      );
      expect(v, const Voice(1));
      expect(soloud.log, [
        'play(FakeSource(a.mp3), 0.5, true, 1024, 88200, 20)',
        'protect(1, true)',
      ]);
      soloud.log.clear();
      expect(engine.play(s), const Voice(2));
      expect(soloud.log, [
        'play(FakeSource(a.mp3), 1.0, false, null, null, 0)',
      ]);
      soloud.log.clear();
      engine.play(s, loop: true);
      expect(soloud.log.single, contains('true, null, null'));
    });

    test('play and playAt of a sound that is not loaded give Voice.none', () {
      const ghost = Sound(99, source: 'ghost');
      expect(engine.play(ghost), Voice.none);
      expect(engine.playAt(ghost, Duration.zero), Voice.none);
      expect(soloud.log, isEmpty);
    });

    test('playAt schedules on the engine clock', () async {
      final s = ((await engine.loadAsset('tick.wav')) as Ok<Sound>).value;
      final v = engine.playAt(s, const Duration(seconds: 4), volume: 0.6);
      expect(v.isNone, isFalse);
      expect(
        soloud.log.last,
        'playScheduled(FakeSource(tick.wav), 4000000, 0.6)',
      );
    });

    test('an error handle or a throw gives Voice.none', () async {
      final s = ((await engine.loadAsset('a.wav')) as Ok<Sound>).value;
      soloud.errorHandles = true;
      expect(engine.play(s), Voice.none);
      soloud
        ..errorHandles = false
        ..failures['playScheduled'] = Exception('no voice');
      expect(engine.playAt(s, Duration.zero), Voice.none);
    });

    test('a tone retunes its waveform and replaces the previous one', () {
      final a = engine.tone(110, waveform: ToneWaveform.triangle);
      final b = engine.tone(220, volume: 0.3, waveform: ToneWaveform.triangle);
      final c = engine.tone(440);
      expect({a, b, c}, hasLength(3));
      expect(soloud.log, [
        'freq(FakeSource(triangle), 110.0)',
        'play(FakeSource(triangle), 1.0, false, null, null, 0)',
        'stop(${a.id}, 0)',
        'freq(FakeSource(triangle), 220.0)',
        'play(FakeSource(triangle), 0.3, false, null, null, 0)',
        'freq(FakeSource(sin), 440.0)',
        'play(FakeSource(sin), 1.0, false, null, null, 0)',
      ]);
    });

    test('a tone that does not start is not remembered', () {
      soloud.errorHandles = true;
      expect(engine.tone(110, waveform: ToneWaveform.saw), Voice.none);
      soloud.errorHandles = false;
      engine.tone(220, waveform: ToneWaveform.saw);
      expect(soloud.log.where((l) => l.startsWith('stop')), isEmpty);
    });

    test('a PCM sink streams 16-bit samples and ends', () {
      final sink = engine.openPcmSink(sampleRate: 48000, channels: 2);
      expect(sink.voice.isNone, isFalse);
      final samples = Int16List.fromList([1, -1, 2, -2]);
      sink
        ..add(Int16List.sublistView(samples, 1, 3))
        ..close();
      expect(soloud.log, [
        'bufferStream(48000, stereo)',
        'play(FakeSource(pcm), 1.0, false, null, null, 0)',
        'addAudioData(FakeSource(pcm), 4)',
        'ended(FakeSource(pcm))',
      ]);
      expect(
        soloud.pushed.single.buffer.asInt16List(
          soloud.pushed.single.offsetInBytes,
          2,
        ),
        [-1, 2],
      );
      engine.openPcmSink();
      expect(soloud.log[4], 'bufferStream(44100, mono)');
      expect(() => engine.openPcmSink(channels: 6), throwsArgumentError);
    });

    test('engine time and output latency come from SoLoud', () {
      soloud
        ..time = const Duration(milliseconds: 1500)
        ..latency = const Duration(milliseconds: 42);
      expect(engine.engineTime, const Duration(milliseconds: 1500));
      expect(engine.outputLatency, const Duration(milliseconds: 42));
    });

    test('setVolume sets or fades; Voice.none and errors do nothing', () {
      engine
        ..setVolume(const Voice(3), 0.2)
        ..setVolume(const Voice(3), 0, fade: const Duration(milliseconds: 300))
        ..setVolume(Voice.none, 1);
      expect(soloud.log, ['volume(3, 0.2)', 'fade(3, 0.0, 300)']);
      soloud.failures['volume'] = Exception('gone');
      engine.setVolume(const Voice(3), 1);
      expect(soloud.log.last, 'volume(3, 1.0)');
    });

    test('stop stops with a fade; failures are only logged', () async {
      engine
        ..stop(const Voice(4), fade: const Duration(milliseconds: 250))
        ..stop(Voice.none);
      expect(soloud.log, ['stop(4, 250)']);
      soloud.stopFutureError = Exception('late');
      engine.stop(const Voice(5));
      await Future<void>.delayed(Duration.zero);
      soloud.failures['stop'] = Exception('now');
      engine.stop(const Voice(6));
      expect(soloud.log.last, 'stop(6, 0)');
    });

    test('unload frees a loaded sound once; errors are only logged', () async {
      final s = ((await engine.loadAsset('a.wav')) as Ok<Sound>).value;
      await engine.unload(s);
      await engine.unload(s);
      expect(soloud.log.where((l) => l.startsWith('dispose')), hasLength(1));
      expect(engine.play(s), Voice.none);
      final t = ((await engine.loadAsset('b.wav')) as Ok<Sound>).value;
      soloud.failures['dispose'] = Exception('busy');
      await engine.unload(t);
    });

    test('interruptions come from the session', () async {
      final seen = <AudioInterruption>[];
      final sub = engine.interruptions.listen(seen.add);
      port.interruptionEvents.add(
        AudioInterruptionEvent(false, AudioInterruptionType.pause),
      );
      await sub.cancel();
      expect(seen.single.shouldResume, isTrue);
    });

    test('stopAll stops every voice with a fade; failures are only '
        'logged', () async {
      final tone = engine.tone(440);
      soloud.log.clear();
      engine.stopAll(fade: const Duration(seconds: 1));
      expect(soloud.log, ['stopAll(1000)']);
      // The tone was stopped: a new one doesn't stop it again.
      engine.tone(220);
      expect(soloud.log, isNot(contains('stop(${tone.id}, 0)')));
      soloud.failures['stopAll'] = Exception('not initialised');
      engine.stopAll();
      expect(soloud.log.last, 'stopAll(0)');
    });

    test('becomingNoisy comes from the session', () async {
      var seen = 0;
      final sub = engine.becomingNoisy.listen((_) => seen++);
      port.noisyEvents.add(null);
      await sub.cancel();
      expect(seen, 1);
    });

    test('keepAlive keeps the device running, off restores the idle stop', () {
      engine
        ..keepAlive(true)
        ..keepAlive(false);
      expect(soloud.log, ['idleTimeout(null)', 'idleTimeout(500)']);
      expect(soloudIdleTimeout, const Duration(milliseconds: 500));
      soloud.failures['idleTimeout'] = Exception('not initialised');
      engine.keepAlive(true); // only logged
    });

    test('dispose restores the idle stop after keepAlive', () async {
      engine.keepAlive(true);
      soloud.log.clear();
      await engine.dispose();
      expect(soloud.log, ['idleTimeout(500)', 'deinit']);
    });

    test('duckOthersDuring asks the session for may-duck focus', () async {
      await engine.duckOthersDuring(const Duration(milliseconds: 450));
      expect(port.log.last, 'setActive(true, mayDuck)');
      await engine.dispose();
      expect(port.log.last, 'setActive(false)');
    });

    test('dispose stops SoLoud even if deinit throws', () async {
      soloud.failures['deinit'] = Exception('already down');
      await engine.dispose();
      expect(soloud.log, ['deinit']);
      expect(await factory.init(AudioProfile.cues), isA<Ok<AudioEngine>>());
    });
  });
}
