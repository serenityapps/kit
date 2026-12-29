import 'dart:math' as math;

import 'package:meta/meta.dart';

import 'angles.dart';
import 'vector3.dart';

/// One unsmoothed gravity sample, as the sensor reported it
/// (`OrientationSource.rawGravity`).
@immutable
final class GravitySample {
  const GravitySample(this.g, this.timestamp);

  /// Gravity in the device frame (see [Vector3]), m/s².
  final Vector3 g;

  /// The sensor event's time, on the sensor's monotonic clock (Android
  /// `SensorEvent.timestamp`, iOS `CMLogItem.timestamp`). Only differences
  /// between samples mean anything; use it for windows by time, never the
  /// time a sample arrived.
  final Duration timestamp;

  @override
  bool operator ==(Object other) =>
      other is GravitySample && other.g == g && other.timestamp == timestamp;

  @override
  int get hashCode => Object.hash(g, timestamp);

  @override
  String toString() => 'GravitySample($g, $timestamp)';
}

/// How the device is tilted relative to the screen's current top
/// (`OrientationSource.tilt`).
///
/// [pitch] is the angle of the screen's top axis above the horizon and [roll]
/// that of its right axis, both in `[-90, 90]` degrees: flat (face up or face
/// down) both are 0; upright in portrait, pitch 90; lying on the left long
/// edge (right edge up), roll 90. Face up or down is the sign of
/// `gravity.z`.
@immutable
final class TiltReading {
  const TiltReading({
    required this.pitch,
    required this.roll,
    required this.gravity,
    required this.timestamp,
  });

  /// The tilt that [gravity] describes. A zero vector reads as flat.
  factory TiltReading.fromGravity(Vector3 gravity, Duration timestamp) {
    final Vector3(:x, :y, :z) = gravity;
    return TiltReading(
      pitch: math.atan2(y, math.sqrt(x * x + z * z)) * degreesPerRadian,
      roll: math.atan2(x, math.sqrt(y * y + z * z)) * degreesPerRadian,
      gravity: gravity,
      timestamp: timestamp,
    );
  }

  /// Degrees the screen's top edge is raised above the horizon (negative:
  /// lowered).
  final double pitch;

  /// Degrees the screen's right edge is raised above the horizon (negative:
  /// lowered).
  final double roll;

  /// Smoothed gravity in the device frame, m/s².
  final Vector3 gravity;

  /// Sensor event time of the newest sample in [gravity].
  final Duration timestamp;

  @override
  bool operator ==(Object other) =>
      other is TiltReading &&
      other.pitch == pitch &&
      other.roll == roll &&
      other.gravity == gravity &&
      other.timestamp == timestamp;

  @override
  int get hashCode => Object.hash(pitch, roll, gravity, timestamp);

  @override
  String toString() =>
      'TiltReading(pitch: $pitch, roll: $roll, $gravity, $timestamp)';
}

/// How far a [Heading] can be trusted (Android sensor accuracy, iOS
/// `CMMagneticField` calibration accuracy).
enum HeadingAccuracy { high, medium, low, unreliable }

/// Which device axis a heading is measured along.
enum PointingAxis {
  /// The screen's top edge, for a phone held flat or tilted.
  screenTop,

  /// The back camera's direction, for a phone held upright.
  backCamera,
}

/// One heading sample (`OrientationSource.heading`). The native side reports
/// both pointing axes; `PointingAxisSelector` picks one in Dart.
@immutable
final class Heading {
  const Heading({
    required this.headingScreenTop,
    required this.headingBackCamera,
    required this.pitch,
    required this.roll,
    required this.accuracy,
    required this.fieldMicroTesla,
    required this.timestamp,
  });

  /// Magnetic heading of the screen's top axis, degrees in `[0, 360)`
  /// clockwise from magnetic north. Meaningless when the phone is upright.
  final double headingScreenTop;

  /// Magnetic heading of the back camera's direction, degrees in `[0, 360)`.
  /// Meaningless when the phone is flat.
  final double headingBackCamera;

  /// Same angles as `TiltReading.pitch` and `.roll`.
  final double pitch;
  final double roll;

  final HeadingAccuracy accuracy;

  /// Magnitude of the magnetic field, µT (about 25 to 65 on Earth; far
  /// outside that means interference).
  final double fieldMicroTesla;

  /// The sensor event's time (see `GravitySample.timestamp`).
  final Duration timestamp;

  /// The heading along [axis].
  double along(PointingAxis axis) => switch (axis) {
    PointingAxis.screenTop => headingScreenTop,
    PointingAxis.backCamera => headingBackCamera,
  };

  @override
  bool operator ==(Object other) =>
      other is Heading &&
      other.headingScreenTop == headingScreenTop &&
      other.headingBackCamera == headingBackCamera &&
      other.pitch == pitch &&
      other.roll == roll &&
      other.accuracy == accuracy &&
      other.fieldMicroTesla == fieldMicroTesla &&
      other.timestamp == timestamp;

  @override
  int get hashCode => Object.hash(
    headingScreenTop,
    headingBackCamera,
    pitch,
    roll,
    accuracy,
    fieldMicroTesla,
    timestamp,
  );

  @override
  String toString() =>
      'Heading(screenTop: $headingScreenTop, backCamera: $headingBackCamera, '
      'pitch: $pitch, roll: $roll, ${accuracy.name}, '
      '$fieldMicroTesla µT, $timestamp)';
}
