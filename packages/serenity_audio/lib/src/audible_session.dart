import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:serenity_core/serenity_core.dart';

import 'audio_engine.dart';
import 'background_playback.dart';

/// What happens to a running [AudibleSession], for the app to act on.
enum SessionEvent {
  /// Play pressed (lock screen, notification, headset).
  play,

  /// Pause pressed.
  pause,

  /// Next pressed.
  next,

  /// Previous pressed.
  previous,

  /// Stop pressed.
  stop,

  /// A call, an alarm or another app took the audio.
  interrupted,

  /// That interruption ended and the system says playback may resume.
  resumable,

  /// Headphones went away, so sound would now come out of the speaker
  /// (round 3b, audio request 1). Each app decides: ignore (interval-timer),
  /// pause (breathe, white-noise) or stop (metronome).
  becomingNoisy,
}

/// The audible background session of an app that plays sound with the
/// screen off: interval-timer, metronome, white-noise, breathe (PLATFORM
/// §2.3, DECISIONS-round1 #12, ARC-08).
///
/// It is the only caller of `AudioEngine.keepAlive` and of
/// [BackgroundPlayback], so PLATFORM §7.2's rule lives in one place: the
/// audio device keeps rendering only while a session with audible output is
/// playing, never to keep an app alive otherwise. Injected through the app's
/// dependencies; `FakeAudibleSession` in `package:serenity_audio/testing.dart`
/// stands in for it in tests.
abstract interface class AudibleSession {
  /// Starts the background session (Android: the `mediaPlayback` foreground
  /// service, so call it while the app is visible) showing [info] with
  /// [controls]. With [keepAlive], the engine keeps rendering silence
  /// between sounds while [MediaInfo.playing] is true, so cues stay on time
  /// with the screen off. While [keepScreenOnWhile] is true the screen stays
  /// on. Fails with [AudibleSessionAlreadyStarted] while one runs, or with
  /// [BackgroundPlaybackUnavailable]; then nothing is held, and the app
  /// keeps the screen on itself (breathe F10, interval-timer §5).
  Future<Result<void>> start(
    MediaInfo info, {
    required Set<MediaControl> controls,
    bool keepAlive = false,
    ValueListenable<bool>? keepScreenOnWhile,
  });

  /// Shows [info]. Pausing ([MediaInfo.playing] false) lets the engine idle;
  /// playing again keeps it rendering, when the session was started with
  /// `keepAlive`.
  Future<void> update(MediaInfo info);

  /// Control presses, interruptions and unplugged headphones while the
  /// session runs.
  Stream<SessionEvent> get events;

  /// Ends the session. With [fade], every voice of the engine fades to
  /// silence over it and stops while the session holds (foreground service,
  /// engine rendering), so the fade is heard with the screen off; without,
  /// voices are left to the app (a last cue rings out). Completes once
  /// everything is released; a second call joins the first.
  Future<void> stop({Duration fade = Duration.zero});
}

/// [AudibleSession.start] while a session runs.
final class AudibleSessionAlreadyStarted implements Exception {
  const AudibleSessionAlreadyStarted();

  @override
  String toString() => 'AudibleSessionAlreadyStarted';
}

/// The real [AudibleSession], on an open [AudioEngine] and the platform's
/// [BackgroundPlayback] (`AudioServiceBackgroundPlayback`), with core's
/// [ScreenAwake]. The stop fade runs on [clock].
class EngineAudibleSession implements AudibleSession {
  EngineAudibleSession(
    this._engine, {
    required BackgroundPlayback background,
    required ScreenAwake screen,
    Clock clock = const SystemClock(),
  }) : _background = background,
       _screen = screen,
       _clock = clock;

  final AudioEngine _engine;
  final BackgroundPlayback _background;
  final ScreenAwake _screen;
  final Clock _clock;
  final _events = StreamController<SessionEvent>.broadcast(sync: true);
  final List<StreamSubscription<Object?>> _subscriptions = [];
  ScreenAwakeHold? _hold;
  bool _running = false;
  bool _keepAlive = false;
  bool _alive = false;
  Timer? _fadeEnd;
  Completer<void>? _stopping;

  /// Whether a session runs (started, and not yet fully stopped).
  bool get isRunning => _running;

  @override
  Stream<SessionEvent> get events => _events.stream;

  @override
  Future<Result<void>> start(
    MediaInfo info, {
    required Set<MediaControl> controls,
    bool keepAlive = false,
    ValueListenable<bool>? keepScreenOnWhile,
  }) async {
    if (_stopping != null) await _finishStop();
    if (_running) return const Result.error(AudibleSessionAlreadyStarted());
    _running = true;
    final started = await _background.start(info, controls: controls);
    if (started case Error(:final error, :final stackTrace)) {
      _running = false;
      return Result.error(error, stackTrace);
    }
    _keepAlive = keepAlive;
    _setAlive(info.playing);
    if (keepScreenOnWhile != null) {
      _hold = _screen.keepOnWhile(keepScreenOnWhile);
    }
    _subscriptions.addAll([
      _background.controlEvents.listen((c) => _events.add(eventOf(c))),
      _engine.interruptions.listen(_interruption),
      _engine.becomingNoisy.listen(
        (_) => _events.add(SessionEvent.becomingNoisy),
      ),
    ]);
    return const Result.ok(null);
  }

  void _interruption(AudioInterruption i) {
    if (i.phase == InterruptionPhase.began && !i.duckOnly) {
      _events.add(SessionEvent.interrupted);
    } else if (i.phase == InterruptionPhase.ended && i.shouldResume) {
      _events.add(SessionEvent.resumable);
    }
  }

  /// keepAlive follows the playing state, only for a session started with
  /// it (PLATFORM §7.2).
  void _setAlive(bool playing) {
    final alive = _keepAlive && playing;
    if (alive == _alive) return;
    _alive = alive;
    _engine.keepAlive(alive);
  }

  @override
  Future<void> update(MediaInfo info) async {
    if (!_running || _stopping != null) return;
    _setAlive(info.playing);
    await _background.update(info);
  }

  @override
  Future<void> stop({Duration fade = Duration.zero}) async {
    if (!_running) return;
    final stopping = _stopping;
    if (stopping != null) return stopping.future;
    final done = _stopping = Completer<void>();
    final subscriptions = [..._subscriptions];
    _subscriptions.clear();
    final fading = fade > Duration.zero;
    if (fading) {
      _engine.stopAll(fade: fade);
      _fadeEnd = _clock.timer(fade, () => unawaited(_finishStop()));
    }
    // Every subscription stops now: no event reaches the app after stop.
    await Future.wait([for (final s in subscriptions) s.cancel()]);
    if (!fading) await _finishStop();
    return done.future;
  }

  /// Releases everything the session holds; a pending fade ends now.
  Future<void> _finishStop() async {
    final done = _stopping;
    if (done == null || done.isCompleted) return;
    _fadeEnd?.cancel();
    _fadeEnd = null;
    _setAlive(false);
    _keepAlive = false;
    _hold?.dispose();
    _hold = null;
    await _background.stop();
    _running = false;
    _stopping = null;
    done.complete();
  }
}

/// The session event of a pressed [control].
SessionEvent eventOf(MediaControl control) => switch (control) {
  MediaControl.play => SessionEvent.play,
  MediaControl.pause => SessionEvent.pause,
  MediaControl.next => SessionEvent.next,
  MediaControl.previous => SessionEvent.previous,
  MediaControl.stop => SessionEvent.stop,
};
