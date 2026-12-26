import 'dart:async';

/// The one source of time for serenityapps code: wall time, stopwatches and
/// timers. Code with time behaviour takes a [Clock] instead of calling
/// `DateTime.now()`, `Stopwatch()`, `Timer()` or `Timer.periodic()`, so tests
/// can drive it with `FakeClock` from `package:serenity_time/testing.dart`.
abstract interface class Clock {
  /// The current wall time, in local time.
  DateTime now();

  /// A new stopwatch, not yet started, that measures monotonic time on this
  /// clock (unaffected by changes to the wall time).
  Stopwatch stopwatch();

  /// Calls [callback] once after [duration].
  Timer timer(Duration duration, void Function() callback);

  /// Calls [callback] every [duration] until the returned timer is cancelled.
  Timer periodic(Duration duration, void Function(Timer timer) callback);
}

/// The real [Clock]: `DateTime.now()`, `Stopwatch()`, `Timer()` and
/// `Timer.periodic()`. The only place in serenityapps code that calls them.
final class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();

  @override
  Stopwatch stopwatch() => Stopwatch();

  @override
  Timer timer(Duration duration, void Function() callback) =>
      Timer(duration, callback);

  @override
  Timer periodic(Duration duration, void Function(Timer timer) callback) =>
      Timer.periodic(duration, callback);
}
