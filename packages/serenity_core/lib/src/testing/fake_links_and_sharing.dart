import 'dart:ui';

import '../architecture/result.dart';
import '../device/clipboard_service.dart';
import '../device/share_service.dart';
import '../links/safe_launcher.dart';

/// One call to [FakeShareService].
typedef FakeShare = ({String? text, List<ShareFile> files, Rect? origin});

/// Records shares and answers with [result].
class FakeShareService implements ShareService {
  final List<FakeShare> shares = [];

  /// What every call returns.
  Result<ShareOutcome> result = const Result.ok(ShareOutcome.shared);

  @override
  Future<Result<ShareOutcome>> shareText(String text, {Rect? origin}) async {
    shares.add((text: text, files: const [], origin: origin));
    return result;
  }

  @override
  Future<Result<ShareOutcome>> shareFile(ShareFile file, {Rect? origin}) =>
      shareFiles([file], origin: origin);

  @override
  Future<Result<ShareOutcome>> shareFiles(
    List<ShareFile> files, {
    Rect? origin,
  }) async {
    shares.add((text: null, files: List.unmodifiable(files), origin: origin));
    return result;
  }
}

/// Records copies. Set [error] to make them fail (nothing is recorded then).
class FakeClipboardService implements ClipboardService {
  final List<({String text, bool sensitive})> copies = [];

  Exception? error;

  @override
  Future<Result<void>> copy(String text, {bool sensitive = false}) async {
    final e = error;
    if (e != null) return Result.error(e);
    copies.add((text: text, sensitive: sensitive));
    return const Result.ok(null);
  }
}

/// Records what a [SafeLauncher] built on it would open. Set [opens] to false
/// for "no app took it".
class FakeUrlLauncherPort implements UrlLauncherPort {
  final List<Uri> launched = [];

  bool opens = true;

  @override
  Future<bool> launch(Uri uri) async {
    launched.add(uri);
    return opens;
  }
}
