import 'angles.dart';
import 'samples.dart';
import 'vector3.dart';

/// Turns raw gravity samples into smoothed [TiltReading]s: a low-pass on the
/// gravity vector (time-based, like `CircularSmoother`, so the same at any
/// sample rate), then pitch and roll from the smoothed vector. Smoothing the
/// vector rather than the angles keeps it right near upright and flat. A
/// sample not newer than the previous one is ignored.
final class TiltFilter {
  /// [timeConstant] must not be negative; zero passes samples through.
  TiltFilter({this.timeConstant = const Duration(milliseconds: 100)}) {
    checkNotNegative(timeConstant, 'timeConstant');
  }

  final Duration timeConstant;

  TiltReading? _reading;

  /// The newest reading, null before the first sample.
  TiltReading? get reading => _reading;

  /// Feeds one sample and returns the smoothed reading.
  TiltReading add(GravitySample sample) {
    final previous = _reading;
    if (previous == null) {
      return _reading = TiltReading.fromGravity(sample.g, sample.timestamp);
    }
    if (sample.timestamp <= previous.timestamp) return previous;
    final w = lowPassWeight(
      sample.timestamp - previous.timestamp,
      timeConstant,
    );
    final p = previous.gravity;
    final g = sample.g;
    return _reading = TiltReading.fromGravity(
      Vector3(
        p.x + w * (g.x - p.x),
        p.y + w * (g.y - p.y),
        p.z + w * (g.z - p.z),
      ),
      sample.timestamp,
    );
  }

  /// Forgets the state; the next sample starts fresh.
  void reset() => _reading = null;
}
