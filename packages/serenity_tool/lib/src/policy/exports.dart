import 'dart:io';

import 'dart_source.dart';

/// Follows `export` directives (with `show`/`hide`) and `part`s to find the
/// public type names a library makes visible.
class ExportGraph {
  ExportGraph(this.roots);

  /// Package name → root directory, from `package_config.json`.
  final Map<String, String> roots;
  final _cache = <String, Map<String, String>>{};
  final _sources = <String, DartSource?>{};

  /// Public type name → the file that declares it, for every type visible
  /// through the library at [path]. A name an `export 'dart:…' show` takes
  /// from an SDK library maps to that `dart:` URI.
  Map<String, String> exported(String path) {
    final cached = _cache[path];
    if (cached != null) return cached;
    _cache[path] = const {}; // an export cycle adds nothing new
    final out = <String, String>{};
    final source = _source(path);
    for (final name in source?.publicTypes ?? const <String>[]) {
      out[name] = path;
    }
    for (final d in source?.directives ?? const <Directive>[]) {
      if (d.keyword == 'part') {
        final part = resolve(d.uri, path);
        for (final name in _source(part)?.publicTypes ?? const <String>[]) {
          out[name] = part!;
        }
      }
      if (d.keyword != 'export') continue;
      final names = d.uri.startsWith('dart:')
          ? {
              for (final n in d.show ?? const <String>{})
                if (n.startsWith(RegExp('[A-Z]'))) n: d.uri,
            }
          : exported(resolve(d.uri, path) ?? '');
      for (final e in names.entries) {
        if ((d.show?.contains(e.key) ?? true) && !d.hide.contains(e.key)) {
          out[e.key] = e.value;
        }
      }
    }
    return _cache[path] = out;
  }

  /// The file a `package:` or relative URI in [from] points at; `null` for
  /// other schemes and unknown packages.
  String? resolve(String uri, String from) {
    if (uri.startsWith('package:')) {
      final rest = uri.substring('package:'.length);
      final slash = rest.indexOf('/');
      final root = slash < 0 ? null : roots[rest.substring(0, slash)];
      return root == null ? null : '$root/lib/${rest.substring(slash + 1)}';
    }
    if (uri.contains(':')) return null;
    return File(from).parent.uri.resolve(uri).toFilePath();
  }

  DartSource? _source(String? path) => path == null
      ? null
      : _sources.putIfAbsent(path, () {
          final f = File(path);
          return f.existsSync() ? DartSource(f.readAsStringSync()) : null;
        });
}
