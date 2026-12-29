import 'dart:async';

import 'package:serenity_time/serenity_time.dart';

import '../orientation_source.dart';
import '../samples.dart';
import '../tilt_filter.dart';
import 'sensor_fixture.dart';

/// An [OrientationSource] driven by the test: emit samples one by one, play a
/// [SensorFixture], or replay one on a `FakeClock` at its own sample times.
///
/// `tilt` is derived from the emitted gravity through a [TiltFilter] (by
/// default with no smoothing, so a reading equals
/// `TiltReading.fromGravity(sample)`), while `tilt` has a listener. Like a
/// real sensor, samples emitted while a stream has no listener are dropped.
/// Streams are broadcast streams that deliver asynchronously.
final class FakeOrientationSource implements OrientationSource {
  FakeOrientationSource({
    this.reportedAvailability = SensorAvailability.all,
    TiltFilter? tiltFilter,
  }) : _filter = tiltFilter ?? TiltFilter(timeConstant: Duration.zero) {
    _tilt = _controller<TiltReading>(_filter.reset);
    _rawGravity = _controller<GravitySample>(null);
    _heading = _controller<Heading>(null);
  }

  /// What [availability] answers; change it between calls if needed.
  SensorAvailability reportedAvailability;

  final TiltFilter _filter;
  late final StreamController<TiltReading> _tilt;
  late final StreamController<GravitySample> _rawGravity;
  late final StreamController<Heading> _heading;

  /// How often [availability] was called.
  int availabilityCalls = 0;

  /// Every rate passed to [setRate], in order.
  final List<SensorRate> rates = [];

  /// How many times a stream got its first listener (a sensor started).
  int starts = 0;

  /// How many times a stream lost its last listener (a sensor stopped).
  int stops = 0;

  StreamController<T> _controller<T>(void Function()? onStop) =>
      StreamController<T>.broadcast(
        onListen: () => starts++,
        onCancel: () {
          stops++;
          onStop?.call();
        },
      );

  @override
  Stream<TiltReading> get tilt => _tilt.stream;

  @override
  Stream<GravitySample> get rawGravity => _rawGravity.stream;

  @override
  Stream<Heading> get heading => _heading.stream;

  @override
  Future<SensorAvailability> availability() async {
    availabilityCalls++;
    return reportedAvailability;
  }

  @override
  void setRate(SensorRate rate) => rates.add(rate);

  /// The last rate set, null before any.
  SensorRate? get rate => rates.isEmpty ? null : rates.last;

  /// Whether `tilt` has a listener.
  bool get tiltActive => _tilt.hasListener;

  /// Whether `rawGravity` has a listener.
  bool get rawGravityActive => _rawGravity.hasListener;

  /// Whether `heading` has a listener.
  bool get headingActive => _heading.hasListener;

  /// Emits [sample] on `rawGravity` and its filtered reading on `tilt`.
  void emitGravity(GravitySample sample) {
    _rawGravity.add(sample);
    if (_tilt.hasListener) _tilt.add(_filter.add(sample));
  }

  /// Emits [sample] on `heading`.
  void emitHeading(Heading sample) => _heading.add(sample);

  /// Emits [error] on the streams of its sensor: `tilt` and `rawGravity` for
  /// [SensorKind.gravity], `heading` for [SensorKind.heading].
  void emitError(SensorUnavailable error) {
    switch (error.sensor) {
      case SensorKind.gravity:
        _tilt.addError(error);
        _rawGravity.addError(error);
      case SensorKind.heading:
        _heading.addError(error);
    }
  }

  /// Emits every sample of [fixture] now, in timestamp order (gravity before
  /// heading at equal times). Each stream delivers its own samples in that
  /// order; the streams are independent, so a listener on two of them may see
  /// their events interleaved differently.
  void play(SensorFixture fixture) {
    for (final emit in _timeline(fixture)) {
      emit.$2();
    }
  }

  /// Emits the samples of [fixture] on [clock] at their own times relative
  /// to the earliest one (samples at that time are emitted at once);
  /// completes after the last. With a `FakeClock`, `elapse` drives it.
  Future<void> replay(SensorFixture fixture, Clock clock) {
    final timeline = _timeline(fixture);
    if (timeline.isEmpty) return Future.value();
    final start = timeline.first.$1;
    final done = Completer<void>();
    var left = timeline.length;
    for (final (at, emit) in timeline) {
      void fire() {
        emit();
        if (--left == 0) done.complete();
      }

      if (at == start) {
        fire();
      } else {
        clock.timer(at - start, fire);
      }
    }
    return done.future;
  }

  List<(Duration, void Function())> _timeline(SensorFixture fixture) => [
    for (final g in fixture.gravity) (g.timestamp, () => emitGravity(g)),
    for (final h in fixture.heading) (h.timestamp, () => emitHeading(h)),
  ]..sort((a, b) => a.$1.compareTo(b.$1));

  /// Closes every stream.
  Future<void> dispose() async {
    await Future.wait([_tilt.close(), _rawGravity.close(), _heading.close()]);
  }
}
