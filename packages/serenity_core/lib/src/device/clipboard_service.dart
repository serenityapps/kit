import 'package:flutter/services.dart';

import '../architecture/log.dart';
import '../architecture/result.dart';
import '../native/clipboard_port.dart';

/// Copies text to the clipboard on a user action. It never reads the
/// clipboard (ENGINEERING §14).
abstract interface class ClipboardService {
  /// [sensitive] is for secrets such as a Wi-Fi password: Android 13+ hides
  /// the preview and keyboard suggestion (`EXTRA_IS_SENSITIVE`); iOS keeps it
  /// on this device and clears it after 2 minutes.
  Future<Result<void>> copy(String text, {bool sensitive = false});
}

/// The system clipboard.
///
/// The native handler for [ClipboardService.copy]'s `sensitive` flag comes
/// with core's native module (PLT-20). Until then a sensitive copy falls back
/// to a plain one and logs that it did.
class SystemClipboardService implements ClipboardService {
  SystemClipboardService({ClipboardPort port = const SystemClipboardPort()})
    : _port = port;

  final ClipboardPort _port;

  @override
  Future<Result<void>> copy(String text, {bool sensitive = false}) async {
    try {
      if (sensitive) {
        try {
          await _port.setSensitiveText(text);
          return const Result.ok(null);
        } on MissingPluginException {
          Log.warn('No native sensitive clipboard; copied as plain text');
        }
      }
      await _port.setText(text);
      return const Result.ok(null);
    } on PlatformException catch (e, s) {
      Log.warn('Clipboard write failed', e, s);
      return Result.error(e, s);
    }
  }
}

/// Port over the system clipboard. Write-only: nothing here reads it.
abstract interface class ClipboardPort {
  Future<void> setText(String text);

  /// Throws [MissingPluginException] until core's native handler lands.
  Future<void> setSensitiveText(String text);
}
