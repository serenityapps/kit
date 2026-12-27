import 'dart:async';

import 'package:meta/meta.dart';

import 'clock.dart';
import 'clock_snapshot.dart';
import 'result.dart';

/// One step of a [SegmentClock]: how long it lasts and what it is.
///
/// A zero [duration] is allowed and never becomes the current segment: the
/// clock passes over it without stopping (PLATFORM §2.3).
@immutable
final class Segment {
  const Segment({required this.duration, required this.tag});

  /// How long the segment lasts; never negative.
  final Duration duration;

  /// What the segment is, for the caller (a phase, a step, a label).
  final Object tag;

  @override
  bool operator ==(Object other) =>
      other is Segment && other.duration == duration && other.tag == tag;

  @override
  int get hashCode => Object.hash(duration, tag);

  @override
  String toString() => 'Segment($duration, $tag)';
}

/// Where a [SegmentClock] is: the current segment and the time spent and
/// left, in it and in total.
@immutable
final class ClockPosition {
  const ClockPosition({
    required this.index,
    required this.elapsedInSegment,
    required this.remainingInSegment,
    required this.elapsedTotal,
    required this.remainingTotal,
    required this.finished,
  });

  /// The current segment. Never a zero-length one; once [finished], the last
  /// segment that has a length.
  final int index;
  final Duration elapsedInSegment;
  final Duration remainingInSegment;
  final Duration elapsedTotal;
  final Duration remainingTotal;

  /// Whether the whole run is over.
  final bool finished;

  @override
  bool operator ==(Object other) =>
      other is ClockPosition &&
      other.index == index &&
      other.elapsedInSegment == elapsedInSegment &&
      other.remainingInSegment == remainingInSegment &&
      other.elapsedTotal == elapsedTotal &&
      other.remainingTotal == remainingTotal &&
      other.finished == finished;

  @override
  int get hashCode => Object.hash(
    index,
    elapsedInSegment,
    remainingInSegment,
    elapsedTotal,
    remainingTotal,
    finished,
  );

  @override
  String toString() =>
      'ClockPosition(#$index, $elapsedInSegment in, $remainingInSegment '
      'left, total $elapsedTotal / $remainingTotal left'
      '${finished ? ', finished' : ''})';
}

/// A segment change ahead of a position, for cue and notification plans.
@immutable
final class Boundary {
  const Boundary({
    required this.offset,
    required this.fromIndex,
    required this.toIndex,
  });

  /// How far ahead of the position it was planned from.
  final Duration offset;

  /// The segment that ends.
  final int fromIndex;

  /// The segment that starts, or null where the run ends.
  final int? toIndex;

  /// Whether the run ends here.
  bool get isEnd => toIndex == null;

  @override
  bool operator ==(Object other) =>
      other is Boundary &&
      other.offset == offset &&
      other.fromIndex == fromIndex &&
      other.toIndex == toIndex;

  @override
  int get hashCode => Object.hash(offset, fromIndex, toIndex);

  @override
  String toString() => 'Boundary(+$offset, $fromIndex → ${toIndex ?? 'end'})';
}

/// What a [SegmentClock] is doing.
sealed class ClockState {
  const ClockState();
}

/// Not started, at the very beginning.
final class ClockIdle extends ClockState {
  const ClockIdle();

  @override
  bool operator ==(Object other) => other is ClockIdle;

  @override
  int get hashCode => (ClockIdle).hashCode;

  @override
  String toString() => 'ClockIdle()';
}

/// Running since [anchorWall], when [anchorElapsed] had elapsed. The wall
/// anchor is only used to plan and to restore after process death; while the
/// process lives the clock counts on a monotonic stopwatch.
final class ClockRunning extends ClockState {
  const ClockRunning({required this.anchorWall, required this.anchorElapsed});

  final DateTime anchorWall;
  final Duration anchorElapsed;

  @override
  bool operator ==(Object other) =>
      other is ClockRunning &&
      other.anchorWall == anchorWall &&
      other.anchorElapsed == anchorElapsed;

  @override
  int get hashCode => Object.hash(anchorWall, anchorElapsed);

  @override
  String toString() => 'ClockRunning($anchorWall, $anchorElapsed)';
}

/// Paused with [elapsed] of the run behind it.
final class ClockPaused extends ClockState {
  const ClockPaused(this.elapsed);

  final Duration elapsed;

  @override
  bool operator ==(Object other) =>
      other is ClockPaused && other.elapsed == elapsed;

  @override
  int get hashCode => elapsed.hashCode;

  @override
  String toString() => 'ClockPaused($elapsed)';
}

/// The whole run is over.
final class ClockFinished extends ClockState {
  const ClockFinished();

  @override
  bool operator ==(Object other) => other is ClockFinished;

  @override
  int get hashCode => (ClockFinished).hashCode;

  @override
  String toString() => 'ClockFinished()';
}

/// The one timer engine (PLATFORM §2.3, interval-timer §8.3): a run through
/// [Segment]s on an injected [Clock].
///
/// Pure Dart: it reports through streams, and view models adapt them. While
/// the process lives, elapsed time comes from a monotonic stopwatch of the
/// clock, so wall-clock changes don't move it; the wall anchor in [state] and
/// [snapshot] is used only by [positionAt] and [restore] (after process
/// death a manual clock change shifts the restore).
///
/// Commands that don't apply to the current state do nothing: [start] works
/// from idle or finished (a fresh run), [pause] while running, [resume] while
/// paused, [stop] from any state but idle; [skip], [back] and [extend] while
/// running or paused.
final class SegmentClock {
  /// A clock over [segments], idle. [segments] must not be empty, no
  /// duration may be negative, and at least one must have a length. [tick]
  /// is how often [ticks] reports while running.
  SegmentClock({
    required Clock clock,
    required List<Segment> segments,
    Duration tick = const Duration(milliseconds: 250),
  }) : _clock = clock,
       _tick = tick,
       _segments = List.unmodifiable(segments),
       _extensions = List.filled(segments.length, Duration.zero),
       _watch = clock.stopwatch() {
    if (segments.isEmpty) {
      throw ArgumentError.value(segments, 'segments', 'must not be empty');
    }
    if (segments.any((s) => s.duration.isNegative)) {
      throw ArgumentError.value(
        segments,
        'segments',
        'durations must not be negative',
      );
    }
    if (tick <= Duration.zero) {
      throw ArgumentError.value(tick, 'tick', 'must be positive');
    }
    _recomputeEnds();
    if (total == Duration.zero) {
      throw ArgumentError.value(
        segments,
        'segments',
        'at least one segment must have a length',
      );
    }
    _index = _positionFor(Duration.zero).index;
  }

  /// [back] goes to the previous segment when less than this is spent in the
  /// current one; otherwise to the start of the current one.
  static const Duration backThreshold = Duration(seconds: 2);

  /// A clock in the state [snapshot] describes, on [clock] and [segments].
  ///
  /// [segments] must match the snapshot's durations (their tags aren't
  /// stored); a running snapshot keeps running with the wall time since it
  /// was taken added, and finishes if that passes the end.
  static Result<SegmentClock> restore(
    ClockSnapshot snapshot, {
    required Clock clock,
    required List<Segment> segments,
    Duration tick = const Duration(milliseconds: 250),
  }) {
    final durations = snapshot.durations;
    if (segments.length != durations.length) {
      return Result.error(
        FormatException(
          'snapshot has ${durations.length} segments, '
          'not ${segments.length}',
        ),
      );
    }
    for (var i = 0; i < segments.length; i++) {
      if (segments[i].duration != durations[i]) {
        return Result.error(
          FormatException(
            'segment $i lasts ${segments[i].duration} here, '
            '${durations[i]} in the snapshot',
          ),
        );
      }
    }
    final restored = SegmentClock(clock: clock, segments: segments, tick: tick);
    snapshot.extensions.forEach((i, d) => restored._extensions[i] = d);
    restored._recomputeEnds();
    switch (snapshot.state) {
      case ClockSnapshotState.idle:
        break;
      case ClockSnapshotState.paused:
        restored._state = ClockPaused(snapshot.elapsed);
      case ClockSnapshotState.finished:
        restored._state = const ClockFinished();
      case ClockSnapshotState.running:
        final since = clock.now().difference(snapshot.wallAnchor!);
        final elapsed =
            snapshot.elapsed + (since.isNegative ? Duration.zero : since);
        if (elapsed >= restored.total) {
          restored._state = const ClockFinished();
        } else {
          restored._runFrom(elapsed);
        }
    }
    restored._index = restored.position.index;
    return Result.ok(restored);
  }

  final Clock _clock;
  final Duration _tick;
  final List<Segment> _segments;
  final List<Duration> _extensions;
  final Stopwatch _watch;
  List<Duration> _ends = const [];
  ClockState _state = const ClockIdle();
  int _index = 0;
  Timer? _ticker;
  Timer? _boundary;
  bool _disposed = false;

  final StreamController<ClockPosition> _ticks = StreamController.broadcast();
  final StreamController<int> _segmentChanges = StreamController.broadcast();
  final StreamController<ClockState> _states = StreamController.broadcast();

  /// The segments with their current durations ([extend] included).
  List<Segment> get segments => List.unmodifiable([
    for (var i = 0; i < _segments.length; i++)
      Segment(
        duration: _segments[i].duration + _extensions[i],
        tag: _segments[i].tag,
      ),
  ]);

  /// The length of the whole run, [extend] included.
  Duration get total => _ends.last;

  /// What the clock is doing now.
  ClockState get state => _state;

  /// Where the clock is now.
  ClockPosition get position => _positionFor(_elapsed);

  /// Where the clock is at wall time [wall], assuming it keeps its current
  /// state: pure, for planning and restoring.
  ClockPosition positionAt(DateTime wall) {
    final s = _state;
    if (s is! ClockRunning) return position;
    final since = wall.difference(s.anchorWall);
    return _positionFor(
      _clamp(s.anchorElapsed + (since.isNegative ? Duration.zero : since)),
    );
  }

  /// Every segment change after [from], the end of the run last; empty once
  /// [from] is finished. Zero-length segments are passed over.
  Iterable<Boundary> boundariesFrom(ClockPosition from) sync* {
    if (from.finished) return;
    int? previous;
    for (var i = 0; i < _segments.length; i++) {
      if (_durationOf(i) == Duration.zero || _ends[i] <= from.elapsedTotal) {
        continue;
      }
      if (previous != null) {
        yield Boundary(
          offset: _ends[previous] - from.elapsedTotal,
          fromIndex: previous,
          toIndex: i,
        );
      }
      previous = i;
    }
    if (previous == null) return; // a position past this clock's end
    yield Boundary(
      offset: _ends[previous] - from.elapsedTotal,
      fromIndex: previous,
      toIndex: null,
    );
  }

  /// The position every tick while running, and once after every command
  /// that changes it and at the end. For the UI only; never drives audio.
  Stream<ClockPosition> get ticks => _ticks.stream;

  /// The new segment index whenever the current segment changes, by time or
  /// by a command. Not at the end of the run: [states] reports that.
  Stream<int> get segmentChanges => _segmentChanges.stream;

  /// Every change of [state].
  Stream<ClockState> get states => _states.stream;

  /// Starts a fresh run from the beginning.
  void start() {
    _checkAlive();
    if (_state is! ClockIdle && _state is! ClockFinished) return;
    _resetExtensions();
    _runFrom(Duration.zero);
    _noteIndex();
    _emitTick();
  }

  /// Pauses a running clock.
  void pause() {
    _checkAlive();
    if (_state is! ClockRunning) return;
    final elapsed = _elapsed;
    _cancelTimers();
    if (elapsed >= total) {
      _finish();
      return;
    }
    _setState(ClockPaused(elapsed));
    _emitTick();
  }

  /// Resumes a paused clock where it was paused.
  void resume() {
    _checkAlive();
    final s = _state;
    if (s is! ClockPaused) return;
    _runFrom(s.elapsed);
    _emitTick();
  }

  /// Ends the run and goes back to idle at the beginning; [extend] is
  /// forgotten.
  void stop() {
    _checkAlive();
    if (_state is ClockIdle) return;
    _cancelTimers();
    _resetExtensions();
    _setState(const ClockIdle());
    _noteIndex();
    _emitTick();
  }

  /// Goes to the start of the next segment, or ends the run from the last.
  void skip() {
    _checkAlive();
    if (!_isActive) return;
    _jumpTo(_ends[position.index]);
  }

  /// Goes to the start of the current segment, or of the previous one when
  /// less than [backThreshold] is spent in the current one.
  void back() {
    _checkAlive();
    if (!_isActive) return;
    final p = position;
    var target = p.index;
    if (p.elapsedInSegment < backThreshold) {
      for (var i = p.index - 1; i >= 0; i--) {
        if (_durationOf(i) > Duration.zero) {
          target = i;
          break;
        }
      }
    }
    _jumpTo(_ends[target] - _durationOf(target));
  }

  /// Adds [by] to the current segment, which must be positive.
  void extend(Duration by) {
    _checkAlive();
    if (by <= Duration.zero) {
      throw ArgumentError.value(by, 'by', 'must be positive');
    }
    if (!_isActive) return;
    _extensions[position.index] += by;
    _recomputeEnds();
    if (_state is ClockRunning) _scheduleBoundary();
    _emitTick();
  }

  /// The clock's state as a versioned record, to restore after process
  /// death. A running clock records the elapsed time and the wall time now.
  ClockSnapshot snapshot() {
    _checkAlive();
    final state = switch (_state) {
      ClockIdle() => ClockSnapshotState.idle,
      ClockRunning() => ClockSnapshotState.running,
      ClockPaused() => ClockSnapshotState.paused,
      ClockFinished() => ClockSnapshotState.finished,
    };
    return ClockSnapshot.of(
      state: state,
      elapsed: _elapsed,
      wallAnchor: state == ClockSnapshotState.running ? _clock.now() : null,
      durations: [for (final s in _segments) s.duration],
      extensions: {
        for (var i = 0; i < _extensions.length; i++)
          if (_extensions[i] > Duration.zero) i: _extensions[i],
      },
    );
  }

  /// Cancels the clock's timers and closes its streams. The clock can't be
  /// used afterwards.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _cancelTimers();
    unawaited(_ticks.close());
    unawaited(_segmentChanges.close());
    unawaited(_states.close());
  }

  bool get _isActive => _state is ClockRunning || _state is ClockPaused;

  Duration get _elapsed => switch (_state) {
    ClockIdle() => Duration.zero,
    ClockRunning(:final anchorElapsed) => _clamp(
      anchorElapsed + _watch.elapsed,
    ),
    ClockPaused(:final elapsed) => elapsed,
    ClockFinished() => total,
  };

  Duration _durationOf(int i) => _segments[i].duration + _extensions[i];

  Duration _clamp(Duration d) => d > total ? total : d;

  void _recomputeEnds() {
    var end = Duration.zero;
    _ends = [for (var i = 0; i < _segments.length; i++) end += _durationOf(i)];
  }

  void _resetExtensions() {
    _extensions.fillRange(0, _extensions.length, Duration.zero);
    _recomputeEnds();
  }

  ClockPosition _positionFor(Duration elapsed) {
    if (elapsed >= total) {
      var last = _segments.length - 1;
      while (_durationOf(last) == Duration.zero) {
        last--;
      }
      return ClockPosition(
        index: last,
        elapsedInSegment: _durationOf(last),
        remainingInSegment: Duration.zero,
        elapsedTotal: total,
        remainingTotal: Duration.zero,
        finished: true,
      );
    }
    // The first segment ending after `elapsed`; zero-length ones end where
    // the previous one does, so they are never picked.
    var lo = 0;
    var hi = _ends.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_ends[mid] > elapsed) {
        hi = mid;
      } else {
        lo = mid + 1;
      }
    }
    final start = _ends[lo] - _durationOf(lo);
    return ClockPosition(
      index: lo,
      elapsedInSegment: elapsed - start,
      remainingInSegment: _ends[lo] - elapsed,
      elapsedTotal: elapsed,
      remainingTotal: total - elapsed,
      finished: false,
    );
  }

  void _runFrom(Duration elapsed) {
    _watch
      ..reset()
      ..start();
    _setState(ClockRunning(anchorWall: _clock.now(), anchorElapsed: elapsed));
    _ticker ??= _clock.periodic(_tick, (_) => _emitTick());
    _scheduleBoundary();
  }

  void _jumpTo(Duration elapsed) {
    if (elapsed >= total) {
      _cancelTimers();
      _finish();
      return;
    }
    if (_state is ClockRunning) {
      _runFrom(elapsed);
    } else {
      _setState(ClockPaused(elapsed));
    }
    _noteIndex();
    _emitTick();
  }

  void _scheduleBoundary() {
    _boundary?.cancel();
    _boundary = _clock.timer(position.remainingInSegment, _onBoundary);
  }

  void _onBoundary() {
    _boundary = null;
    if (position.finished) {
      _cancelTimers();
      _finish();
      return;
    }
    _noteIndex();
    _scheduleBoundary();
  }

  void _finish() {
    _setState(const ClockFinished());
    _emitTick();
  }

  void _cancelTimers() {
    _ticker?.cancel();
    _ticker = null;
    _boundary?.cancel();
    _boundary = null;
    _watch.stop();
  }

  void _setState(ClockState next) {
    if (next == _state) return;
    _state = next;
    _states.add(next);
  }

  void _noteIndex() {
    final index = position.index;
    if (index == _index) return;
    _index = index;
    _segmentChanges.add(index);
  }

  void _emitTick() => _ticks.add(position);

  void _checkAlive() {
    if (_disposed) throw StateError('SegmentClock used after dispose');
  }
}
