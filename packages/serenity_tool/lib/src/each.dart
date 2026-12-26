import 'dart:convert';
import 'dart:io';

import 'files.dart';

/// One workspace member.
class Member {
  Member(this.name, this.path, this.dir, this.pathDependencies);

  final String name;

  /// Path relative to the kit root, as the workspace list writes it.
  final String path;
  final String dir;

  /// Absolute directories of the `path:` dependencies (main and dev).
  final Set<String> pathDependencies;
}

/// The workspace members of the kit at [kitDir], in workspace order.
List<Member> workspaceMembers(String kitDir) {
  final root = readYamlMap(join(kitDir, 'pubspec.yaml'));
  return [
    for (final m in listAt(root, 'workspace', kitDir))
      _member(kitDir, m.toString()),
  ];
}

Member _member(String kitDir, String path) {
  final dir = _normal(join(kitDir, path));
  final where = join(dir, 'pubspec.yaml');
  final pubspec = readYamlMap(where);
  return Member(stringAt(pubspec, 'name', where), path, dir, {
    for (final section in ['dependencies', 'dev_dependencies'])
      for (final spec in mapAt(pubspec, section, where).values)
        if (spec is Map && spec['path'] != null)
          _normal(join(dir, spec['path'].toString())),
  });
}

String _normal(String path) =>
    Uri.directory(path)
        .normalizePath()
        .toFilePath()
        .replaceFirst(RegExp(r'/$'), '');

/// Root files that change every member's resolution or toolchain.
const sharedFiles = {'pubspec.yaml', 'pubspec.lock', 'platform.yaml'};

/// The members whose files changed, or that depend (through `path:`
/// dependencies, transitively) on a member whose files changed. [changed]
/// are paths relative to the kit root; a change to a [sharedFiles] file
/// selects every member.
List<Member> changedMembers(List<Member> members, Iterable<String> changed) {
  final files = changed.toList();
  if (files.any(sharedFiles.contains)) return members;
  final selected = {
    for (final m in members)
      if (files.any((f) => f.startsWith('${m.path}/'))) m.dir,
  };
  var grew = true;
  while (grew) {
    grew = false;
    for (final m in members) {
      if (!selected.contains(m.dir) &&
          m.pathDependencies.any(selected.contains)) {
        selected.add(m.dir);
        grew = true;
      }
    }
  }
  return [
    for (final m in members)
      if (selected.contains(m.dir)) m,
  ];
}

/// Files changed since the merge base with [base], uncommitted and untracked
/// ones included, relative to the repo root at [dir].
Future<List<String>> changedFiles(String dir, String base) async {
  final diff = await _git(dir, ['diff', '--name-only', '--merge-base', base]);
  final untracked = await _git(dir, [
    'ls-files',
    '--others',
    '--exclude-standard',
  ]);
  return [...diff, ...untracked];
}

Future<List<String>> _git(String dir, List<String> args) async {
  final r = await Process.run('git', args, workingDirectory: dir);
  if (r.exitCode != 0) {
    throw ToolException('git ${args.join(' ')} failed: ${r.stderr}'.trim());
  }
  return const LineSplitter()
      .convert(r.stdout as String)
      .where((l) => l.isNotEmpty)
      .toList();
}

/// Runs a command, streaming its output; returns its exit code.
typedef Runner = Future<int> Function(
  List<String> command,
  String workingDirectory,
  Map<String, String> environment,
  StringSink out,
  StringSink err,
);

/// Runs [command] in [workingDirectory] with [environment] added; 127 when it
/// can't be started.
Future<int> runProcess(
  List<String> command,
  String workingDirectory,
  Map<String, String> environment,
  StringSink out,
  StringSink err,
) async {
  final Process p;
  try {
    p = await Process.start(
      command.first,
      command.sublist(1),
      workingDirectory: workingDirectory,
      environment: environment,
    );
  } on ProcessException catch (e) {
    err.writeln('cannot run ${command.first}: ${e.message}');
    return 127;
  }
  await Future.wait([
    p.stdout.transform(utf8.decoder).forEach(out.write),
    p.stderr.transform(utf8.decoder).forEach(err.write),
  ]);
  return p.exitCode;
}
