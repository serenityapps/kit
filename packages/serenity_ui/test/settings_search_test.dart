import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

Widget _rows({
  bool on = true,
  ValueChanged<bool>? onToggle,
  VoidCallback? onTap,
}) => SingleChildScrollView(
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const SectionHeader(title: 'Conversion'),
      SettingsRow.toggle(
        title: 'Remember recent conversions',
        subtitle: 'Kept on this phone only',
        on: on,
        onChanged: onToggle,
      ),
      SettingsRow.choice(title: 'Precision', value: 'Auto', onTap: onTap),
      SettingsRow.link(title: 'Help and tips', onTap: onTap),
      SettingsRow.link(title: 'Source code', onTap: onTap, external: true),
      const SettingsRow.value(title: 'Version', value: '1.0.0'),
      SettingsRow.value(title: 'Build', value: '42', onTap: onTap),
    ],
  ),
);

void main() {
  group('SettingsRow and SectionHeader', () {
    test('a header holds its title', () {
      // ignore: prefer_const_constructors
      expect(SectionHeader(title: 'Length').title, 'Length');
    });

    testWidgets('each kind: one node, right state, taps', (tester) async {
      final toggles = <bool>[];
      var taps = 0;
      await pumpSerenity(
        tester,
        _rows(onToggle: toggles.add, onTap: () => taps++),
        screen: true,
      );
      await tester.tap(find.text('Remember recent conversions'));
      expect(toggles, [false]);
      expect(
        tester.getSemantics(
          find.bySemanticsLabel(
            'Remember recent conversions, Kept on this phone only',
          ),
        ),
        matchesSemantics(
          label: 'Remember recent conversions, Kept on this phone only',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasToggledState: true,
          isToggled: true,
          hasTapAction: true,
        ),
      );
      await tester.tap(find.text('Precision'));
      await tester.tap(find.text('Help and tips'));
      await tester.tap(find.text('Source code'));
      await tester.tap(find.text('Build'));
      await tester.tap(find.text('Version'));
      expect(taps, 4);
      expect(find.bySemanticsLabel('Precision, Auto'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Version, 1.0.0')),
        matchesSemantics(label: 'Version, 1.0.0'),
      );
      expect(
        tester.getSemantics(find.text('Conversion')),
        matchesSemantics(label: 'Conversion', isHeader: true),
      );
      await expectAccessible(tester);
    });

    testWidgets('disabled rows', (tester) async {
      await pumpSerenity(tester, _rows(on: false), screen: true);
      await tester.tap(find.text('Remember recent conversions'));
      expect(
        tester.getSemantics(
          find.bySemanticsLabel(
            'Remember recent conversions, Kept on this phone only',
          ),
        ),
        matchesSemantics(
          label: 'Remember recent conversions, Kept on this phone only',
          isButton: true,
          hasEnabledState: true,
          hasToggledState: true,
        ),
      );
    });
  });

  group('SerenitySearchField', () {
    testWidgets('hint, typing, clear, submit, accessible', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final changes = <String>[];
      final submits = <String>[];
      await pumpSerenity(
        tester,
        SizedBox(
          width: 288,
          child: SerenitySearchField(
            controller: controller,
            hint: 'Search units',
            clearLabel: 'Clear search',
            onChanged: changes.add,
            onSubmitted: submits.add,
          ),
        ),
      );
      expect(find.text('Search units'), findsOneWidget);
      expect(find.bySemanticsLabel('Clear search'), findsNothing);
      await tester.tap(find.byType(SerenitySearchField));
      await tester.enterText(find.byType(EditableText), 'mile');
      await tester.pump();
      expect(changes, ['mile']);
      expect(find.text('Search units'), findsNothing);
      await expectAccessible(tester);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      expect(submits, ['mile']);
      await tester.tap(find.bySemanticsLabel('Clear search'));
      await tester.pump();
      expect(controller.text, '');
      expect(changes, ['mile', '']);
      expect(find.text('Search units'), findsOneWidget);
      expect(find.bySemanticsLabel('Search units'), findsOneWidget);
    });

    testWidgets('uses a given focus node', (tester) async {
      final controller = TextEditingController(text: 'kg');
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await pumpSerenity(
        tester,
        SizedBox(
          width: 288,
          child: SerenitySearchField(
            controller: controller,
            hint: 'Search units',
            clearLabel: 'Clear search',
            focusNode: focus,
            autofocus: true,
          ),
        ),
      );
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      await tester.tap(find.bySemanticsLabel('Clear search'));
      expect(controller.text, '');
    });
  });

  testGoldens(
    'settings rows',
    () => _rows(onToggle: (_) {}, onTap: () {}),
    file: 'settings_rows',
    screen: true,
  );

  testGoldens(
    'settings rows, toggle off and disabled',
    () => _rows(on: false),
    file: 'settings_rows_disabled',
    screen: true,
    variants: goldenVariants(),
  );

  testGoldens(
    'settings rows with long titles: the value goes under the title when a '
    'word would break beside it',
    () => SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SettingsRow.choice(
            title: 'Appearance',
            value: 'System',
            onTap: () {},
          ),
          SettingsRow.choice(
            title: 'Temperature',
            subtitle: 'Shown first in results',
            value: 'Fahrenheit',
            onTap: () {},
          ),
          const SettingsRow.value(title: 'Licence', value: 'Apache 2.0'),
        ],
      ),
    ),
    file: 'settings_rows_long',
    screen: true,
  );

  testWidgets('a value sits beside the title while every word fits, and '
      'under it at 2× text', (tester) async {
    Future<(Offset, Offset)> centres(double scale) async {
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        SerenityApp(
          title: 'test',
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: scale,
            maxScaleFactor: scale,
            child: SerenityScaffold(
              title: 'Settings',
              body: SettingsRow.choice(
                title: 'Appearance',
                value: 'System',
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      return (
        tester.getCenter(find.text('Appearance')),
        tester.getCenter(find.text('System')),
      );
    }

    final (title1, value1) = await centres(1);
    expect(value1.dy, title1.dy);
    expect(value1.dx, greaterThan(title1.dx));
    final (title2, value2) = await centres(2);
    expect(value2.dy, greaterThan(title2.dy));
    expect(
      tester.getTopLeft(find.text('System')).dx,
      tester.getTopLeft(find.text('Appearance')).dx,
    );
    expect(find.bySemanticsLabel('Appearance, System'), findsOneWidget);
  });

  testGoldens(
    'search field, empty and with text',
    () => SizedBox(
      width: 288,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SerenitySearchField(
            controller: TextEditingController(),
            hint: 'Search units',
            clearLabel: 'Clear search',
          ),
          const SizedBox(height: SerenitySpacing.m),
          SerenitySearchField(
            controller: TextEditingController(text: 'nautical mile'),
            hint: 'Search units',
            clearLabel: 'Clear search',
          ),
        ],
      ),
    ),
    file: 'search_field',
  );
}
