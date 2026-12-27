import 'dart:async';

import 'package:serenity_time/serenity_time.dart';
import 'package:serenity_time/testing.dart';
import 'package:test/test.dart';

Duration s(num seconds) =>
    Duration(microseconds: (seconds * Duration.microsecondsPerSecond).round());

/// Segments tagged 'p0', 'p1', … lasting [seconds] each.
List<Segment> segs(List<num> seconds) => [
  for (var i = 0; i < seconds.length; i++)
    Segment(duration: s(seconds[i]), tag: 'p$i'),
];

/// Box breathing, 4-4-4-4: in, hold, out, hold.
final box = segs([4, 4, 4, 4]);

final t0 = DateTime.utc(2026);

/// Collects everything a clock reports.
final class Recorder {
  Recorder(SegmentClock clock) {
    _subs = [
      clock.ticks.listen(ticks.add),
      clock.segmentChanges.listen(changes.add),
      clock.states.listen(states.add),
    ];
  }

  final ticks = <ClockPosition>[];
  final changes = <int>[];
  final states = <ClockState>[];
  late final List<StreamSubscription<Object?>> _subs;

  Future<void> cancel() => Future.wait([for (final s in _subs) s.cancel()]);
}

/// A clock whose wall time can jump without moving monotonic time.
final class JumpyClock implements Clock {
  JumpyClock(this.fake);

  final FakeClock fake;
  Duration offset = Duration.zero;

  @override
  DateTime now() => fake.now().add(offset);

  @override
  Stopwatch stopwatch() => fake.stopwatch();

  @override
  Timer timer(Duration duration, void Function() callback) =>
      fake.timer(duration, callback);

  @override
  Timer periodic(Duration duration, void Function(Timer timer) callback) =>
      fake.periodic(duration, callback);
}

/// A clock whose timers never fire, so a command can land after the end of
/// a run before the clock's own boundary timer reports it.
final class LateTimersClock implements Clock {
  LateTimersClock(this.fake);

  final FakeClock fake;

  @override
  DateTime now() => fake.now();

  @override
  Stopwatch stopwatch() => fake.stopwatch();

  @override
  Timer timer(Duration duration, void Function() callback) => _InertTimer();

  @override
  Timer periodic(Duration duration, void Function(Timer timer) callback) =>
      _InertTimer();
}

final class _InertTimer implements Timer {
  @override
  bool isActive = true;

  @override
  int get tick => 0;

  @override
  void cancel() => isActive = false;
}

ClockPosition pos(
  int index,
  num inSegment,
  num leftInSegment,
  num elapsed,
  num left, {
  bool finished = false,
}) => ClockPosition(
  index: index,
  elapsedInSegment: s(inSegment),
  remainingInSegment: s(leftInSegment),
  elapsedTotal: s(elapsed),
  remainingTotal: s(left),
  finished: finished,
);

void main() {
  late FakeClock fake;
  setUp(() => fake = FakeClock());

  SegmentClock make(List<Segment> segments) =>
      SegmentClock(clock: fake, segments: segments);

  group('construction', () {
    test('rejects bad segments and ticks', () {
      expect(() => make(const []), throwsArgumentError);
      expect(() => make(segs([4, -1])), throwsArgumentError);
      expect(() => make(segs([0, 0])), throwsArgumentError);
      expect(
        () => SegmentClock(clock: fake, segments: box, tick: Duration.zero),
        throwsArgumentError,
      );
    });

    test('starts idle at the first segment with a length', () {
      final clock = make(segs([0, 4, 0, 5]));
      expect(clock.state, const ClockIdle());
      expect(clock.total, s(9));
      expect(clock.position, pos(1, 0, 4, 0, 9));
      expect(clock.segments, segs([0, 4, 0, 5]));
      expect(() => clock.segments.add(box.first), throwsUnsupportedError);
    });
  });

  group('running through segments', () {
    test('every transition of box breathing on FakeClock', () async {
      final clock = make(box);
      final r = Recorder(clock);

      clock.start();
      expect(clock.state, ClockRunning(anchorWall: t0, anchorElapsed: s(0)));
      expect(clock.position, pos(0, 0, 4, 0, 16));

      fake.elapse(s(3.9));
      expect(clock.position, pos(0, 3.9, 0.1, 3.9, 12.1));
      await pumpEventQueue();
      expect(r.changes, isEmpty);

      fake.elapse(s(0.1));
      expect(clock.position, pos(1, 0, 4, 4, 12));
      fake.elapse(s(8));
      expect(clock.position, pos(3, 0, 4, 12, 4));
      await pumpEventQueue();
      expect(r.changes, [1, 2, 3]);

      fake.elapse(s(4));
      expect(clock.state, const ClockFinished());
      expect(clock.position, pos(3, 4, 0, 16, 0, finished: true));
      expect(fake.pendingTimers, 0);
      await pumpEventQueue();
      expect(r.changes, [1, 2, 3]); // the end is a state, not a segment
      expect(r.states, [
        ClockRunning(anchorWall: t0, anchorElapsed: s(0)),
        const ClockFinished(),
      ]);
      expect(r.ticks.last, pos(3, 4, 0, 16, 0, finished: true));

      fake.elapse(s(10));
      expect(clock.position.elapsedTotal, s(16));
      await r.cancel();
    });

    test('ticks every tick while running, from the clock\'s timers', () async {
      final clock = SegmentClock(clock: fake, segments: box, tick: s(0.5));
      final r = Recorder(clock);
      clock.start();
      fake.elapse(s(2));
      await pumpEventQueue();
      expect(
        [for (final p in r.ticks) p.elapsedTotal],
        [
          s(0), // start
          s(0.5),
          s(1),
          s(1.5),
          s(2),
        ],
      );
      clock.pause();
      fake.elapse(s(5));
      await pumpEventQueue();
      expect(r.ticks, hasLength(6)); // pause reports once, then silence
      await r.cancel();
    });

    test('zero-length segments are passed over cleanly', () async {
      final clock = make(segs([0, 4, 0, 0, 4, 0]));
      final r = Recorder(clock);
      expect(clock.position.index, 1);
      clock.start();
      expect(clock.boundariesFrom(clock.position), [
        Boundary(offset: s(4), fromIndex: 1, toIndex: 4),
        Boundary(offset: s(8), fromIndex: 4, toIndex: null),
      ]);
      fake.elapse(s(4));
      expect(clock.position, pos(4, 0, 4, 4, 4));
      fake.elapse(s(4));
      expect(clock.state, const ClockFinished());
      expect(clock.position, pos(4, 4, 0, 8, 0, finished: true));
      await pumpEventQueue();
      expect(r.changes, [4]);
      await r.cancel();
    });

    test('a 4-7-8 run with 0.5 s steps keeps exact boundaries', () {
      // Resonant-style halves plus a 0 s hold the planner would drop.
      final clock = make(segs([5.5, 0, 5.5, 0.5]));
      clock.start();
      fake.elapse(s(5.5));
      expect(clock.position, pos(2, 0, 5.5, 5.5, 6));
      fake.elapse(s(5.5));
      expect(clock.position, pos(3, 0, 0.5, 11, 0.5));
      fake.elapse(s(0.5));
      expect(clock.position.finished, isTrue);
    });

    test('counts on the monotonic stopwatch, not the wall time', () {
      final jumpy = JumpyClock(fake);
      final clock = SegmentClock(clock: jumpy, segments: box);
      clock.start();
      fake.elapse(s(5));
      jumpy.offset = const Duration(hours: -3);
      expect(clock.position, pos(1, 1, 3, 5, 11));
      // Planning by wall time does see the jump: before the anchor clamps.
      expect(clock.positionAt(jumpy.now()), pos(0, 0, 4, 0, 16));
    });
  });

  group('pause, resume, stop', () {
    test('pause holds the position; resume continues from it', () async {
      final clock = make(box);
      final r = Recorder(clock);
      clock.start();
      fake.elapse(s(5));
      clock.pause();
      expect(clock.state, ClockPaused(s(5)));
      expect(fake.pendingTimers, 0);

      fake.elapse(s(60));
      expect(clock.position, pos(1, 1, 3, 5, 11));

      clock.resume();
      expect(
        clock.state,
        ClockRunning(anchorWall: t0.add(s(65)), anchorElapsed: s(5)),
      );
      fake.elapse(s(3));
      expect(clock.position, pos(2, 0, 4, 8, 8));
      await pumpEventQueue();
      expect(r.states, [
        ClockRunning(anchorWall: t0, anchorElapsed: s(0)),
        ClockPaused(s(5)),
        ClockRunning(anchorWall: t0.add(s(65)), anchorElapsed: s(5)),
      ]);
      expect(r.changes, [1, 2]);
      await r.cancel();
    });

    test('commands that do not apply do nothing', () async {
      final clock = make(box);
      final r = Recorder(clock);
      clock
        ..pause()
        ..resume()
        ..stop()
        ..skip()
        ..back()
        ..extend(s(1));
      expect(clock.state, const ClockIdle());
      expect(clock.total, s(16));

      clock
        ..start()
        ..resume()
        ..start();
      fake.elapse(s(1));
      expect(clock.position.elapsedTotal, s(1));

      clock.pause();
      clock
        ..pause()
        ..start();
      expect(clock.state, ClockPaused(s(1)));

      clock
        ..resume()
        ..skip()
        ..skip()
        ..skip()
        ..skip();
      expect(clock.state, const ClockFinished());
      clock
        ..pause()
        ..resume()
        ..skip()
        ..back()
        ..extend(s(1));
      expect(clock.state, const ClockFinished());
      expect(clock.total, s(16));
      await pumpEventQueue();
      expect(r.states.whereType<ClockFinished>(), hasLength(1));
      await r.cancel();
    });

    test('stop goes back to idle at the start from any state', () async {
      final clock = make(box);
      final r = Recorder(clock);

      clock.start();
      fake.elapse(s(6));
      clock
        ..extend(s(2))
        ..stop();
      expect(clock.state, const ClockIdle());
      expect(clock.position, pos(0, 0, 4, 0, 16));
      expect(clock.total, s(16)); // extensions forgotten
      expect(fake.pendingTimers, 0);

      clock
        ..start()
        ..pause()
        ..stop();
      expect(clock.state, const ClockIdle());

      clock.start();
      fake.elapse(s(16));
      clock.stop();
      expect(clock.state, const ClockIdle());
      await pumpEventQueue();
      expect(r.changes, [1, 0, 1, 2, 3, 0]);
      await r.cancel();
    });

    test('start after the end is a fresh run without extensions', () async {
      final clock = make(box);
      final r = Recorder(clock);
      clock.start();
      fake.elapse(s(1));
      clock.extend(s(1));
      fake.elapse(s(16));
      expect(clock.state, const ClockFinished());
      expect(clock.total, s(17));

      clock.start();
      expect(clock.total, s(16));
      expect(clock.position, pos(0, 0, 4, 0, 16));
      expect(clock.state, isA<ClockRunning>());
      await pumpEventQueue();
      expect(r.changes, [1, 2, 3, 0]);
      await r.cancel();
    });

    test('a pause that lands after the end finishes the run', () async {
      final late = LateTimersClock(fake);
      final clock = SegmentClock(clock: late, segments: box);
      final r = Recorder(clock);
      clock.start();
      fake.elapse(s(20));
      expect(clock.position, pos(3, 4, 0, 16, 0, finished: true));
      clock.pause();
      expect(clock.state, const ClockFinished());
      await pumpEventQueue();
      expect(r.states.last, const ClockFinished());
      await r.cancel();
    });
  });

  group('skip and back', () {
    test('skip goes to the next segment, running or paused', () async {
      final clock = make(segs([4, 0, 4, 4]));
      final r = Recorder(clock);
      clock.start();
      fake.elapse(s(1));
      clock.skip(); // over the zero-length segment
      expect(clock.position, pos(2, 0, 4, 4, 8));
      expect(
        clock.state,
        ClockRunning(anchorWall: t0.add(s(1)), anchorElapsed: s(4)),
      );
      fake.elapse(s(4));
      expect(clock.position, pos(3, 0, 4, 8, 4));

      clock
        ..pause()
        ..skip();
      expect(clock.state, const ClockFinished());
      expect(fake.pendingTimers, 0);
      await pumpEventQueue();
      expect(r.changes, [2, 3]);
      await r.cancel();
    });

    test('skip while paused stays paused; from the last it finishes', () {
      final clock = make(box);
      clock
        ..start()
        ..pause()
        ..skip();
      expect(clock.state, ClockPaused(s(4)));
      clock
        ..resume()
        ..skip()
        ..skip()
        ..skip();
      expect(clock.state, const ClockFinished());
      expect(fake.pendingTimers, 0);
    });

    test('back: start of this segment from 2 s in, else the previous', () {
      final clock = make(segs([4, 0, 6, 6]));
      clock.start();
      fake.elapse(s(7)); // 3 s into segment 2
      clock.back();
      expect(clock.position, pos(2, 0, 6, 4, 12));

      fake.elapse(s(1.9));
      clock.back(); // under 2 s: previous, over the zero-length one
      expect(clock.position, pos(0, 0, 4, 0, 16));

      fake.elapse(s(1));
      clock.back(); // first segment: its own start
      expect(clock.position, pos(0, 0, 4, 0, 16));

      fake.elapse(s(6)); // exactly 2 s into segment 2
      clock.back();
      expect(clock.position, pos(2, 0, 6, 4, 12));
    });

    test('back while paused stays paused', () async {
      final clock = make(box);
      final r = Recorder(clock);
      clock.start();
      fake.elapse(s(5));
      clock
        ..pause()
        ..back();
      expect(clock.state, ClockPaused(s(0)));
      expect(clock.position, pos(0, 0, 4, 0, 16));
      await pumpEventQueue();
      expect(r.changes, [1, 0]);
      await r.cancel();
    });
  });

  group('extend', () {
    test('adds to the current segment and moves every later boundary', () {
      final clock = make(box);
      clock.start();
      fake.elapse(s(5));
      clock.extend(s(3));
      expect(clock.position, pos(1, 1, 6, 5, 14));
      expect(clock.total, s(19));
      expect(clock.segments[1], Segment(duration: s(7), tag: 'p1'));

      fake.elapse(s(5.9));
      expect(clock.position.index, 1);
      fake.elapse(s(0.1));
      expect(clock.position, pos(2, 0, 4, 11, 8));
      fake.elapse(s(8));
      expect(clock.state, const ClockFinished());
    });

    test('works while paused and refuses a non-positive amount', () {
      final clock = make(box);
      expect(() => clock.extend(Duration.zero), throwsArgumentError);
      clock
        ..start()
        ..pause()
        ..extend(s(2));
      expect(clock.position, pos(0, 0, 6, 0, 18));
      expect(() => clock.extend(s(-1)), throwsArgumentError);
    });
  });

  group('planning', () {
    test('positionAt follows the wall anchor while running', () {
      final clock = make(box);
      expect(clock.positionAt(t0.add(s(5))), clock.position);
      clock.start();
      expect(clock.positionAt(t0.add(s(5))), pos(1, 1, 3, 5, 11));
      expect(clock.positionAt(t0.subtract(s(5))), pos(0, 0, 4, 0, 16));
      expect(
        clock.positionAt(t0.add(const Duration(hours: 1))),
        pos(3, 4, 0, 16, 0, finished: true),
      );
      clock.pause();
      expect(clock.positionAt(t0.add(s(5))), clock.position);
    });

    test('boundariesFrom lists every change ahead, the end last', () {
      final clock = make(box);
      expect(clock.boundariesFrom(pos(1, 1, 3, 5, 11)), [
        Boundary(offset: s(3), fromIndex: 1, toIndex: 2),
        Boundary(offset: s(7), fromIndex: 2, toIndex: 3),
        Boundary(offset: s(11), fromIndex: 3, toIndex: null),
      ]);
      expect(clock.boundariesFrom(clock.positionAt(t0)).first.isEnd, isFalse);
      expect(clock.boundariesFrom(clock.positionAt(t0)).last.isEnd, isTrue);
      expect(
        clock.boundariesFrom(pos(3, 4, 0, 16, 0, finished: true)),
        isEmpty,
      );
      // A position from a longer clock: nothing of this one is ahead.
      expect(clock.boundariesFrom(pos(0, 30, 1, 30, 1)), isEmpty);
    });
  });

  group('snapshot and restore', () {
    test('a running clock restores across several boundaries', () async {
      final clock = make(box);
      clock.start();
      fake.elapse(s(2.5));
      final snap = clock.snapshot();
      expect(snap.state, ClockSnapshotState.running);
      expect(snap.elapsed, s(2.5));
      expect(snap.wallAnchor, t0.add(s(2.5)));
      clock.dispose();

      // The process dies; 9 s of wall time later it comes back.
      fake.elapse(s(9));
      final restored = SegmentClock.restore(snap, clock: fake, segments: box);
      final again = (restored as Ok<SegmentClock>).value;
      expect(again.position, pos(2, 3.5, 0.5, 11.5, 4.5));
      expect(
        again.state,
        ClockRunning(anchorWall: t0.add(s(11.5)), anchorElapsed: s(11.5)),
      );

      final r = Recorder(again);
      fake.elapse(s(0.5));
      expect(again.position.index, 3);
      fake.elapse(s(4));
      expect(again.state, const ClockFinished());
      await pumpEventQueue();
      expect(r.changes, [3]);
      await r.cancel();
    });

    test('a running clock killed past its end restores finished', () {
      final clock = make(box)..start();
      final snap = clock.snapshot();
      fake.elapse(const Duration(hours: 1));
      final again = (SegmentClock.restore(
        snap,
        clock: fake,
        segments: box,
      ) as Ok<SegmentClock>).value;
      expect(again.state, const ClockFinished());
      expect(again.position.finished, isTrue);
      expect(fake.pendingTimers, 0);
    });

    test('a wall clock set back while killed resumes where it was', () {
      final jumpy = JumpyClock(fake);
      final clock = SegmentClock(clock: jumpy, segments: box)..start();
      fake.elapse(s(5));
      final snap = clock.snapshot();
      clock.dispose();
      jumpy.offset = const Duration(hours: -2);
      final again = (SegmentClock.restore(
        snap,
        clock: jumpy,
        segments: box,
      ) as Ok<SegmentClock>).value;
      expect(again.position, pos(1, 1, 3, 5, 11));
      expect(again.state, isA<ClockRunning>());
    });

    test('paused, idle and finished clocks restore as they were', () {
      final clock = make(segs([4, 0, 4]))..start();
      fake.elapse(s(5));
      clock
        ..extend(s(2))
        ..pause();
      final paused = clock.snapshot();
      expect(paused.extensions, {2: s(2)});
      expect(paused.wallAnchor, isNull);

      final p = (SegmentClock.restore(
        paused,
        clock: fake,
        segments: segs([4, 0, 4]),
      ) as Ok<SegmentClock>).value;
      expect(p.state, ClockPaused(s(5)));
      expect(p.position, pos(2, 1, 5, 5, 5));
      expect(p.total, s(10));

      final idle = make(box).snapshot();
      final i = (SegmentClock.restore(
        idle,
        clock: fake,
        segments: box,
      ) as Ok<SegmentClock>).value;
      expect(i.state, const ClockIdle());

      clock
        ..resume()
        ..skip();
      final done = clock.snapshot();
      expect(done.elapsed, s(10));
      final f = (SegmentClock.restore(
        done,
        clock: fake,
        segments: segs([4, 0, 4]),
      ) as Ok<SegmentClock>).value;
      expect(f.state, const ClockFinished());
      expect(f.position, pos(2, 6, 0, 10, 0, finished: true));
    });

    test('restore refuses segments that differ from the snapshot', () {
      final snap = make(box).snapshot();
      final fewer = SegmentClock.restore(
        snap,
        clock: fake,
        segments: segs([4, 4, 4]),
      );
      expect((fewer as Error<SegmentClock>).error, isA<FormatException>());
      final other = SegmentClock.restore(
        snap,
        clock: fake,
        segments: segs([4, 7, 8, 4]),
      );
      expect((other as Error<SegmentClock>).error, isA<FormatException>());
    });

    test('restore takes the tags from the segments it is given', () {
      final snap = make(box).snapshot();
      final tagged = [
        for (final seg in box) Segment(duration: seg.duration, tag: 42),
      ];
      final again = (SegmentClock.restore(
        snap,
        clock: fake,
        segments: tagged,
      ) as Ok<SegmentClock>).value;
      expect(again.segments.first.tag, 42);
    });
  });

  group('dispose', () {
    test('cancels timers, closes streams and refuses later use', () async {
      final clock = make(box)..start();
      final done = <String>[];
      clock.ticks.listen(null, onDone: () => done.add('ticks'));
      clock.segmentChanges.listen(null, onDone: () => done.add('changes'));
      clock.states.listen(null, onDone: () => done.add('states'));

      clock
        ..dispose()
        ..dispose();
      expect(fake.pendingTimers, 0);
      await pumpEventQueue();
      expect(done, unorderedEquals(['ticks', 'changes', 'states']));
      expect(clock.start, throwsStateError);
      expect(clock.pause, throwsStateError);
      expect(clock.resume, throwsStateError);
      expect(clock.stop, throwsStateError);
      expect(clock.skip, throwsStateError);
      expect(clock.back, throwsStateError);
      expect(() => clock.extend(s(1)), throwsStateError);
      expect(clock.snapshot, throwsStateError);
    });
  });

  group('value types', () {
    test('compare by value and print readably', () {
      expect(box.first, Segment(duration: s(4), tag: 'p0'));
      expect(box.first.hashCode, Segment(duration: s(4), tag: 'p0').hashCode);
      expect(box.first, isNot(Segment(duration: s(4), tag: 'p1')));
      expect(box.first.toString(), 'Segment(0:00:04.000000, p0)');

      final a = pos(1, 1, 3, 5, 11);
      expect(a, pos(1, 1, 3, 5, 11));
      expect(a.hashCode, pos(1, 1, 3, 5, 11).hashCode);
      expect(a, isNot(pos(1, 1, 3, 5, 11, finished: true)));
      expect(a.toString(), contains('#1'));
      expect(
        pos(3, 4, 0, 16, 0, finished: true).toString(),
        endsWith(', finished)'),
      );

      final b = Boundary(offset: s(3), fromIndex: 1, toIndex: 2);
      expect(b, Boundary(offset: s(3), fromIndex: 1, toIndex: 2));
      expect(
        b.hashCode,
        Boundary(offset: s(3), fromIndex: 1, toIndex: 2).hashCode,
      );
      expect(b, isNot(Boundary(offset: s(3), fromIndex: 1, toIndex: null)));
      expect(b.toString(), 'Boundary(+0:00:03.000000, 1 → 2)');
      expect(
        Boundary(offset: s(3), fromIndex: 1, toIndex: null).toString(),
        endsWith('1 → end)'),
      );

      final states = <ClockState>[
        // ignore: prefer_const_constructors
        ClockIdle(),
        ClockRunning(anchorWall: t0, anchorElapsed: s(1)),
        ClockPaused(s(1)),
        // ignore: prefer_const_constructors
        ClockFinished(),
      ];
      expect(states[0], const ClockIdle());
      expect(states[0].hashCode, const ClockIdle().hashCode);
      expect(states[0].toString(), 'ClockIdle()');
      expect(states[1], ClockRunning(anchorWall: t0, anchorElapsed: s(1)));
      expect(
        states[1].hashCode,
        ClockRunning(anchorWall: t0, anchorElapsed: s(1)).hashCode,
      );
      expect(
        states[1],
        isNot(ClockRunning(anchorWall: t0, anchorElapsed: s(2))),
      );
      expect(states[1].toString(), startsWith('ClockRunning('));
      expect(states[2], ClockPaused(s(1)));
      expect(states[2].hashCode, ClockPaused(s(1)).hashCode);
      expect(states[2], isNot(ClockPaused(s(2))));
      expect(states[2].toString(), 'ClockPaused(0:00:01.000000)');
      expect(states[3], const ClockFinished());
      expect(states[3].hashCode, const ClockFinished().hashCode);
      expect(states[3].toString(), 'ClockFinished()');
      expect(states[0], isNot(states[3]));
    });
  });
}
