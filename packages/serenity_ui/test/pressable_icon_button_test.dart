import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

Future<void> _tabTo(WidgetTester tester) async {
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  addTearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
}

bool _ringShown(WidgetTester tester) =>
    tester.widget<FocusRing>(find.byType(FocusRing).first).focused;

void main() {
  group('PressableFeedback', () {
    testWidgets('one labelled node; tap, long press, keyboard', (tester) async {
      final log = <String>[];
      final pressed = <bool>[];
      await pumpSerenity(
        tester,
        PressableFeedback(
          onTap: () => log.add('tap'),
          onLongPress: () => log.add('long'),
          onLongPressHint: 'show options',
          onTapHint: 'copy',
          semanticLabel: 'Result',
          selected: true,
          onPressedChanged: pressed.add,
          builder: (context, state) =>
              Text('R ${state.enabled} ${state.pressed} ${state.focused}'),
        ),
      );
      expect(find.text('R true false false'), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(PressableFeedback)),
        matchesSemantics(
          label: 'Result',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasSelectedState: true,
          isSelected: true,
          isFocusable: true,
          hasTapAction: true,
          hasLongPressAction: true,
          onTapHint: 'copy',
          onLongPressHint: 'show options',
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(PressableFeedback)),
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('R true true false'), findsOneWidget);
      await gesture.up();
      await tester.pump();
      expect(log, ['tap']);
      expect(pressed, [true, false]);

      await tester.longPress(find.byType(PressableFeedback));
      expect(log, ['tap', 'long']);

      await _tabTo(tester);
      expect(_ringShown(tester), isTrue);
      expect(find.text('R true false true'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(log, ['tap', 'long', 'tap', 'tap']);
      await expectAccessible(tester);
    });

    testWidgets('disabled: no actions, announced as disabled', (tester) async {
      var longs = 0;
      await pumpSerenity(
        tester,
        PressableFeedback(
          onTap: null,
          onLongPress: () => longs++,
          semanticLabel: 'Off',
          builder: (context, state) => Text('enabled ${state.enabled}'),
        ),
      );
      expect(find.text('enabled false'), findsOneWidget);
      await tester.longPress(find.byType(PressableFeedback));
      expect(longs, 0);
      expect(
        tester.getSemantics(find.byType(PressableFeedback)),
        matchesSemantics(label: 'Off', isButton: true, hasEnabledState: true),
      );
    });
  });

  group('SerenityIconButton', () {
    testWidgets('label, tap, accessible, toggled state', (tester) async {
      var taps = 0;
      await pumpSerenity(
        tester,
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SerenityIconButton(
              icon: SerenityIcons.settings,
              label: 'Settings',
              onPressed: () => taps++,
            ),
            SerenityIconButton(
              icon: SerenityIcons.star,
              label: 'Favourite',
              selected: true,
              onPressed: () {},
            ),
          ],
        ),
      );
      await tester.tap(find.bySemanticsLabel('Settings'));
      expect(taps, 1);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Favourite')),
        matchesSemantics(
          label: 'Favourite',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasToggledState: true,
          isToggled: true,
          isFocusable: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSize(find.byType(SerenityIconButton).first),
        const Size(48, 48),
      );
      await expectAccessible(tester);
    });

    testWidgets('long press and hover show the label as a tooltip', (
      tester,
    ) async {
      await pumpSerenity(
        tester,
        SerenityIconButton(
          icon: SerenityIcons.arrowUpDown,
          label: 'Swap units',
          onPressed: () {},
        ),
      );
      final bubble = find.text('Swap units');
      expect(bubble, findsNothing);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(SerenityIconButton)),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(bubble, findsOneWidget);
      await gesture.up();
      await tester.pump();
      expect(bubble, findsNothing);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byType(SerenityIconButton)));
      await tester.pump();
      expect(bubble, findsOneWidget);
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(bubble, findsNothing);

      final cancelled = await tester.startGesture(
        tester.getCenter(find.byType(SerenityIconButton)),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(bubble, findsOneWidget);
      await cancelled.cancel();
      await tester.pump();
      expect(bubble, findsNothing);
    });

    testWidgets('at the top edge the tooltip goes below', (tester) async {
      await pumpSerenity(
        tester,
        Align(
          alignment: Alignment.topRight,
          child: SerenityIconButton(
            icon: SerenityIcons.settings,
            label: 'Settings',
            onPressed: () {},
          ),
        ),
        screen: true,
      );
      final button = find.byType(SerenityIconButton);
      final gesture = await tester.startGesture(tester.getCenter(button));
      await tester.pump(const Duration(seconds: 1));
      final bubble = tester.getRect(find.text('Settings'));
      expect(bubble.top, greaterThan(tester.getRect(button).bottom));
      expect(bubble.right, lessThanOrEqualTo(320));
      // Moving the button moves the tooltip with it.
      await pumpSerenity(
        tester,
        Align(
          alignment: Alignment.centerRight,
          child: SerenityIconButton(
            icon: SerenityIcons.settings,
            label: 'Settings',
            onPressed: () {},
          ),
        ),
        screen: true,
      );
      await tester.pump();
      expect(
        tester.getRect(find.text('Settings')).bottom,
        lessThan(tester.getRect(button).top),
      );
      await gesture.up();
    });

    testWidgets('disabled shows no tooltip', (tester) async {
      await pumpSerenity(
        tester,
        const SerenityIconButton(
          icon: SerenityIcons.copy,
          label: 'Copy',
          onPressed: null,
        ),
      );
      await tester.longPress(find.byType(SerenityIconButton));
      expect(find.text('Copy'), findsNothing);
    });
  });

  testGoldens(
    'icon buttons: plain, toggled, disabled',
    () => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SerenityIconButton(
          icon: SerenityIcons.settings,
          label: 'Settings',
          onPressed: () {},
        ),
        SerenityIconButton(
          icon: SerenityIcons.star,
          label: 'Favourite',
          selected: true,
          onPressed: () {},
        ),
        const SerenityIconButton(
          icon: SerenityIcons.copy,
          label: 'Copy',
          onPressed: null,
        ),
      ],
    ),
    file: 'icon_button',
  );

  testGoldens(
    'focus ring on a button',
    () => SerenityButton(label: 'Convert', onPressed: () {}),
    file: 'focus_ring',
    variants: goldenVariants(),
    act: _tabTo,
  );

  testGoldens(
    'icon button tooltip',
    () => Center(
      child: SerenityIconButton(
        icon: SerenityIcons.arrowUpDown,
        label: 'Swap units',
        onPressed: () {},
      ),
    ),
    file: 'icon_button_tooltip',
    variants: goldenVariants(),
    screen: true,
    act: (tester) async {
      await tester.startGesture(
        tester.getCenter(find.byType(SerenityIconButton)),
      );
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
