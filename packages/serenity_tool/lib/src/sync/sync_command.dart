import 'dart:io';

import '../args.dart';
import '../check/check.dart';
import '../files.dart';
import '../kit.dart';
import 'ancestry.dart';
import 'plan.dart';
import 'pubspec_edit.dart';

/// `serenity_tool sync` (PLATFORM §3.3, §6). Returns the exit code.
Future<int> runSync(
  List<String> raw,
  StringSink out,
  String cwd, {
  KitGit git = const KitGit(),
}) async {
  final a = Args.parse(
    raw,
    options: {'project', 'kit', 'kit-dir', 'kit-repo', 'app'},
  );
  if (a.rest.isNotEmpty) throw UsageException('unexpected "${a.rest.first}"');
  final sha = a.options['kit'];
  if (sha != null && a.options.containsKey('kit-dir')) {
    throw UsageException('sync takes --kit <sha> or --kit-dir <dir>, not both');
  }
  if (sha != null && !isSha(sha)) {
    throw UsageException('--kit needs a full 40-character lowercase SHA');
  }
  final project = Project(absolute(a.options['project'] ?? cwd, cwd));
  if (project.isKit) throw ToolException('sync runs in an app, not the kit');
  final current = kitRef(project.pubspec);
  if (sha == null) {
    final kitDir = a.options['kit-dir'] != null
        ? absolute(a.options['kit-dir']!, cwd)
        : locateKit(project.dir);
    return _sync(project, kitDir, current, current, a.options['app'], out);
  }
  if (current == null) {
    throw ToolException(
      'pubspec.yaml has no serenity_* dependency to point at kit $sha; add '
      'one (git url $kitUrl, path packages/<name>) first',
    );
  }
  return withKitClone(git, a.options['kit-repo'] ?? kitUrl, (repo) async {
    await requireOnMain(git, repo, sha);
    await requireNoDowngrade(git, repo, sha, current);
    await git.checkout(repo, sha);
    return _sync(project, repo, current, sha, a.options['app'], out);
  });
}

int _sync(
  Project project,
  String kitDir,
  String? from,
  String? to,
  String? app,
  StringSink out,
) {
  final rules = KitRules.load(kitDir);
  final dir = project.dir;
  final planned = planManaged(project, rules, appId: app ?? project.appId);
  final pubspecPath = join(dir, 'pubspec.yaml');
  final pubspecText = File(pubspecPath).readAsStringSync();
  final pubspec = rewritePubspec(
    addNoXiph(
      addDevDependencies(
        pubspecText,
        missingDevDependencies(project.pubspec, rules),
      ),
      project.pubspec,
      project.lock,
    ),
    sdk: rules.dartSdk,
    flutter: rules.flutter,
    fromRef: from,
    toRef: to,
  );
  final lock = to == null
      ? null
      : seedLock(
          appLockPath: join(dir, 'pubspec.lock'),
          kitLockPath: join(kitDir, 'pubspec.lock'),
          sha: to,
        );
  final changed = [
    ...applyPlan(dir, [
      PlannedFile('pubspec.yaml', pubspec),
      if (lock != null) PlannedFile('pubspec.lock', lock),
      ...planned,
    ]),
  ];
  for (final c in changed) {
    out.writeln('  wrote $c');
  }
  out.writeln(
    changed.isEmpty
        ? 'serenity_tool sync: up to date with the kit at $kitDir'
        : 'serenity_tool sync: ${changed.length} file(s) written from the kit '
              'at $kitDir',
  );
  if (changed.contains('pubspec.lock') || changed.contains('pubspec.yaml')) {
    out.writeln('Next: run `flutter pub get`, then `serenity_tool check`.');
  }
  return 0;
}

/// `serenity_tool kit-ancestry`: the local twin of the CI step (PLATFORM
/// §3.2): the app's one kit SHA must be kit `main` or an ancestor of it.
Future<int> runKitAncestry(
  List<String> raw,
  StringSink out,
  String cwd, {
  KitGit git = const KitGit(),
}) async {
  final a = Args.parse(raw, options: {'project', 'kit-repo'});
  if (a.rest.isNotEmpty) throw UsageException('unexpected "${a.rest.first}"');
  final project = Project(absolute(a.options['project'] ?? cwd, cwd));
  final sha = ancestryRef(project.pubspec, project.lock);
  await withKitClone(git, a.options['kit-repo'] ?? kitUrl, (repo) async {
    await requireOnMain(git, repo, sha);
  });
  out.writeln('serenity_tool kit-ancestry: kit $sha is on main');
  return 0;
}

/// [path] made absolute against [cwd] and normalised.
String absolute(String path, String cwd) {
  final p = path.startsWith('/') ? path : join(cwd, path);
  return Directory(p).absolute.uri
      .normalizePath()
      .toFilePath()
      .replaceFirst(RegExp(r'/$'), '');
}
