import 'dart:convert';
import 'dart:io';

import 'package:serenity_tool/serenity_tool.dart';
import 'package:serenity_tool/src/lockfile.dart';
import 'package:test/test.dart';

/// Tests run from the package directory.
final String fixtures = '${Directory.current.path}/test/fixtures';

/// The kit this package lives in (the real one).
final String realKit = Directory.current.parent.parent.path;

/// The date every test runs on.
final DateTime today = DateTime(2026, 12, 26);

/// Result of one tool run.
typedef Run = ({int code, String out, String err});

/// Runs the tool in-process with [cwd] (default: the package directory).
Future<Run> tool(List<String> args, {String? cwd, DateTime? now}) async {
  final out = StringBuffer();
  final err = StringBuffer();
  final code = await runTool(
    args,
    out: out,
    err: err,
    cwd: cwd ?? Directory.current.path,
    now: now ?? today,
  );
  return (code: code, out: out.toString(), err: err.toString());
}

/// A fresh temp directory, deleted after the test.
String tempDir() {
  final d = Directory.systemTemp.createTempSync('serenity_tool_test_');
  addTearDown(() => d.deleteSync(recursive: true));
  return d.path;
}

/// Copies directory [from] (recursively) to [to].
void copyDir(String from, String to) {
  Directory(to).createSync(recursive: true);
  for (final e in Directory(from).listSync(recursive: true)) {
    final rel = e.path.substring(from.length);
    if (e is Directory) {
      Directory('$to$rel').createSync(recursive: true);
    } else if (e is File) {
      File('$to$rel')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(e.readAsBytesSync());
    }
  }
}

/// Copies fixture app [name] into a temp dir, lets [edit] change it, then
/// writes the `.dart_tool/package_config.json` pub would write: `serenity_*`
/// inside the fixture kit [kit], third-party packages in the fixture pub
/// cache (minus [unfetched]). Returns the app directory.
String app(
  String name, {
  String kit = 'kit',
  void Function(String dir)? edit,
  Set<String> unfetched = const {},
}) {
  final dir = '${tempDir()}/$name';
  copyDir('$fixtures/apps/$name', dir);
  edit?.call(dir);
  writePackageConfig(dir, kitDir: '$fixtures/$kit', unfetched: unfetched);
  return dir;
}

/// Writes `.dart_tool/package_config.json` for the lock in [dir].
void writePackageConfig(
  String dir, {
  required String kitDir,
  Set<String> unfetched = const {},
}) {
  final lock = readLock('$dir/pubspec.lock');
  final packages = [
    for (final p in lock.values)
      if (p.source != 'sdk' && !unfetched.contains(p.name))
        {
          'name': p.name,
          'rootUri': Uri.directory(
            p.name.startsWith('serenity_')
                ? '$kitDir/packages/${p.name}'
                : '$fixtures/pub_cache/${p.name}-${p.version}',
          ).toString(),
          'packageUri': 'lib/',
        },
  ];
  File('$dir/.dart_tool/package_config.json')
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(jsonEncode({'configVersion': 2, 'packages': packages}));
}

/// Replaces [from] with [to] in file [path]; fails if [from] isn't there.
void replaceIn(String path, Pattern from, String to) {
  final f = File(path);
  final text = f.readAsStringSync();
  expect(text.contains(from), isTrue, reason: '$from not in $path');
  f.writeAsStringSync(text.replaceFirst(from, to));
}

/// Appends a hosted lock entry to the lock in [dir].
void addLockEntry(String dir, String name, String version) {
  replaceIn(
    '$dir/pubspec.lock',
    'packages:\n',
    'packages:\n  $name:\n    dependency: transitive\n    description:\n'
        '      name: $name\n      url: "https://pub.dev"\n'
        '    source: hosted\n    version: "$version"\n',
  );
}

/// The fixture kit for sync with the real kit's templates, so the templates
/// that ship are the ones under test.
String syncKit() {
  final d = '${tempDir()}/kit';
  copyDir('$fixtures/sync/kit', d);
  copyDir('$realKit/templates', '$d/templates');
  return d;
}

/// The fixture app (shaped like units) in a temp dir, pub-configured on [kit].
String syncApp(String kit, {void Function(String dir)? edit}) {
  final dir = '${tempDir()}/sync_app';
  copyDir('$fixtures/sync/app', dir);
  edit?.call(dir);
  writePackageConfig(dir, kitDir: kit);
  return dir;
}

/// Contents of [path] under [dir].
String read(String dir, String path) => File('$dir/$path').readAsStringSync();

/// Makes the sync fixture app in [dir] sell the supporter purchase: a
/// `serenity_billing` dependency at the app's kit ref, in pubspec and lock
/// (kit ADR 0008).
void addBilling(String dir) {
  const ref = '1111111111111111111111111111111111111111';
  replaceIn(
    '$dir/pubspec.yaml',
    '  serenity_core:\n',
    '  serenity_billing:\n'
        '    git: {url: https://github.com/serenityapps/kit, ref: $ref, '
        'path: packages/serenity_billing}\n'
        '  serenity_core:\n',
  );
  replaceIn(
    '$dir/pubspec.lock',
    '  serenity_core:\n',
    '  serenity_billing:\n'
        '    dependency: "direct main"\n'
        '    description:\n'
        '      path: "packages/serenity_billing"\n'
        '      ref: $ref\n'
        '      resolved-ref: $ref\n'
        '      url: "https://github.com/serenityapps/kit"\n'
        '    source: git\n'
        '    version: "0.3.0"\n'
        '  serenity_core:\n',
  );
}
