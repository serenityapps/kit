import 'dart:math' as math;

import 'package:meta/meta.dart';

/// Standard gravity, 9.80665 m/s².
const double standardGravity = 9.80665;

/// A 3D vector in the device frame used by every serenity_sensors type: `x`
/// toward the right edge of the screen, `y` toward the screen's current top,
/// `z` out of the screen toward the viewer. The frame follows the display
/// rotation (the native side remaps it), so "top" is the top of what the user
/// sees. Gravity is in m/s² and points away from the ground, as an
/// accelerometer at rest reports it: flat on a table, face up, it is
/// `(0, 0, 9.81)`; held upright in front of the face, `(0, 9.81, 0)`.
@immutable
final class Vector3 {
  const Vector3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  /// The vector's magnitude.
  double get length => math.sqrt(x * x + y * y + z * z);

  @override
  bool operator ==(Object other) =>
      other is Vector3 && other.x == x && other.y == y && other.z == z;

  @override
  int get hashCode => Object.hash(x, y, z);

  @override
  String toString() => 'Vector3($x, $y, $z)';
}
