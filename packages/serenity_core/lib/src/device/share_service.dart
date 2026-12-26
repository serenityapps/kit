import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../architecture/log.dart';
import '../architecture/result.dart';
import '../native/share_plus_port.dart';

/// A file to share: its [bytes] or a local [path], its MIME type and the
/// file name the receiving app sees.
@immutable
final class ShareFile {
  const ShareFile.bytes(
    Uint8List this.bytes, {
    required this.mime,
    required this.name,
  }) : path = null;

  const ShareFile.path(
    String this.path, {
    required this.mime,
    required this.name,
  }) : bytes = null;

  final Uint8List? bytes;
  final String? path;
  final String mime;

  /// Suggested file name, e.g. `units-export.json`.
  final String name;

  /// Leaves out [path] and [name]: they can be user content (ENGINEERING §7).
  @override
  String toString() => 'ShareFile($mime)';
}

/// How the share sheet ended. Android and iOS can't always tell, so
/// [unknown] is common and is not a failure.
enum ShareOutcome { shared, dismissed, unknown }

/// Opens the system share sheet. Sharing is always the user's act: call it
/// only from a tap.
///
/// On iPad the sheet is a popover and needs [origin], the global rectangle of
/// the button that opened it; without it iPadOS refuses to show the sheet.
abstract interface class ShareService {
  Future<Result<ShareOutcome>> shareText(String text, {Rect? origin});

  Future<Result<ShareOutcome>> shareFile(ShareFile file, {Rect? origin});

  /// [files] must not be empty.
  Future<Result<ShareOutcome>> shareFiles(
    List<ShareFile> files, {
    Rect? origin,
  });
}

/// The share sheet through share_plus.
class SystemShareService implements ShareService {
  SystemShareService({SharePort port = const SharePlusPort()}) : _port = port;

  final SharePort _port;

  @override
  Future<Result<ShareOutcome>> shareText(String text, {Rect? origin}) {
    if (text.isEmpty) throw ArgumentError.value(text, 'text', 'is empty');
    return _share(ShareParams(text: text, sharePositionOrigin: origin));
  }

  @override
  Future<Result<ShareOutcome>> shareFile(ShareFile file, {Rect? origin}) =>
      shareFiles([file], origin: origin);

  @override
  Future<Result<ShareOutcome>> shareFiles(
    List<ShareFile> files, {
    Rect? origin,
  }) {
    if (files.isEmpty) throw ArgumentError.value(files, 'files', 'is empty');
    return _share(
      ShareParams(
        files: [for (final f in files) _xFile(f)],
        // XFile.fromData ignores names off the web; overrides apply everywhere.
        fileNameOverrides: [for (final f in files) f.name],
        sharePositionOrigin: origin,
      ),
    );
  }

  static XFile _xFile(ShareFile f) {
    final bytes = f.bytes;
    return bytes != null
        ? XFile.fromData(bytes, mimeType: f.mime)
        : XFile(f.path!, mimeType: f.mime);
  }

  Future<Result<ShareOutcome>> _share(ShareParams params) async {
    try {
      final result = await _port.share(params);
      return Result.ok(switch (result.status) {
        ShareResultStatus.success => ShareOutcome.shared,
        ShareResultStatus.dismissed => ShareOutcome.dismissed,
        ShareResultStatus.unavailable => ShareOutcome.unknown,
      });
    } on PlatformException catch (e, s) {
      Log.warn('Share sheet failed', e, s);
      return Result.error(e, s);
    }
  }
}

/// Port over share_plus' share sheet.
abstract interface class SharePort {
  Future<ShareResult> share(ShareParams params);
}
