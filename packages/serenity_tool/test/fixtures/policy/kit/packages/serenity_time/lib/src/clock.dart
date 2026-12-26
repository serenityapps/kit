import 'dart:async';

import 'package:meta/meta.dart';

/// Where time comes from.
abstract interface class Clock {
  DateTime now();
  Timer timer(Duration d, void Function() cb);
  Stopwatch stopwatch();
}

/// The one place that may read the wall clock.
@immutable
class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();

  @override
  Timer timer(Duration d, void Function() cb) => Timer(d, cb);

  @override
  Stopwatch stopwatch() => Stopwatch()..start();
}
