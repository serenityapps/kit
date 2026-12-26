// Time sources outside SystemClock.
import 'dart:async';

/// Every forbidden form, plus a tear-off.
void run(void Function() f) {
  Timer(Duration.zero, f);
  Timer.periodic(const Duration(seconds: 1), (_) => f());
  final sw = Stopwatch()..start();
  final now = DateTime.now();
  final utc = DateTime.timestamp();
  final read = DateTime.now;
  print('$sw $now $utc $read');
}
