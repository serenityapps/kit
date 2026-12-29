import 'dart:async';

import 'package:audio_service/audio_service.dart' as svc;
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_audio/src/background_playback.dart';
import 'package:serenity_core/serenity_core.dart';

/// An `audio_service` stand-in.
class FakeMediaSessionPort implements MediaSessionPort {
  final List<svc.AudioServiceConfig> opens = [];
  final List<svc.MediaItem> items = [];
  final List<svc.PlaybackState> states = [];
  final presses = StreamController<svc.MediaAction>.broadcast(sync: true);

  /// When set, open fails with it.
  Exception? openError;

  @override
  Future<void> open(svc.AudioServiceConfig config) async {
    opens.add(config);
    final e = openError;
    if (e != null) throw e;
  }

  @override
  void setItem(svc.MediaItem item) => items.add(item);

  @override
  void setState(svc.PlaybackState state) => states.add(state);

  @override
  Stream<svc.MediaAction> get actions => presses.stream;

  Future<void> close() => presses.close();
}

const box = MediaInfo(
  title: 'Box breathing · Breathe in',
  subtitle: '2:10 left',
);
const breatheControls = {
  MediaControl.pause,
  MediaControl.play,
  MediaControl.stop,
};

List<svc.MediaAction> actions(svc.PlaybackState s) => [
  for (final c in s.controls) c.action,
];

void main() {
  late FakeMediaSessionPort port;
  late AudioServiceBackgroundPlayback playback;

  setUp(() {
    port = FakeMediaSessionPort();
    playback = AudioServiceBackgroundPlayback(
      channelName: 'Playback',
      port: port,
    );
  });

  tearDown(() => port.close());

  test('config: named channel, foreground kept while paused, no resume on '
      'a media button after the session', () {
    final c = playback.config;
    expect(c.androidNotificationChannelId, playbackChannelId);
    expect(c.androidNotificationChannelName, 'Playback');
    expect(c.androidNotificationIcon, 'mipmap/ic_launcher');
    expect(c.androidStopForegroundOnPause, isFalse);
    expect(c.androidNotificationOngoing, isFalse);
    expect(c.androidResumeOnClick, isFalse);
    expect(c.androidNotificationClickStartsActivity, isTrue);
    final custom = AudioServiceBackgroundPlayback(
      channelName: 'Lecture',
      notificationIcon: 'drawable/ic_stat',
      port: port,
    );
    expect(custom.config.androidNotificationIcon, 'drawable/ic_stat');
  });

  test('the default port is the audio_service adapter (not opened until '
      'start)', () {
    expect(
      AudioServiceBackgroundPlayback(channelName: 'Playback').isActive,
      isFalse,
    );
  });

  test('start opens audio_service once, shows the item and a playing '
      'state', () async {
    expect(
      await playback.start(box, controls: breatheControls),
      isA<Ok<void>>(),
    );
    expect(playback.isActive, isTrue);
    expect(port.opens.single, same(playback.config));
    expect(port.items.single.id, sessionMediaId);
    expect(port.items.single.title, box.title);
    expect(port.items.single.artist, '2:10 left');
    final s = port.states.single;
    expect(s.playing, isTrue);
    expect(s.processingState, svc.AudioProcessingState.ready);
    expect(actions(s), [svc.MediaAction.pause, svc.MediaAction.stop]);
    expect(s.androidCompactActionIndices, [0, 1]);
    expect(s.systemActions, {
      svc.MediaAction.pause,
      svc.MediaAction.play,
      svc.MediaAction.stop,
      svc.MediaAction.playPause,
    });
    await playback.stop();
    expect(
      await playback.start(box, controls: breatheControls),
      isA<Ok<void>>(),
    );
    expect(port.opens, hasLength(1));
  });

  test('a failed open fails every start, without opening again', () async {
    port.openError = Exception('MainActivity is not an AudioServiceActivity');
    for (var i = 0; i < 2; i++) {
      final r = await playback.start(box, controls: breatheControls);
      expect(
        (r as Error<void>).error,
        isA<BackgroundPlaybackUnavailable>().having(
          (e) => e.toString(),
          'text',
          contains('AudioServiceActivity'),
        ),
      );
    }
    expect(port.opens, hasLength(1));
    expect(port.states, isEmpty);
    expect(playback.isActive, isFalse);
  });

  test('update shows the new text and the play state; the item only when '
      'its text changed', () async {
    await playback.update(box);
    expect(port.states, isEmpty);
    await playback.start(box, controls: breatheControls);
    await playback.update(box.copyWith(playing: false));
    expect(port.items, hasLength(1));
    expect(port.states.last.playing, isFalse);
    expect(actions(port.states.last), [
      svc.MediaAction.play,
      svc.MediaAction.stop,
    ]);
    await playback.update(box.copyWith(subtitle: '2:09 left', playing: false));
    expect(port.items.last.artist, '2:09 left');
    await playback.update(
      box.copyWith(title: 'Box breathing · Hold', subtitle: '2:09 left'),
    );
    expect(port.items, hasLength(3));
    expect(port.items.last.title, 'Box breathing · Hold');
  });

  test('stop ends the session with the idle state, once', () async {
    await playback.start(box, controls: breatheControls);
    await playback.stop();
    await playback.stop();
    expect(port.states.last, same(stoppedState));
    expect(stoppedState.processingState, svc.AudioProcessingState.idle);
    expect(port.states, hasLength(2));
    await playback.update(box);
    expect(port.states, hasLength(2));
    expect(playback.isActive, isFalse);
  });

  test('control presses come through only for started controls while '
      'active', () async {
    final seen = <MediaControl>[];
    playback.controlEvents.listen(seen.add);
    port.presses.add(svc.MediaAction.pause);
    await playback.start(
      box,
      controls: {MediaControl.pause, MediaControl.play, MediaControl.next},
    );
    for (final a in [
      svc.MediaAction.pause,
      svc.MediaAction.play,
      svc.MediaAction.skipToNext,
      svc.MediaAction.skipToPrevious,
      svc.MediaAction.stop,
      svc.MediaAction.seek,
    ]) {
      port.presses.add(a);
    }
    await playback.stop();
    port.presses.add(svc.MediaAction.play);
    await Future<void>.delayed(Duration.zero);
    expect(seen, [MediaControl.pause, MediaControl.play, MediaControl.next]);
  });

  group('playbackStateOf', () {
    test('order: previous, play or pause, next, stop; three in the compact '
        'view', () {
      final all = MediaControl.values.toSet();
      final s = playbackStateOf(box, all, englishControlLabels);
      expect(actions(s), [
        svc.MediaAction.skipToPrevious,
        svc.MediaAction.pause,
        svc.MediaAction.skipToNext,
        svc.MediaAction.stop,
      ]);
      expect(s.androidCompactActionIndices, [0, 1, 2]);
      expect(
        [for (final c in s.controls) c.androidIcon],
        [
          'drawable/audio_service_skip_previous',
          'drawable/audio_service_pause',
          'drawable/audio_service_skip_next',
          'drawable/audio_service_stop',
        ],
      );
      final paused = playbackStateOf(
        box.copyWith(playing: false),
        all,
        englishControlLabels,
      );
      expect(
        paused.controls[1].androidIcon,
        'drawable/audio_service_play_arrow',
      );
      expect(paused.controls[1].label, 'Play');
    });

    test('a toggle the app did not allow is not shown; no playPause without '
        'play or pause', () {
      final s = playbackStateOf(box, {MediaControl.play}, englishControlLabels);
      expect(s.controls, isEmpty);
      expect(s.androidCompactActionIndices, isEmpty);
      expect(s.systemActions, {
        svc.MediaAction.play,
        svc.MediaAction.playPause,
      });
      final stopOnly = playbackStateOf(box, {
        MediaControl.stop,
      }, englishControlLabels);
      expect(stopOnly.systemActions, {svc.MediaAction.stop});
    });

    test("labels are the app's, English where it gives none", () {
      final s = playbackStateOf(
        box,
        {MediaControl.pause, MediaControl.stop},
        {MediaControl.pause: 'Pausar'},
      );
      expect([for (final c in s.controls) c.label], ['Pausar', 'Stop']);
    });
  });

  test('mediaItemOf leaves the artist out for an empty subtitle', () {
    expect(mediaItemOf(const MediaInfo(title: 'Rain')).artist, isNull);
  });

  test('actionOf and controlOf map both ways', () {
    for (final c in MediaControl.values) {
      expect(controlOf(actionOf(c)), c);
    }
    expect(controlOf(svc.MediaAction.fastForward), isNull);
  });

  test('MediaInfo value semantics', () {
    expect(box, box.copyWith());
    expect(box.hashCode, box.copyWith().hashCode);
    expect(box == box.copyWith(playing: false), isFalse);
    expect(box.copyWith(playing: false).toString(), contains('paused'));
    expect(box.toString(), contains('playing'));
    expect(const MediaInfo(title: 'Rain').subtitle, '');
  });
}
