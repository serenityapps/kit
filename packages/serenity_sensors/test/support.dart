import 'dart:io';

import 'package:serenity_sensors/serenity_sensors.dart';
import 'package:serenity_sensors/testing.dart';

/// The fixtures under `test/fixtures/sensors/`, by name.
const fixtureNames = [
  'flat',
  'tilted',
  'upright',
  'landscape',
  'face_down',
  'wrap_359_0',
  'pointing_axis_band',
];

SensorFixture fixture(String name) => SensorFixture.parse(
  File('test/fixtures/sensors/$name.json').readAsStringSync(),
);

Duration ms(num v) => Duration(microseconds: (v * 1000).round());

Heading headingAt(
  double pitch, {
  double top = 0,
  double back = 180,
  Duration timestamp = Duration.zero,
}) => Heading(
  headingScreenTop: top,
  headingBackCamera: back,
  pitch: pitch,
  roll: 0,
  accuracy: HeadingAccuracy.high,
  fieldMicroTesla: 48,
  timestamp: timestamp,
);

/// The shortest distance between two angles, in degrees.
double arcDistance(double a, double b) {
  final d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

/// Whether [degrees] lies on the clockwise arc from [from] to [to].
bool onArc(double degrees, double from, double to) {
  final span = (to - from) % 360;
  return (degrees - from) % 360 <= span;
}
