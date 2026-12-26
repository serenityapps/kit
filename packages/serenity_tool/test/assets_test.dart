import 'dart:convert';
import 'dart:io';

import 'package:serenity_tool/src/assets/assets.dart';
import 'package:serenity_tool/src/assets/sha256.dart';
import 'package:test/test.dart';

import 'support.dart';

/// An app-shaped repo with [files] (path → content) and an optional
/// ASSETS.yaml built from [entries].
String _repo(
  Map<String, String> files, {
  List<Map<String, String>>? entries,
  String? notice,
}) {
  final dir = tempDir();
  File('$dir/pubspec.yaml').writeAsStringSync('name: demo\n');
  files.forEach((path, content) {
    File('$dir/$path')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(content);
  });
  if (entries != null) {
    final yaml = StringBuffer('assets:\n');
    for (final e in entries) {
      var first = true;
      e.forEach((k, v) {
        yaml.writeln('${first ? '  - ' : '    '}$k: ${jsonEncode(v)}');
        first = false;
      });
    }
    File('$dir/$assetsManifest')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(yaml.toString());
  }
  if (notice != null) File('$dir/NOTICE').writeAsStringSync(notice);
  return dir;
}

Map<String, String> _entry(
  String path,
  String content, {
  String licence = 'MIT',
  String? sha,
}) => {
  'path': path,
  'title': 'Thing',
  'author': 'Someone',
  'licence': licence,
  'source_url': 'https://example.org/thing',
  'sha256': sha ?? sha256Hex(utf8.encode(content)),
  'checked_on': '2026-12-26',
};

List<String> _messages(String dir) =>
    checkAssets(dir, kit: false).map((f) => f.toString()).toList();

void main() {
  test('sha256 matches the FIPS 180-4 vectors', () {
    expect(
      sha256Hex([]),
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
    expect(
      sha256Hex(utf8.encode('abc')),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
    expect(
      sha256Hex(
        utf8.encode('abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq'),
      ),
      '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
    );
    expect(
      sha256Hex(List.filled(1000000, 0x61)),
      'cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0',
    );
  });

  test('licences: allowlist, fonts may be OFL, art may be CC-BY', () {
    expect(licenceAllowed('MIT', 'a.json'), isTrue);
    expect(licenceAllowed('ISC AND MIT', 'a.ttf'), isTrue);
    expect(licenceAllowed('GPL-3.0-only', 'a.ttf'), isFalse);
    expect(licenceAllowed('GPL-3.0-only OR MIT', 'a.ttf'), isTrue);
    expect(licenceAllowed('GPL-3.0-only OR LGPL-2.1', 'a.ttf'), isFalse);
    expect(licenceAllowed('OFL-1.1', 'fonts/a.ttf'), isTrue);
    expect(licenceAllowed('OFL-1.1', 'a.png'), isFalse);
    expect(licenceAllowed('CC-BY-4.0', 'sounds/rain.ogg'), isTrue);
    expect(licenceAllowed('CC-BY-4.0', 'a.ttf'), isFalse);
    expect(licenceAllowed('CC-BY-NC-4.0', 'a.png'), isFalse);
    expect(licenceAllowed('MIT', 'Makefile'), isTrue);
  });

  test('a repo without assets passes', () {
    expect(_messages(_repo({})), isEmpty);
  });

  test('files without a manifest each fail', () {
    final dir = _repo({'assets/a.png': 'a', 'testing/fixtures/b.json': 'b'});
    expect(_messages(dir), [
      'assets: assets/a.png has no entry: assets/ASSETS.yaml is missing',
      'assets: testing/fixtures/b.json has no entry: assets/ASSETS.yaml is '
          'missing',
    ]);
  });

  test('a missing entry, a wrong hash and a disallowed licence fail', () {
    final dir = _repo(
      {
        'assets/ok.ttf': 'font',
        'assets/hash.png': 'picture',
        'assets/gpl.json': 'data',
        'assets/unlisted.wav': 'noise',
      },
      entries: [
        _entry('assets/ok.ttf', 'font', licence: 'OFL-1.1'),
        _entry('assets/hash.png', 'picture', sha: 'AB' * 32),
        _entry('assets/gpl.json', 'data', licence: 'GPL-3.0-only'),
      ],
    );
    final notice = '\n${noticeBegin.substring(0, 10)}';
    File('$dir/NOTICE').writeAsStringSync(notice);
    writeNotice(dir, kit: false);
    expect(_messages(dir), [
      'assets: assets/hash.png: sha256 is '
          '${sha256Hex(utf8.encode('picture'))}, ASSETS.yaml says '
          '${'ab' * 32}',
      'assets: assets/gpl.json: licence "GPL-3.0-only" is not allowed for '
          'this file (ENGINEERING §13.3)',
      'assets: assets/unlisted.wav has no entry in assets/ASSETS.yaml',
    ]);
  });

  test('malformed, incomplete, duplicate and dangling entries fail', () {
    final dir = _repo({'assets/a.json': 'a'}, entries: []);
    File('$dir/$assetsManifest').writeAsStringSync('''
assets:
  - just a string
  - path: assets/a.json
  - title: no path
  - ${jsonEncode(_entry('assets/a.json', 'a'))}
  - ${jsonEncode(_entry('assets/a.json', 'a'))}
  - ${jsonEncode(_entry('assets/gone.json', 'x'))}
''');
    writeNotice(dir, kit: false);
    expect(_messages(dir), [
      'assets: assets/ASSETS.yaml: an entry is not a map',
      'assets: assets/ASSETS.yaml: entry assets/a.json lacks title, author, '
          'licence, source_url, sha256, checked_on',
      'assets: assets/ASSETS.yaml: entry (no path) lacks path, author, '
          'licence, source_url, sha256, checked_on',
      'assets: assets/ASSETS.yaml: assets/a.json is listed twice',
      'assets: assets/gone.json is listed in ASSETS.yaml but missing',
    ]);
  });

  group('NOTICE block', () {
    test('missing, stale or left over fails; --write fixes it', () {
      final dir = _repo(
        {'assets/a.png': 'a'},
        entries: [_entry('assets/a.png', 'a')..['version'] = '2.0'],
        notice: 'demo\nCopyright 2026\n',
      );
      expect(_messages(dir), [
        'assets-notice: the NOTICE third-party assets block differs from '
            'ASSETS.yaml; run `serenity_tool assets --write`',
      ]);
      expect(writeNotice(dir, kit: false), isTrue);
      expect(writeNotice(dir, kit: false), isFalse);
      expect(_messages(dir), isEmpty);
      final text = File('$dir/NOTICE').readAsStringSync();
      expect(text, startsWith('demo\nCopyright 2026\n\n$noticeBegin\n'));
      expect(text, contains('  Thing 2.0, by Someone\n'));
      expect(text, endsWith('$noticeEnd\n'));

      // A changed entry makes the block stale; --write replaces it in place.
      File('$dir/assets/a.png').writeAsStringSync('b');
      replaceIn(
        '$dir/$assetsManifest',
        sha256Hex(utf8.encode('a')),
        sha256Hex(utf8.encode('b')),
      );
      replaceIn('$dir/$assetsManifest', '"Thing"', '"Other"');
      expect(_messages(dir), hasLength(1));
      expect(writeNotice(dir, kit: false), isTrue);
      expect(_messages(dir), isEmpty);
      expect(File('$dir/NOTICE').readAsStringSync(), contains('Other 2.0'));

      // No assets left: the block must go.
      File('$dir/assets/a.png').deleteSync();
      File('$dir/$assetsManifest').writeAsStringSync('assets: []\n');
      expect(_messages(dir), [
        'assets-notice: NOTICE has a third-party assets block but no asset '
            'is listed',
      ]);
      expect(writeNotice(dir, kit: false), isTrue);
      expect(File('$dir/NOTICE').readAsStringSync(), 'demo\nCopyright 2026\n');
    });

    test('is written into a missing NOTICE and removed down to nothing', () {
      final dir = _repo(
        {'assets/a.png': 'a'},
        entries: [_entry('assets/a.png', 'a')..['processing'] = 'cropped'],
      );
      expect(writeNotice(dir, kit: false), isTrue);
      final text = File('$dir/NOTICE').readAsStringSync();
      expect(text, startsWith(noticeBegin));
      expect(text, contains('  Changes: cropped\n'));
      File('$dir/assets/a.png').deleteSync();
      File('$dir/$assetsManifest').writeAsStringSync('assets: []\n');
      expect(writeNotice(dir, kit: false), isTrue);
      expect(File('$dir/NOTICE').readAsStringSync(), isEmpty);
    });

    test('an unterminated block counts as different', () {
      final dir = _repo(
        {'assets/a.png': 'a'},
        entries: [_entry('assets/a.png', 'a')],
        notice: '$noticeBegin\nhalf',
      );
      expect(_messages(dir), hasLength(1));
      expect(writeNotice(dir, kit: false), isTrue);
      expect(_messages(dir), isEmpty);
    });
  });

  group('command', () {
    test('the real kit passes', () async {
      final r = await tool(['assets', '--project', realKit]);
      expect(r.out, contains('serenity_tool assets: passed'));
      expect(r.code, 0);
      expect(
        assetRoots(realKit, kit: true).map((r) => r.prefix),
        contains('packages/serenity_ui/'),
      );
    });

    test(
      'reports problems, --write fixes the block, paths are relative',
      () async {
        final dir = _repo(
          {'assets/a.png': 'a'},
          entries: [_entry('assets/a.png', 'a')],
        );
        final parent = Directory(dir).parent.path;
        final name = dir.substring(parent.length + 1);
        final bad = await tool(['assets', '--project', name], cwd: parent);
        expect(bad.code, 1);
        expect(bad.out, contains('FAIL assets-notice'));
        expect(bad.out, contains('1 problem(s)'));
        final fixed = await tool(['assets', '--write'], cwd: dir);
        expect(fixed.out, contains('NOTICE: third-party assets block written'));
        expect(fixed.code, 0);
        final again = await tool(['assets', '--write', '--project', dir]);
        expect(again.out, isNot(contains('block written')));
      },
    );

    test('rejects extra arguments', () async {
      final r = await tool(['assets', 'extra']);
      expect(r.code, 64);
      expect(r.err, contains('unexpected "extra"'));
    });
  });
}
