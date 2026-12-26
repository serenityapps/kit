import 'package:flutter/services.dart';

import '../device/clipboard_service.dart';

/// Adapter: [ClipboardPort] on Flutter's [Clipboard] and core's channel.
class SystemClipboardPort implements ClipboardPort {
  const SystemClipboardPort();
  static const _channel = MethodChannel('serenityapps/clipboard');
  @override
  Future<void> setText(String text) =>
      Clipboard.setData(ClipboardData(text: text));
  @override
  Future<void> setSensitiveText(String text) =>
      _channel.invokeMethod<void>('setSensitive', {'text': text});
}
