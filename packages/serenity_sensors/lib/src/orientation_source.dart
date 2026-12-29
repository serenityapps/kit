import 'package:meta/meta.dart';

import 'samples.dart';

/// Motion sensors of one phone: tilt, raw gravity and heading, relative to the
/// screen's current top (PLATFORM §2.3, kit ADR 0005). The native
/// implementations (Android rotation vector and gravity, iOS `CMDeviceMotion`)
/// come with PLT-17b and PLT-18; tests use `FakeOrientationSource` from
/// `package:serenity_sensors/testing.dart`.
///
/// Sensors run while a stream has a listener and stop when the last one
/// cancels; stop them in the background through core's
/// `LiveSourceLifecycle`. A sensor that is missing or stops responding is
/// reported as a [SensorUnavailable] error on its streams, never as a silent
/// end.
abstract interface class OrientationSource {
  /// Smoothed tilt (pitch, roll, gravity, timestamp).
  Stream<TiltReading> get tilt;

  /// Unsmoothed gravity with the sensor event time, for averages by time.
  Stream<GravitySample> get rawGravity;

  /// Headings along both pointing axes.
  Stream<Heading> get heading;

  /// Which sensors this phone has. Never prompts; motion sensors need no
  /// permission.
  Future<SensorAvailability> availability();

  /// Sample rate of every stream: [SensorRate.ui] while a screen draws the
  /// readings, [SensorRate.economy] otherwise.
  void setRate(SensorRate rate);
}

/// Sample rates.
enum SensorRate {
  /// About 60 Hz, for live readouts.
  ui,

  /// A few samples per second, to save battery.
  economy,
}

/// Which sensors a phone has.
@immutable
final class SensorAvailability {
  const SensorAvailability({required this.gravity, required this.heading});

  /// Every sensor present.
  static const all = SensorAvailability(gravity: true, heading: true);

  /// No motion sensor at all.
  static const none = SensorAvailability(gravity: false, heading: false);

  /// Gravity (or an accelerometer to derive it from): `tilt` and
  /// `rawGravity` work.
  final bool gravity;

  /// A magnetometer with a fused or fallback orientation: `heading` works.
  final bool heading;

  @override
  bool operator ==(Object other) =>
      other is SensorAvailability &&
      other.gravity == gravity &&
      other.heading == heading;

  @override
  int get hashCode => Object.hash(gravity, heading);

  @override
  String toString() =>
      'SensorAvailability(gravity: $gravity, heading: $heading)';
}

/// The sensor behind a stream.
enum SensorKind {
  /// `tilt` and `rawGravity`.
  gravity,

  /// `heading`.
  heading,
}

/// Why a sensor gives no samples.
enum SensorFailure {
  /// The phone has no such sensor.
  missing,

  /// The sensor started but stopped sending samples.
  stopped,
}

/// The typed error on an [OrientationSource] stream.
@immutable
final class SensorUnavailable implements Exception {
  const SensorUnavailable(this.sensor, this.reason, {this.detail});

  final SensorKind sensor;
  final SensorFailure reason;

  /// Platform detail for logs; never shown to users.
  final String? detail;

  @override
  bool operator ==(Object other) =>
      other is SensorUnavailable &&
      other.sensor == sensor &&
      other.reason == reason &&
      other.detail == detail;

  @override
  int get hashCode => Object.hash(sensor, reason, detail);

  @override
  String toString() =>
      'SensorUnavailable(${sensor.name}, ${reason.name}'
      '${detail == null ? '' : ', $detail'})';
}
