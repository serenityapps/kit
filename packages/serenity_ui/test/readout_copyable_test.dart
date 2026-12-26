import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

List<String> _announcements(WidgetTester tester) {
  final said = <String>[];
  tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
    SystemChannels.accessibility,
    (message) async {
      final map = message! as Map<Object?, Object?>;
      if (map['type'] == 'announce') {
        said.add((map['data']! as Map<Object?, Object?>)['message']! as String);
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

Widget _readout(
  String text, {
  AnnounceChanges mode = AnnounceChanges.off,
  Object? band,
  FakeClock? clock,
  ReadoutSize size = ReadoutSize.medium,
  String? unit = 'mi',
}) => SizedBox(
  width: 288,
  child: BigReadout(
    text: text,
    unit: unit,
    spokenValue: 'Result, $text miles',
    announceLabel: 'Announce',
    announceChanges: mode,
    band: band,
    size: size,
    clock: clock ?? FakeClock(),
  ),
);

void main() {
  group('BigReadout', () {
    testWidgets('one node with value, unit and context', (tester) async {
      await pumpSerenity(tester, _readout('3.107'));
      expect(find.bySemanticsLabel('Result, 3.107 miles'), findsOneWidget);
      expect(find.text('Announce'), findsNothing);
      await expectAccessible(tester);
    });

    testWidgets('Announce button while a screen reader is on', (tester) async {
      final said = _announcements(tester);
      setAccessibility(tester, screenReader: true);
      await pumpSerenity(tester, _readout('3.107'));
      await tester.tap(find.text('Announce'));
      expect(said, ['Result, 3.107 miles']);
      await expectAccessible(tester);
    });

    testWidgets('always: settled values only, 2 s trailing throttle', (
      tester,
    ) async {
      final said = _announcements(tester);
      final clock = FakeClock();
      Future<void> show(String v) => pumpSerenity(
        tester,
        _readout(v, mode: AnnounceChanges.always, clock: clock),
      );
      await show('1');
      // Typing "1", "12", "123" quickly: nothing per keystroke.
      await show('12');
      clock.elapse(const Duration(milliseconds: 200));
      await show('123');
      clock.elapse(const Duration(milliseconds: 499));
      expect(said, isEmpty);
      clock.elapse(const Duration(milliseconds: 1));
      expect(said, ['Result, 123 miles']);

      // A value settling inside the 2 s window waits for it to close, and
      // only the latest is read.
      await show('1234');
      clock.elapse(const Duration(milliseconds: 500));
      await show('12345');
      clock.elapse(const Duration(milliseconds: 500));
      expect(said, ['Result, 123 miles']);
      clock.elapse(const Duration(milliseconds: 999));
      expect(said, ['Result, 123 miles']);
      // 2 s after the first announcement.
      clock.elapse(const Duration(milliseconds: 1));
      expect(said, ['Result, 123 miles', 'Result, 12345 miles']);
      // Same value again: nothing.
      await show('12345');
      clock.elapse(const Duration(seconds: 5));
      expect(said, hasLength(2));
    });

    testWidgets('band: announces band changes, throttled', (tester) async {
      final said = _announcements(tester);
      final clock = FakeClock();
      Future<void> show(String v, String band) => pumpSerenity(
        tester,
        _readout(v, mode: AnnounceChanges.band, band: band, clock: clock),
      );
      await show('40', 'quiet');
      await show('41', 'quiet');
      expect(said, isEmpty);
      await show('75', 'loud');
      expect(said, ['Result, 75 miles']);
      clock.elapse(const Duration(milliseconds: 500));
      await show('40', 'quiet');
      await show('90', 'very loud');
      expect(said, hasLength(1));
      clock.elapse(const Duration(milliseconds: 1500));
      expect(said, ['Result, 75 miles', 'Result, 90 miles']);
    });

    testWidgets('switching to off cancels a pending announcement', (
      tester,
    ) async {
      final said = _announcements(tester);
      final clock = FakeClock();
      await pumpSerenity(
        tester,
        _readout('1', mode: AnnounceChanges.always, clock: clock),
      );
      await pumpSerenity(
        tester,
        _readout('2', mode: AnnounceChanges.always, clock: clock),
      );
      await pumpSerenity(tester, _readout('3', clock: clock));
      clock.elapse(const Duration(seconds: 5));
      expect(said, isEmpty);
    });

    testWidgets('a pending trailing announcement dies with the widget', (
      tester,
    ) async {
      final said = _announcements(tester);
      final clock = FakeClock();
      Future<void> show(String band) => pumpSerenity(
        tester,
        _readout('1', mode: AnnounceChanges.band, band: band, clock: clock),
      );
      await show('a');
      await show('b');
      await show('c');
      await pumpSerenity(tester, const SizedBox());
      clock.elapse(const Duration(seconds: 5));
      expect(said, ['Result, 1 miles']);
      expect(clock.pendingTimers, 0);
    });

    testWidgets('decorate wraps the value part', (tester) async {
      await pumpSerenity(
        tester,
        BigReadout(
          text: '5',
          spokenValue: 'Five',
          announceLabel: 'Announce',
          clock: FakeClock(),
          decorate: (context, value) =>
              KeyedSubtree(key: const Key('wrapped'), child: value),
        ),
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('wrapped')),
          matching: find.text('5'),
        ),
        findsOneWidget,
      );
    });
  });

  group('CopyableValue', () {
    Widget copyable({
      VoidCallback? onCopy,
      List<MenuEntry> more = const [],
      FakeClock? clock,
    }) => SizedBox(
      width: 288,
      child: CopyableValue(
        semanticLabel: 'Result, 3.107 miles',
        copyHint: 'copy',
        copiedLabel: 'Copied',
        onCopy: onCopy,
        moreActions: more,
        moreLabel: more.isEmpty ? null : 'More copy options',
        closeMenuLabel: more.isEmpty ? null : 'Close menu',
        clock: clock ?? FakeClock(),
        child: const Text('3.107 mi'),
      ),
    );

    testWidgets('one tap copies, confirms and announces', (tester) async {
      final said = _announcements(tester);
      final clock = FakeClock();
      var copies = 0;
      await pumpSerenity(
        tester,
        copyable(onCopy: () => copies++, clock: clock),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Result, 3.107 miles')),
        matchesSemantics(
          label: 'Result, 3.107 miles',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          onTapHint: 'copy',
        ),
      );
      await tester.tap(find.text('3.107 mi'));
      await tester.pump();
      expect(copies, 1);
      expect(find.text('Copied'), findsOneWidget);
      expect(said, ['Copied']);
      await expectAccessible(tester);
      clock.elapse(const Duration(seconds: 1));
      await tester.tap(find.text('3.107 mi'));
      await tester.pump();
      clock.elapse(const Duration(milliseconds: 1999));
      await tester.pump();
      expect(find.text('Copied'), findsOneWidget);
      clock.elapse(const Duration(milliseconds: 1));
      await tester.pump();
      expect(find.text('Copied'), findsNothing);
      expect(copies, 2);
    });

    testWidgets('null onCopy disables copying', (tester) async {
      await pumpSerenity(tester, copyable());
      await tester.tap(find.text('3.107 mi'));
      await tester.pump();
      expect(find.text('Copied'), findsNothing);
    });

    testWidgets('more copy options: long press, button, actions', (
      tester,
    ) async {
      final log = <String>[];
      await pumpSerenity(
        tester,
        copyable(
          onCopy: () => log.add('copy'),
          more: [
            (label: 'Copy number only', onSelected: () => log.add('number')),
            (label: 'Copy with unit', onSelected: () => log.add('unit')),
          ],
        ),
      );
      await tester.longPress(find.text('3.107 mi'));
      await tester.pump();
      await tester.tap(find.text('Copy number only'));
      await tester.pump();
      expect(find.text('Copy with unit'), findsNothing);
      await tester.tap(find.bySemanticsLabel('More copy options'));
      await tester.pump();
      await expectAccessible(tester);
      await tester.tap(find.text('Copy with unit'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('More copy options'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Close menu'));
      await tester.pump();
      expect(find.text('Copy with unit'), findsNothing);
      tester.semantics.customAction(
        find.semantics.byLabel('Result, 3.107 miles'),
        const CustomSemanticsAction(label: 'Copy number only'),
      );
      expect(log, ['number', 'unit', 'number']);
    });

    testWidgets('disabled more button opens nothing', (tester) async {
      await pumpSerenity(
        tester,
        copyable(more: [(label: 'Copy number only', onSelected: () {})]),
      );
      await tester.tap(find.bySemanticsLabel('More copy options'));
      await tester.pump();
      expect(find.text('Copy number only'), findsNothing);
    });
  });

  testGoldens(
    'readout sizes',
    () => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _readout('12.5', size: ReadoutSize.small, unit: 'km'),
        _readout('3.107'),
        _readout('88', size: ReadoutSize.large, unit: null),
        _readout('123456789.123'),
      ],
    ),
    file: 'big_readout',
  );

  testGoldens(
    'readout with screen reader and copy confirmation',
    () => SizedBox(
      width: 288,
      child: BigReadout(
        text: '3.107',
        unit: 'mi',
        spokenValue: 'Result, 3.107 miles',
        announceLabel: 'Announce',
        clock: FakeClock(),
        decorate: (context, value) => CopyableValue(
          semanticLabel: 'Result, 3.107 miles',
          copyHint: 'copy',
          copiedLabel: 'Copied',
          onCopy: () {},
          moreActions: [(label: 'Copy number only', onSelected: () {})],
          moreLabel: 'More copy options',
          closeMenuLabel: 'Close menu',
          clock: FakeClock(),
          child: value,
        ),
      ),
    ),
    file: 'big_readout_copyable',
    variants: goldenVariants(),
    act: (tester) async {
      _announcements(tester);
      setAccessibility(tester, screenReader: true);
      await tester.pump();
      await tester.tap(find.text('3.107'));
      await tester.pump();
    },
  );
}
