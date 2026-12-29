import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_sensors/serenity_sensors.dart';

import 'support.dart';

void main() {
  group('Vector3', () {
    test('length, equality and text', () {
      const v = Vector3(3, 4, 12);
      expect(v.length, 13);
      expect(v, const Vector3(3, 4, 12));
      expect(v.hashCode, const Vector3(3, 4, 12).hashCode);
      expect(v == const Vector3(3, 4, 0), isFalse);
      expect(v.toString(), 'Vector3(3.0, 4.0, 12.0)');
      expect(standardGravity, 9.80665);
    });
  });

  group('GravitySample', () {
    test('equality and text', () {
      final a = GravitySample(const Vector3(0, 0, 9.8), ms(5));
      expect(a, GravitySample(const Vector3(0, 0, 9.8), ms(5)));
      expect(
        a.hashCode,
        GravitySample(const Vector3(0, 0, 9.8), ms(5)).hashCode,
      );
      expect(a == GravitySample(const Vector3(0, 0, 9.8), ms(6)), isFalse);
      expect(a.toString(), contains('GravitySample(Vector3(0.0, 0.0, 9.8)'));
    });
  });

  group('TiltReading.fromGravity', () {
    void expectTilt(Vector3 g, double pitch, double roll) {
      final t = TiltReading.fromGravity(g, ms(1));
      expect(t.pitch, closeTo(pitch, 1e-9), reason: 'pitch of $g');
      expect(t.roll, closeTo(roll, 1e-9), reason: 'roll of $g');
      expect(t.gravity, g);
      expect(t.timestamp, ms(1));
    }

    test('flat, face up or down, reads level', () {
      expectTilt(const Vector3(0, 0, standardGravity), 0, 0);
      expectTilt(const Vector3(0, 0, -standardGravity), 0, 0);
    });

    test('upright, upside down and on either long edge', () {
      expectTilt(const Vector3(0, standardGravity, 0), 90, 0);
      expectTilt(const Vector3(0, -standardGravity, 0), -90, 0);
      expectTilt(const Vector3(standardGravity, 0, 0), 0, 90);
      expectTilt(const Vector3(-standardGravity, 0, 0), 0, -90);
    });

    test('45 degrees each way and a zero vector', () {
      expectTilt(const Vector3(0, 1, 1), 45, 0);
      expectTilt(const Vector3(-1, 0, 1), 0, -45);
      expectTilt(const Vector3(0, 0, 0), 0, 0);
    });

    test('equality and text', () {
      final a = TiltReading.fromGravity(const Vector3(0, 1, 1), ms(2));
      final b = TiltReading.fromGravity(const Vector3(0, 1, 1), ms(2));
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(
        a == TiltReading.fromGravity(const Vector3(0, 1, 1), ms(3)),
        isFalse,
      );
      expect(a.toString(), startsWith('TiltReading(pitch: 45'));
    });
  });

  group('Heading', () {
    final h = headingAt(10, top: 12, back: 192, timestamp: ms(7));

    test('along picks the axis', () {
      expect(h.along(PointingAxis.screenTop), 12);
      expect(h.along(PointingAxis.backCamera), 192);
    });

    test('equality and text', () {
      expect(h, headingAt(10, top: 12, back: 192, timestamp: ms(7)));
      expect(
        h.hashCode,
        headingAt(10, top: 12, back: 192, timestamp: ms(7)).hashCode,
      );
      expect(h == headingAt(10, top: 12, back: 193, timestamp: ms(7)), isFalse);
      expect(
        h.toString(),
        'Heading(screenTop: 12.0, backCamera: 192.0, pitch: 10.0, roll: 0.0, '
        'high, 48.0 µT, 0:00:00.007000)',
      );
    });
  });

  group('SensorAvailability', () {
    test('built at run time', () {
      final gravity = bool.parse('true');
      final a = SensorAvailability(gravity: gravity, heading: !gravity);
      expect((a.gravity, a.heading), (true, false));
    });

    test('constants, equality and text', () {
      expect(
        SensorAvailability.all.gravity && SensorAvailability.all.heading,
        isTrue,
      );
      expect(
        SensorAvailability.none.gravity || SensorAvailability.none.heading,
        isFalse,
      );
      const partial = SensorAvailability(gravity: true, heading: false);
      expect(partial, const SensorAvailability(gravity: true, heading: false));
      expect(
        partial.hashCode,
        const SensorAvailability(gravity: true, heading: false).hashCode,
      );
      expect(partial == SensorAvailability.all, isFalse);
      expect(
        partial.toString(),
        'SensorAvailability(gravity: true, heading: false)',
      );
    });
  });

  group('SensorUnavailable', () {
    test('built at run time', () {
      // Const instances may be built by the compiler, so the constructor's
      // coverage would depend on how the test was compiled.
      final detail = int.parse('2026').toString();
      final e = SensorUnavailable(
        SensorKind.gravity,
        SensorFailure.missing,
        detail: detail,
      );
      expect(e.detail, '2026');
    });

    test('equality and text', () {
      const a = SensorUnavailable(SensorKind.heading, SensorFailure.missing);
      const b = SensorUnavailable(
        SensorKind.gravity,
        SensorFailure.stopped,
        detail: 'no events for 2 s',
      );
      expect(
        a,
        const SensorUnavailable(SensorKind.heading, SensorFailure.missing),
      );
      expect(
        a.hashCode,
        const SensorUnavailable(
          SensorKind.heading,
          SensorFailure.missing,
        ).hashCode,
      );
      expect(a == b, isFalse);
      expect(a, isA<Exception>());
      expect(a.toString(), 'SensorUnavailable(heading, missing)');
      expect(
        b.toString(),
        'SensorUnavailable(gravity, stopped, no events for 2 s)',
      );
    });
  });
}
