import 'package:flutter/services.dart';

import '../native_orientation_source.dart';

/// Adapter: [SensorsPort] on serenity_sensors' own channels (PLT-17b).
class ChannelSensorsPort implements SensorsPort {
  const ChannelSensorsPort();
  static const _methods = MethodChannel('serenityapps/sensors');
  static const _gravity = EventChannel('serenityapps/sensors/gravity');
  static const _heading = EventChannel('serenityapps/sensors/heading');
  @override
  Stream<Object?> gravity() => _gravity.receiveBroadcastStream();
  @override
  Stream<Object?> heading() => _heading.receiveBroadcastStream();
  @override
  Future<Object?> availability() =>
      _methods.invokeMethod<Object?>('availability');
  @override
  Future<void> setRate(String rate) =>
      _methods.invokeMethod<void>('setRate', {'rate': rate});
}
