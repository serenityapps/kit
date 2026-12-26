import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';
import 'package:serenity_ui/serenity_ui.dart';

Map<String, Object?> _arb(String locale) =>
    jsonDecode(File('l10n/core_$locale.arb').readAsStringSync())
        as Map<String, Object?>;

void main() {
  group('AppearanceSettings', () {
    test('follows the system until the user picks; writes notify', () async {
      final prefs = memoryPrefs(appKey: 'units');
      final settings = AppearanceSettings(prefs);
      var notified = 0;
      settings.addListener(() => notified++);
      expect(settings.value, SerenityAppearance.system);
      expect(await settings.set(SerenityAppearance.dark), isA<Ok<void>>());
      expect(notified, 1);
      expect(AppearanceSettings(prefs).value, SerenityAppearance.dark);
    });

    test('a failed write keeps the old value and notifies no one', () async {
      final stores = memoryKeyValueStores();
      final prefs = memoryPrefs(stores: stores);
      final settings = AppearanceSettings(prefs);
      var notified = 0;
      settings.addListener(() => notified++);
      (stores.backedUp as MemoryKeyValueStore).writeError = Exception('full');
      expect(await settings.set(SerenityAppearance.light), isA<Error<void>>());
      expect(notified, 0);
      expect(settings.value, SerenityAppearance.system);
    });
  });

  testWidgets('the shell adds core strings and follows the appearance', (
    tester,
  ) async {
    final settings = AppearanceSettings(memoryPrefs());
    late SerenityThemeData theme;
    late CoreLocalizations strings;
    await tester.pumpWidget(
      SerenityShell(
        title: 'Units',
        appearance: settings,
        locale: const Locale('pt'),
        home: Builder(
          builder: (context) {
            theme = SerenityTheme.of(context);
            strings = CoreLocalizations.of(context);
            return SerenityScaffold(
              title: 'Units',
              actions: [SettingsButton(onPressed: () {})],
              body: const SizedBox(),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(strings.settingsTitle, 'Configurações');
    expect(find.bySemanticsLabel('Configurações'), findsOneWidget);
    expect(theme.colors, same(SerenityColors.light));
    await settings.set(SerenityAppearance.dark);
    await tester.pump();
    expect(theme.colors, same(SerenityColors.dark));
  });

  testWidgets('a pushed screen gets a Back button labelled with core\'s '
      'string', (tester) async {
    await tester.pumpWidget(
      SerenityShell(
        title: 'Units',
        appearance: AppearanceSettings(memoryPrefs()),
        locale: const Locale('pt'),
        home: Builder(
          builder: (context) => SerenityScaffold(
            title: 'Units',
            body: SerenityButton(
              label: 'Open',
              onPressed: () => Navigator.of(context).push(
                SerenityPageRoute<void>(
                  builder: (_) =>
                      const SerenityScaffold(title: 'Picker', body: SizedBox()),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Voltar'), findsNothing);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Voltar'));
    await tester.pumpAndSettle();
    expect(find.text('Picker'), findsNothing);
  });

  test('every locale has every key, with descriptions in en', () {
    final en = _arb('en');
    final keys = en.keys.where((k) => !k.startsWith('@')).toSet();
    for (final k in keys) {
      final meta = en['@$k'];
      expect(meta, isA<Map<String, Object?>>(), reason: '@$k');
      expect((meta! as Map)['description'], isNotEmpty, reason: '@$k');
    }
    for (final locale in ['pt', 'es']) {
      final other = _arb(locale);
      expect(
        other.keys.where((k) => !k.startsWith('@')).toSet(),
        keys,
        reason: locale,
      );
    }
    expect(CoreLocalizations.supportedLocales, [
      const Locale('en'),
      const Locale('es'),
      const Locale('pt'),
    ]);
  });

  test('about info defaults to the build version', () {
    final about = AboutInfo(
      appName: 'Units',
      appId: 'org.serenityapps.units',
      sourceUrl: Uri.parse('https://github.com/serenityapps/units'),
    );
    expect(about.version, AboutInfo.buildVersion);
    expect(AboutInfo.buildVersion, '0.0.0-dev');
    expect(about.appStoreId, isNull);
    final title = ['Copy'].first;
    final tip = HelpTip(title: title, body: 'Tap the result');
    expect(tip.title, 'Copy');
  });

  group('FakeSupportActions', () {
    test('records calls; outcomes end pending', () async {
      final fake = FakeSupportActions();
      await fake.refresh();
      await fake.support();
      expect(fake.pending, isTrue);
      fake.nextOutcome = SupportOutcome.failed;
      await fake.restore();
      expect(fake.pending, isFalse);
      expect(fake.isSupporter, isFalse);
      fake.nextOutcome = SupportOutcome.restored;
      await fake.restore();
      expect(fake.isSupporter, isTrue);
      expect(fake.lastOutcome, SupportOutcome.restored);
      expect(fake.calls, ['refresh', 'support', 'restore', 'restore']);
    });
  });
}
