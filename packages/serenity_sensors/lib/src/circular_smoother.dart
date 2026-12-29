import 'angles.dart';

/// A low-pass filter for angles in degrees that knows 359° and 0° are
/// neighbours: each sample moves the value along the shortest turn, so a
/// heading crossing north never swings through 180°.
///
/// Time-based: a sample's weight is `1 - e^(-dt/timeConstant)`, where `dt` is
/// the time since the previous sample by the samples' own sensor timestamps,
/// so the smoothing is the same at any sample rate and needs no clock. A
/// sample not newer than the previous one is ignored.
final class CircularSmoother {
  /// [timeConstant] must not be negative; zero passes samples through.
  CircularSmoother({required this.timeConstant}) {
    checkNotNegative(timeConstant, 'timeConstant');
  }

  /// How fast the value follows: after one time constant it has moved about
  /// 63% of the way to a new steady angle.
  final Duration timeConstant;

  double? _value;
  Duration? _last;

  /// The smoothed angle in `[0, 360)`, null before the first sample.
  double? get value => _value;

  /// Feeds [degrees] (any finite angle) taken at [timestamp] and returns the
  /// smoothed angle in `[0, 360)`.
  double add(double degrees, Duration timestamp) {
    checkFinite(degrees, 'degrees');
    final value = _value;
    final last = _last;
    if (value == null || last == null) {
      _last = timestamp;
      return _value = wrap360(degrees);
    }
    if (timestamp <= last) return value;
    final w = lowPassWeight(timestamp - last, timeConstant);
    _last = timestamp;
    return _value = wrap360(value + w * shortestTurn(value, degrees));
  }

  /// Forgets the value; the next sample starts fresh.
  void reset() {
    _value = null;
    _last = null;
  }
}
