import 'dart:io';

import 'package:serenity_tool/src/args.dart';
import 'package:serenity_tool/src/files.dart';
import 'package:serenity_tool/src/kit.dart';
import 'package:serenity_tool/src/licence.dart';
import 'package:serenity_tool/src/lockfile.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  group('command line', () {
    test('no command prints usage and exits 64; help exits 0', () async {
      final none = await tool([]);
      expect(none.code, 64);
      expect(none.out, contains('Usage: serenity_tool'));
      expect((await tool(['help'])).code, 0);
      expect((await tool(['--help'])).out, contains('Commands:'));
    });

    test('unknown commands and options are usage errors', () async {
      final r = await tool(['frobnicate']);
      expect(r.code, 64);
      expect(r.err, contains('unknown command "frobnicate"'));
      expect((await tool(['check', '--nope'])).err, contains('unknown option'));
      expect(
        (await tool(['check', 'extra'])).err,
        contains('unexpected "extra"'),
      );
      expect(
        (await tool(['check', '--kit'])).err,
        contains('--kit needs a value'),
      );
    });

    test(
      'a relative --project and --kit=dir are resolved against cwd',
      () async {
        final dir = app('template_app');
        final relProject = await tool([
          'check',
          '--project',
          'template_app',
          '--kit',
          '$fixtures/kit',
        ], cwd: Directory(dir).parent.path);
        expect(relProject.code, 0);
        final relKit = await tool([
          'check',
          '--project=$dir',
          '--kit=kit',
        ], cwd: fixtures);
        expect(relKit.code, 0);
      },
    );

    test('input problems exit 1 with a message', () async {
      final r = await tool(['check', '--project', tempDir()]);
      expect(r.code, 1);
      expect(r.err, contains('missing'));
    });

    test('args: flags and the rest after --', () {
      final a = Args.parse(
        ['--changed', '--base', 'main', '--', 'flutter', 'test'],
        options: {'base'},
        flags: {'changed'},
      );
      expect(a.flags, {'changed'});
      expect(a.options, {'base': 'main'});
      expect(a.rest, ['flutter', 'test']);
      expect(Args.parse(['dart', '--x']).rest, ['dart', '--x']);
    });
  });

  group('kit location', () {
    test('without a serenity_* package from a kit checkout it fails', () async {
      final dir = app(
        'template_app',
        edit: (d) => File('$d/pubspec.lock').writeAsStringSync(
          File('$d/pubspec.lock')
              .readAsStringSync()
              .replaceAll('serenity_', 'other_'),
        ),
      );
      final r = await tool(['check', '--project', dir]);
      expect(r.code, 1);
      expect(r.err, contains('no kit checkout found'));
      writePackageConfig(dir, kitDir: tempDir());
      expect(
        (await tool(['check', '--project', dir])).err,
        contains('no kit checkout found'),
      );
    });

    test('package_config rootUris may be relative to .dart_tool', () {
      final dir = tempDir();
      File('$dir/.dart_tool/package_config.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          '{"packages": [{"name": "a", "rootUri": "../pkgs/a/"}]}',
        );
      expect(readPackageRoots('$dir/.dart_tool/package_config.json'), {
        'a': '$dir/pkgs/a',
      });
      expect(
        () => readPackageRoots('$dir/none.json'),
        throwsA(isA<ToolException>()),
      );
    });

    test('allowlists take "all" or a list of apps', () {
      final list = {
        'intl': 'all',
        'local_auth': ['meds'],
      };
      expect(KitRules.allows(list, 'intl', 'units'), isTrue);
      expect(KitRules.allows(list, 'local_auth', 'meds'), isTrue);
      expect(KitRules.allows(list, 'local_auth', 'units'), isFalse);
      expect(KitRules.allows(list, 'camera', 'units'), isFalse);
    });
  });

  group('file readers', () {
    late String dir;
    setUp(() => dir = tempDir());

    String write(String name, String text) {
      File('$dir/$name').writeAsStringSync(text);
      return '$dir/$name';
    }

    Matcher throwsTool(String text) => throwsA(
      isA<ToolException>().having(
        (e) => e.toString(),
        'message',
        contains(text),
      ),
    );

    test('yaml errors are tool errors', () {
      expect(
        () => readYamlMap(write('a.yaml', 'a: [')),
        throwsTool('cannot parse'),
      );
      expect(
        () => readYamlMap(write('b.yaml', '- 1')),
        throwsTool('not a map'),
      );
      final m = readYamlMap(write('c.yaml', 'm: 1\nl: 2\ns: [1]\n'));
      expect(() => mapAt(m, 'm', 'c'), throwsTool('`m` is not a map'));
      expect(() => listAt(m, 'l', 'c'), throwsTool('`l` is not a list'));
      expect(() => stringAt(m, 's', 'c'), throwsTool('`s` is missing'));
      expect(listAt(m, 'none', 'c'), isEmpty);
      expect(join('a/', 'b'), 'a/b');
    });

    test('a lock entry must be a map', () {
      final path = write('pubspec.lock', 'packages:\n  a: 1\n');
      expect(() => readLock(path), throwsTool('a is not a map'));
      final lock = readLock(
        write(
          'ok.lock',
          'packages:\n  f:\n    description: flutter\n    source: sdk\n'
              '    version: "0.0.0"\n',
        ),
      );
      expect(lock['f']!.description, {'name': 'flutter'});
      expect(lock['f']!.sha256, isNull);
    });

    test('policy entries must be maps', () {
      copyDir('$fixtures/kit', '$dir/kit');
      File('$dir/kit/policy.yaml').writeAsStringSync(
        File('$dir/kit/policy.yaml')
            .readAsStringSync()
            .replaceFirst('network_apps: []', 'network_apps: [units]'),
      );
      expect(
        () => KitRules.load('$dir/kit'),
        throwsTool('every `network_apps` entry must be a map'),
      );
    });

    test('licence markers', () {
      for (final (text, name) in [
        ('Apache License\nVersion 2.0', 'Apache-2.0'),
        (
          'Permission to use, copy, modify, and/or distribute this software',
          'ISC',
        ),
        (
          'Permission to use, copy, modify, and distribute this software',
          'ISC',
        ),
        ('Altered source versions must be plainly marked as such', 'Zlib'),
        (
          'This is free and unencumbered software released into the public domain',
          'Unlicense',
        ),
        ('CC0 1.0 Universal', 'CC0'),
        ('Server Side Public License', 'SSPL'),
        ('For non-commercial use only', 'non-commercial'),
        ('Noncommercial', 'non-commercial'),
        ('GNU Affero', 'GPL family'),
      ]) {
        write('LICENSE', text);
        expect(classifyLicence(dir).name, name);
      }
    });
  });
}
