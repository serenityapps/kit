import 'dart:async';

import 'package:serenity_time/serenity_time.dart';
import 'package:test/test.dart';

void main() {
  const Clock clock = SystemClock();

  test('now is the current wall time', () {
    final before = DateTime.now();
    final now = clock.now();
    final after = DateTime.now();
    expect(now.isBefore(before), isFalse);
    expect(now.isAfter(after), isFalse);
  });

  test('stopwatch starts stopped and measures once started', () async {
    final watch = clock.stopwatch();
    expect(watch.isRunning, isFalse);
    expect(watch.elapsed, Duration.zero);
    watch.start();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(watch.elapsed, greaterThan(Duration.zero));
  });

  test('timer fires once', () async {
    final fired = Completer<void>();
    final timer = clock.timer(const Duration(milliseconds: 1), fired.complete);
    await fired.future;
    expect(timer.isActive, isFalse);
  });

  test('periodic fires until cancelled', () async {
    final ticks = <int>[];
    final done = Completer<void>();
    clock.periodic(const Duration(milliseconds: 1), (t) {
      ticks.add(t.tick);
      if (ticks.length == 3) {
        t.cancel();
        done.complete();
      }
    });
    await done.future;
    expect(ticks, hasLength(3));
  });
}
