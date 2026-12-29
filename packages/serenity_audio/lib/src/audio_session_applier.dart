import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:serenity_core/serenity_core.dart';

import 'audio_engine.dart';
import 'native/audio_session_port.dart';
import 'noisy.dart';

/// The calls [AudioSessionApplier] makes on `audio_session`.
abstract interface class SessionPort {
  Future<void> configure(AudioSessionConfiguration configuration);

  /// Activates or releases the session; on Android, [gain] overrides the
  /// configured focus request.
  Future<bool> setActive(bool active, {AndroidAudioFocusGainType? gain});
  Stream<AudioInterruptionEvent> get interruptions;

  /// `audio_session`'s becoming-noisy stream.
  Stream<void> get becomingNoisy;

  /// The devices each change removed (`audio_session`'s device changes).
  Stream<Set<AudioDevice>> get devicesRemoved;
}

/// One unplug reaches [AudioSessionApplier.becomingNoisy] through both the
/// broadcast (or the iOS route change) and the device change; a second event
/// within this window is the same unplug.
const noisyWindow = Duration(seconds: 1);

/// What `audio_session` is told for each [AudioSessionPolicy] (PLATFORM
/// §2.3, SE-10). iOS: category, options and mode; Android: the attributes
/// of the focus request.
AudioSessionConfiguration sessionConfiguration(AudioSessionPolicy policy) {
  const media = AndroidAudioAttributes(
    contentType: AndroidAudioContentType.music,
    usage: AndroidAudioUsage.media,
  );
  const notify = AVAudioSessionSetActiveOptions.notifyOthersOnDeactivation;
  return switch (policy) {
    AudioSessionPolicy.playback => const AudioSessionConfiguration(
      avAudioSessionCategory: AVAudioSessionCategory.playback,
      avAudioSessionMode: AVAudioSessionMode.defaultMode,
      avAudioSessionSetActiveOptions: notify,
      androidAudioAttributes: media,
      androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
    ),
    AudioSessionPolicy.mixWithOthers => const AudioSessionConfiguration(
      avAudioSessionCategory: AVAudioSessionCategory.playback,
      avAudioSessionCategoryOptions:
          AVAudioSessionCategoryOptions.mixWithOthers,
      avAudioSessionMode: AVAudioSessionMode.defaultMode,
      avAudioSessionSetActiveOptions: notify,
      androidAudioAttributes: media,
    ),
    AudioSessionPolicy.measure => const AudioSessionConfiguration(
      avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
      avAudioSessionCategoryOptions:
          AVAudioSessionCategoryOptions.defaultToSpeaker,
      avAudioSessionMode: AVAudioSessionMode.measurement,
      avAudioSessionSetActiveOptions: notify,
      androidAudioAttributes: media,
    ),
    AudioSessionPolicy.record => AudioSessionConfiguration(
      avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
      avAudioSessionCategoryOptions:
          AVAudioSessionCategoryOptions.allowBluetooth |
          AVAudioSessionCategoryOptions.defaultToSpeaker,
      avAudioSessionMode: AVAudioSessionMode.defaultMode,
      avAudioSessionSetActiveOptions: notify,
      androidAudioAttributes: media,
    ),
  };
}

/// Applies an [AudioSessionPolicy] to the platform audio session and reports
/// its interruptions. On iOS every policy activates the `AVAudioSession`. On
/// Android only [AudioSessionPolicy.playback] requests audio focus (gain),
/// so mixing and microphone policies never pause other apps' audio;
/// [duckOthersDuring] asks other apps to play quieter for a while.
class AudioSessionApplier {
  AudioSessionApplier({
    Future<SessionPort> Function() open = AudioSessionPort.open,
    Clock clock = const SystemClock(),
  }) : _open = open,
       _clock = clock;

  final Future<SessionPort> Function() _open;
  final Clock _clock;
  SessionPort? _port;
  bool _active = false;
  AudioSessionPolicy? _policy;
  Stopwatch? _watch;
  Timer? _duckEnd;
  Duration _duckUntil = Duration.zero;
  bool _ducking = false;

  /// Configures the session for [policy] and activates it as described on
  /// the class. Fails with [AudioEngineUnavailable] when the platform refuses
  /// (another app holds the audio, a call is in progress).
  Future<Result<void>> apply(AudioSessionPolicy policy) async {
    try {
      final port = _port ??= await _open();
      await port.configure(sessionConfiguration(policy));
      _policy = policy;
      final activate =
          policy == AudioSessionPolicy.playback ||
          defaultTargetPlatform == TargetPlatform.iOS;
      if (!activate) {
        // Android, moving off playback: give the focus back.
        if (_active) await port.setActive(false);
        _active = false;
        return const Result.ok(null);
      }
      if (!await port.setActive(true)) {
        return const Result.error(
          AudioEngineUnavailable('the audio session was not activated'),
        );
      }
      _active = true;
      return const Result.ok(null);
    } on Exception catch (e, s) {
      Log.warn('Audio session not applied', e, s);
      return Result.error(AudioEngineUnavailable('$e'), s);
    }
  }

  /// Lowers other apps' audio for [d], then lets it back up (PLATFORM §2.3,
  /// interval-timer F11). Android, while the applied policy mixes with
  /// other audio: transient may-duck focus, abandoned when [d] has passed
  /// since the latest call that extended it. Does nothing on iOS (until the
  /// INT-0 spike, risk R3), under [AudioSessionPolicy.playback] (it already
  /// holds focus), before [apply], or for a [d] that isn't positive.
  Future<void> duckOthersDuring(Duration d) async {
    final port = _port;
    if (port == null ||
        d <= Duration.zero ||
        _policy == AudioSessionPolicy.playback ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    final watch = _watch ??= _clock.stopwatch()..start();
    final until = watch.elapsed + d;
    if (until <= _duckUntil) return;
    _duckUntil = until;
    _duckEnd?.cancel();
    _duckEnd = _clock.timer(until - watch.elapsed, _endDuck);
    if (_ducking) return;
    _ducking = true;
    await _inOrder(() async {
      try {
        if (!await port.setActive(true, gain: _mayDuck)) {
          Log.warn('Other audio was not lowered: focus refused');
        }
      } on Exception catch (e, s) {
        Log.warn('Other audio was not lowered', e, s);
      }
    });
  }

  static const _mayDuck = AndroidAudioFocusGainType.gainTransientMayDuck;

  /// Focus requests and releases run one after the other, so a short duck
  /// can't release before its request has finished.
  Future<void> _focusSteps = Future.value();

  Future<void> _inOrder(Future<void> Function() step) =>
      _focusSteps = _focusSteps.then((_) => step());

  void _endDuck() {
    _duckEnd = null;
    unawaited(_unduck());
  }

  Future<void> _unduck() async {
    if (!_ducking) return;
    _ducking = false;
    final port = _port!;
    await _inOrder(() async {
      try {
        await port.setActive(false);
      } on Exception catch (e, s) {
        Log.warn('Other audio was not let back up', e, s);
      }
    });
  }

  /// Deactivates the session if [apply] activated it, so other apps' audio
  /// resumes (iOS: `notifyOthersOnDeactivation`; Android: focus abandoned),
  /// and ends a [duckOthersDuring] early.
  Future<void> release() async {
    _duckEnd?.cancel();
    _duckEnd = null;
    _duckUntil = Duration.zero;
    _watch = null;
    await _unduck();
    final port = _port;
    if (port == null || !_active) return;
    _active = false;
    try {
      await port.setActive(false);
    } on Exception catch (e, s) {
      Log.warn('Audio session not released', e, s);
    }
  }

  /// The session's interruptions, as [AudioInterruption]s. Empty until
  /// [apply] has opened the session.
  Stream<AudioInterruption> get interruptions {
    final port = _port;
    if (port == null) return const Stream.empty();
    return port.interruptions.map(interruptionFrom);
  }

  /// Headphones went away (see `AudioEngine.becomingNoisy`): the port's
  /// becoming-noisy events and removals of a headphone output, merged, at
  /// most one per [noisyWindow]. Empty until [apply] has opened the session.
  Stream<void> get becomingNoisy {
    final port = _port;
    if (port == null) return const Stream.empty();
    return Stream<void>.multi((out) {
      Stopwatch? since;
      void emit() {
        final last = since;
        if (last != null && last.elapsed < noisyWindow) return;
        since = _clock.stopwatch()..start();
        out.addSync(null);
      }

      final subscriptions = [
        port.becomingNoisy.listen((_) => emit()),
        port.devicesRemoved.where(headphonesRemoved).listen((_) => emit()),
      ];
      out.onCancel = () async {
        for (final s in subscriptions) {
          await s.cancel();
        }
      };
    });
  }
}

/// [event] as an [AudioInterruption]: at the end, playback may resume unless
/// the interruption was of unknown length (`audio_session`'s `unknown`).
AudioInterruption interruptionFrom(AudioInterruptionEvent event) =>
    AudioInterruption(
      phase: event.begin ? InterruptionPhase.began : InterruptionPhase.ended,
      duckOnly: event.type == AudioInterruptionType.duck,
      shouldResume: !event.begin && event.type != AudioInterruptionType.unknown,
    );
