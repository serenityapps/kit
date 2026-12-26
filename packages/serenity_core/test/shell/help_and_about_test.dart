import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_test/serenity_test.dart';

import 'harness.dart';

class _Entry extends LicenseEntry {
  const _Entry(this.packages, this.paragraphs);

  @override
  final List<String> packages;

  @override
  final List<LicenseParagraph> paragraphs;
}

Stream<LicenseEntry> _packages() => Stream.fromIterable([
  const LicenseEntryWithLineBreaks(['zeta', 'alpha'], 'Alpha licence text'),
  const _Entry(
    ['alpha'],
    [
      LicenseParagraph('TITLE', LicenseParagraph.centeredIndent),
      LicenseParagraph('indented line', 2),
    ],
  ),
]);

class _Bundle extends CachingAssetBundle {
  _Bundle(this.files);

  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async {
    final text = files[key];
    if (text == null) throw FlutterError('missing $key');
    return ByteData.sublistView(Uint8List.fromList(text.codeUnits));
  }
}

void main() {
  tearDown(Log.clear);

  testWidgets('about: version, no data, licence, source', (tester) async {
    final f = ShellFixture();
    await pumpScreen(tester, HelpAndAboutScreen(services: f.services));
    expect(find.text('1.0.0'), findsOneWidget);
    expect(find.text('This app collects no data.'), findsOneWidget);
    expect(find.text('Apache 2.0, free and open source'), findsOneWidget);
    await tester.tap(find.text('Source code'));
    await tester.pumpAndSettle();
    expect(
      f.port.launched.single,
      Uri.parse('https://github.com/serenityapps/units'),
    );
    expect(find.text('Couldn’t open the link.'), findsNothing);
    f.port.opens = false;
    await tester.tap(find.text('Source code'));
    await tester.pumpAndSettle();
    expect(find.text('Couldn’t open the link.'), findsOneWidget);
    await expectAccessible(tester);
  });

  testWidgets('help and tips lists the app tips, or says there are none', (
    tester,
  ) async {
    final f = ShellFixture(
      tips: const [
        HelpTip(title: 'Copy', body: 'Tap the result to copy it'),
        HelpTip(title: 'Swap', body: 'Swap units with the arrows'),
      ],
    );
    await pumpScreen(tester, HelpAndAboutScreen(services: f.services));
    await tester.tap(find.text('Help and tips'));
    await tester.pumpAndSettle();
    expect(find.text('Tap the result to copy it'), findsOneWidget);
    expect(find.text('Swap'), findsOneWidget);
    await expectAccessible(tester);
  });

  testWidgets('help and tips without tips', (tester) async {
    await pumpScreen(tester, TipsScreen(services: ShellFixture().services));
    expect(find.text('No tips for this app yet.'), findsOneWidget);
  });

  testWidgets('privacy says nothing leaves the phone', (tester) async {
    final f = ShellFixture();
    await pumpScreen(tester, HelpAndAboutScreen(services: f.services));
    await tester.tap(find.text('Privacy'));
    await tester.pumpAndSettle();
    expect(find.textContaining('collects no data'), findsOneWidget);
    expect(find.textContaining('Nothing is sent'), findsOneWidget);
    await expectAccessible(tester);
  });

  testWidgets('diagnostics shows the log and copies it on request', (
    tester,
  ) async {
    Log.info('started');
    Log.warn('prefs value corrupt');
    final f = ShellFixture();
    await pumpScreen(tester, HelpAndAboutScreen(services: f.services));
    await tester.tap(find.text('Diagnostics'));
    await tester.pumpAndSettle();
    expect(find.text('INFO started'), findsOneWidget);
    expect(find.text('WARN prefs value corrupt'), findsOneWidget);
    expect(f.clipboard.copies, isEmpty); // nothing happens on its own
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(
      f.clipboard.copies.single.text,
      'Units 1.0.0 (org.serenityapps.units) · android · en\n'
      'INFO started\nWARN prefs value corrupt',
    );
    expect(f.clipboard.copies.single.sensitive, isFalse);
    expect(find.text('Copied'), findsOneWidget);
    await expectAccessible(tester);

    f.clipboard.error = Exception('no clipboard');
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(find.text('Couldn’t copy. Try again.'), findsOneWidget);
  });

  testWidgets('diagnostics with an empty log', (tester) async {
    Log.clear();
    final f = ShellFixture();
    await pumpScreen(tester, DiagnosticsScreen(services: f.services));
    expect(find.text('No messages yet.'), findsOneWidget);
  });

  testWidgets('licences: assets first, then packages with their text', (
    tester,
  ) async {
    final f = ShellFixture(
      licences: LicenceSources(
        packages: _packages,
        assets: () async => [
          ThirdPartyAsset(
            title: 'Rain loop',
            author: 'Jane Doe',
            licence: 'CC0-1.0',
            sourceUrl: Uri.parse('https://freesound.org/s/1'),
          ),
          const ThirdPartyAsset(
            title: 'Lucide',
            author: 'Lucide contributors',
            licence: 'ISC',
          ),
        ],
      ),
    );
    await pumpScreen(tester, HelpAndAboutScreen(services: f.services));
    await tester.tap(find.text('Open-source licences'));
    await tester.pump();
    expect(find.text('Loading licences…'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Sounds, images and other files'), findsOneWidget);
    expect(find.text('Jane Doe · CC0-1.0'), findsOneWidget);
    expect(find.text('Lucide contributors · ISC'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('alpha')).dy,
      lessThan(tester.getTopLeft(find.text('zeta')).dy),
    );
    await expectAccessible(tester);

    await tester.tap(find.text('Rain loop'));
    await tester.pumpAndSettle();
    expect(f.port.launched.single, Uri.parse('https://freesound.org/s/1'));
    f.port.opens = false;
    await tester.tap(find.text('Rain loop'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('alpha'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha licence text'), findsOneWidget);
    expect(find.text('TITLE'), findsOneWidget);
    expect(find.text('indented line'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('indented line')).dx,
      greaterThan(tester.getTopLeft(find.text('Alpha licence text')).dx),
    );
  });

  testWidgets('licences without assets list only packages', (tester) async {
    final f = ShellFixture(licences: const LicenceSources(packages: _packages));
    await pumpScreen(tester, LicencesScreen(services: f.services));
    expect(find.text('Sounds, images and other files'), findsNothing);
    expect(find.text('Software'), findsOneWidget);
  });

  group('ThirdPartyAsset', () {
    test('parses the generated list and skips broken entries', () {
      final assets = ThirdPartyAsset.parseList('''
        [
          {"title": "Rain", "author": "Jane", "licence": "CC0-1.0",
           "source_url": "https://freesound.org/s/1"},
          {"title": "Wind", "author": "Ann", "licence": "CC-BY-4.0"},
          {"title": "Broken"},
          "not an object"
        ]''');
      expect(assets.map((a) => a.title), ['Rain', 'Wind']);
      expect(assets.first.sourceUrl, Uri.parse('https://freesound.org/s/1'));
      expect(assets.last.sourceUrl, isNull);
      expect(ThirdPartyAsset.parseList('{"a": 1}'), isEmpty);
      expect(ThirdPartyAsset.parseList('not json'), isEmpty);
      expect(Log.recent, hasLength(4));
    });

    test('reads the bundle file, none when it is missing', () async {
      expect(await LicenceSources.bundledAssetCredits(_Bundle({})), isEmpty);
      final assets = await LicenceSources.bundledAssetCredits(
        _Bundle({
          'assets/third_party_assets.json':
              '[{"title": "Rain", "author": "Jane", "licence": "CC0-1.0"}]',
        }),
      );
      expect(assets.single.author, 'Jane');
    });

    test('defaults read Flutter and the root bundle', () {
      const sources = LicenceSources();
      expect(sources.assets, LicenceSources.bundledAssetCredits);
      expect(sources.packages(), isA<Stream<LicenseEntry>>());
    });
  });

  testScreenGoldens(
    'help and about',
    () => HelpAndAboutScreen(services: ShellFixture().services),
    file: 'help_and_about',
    variants: goldenVariants(),
  );
}
