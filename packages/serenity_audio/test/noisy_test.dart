// AudioDeviceType is @experimental in audio_session 0.2.4 (lib/src/noisy.dart).
// ignore_for_file: experimental_member_use

import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_audio/serenity_audio.dart';
import 'package:serenity_audio/src/audio_session_applier.dart';
import 'package:serenity_audio/src/noisy.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_time/testing.dart';

import 'support.dart';

AudioDevice device(
  AudioDeviceType type, {
  bool output = true,
  String id = '1',
}) => AudioDevice(
  id: id,
  name: type.name,
  isInput: !output,
  isOutput: output,
  type: type,
);

void main() {
  group('headphonesRemoved', () {
    test('headphone outputs count', () {
      for (final t in headphoneTypes) {
        expect(headphonesRemoved({device(t)}), isTrue, reason: t.name);
      }
      expect(
        headphonesRemoved({
          device(AudioDeviceType.builtInSpeaker),
          device(AudioDeviceType.bluetoothA2dp, id: '2'),
        }),
        isTrue,
      );
    });

    test('the speaker, inputs and an empty change do not', () {
      expect(headphonesRemoved({}), isFalse);
      expect(
        headphonesRemoved({device(AudioDeviceType.builtInSpeaker)}),
        isFalse,
      );
      expect(
        headphonesRemoved({device(AudioDeviceType.bluetoothSco)}),
        isFalse,
      );
      expect(
        headphonesRemoved({
          device(AudioDeviceType.wiredHeadset, output: false),
        }),
        isFalse,
      );
    });
  });

  group('AudioSessionApplier.becomingNoisy', () {
    late FakeClock clock;
    late FakeSessionPort port;
    late AudioSessionApplier applier;

    setUp(() {
      clock = FakeClock();
      port = FakeSessionPort();
      applier = AudioSessionApplier(open: () async => port, clock: clock);
    });

    tearDown(() => port.close());

    test('empty before apply', () async {
      expect(await applier.becomingNoisy.isEmpty, isTrue);
    });

    test('one event per unplug from the broadcast or a removed headphone '
        'output, at most one per second', () async {
      await applier.apply(AudioSessionPolicy.mixWithOthers);
      var seen = 0;
      final sub = applier.becomingNoisy.listen((_) => seen++);
      // Android with focus (or iOS): the broadcast, then the device change.
      port.noisyEvents.add(null);
      port.removedEvents.add({device(AudioDeviceType.wiredHeadphones)});
      expect(seen, 1);
      clock.elapse(noisyWindow);
      // Android without focus: only the device change.
      port.removedEvents.add({device(AudioDeviceType.bluetoothA2dp)});
      expect(seen, 2);
      clock.elapse(const Duration(milliseconds: 999));
      port.noisyEvents.add(null);
      expect(seen, 2);
      clock.elapse(const Duration(seconds: 2));
      // Removing the speaker or an input is no unplug.
      port.removedEvents.add({device(AudioDeviceType.builtInSpeaker)});
      expect(seen, 2);
      port.noisyEvents.add(null);
      expect(seen, 3);
      await sub.cancel();
      expect(port.noisyEvents.hasListener, isFalse);
      expect(port.removedEvents.hasListener, isFalse);
    });

    test('reaches the engine', () async {
      final factory = SoloudAudioEngineFactory(
        soloud: FakeSoloud(),
        session: applier,
      );
      final engine =
          ((await factory.init(AudioProfile.cues)) as Ok<AudioEngine>).value;
      var seen = 0;
      final sub = engine.becomingNoisy.listen((_) => seen++);
      port.removedEvents.add({device(AudioDeviceType.usbAudio)});
      await sub.cancel();
      expect(seen, 1);
      await engine.dispose();
    });
  });
}
