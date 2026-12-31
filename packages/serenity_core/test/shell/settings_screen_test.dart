import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

import 'harness.dart';

List<SettingsSection> _conversion([int rows = 3]) => [
  SettingsSection(
    title: 'Conversion',
    rows: [
      for (var i = 0; i < rows; i++)
        SettingsRow.toggle(title: 'Row $i', on: true, onChanged: (_) {}),
    ],
  ),
];

void main() {
  testWidgets('core rows after the app sections', (tester) async {
    final f = ShellFixture();
    await pumpScreen(
      tester,
      SettingsScreen(services: f.services, appSections: _conversion()),
    );
    expect(find.text('Settings'), findsOneWidget);
    final order = [
      'Conversion',
      'Row 0',
      'General',
      'Appearance',
      'Haptics',
      'Support and rate',
      'Help and about',
    ];
    for (var i = 1; i < order.length; i++) {
      expect(
        tester.getTopLeft(find.text(order[i])).dy,
        greaterThan(tester.getTopLeft(find.text(order[i - 1])).dy),
        reason: '${order[i]} below ${order[i - 1]}',
      );
    }
    expect(find.text('System'), findsOneWidget);
  });

  testWidgets('no Haptics row when the app has no haptics', (tester) async {
    final f = ShellFixture(haptics: false);
    await pumpScreen(tester, SettingsScreen(services: f.services));
    expect(find.text('Haptics'), findsNothing);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Support and rate'), findsOneWidget);
    expect(find.text('Help and about'), findsOneWidget);
  });

  testWidgets('an app adds at most 8 rows', (tester) async {
    final f = ShellFixture();
    expect(SettingsScreen.maxAppRows, 8);
    expect(
      SettingsScreen(services: f.services, appSections: _conversion(8)),
      isA<SettingsScreen>(),
    );
    expect(
      () => SettingsScreen(
        services: f.services,
        appSections: [..._conversion(5), ..._conversion(4)],
      ),
      throwsA(isA<AssertionError>()),
    );
    expect(SettingsScreen.appRowCount(_conversion(5)), 5);
  });

  testWidgets('Haptics toggles the core switch', (tester) async {
    final f = ShellFixture();
    await pumpScreen(tester, SettingsScreen(services: f.services));
    await tester.tap(find.text('Haptics'));
    await tester.pumpAndSettle();
    expect(f.hapticsFake.enabled, isFalse);
  });

  testWidgets('Appearance opens a sheet and the shell follows the pick', (
    tester,
  ) async {
    final f = ShellFixture();
    late SerenityThemeData theme;
    await tester.pumpWidget(
      SerenityShell(
        title: 'Units',
        appearance: f.appearance,
        home: Builder(
          builder: (context) {
            theme = SerenityTheme.of(context);
            return SettingsScreen(services: f.services);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(theme.colors, same(SerenityColors.light));

    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    expect(find.text('Light'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(f.appearance.value, SerenityAppearance.dark);
    expect(theme.colors, same(SerenityColors.dark));
    expect(find.text('Dark'), findsOneWidget); // the row's value

    // Closing the sheet keeps the choice.
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Close').last);
    await tester.pumpAndSettle();
    expect(f.appearance.value, SerenityAppearance.dark);
  });

  testWidgets('rows open Support and rate and Help and about; Back returns', (
    tester,
  ) async {
    final f = ShellFixture();
    await tester.pumpWidget(
      SerenityShell(
        title: 'Units',
        appearance: f.appearance,
        home: Builder(
          builder: (context) => SerenityScaffold(
            title: 'Units',
            actions: [
              SettingsButton(
                onPressed: () =>
                    Navigator.of(context)
                        .push(SettingsScreen.route(services: f.services)),
              ),
            ],
            body: const SizedBox(),
          ),
        ),
      ),
    );
    await tester.tap(find.bySemanticsLabel('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Support and rate'));
    await tester.pumpAndSettle();
    expect(find.text('Restore purchase'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Help and about'));
    await tester.pumpAndSettle();
    expect(find.text('Open-source licences'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.text('General'), findsNothing);
  });

  testWidgets('passes the accessibility suite', (tester) async {
    final f = ShellFixture();
    await pumpScreen(
      tester,
      SettingsScreen(services: f.services, appSections: _conversion()),
    );
    await expectAccessible(tester);
  });

  for (final (locale, title, general) in [
    ('pt', 'Configurações', 'Geral'),
    ('es', 'Configuración', 'General'),
  ]) {
    testWidgets('speaks $locale', (tester) async {
      final f = ShellFixture();
      await pumpScreen(
        tester,
        SettingsScreen(services: f.services),
        locale: Locale(locale),
      );
      expect(find.text(title), findsOneWidget);
      expect(find.text(general), findsOneWidget);
    });
  }

  group('at 2× text on a 320 dp phone', () {
    setUpAll(loadSerenityFonts);
    for (final (locale, title) in [
      ('en', 'Settings'),
      ('pt', 'Configurações'),
      ('es', 'Configuración'),
    ]) {
      testWidgets('$locale: "$title" and every row break only between words', (
        tester,
      ) async {
        final f = ShellFixture();
        await expectWordSafe(
          tester,
          SettingsScreen(services: f.services, appSections: _conversion()),
          locale: Locale(locale),
          localizationsDelegates: coreDelegates,
          screen: true,
        );
        expect(find.text(title), findsOneWidget);
        await expectAccessible(tester);
      });
    }
  });

  testScreenGoldens(
    'settings screen',
    () => SettingsScreen(
      services: ShellFixture().services,
      appSections: _conversion(),
    ),
    file: 'settings',
  );
}
