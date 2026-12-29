import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_sensors/serenity_sensors.dart';
import 'package:serenity_sensors/testing.dart';

Map<String, Object?> _heading([Map<String, Object?> changes = const {}]) => {
  't_us': 0,
  'screenTop': 1,
  'backCamera': 181,
  'pitch': 2,
  'roll': 3,
  'accuracy': 'low',
  'fieldMicroTesla': 50,
  ...changes,
};

Map<String, Object?> _doc([Map<String, Object?> changes = const {}]) => {
  'v': 1,
  'name': 'x',
  ...changes,
};

Matcher _formatError(String message) => throwsA(
  isA<FormatException>().having((e) => e.message, 'message', message),
);

void main() {
  group('SensorFixture', () {
    test('reads every field', () {
      final f = SensorFixture.parse('''
        {"v": 1, "name": "n", "description": "d",
         "gravity": [{"t_us": 10, "g": [1, 2.5, 3]}],
         "heading": [{"t_us": 20, "screenTop": 1, "backCamera": 181,
                      "pitch": 2, "roll": 3, "accuracy": "medium",
                      "fieldMicroTesla": 50.5}],
         "expect": {"k": [1]}}''');
      expect(f.name, 'n');
      expect(f.description, 'd');
      expect(f.gravity, [
        const GravitySample(Vector3(1, 2.5, 3), Duration(microseconds: 10)),
      ]);
      expect(f.heading, [
        const Heading(
          headingScreenTop: 1,
          headingBackCamera: 181,
          pitch: 2,
          roll: 3,
          accuracy: HeadingAccuracy.medium,
          fieldMicroTesla: 50.5,
          timestamp: Duration(microseconds: 20),
        ),
      ]);
      expect(f.expect, {
        'k': [1],
      });
    });

    test('optional parts default to empty', () {
      final f = SensorFixture.fromJson(_doc());
      expect(f.description, '');
      expect(f.gravity, isEmpty);
      expect(f.heading, isEmpty);
      expect(f.expect, isEmpty);
      const built = SensorFixture(name: 'built');
      expect(
        (built.description, built.gravity.length, built.heading.length),
        ('', 0, 0),
      );
    });

    test('names the bad field', () {
      final cases = <Object?, String>{
        'not a map': r'$: expected an object',
        _doc({'v': 2}): r'$.v: expected 1, got 2',
        _doc({'extra': 1}): r'$: unknown key "extra"',
        _doc({'name': 3}): r'$.name: expected a string',
        _doc({'description': false}): r'$.description: expected a string',
        _doc({'gravity': 'x'}): r'$.gravity: expected a list',
        _doc({'expect': []}): r'$.expect: expected an object',
        _doc({
          'gravity': [
            {
              't_us': 0,
              'g': [1, 2],
            },
          ],
        }): r'$.gravity[0].g: expected 3 numbers, got 2',
        _doc({
          'gravity': [
            {
              't_us': 0,
              'g': [1, 2, 'z'],
            },
          ],
        }): r'$.gravity[0].g[2]: expected a finite number',
        _doc({
          'gravity': [
            {
              't_us': 0.5,
              'g': [1, 2, 3],
            },
          ],
        }): r'$.gravity[0].t_us: expected whole microseconds',
        _doc({
          'heading': [
            _heading({'accuracy': 'great'}),
          ],
        }): r'$.heading[0].accuracy: expected one of high, medium, low, '
            'unreliable, got great',
        _doc({
          'heading': [
            _heading({'pitch': double.nan}),
          ],
        }): r'$.heading[0].pitch: expected a finite number',
        _doc({
          'heading': [_heading(), 7],
        }): r'$.heading[1]: expected an object',
      };
      for (final e in cases.entries) {
        expect(
          () => SensorFixture.fromJson(e.key),
          _formatError(e.value),
          reason: '${e.key}',
        );
      }
    });
  });

  group('gravityForTilt', () {
    test('is the inverse of TiltReading.fromGravity', () {
      for (final (pitch, roll) in [
        (0.0, 0.0),
        (35.0, -10.0),
        (-0.4, 1.5),
        (88.0, 0.5),
        (0.0, 90.0),
        (-90.0, 0.0),
        (30.0, 60.0),
      ]) {
        for (final faceDown in [false, true]) {
          final g = gravityForTilt(
            pitch: pitch,
            roll: roll,
            faceDown: faceDown,
          );
          final t = TiltReading.fromGravity(g, Duration.zero);
          expect(t.pitch, closeTo(pitch, 1e-9));
          expect(t.roll, closeTo(roll, 1e-9));
          expect(g.length, closeTo(standardGravity, 1e-9));
          if (pitch.abs() < 90 &&
              roll.abs() < 90 &&
              pitch.abs() + roll.abs() < 90) {
            expect(g.z > 0, !faceDown);
          }
        }
      }
    });

    test('takes a magnitude in any unit', () {
      final g = gravityForTilt(pitch: 90, roll: 0, magnitude: 1);
      expect(g.y, 1);
      expect(g.x, 0);
      expect(g.z, closeTo(0, 1e-12));
    });

    test('rejects impossible tilts and non-finite angles', () {
      expect(() => gravityForTilt(pitch: 60, roll: 60), throwsArgumentError);
      expect(() => gravityForTilt(pitch: 91, roll: 0), throwsArgumentError);
      expect(() => gravityForTilt(pitch: 0, roll: -91), throwsArgumentError);
      expect(
        () => gravityForTilt(pitch: double.nan, roll: 0),
        throwsArgumentError,
      );
      expect(
        () => gravityForTilt(pitch: 0, roll: double.infinity),
        throwsArgumentError,
      );
      // sin²(45°) + sin²(45°) is 1 up to rounding: allowed, z is 0.
      expect(gravityForTilt(pitch: 45, roll: 45).z, closeTo(0, 1e-6));
      expect(
        math.sqrt(2) / 2 * standardGravity,
        closeTo(gravityForTilt(pitch: 45, roll: 45).y, 1e-9),
      );
    });
  });
}
