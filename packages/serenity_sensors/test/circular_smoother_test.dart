import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_sensors/serenity_sensors.dart';

import 'support.dart';

void main() {
  test('fixture 359->0: stays on the short arc at irregular timestamps', () {
    final f = fixture('wrap_359_0');
    final from = (f.expect['arcFrom']! as num).toDouble();
    final to = (f.expect['arcTo']! as num).toDouble();
    final s = CircularSmoother(timeConstant: ms(50));
    final out = [
      for (final h in f.heading) s.add(h.headingScreenTop, h.timestamp),
    ];
    for (final v in out) {
      expect(v, inInclusiveRange(0, 360 - 1e-12));
      expect(onArc(v, from, to), isTrue, reason: '$v left $from..$to');
    }
    // It follows clockwise through north: past 0 by the end, never back.
    expect(out.last, inInclusiveRange(0, to));
    for (var i = 1; i < out.length; i++) {
      final turn = (out[i] - out[i - 1] + 540) % 360 - 180;
      expect(turn, greaterThanOrEqualTo(0));
    }
    // A naive average of the inputs would land far off the arc.
    final naive =
        f.heading.map((h) => h.headingScreenTop).reduce((a, b) => a + b) /
        f.heading.length;
    expect(onArc(naive, from, to), isFalse);
  });

  test('the first sample passes through, wrapped into [0, 360)', () {
    final s = CircularSmoother(timeConstant: ms(100));
    expect(s.value, isNull);
    expect(s.add(-10, ms(0)), 350);
    expect(s.value, 350);
    s.reset();
    expect(s.add(725, ms(0)), 5);
    s.reset();
    expect(s.add(360, ms(0)), 0);
  });

  test('one time constant moves 63% of the way along the short turn', () {
    final s = CircularSmoother(timeConstant: ms(100))..add(350, ms(0));
    final v = s.add(10, ms(100)); // 20° clockwise through north
    expect(arcDistance(v, 350 + 20 * (1 - math.exp(-1))), lessThan(1e-9));
  });

  test('same result at any sample rate (time-based, not count-based)', () {
    double run(int hz) {
      final s = CircularSmoother(timeConstant: ms(80))..add(0, Duration.zero);
      var v = 0.0;
      for (var i = 1; i <= hz; i++) {
        v = s.add(90, Duration(microseconds: 1000000 * i ~/ hz ~/ 4));
      }
      return v; // after 250 ms
    }

    expect(run(15), closeTo(run(240), 1e-6));
  });

  test('zero time constant passes samples through', () {
    final s = CircularSmoother(timeConstant: Duration.zero)..add(10, ms(0));
    expect(s.add(200, ms(1)), 200);
    expect(s.timeConstant, Duration.zero);
  });

  test('ignores samples not newer than the last one', () {
    final s = CircularSmoother(timeConstant: ms(10))..add(20, ms(5));
    expect(s.add(100, ms(5)), 20);
    expect(s.add(100, ms(4)), 20);
    expect(s.add(100, ms(1005)), closeTo(100, 1e-9));
  });

  test('rejects a negative time constant and non-finite angles', () {
    expect(() => CircularSmoother(timeConstant: ms(-1)), throwsArgumentError);
    final s = CircularSmoother(timeConstant: ms(1));
    expect(() => s.add(double.nan, ms(0)), throwsArgumentError);
    expect(() => s.add(double.infinity, ms(0)), throwsArgumentError);
    expect(s.value, isNull);
  });
}
