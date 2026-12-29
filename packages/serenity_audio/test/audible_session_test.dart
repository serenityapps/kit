import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_audio/serenity_audio.dart';
import 'package:serenity_audio/src/audible_session.dart' show eventOf;
import 'package:serenity_audio/testing.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';
import 'package:serenity_time/testing.dart';

const second = Duration(seconds: 1);
const box = MediaInfo(
  title: 'Box breathing · Breathe in',
  subtitle: '2:10 left',
);
const controls = {MediaControl.pause, MediaControl.play, MediaControl.stop};

void main() {
  late FakeClock clock;
  late FakeAudioEngine engine;
  late FakeBackgroundPlayback background;
  late FakeScreenAwake screen;
  late EngineAudibleSession session;
  late List<SessionEvent> events;

  setUp(() {
    clock = FakeClock();
    engine = FakeAudioEngine(profile: AudioProfile.cues, clock: clock);
    background = FakeBackgroundPlayback();
    screen = FakeScreenAwake();
    session = EngineAudibleSession(
      engine,
      background: background,
      screen: screen,
      clock: clock,
    );
    events = [];
    session.events.listen(events.add);
  });

  Future<void> start({
    MediaInfo info = box,
    bool keepAlive = true,
    ValueListenable<bool>? screenOn,
  }) async {
    final r = await session.start(
      info,
      controls: controls,
      keepAlive: keepAlive,
      keepScreenOnWhile: screenOn,
    );
    expect(r, isA<Ok<void>>());
  }

  group('start', () {
    test('shows the session, keeps the engine rendering and the screen on '
        'while asked', () async {
      final screenOn = ValueNotifier(true);
      await start(screenOn: screenOn);
      expect(session.isRunning, isTrue);
      expect(background.calls, ['start(${box.title}, pause|play|stop)']);
      expect(background.info, box);
      expect(engine.keepAliveCalls, [true]);
      expect(screen.isOn, isTrue);
      screenOn.value = false;
      expect(screen.isOn, isFalse);
    });

    test('without keepAlive the engine is never kept alive; without a '
        'listenable the screen is left alone', () async {
      await start(keepAlive: false);
      await session.update(box.copyWith(playing: false));
      await session.update(box);
      await session.stop();
      expect(engine.keepAliveCalls, isEmpty);
      expect(screen.isOn, isFalse);
    });

    test('a second start while running fails and changes nothing', () async {
      await start();
      final r = await session.start(box, controls: const {});
      expect((r as Error<void>).error, isA<AudibleSessionAlreadyStarted>());
      expect(
        const AudibleSessionAlreadyStarted().toString(),
        'AudibleSessionAlreadyStarted',
      );
      expect(background.calls, hasLength(1));
    });

    test('when the media session does not start, nothing is held and the '
        'error is returned', () async {
      background.startError = const BackgroundPlaybackUnavailable('no');
      final r = await session.start(
        box,
        controls: controls,
        keepAlive: true,
        keepScreenOnWhile: ValueNotifier(true),
      );
      expect((r as Error<void>).error, isA<BackgroundPlaybackUnavailable>());
      expect(session.isRunning, isFalse);
      expect(engine.keepAliveCalls, isEmpty);
      expect(screen.isOn, isFalse);
      engine.becomeNoisy();
      expect(events, isEmpty);
      background.startError = null;
      await start();
      expect(session.isRunning, isTrue);
    });
  });

  group('keepAlive follows playing (PLATFORM §7.2)', () {
    test('paused lets the engine idle; playing again keeps it '
        'rendering', () async {
      await start(info: box.copyWith(playing: false));
      expect(engine.keepAliveCalls, isEmpty);
      await session.update(box);
      await session.update(box.copyWith(subtitle: '2:09 left'));
      await session.update(box.copyWith(playing: false));
      expect(engine.keepAliveCalls, [true, false]);
      expect(background.calls.last, 'update(${box.title}, false)');
    });

    test('update before start does nothing', () async {
      await session.update(box);
      expect(background.calls, isEmpty);
      expect(engine.keepAliveCalls, isEmpty);
    });
  });

  group('events', () {
    test('control presses map one to one', () async {
      await session.start(
        box,
        controls: MediaControl.values.toSet(),
        keepAlive: true,
      );
      MediaControl.values.forEach(background.press);
      expect(events, [
        SessionEvent.play,
        SessionEvent.pause,
        SessionEvent.next,
        SessionEvent.previous,
        SessionEvent.stop,
      ]);
      for (final c in MediaControl.values) {
        expect(eventOf(c).name, c.name);
      }
    });

    test('interruptions: began is interrupted, a resumable end is resumable; '
        'ducking and an end of unknown length say nothing', () async {
      await start();
      engine
        ..interrupt(
          const AudioInterruption(
            phase: InterruptionPhase.began,
            duckOnly: true,
          ),
        )
        ..interrupt(const AudioInterruption(phase: InterruptionPhase.began))
        ..interrupt(const AudioInterruption(phase: InterruptionPhase.ended))
        ..interrupt(
          const AudioInterruption(
            phase: InterruptionPhase.ended,
            shouldResume: true,
          ),
        );
      expect(events, [SessionEvent.interrupted, SessionEvent.resumable]);
    });

    test('unplugged headphones: becomingNoisy (round 3b)', () async {
      engine.becomeNoisy();
      expect(events, isEmpty);
      await start();
      engine.becomeNoisy();
      expect(events, [SessionEvent.becomingNoisy]);
      await session.stop();
      engine.becomeNoisy();
      background.press(MediaControl.pause);
      expect(events, [SessionEvent.becomingNoisy]);
    });
  });

  group('stop', () {
    test('without a fade: releases everything at once and leaves the '
        'voices to the app', () async {
      final screenOn = ValueNotifier(true);
      await start(screenOn: screenOn);
      await session.stop();
      expect(session.isRunning, isFalse);
      expect(engine.keepAliveCalls, [true, false]);
      expect(background.calls.last, 'stop');
      expect(background.info, isNull);
      expect(screen.isOn, isFalse);
      expect(engine.stopAllCalls, isEmpty);
      await session.stop();
      expect(background.calls.where((c) => c == 'stop'), hasLength(1));
    });

    test('with a fade: voices fade and stop while the session holds; then '
        'it is released, and a second stop joins the first', () async {
      final s = ((await engine.loadAsset('noise.wav')) as Ok<Sound>).value;
      final loop = engine.play(s, loop: true);
      await start(screenOn: ValueNotifier(true));
      var done = false;
      final stopped = session.stop(fade: second).then((_) => done = true);
      final again = session.stop();
      expect(engine.stopAllCalls, [second]);
      expect(engine.startOf(loop)!.stopped, isTrue);
      await session.update(box.copyWith(playing: false));
      engine.becomeNoisy();
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      expect(engine.keptAlive, isTrue);
      expect(background.info, box);
      expect(screen.isOn, isTrue);
      expect(events, isEmpty);
      clock.elapse(const Duration(milliseconds: 999));
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      clock.elapse(const Duration(milliseconds: 1));
      await stopped;
      await again;
      expect(engine.keptAlive, isFalse);
      expect(background.info, isNull);
      expect(screen.isOn, isFalse);
      expect(session.isRunning, isFalse);
    });

    test('a start during the fade ends the old session first', () async {
      await start();
      final stopped = session.stop(fade: second);
      await start(info: box.copyWith(title: 'Again'));
      await stopped;
      expect(background.calls, [
        'start(${box.title}, pause|play|stop)',
        'stop',
        'start(Again, pause|play|stop)',
      ]);
      expect(engine.keepAliveCalls, [true, false, true]);
      clock.elapse(second);
      await Future<void>.delayed(Duration.zero);
      expect(session.isRunning, isTrue);
      expect(background.info?.title, 'Again');
    });

    test('stop before start does nothing', () async {
      await session.stop(fade: second);
      expect(engine.stopAllCalls, isEmpty);
      expect(background.calls, isEmpty);
    });
  });
}
