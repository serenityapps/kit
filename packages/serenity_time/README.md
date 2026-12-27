# serenity_time

Foundation layer, pure Dart: clocks, the segment timer engine, day keys, recurrence. No package:flutter.

- `Clock`: wall time, stopwatches and timers from one injectable source. `SystemClock` is the real one.
- `package:serenity_time/testing.dart`: `FakeClock`, whose `elapse(Duration)` moves wall time, stopwatches and
  pending timers together.
- `SegmentClock`: the one timer engine (PLATFORM §2.3, interval-timer §8.3). A run through `Segment`s (duration and
  tag; zero-length segments are passed over) with start, pause, resume, stop, skip, back (start of the segment, or the
  previous one when less than 2 s in) and extend. Counts on the clock's monotonic stopwatch while the process lives;
  reports through `ticks` (UI only), `segmentChanges` and `states` streams; `positionAt(wall)` and
  `boundariesFrom(position)` plan cues and notifications.
- `ClockSnapshot`: a `SegmentClock` written down as versioned JSON (`{"v": 1, …}`) to survive process death;
  `fromJson` returns a `Result` and reads every version ever written; `SegmentClock.restore` rebuilds the clock, a
  running one with the wall time since the snapshot added. Frozen fixtures: `test/fixtures/formats/ClockSnapshot/`.
- `Result<T>` (`Ok`/`Error`): the outcome of a call that can fail in an expected way, for every layer (kit ADR 0009);
  `serenity_core` re-exports it.

Still to come (see `roadmap/specs/PLATFORM.md` §2.3): calendar days, `Recurrence`, `TrashRetention`.
