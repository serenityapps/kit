import 'dart:io';

import '../check/check.dart' show kitUrl;
import '../files.dart';
import '../lockfile.dart';
import 'pubspec_edit.dart';

/// The git operations the kit ancestry rules need (SEC-31, ARC-72).
class KitGit {
  const KitGit();

  Future<ProcessResult> _git(List<String> args) =>
      Process.run('git', args, environment: const {'GIT_TERMINAL_PROMPT': '0'});

  /// Anonymous blobless clone of [url] into [into], no checkout.
  Future<void> clone(String url, String into) async {
    final r = await _git([
      'clone',
      '--quiet',
      '--filter=blob:none',
      '--no-checkout',
      url,
      into,
    ]);
    if (r.exitCode != 0) {
      throw ToolException('git clone $url failed: ${r.stderr}'.trim());
    }
  }

  /// Exit code of `git merge-base --is-ancestor [a] [b]` in [repo]: 0 yes,
  /// 1 no, anything else (128: unknown commit) an error.
  Future<int> isAncestor(String repo, String a, String b) async =>
      (await _git(['-C', repo, 'merge-base', '--is-ancestor', a, b])).exitCode;

  /// Checks out [sha] (detached) in [repo].
  Future<void> checkout(String repo, String sha) async {
    final r = await _git(['-C', repo, 'checkout', '--quiet', '--detach', sha]);
    if (r.exitCode != 0) {
      throw ToolException('git checkout $sha failed: ${r.stderr}'.trim());
    }
  }
}

/// Fails unless kit [sha] is `origin/main` or an ancestor of it in [repo]
/// (PLATFORM §3.3 rule 2): any non-zero exit fails, so an unknown commit
/// (a PR head only) fails closed.
Future<void> requireOnMain(KitGit git, String repo, String sha) async {
  final code = await git.isAncestor(repo, sha, 'origin/main');
  if (code == 0) return;
  throw ToolException(
    'kit $sha is not on main'
    '${code == 1 ? '' : ' (unknown commit: merge-base exit $code)'}',
  );
}

/// Fails when kit [sha] is an ancestor of the app's [current] ref: sync never
/// moves an app backwards (ARC-72).
Future<void> requireNoDowngrade(
  KitGit git,
  String repo,
  String sha,
  String? current,
) async {
  if (!isSha(current) || current == sha) return;
  if (await git.isAncestor(repo, sha, current!) == 0) {
    throw ToolException("kit $sha is older than this app's ref $current");
  }
}

/// Step 1 of the kit ancestry step (PLATFORM §3.2): every `serenity_*` git
/// `ref` in [pubspec] and `resolved-ref` in [lock] is one identical full SHA
/// on the kit repo, with at least one of each. Returns that SHA.
String ancestryRef(
  Map<String, Object?> pubspec,
  Map<String, LockedPackage> lock,
) {
  final refs = <String>[];
  final urls = <String>[];
  for (final section in ['dependencies', 'dev_dependencies']) {
    for (final e in mapAt(pubspec, section, 'pubspec.yaml').entries) {
      if (!e.key.startsWith('serenity_')) continue;
      final git = e.value is Map<String, Object?>
          ? (e.value! as Map<String, Object?>)['git']
          : null;
      refs.add('${git is Map<String, Object?> ? git['ref'] : null}');
      urls.add('${git is Map<String, Object?> ? git['url'] : git}');
    }
  }
  final resolved = [for (final p in kitEntries(lock)) '${p.resolvedRef}'];
  urls.addAll([for (final p in kitEntries(lock)) '${p.url}']);
  if (refs.isEmpty || resolved.isEmpty) {
    throw ToolException(
      'no serenity_* git ref in pubspec.yaml or resolved-ref in pubspec.lock',
    );
  }
  final all = {...refs, ...resolved};
  if (all.length != 1 || !isSha(all.single)) {
    throw ToolException(
      'serenity_* refs and resolved-refs are not one full SHA: '
      '${all.join(', ')}',
    );
  }
  final badUrl = urls.where((u) => u != kitUrl && u != '$kitUrl.git');
  if (badUrl.isNotEmpty) {
    throw ToolException('serenity_* url is not $kitUrl: ${badUrl.first}');
  }
  return all.single;
}

/// Clones the kit at [url] into a fresh temp dir, runs [body] on it and
/// deletes it.
Future<T> withKitClone<T>(
  KitGit git,
  String url,
  Future<T> Function(String repo) body,
) async {
  final tmp = Directory.systemTemp.createTempSync('serenity_kit_');
  try {
    final repo = join(tmp.path, 'kit');
    await git.clone(url, repo);
    return await body(repo);
  } finally {
    tmp.deleteSync(recursive: true);
  }
}
