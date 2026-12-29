import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_sensors/serenity_sensors.dart';

import 'support.dart';

void main() {
  for (final name in ['flat', 'tilted', 'upright', 'landscape', 'face_down']) {
    test('fixture $name: pitch, roll and face from smoothed gravity', () {
      final f = fixture(name);
      final filter = TiltFilter();
      late TiltReading r;
      for (final g in f.gravity) {
        r = filter.add(g);
      }
      final tol = (f.expect['tolerance']! as num).toDouble();
      expect(r.pitch, closeTo((f.expect['pitch']! as num).toDouble(), tol));
      expect(r.roll, closeTo((f.expect['roll']! as num).toDouble(), tol));
      expect(r.gravity.z > 0, f.expect['faceUp']);
      expect(r.gravity.length, closeTo(standardGravity, 0.01));
      expect(r.timestamp, f.gravity.last.timestamp);
      expect(filter.reading, r);
    });
  }

  test('the first sample passes through; one time constant moves 63%', () {
    final filter = TiltFilter();
    expect(filter.timeConstant, ms(100));
    expect(filter.reading, isNull);
    final first = filter.add(GravitySample(const Vector3(0, 0, 10), ms(0)));
    expect(first, TiltReading.fromGravity(const Vector3(0, 0, 10), ms(0)));
    final next = filter.add(GravitySample(const Vector3(0, 10, 0), ms(100)));
    expect(next.gravity.y, closeTo(6.3212, 1e-4));
    expect(next.gravity.z, closeTo(3.6788, 1e-4));
    expect(next.gravity.x, 0);
  });

  test('ignores samples not newer than the last one; reset starts over', () {
    final filter = TiltFilter(timeConstant: ms(10));
    final first = filter.add(GravitySample(const Vector3(0, 0, 10), ms(5)));
    expect(filter.add(GravitySample(const Vector3(0, 10, 0), ms(5))), first);
    expect(filter.add(GravitySample(const Vector3(0, 10, 0), ms(1))), first);
    filter.reset();
    expect(filter.reading, isNull);
    final again = filter.add(GravitySample(const Vector3(0, 10, 0), ms(1)));
    expect(again.pitch, closeTo(90, 1e-9));
  });

  test('zero time constant passes through; negative is rejected', () {
    final filter = TiltFilter(timeConstant: Duration.zero)
      ..add(GravitySample(const Vector3(0, 0, 10), ms(0)));
    final r = filter.add(GravitySample(const Vector3(10, 0, 0), ms(1)));
    expect(r.roll, closeTo(90, 1e-9));
    expect(() => TiltFilter(timeConstant: ms(-1)), throwsArgumentError);
  });
}
