import 'dart:async';

import 'package:flutter/services.dart';
import 'package:meta/meta.dart';

import 'native/sensors_channel.dart';
import 'orientation_source.dart';
import 'samples.dart';
import 'tilt_filter.dart';
import 'vector3.dart';

/// The platform side of [NativeOrientationSource]: serenity_sensors' Android
/// module (PLT-17b; iOS follows in PLT-18). Events are maps with the keys the
/// native side writes; [NativeOrientationSource] decodes them.
abstract interface class SensorsPort {
  /// `{x, y, z, t}`: gravity in the screen frame (m/s²) and the sensor event
  /// time in microseconds. Errors are `PlatformException`s with code
  /// `missing` or `stopped`.
  Stream<Object?> gravity();

  /// `{screenTop, backCamera, pitch, roll, accuracy, field, t}`: degrees,
  /// accuracy 0 (unreliable) to 3 (high), field in µT, time in microseconds.
  Stream<Object?> heading();

  /// `{gravity: bool, heading: bool}`.
  Future<Object?> availability();

  /// `ui` or `economy`.
  Future<void> setRate(String rate);
}

/// The [OrientationSource] on the phone's own sensors (kit ADR 0005, no
/// plugin): on Android the rotation vector with the magnetometer's
/// calibration, the gravity sensor (else a low-passed accelerometer) and an
/// accelerometer plus magnetometer fallback, all remapped by the native side
/// to the screen's current top (PLT-17b).
///
/// `tilt` is `rawGravity` through [TiltFilter] (100 ms by default). Sensors
/// run while a stream has a listener. Where the platform has no native side
/// yet (iOS until PLT-18), every stream reports
/// `SensorUnavailable(…, SensorFailure.missing)` and [availability] answers
/// [SensorAvailability.none].
final class NativeOrientationSource implements OrientationSource {
  NativeOrientationSource({
    @visibleForTesting SensorsPort port = const ChannelSensorsPort(),
    TiltFilter? tiltFilter,
  }) : _port = port,
       _filter = tiltFilter ?? TiltFilter() {
    _rawGravity = _NativeStream(
      this,
      SensorKind.gravity,
      port.gravity(),
      decodeGravity,
    );
    _heading = _NativeStream(
      this,
      SensorKind.heading,
      port.heading(),
      decodeHeading,
    );
    _tilt = StreamController<TiltReading>.broadcast(
      onListen: _startTilt,
      onCancel: _stopTilt,
    );
  }

  final SensorsPort _port;
  final TiltFilter _filter;
  late final _NativeStream<GravitySample> _rawGravity;
  late final _NativeStream<Heading> _heading;
  late final StreamController<TiltReading> _tilt;
  StreamSubscription<GravitySample>? _tiltSubscription;
  Future<bool>? _present;

  @override
  Stream<TiltReading> get tilt => _tilt.stream;

  @override
  Stream<GravitySample> get rawGravity => _rawGravity.stream;

  @override
  Stream<Heading> get heading => _heading.stream;

  @override
  Future<SensorAvailability> availability() async {
    try {
      return decodeAvailability(await _port.availability());
    } on MissingPluginException {
      return SensorAvailability.none;
    }
  }

  @override
  void setRate(SensorRate rate) => unawaited(_setRate(rate));

  Future<void> _setRate(SensorRate rate) async {
    try {
      await _port.setRate(rate.name);
    } on MissingPluginException {
      // No native side on this platform: nothing runs, nothing to pace.
    }
  }

  /// Whether the platform has the native side, asked once: without it an
  /// EventChannel listen fails outside the stream and the stream stays
  /// silent, which [OrientationSource] rules out.
  Future<bool> _nativePresent() => _present ??= _probe();

  Future<bool> _probe() async {
    try {
      await _port.availability();
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return true;
    }
  }

  void _startTilt() {
    _tiltSubscription = rawGravity.listen(
      (sample) => _tilt.add(_filter.add(sample)),
      onError: _tilt.addError,
    );
  }

  Future<void> _stopTilt() async {
    _filter.reset();
    final done = _tiltSubscription?.cancel();
    _tiltSubscription = null;
    await done;
  }
}

/// One native event stream behind a broadcast controller: subscribed to the
/// platform while it has listeners, with platform errors turned into
/// [SensorUnavailable].
final class _NativeStream<T> {
  _NativeStream(this._source, this._kind, this._events, this._decode) {
    _controller = StreamController<T>.broadcast(
      onListen: _start,
      onCancel: _stop,
    );
  }

  final NativeOrientationSource _source;
  final SensorKind _kind;
  final Stream<Object?> _events;
  final T Function(Object?) _decode;
  late final StreamController<T> _controller;
  StreamSubscription<Object?>? _subscription;
  var _generation = 0;

  Stream<T> get stream => _controller.stream;

  Future<void> _start() async {
    final generation = ++_generation;
    final present = await _source._nativePresent();
    if (generation != _generation) return; // cancelled while asking
    if (!present) {
      _controller.addError(
        SensorUnavailable(
          _kind,
          SensorFailure.missing,
          detail: 'no native serenity_sensors on this platform',
        ),
      );
      return;
    }
    _subscription = _events.listen(_onEvent, onError: _onError);
  }

  Future<void> _stop() async {
    _generation++;
    final done = _subscription?.cancel();
    _subscription = null;
    await done;
  }

  void _onEvent(Object? event) {
    final T value;
    try {
      value = _decode(event);
    } on FormatException catch (e, stack) {
      _controller.addError(e, stack);
      return;
    }
    _controller.add(value);
  }

  void _onError(Object error, StackTrace stack) =>
      _controller.addError(sensorError(_kind, error), stack);
}

/// A platform error on a [kind] stream as the typed [SensorUnavailable]:
/// code `missing` (or no native side at all) is [SensorFailure.missing],
/// any other platform code [SensorFailure.stopped]. Other errors pass through.
@visibleForTesting
Object sensorError(SensorKind kind, Object error) => switch (error) {
  MissingPluginException() => SensorUnavailable(
    kind,
    SensorFailure.missing,
    detail: 'no native serenity_sensors on this platform',
  ),
  PlatformException(code: 'missing', :final message) => SensorUnavailable(
    kind,
    SensorFailure.missing,
    detail: message,
  ),
  PlatformException(code: 'stopped', :final message) => SensorUnavailable(
    kind,
    SensorFailure.stopped,
    detail: message,
  ),
  PlatformException(:final code, :final message) => SensorUnavailable(
    kind,
    SensorFailure.stopped,
    detail: message == null ? code : '$code: $message',
  ),
  _ => error,
};

/// A native gravity event (`{x, y, z, t}`).
@visibleForTesting
GravitySample decodeGravity(Object? event) {
  final m = _event(event);
  return GravitySample(
    Vector3(_double(m, 'x'), _double(m, 'y'), _double(m, 'z')),
    Duration(microseconds: _int(m, 't')),
  );
}

/// A native heading event
/// (`{screenTop, backCamera, pitch, roll, accuracy, field, t}`).
@visibleForTesting
Heading decodeHeading(Object? event) {
  final m = _event(event);
  return Heading(
    headingScreenTop: _double(m, 'screenTop'),
    headingBackCamera: _double(m, 'backCamera'),
    pitch: _double(m, 'pitch'),
    roll: _double(m, 'roll'),
    accuracy: switch (_int(m, 'accuracy')) {
      >= 3 => HeadingAccuracy.high,
      2 => HeadingAccuracy.medium,
      1 => HeadingAccuracy.low,
      _ => HeadingAccuracy.unreliable,
    },
    fieldMicroTesla: _double(m, 'field'),
    timestamp: Duration(microseconds: _int(m, 't')),
  );
}

/// A native availability answer (`{gravity, heading}`).
@visibleForTesting
SensorAvailability decodeAvailability(Object? answer) {
  final m = _event(answer);
  return SensorAvailability(
    gravity: _bool(m, 'gravity'),
    heading: _bool(m, 'heading'),
  );
}

Map<Object?, Object?> _event(Object? event) => switch (event) {
  final Map<Object?, Object?> m => m,
  _ => throw FormatException('serenity_sensors: not a map: $event'),
};

double _double(Map<Object?, Object?> m, String key) => switch (m[key]) {
  final num v => v.toDouble(),
  final v => throw FormatException('serenity_sensors: "$key" is $v in $m'),
};

int _int(Map<Object?, Object?> m, String key) => switch (m[key]) {
  final int v => v,
  final v => throw FormatException('serenity_sensors: "$key" is $v in $m'),
};

bool _bool(Map<Object?, Object?> m, String key) => switch (m[key]) {
  final bool v => v,
  final v => throw FormatException('serenity_sensors: "$key" is $v in $m'),
};
