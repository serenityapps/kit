import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

/// Records polite announcements sent to the platform.
List<String> _announcements(WidgetTester tester) {
  final said = <String>[];
  tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
    SystemChannels.accessibility,
    (message) async {
      final map = message! as Map<Object?, Object?>;
      if (map['type'] == 'announce') {
        final data = map['data']! as Map<Object?, Object?>;
        // Polite is the default and travels as no assertiveness at all.
        final polite = data['assertiveness'] == null;
        said.add('${data['message']}${polite ? '' : ' (assertive)'}');
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          SystemChannels.accessibility,
          null,
        ),
  );
  return said;
}

/// A screen with a button that shows a toast.
Widget _screen(void Function(BuildContext context) onPressed) => Builder(
  builder: (context) => Center(
    child: SerenityButton(label: 'Delete', onPressed: () => onPressed(context)),
  ),
);

void main() {
  group('SerenityToast', () {
    testWidgets('stays at least 6 s, then goes; announced politely', (
      tester,
    ) async {
      final said = _announcements(tester);
      final clock = FakeClock();
      late SerenityToastHandle handle;
      await pumpSerenity(
        tester,
        _screen(
          (c) => handle = SerenityToast.show(
            c,
            message: 'Deleted Read',
            announcement: 'Deleted Read. Undo available',
            actionLabel: 'Undo',
            onAction: () {},
            closeLabel: 'Close',
            clock: clock,
          ),
        ),
        screen: true,
      );
      await tester.tap(find.text('Delete'));
      await tester.pump();
      expect(find.text('Deleted Read'), findsOneWidget);
      expect(said, ['Deleted Read. Undo available']);
      await expectAccessible(tester);

      clock.elapse(const Duration(milliseconds: 5999));
      await tester.pump();
      expect(handle.isShowing, isTrue);
      clock.elapse(const Duration(milliseconds: 1));
      await tester.pump();
      expect(handle.isShowing, isFalse);
      expect(find.text('Deleted Read'), findsNothing);
      handle.dismiss();
    });

    testWidgets('a longer platform timeout wins', (tester) async {
      _announcements(tester);
      final clock = FakeClock();
      late SerenityToastHandle handle;
      await pumpSerenity(
        tester,
        _screen(
          (c) => handle = SerenityToast.show(
            c,
            message: 'Saved',
            closeLabel: 'Close',
            clock: clock,
            platformTimeout: const Duration(seconds: 10),
          ),
        ),
        screen: true,
      );
      await tester.tap(find.text('Delete'));
      await tester.pump();
      clock.elapse(const Duration(seconds: 9));
      expect(handle.isShowing, isTrue);
      clock.elapse(const Duration(seconds: 1));
      expect(handle.isShowing, isFalse);
    });

    testWidgets('stays while a screen reader is on', (tester) async {
      _announcements(tester);
      setAccessibility(tester, screenReader: true);
      final clock = FakeClock();
      var undone = 0;
      late SerenityToastHandle handle;
      await pumpSerenity(
        tester,
        _screen(
          (c) => handle = SerenityToast.show(
            c,
            message: 'Deleted Read',
            actionLabel: 'Undo',
            onAction: () => undone++,
            closeLabel: 'Close',
            clock: clock,
          ),
        ),
        screen: true,
      );
      await tester.tap(find.text('Delete'));
      await tester.pump();
      clock.elapse(const Duration(hours: 1));
      await tester.pump();
      expect(handle.isShowing, isTrue);
      expect(clock.pendingTimers, 0);
      // Undo is a node of its own, reachable by swiping.
      expect(
        tester.getSemantics(find.bySemanticsLabel('Undo')),
        matchesSemantics(
          label: 'Undo',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
        ),
      );
      await tester.tap(find.bySemanticsLabel('Undo'));
      await tester.pump();
      expect(undone, 1);
      expect(handle.isShowing, isFalse);
    });

    testWidgets('a screen reader turned on mid-way stops the timer', (
      tester,
    ) async {
      _announcements(tester);
      final clock = FakeClock();
      late SerenityToastHandle handle;
      await pumpSerenity(
        tester,
        _screen(
          (c) => handle = SerenityToast.show(
            c,
            message: 'Saved',
            closeLabel: 'Close',
            clock: clock,
          ),
        ),
        screen: true,
      );
      await tester.tap(find.text('Delete'));
      await tester.pump();
      setAccessibility(tester, screenReader: true);
      await tester.pump();
      clock.elapse(const Duration(minutes: 5));
      expect(handle.isShowing, isTrue);
      await tester.tap(find.bySemanticsLabel('Close'));
      await tester.pump();
      expect(handle.isShowing, isFalse);
    });

    testWidgets('a new toast replaces the one showing', (tester) async {
      _announcements(tester);
      final clock = FakeClock();
      final handles = <SerenityToastHandle>[];
      var n = 0;
      await pumpSerenity(
        tester,
        _screen(
          (c) => handles.add(
            SerenityToast.show(
              c,
              message: 'Toast ${++n}',
              closeLabel: 'Close',
              clock: clock,
            ),
          ),
        ),
        screen: true,
      );
      await tester.tap(find.text('Delete'));
      await tester.pump();
      await tester.tap(find.text('Delete'));
      await tester.pump();
      expect(find.text('Toast 1'), findsNothing);
      expect(find.text('Toast 2'), findsOneWidget);
      expect(handles.first.isShowing, isFalse);
      // Dismissing the replaced one later changes nothing.
      handles.first.dismiss();
      clock.elapse(const Duration(seconds: 6));
      await tester.pump();
      expect(find.text('Toast 2'), findsNothing);
    });
  });

  group('InlineTip', () {
    testWidgets('closes in one tap, accessible', (tester) async {
      var closed = 0;
      await pumpSerenity(
        tester,
        SizedBox(
          width: 288,
          child: InlineTip(
            message: 'Type "5 km" to convert from kilometres.',
            closeLabel: 'Close tip',
            onClose: () => closed++,
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('Close tip'));
      expect(closed, 1);
      expect(
        find.bySemanticsLabel('Type "5 km" to convert from kilometres.'),
        findsOneWidget,
      );
      await expectAccessible(tester);
    });
  });

  testGoldens(
    'toast with Undo',
    () => _screen(
      (c) => SerenityToast.show(
        c,
        message: 'Deleted Read',
        actionLabel: 'Undo',
        onAction: () {},
        closeLabel: 'Close',
        clock: FakeClock(),
      ),
    ),
    file: 'toast',
    screen: true,
    act: (tester) async {
      _announcements(tester);
      await tester.tap(find.text('Delete'));
      await tester.pump();
    },
  );

  testGoldens(
    'inline tip',
    () => SizedBox(
      width: 288,
      child: InlineTip(
        message: 'Type "5 km" to convert from kilometres.',
        closeLabel: 'Close tip',
        onClose: () {},
      ),
    ),
    file: 'inline_tip',
  );
}
