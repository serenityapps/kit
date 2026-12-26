import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'support.dart';

final String policyFixtures = '$fixtures/policy';

/// Copies the clean fixture kit to a temp dir, lets [edit] change it and
/// writes its package_config.json (members + the fake Flutter).
String policyKit({void Function(String kit)? edit}) {
  final kit = '${tempDir()}/kit';
  copyDir('$policyFixtures/kit', kit);
  // Stored under another name so `dart test` doesn't run it as a test.
  final test = '$kit/packages/serenity_versions/test/import_everything_test';
  File('$test.dart.fixture').renameSync('$test.dart');
  edit?.call(kit);
  final members = Directory('$kit/packages').listSync().map((d) => d.path);
  File('$kit/.dart_tool/package_config.json')
    ..createSync(recursive: true)
    ..writeAsStringSync(
      jsonEncode({
        'configVersion': 2,
        'packages': [
          for (final m in members)
            {'name': m.split('/').last, 'rootUri': Uri.directory(m).toString()},
          {
            'name': 'flutter',
            'rootUri': Uri.directory('$policyFixtures/flutter').toString(),
          },
        ],
      }),
    );
  return kit;
}

/// Copies violation fixture [name] to [to] inside [kit].
void violation(String kit, String name, String to) {
  File('$kit/$to')
    ..createSync(recursive: true)
    ..writeAsStringSync(
      File('$policyFixtures/violations/$name').readAsStringSync(),
    );
}

Future<Run> policy(String dir, [List<String> extra = const []]) =>
    tool(['policy', '--project', dir, ...extra]);

/// Exit 1, and for every text a `FAIL <rule>:` line containing it.
Matcher fails(String rule, List<String> texts) => isA<Run>()
    .having((r) => r.code, 'code', 1)
    .having(
      (r) => r.out.split('\n').where((l) => l.contains('FAIL $rule: ')),
      'FAIL $rule lines',
      allOf([for (final t in texts) anyElement(contains(t))]),
    );

void main() {
  test('the clean fixture kit passes', () async {
    final r = await policy(policyKit());
    expect(r.out, contains('serenity_tool policy: passed'));
    expect(r.code, 0);
  });

  group('layers', () {
    test('ui may not import core', () async {
      final kit = policyKit(
        edit: (k) => violation(
          k,
          'layer_ui_uses_core.dart',
          'packages/serenity_ui/lib/src/bad.dart',
        ),
      );
      expect(
        await policy(kit),
        fails('layer', [
          'packages/serenity_ui/lib/src/bad.dart:2: serenity_ui may not use '
              'serenity_core',
        ]),
      );
    });

    test('capability packages never use each other', () async {
      final kit = policyKit(
        edit: (k) => violation(
          k,
          'layer_capability_uses_capability.dart',
          'packages/serenity_camera/lib/src/bad.dart',
        ),
      );
      expect(
        await policy(kit),
        fails('layer', ['serenity_camera may not use serenity_audio']),
      );
    });

    test('foundation is pure Dart and uses only the allowlist', () async {
      final kit = policyKit(
        edit: (k) {
          violation(
            k,
            'layer_foundation_flutter.dart',
            'packages/serenity_time/lib/src/a.dart',
          );
          violation(
            k,
            'layer_foundation_third_party.dart',
            'packages/serenity_time/lib/src/b.dart',
          );
        },
      );
      expect(
        await policy(kit),
        fails('layer', [
          'serenity_time/lib/src/a.dart:2: serenity_time is pure Dart: dart:ui',
          'serenity_time/lib/src/b.dart:2: serenity_time may import only '
              'foundation_allowlist packages, not collection',
        ]),
      );
    });

    test('pubspec dependencies follow the same layers', () async {
      final kit = policyKit(
        edit: (k) {
          File('$k/packages/serenity_ui/pubspec.yaml').writeAsStringSync(
            '  serenity_core:\n    path: ../serenity_core\n',
            mode: FileMode.append,
          );
          File('$k/packages/serenity_time/pubspec.yaml').writeAsStringSync(
            '  collection: ^1.19.0\n  flutter:\n    sdk: flutter\n',
            mode: FileMode.append,
          );
        },
      );
      expect(
        await policy(kit),
        fails('layer', [
          'serenity_ui may not depend on serenity_core',
          'serenity_time may depend only on foundation_allowlist [intl, '
              'timezone, meta], not collection',
          'serenity_time is pure Dart: no flutter',
        ]),
      );
    });

    test('apps keep dev-only kit packages out of lib/', () async {
      final app = '${tempDir()}/app';
      copyDir('$policyFixtures/app', app);
      violation(app, 'app_imports_dev_only.dart', 'lib/fake.dart');
      expect(
        await policy(app, ['--kit', '$policyFixtures/kit']),
        fails('layer', [
          'lib/fake.dart:2: serenity_test is dev-only; not in lib/',
        ]),
      );
    });
  });

  test('no Material or Cupertino', () async {
    final kit = policyKit(
      edit: (k) =>
          violation(k, 'material.dart', 'packages/serenity_ui/lib/src/m.dart'),
    );
    expect(
      await policy(kit),
      fails('material', [
        'm.dart:2: package:flutter/cupertino.dart',
        'm.dart:3: package:flutter/material.dart',
      ]),
    );
  });

  group('network', () {
    test('network types and packages fail in the kit', () async {
      final kit = policyKit(
        edit: (k) => violation(
          k,
          'network.dart',
          'packages/serenity_core/lib/src/n.dart',
        ),
      );
      expect(
        await policy(kit),
        fails('network', [
          'n.dart:4: imports package:http/http.dart',
          'n.dart:8: uses HttpClient',
          'n.dart:9: uses Socket',
        ]),
      );
    });

    test('banned entry points fail: bare and qualified', () async {
      final kit = policyKit(
        edit: (k) => violation(
          k,
          'banned_entry_points.dart',
          'packages/serenity_core/lib/src/b.dart',
        ),
      );
      final r = await policy(kit);
      expect(
        r,
        fails('banned-entry-point', [
          'b.dart:6: PdfDocument.openUri',
          'b.dart:7: openUri',
          'b.dart:8: Pdfrx.createHttpClient',
          'b.dart:9: loadUrl',
        ]),
      );
      expect('banned-entry-point'.allMatches(r.out), hasLength(4));
    });

    test('an app with network: true may use them', () async {
      final app = '${tempDir()}/app';
      copyDir('$policyFixtures/app', app);
      violation(app, 'network.dart', 'lib/net.dart');
      final kit = ['--kit', '$policyFixtures/kit'];
      expect(await policy(app, kit), fails('network', ['uses HttpClient']));
      File('$app/serenity.yaml').writeAsStringSync('network: true\n');
      expect((await policy(app, kit)).code, 0);
      File('$app/serenity.yaml').deleteSync();
      expect((await policy(app, kit)).code, 1);
    });
  });

  test('time comes from a Clock', () async {
    final kit = policyKit(
      edit: (k) => violation(
        k,
        'time_source.dart',
        'packages/serenity_time/lib/src/t.dart',
      ),
    );
    expect(
      await policy(kit),
      fails('time-source', [
        't.dart:6: Timer(',
        't.dart:7: Timer.periodic',
        't.dart:8: Stopwatch(',
        't.dart:9: DateTime.now',
        't.dart:10: DateTime.timestamp',
        't.dart:11: DateTime.now',
      ]),
    );
  });

  test('pref keys: no literals into the store, lowerCamelCase names', () async {
    final app = '${tempDir()}/app';
    copyDir('$policyFixtures/app', app);
    violation(app, 'pref_key.dart', 'lib/keys.dart');
    final r = await policy(app, ['--kit', '$policyFixtures/kit']);
    expect(
      r,
      fails('pref-key', [
        "keys.dart:8: string-literal key 'rawKey'; use a PrefKey",
        'keys.dart:9: PrefKey name must be one lowerCamelCase string literal, '
            "got 'Bad_Name'",
        'keys.dart:10: PrefKey name must be one lowerCamelCase string literal, '
            "got '\$base.lastRun'",
        'keys.dart:11: PrefKey name must be one lowerCamelCase string literal, '
            'got name',
      ]),
    );
    expect(r.out, isNot(contains('keys.dart:12')));
  });

  group('native ports', () {
    test('a port over 20 lines or with branches fails', () async {
      final kit = policyKit(
        edit: (k) => violation(
          k,
          'native_port.dart',
          'packages/serenity_core/lib/src/native/big_port.dart',
        ),
      );
      final r = await policy(kit);
      expect(
        r,
        fails('native-port', [
          'packages/serenity_core/lib/src/native/big_port.dart: 21 lines of '
              'code (max 20)',
          'big_port.dart:10: branch "if"',
          'big_port.dart:13: branch "?"',
          'big_port.dart:14: branch "??"',
          'big_port.dart:15: branch "?."',
        ]),
      );
      expect('branch'.allMatches(r.out), hasLength(4));
    });

    test('coverage:ignore comments fail anywhere in lib/', () async {
      final kit = policyKit(
        edit: (k) => violation(
          k,
          'coverage_ignore.dart',
          'packages/serenity_ui/lib/src/c.dart',
        ),
      );
      expect(
        await policy(kit),
        fails('native-port', ['c.dart:2: coverage:ignore']),
      );
    });
  });

  group('names', () {
    test('a kit type named like a widgets.dart export fails', () async {
      final kit = policyKit(
        edit: (k) => violation(
          k,
          'orientation.dart',
          'packages/serenity_ui/lib/orientation.dart',
        ),
      );
      expect(
        await policy(kit),
        fails('name-clash', [
          'Orientation (packages/serenity_ui/lib/orientation.dart) is also '
              'exported by package:flutter/widgets.dart',
        ]),
      );
    });

    test('a type declared in two kit libraries fails', () async {
      final kit = policyKit(
        edit: (k) {
          violation(k, 'precision.dart', 'packages/serenity_ui/lib/a.dart');
          violation(k, 'precision.dart', 'packages/serenity_core/lib/b.dart');
        },
      );
      expect(
        await policy(kit),
        fails('name-clash', [
          'Precision is declared and exported by more than one kit library: '
              'packages/serenity_core/lib/b.dart, packages/serenity_ui/lib/a.dart',
        ]),
      );
    });

    test('names reached through parts, show, hide and cycles', () async {
      // Each of these is exported by the fake widgets.dart in some way.
      for (final name in [
        'StatelessWidget',
        'Diagnosticable',
        'OldCallback',
        'Px',
        'Color',
        'Text',
        'Extra',
      ]) {
        final kit = policyKit(
          edit: (k) =>
              File('$k/packages/serenity_ui/lib/clash.dart')
                  .writeAsStringSync('class $name {}\n'),
        );
        expect(
          await policy(kit),
          fails('name-clash', ['$name (packages/serenity_ui/lib/clash.dart)']),
          reason: name,
        );
      }
      // Hidden, not shown or not a type: no clash.
      for (final name in ['Internal', 'MediaQuery', 'Random', 'lerpDouble']) {
        final kit = policyKit(
          edit: (k) =>
              File('$k/packages/serenity_ui/lib/ok.dart')
                  .writeAsStringSync('class $name {}\n'),
        );
        expect(
          (await policy(kit)).out,
          isNot(contains('name-clash')),
          reason: name,
        );
      }
    });

    test('flutter must be in the package config', () async {
      final kit = policyKit();
      File('$kit/.dart_tool/package_config.json').writeAsStringSync(
        File('$kit/.dart_tool/package_config.json')
            .readAsStringSync()
            .replaceFirst('"flutter"', '"flutter_gone"'),
      );
      final r = await policy(kit);
      expect(r.code, 1);
      expect(r.err, contains('flutter is not in the kit package_config.json'));
    });
  });

  group('import everything', () {
    test('the test must import every kit library', () async {
      final kit = policyKit(
        edit: (k) => replaceIn(
          '$k/packages/serenity_versions/test/import_everything_test.dart',
          "import 'package:serenity_camera/serenity_camera.dart';\n",
          '',
        ),
      );
      expect(
        await policy(kit),
        fails('import-everything', [
          'import_everything_test.dart does not import '
              'package:serenity_camera/serenity_camera.dart',
        ]),
      );
    });

    test('the test must exist', () async {
      final kit = policyKit(
        edit: (k) => File(
          '$k/packages/serenity_versions/test/import_everything_test.dart',
        ).deleteSync(),
      );
      expect(
        await policy(kit),
        fails('import-everything', ['import_everything_test.dart is missing']),
      );
    });
  });

  test('--base-kit runs the policy with both kits', () async {
    final kit = policyKit();
    final r = await policy(kit, ['--base-kit', kit]);
    expect(r.out, contains('rules of the base kit'));
    expect(r.code, 0);
  });
}
