import 'dart:io';

import 'package:test/test.dart';

import 'support.dart';

const sha = '1111111111111111111111111111111111111111';

Future<Run> check(String dir, [List<String> extra = const []]) =>
    tool(['check', '--project', dir, ...extra]);

Matcher fails(String rule, [String? text]) => isA<Run>()
    .having((r) => r.code, 'code', 1)
    .having(
      (r) => r.out,
      'out',
      allOf(contains('FAIL $rule:'), contains(text ?? '')),
    );

Matcher get passes => isA<Run>()
    .having((r) => r.out, 'out', contains('serenity_tool check: passed'))
    .having((r) => r.code, 'code', 0);

void main() {
  group('done-when fixtures (PLT-4a)', () {
    test('a template-shaped app with very_good_analysis + integration_test '
        'passes', () async {
      final r = await check(app('template_app'));
      expect(r, passes);
      expect(r.out, contains('rules of the head kit ($fixtures/kit)'));
    });

    test('a skewed lock fails', () async {
      expect(
        await check(app('skewed_lock')),
        fails(
          'lock-version',
          'collection: app lock has 1.18.0 (hosted), kit lock has 1.19.1',
        ),
      );
    });

    test('a direct plugin fails', () async {
      expect(
        await check(app('direct_plugin')),
        fails('direct-dependency', 'dependencies: camera is not allowed'),
      );
    });

    test('a wrong workflow SHA fails', () async {
      expect(
        await check(app('wrong_workflow_sha')),
        fails('workflow-sha', 'app.yml:5: .github/workflows/ci.yml @ 2222'),
      );
    });

    test('an unlisted dev dependency fails', () async {
      expect(
        await check(app('unlisted_dev_dependency')),
        fails('dev-dependency', 'dev_dependencies: mocktail is not allowed'),
      );
    });

    test('network: true without a network_apps entry fails', () async {
      expect(
        await check(app('network_app')),
        fails('network-app', 'no entry for network-app (SEC-33)'),
      );
    });

    test('network: true fails in the base run when only the head adds the '
        'entry (dual-SHA)', () async {
      final dir = app('network_app', kit: 'kit_network_head');
      expect(await check(dir), passes);
      final r = await check(dir, ['--base-kit', '$fixtures/kit']);
      expect(r, fails('network-app'));
      expect(
        r.out,
        allOf(
          contains('rules of the head kit ($fixtures/kit_network_head):\n  ok'),
          contains('rules of the base kit ($fixtures/kit):\n  FAIL'),
          contains('serenity_tool check: 1 problem(s)'),
        ),
      );
    });

    test('the base run takes the version set from the head kit, so a kit '
        'bump (lock, workflows_sha) passes both runs', () async {
      final dir = app('template_app');
      final base = '${tempDir()}/base';
      copyDir('$fixtures/kit', base);
      replaceIn('$base/policy.yaml', 'af0374e6', '0000aaaa');
      replaceIn('$base/pubspec.lock', 'version: "1.19.1"', 'version: "1.18.0"');
      expect(await check(dir, ['--base-kit', base]), passes);
      expect(await check(dir, ['--kit', base]), fails('lock-version'));
      final split = await check(dir, [
        '--kit',
        base,
        '--versions-from',
        '$fixtures/kit',
      ]);
      expect(split, passes);
      expect(split.out, contains('check with the rules of the kit ($base)'));
    });

    test('both runs pass when base and head allow it', () async {
      final dir = app('template_app');
      expect(await check(dir, ['--base-kit', '$fixtures/kit']), passes);
    });
  });

  group('environment', () {
    test('sdk and flutter must equal platform.yaml', () async {
      final dir = app(
        'template_app',
        edit: (d) => replaceIn(
          '$d/pubspec.yaml',
          'sdk: ^3.14.0\n  flutter: 3.50.4',
          'sdk: ^3.8.0',
        ),
      );
      final r = await check(dir);
      expect(r, fails('environment', 'environment.sdk is "^3.8.0"'));
      expect(r.out, contains('environment.flutter is "null"'));
    });
  });

  group('kit refs', () {
    test('a path dependency, a wrong url and a short ref fail', () async {
      final dir = app(
        'template_app',
        edit: (d) {
          replaceIn(
            '$d/pubspec.yaml',
            'url: https://github.com/serenityapps/kit, ref: $sha',
            'url: https://github.com/someone/kit, ref: main',
          );
          replaceIn(
            '$d/pubspec.yaml',
            'serenity_ui:\n    git: {url: https://github.com/serenityapps/kit, '
                'ref: $sha, path: packages/serenity_ui}',
            'serenity_ui:\n    path: ../kit/packages/serenity_ui',
          );
        },
      );
      final r = await check(dir);
      expect(
        r,
        fails('kit-ref', 'serenity_core: not a git dependency on https://'),
      );
      expect(
        r.out,
        allOf(
          contains('serenity_core: ref "main" is not a full 40-character'),
          contains('serenity_ui: not a git dependency'),
          contains('serenity_ui: ref "null"'),
          contains('serenity_* refs differ: serenity_core @ main, '),
        ),
      );
    });

    test('the short git form and the .git url are read', () async {
      final dir = app(
        'template_app',
        edit: (d) {
          replaceIn(
            '$d/pubspec.yaml',
            'git: {url: https://github.com/serenityapps/kit, ref: $sha, '
                'path: packages/serenity_core}',
            'git: https://github.com/serenityapps/kit.git',
          );
        },
      );
      final r = await check(dir);
      expect(r, fails('kit-ref', 'serenity_core: ref "null"'));
      expect(r.out, isNot(contains('not a git dependency')));
    });

    test('the lock must resolve the pubspec ref', () async {
      final dir = app(
        'template_app',
        edit: (d) => replaceIn(
          '$d/pubspec.lock',
          'resolved-ref: $sha',
          'resolved-ref: ${'3' * 40}',
        ),
      );
      expect(
        await check(dir),
        fails('kit-ref', 'serenity_core: pubspec.lock has 0.3.0 (git'),
      );
    });
  });

  group('lock', () {
    test('a third-party package missing from the kit lock fails', () async {
      final dir = app(
        'template_app',
        edit: (d) => addLockEntry(d, 'gpl_pkg', '1.0.0'),
      );
      final r = await check(dir);
      expect(
        r,
        fails('lock-missing', 'gpl_pkg 1.0.0 (hosted) is not in the kit lock'),
      );
    });
  });

  group('overrides', () {
    test('an override without an exception fails', () async {
      final dir = app(
        'template_app',
        edit: (d) => File('$d/pubspec.yaml').writeAsStringSync(
          'dependency_overrides:\n  collection: 1.19.0\n',
          mode: FileMode.append,
        ),
      );
      expect(
        await check(dir),
        fails('override', 'dependency_overrides.collection has no policy.yaml'),
      );
    });

    test('pubspec_overrides.yaml counts; a live exception passes, an expired '
        'one fails', () async {
      final dir = app(
        'template_app',
        edit: (d) =>
            File('$d/pubspec_overrides.yaml')
                .writeAsStringSync('dependency_overrides:\n  meta: 1.16.0\n'),
      );
      expect(await check(dir), passes);
      expect(
        await tool(['check', '--project', dir], now: DateTime(2027, 2, 2)),
        fails('override', 'dependency_overrides.meta: the override_exceptions'),
      );
    });

    test('an exception without a valid date is not live', () async {
      final kit = '${tempDir()}/kit';
      copyDir('$fixtures/kit', kit);
      replaceIn('$kit/policy.yaml', 'expires: 2027-02-01', 'expires: soon');
      final dir = app(
        'template_app',
        edit: (d) => File('$d/pubspec.yaml').writeAsStringSync(
          'dependency_overrides:\n  meta: 1.16.0\n',
          mode: FileMode.append,
        ),
      );
      expect(
        await check(dir, ['--kit', kit]),
        fails('override', 'expired or has no valid `expires`'),
      );
    });
  });

  group('network dependencies', () {
    test('an exception package in an unlisted app fails', () async {
      final kit = '${tempDir()}/kit';
      copyDir('$fixtures/kit', kit);
      addLockEntry(kit, 'http', '1.0.0');
      final dir = app(
        'template_app',
        edit: (d) => addLockEntry(d, 'http', '1.0.0'),
        unfetched: {'http'},
      );
      final r = await check(dir, ['--kit', kit]);
      expect(
        r,
        fails(
          'network-dependency',
          'http is in the lock but policy.yaml network_dependency_exceptions '
              'does not list template-app',
        ),
      );
      final listed = await check(dir, ['--kit', kit, '--app', 'pdf-tools']);
      expect(listed.out, isNot(contains('network-dependency')));
    });
  });

  group('serenity.yaml', () {
    test('a missing serenity.yaml fails', () async {
      final dir = app(
        'template_app',
        edit: (d) => File('$d/serenity.yaml').deleteSync(),
      );
      expect(
        await check(dir),
        fails('serenity-yaml', 'serenity.yaml is missing'),
      );
    });
  });

  group('forbidden packages and licences over the whole lock', () {
    test('a forbidden transitive package fails', () async {
      final dir = app(
        'template_app',
        edit: (d) => addLockEntry(d, 'firebase_core', '3.0.0'),
        unfetched: {'firebase_core'},
      );
      final r = await check(dir);
      expect(
        r,
        fails(
          'forbidden-package',
          'firebase_core matches forbidden "firebase_*"',
        ),
      );
      expect(
        r.out,
        contains('firebase_core is not in .dart_tool/package_config'),
      );
    });

    test('GPL, unknown and missing licences fail', () async {
      final dir = app(
        'template_app',
        edit: (d) {
          addLockEntry(d, 'gpl_pkg', '1.0.0');
          addLockEntry(d, 'odd_pkg', '1.0.0');
          addLockEntry(d, 'bare_pkg', '1.0.0');
        },
      );
      final r = await check(dir);
      expect(r, fails('licence', 'gpl_pkg 1.0.0: GPL family'));
      expect(
        r.out,
        allOf(
          contains('odd_pkg 1.0.0: unknown licence'),
          contains('bare_pkg 1.0.0: no licence file'),
        ),
      );
    });
  });

  group('forbidden_native.allowed_via (kit ADR 0008)', () {
    /// template_app judged by a copy of the fixture kit whose policy.yaml
    /// gets [forbiddenNative] as its `forbidden_native` block.
    Future<Run> judged(String forbiddenNative) async {
      final kit = '${tempDir()}/kit';
      copyDir('$fixtures/kit', kit);
      File('$kit/docs/decisions/0008-billing.md')
        ..createSync(recursive: true)
        ..writeAsStringSync('# 0008\n');
      File('$kit/policy.yaml').writeAsStringSync(
        '${File('$kit/policy.yaml').readAsStringSync()}'
        'forbidden_native:\n$forbiddenNative\n',
      );
      final dir = app('template_app');
      writePackageConfig(dir, kitDir: kit);
      return check(dir);
    }

    const groups =
        '  android: [com.google.android.gms, com.google.firebase, '
        '"com.google.android.play:core"]\n';

    test('the real kit names only modules under Play Billing', () async {
      expect(await tool(['check'], cwd: realKit), passes);
      final policy = File('$realKit/policy.yaml').readAsStringSync();
      expect(policy, contains('parent: com.android.billingclient:billing'));
      expect(policy, contains('requires: serenity_billing'));
    });

    test(
      'a narrow entry passes; group and play:core prefixes cover modules',
      () async {
        expect(
          await judged(
            '$groups'
            '  allowed_via:\n'
            '    - parent: com.android.billingclient:billing\n'
            '      requires: serenity_billing\n'
            '      decision: docs/decisions/0008-billing.md\n'
            '      android: [com.google.android.gms:play-services-base, '
            'com.google.firebase:firebase-encoders, '
            'com.google.android.play:core-common]',
          ),
          passes,
        );
      },
    );

    test('another parent or opt-in, no decision, a whole group, an uncovered '
        'module or no modules fail', () async {
      final r = await judged(
        '$groups'
        '  allowed_via:\n'
        '    - parent: com.example:tracker\n'
        '      requires: serenity_core\n'
        '      decision: docs/decisions/9999-missing.md\n'
        '      android: [com.google.android.gms, com.example:lib]\n'
        '    - {parent: com.android.billingclient:billing, '
        'requires: serenity_billing, android: []}',
      );
      expect(r, fails('allowed-via'));
      for (final text in [
        'allowed_via[0]: parent must be com.android.billingclient:billing, '
            'not "com.example:tracker"',
        'allowed_via[0]: requires must be serenity_billing, not '
            '"serenity_core"',
        'allowed_via[0]: decision must name a file in the kit (the ADR), not '
            '"docs/decisions/9999-missing.md"',
        'allowed_via[0]: "com.google.android.gms" is not one group:artifact',
        'allowed_via[0]: com.example:lib is in no forbidden_native.android '
            'group',
        'allowed_via[1]: decision must name a file in the kit (the ADR), not '
            '"null"',
        'allowed_via[1]: android must list the excepted group:artifact modules',
      ]) {
        expect(r.out, contains(text));
      }
    });

    test('a malformed block is an input error', () async {
      final r = await judged('  allowed_via: [just-a-string]');
      expect(r.code, isNot(0));
      expect(
        r.out + r.err,
        contains('every `allowed_via` entry must be a map'),
      );
    });
  });

  group('kit mode', () {
    test('the real kit passes its own check', () async {
      final r = await tool(['check'], cwd: realKit);
      expect(r, passes);
      expect(r.out, contains('rules of the head kit ($realKit)'));
    });

    test('member versions and environments must match platform.yaml', () async {
      final kit = '${tempDir()}/kit';
      copyDir('$fixtures/kit', kit);
      File('$kit/pubspec.yaml').writeAsStringSync(
        'name: fixture_kit\nenvironment:\n  sdk: ^3.14.0\n  flutter: 3.50.4\n'
        'workspace:\n  - packages/a\n  - packages/b\n',
      );
      File('$kit/packages/a/pubspec.yaml')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          'name: a\nversion: 0.2.0\nenvironment:\n  sdk: ^3.14.0\n'
          '  flutter: 3.50.3\n',
        );
      File('$kit/packages/b/pubspec.yaml')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          'name: b\nversion: 0.3.0\nenvironment:\n  sdk: ^3.14.0\n',
        );
      File('$kit/.dart_tool/package_config.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('{"configVersion": 2, "packages": []}');
      final r = await tool(['check', '--project', kit]);
      expect(
        r,
        fails('version', 'packages/a/pubspec.yaml: version is "0.2.0"'),
      );
      expect(
        r.out,
        allOf(
          contains('packages/a/pubspec.yaml: environment.flutter is "3.50.3"'),
          isNot(contains('packages/b')),
          contains('camera is not in .dart_tool/package_config.json'),
        ),
      );
    });
  });
}
