import 'dart:async';

import 'clock.dart';

/// A [Clock] for tests that only moves when told to.
///
/// [elapse] advances the wall time, every stopwatch made by this clock and
/// its pending timers together: timers that fall due inside the elapsed span
/// fire in due order (creation order breaks ties), each one seeing [now] and
/// its stopwatches at its own due time. Timers that a callback starts fire in
/// the same call if they fall due before its end.
///
/// Pure Dart, without `fake_async`: callbacks run synchronously inside
/// [elapse], and microtasks or futures they schedule run on the real event
/// loop once the test awaits.
final class FakeClock implements Clock {
  /// A clock whose wall time starts at [start], 2026-01-01 00:00 UTC if
  /// omitted.
  FakeClock({DateTime? start}) : _now = start ?? DateTime.utc(2026);

  DateTime _now;
  Duration _monotonic = Duration.zero;
  int _sequence = 0;
  bool _elapsing = false;
  final List<_FakeTimer> _timers = [];

  @override
  DateTime now() => _now;

  @override
  Stopwatch stopwatch() => _FakeStopwatch(this);

  @override
  Timer timer(Duration duration, void Function() callback) =>
      _schedule(_FakeTimer(this, duration, null, (_) => callback()));

  /// Like `Timer.periodic`; a [duration] under one microsecond counts as one
  /// microsecond, so [elapse] always ends.
  @override
  Timer periodic(Duration duration, void Function(Timer timer) callback) {
    final period = duration < const Duration(microseconds: 1)
        ? const Duration(microseconds: 1)
        : duration;
    return _schedule(_FakeTimer(this, period, period, callback));
  }

  /// How many timers are still waiting to fire.
  int get pendingTimers => _timers.length;

  /// Moves time forward by [duration], firing every timer that falls due.
  void elapse(Duration duration) {
    if (duration.isNegative) {
      throw ArgumentError.value(duration, 'duration', 'must not be negative');
    }
    if (_elapsing) {
      throw StateError('elapse called from a timer callback');
    }
    _elapsing = true;
    try {
      final end = _monotonic + duration;
      while (true) {
        final next = _nextDue(end);
        if (next == null) break;
        _advanceTo(next._due);
        next._fire();
      }
      _advanceTo(end);
    } finally {
      _elapsing = false;
    }
  }

  _FakeTimer _schedule(_FakeTimer timer) {
    timer._sequence = _sequence++;
    _timers.add(timer);
    return timer;
  }

  _FakeTimer? _nextDue(Duration end) {
    _FakeTimer? next;
    for (final t in _timers) {
      if (t._due > end) continue;
      if (next == null ||
          t._due < next._due ||
          (t._due == next._due && t._sequence < next._sequence)) {
        next = t;
      }
    }
    return next;
  }

  void _advanceTo(Duration monotonic) {
    _now = _now.add(monotonic - _monotonic);
    _monotonic = monotonic;
  }
}

final class _FakeTimer implements Timer {
  _FakeTimer(this._clock, Duration delay, this._period, this._callback)
    : _due = _clock._monotonic + (delay.isNegative ? Duration.zero : delay);

  final FakeClock _clock;
  final Duration? _period;
  final void Function(Timer timer) _callback;
  Duration _due;
  int _sequence = 0;
  int _tick = 0;

  @override
  int get tick => _tick;

  @override
  bool get isActive => _clock._timers.contains(this);

  @override
  void cancel() => _clock._timers.remove(this);

  void _fire() {
    _tick++;
    final period = _period;
    if (period == null) {
      _clock._timers.remove(this);
    } else {
      _due += period;
      _sequence = _clock._sequence++;
    }
    _callback(this);
  }
}

final class _FakeStopwatch implements Stopwatch {
  _FakeStopwatch(this._clock);

  final FakeClock _clock;
  Duration _banked = Duration.zero;
  Duration? _startedAt;

  @override
  int get frequency => Duration.microsecondsPerSecond;

  @override
  bool get isRunning => _startedAt != null;

  @override
  void start() => _startedAt ??= _clock._monotonic;

  @override
  void stop() {
    final startedAt = _startedAt;
    if (startedAt == null) return;
    _banked += _clock._monotonic - startedAt;
    _startedAt = null;
  }

  @override
  void reset() {
    _banked = Duration.zero;
    if (_startedAt != null) _startedAt = _clock._monotonic;
  }

  @override
  Duration get elapsed {
    final startedAt = _startedAt;
    return startedAt == null
        ? _banked
        : _banked + _clock._monotonic - startedAt;
  }

  @override
  int get elapsedTicks => elapsed.inMicroseconds;

  @override
  int get elapsedMicroseconds => elapsed.inMicroseconds;

  @override
  int get elapsedMilliseconds => elapsed.inMilliseconds;
}
