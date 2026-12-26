# serenity_time

Foundation layer, pure Dart: clocks, day keys, recurrence. No package:flutter.

- `Clock`: wall time, stopwatches and timers from one injectable source. `SystemClock` is the real one.
- `package:serenity_time/testing.dart`: `FakeClock`, whose `elapse(Duration)` moves wall time, stopwatches and
  pending timers together.

Still to come (see `roadmap/specs/PLATFORM.md` §2.3): `SegmentClock`, calendar days, `Recurrence`, `TrashRetention`.
