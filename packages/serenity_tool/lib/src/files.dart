import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

/// A problem with the tool's input (a missing or malformed file), as opposed to
/// a rule the project breaks.
class ToolException implements Exception {
  ToolException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Joins path parts with `/`, which every platform the tool runs on accepts.
String join(String a, String b) => a.endsWith('/') ? '$a$b' : '$a/$b';

/// Reads a YAML file whose top level is a map, as plain Dart maps and lists.
Map<String, Object?> readYamlMap(String path) {
  final file = File(path);
  if (!file.existsSync()) throw ToolException('missing $path');
  final YamlNode doc;
  try {
    doc = loadYamlNode(file.readAsStringSync(), sourceUrl: file.uri);
  } on YamlException catch (e) {
    throw ToolException('cannot parse $path: ${e.message}');
  }
  final plain = plainYaml(doc);
  if (plain is! Map<String, Object?>) {
    throw ToolException('$path: top level is not a map');
  }
  return plain;
}

/// Converts `package:yaml` nodes to plain maps (string keys), lists and
/// scalars. Numbers keep their source text, so an unquoted all-digit commit
/// SHA isn't read as a float.
Object? plainYaml(YamlNode node) => switch (node) {
  YamlMap() => {
    for (final e in node.nodes.entries)
      (e.key as YamlNode).value.toString(): plainYaml(e.value),
  },
  YamlList() => [for (final v in node.nodes) plainYaml(v)],
  YamlScalar(value: num()) => node.span.text,
  _ => node.value,
};

/// A map value or an empty map when absent; throws when it is not a map.
Map<String, Object?> mapAt(Map<String, Object?> m, String key, String where) {
  final v = m[key];
  if (v == null) return const {};
  if (v is Map<String, Object?>) return v;
  throw ToolException('$where: `$key` is not a map');
}

/// A list value or an empty list when absent; throws when it is not a list.
List<Object?> listAt(Map<String, Object?> m, String key, String where) {
  final v = m[key];
  if (v == null) return const [];
  if (v is List<Object?>) return v;
  throw ToolException('$where: `$key` is not a list');
}

/// A required scalar, as a string.
String stringAt(Map<String, Object?> m, String key, String where) {
  final v = m[key];
  if (v == null || v is Map || v is List) {
    throw ToolException('$where: `$key` is missing or not a value');
  }
  return v.toString();
}

/// Package name to absolute root directory, from a
/// `.dart_tool/package_config.json`.
Map<String, String> readPackageRoots(String packageConfigPath) {
  final file = File(packageConfigPath);
  if (!file.existsSync()) {
    throw ToolException(
      'missing $packageConfigPath: run `flutter pub get` first',
    );
  }
  final base = Uri.directory(file.parent.absolute.path);
  final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  final roots = <String, String>{};
  for (final p
      in (json['packages']! as List<Object?>).cast<Map<String, Object?>>()) {
    var dir = base.resolve(p['rootUri']! as String).toFilePath();
    if (dir.endsWith('/')) dir = dir.substring(0, dir.length - 1);
    roots[p['name']! as String] = dir;
  }
  return roots;
}
