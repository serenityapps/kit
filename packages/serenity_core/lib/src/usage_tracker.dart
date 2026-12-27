import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:serenity_time/serenity_time.dart';

import 'supporter/support_prompt_policy.dart';

/// Counts sessions and foreground time for [SupportPromptPolicy].
///
/// A session is a cold start ([start]) or a return to the foreground after
/// at least [newSessionAfter] in the background. Only time with the app
/// resumed counts as use; background time never does.
class UsageTracker with WidgetsBindingObserver {
  UsageTracker(
    this._policy, {
    Clock clock = const SystemClock(),
    this.newSessionAfter = const Duration(minutes: 30),
  }) : _clock = clock;

  final SupportPromptPolicy _policy;
  final Clock _clock;
  final Duration newSessionAfter;
  DateTime? _resumedAt;
  DateTime? _leftAt;

  /// Writes run one after another, so a quick pause and resume can't lose time.
  Future<void> _pending = Future<void>.value();

  /// Call once at launch: counts the session and starts timing.
  Future<void> start() {
    WidgetsBinding.instance.addObserver(this);
    _resumedAt = _clock.now();
    return _queue(_policy.startSession);
  }

  Future<void> stop() async {
    WidgetsBinding.instance.removeObserver(this);
    await _flush();
  }

  /// Records time so far without stopping, for example before the policy
  /// is asked. Timing restarts at the same instant the recorded stretch
  /// ends, so the time the write takes still counts; in the background it
  /// only waits for earlier writes.
  Future<void> checkpoint() {
    final since = _resumedAt;
    if (since == null) return _pending;
    final now = _clock.now();
    _resumedAt = now;
    return _queue(() => _policy.addUsage(now.difference(since)));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_resumedAt != null) return;
      final now = _clock.now();
      _resumedAt = now;
      final left = _leftAt;
      if (left != null && now.difference(left) >= newSessionAfter) {
        unawaited(_queue(_policy.startSession));
      }
    } else {
      unawaited(_flush());
    }
  }

  Future<void> _flush() {
    final since = _resumedAt;
    _resumedAt = null;
    if (since == null) return _pending;
    final now = _clock.now();
    _leftAt = now;
    final elapsed = now.difference(since);
    return _queue(() => _policy.addUsage(elapsed));
  }

  // A failed earlier write must not block later ones; its own caller sees the error.
  Future<void> _queue(Future<Object?> Function() write) =>
      _pending = _pending.catchError((Object _) {}).then((_) => write());
}
