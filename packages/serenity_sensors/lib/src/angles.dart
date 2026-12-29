import 'dart:math' as math;

/// Radians to degrees.
const double degreesPerRadian = 180 / math.pi;

/// [degrees] wrapped into `[0, 360)`.
double wrap360(double degrees) {
  final r = degrees % 360;
  // `%` can round a tiny negative input up to exactly 360, and keeps -0.0.
  return r >= 360 || r == 0 ? 0.0 : r;
}

/// The signed shortest turn from [from] to [to], in `[-180, 180)` degrees.
double shortestTurn(double from, double to) => wrap360(to - from + 180) - 180;

/// Throws when [value] is NaN or infinite.
void checkFinite(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
}

/// Throws when [duration] is negative.
void checkNotNegative(Duration duration, String name) {
  if (duration.isNegative) {
    throw ArgumentError.value(duration, name, 'must not be negative');
  }
}

/// The weight a low-pass with time constant [tau] gives a sample that comes
/// [dt] after the previous one: `1 - e^(-dt/tau)`, 1 when [tau] is zero.
double lowPassWeight(Duration dt, Duration tau) => tau == Duration.zero
    ? 1
    : 1 - math.exp(-dt.inMicroseconds / tau.inMicroseconds);
