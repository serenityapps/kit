import 'dart:async';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart' as svc;
import 'package:flutter/foundation.dart' show internal;
import 'package:serenity_core/serenity_core.dart';

import 'native/audio_service_port.dart';

/// What the lock screen and the media notification show for a session, and
/// whether it is playing (which of Play and Pause the notification offers).
final class MediaInfo {
  const MediaInfo({
    required this.title,
    this.subtitle = '',
    this.playing = true,
  });

  /// The first line, e.g. "Box breathing · Breathe out".
  final String title;

  /// The second line, e.g. "2:10 left"; empty for none.
  final String subtitle;

  /// Playing (the notification offers Pause) or paused (it offers Play).
  final bool playing;

  /// A copy with the given fields changed.
  MediaInfo copyWith({String? title, String? subtitle, bool? playing}) =>
      MediaInfo(
        title: title ?? this.title,
        subtitle: subtitle ?? this.subtitle,
        playing: playing ?? this.playing,
      );

  @override
  bool operator ==(Object other) =>
      other is MediaInfo &&
      other.title == title &&
      other.subtitle == subtitle &&
      other.playing == playing;

  @override
  int get hashCode => Object.hash(title, subtitle, playing);

  @override
  String toString() =>
      'MediaInfo($title, $subtitle, ${playing ? 'playing' : 'paused'})';
}

/// A button on the lock screen and the media notification, and the matching
/// headset and Bluetooth buttons.
enum MediaControl { play, pause, next, previous, stop }

/// The platform's background media session: on Android a `mediaPlayback`
/// foreground service with its media notification, on iOS the Now Playing
/// info with the remote commands (`serenity.yaml audio.background`, PLATFORM
/// §2.3, §7.2).
///
/// Apps construct the real one ([AudioServiceBackgroundPlayback]) in their
/// dependencies and hand it to `EngineAudibleSession`, which is its only
/// caller (ARC-08): the members are internal to this package, so a call from
/// an app is an analyzer warning (`invalid_use_of_internal_member`), which
/// fails CI.
abstract interface class BackgroundPlayback {
  /// Shows [info] with [controls] and keeps the app running in the
  /// background (Android: starts the foreground service, so call it while
  /// the app is visible). Fails with [BackgroundPlaybackUnavailable] when the
  /// platform session can't start (on Android, a MainActivity that doesn't
  /// extend `AudioServiceActivity`: run `serenity_tool sync` with
  /// `audio.background: true`).
  @internal
  Future<Result<void>> start(
    MediaInfo info, {
    required Set<MediaControl> controls,
  });

  /// Shows [info]; nothing before [start] or after [stop].
  @internal
  Future<void> update(MediaInfo info);

  /// Removes the notification and the Now Playing info and lets the app be
  /// suspended again (Android: the foreground service stops).
  @internal
  Future<void> stop();

  /// Presses of the [start]ed controls (lock screen, notification, headset);
  /// presses of other controls are dropped.
  @internal
  Stream<MediaControl> get controlEvents;
}

/// The platform media session didn't start.
final class BackgroundPlaybackUnavailable implements Exception {
  const BackgroundPlaybackUnavailable(this.message);

  final String message;

  @override
  String toString() => 'BackgroundPlaybackUnavailable: $message';
}

/// The calls [AudioServiceBackgroundPlayback] makes on `audio_service`; the
/// adapter in `native/` forwards them (PLATFORM §2 port rule).
abstract interface class MediaSessionPort {
  /// `AudioService.init` with this port as the handler; once per process.
  Future<void> open(svc.AudioServiceConfig config);
  void setItem(svc.MediaItem item);
  void setState(svc.PlaybackState state);

  /// The handler's play, pause, stop, skip-to-next and skip-to-previous
  /// calls.
  Stream<svc.MediaAction> get actions;
}

/// The notification channel of the media notification (Android); the name
/// the user sees is the app's localized `channelName`.
const playbackChannelId = 'serenity_playback';

/// The id of the one media item a session shows.
const sessionMediaId = 'serenity_session';

/// The controls' labels (content descriptions) when an app passes none.
const englishControlLabels = {
  MediaControl.play: 'Play',
  MediaControl.pause: 'Pause',
  MediaControl.next: 'Next',
  MediaControl.previous: 'Previous',
  MediaControl.stop: 'Stop',
};

/// [BackgroundPlayback] on `audio_service` 0.18.19.
///
/// Make one per process, in the app's dependencies. Android: the foreground
/// service stays up while paused (`androidStopForegroundOnPause: false`), so
/// Play from the notification or after an interruption never has to start a
/// foreground service from the background, which Android 12+ may refuse; the
/// session ends with [stop]. The media notification is exempt from Android
/// 13's notification permission, so none is asked. Art is never set: with an
/// http art URI, `audio_service` would download it (`policy.yaml
/// banned_entry_points`).
class AudioServiceBackgroundPlayback implements BackgroundPlayback {
  AudioServiceBackgroundPlayback({
    required String channelName,
    String notificationIcon = 'mipmap/ic_launcher',
    Map<MediaControl, String> labels = englishControlLabels,
    MediaSessionPort? port,
  }) : config = svc.AudioServiceConfig(
         androidNotificationChannelId: playbackChannelId,
         androidNotificationChannelName: channelName,
         androidNotificationIcon: notificationIcon,
         androidStopForegroundOnPause: false,
         androidResumeOnClick: false,
       ),
       _labels = labels,
       _port = port ?? AudioServicePort();

  /// What `AudioService.init` gets: [channelName] for the notification
  /// channel the user sees in the system settings, [notificationIcon] for the
  /// status bar (a monochrome drawable when the app has one).
  final svc.AudioServiceConfig config;
  final Map<MediaControl, String> _labels;
  final MediaSessionPort _port;
  Future<void>? _opened;
  Set<MediaControl> _controls = const {};
  MediaInfo? _info;

  /// Whether a session is shown ([start] without [stop]).
  bool get isActive => _info != null;

  @internal
  @override
  Future<Result<void>> start(
    MediaInfo info, {
    required Set<MediaControl> controls,
  }) async {
    try {
      // A failed init stays failed: audio_service allows one per process.
      await (_opened ??= _port.open(config));
    } on Exception catch (e, s) {
      Log.warn('Background playback did not start', e, s);
      return Result.error(BackgroundPlaybackUnavailable('$e'), s);
    }
    _controls = {...controls};
    _info = info;
    _port
      ..setItem(mediaItemOf(info))
      ..setState(playbackStateOf(info, _controls, _labels));
    return const Result.ok(null);
  }

  @internal
  @override
  Future<void> update(MediaInfo info) async {
    final shown = _info;
    if (shown == null) return;
    _info = info;
    if (info.title != shown.title || info.subtitle != shown.subtitle) {
      _port.setItem(mediaItemOf(info));
    }
    _port.setState(playbackStateOf(info, _controls, _labels));
  }

  @internal
  @override
  Future<void> stop() async {
    if (_info == null) return;
    _info = null;
    _controls = const {};
    _port.setState(stoppedState);
  }

  @internal
  @override
  Stream<MediaControl> get controlEvents => _port.actions
      .map(controlOf)
      .where((c) => c != null && isActive && _controls.contains(c))
      .cast<MediaControl>();
}

/// The media item that shows [info].
svc.MediaItem mediaItemOf(MediaInfo info) => svc.MediaItem(
  id: sessionMediaId,
  title: info.title,
  artist: info.subtitle.isEmpty ? null : info.subtitle,
);

/// Play and Pause, one at a time as [MediaInfo.playing] says, between
/// Previous and Next, then Stop; the first three go in Android's compact
/// view. Every allowed action also answers headset and Bluetooth buttons.
svc.PlaybackState playbackStateOf(
  MediaInfo info,
  Set<MediaControl> controls,
  Map<MediaControl, String> labels,
) {
  svc.MediaControl button(MediaControl c) => svc.MediaControl(
    androidIcon: 'drawable/audio_service_${_icons[c]}',
    label: labels[c] ?? englishControlLabels[c]!,
    action: actionOf(c),
  );
  final toggle = info.playing ? MediaControl.pause : MediaControl.play;
  final shown = [
    if (controls.contains(MediaControl.previous)) button(MediaControl.previous),
    if (controls.contains(toggle)) button(toggle),
    if (controls.contains(MediaControl.next)) button(MediaControl.next),
    if (controls.contains(MediaControl.stop)) button(MediaControl.stop),
  ];
  return svc.PlaybackState(
    controls: shown,
    systemActions: {
      for (final c in controls) actionOf(c),
      if (controls.contains(MediaControl.play) ||
          controls.contains(MediaControl.pause))
        svc.MediaAction.playPause,
    },
    androidCompactActionIndices: [
      for (var i = 0; i < math.min(3, shown.length); i++) i,
    ],
    processingState: svc.AudioProcessingState.ready,
    playing: info.playing,
  );
}

const _icons = {
  MediaControl.play: 'play_arrow',
  MediaControl.pause: 'pause',
  MediaControl.next: 'skip_next',
  MediaControl.previous: 'skip_previous',
  MediaControl.stop: 'stop',
};

/// The state that ends the session: `audio_service` stops the service and
/// removes the notification when the processing state turns idle.
final stoppedState = svc.PlaybackState();

/// The `audio_service` action of [c].
svc.MediaAction actionOf(MediaControl c) => switch (c) {
  MediaControl.play => svc.MediaAction.play,
  MediaControl.pause => svc.MediaAction.pause,
  MediaControl.next => svc.MediaAction.skipToNext,
  MediaControl.previous => svc.MediaAction.skipToPrevious,
  MediaControl.stop => svc.MediaAction.stop,
};

/// The control of [action]; null for actions sessions don't offer.
MediaControl? controlOf(svc.MediaAction action) => switch (action) {
  svc.MediaAction.play => MediaControl.play,
  svc.MediaAction.pause => MediaControl.pause,
  svc.MediaAction.skipToNext => MediaControl.next,
  svc.MediaAction.skipToPrevious => MediaControl.previous,
  svc.MediaAction.stop => MediaControl.stop,
  _ => null,
};
