import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_audio/serenity_audio.dart';
import 'package:serenity_audio/src/audio_session_applier.dart';
import 'package:serenity_core/serenity_core.dart';

import 'support.dart';

void main() {
  late FakeSessionPort port;
  late AudioSessionApplier applier;
  var opened = 0;

  setUp(() {
    port = FakeSessionPort();
    opened = 0;
    applier = AudioSessionApplier(
      open: () async {
        opened++;
        return port;
      },
    );
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await port.close();
  });

  group('sessionConfiguration', () {
    test('playback takes focus and lets other media pause', () {
      final c = sessionConfiguration(AudioSessionPolicy.playback);
      expect(c.avAudioSessionCategory, AVAudioSessionCategory.playback);
      expect(c.avAudioSessionCategoryOptions, isNull);
      expect(c.avAudioSessionMode, AVAudioSessionMode.defaultMode);
      expect(c.androidAudioFocusGainType, AndroidAudioFocusGainType.gain);
      expect(c.androidAudioAttributes!.usage, AndroidAudioUsage.media);
      expect(
        c.avAudioSessionSetActiveOptions,
        AVAudioSessionSetActiveOptions.notifyOthersOnDeactivation,
      );
    });

    test('mixWithOthers mixes on iOS', () {
      final c = sessionConfiguration(AudioSessionPolicy.mixWithOthers);
      expect(c.avAudioSessionCategory, AVAudioSessionCategory.playback);
      expect(
        c.avAudioSessionCategoryOptions,
        AVAudioSessionCategoryOptions.mixWithOthers,
      );
    });

    test('measure is play-and-record in measurement mode', () {
      final c = sessionConfiguration(AudioSessionPolicy.measure);
      expect(c.avAudioSessionCategory, AVAudioSessionCategory.playAndRecord);
      expect(c.avAudioSessionMode, AVAudioSessionMode.measurement);
      expect(
        c.avAudioSessionCategoryOptions,
        AVAudioSessionCategoryOptions.defaultToSpeaker,
      );
    });

    test('record allows Bluetooth input and plays on the speaker', () {
      final c = sessionConfiguration(AudioSessionPolicy.record);
      expect(c.avAudioSessionCategory, AVAudioSessionCategory.playAndRecord);
      expect(c.avAudioSessionMode, AVAudioSessionMode.defaultMode);
      expect(
        c.avAudioSessionCategoryOptions,
        AVAudioSessionCategoryOptions.allowBluetooth |
            AVAudioSessionCategoryOptions.defaultToSpeaker,
      );
    });
  });

  group('apply on Android', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);

    test('playback requests focus', () async {
      expect(await applier.apply(AudioSessionPolicy.playback), isA<Ok<void>>());
      expect(port.log, ['configure', 'setActive(true)']);
      await applier.release();
      expect(port.log.last, 'setActive(false)');
    });

    for (final policy in [
      AudioSessionPolicy.mixWithOthers,
      AudioSessionPolicy.measure,
      AudioSessionPolicy.record,
    ]) {
      test('${policy.name} takes no focus and releases nothing', () async {
        expect(await applier.apply(policy), isA<Ok<void>>());
        await applier.release();
        expect(port.log, ['configure']);
      });
    }

    test('opens the session once', () async {
      await applier.apply(AudioSessionPolicy.playback);
      await applier.apply(AudioSessionPolicy.mixWithOthers);
      expect(opened, 1);
      expect(port.configurations, hasLength(2));
      expect(port.log, [
        'configure',
        'setActive(true)',
        'configure',
        'setActive(false)',
      ]);
    });

    test('a refused activation fails', () async {
      port.activates = false;
      final r = await applier.apply(AudioSessionPolicy.playback);
      expect(
        (r as Error<void>).error,
        isA<AudioEngineUnavailable>().having(
          (e) => e.message,
          'message',
          contains('not activated'),
        ),
      );
      await applier.release();
      expect(port.log, ['configure', 'setActive(true)']);
    });

    test('a platform error fails', () async {
      port.configureError = Exception('busy');
      final r = await applier.apply(AudioSessionPolicy.playback);
      expect((r as Error<void>).error, isA<AudioEngineUnavailable>());
      expect(r.stackTrace, isNotNull);
    });
  });

  group('apply on iOS', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);

    test('every policy activates the session; release deactivates', () async {
      for (final policy in AudioSessionPolicy.values) {
        port.log.clear();
        expect(await applier.apply(policy), isA<Ok<void>>());
        await applier.release();
        expect(port.log, ['configure', 'setActive(true)', 'setActive(false)']);
      }
    });

    test('measure, playback, record switch in a row', () async {
      for (final policy in [
        AudioSessionPolicy.measure,
        AudioSessionPolicy.playback,
        AudioSessionPolicy.record,
      ]) {
        expect(await applier.apply(policy), isA<Ok<void>>());
      }
      expect(port.configurations.map((c) => c.avAudioSessionCategory), [
        AVAudioSessionCategory.playAndRecord,
        AVAudioSessionCategory.playback,
        AVAudioSessionCategory.playAndRecord,
      ]);
    });

    test('a failing deactivation is only logged', () async {
      port.deactivateError = Exception('busy');
      await applier.apply(AudioSessionPolicy.playback);
      await applier.release();
      await applier.release();
      expect(port.log.where((l) => l == 'setActive(false)'), hasLength(1));
    });
  });

  test('release before apply does nothing', () async {
    await applier.release();
    expect(port.log, isEmpty);
  });

  test('interruptions are empty before apply, then mapped', () async {
    expect(await applier.interruptions.isEmpty, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await applier.apply(AudioSessionPolicy.playback);
    final seen = <AudioInterruption>[];
    final sub = applier.interruptions.listen(seen.add);
    port.interruptionEvents.add(
      AudioInterruptionEvent(true, AudioInterruptionType.pause),
    );
    await sub.cancel();
    expect(seen, [const AudioInterruption(phase: InterruptionPhase.began)]);
  });

  group('interruptionFrom', () {
    AudioInterruption map(bool begin, AudioInterruptionType type) =>
        interruptionFrom(AudioInterruptionEvent(begin, type));

    test('begin', () {
      expect(
        map(true, AudioInterruptionType.pause),
        const AudioInterruption(phase: InterruptionPhase.began),
      );
      expect(
        map(true, AudioInterruptionType.duck),
        const AudioInterruption(phase: InterruptionPhase.began, duckOnly: true),
      );
      expect(
        map(true, AudioInterruptionType.unknown),
        const AudioInterruption(phase: InterruptionPhase.began),
      );
    });

    test('end: resume unless the interruption had no known end', () {
      expect(
        map(false, AudioInterruptionType.pause),
        const AudioInterruption(
          phase: InterruptionPhase.ended,
          shouldResume: true,
        ),
      );
      expect(
        map(false, AudioInterruptionType.duck),
        const AudioInterruption(
          phase: InterruptionPhase.ended,
          duckOnly: true,
          shouldResume: true,
        ),
      );
      expect(
        map(false, AudioInterruptionType.unknown),
        const AudioInterruption(phase: InterruptionPhase.ended),
      );
    });
  });
}
