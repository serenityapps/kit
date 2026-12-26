import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

const _options = [
  SegmentOption('auto', 'Auto'),
  SegmentOption('fixed', 'Fixed'),
  SegmentOption('sci', 'Scientific'),
];

Widget _segmented({String value = 'auto', ValueChanged<String>? onChanged}) =>
    SizedBox(
      width: 288,
      child: SegmentedControl<String>(
        semanticLabel: 'Precision',
        options: _options,
        value: value,
        onChanged: onChanged,
      ),
    );

void main() {
  group('SegmentedControl', () {
    testWidgets('segments at 1× text: select, semantics, accessible', (
      tester,
    ) async {
      final picked = <String>[];
      await pumpSerenity(tester, _segmented(onChanged: picked.add));
      expect(find.byType(SerenityRadioRow), findsNothing);
      await tester.tap(find.text('Scientific'));
      expect(picked, ['sci']);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Auto')),
        matchesSemantics(
          label: 'Auto',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasSelectedState: true,
          isSelected: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
      expect(find.bySemanticsLabel('Precision'), findsOneWidget);
      await expectAccessible(tester);
    });

    testWidgets('switches to a radio list at 2× text', (tester) async {
      final picked = <String>[];
      await pumpSerenity(
        tester,
        _segmented(value: 'fixed', onChanged: picked.add),
        variant: GoldenVariant.light2x,
      );
      expect(find.byType(SerenityRadioRow), findsNWidgets(3));
      await tester.tap(find.text('Auto'));
      expect(picked, ['auto']);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Fixed')),
        matchesSemantics(
          label: 'Fixed',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasCheckedState: true,
          isChecked: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
      await expectAccessible(tester);
    });

    test('options hold a value and a label', () {
      // ignore: prefer_const_constructors
      final option = SegmentOption(1, 'One');
      expect((option.value, option.label), (1, 'One'));
    });

    testWidgets('fits measures with the text scale', (tester) async {
      late bool narrow;
      late bool wide;
      await pumpSerenity(
        tester,
        Builder(
          builder: (context) {
            narrow = SegmentedControl.fits(context, ['Scientific', 'x'], 120);
            wide = SegmentedControl.fits(context, ['Scientific', 'x'], 400);
            return const SizedBox();
          },
        ),
      );
      expect(narrow, isFalse);
      expect(wide, isTrue);
    });

    testWidgets('disabled: nothing picks', (tester) async {
      await pumpSerenity(tester, _segmented());
      await tester.tap(find.text('Fixed'));
      await pumpSerenity(tester, _segmented(), variant: GoldenVariant.light2x);
      await tester.tap(find.text('Fixed'));
      expect(tester.takeException(), isNull);
    });
  });

  group('SerenityChip', () {
    testWidgets('selected toggle chip with a × button', (tester) async {
      final log = <String>[];
      await pumpSerenity(
        tester,
        SerenityChip(
          label: 'km to mi',
          selected: true,
          onTap: () => log.add('tap'),
          onRemove: () => log.add('remove'),
          removeLabel: 'Remove km to mi',
        ),
      );
      await tester.tap(find.text('km to mi'));
      await tester.tap(find.bySemanticsLabel('Remove km to mi'));
      expect(log, ['tap', 'remove']);
      expect(
        tester.getSemantics(find.bySemanticsLabel('km to mi')),
        matchesSemantics(
          label: 'km to mi',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasSelectedState: true,
          isSelected: true,
          hasTapAction: true,
        ),
      );
      await expectAccessible(tester);
    });

    testWidgets('menu: long press, more button, pick, close', (tester) async {
      final log = <String>[];
      await pumpSerenity(
        tester,
        SerenityChip(
          label: 'Metres',
          onTap: () => log.add('tap'),
          actions: [
            SerenityChipAction(
              label: 'Add to favourites',
              onSelected: () => log.add('fav'),
            ),
            SerenityChipAction(
              label: 'Remove from recents',
              onSelected: () => log.add('drop'),
            ),
          ],
          actionsLabel: 'More for Metres',
          closeMenuLabel: 'Close menu',
        ),
      );
      // Long press opens the menu; picking an action closes it.
      await tester.longPress(find.text('Metres'));
      await tester.pump();
      expect(find.text('Add to favourites'), findsOneWidget);
      await expectAccessible(tester);
      await tester.tap(find.text('Add to favourites'));
      await tester.pump();
      expect(find.text('Add to favourites'), findsNothing);

      // The more button is the tap alternative; a tap outside closes.
      await tester.tap(find.bySemanticsLabel('More for Metres'));
      await tester.pump();
      expect(find.text('Remove from recents'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      expect(find.text('Remove from recents'), findsNothing);

      // Escape closes too.
      await tester.tap(find.bySemanticsLabel('More for Metres'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('Remove from recents'), findsNothing);
      expect(log, ['fav']);

      // Screen readers get the actions in their actions list.
      tester.semantics.customAction(
        find.semantics.byLabel('Metres'),
        const CustomSemanticsAction(label: 'Remove from recents'),
      );
      await tester.pump();
      expect(log, ['fav', 'drop']);
    });

    testWidgets('menu opens above a chip at the bottom edge', (tester) async {
      await pumpSerenity(
        tester,
        Align(
          alignment: Alignment.bottomLeft,
          child: SerenityChip(
            label: 'Metres',
            onTap: () {},
            actions: [SerenityChipAction(label: 'Pin', onSelected: () {})],
            actionsLabel: 'More',
            closeMenuLabel: 'Close menu',
          ),
        ),
        screen: true,
      );
      await tester.tap(find.bySemanticsLabel('More'));
      await tester.pump();
      expect(
        tester.getRect(find.text('Pin')).bottom,
        lessThan(tester.getRect(find.text('Metres')).top),
      );
      // Rebuilding with the menu open keeps it anchored.
      await pumpSerenity(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: SerenityChip(
            label: 'Metres',
            onTap: () {},
            actions: [SerenityChipAction(label: 'Pin', onSelected: () {})],
            actionsLabel: 'More',
            closeMenuLabel: 'Close menu',
          ),
        ),
        screen: true,
      );
      await tester.pump();
      expect(
        tester.getRect(find.text('Pin')).top,
        greaterThanOrEqualTo(tester.getRect(find.text('Metres')).bottom),
      );
    });

    testWidgets('disabled chip', (tester) async {
      await pumpSerenity(
        tester,
        SerenityChip(
          label: 'Off',
          onTap: null,
          actions: [SerenityChipAction(label: 'Pin', onSelected: () {})],
          actionsLabel: 'More',
          closeMenuLabel: 'Close menu',
        ),
      );
      await tester.tap(find.bySemanticsLabel('More'));
      await tester.pump();
      expect(find.text('Pin'), findsNothing);
    });
  });

  testGoldens(
    'segmented control',
    () => _segmented(onChanged: (_) {}),
    file: 'segmented_control',
  );

  testGoldens(
    'segmented control, fixed selected, disabled',
    () => _segmented(value: 'fixed'),
    file: 'segmented_control_disabled',
    variants: ValueVariant({GoldenVariant.light, GoldenVariant.light2x}),
  );

  testGoldens(
    'chips',
    () => SizedBox(
      width: 288,
      child: Wrap(
        spacing: SerenitySpacing.s,
        runSpacing: SerenitySpacing.s,
        children: [
          SerenityChip(label: 'Metres', onTap: () {}),
          SerenityChip(label: 'km to mi', selected: true, onTap: () {}),
          SerenityChip(
            label: '°C to °F',
            onTap: () {},
            onRemove: () {},
            removeLabel: 'Remove',
          ),
          SerenityChip(
            label: 'Litres',
            onTap: () {},
            actions: [SerenityChipAction(label: 'Pin', onSelected: () {})],
            actionsLabel: 'More',
            closeMenuLabel: 'Close menu',
          ),
          const SerenityChip(label: 'Off', onTap: null),
        ],
      ),
    ),
    file: 'chip',
  );

  testGoldens(
    'chip menu open',
    () => Align(
      alignment: const Alignment(-0.8, -0.6),
      child: SerenityChip(
        label: 'Litres',
        onTap: () {},
        actions: [
          SerenityChipAction(label: 'Add to favourites', onSelected: () {}),
          SerenityChipAction(label: 'Remove from recents', onSelected: () {}),
        ],
        actionsLabel: 'More',
        closeMenuLabel: 'Close menu',
      ),
    ),
    file: 'chip_menu',
    variants: goldenVariants(),
    screen: true,
    act: (tester) async {
      await tester.tap(find.bySemanticsLabel('More'));
      await tester.pump();
    },
  );
}
