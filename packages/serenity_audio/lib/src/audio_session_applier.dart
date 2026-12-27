import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:serenity_core/serenity_core.dart';

import 'audio_engine.dart';
import 'native/audio_session_port.dart';

/// The calls [AudioSessionApplier] makes on `audio_session`.
abstract interface class SessionPort {
  Future<void> configure(AudioSessionConfiguration configuration);
  Future<bool> setActive(bool active);
  Stream<AudioInterruptionEvent> get interruptions;
}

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
/// so mixing and microphone policies never pause other apps' audio.
class AudioSessionApplier {
  AudioSessionApplier({
    Future<SessionPort> Function() open = AudioSessionPort.open,
  }) : _open = open;

  final Future<SessionPort> Function() _open;
  SessionPort? _port;
  bool _active = false;

  /// Configures the session for [policy] and activates it as described on
  /// the class. Fails with [AudioEngineUnavailable] when the platform refuses
  /// (another app holds the audio, a call is in progress).
  Future<Result<void>> apply(AudioSessionPolicy policy) async {
    try {
      final port = _port ??= await _open();
      await port.configure(sessionConfiguration(policy));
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

  /// Deactivates the session if [apply] activated it, so other apps' audio
  /// resumes (iOS: `notifyOthersOnDeactivation`; Android: focus abandoned).
  Future<void> release() async {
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
}

/// [event] as an [AudioInterruption]: at the end, playback may resume unless
/// the interruption was of unknown length (`audio_session`'s `unknown`).
AudioInterruption interruptionFrom(AudioInterruptionEvent event) =>
    AudioInterruption(
      phase: event.begin ? InterruptionPhase.began : InterruptionPhase.ended,
      duckOnly: event.type == AudioInterruptionType.duck,
      shouldResume: !event.begin && event.type != AudioInterruptionType.unknown,
    );
