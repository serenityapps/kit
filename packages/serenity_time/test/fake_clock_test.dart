import 'dart:async';

import 'package:serenity_time/serenity_time.dart';
import 'package:serenity_time/testing.dart';
import 'package:test/test.dart';

void main() {
  group('FakeClock', () {
    test('starts at 2026-01-01 UTC unless told otherwise', () {
      expect(FakeClock().now(), DateTime.utc(2026));
      final start = DateTime(2030, 5, 6, 7, 8);
      expect(FakeClock(start: start).now(), start);
    });

    test('is a Clock', () {
      expect(FakeClock(), isA<Clock>());
    });

    test('elapse moves wall time', () {
      final clock = FakeClock()..elapse(const Duration(hours: 2));
      expect(clock.now(), DateTime.utc(2026, 1, 1, 2));
    });

    test('elapse refuses a negative duration', () {
      expect(
        () => FakeClock().elapse(const Duration(seconds: -1)),
        throwsArgumentError,
      );
    });

    test('a periodic timer and a stopwatch advance together under elapse', () {
      final clock = FakeClock();
      final watch = clock.stopwatch()..start();
      final seen = <(int, Duration, DateTime)>[];
      clock.periodic(const Duration(seconds: 1), (t) {
        seen.add((t.tick, watch.elapsed, clock.now()));
      });

      clock.elapse(const Duration(milliseconds: 3500));

      expect(seen, [
        (1, const Duration(seconds: 1), DateTime.utc(2026, 1, 1, 0, 0, 1)),
        (2, const Duration(seconds: 2), DateTime.utc(2026, 1, 1, 0, 0, 2)),
        (3, const Duration(seconds: 3), DateTime.utc(2026, 1, 1, 0, 0, 3)),
      ]);
      expect(watch.elapsed, const Duration(milliseconds: 3500));
      expect(clock.now(), DateTime.utc(2026, 1, 1, 0, 0, 3, 500));

      clock.elapse(const Duration(milliseconds: 500));
      expect(seen.last.$1, 4);
      expect(seen.last.$2, const Duration(seconds: 4));
    });

    test('a timer fires once, at its due time', () {
      final clock = FakeClock();
      final watch = clock.stopwatch()..start();
      final firedAt = <Duration>[];
      final timer = clock.timer(
        const Duration(seconds: 2),
        () => firedAt.add(watch.elapsed),
      );
      expect(timer.isActive, isTrue);
      expect(timer.tick, 0);
      expect(clock.pendingTimers, 1);

      clock.elapse(const Duration(seconds: 1));
      expect(firedAt, isEmpty);
      clock.elapse(const Duration(seconds: 5));

      expect(firedAt, [const Duration(seconds: 2)]);
      expect(timer.isActive, isFalse);
      expect(timer.tick, 1);
      expect(clock.pendingTimers, 0);
    });

    test('a negative delay fires on the next elapse, even of zero', () {
      final clock = FakeClock();
      var fired = 0;
      clock.timer(const Duration(seconds: -3), () => fired++);
      clock.elapse(Duration.zero);
      expect(fired, 1);
      expect(clock.now(), DateTime.utc(2026));
    });

    test('a cancelled timer never fires', () {
      final clock = FakeClock();
      var fired = 0;
      clock.timer(const Duration(seconds: 1), () => fired++).cancel();
      clock.periodic(const Duration(seconds: 1), (_) => fired++).cancel();
      clock.elapse(const Duration(seconds: 10));
      expect(fired, 0);
      expect(clock.pendingTimers, 0);
    });

    test('a periodic timer can cancel itself', () {
      final clock = FakeClock();
      final ticks = <int>[];
      final timer = clock.periodic(const Duration(seconds: 1), (t) {
        ticks.add(t.tick);
        if (t.tick == 2) t.cancel();
      });
      clock.elapse(const Duration(seconds: 10));
      expect(ticks, [1, 2]);
      expect(timer.isActive, isFalse);
    });

    test('timers fire in due order, creation order breaking ties', () {
      final clock = FakeClock();
      final order = <String>[];
      clock
        ..timer(const Duration(seconds: 3), () => order.add('c'))
        ..timer(const Duration(seconds: 1), () => order.add('a'))
        ..timer(const Duration(seconds: 1), () => order.add('b'))
        ..periodic(const Duration(seconds: 2), (t) => order.add('p${t.tick}'));
      clock.elapse(const Duration(seconds: 4));
      expect(order, ['a', 'b', 'p1', 'c', 'p2']);
    });

    test('a timer started by a callback fires in the same elapse', () {
      final clock = FakeClock();
      final firedAt = <DateTime>[];
      clock.timer(const Duration(seconds: 1), () {
        clock.timer(const Duration(seconds: 1), () => firedAt.add(clock.now()));
      });
      clock.elapse(const Duration(seconds: 2));
      expect(firedAt, [DateTime.utc(2026, 1, 1, 0, 0, 2)]);
    });

    test('a zero period counts as one microsecond', () {
      final clock = FakeClock();
      var fired = 0;
      clock.periodic(Duration.zero, (_) => fired++);
      clock.elapse(const Duration(microseconds: 5));
      expect(fired, 5);
    });

    test('elapse from a timer callback is refused', () {
      final clock = FakeClock();
      Object? caught;
      clock.timer(const Duration(seconds: 1), () {
        try {
          clock.elapse(const Duration(seconds: 1));
        } on StateError catch (e) {
          caught = e;
        }
      });
      clock.elapse(const Duration(seconds: 1));
      expect(caught, isA<StateError>());
      // The clock still works afterwards.
      clock.elapse(const Duration(seconds: 1));
      expect(clock.now(), DateTime.utc(2026, 1, 1, 0, 0, 2));
    });

    test('a throwing callback leaves the clock usable', () {
      final clock = FakeClock();
      clock.timer(const Duration(seconds: 1), () => throw StateError('boom'));
      expect(() => clock.elapse(const Duration(seconds: 1)), throwsStateError);
      clock.elapse(const Duration(seconds: 1));
      expect(clock.now(), DateTime.utc(2026, 1, 1, 0, 0, 2));
    });
  });

  group('FakeClock stopwatch', () {
    test('starts stopped and only counts while running', () {
      final clock = FakeClock();
      final watch = clock.stopwatch();
      expect(watch.isRunning, isFalse);
      expect(watch.frequency, 1000000);

      clock.elapse(const Duration(seconds: 1));
      expect(watch.elapsed, Duration.zero);

      watch.start();
      clock.elapse(const Duration(milliseconds: 1500));
      watch
        ..start() // already running: no effect
        ..stop()
        ..stop(); // already stopped: no effect
      clock.elapse(const Duration(seconds: 7));

      expect(watch.isRunning, isFalse);
      expect(watch.elapsed, const Duration(milliseconds: 1500));
      expect(watch.elapsedMilliseconds, 1500);
      expect(watch.elapsedMicroseconds, 1500000);
      expect(watch.elapsedTicks, 1500000);

      watch.start();
      clock.elapse(const Duration(milliseconds: 500));
      expect(watch.elapsed, const Duration(seconds: 2));
    });

    test('reset clears the count and keeps it running if it was', () {
      final clock = FakeClock();
      final running = clock.stopwatch()..start();
      final stopped = clock.stopwatch()..start();
      clock.elapse(const Duration(seconds: 3));
      stopped.stop();

      running.reset();
      stopped.reset();
      clock.elapse(const Duration(seconds: 1));

      expect(running.isRunning, isTrue);
      expect(running.elapsed, const Duration(seconds: 1));
      expect(stopped.isRunning, isFalse);
      expect(stopped.elapsed, Duration.zero);
    });

    test('several stopwatches share one monotonic time', () {
      final clock = FakeClock();
      final a = clock.stopwatch()..start();
      clock.elapse(const Duration(seconds: 2));
      final b = clock.stopwatch()..start();
      clock.elapse(const Duration(seconds: 3));
      expect(a.elapsed, const Duration(seconds: 5));
      expect(b.elapsed, const Duration(seconds: 3));
    });
  });

  test('Timer type is dart:async Timer', () {
    expect(FakeClock().timer(Duration.zero, () {}), isA<Timer>());
  });
}
