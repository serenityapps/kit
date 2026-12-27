import 'dart:convert';

import '../files.dart';
import '../lockfile.dart';

final _sha = RegExp(r'^[0-9a-f]{40}$');

/// Whether [s] is a full 40-character lowercase commit SHA.
bool isSha(String? s) => s != null && _sha.hasMatch(s);

/// The one kit SHA every `serenity_*` dependency of [pubspec] names, or null
/// when it has none; fails when they differ.
String? kitRef(Map<String, Object?> pubspec) {
  final refs = <String>{};
  for (final section in ['dependencies', 'dev_dependencies']) {
    for (final e in mapAt(pubspec, section, 'pubspec.yaml').entries) {
      if (!e.key.startsWith('serenity_')) continue;
      final spec = e.value;
      final git = spec is Map<String, Object?> ? spec['git'] : null;
      refs.add('${git is Map<String, Object?> ? git['ref'] : null}');
    }
  }
  if (refs.length > 1) {
    throw ToolException(
      'serenity_* refs differ (${refs.join(', ')}); make them one kit SHA',
    );
  }
  return refs.isEmpty ? null : refs.single;
}

final _topKey = RegExp(r'^\S');

/// [text] (a pubspec) with `environment.sdk`/`flutter` set to [sdk] and
/// [flutter], and every [fromRef] replaced by [toRef]. Formatting and
/// comments elsewhere stay as they are.
String rewritePubspec(
  String text, {
  required String sdk,
  required String flutter,
  String? fromRef,
  String? toRef,
}) {
  if (fromRef != null && toRef != null) {
    text = text.replaceAll(fromRef, toRef);
  }
  final lines = text.split('\n');
  final env = lines.indexWhere((l) => RegExp(r'^environment:\s*$').hasMatch(l));
  if (env < 0) {
    final end = text.endsWith('\n') ? '' : '\n';
    return '$text${end}environment:\n  sdk: $sdk\n  flutter: $flutter\n';
  }
  var end = env + 1;
  while (end < lines.length &&
      (lines[end].trim().isEmpty || !_topKey.hasMatch(lines[end]))) {
    end++;
  }
  var indent = '  ';
  final want = {'sdk': sdk, 'flutter': flutter};
  for (var i = env + 1; i < end; i++) {
    final m = RegExp(r'^(\s+)(sdk|flutter):').firstMatch(lines[i]);
    if (m == null) continue;
    indent = m.group(1)!;
    lines[i] = '$indent${m.group(2)}: ${want.remove(m.group(2))}';
  }
  lines.insertAll(env + 1, [
    for (final e in want.entries) '$indent${e.key}: ${e.value}',
  ]);
  return lines.join('\n');
}

/// The app lock seeded with the kit lock (PLATFORM §3.1 mechanism 3, §3.3),
/// or null when the app lock already agrees with the kit lock at [sha], so a
/// second sync after `flutter pub get` changes nothing.
///
/// Seeded = every third-party entry of the kit lock + the app's SDK entries
/// the kit lock lacks + the app's `serenity_*` entries at [sha]. `flutter pub
/// get` then keeps those versions and drops what the app doesn't use.
String? seedLock({
  required String appLockPath,
  required String kitLockPath,
  required String sha,
}) {
  final app = readLock(appLockPath);
  final kit = readLock(kitLockPath);
  final consistent = app.values.every(
    (p) => p.name.startsWith('serenity_')
        ? p.source == 'git' &&
              p.resolvedRef == sha &&
              p.description['ref'] == sha
        : p.source == 'sdk' ||
              (kit[p.name] != null &&
                  kit[p.name]!.pin == p.pin &&
                  kit[p.name]!.url == p.url),
  );
  if (consistent) return null;
  final appRaw = mapAt(readYamlMap(appLockPath), 'packages', appLockPath);
  final kitDoc = readYamlMap(kitLockPath);
  final kitRaw = mapAt(kitDoc, 'packages', kitLockPath);
  Map<String, Object?> entry(Object? v) => v! as Map<String, Object?>;
  final seeded = <String, Map<String, Object?>>{
    for (final e in kitRaw.entries)
      if (!e.key.startsWith('serenity_'))
        e.key: {
          ...entry(e.value),
          'dependency':
              (appRaw[e.key] as Map<String, Object?>?)?['dependency'] ??
              'transitive',
        },
    for (final e in appRaw.entries)
      if (e.key.startsWith('serenity_'))
        e.key: {
          ...entry(e.value),
          'description': {
            ...mapAt(entry(e.value), 'description', appLockPath),
            'ref': sha,
            'resolved-ref': sha,
          },
        }
      else if (app[e.key]!.source == 'sdk' && !kitRaw.containsKey(e.key))
        e.key: entry(e.value),
  };
  return writeLock(seeded, mapAt(kitDoc, 'sdks', kitLockPath));
}

/// A `pubspec.lock` in pub's layout; every scalar double-quoted.
String writeLock(
  Map<String, Map<String, Object?>> packages,
  Map<String, Object?> sdks,
) {
  final b = StringBuffer()
    ..writeln('# Seeded by serenity_tool sync from the kit lock; run')
    ..writeln('# `flutter pub get` to finish it (PLATFORM §3.3).')
    ..writeln('packages:');
  for (final name in packages.keys.toList()..sort()) {
    final p = packages[name]!;
    b.writeln('  $name:');
    for (final key in p.keys.toList()..sort()) {
      final v = p[key];
      if (v is Map<String, Object?>) {
        b.writeln('    $key:');
        for (final k in v.keys.toList()..sort()) {
          b.writeln('      $k: ${jsonEncode('${v[k]}')}');
        }
      } else {
        b.writeln('    $key: ${jsonEncode('$v')}');
      }
    }
  }
  b.writeln('sdks:');
  for (final k in sdks.keys.toList()..sort()) {
    b.writeln('  $k: ${jsonEncode('${sdks[k]}')}');
  }
  return b.toString();
}

/// Lock entries of [lock] named `serenity_*`.
Iterable<LockedPackage> kitEntries(Map<String, LockedPackage> lock) =>
    lock.values.where((p) => p.name.startsWith('serenity_'));

/// [text] (a pubspec) with a `name: constraint` line for each entry of
/// [add] in its block-style `dev_dependencies:`, each before the first entry
/// that sorts after it (`sort_pub_dependencies`), else after the last one;
/// the section is appended when the pubspec has none. Nothing else changes.
String addDevDependencies(String text, Map<String, String> add) {
  if (add.isEmpty) return text;
  final lines = text.split('\n');
  final at = lines.indexWhere((l) => l.startsWith('dev_dependencies:'));
  if (at < 0) {
    final end = text.endsWith('\n') ? '' : '\n';
    final names = add.keys.toList()..sort();
    return '$text$end\ndev_dependencies:\n'
        '${[for (final n in names) '  $n: ${add[n]}\n'].join()}';
  }
  if (lines[at].trim() != 'dev_dependencies:') {
    throw ToolException(
      'pubspec.yaml: write dev_dependencies as a block (one package per line) '
      'so sync can add ${add.keys.join(', ')}',
    );
  }
  for (final e in add.entries) {
    var end = at + 1;
    while (end < lines.length &&
        (lines[end].trim().isEmpty || !_topKey.hasMatch(lines[end]))) {
      end++;
    }
    // After the last entry, before blank lines ending the block.
    while (lines[end - 1].trim().isEmpty) {
      end--;
    }
    final entries = [
      for (var i = at + 1; i < end; i++)
        if (_entry.firstMatch(lines[i]) case final m?) (i, m.group(1)!),
    ];
    final next = entries.where((x) => x.$2.compareTo(e.key) > 0).firstOrNull;
    lines.insert(next?.$1 ?? end, '  ${e.key}: ${e.value}');
  }
  return lines.join('\n');
}

final _entry = RegExp(r'^  ([A-Za-z0-9_]+):');

/// The package whose build hook reads `no_xiph_libs` (kit ADR 0010).
const soloudPackage = 'flutter_soloud';

/// The pubspec block that builds SoLoud without the Xiph codecs. Hooks read
/// `user_defines` from the root pubspec only (the app, or the kit workspace).
const noXiphBlock =
    'hooks:\n'
    '  user_defines:\n'
    '    $soloudPackage:\n'
    '      no_xiph_libs: true\n';

/// Whether [pubspec] sets `hooks.user_defines.flutter_soloud.no_xiph_libs`
/// to `true`.
bool hasNoXiph(Map<String, Object?> pubspec) {
  const where = 'pubspec.yaml';
  final hooks = mapAt(pubspec, 'hooks', where);
  final defines = mapAt(hooks, 'user_defines', 'hooks');
  return mapAt(defines, soloudPackage, 'hooks.user_defines')['no_xiph_libs'] ==
      true;
}

/// [text] (a pubspec) with [noXiphBlock] appended when [lock] has
/// [soloudPackage] and [pubspec] doesn't set it yet; fails when the pubspec
/// already has a `hooks:` section, which sync doesn't merge into.
String addNoXiph(
  String text,
  Map<String, Object?> pubspec,
  Map<String, LockedPackage> lock,
) {
  if (!lock.containsKey(soloudPackage) || hasNoXiph(pubspec)) return text;
  if (pubspec.containsKey('hooks')) {
    throw ToolException(
      'pubspec.yaml has a hooks section without '
      'user_defines.$soloudPackage.no_xiph_libs: true; add it there (kit ADR '
      '0010)',
    );
  }
  final end = text.endsWith('\n') ? '' : '\n';
  return '$text$end\n$noXiphBlock';
}
