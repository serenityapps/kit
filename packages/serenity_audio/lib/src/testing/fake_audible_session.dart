import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:serenity_core/serenity_core.dart';

import '../audible_session.dart';
import '../background_playback.dart';

/// One [AudibleSession.start] call on a [FakeAudibleSession].
final class FakeSessionStart {
  const FakeSessionStart({
    required this.info,
    required this.controls,
    required this.keepAlive,
    this.keepScreenOnWhile,
  });

  final MediaInfo info;
  final Set<MediaControl> controls;
  final bool keepAlive;
  final ValueListenable<bool>? keepScreenOnWhile;
}

/// An [AudibleSession] for app tests: records [starts], [updates] and
/// [stops], and lets the test [emit] every [SessionEvent], becoming-noisy
/// included (PLATFORM §2.3). [start] fails with [startError] when set, and
/// with [AudibleSessionAlreadyStarted] while running, like the real one.
class FakeAudibleSession implements AudibleSession {
  final _events = StreamController<SessionEvent>.broadcast(sync: true);

  /// When set, [start] fails with it (as if the media session refused).
  Exception? startError;

  /// Every successful [start], oldest first.
  final List<FakeSessionStart> starts = [];

  /// Every [update] while running, oldest first.
  final List<MediaInfo> updates = [];

  /// The fade of every [stop] that ended a session, oldest first.
  final List<Duration> stops = [];

  /// Whether a session runs.
  bool running = false;

  /// What the lock screen shows now; null when no session runs.
  MediaInfo? info;

  /// Whether the engine would be kept rendering now: started with
  /// `keepAlive` and playing.
  bool get keptAlive =>
      running && starts.last.keepAlive && (info?.playing ?? false);

  /// Whether the screen is held on now.
  bool get screenHeld =>
      running && (starts.last.keepScreenOnWhile?.value ?? false);

  /// Sends [event] to [events] listeners.
  void emit(SessionEvent event) => _events.add(event);

  @override
  Stream<SessionEvent> get events => _events.stream;

  @override
  Future<Result<void>> start(
    MediaInfo info, {
    required Set<MediaControl> controls,
    bool keepAlive = false,
    ValueListenable<bool>? keepScreenOnWhile,
  }) async {
    final error = startError;
    if (error != null) return Result.error(error);
    if (running) return const Result.error(AudibleSessionAlreadyStarted());
    starts.add(
      FakeSessionStart(
        info: info,
        controls: {...controls},
        keepAlive: keepAlive,
        keepScreenOnWhile: keepScreenOnWhile,
      ),
    );
    running = true;
    this.info = info;
    return const Result.ok(null);
  }

  @override
  Future<void> update(MediaInfo info) async {
    if (!running) return;
    updates.add(info);
    this.info = info;
  }

  @override
  Future<void> stop({Duration fade = Duration.zero}) async {
    if (!running) return;
    stops.add(fade);
    running = false;
    info = null;
  }
}
