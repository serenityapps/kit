import 'package:flutter/foundation.dart';

/// A file the user picked (photo, document, share), as pickers hand it to
/// the packages that read it (image, pdf). [path] is a local copy the app may
/// read; [name] is for display only and never used to build a path.
@immutable
final class PickedFile {
  const PickedFile({
    required this.path,
    required this.name,
    required this.mime,
    required this.length,
  });

  final String path;
  final String name;

  /// The sniffed MIME type, e.g. `image/jpeg`.
  final String mime;

  /// Size in bytes.
  final int length;

  @override
  bool operator ==(Object other) =>
      other is PickedFile &&
      other.path == path &&
      other.name == name &&
      other.mime == mime &&
      other.length == length;

  @override
  int get hashCode => Object.hash(path, name, mime, length);

  /// Leaves out [path] and [name]: file names are user content and must not
  /// reach the log (ENGINEERING §7).
  @override
  String toString() => 'PickedFile($mime, $length bytes)';
}
