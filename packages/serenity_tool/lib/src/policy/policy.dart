import 'dart:io';

import '../check/check.dart' show Project;
import '../files.dart';
import '../finding.dart';
import '../kit.dart';
import 'dart_source.dart';
import 'exports.dart';

/// One Dart file under a package's `lib/`.
class LibFile {
  LibFile(this.package, this.path, this.rel)
    : source = DartSource(File(path).readAsStringSync());

  /// Package name (the app's name in app mode).
  final String package;
  final String path;

  /// Path relative to the repo root, for messages.
  final String rel;
  final DartSource source;

  String at(int line) => '$rel:$line';
}

/// `serenity_tool policy` (ENGINEERING §13.4, PLATFORM §1, §2, §2.3): source
/// rules over `lib/` of every kit member (kit mode) or of the app.
List<Finding> checkPolicy(Project project, KitRules rules) {
  if (project.isKit) return _kit(project, rules);
  final serenity = join(project.dir, 'serenity.yaml');
  final network =
      File(serenity).existsSync() && readYamlMap(serenity)['network'] == true;
  final files = libFiles(project.dir, project.dir, appName(project));
  return [
    for (final f in files) ...[
      ...materialImports(f),
      ...appImports(f),
      if (!network) ...networkApis(f, rules),
      ...timeSources(f, exempt: false),
      ...prefKeys(f),
      ...nativePorts(f),
      ...coverageIgnores(f),
    ],
  ];
}

String appName(Project p) => stringAt(p.pubspec, 'name', 'pubspec.yaml');

List<Finding> _kit(Project kit, KitRules rules) {
  final members = <String, Map<String, Object?>>{};
  final files = <LibFile>[];
  for (final m in listAt(kit.pubspec, 'workspace', kit.dir)) {
    final dir = join(kit.dir, m.toString());
    final pubspec = readYamlMap(join(dir, 'pubspec.yaml'));
    final name = stringAt(pubspec, 'name', join(dir, 'pubspec.yaml'));
    members[name] = pubspec;
    files.addAll(libFiles(kit.dir, dir, name));
  }
  return [
    for (final e in members.entries)
      ...layerDependencies(e.key, e.value, rules),
    for (final f in files) ...[
      ...layerImports(f, rules),
      ...materialImports(f),
      ...networkApis(f, rules),
      ...timeSources(f, exempt: true),
      ...prefKeys(f),
      ...nativePorts(f),
      ...coverageIgnores(f),
    ],
    ...nameClashes(kit, members.keys),
    ...importEverything(kit, members.keys),
  ];
}

/// Every `.dart` file under `<dir>/lib`, sorted.
List<LibFile> libFiles(String root, String dir, String package) {
  final lib = Directory(join(dir, 'lib'));
  if (!lib.existsSync()) return const [];
  final paths =
      lib
          .listSync(recursive: true)
          .whereType<File>()
          .map((f) => f.path)
          .where((p) => p.endsWith('.dart'))
          .toList()
        ..sort();
  return [
    for (final p in paths) LibFile(package, p, p.substring(root.length + 1)),
  ];
}

// ---------------------------------------------------------------- layers

const foundation = {'serenity_time', 'serenity_text'};
const _devOnly = {'serenity_test', 'serenity_tool', 'serenity_versions'};

/// The `serenity_*` packages [package] may import or depend on (PLATFORM §1):
/// foundation nothing, ui foundation, core ui + foundation, permissions (3.5)
/// core + ui + foundation, capability packages those plus permissions and
/// never each other. `serenity_test` may use any runtime package; the tool
/// none; `serenity_versions` anything (it is the resolution probe).
bool mayUse(String package, String other) {
  if (package == other) return true;
  if (package == 'serenity_versions') return true;
  if (_devOnly.contains(other)) return false;
  return switch (package) {
    'serenity_time' || 'serenity_text' || 'serenity_tool' => false,
    'serenity_ui' => foundation.contains(other),
    'serenity_core' => foundation.contains(other) || other == 'serenity_ui',
    'serenity_permissions' =>
      foundation.contains(other) ||
          other == 'serenity_ui' ||
          other == 'serenity_core',
    'serenity_test' => true,
    _ =>
      foundation.contains(other) ||
          other == 'serenity_ui' ||
          other == 'serenity_core' ||
          other == 'serenity_permissions',
  };
}

/// Packages that must stay pure Dart (no Flutter).
bool _pureDart(String package) =>
    foundation.contains(package) || package == 'serenity_tool';

/// Layer rules on a member's pubspec `dependencies`; foundation packages may
/// depend only on `foundation_allowlist`.
List<Finding> layerDependencies(
  String package,
  Map<String, Object?> pubspec,
  KitRules rules,
) {
  final findings = <Finding>[];
  for (final e in mapAt(pubspec, 'dependencies', package).entries) {
    final dep = e.key;
    if (dep.startsWith('serenity_')) {
      if (!mayUse(package, dep)) {
        findings.add(Finding('layer', '$package may not depend on $dep'));
      }
    } else if (_pureDart(package) &&
        (dep == 'flutter' ||
            (e.value is Map && (e.value! as Map)['sdk'] != null))) {
      findings.add(Finding('layer', '$package is pure Dart: no $dep'));
    } else if (foundation.contains(package) &&
        !rules.foundationAllowlist.contains(dep)) {
      findings.add(
        Finding(
          'layer',
          '$package may depend only on foundation_allowlist '
              '${rules.foundationAllowlist.toList()}, not $dep',
        ),
      );
    }
  }
  return findings;
}

String? _package(String uri) =>
    uri.startsWith('package:') ? uri.substring(8).split('/').first : null;

/// Layer rules on a kit file's imports and exports.
List<Finding> layerImports(LibFile f, KitRules rules) {
  final findings = <Finding>[];
  for (final d in f.source.directives) {
    if (d.keyword == 'part') continue;
    final other = _package(d.uri);
    final flutter = other == 'flutter' || d.uri == 'dart:ui';
    if (other != null && other.startsWith('serenity_')) {
      if (!mayUse(f.package, other)) {
        findings.add(
          Finding('layer', '${f.at(d.line)}: ${f.package} may not use $other'),
        );
      }
    } else if (_pureDart(f.package) && flutter) {
      findings.add(
        Finding(
          'layer',
          '${f.at(d.line)}: ${f.package} is pure Dart: ${d.uri}',
        ),
      );
    } else if (foundation.contains(f.package) &&
        other != null &&
        !rules.foundationAllowlist.contains(other)) {
      findings.add(
        Finding(
          'layer',
          '${f.at(d.line)}: ${f.package} may import only foundation_allowlist '
              'packages, not $other',
        ),
      );
    }
  }
  return findings;
}

/// Apps import anything above them, but no dev-only kit package in `lib/`.
List<Finding> appImports(LibFile f) => [
  for (final d in f.source.directives)
    if (_devOnly.contains(_package(d.uri)))
      Finding(
        'layer',
        '${f.at(d.line)}: ${_package(d.uri)} is dev-only; not in lib/',
      ),
];

/// No Material or Cupertino imports (ENGINEERING §13.4).
List<Finding> materialImports(LibFile f) => [
  for (final d in f.source.directives)
    if (d.uri.startsWith('package:flutter/material') ||
        d.uri.startsWith('package:flutter/cupertino'))
      Finding('material', '${f.at(d.line)}: ${d.uri}'),
];

// ---------------------------------------------------------------- network

/// `dart:io` network types (PLATFORM §3.2, SEC-09).
const networkTypes = {
  'HttpClient',
  'HttpServer',
  'Socket',
  'RawSocket',
  'SecureSocket',
  'RawSecureSocket',
  'ServerSocket',
  'RawServerSocket',
  'SecureServerSocket',
  'RawDatagramSocket',
  'WebSocket',
};

/// Network client packages; `package:http` is the one PLATFORM names.
const networkPackages = {
  'http',
  'http2',
  'dio',
  'web_socket_channel',
  'web_socket',
  'grpc',
  'cronet_http',
  'cupertino_http',
};

/// No `dart:io` network types, network packages or `banned_entry_points`
/// names (bare `name` anywhere, `Type.member` as written) in `lib/`.
List<Finding> networkApis(LibFile f, KitRules rules) {
  final findings = <Finding>[];
  for (final d in f.source.directives) {
    if (networkPackages.contains(_package(d.uri))) {
      findings.add(Finding('network', '${f.at(d.line)}: imports ${d.uri}'));
    }
  }
  final banned = {for (final l in rules.bannedEntryPoints.values) ...l};
  final t = f.source.tokens;
  for (var i = 0; i < t.length; i++) {
    if (!t[i].isIdent()) continue;
    final name = t[i].text;
    final qualified =
        i + 2 < t.length && t[i + 1].isPunct('.') && t[i + 2].isIdent()
        ? '$name.${t[i + 2].text}'
        : null;
    if (networkTypes.contains(name)) {
      findings.add(Finding('network', '${f.at(t[i].line)}: uses $name'));
    } else if (banned.contains(qualified)) {
      findings.add(
        Finding('banned-entry-point', '${f.at(t[i].line)}: $qualified'),
      );
      i += 2;
    } else if (banned.contains(name)) {
      findings.add(Finding('banned-entry-point', '${f.at(t[i].line)}: $name'));
    }
  }
  return findings;
}

// ---------------------------------------------------------------- time

/// No `Timer(`, `Timer.periodic(`, `DateTime.now`, `DateTime.timestamp` or
/// `Stopwatch(` outside `SystemClock` (PLATFORM §2.3): time comes from an
/// injected `Clock`. With [exempt], a `serenity_time` file declaring
/// `SystemClock` is allowed.
List<Finding> timeSources(LibFile f, {required bool exempt}) {
  if (exempt &&
      f.package == 'serenity_time' &&
      f.source.typeDeclarations.any((d) => d.$1 == 'SystemClock')) {
    return const [];
  }
  final t = f.source.tokens;
  final findings = <Finding>[];
  for (var i = 0; i + 1 < t.length; i++) {
    final a = t[i];
    final b = t[i + 1];
    final member = i + 2 < t.length && b.isPunct('.') ? t[i + 2].text : null;
    String? hit;
    if ((a.isIdent('Timer') || a.isIdent('Stopwatch')) && b.isPunct('(')) {
      hit = '${a.text}(';
    } else if (a.isIdent('Timer') && member == 'periodic') {
      hit = 'Timer.periodic';
    } else if (a.isIdent('DateTime') &&
        (member == 'now' || member == 'timestamp')) {
      hit = 'DateTime.$member';
    }
    if (hit != null) {
      findings.add(
        Finding(
          'time-source',
          '${f.at(a.line)}: $hit; take time from an injected Clock',
        ),
      );
    }
  }
  return findings;
}

// ---------------------------------------------------------------- pref keys

const _keyAccessors = {
  'getInt',
  'getBool',
  'getDouble',
  'getString',
  'getStringList',
  'setInt',
  'setBool',
  'setDouble',
  'setString',
  'setStringList',
};
final _lowerCamel = RegExp(r'^[a-z][A-Za-z0-9]*$');

/// No string-literal keys passed to key-value store accessors, and every
/// `PrefKey(` name is one plain lowerCamelCase string literal (PLATFORM §2.3).
/// The file that declares `PrefKey` is exempt.
List<Finding> prefKeys(LibFile f) {
  if (f.source.typeDeclarations.any((d) => d.$1 == 'PrefKey')) {
    return const [];
  }
  final t = f.source.tokens;
  final findings = <Finding>[];
  for (var i = 0; i + 2 < t.length; i++) {
    final a = t[i];
    if (_keyAccessors.contains(a.text) &&
        a.isIdent() &&
        t[i + 1].isPunct('(') &&
        t[i + 2].kind == Kind.string) {
      findings.add(
        Finding(
          'pref-key',
          '${f.at(a.line)}: string-literal key ${t[i + 2].text}; use a PrefKey',
        ),
      );
    }
    if (!a.isIdent('PrefKey')) continue;
    var open = i + 1;
    if (t[open].isPunct('<')) open = f.source.closing(open) + 1;
    if (open + 2 >= t.length || !t[open].isPunct('(')) continue;
    final name = t[open + 1];
    final after = t[open + 2];
    final ok =
        name.value != null &&
        _lowerCamel.hasMatch(name.value!) &&
        (after.isPunct(',') || after.isPunct(')'));
    if (!ok) {
      findings.add(
        Finding(
          'pref-key',
          '${f.at(a.line)}: PrefKey name must be one lowerCamelCase string '
              'literal, got ${name.text}',
        ),
      );
    }
  }
  return findings;
}

// ---------------------------------------------------------------- native

/// Files under `lib/src/native/` (excluded from the coverage gate) stay thin
/// ports: at most 20 lines of code and no branches (PLATFORM §2).
List<Finding> nativePorts(LibFile f) {
  if (!f.path.contains('/lib/src/native/')) return const [];
  final t = f.source.tokens;
  final findings = <Finding>[];
  final lines = {for (final x in t) x.line}.length;
  if (lines > 20) {
    findings.add(
      Finding('native-port', '${f.rel}: $lines lines of code (max 20)'),
    );
  }
  const branchWords = {
    'if',
    'else',
    'switch',
    'case',
    'for',
    'while',
    'do',
    'catch',
  };
  const branchOps = {'??', '??=', '?.', '?..', '&&', '||'};
  for (var i = 0; i < t.length; i++) {
    final x = t[i];
    final branch =
        (x.kind == Kind.ident && branchWords.contains(x.text)) ||
        (x.kind == Kind.punct && branchOps.contains(x.text)) ||
        (x.isPunct('?') && _isTernary(t, i));
    if (branch) {
      findings.add(
        Finding('native-port', '${f.at(x.line)}: branch "${x.text}" in a port'),
      );
    }
  }
  return findings;
}

// A `?` is a conditional (not a nullable type) when a `:` follows at the same
// bracket depth before the expression ends, and it isn't `Type? name =`.
bool _isTernary(List<Token> t, int i) {
  if (i + 2 < t.length &&
      t[i + 1].isIdent() &&
      {'=', ';', ',', ')'}.contains(t[i + 2].text)) {
    return false;
  }
  var depth = 0;
  for (var k = i + 1; k < t.length; k++) {
    final x = t[k];
    if (x.kind != Kind.punct) continue;
    if ('([{'.contains(x.text)) depth++;
    if (')]}'.contains(x.text) && --depth < 0) return false;
    if (depth == 0 && x.text == ':') return true;
    if (depth == 0 && (x.text == ';' || x.text == ',')) return false;
  }
  return false;
}

/// The only coverage exclusion is the `lib/src/native/**` path: no
/// coverage-ignore comments (`// coverage:` + `ignore…`) in `lib/`.
List<Finding> coverageIgnores(LibFile f) => [
  for (final c in f.source.comments)
    if (c.text.contains('coverage:ignore'))
      Finding(
        'native-port',
        '${f.at(c.line)}: coverage:ignore; only lib/src/native/** is '
            'excluded from the coverage gate',
      ),
];

// ---------------------------------------------------------------- names

/// No kit public type name equals one exported by `package:flutter/widgets.dart`
/// or by another kit library (PLATFORM §1).
List<Finding> nameClashes(Project kit, Iterable<String> members) {
  final graph = ExportGraph(kit.packageRoots);
  final flutter = kit.packageRoots['flutter'];
  if (flutter == null) {
    throw ToolException('flutter is not in the kit package_config.json');
  }
  final widgets = graph.exported(join(flutter, 'lib/widgets.dart'));
  final packagesDir = join(kit.dir, 'packages/');
  final declared = <String, Set<String>>{};
  for (final m in members) {
    for (final lib in publicLibraries(kit.packageRoots[m]!)) {
      for (final e in graph.exported(lib).entries) {
        if (!e.value.startsWith(packagesDir)) continue;
        (declared[e.key] ??= {}).add(e.value);
      }
    }
  }
  final findings = <Finding>[];
  for (final e in declared.entries) {
    final where = [
      for (final p in e.value.toList()..sort()) p.substring(kit.dir.length + 1),
    ];
    if (widgets.containsKey(e.key)) {
      findings.add(
        Finding(
          'name-clash',
          '${e.key} (${where.join(', ')}) is also exported by '
              'package:flutter/widgets.dart',
        ),
      );
    }
    if (e.value.length > 1) {
      findings.add(
        Finding(
          'name-clash',
          '${e.key} is declared and exported by more than one kit library: '
              '${where.join(', ')}',
        ),
      );
    }
  }
  return findings;
}

/// The public libraries of the package at [root]: `lib/*.dart`.
List<String> publicLibraries(String root) {
  final lib = Directory(join(root, 'lib'));
  if (!lib.existsSync()) return const [];
  return lib
      .listSync()
      .whereType<File>()
      .map((f) => f.path)
      .where((p) => p.endsWith('.dart'))
      .toList()
    ..sort();
}

/// The kit test that imports every `serenity_*` library plus
/// `package:flutter/widgets.dart` and must compile (PLATFORM §1).
const importEverythingTest =
    'packages/serenity_versions/test/import_everything_test.dart';

/// That test imports every public library of every member.
List<Finding> importEverything(Project kit, Iterable<String> members) {
  final path = join(kit.dir, importEverythingTest);
  if (!File(path).existsSync()) {
    return const [
      Finding('import-everything', '$importEverythingTest is missing'),
    ];
  }
  final imported = {
    for (final d in DartSource(File(path).readAsStringSync()).directives)
      if (d.keyword == 'import') d.uri,
  };
  final wanted = [
    'package:flutter/widgets.dart',
    for (final m in members)
      for (final lib in publicLibraries(kit.packageRoots[m]!))
        'package:$m/${lib.split('/').last}',
  ];
  return [
    for (final uri in wanted)
      if (!imported.contains(uri))
        Finding(
          'import-everything',
          '$importEverythingTest does not import $uri',
        ),
  ];
}
