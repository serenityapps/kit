import 'files.dart';

/// One entry of a `pubspec.lock`.
class LockedPackage {
  LockedPackage({
    required this.name,
    required this.source,
    required this.version,
    required this.description,
  });

  final String name;

  /// `hosted`, `git`, `path` or `sdk`.
  final String source;
  final String version;
  final Map<String, Object?> description;

  String? get url => description['url']?.toString();
  String? get resolvedRef => description['resolved-ref']?.toString();
  String? get sha256 => description['sha256']?.toString();

  /// How the entry is pinned, for messages: `1.2.3 (hosted)`.
  String get pin => switch (source) {
    'git' => '$version (git $url @ $resolvedRef)',
    _ => '$version ($source)',
  };
}

/// Reads the `packages:` section of a `pubspec.lock`.
Map<String, LockedPackage> readLock(String path) {
  final doc = readYamlMap(path);
  final packages = mapAt(doc, 'packages', path);
  return {
    for (final e in packages.entries)
      e.key: _entry(e.key, e.value, '$path: ${e.key}'),
  };
}

LockedPackage _entry(String name, Object? value, String where) {
  if (value is! Map<String, Object?>) {
    throw ToolException('$where is not a map');
  }
  final description = value['description'];
  return LockedPackage(
    name: name,
    source: stringAt(value, 'source', where),
    version: stringAt(value, 'version', where),
    description: description is Map<String, Object?>
        ? description
        : {'name': description},
  );
}
