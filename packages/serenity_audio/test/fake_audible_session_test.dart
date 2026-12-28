import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_audio/serenity_audio.dart';
import 'package:serenity_audio/testing.dart';
import 'package:serenity_core/serenity_core.dart';

const info = MediaInfo(title: 'Work · Round 3/8', subtitle: '0:42 left');

void main() {
  group('FakeAudibleSession', () {
    test('records start, update and stop; keptAlive and screenHeld follow '
        'them', () async {
      final s = FakeAudibleSession();
      await s.update(info);
      await s.stop();
      expect(s.updates, isEmpty);
      expect(s.stops, isEmpty);
      expect(s.keptAlive, isFalse);
      expect(s.screenHeld, isFalse);
      final screenOn = ValueNotifier(true);
      final r = await s.start(
        info,
        controls: {MediaControl.pause, MediaControl.play, MediaControl.next},
        keepAlive: true,
        keepScreenOnWhile: screenOn,
      );
      expect(r, isA<Ok<void>>());
      expect(s.running, isTrue);
      expect(s.starts.single.controls, hasLength(3));
      expect(s.starts.single.keepAlive, isTrue);
      expect(s.starts.single.info, info);
      expect(s.keptAlive, isTrue);
      expect(s.screenHeld, isTrue);
      screenOn.value = false;
      expect(s.screenHeld, isFalse);
      final again = await s.start(info, controls: const {});
      expect((again as Error<void>).error, isA<AudibleSessionAlreadyStarted>());
      await s.update(info.copyWith(playing: false));
      expect(s.keptAlive, isFalse);
      expect(s.info?.playing, isFalse);
      expect(s.updates.single.playing, isFalse);
      await s.stop(fade: const Duration(seconds: 1));
      expect(s.stops, [const Duration(seconds: 1)]);
      expect(s.running, isFalse);
      expect(s.info, isNull);
      expect(s.keptAlive, isFalse);
    });

    test('a start without a listenable holds no screen', () async {
      final s = FakeAudibleSession();
      await s.start(info, controls: const {});
      expect(s.screenHeld, isFalse);
      expect(s.keptAlive, isFalse);
    });

    test('emits every event, becomingNoisy included', () async {
      final s = FakeAudibleSession();
      final seen = <SessionEvent>[];
      s.events.listen(seen.add);
      SessionEvent.values.forEach(s.emit);
      expect(seen, SessionEvent.values);
    });

    test('startError fails start', () async {
      final s = FakeAudibleSession()
        ..startError = const BackgroundPlaybackUnavailable('test');
      final r = await s.start(info, controls: const {});
      expect((r as Error<void>).error, isA<BackgroundPlaybackUnavailable>());
      expect(s.running, isFalse);
      expect(s.starts, isEmpty);
    });
  });

  group('FakeBackgroundPlayback', () {
    test('records what it shows; presses pass only for started controls '
        'while shown', () async {
      final b = FakeBackgroundPlayback();
      final seen = <MediaControl>[];
      b.controlEvents.listen(seen.add);
      await b.update(info);
      await b.stop();
      b.press(MediaControl.pause);
      expect(b.calls, isEmpty);
      await b.start(info, controls: {MediaControl.pause});
      b
        ..press(MediaControl.pause)
        ..press(MediaControl.next);
      await b.update(info.copyWith(playing: false));
      await b.stop();
      b.press(MediaControl.pause);
      expect(seen, [MediaControl.pause]);
      expect(b.calls, [
        'start(${info.title}, pause)',
        'update(${info.title}, false)',
        'stop',
      ]);
      expect(b.controls, {MediaControl.pause});
    });

    test('startError fails start', () async {
      final b = FakeBackgroundPlayback()
        ..startError = const BackgroundPlaybackUnavailable('test');
      final r = await b.start(info, controls: const {});
      expect((r as Error<void>).error, isA<BackgroundPlaybackUnavailable>());
      expect(b.info, isNull);
    });
  });
}
