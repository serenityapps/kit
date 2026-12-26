import 'dart:io';

import 'package:test/test.dart';

import 'support.dart';

/// The fixture workspace in a fresh git repo with one commit on `main`.
String workspace() {
  final dir = '${tempDir()}/kit';
  copyDir('$fixtures/each', dir);
  git(dir, ['init', '-q', '-b', 'main']);
  git(dir, ['add', '-A']);
  git(dir, ['commit', '-q', '-m', 'init']);
  return dir;
}

void git(String dir, List<String> args) {
  final r = Process.runSync('git', [
    '-c',
    'user.name=t',
    '-c',
    'user.email=t@example.org',
    '-c',
    'commit.gpgsign=false',
    ...args,
  ], workingDirectory: dir);
  expect(r.exitCode, 0, reason: '${r.stderr}');
}

Future<List<String>> listed(String dir) async {
  final r = await tool([
    'each',
    '--changed',
    '--base',
    'main',
    '--list',
  ], cwd: dir);
  expect(r.code, 0, reason: r.err);
  return r.out.trim().split('\n').where((l) => l.isNotEmpty).toList();
}

void main() {
  test('runs the command in every member, in order, with its name', () async {
    final dir = workspace();
    final r = await tool([
      'each',
      '--',
      'sh',
      '-c',
      r'echo "$SERENITY_MEMBER at $SERENITY_MEMBER_DIR in ${PWD##*/}"',
    ], cwd: dir);
    expect(r.code, 0);
    expect(
      r.out,
      allOf(
        contains('== a (packages/a): sh -c'),
        contains('a at packages/a in a\n'),
        contains('d at packages/d in d\n'),
        contains('serenity_tool each: 4 member(s) passed'),
      ),
    );
    expect(r.out.indexOf('== a'), lessThan(r.out.indexOf('== b')));
  });

  test('a failing member fails the run; the others still run', () async {
    final dir = workspace();
    final r = await tool([
      'each',
      'sh',
      '-c',
      r'echo oops >&2; test "$SERENITY_MEMBER" != b',
    ], cwd: dir);
    expect(r.code, 1);
    expect(r.err, contains('oops'));
    expect(
      r.out,
      allOf(
        contains('== b: exit 1'),
        contains('== d (packages/d)'),
        contains('serenity_tool each: 1 of 4 failed: b'),
      ),
    );
  });

  test('a command that cannot start counts as failed (127)', () async {
    final dir = workspace();
    final r = await tool(['each', 'no-such-command-xyz'], cwd: dir);
    expect(r.code, 1);
    expect(r.err, contains('cannot run no-such-command-xyz'));
    expect(r.out, contains('== a: exit 127'));
  });

  group('--changed', () {
    test('nothing changed: no member, nothing runs', () async {
      final dir = workspace();
      expect(await listed(dir), isEmpty);
      final r = await tool([
        'each',
        '--changed',
        '--base',
        'main',
        'false',
      ], cwd: dir);
      expect(r.code, 0);
      expect(r.out, contains('no member changed since main'));
    });

    test('a member and everything depending on it by path', () async {
      final dir = workspace();
      git(dir, ['checkout', '-q', '-b', 'topic']);
      File('$dir/packages/a/README.md').writeAsStringSync('# a, changed\n');
      git(dir, ['commit', '-q', '-am', 'change a']);
      expect(await listed(dir), ['packages/a', 'packages/b', 'packages/c']);
    });

    test('uncommitted and untracked files count', () async {
      final dir = workspace();
      File('$dir/packages/c/README.md').writeAsStringSync('# c, edited\n');
      expect(await listed(dir), ['packages/c']);
      git(dir, ['checkout', '-q', '--', '.']);
      File('$dir/packages/d/new.txt').writeAsStringSync('new\n');
      expect(await listed(dir), ['packages/d']);
    });

    test('a root pubspec.lock change selects every member', () async {
      final dir = workspace();
      File('$dir/pubspec.lock').writeAsStringSync('packages: {a: 1}\n');
      expect(await listed(dir), hasLength(4));
    });

    test(
      'an unknown base ref is an error; the default is origin/main',
      () async {
        final dir = workspace();
        final r = await tool(['each', '--changed', '--list'], cwd: dir);
        expect(r.code, 1);
        expect(
          r.err,
          contains('git diff --name-only --merge-base origin/main failed'),
        );
      },
    );
  });

  test('usage and input errors', () async {
    final dir = workspace();
    expect(
      (await tool(['each'], cwd: dir)).err,
      contains('each takes a command or --list, not both'),
    );
    expect(
      (await tool(['each', '--list', 'true'], cwd: dir)).err,
      contains('not both'),
    );
    expect(
      (await tool(['each', '--base', 'main', 'true'], cwd: dir)).err,
      contains('--base needs --changed'),
    );
    final notKit = await tool(['each', '--project', tempDir(), 'true']);
    expect(notKit.code, 1);
    expect(notKit.err, contains('each runs at the kit root'));
    expect(
      (await tool(['each', '--list'], cwd: dir)).out,
      'packages/a\n'
      'packages/b\npackages/c\npackages/d\n',
    );
  });
}
