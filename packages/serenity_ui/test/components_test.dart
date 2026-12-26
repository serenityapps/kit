import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

Widget _host(Widget child) => SerenityApp(
  title: 'test',
  home: SerenityScaffold(
    title: 'Screen',
    body: Center(child: child),
  ),
);

void main() {
  testWidgets('button meets a11y guidelines and fires', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      _host(SerenityButton(label: 'Convert', onPressed: () => taps++)),
    );

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));

    await tester.tap(find.text('Convert'));
    expect(taps, 1);
    expect(find.bySemanticsLabel('Convert'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('disabled button ignores taps', (tester) async {
    await tester.pumpWidget(
      _host(const SerenityButton(label: 'Off', onPressed: null)),
    );
    await tester.tap(find.text('Off'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('list tile meets a11y guidelines and reads both lines', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      _host(
        SerenityListTile(
          title: 'Length',
          subtitle: 'Metres, feet, miles',
          onTap: () => taps++,
        ),
      ),
    );

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    expect(
      find.bySemanticsLabel('Length, Metres, feet, miles'),
      findsOneWidget,
    );

    await tester.tap(find.text('Length'));
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('scaffold title is a semantic header', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(const SizedBox()));
    final node = tester.getSemantics(find.text('Screen'));
    expect(node.flagsCollection.isHeader, isTrue);
    handle.dispose();
  });

  testWidgets('layout survives 200% text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SerenityButton(label: 'Convert', onPressed: () {}),
            const SerenityListTile(title: 'Length', subtitle: 'Metres'),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('follows dark and high-contrast settings', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(highContrast: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    late SerenityThemeData data;
    await tester.pumpWidget(
      SerenityApp(
        title: 'test',
        home: Builder(
          builder: (context) {
            data = SerenityTheme.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(data.colors, same(SerenityColors.highContrastDark));
  });

  testWidgets('pushes and pops pages with the shared route', (tester) async {
    await tester.pumpWidget(
      SerenityApp(
        title: 'test',
        home: Builder(
          builder: (context) => SerenityScaffold(
            title: 'First',
            body: SerenityButton(
              label: 'Open',
              onPressed: () => Navigator.of(context).push(
                SerenityPageRoute<void>(
                  builder: (_) => const SerenityScaffold(
                    title: 'Second',
                    backLabel: 'Back',
                    body: SizedBox(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsOneWidget);

    // The pushed screen has a Back button; the first one has none.
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.text('First'), findsOneWidget);
    expect(find.bySemanticsLabel('Back'), findsNothing);
  });

  testWidgets('appearance overrides the system brightness, not contrast', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    late SerenityThemeData data;
    Widget app(SerenityAppearance appearance) => SerenityApp(
      title: 'test',
      appearance: appearance,
      home: Builder(
        builder: (context) {
          data = SerenityTheme.of(context);
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(app(SerenityAppearance.system));
    expect(data.colors, same(SerenityColors.dark));
    await tester.pumpWidget(app(SerenityAppearance.light));
    expect(data.colors, same(SerenityColors.light));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpWidget(app(SerenityAppearance.dark));
    expect(data.colors, same(SerenityColors.dark));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(highContrast: true);
    await tester.pumpWidget(app(SerenityAppearance.light));
    expect(data.colors, same(SerenityColors.highContrastLight));
  });

  testWidgets('scaffold puts leading before the title', (tester) async {
    await tester.pumpWidget(
      _host(
        SerenityScaffold(
          title: 'Second',
          leading: SerenityIconButton(
            icon: SerenityIcons.arrowLeft,
            label: 'Back',
            onPressed: () {},
          ),
          body: const SizedBox(),
        ),
      ),
    );
    final back = tester.getCenter(find.byType(SerenityIconButton));
    final title = tester.getCenter(find.text('Second'));
    expect(back.dx, lessThan(title.dx));
  });

  group('scaffold Back button', () {
    Widget pushed({
      String? backLabel,
      Widget? leading,
      String Function(BuildContext)? appLabel,
      TextDirection direction = TextDirection.ltr,
    }) => SerenityApp(
      title: 'test',
      backLabel: appLabel,
      home: Directionality(
        textDirection: direction,
        child: Navigator(
          onGenerateInitialRoutes: (_, _) => [
            SerenityPageRoute<void>(
              builder: (_) => const SerenityScaffold(
                title: 'First',
                backLabel: 'Back',
                body: SizedBox(),
              ),
            ),
            SerenityPageRoute<void>(
              builder: (_) => SerenityScaffold(
                title: 'Picker',
                backLabel: backLabel,
                leading: leading,
                body: const SizedBox(),
              ),
            ),
          ],
        ),
      ),
    );

    testWidgets('is labelled, at least 48 dp, before the title, and pops', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(pushed(backLabel: 'Back'));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      final back = find.bySemanticsLabel('Back');
      expect(back, findsOneWidget);
      final size = tester.getSize(find.byType(SerenityIconButton));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      expect(
        tester.getCenter(find.byType(SerenityIconButton)).dx,
        lessThan(tester.getCenter(find.text('Picker')).dx),
      );
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.text('Picker'), findsNothing);
      expect(find.text('First'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('sits after the title in right-to-left, its arrow mirrored', (
      tester,
    ) async {
      await tester.pumpWidget(
        pushed(backLabel: 'Back', direction: TextDirection.rtl),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.byType(SerenityIconButton)).dx,
        greaterThan(tester.getCenter(find.text('Picker')).dx),
      );
      final icon = tester.widget<Icon>(
        find.descendant(
          of: find.byType(SerenityIconButton),
          matching: find.byType(Icon),
        ),
      );
      expect(icon.icon, SerenityIcons.arrowLeft);
      expect(icon.icon!.matchTextDirection, isTrue);
    });

    testWidgets("takes the app's label, updated with it", (tester) async {
      var label = 'Back';
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(pushed(appLabel: (_) => label));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Back'), findsOneWidget);
      label = 'Voltar';
      await tester.pumpWidget(pushed(appLabel: (_) => label));
      expect(find.bySemanticsLabel('Voltar'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('leading replaces it', (tester) async {
      await tester.pumpWidget(
        pushed(backLabel: 'Back', leading: const Text('Mine')),
      );
      expect(find.text('Mine'), findsOneWidget);
      expect(find.byType(SerenityIconButton), findsNothing);
    });

    testWidgets('a pushed screen with no label fails an assert', (
      tester,
    ) async {
      await tester.pumpWidget(pushed());
      expect(
        '${tester.takeException()}',
        contains('"Picker" is on a route that can pop but has no Back label'),
      );
      expect(find.byType(SerenityIconButton), findsNothing);
    });
  });
}
