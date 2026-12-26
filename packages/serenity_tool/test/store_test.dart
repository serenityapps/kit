import 'dart:io';

import 'package:serenity_tool/src/store/store.dart';
import 'package:test/test.dart';

import 'support.dart';

/// A synced fixture app with the fixture listing (edited by [edit]).
Future<(String, String)> listed({void Function(String dir)? edit}) async {
  final kit = syncKit();
  final dir = syncApp(
    kit,
    edit: (d) {
      File('$d/store/listing.yaml')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          File('$fixtures/store/listing.yaml').readAsStringSync(),
        );
      edit?.call(d);
    },
  );
  expect((await tool(['sync', '--project', dir])).code, 0);
  return (dir, kit);
}

Future<Run> store(String dir, [List<String> extra = const []]) =>
    tool(['store', '--project', dir, ...extra]);

void listing(String dir, String from, String to) =>
    replaceIn('$dir/store/listing.yaml', from, to);

void main() {
  group('store (PLT-16f)', () {
    test('writes fastlane metadata with the org block and the review note; '
        'a second run changes nothing; check passes', () async {
      final (dir, _) = await listed();
      final r = await store(dir);
      expect(r.code, 0, reason: r.out + r.err);
      expect(
        r.out,
        allOf(
          contains('wrote fastlane/metadata/android/en-US/title.txt'),
          contains(
            'wrote fastlane/metadata/android/es-419/full_description.txt',
          ),
          contains('wrote fastlane/metadata/ios/es-MX/keywords.txt'),
          contains('wrote store/review-note.md'),
        ),
      );
      expect(
        read(dir, 'fastlane/metadata/android/en-US/title.txt'),
        'Unit Converter',
      );
      final full = read(
        dir,
        'fastlane/metadata/android/pt-BR/full_description.txt',
      );
      expect(full, startsWith('Digite um número, leia a resposta, copie.\n\n'));
      expect(full, contains('https://github.com/serenityapps/sync-app'));
      expect(full, contains('• Sem anúncios'));
      expect(
        read(dir, 'fastlane/metadata/ios/en-US/subtitle.txt'),
        'Length, mass and more',
      );
      expect(
        read(dir, 'store/review-note.md'),
        allOf(
          contains('(https://github.com/serenityapps/sync-app)'),
          contains(
            'and Rate. Units converts length'.replaceFirst('Rate', 'rate'),
          ),
          isNot(contains('%%')),
        ),
      );
      expect(
        (await store(dir)).out,
        contains('serenity_tool store: up to date'),
      );
      expect(
        (await tool(['check', '--project', dir])).out,
        contains('serenity_tool check: passed'),
      );
      File('$dir/fastlane/metadata/android/en-US/title.txt')
          .writeAsStringSync('Edited');
      expect(
        (await tool(['check', '--project', dir])).out,
        contains(
          'FAIL store-file: fastlane/metadata/android/en-US/title.txt differs',
        ),
      );
    });

    test('a listing over a limit fails and writes nothing', () async {
      final (dir, _) = await listed(
        edit: (d) {
          listing(d, 'title: "Unit Converter"', 'title: "${'U' * 31}"');
          listing(
            d,
            'short: "Convert length',
            'short: "${'s' * 30}Convert length',
          );
          listing(
            d,
            'subtitle: "Length, mass and more"',
            'subtitle: "${'x' * 31}"',
          );
          listing(
            d,
            'keywords: "unidades,converter,comprimento,métrico"',
            'keywords: "${'ç' * 51}"',
          );
          listing(d, 'keywords: "units,convert', 'keywords: "ab,units,convert');
          listing(
            d,
            '    Escribe un número, lee la respuesta, cópiala.',
            '    ${'e' * 3800}',
          );
        },
      );
      final r = await store(dir);
      expect(r.code, 1);
      for (final text in [
        'FAIL store-length: en title (Play) is 31 characters, the limit is 30',
        'en name (App Store) is 31 characters',
        'en short is 90 characters, the limit is 80',
        'en subtitle is 31 characters, the limit is 30',
        'pt keywords are 102 bytes (UTF-8), the limit is 100',
        'en keyword "ab" must be longer than two characters',
        'es full description (Play, with the org block) is',
        'es description (App Store, with the org block) is',
        'nothing written',
      ]) {
        expect(r.out, contains(text));
      }
      expect(Directory('$dir/fastlane').existsSync(), isFalse);
      expect(
        (await tool(['check', '--project', dir])).out,
        contains('FAIL store-length: en title (Play)'),
      );
    });

    test('promotional words in titles fail (case- and accent-insensitive); '
        'a word that only contains one passes', () async {
      final (dir, _) = await listed(
        edit: (d) {
          listing(d, 'title: "Unit Converter"', 'title: "Units: GRATIS"');
          listing(
            d,
            'subtitle: "Comprimento, massa e mais"',
            'subtitle: "Sem Anuncios"',
          );
          listing(
            d,
            'subtitle: "Longitud, masa y más"',
            'subtitle: "Freezer temps"',
          );
        },
      );
      final r = await store(dir);
      expect(
        r.out,
        allOf(
          contains(
            'FAIL store-title: en title "Units: GRATIS" contains "grátis"',
          ),
          contains('pt subtitle "Sem Anuncios" contains "sem anúncios"'),
          isNot(contains('es subtitle')),
        ),
      );
      expect(fold('Ação Ñ'), 'acao n');
    });

    test('a Play-only listing writes no App Store files and needs no review '
        'line; the App Store name needs two characters', () async {
      final (dir, _) = await listed(
        edit: (d) {
          listing(d, 'stores: [play, appstore]', 'stores: [play]');
          listing(d, 'review_line: "Units converts', 'other: "Units converts');
        },
      );
      final r = await store(dir);
      expect(r.code, 0, reason: r.out);
      expect(r.out, isNot(contains('ios')));
      expect(r.out, isNot(contains('review-note')));
      final (one, _) = await listed(
        edit: (d) {
          listing(d, 'stores: [play, appstore]', 'stores: [appstore]');
          listing(d, 'review_line: "Units converts', 'other: "Units converts');
          listing(d, 'title: "Unit Converter"', 'title: "U"');
          listing(d, '  subtitle: "Length, mass and more"\n', '');
          listing(d, '  keywords: "units,convert,length,mass,metric"\n', '');
        },
      );
      final r2 = await store(one);
      expect(
        r2.out,
        allOf(
          contains('en name needs at least 2 characters'),
          contains(
            'FAIL store-review-note: store/listing.yaml has no '
            'review_line',
          ),
        ),
      );
      expect(r2.out, isNot(contains('android')));
    });

    test('a listing without stores defaults to both', () async {
      final (dir, kit) = await listed(
        edit: (d) => listing(d, 'stores: [play, appstore]\n', ''),
      );
      final r = await store(dir, ['--kit-dir', kit, '--app', 'units']);
      expect(r.out, contains('wrote fastlane/metadata/ios/pt-BR/name.txt'));
      expect(
        read(dir, 'fastlane/metadata/android/en-US/full_description.txt'),
        contains('serenityapps/units'),
      );
    });

    test('input errors', () async {
      var (dir, kit) = await listed(
        edit: (d) => listing(d, 'stores: [play, appstore]', 'stores: [web]'),
      );
      expect((await store(dir)).err, contains('not "web"'));
      expect(
        (await tool(['check', '--project', dir])).out,
        contains('FAIL store: '),
      );
      (dir, kit) = await listed(edit: (d) => listing(d, '\npt:\n', '\nxx:\n'));
      expect((await store(dir)).err, contains('no `pt` listing'));
      (dir, kit) = await listed();
      replaceIn(
        '$kit/templates/store/store.yaml',
        '  es: {play',
        '  xx: {play',
      );
      expect((await store(dir)).err, contains('has no locale "es"'));
      replaceIn(
        '$kit/templates/store/store.yaml',
        '  xx: {play: es-419, appstore: es-MX}',
        '  xx: 1',
      );
      expect(
        (await store(dir)).err,
        contains('every locale entry must be a map'),
      );
      expect((await store(dir, ['x'])).err, contains('unexpected "x"'));
    });

    test('check skips apps without a listing', () async {
      final kit = syncKit();
      final dir = syncApp(kit);
      await tool(['sync', '--project', dir]);
      expect(
        (await tool(['check', '--project', dir])).out,
        contains('serenity_tool check: passed'),
      );
    });
  });
}
