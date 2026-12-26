import 'package:flutter/services.dart';

import '../device/screen_awake.dart';

/// Adapter: [WakelockPort] on core's `serenityapps/screen` channel.
/// The Android and iOS handlers come with PLT-20; until then the call
/// fails with MissingPluginException, which [WakelockScreenAwake] logs.
class ScreenChannelPort implements WakelockPort {
  const ScreenChannelPort();
  static const _channel = MethodChannel('serenityapps/screen');
  @override
  Future<void> setEnabled(bool on) =>
      _channel.invokeMethod<void>('keepOn', {'on': on});
}
