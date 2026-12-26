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

Widget _card({List<String>? log, bool rate = true}) => SizedBox(
  width: 288,
  child: SupportCard(
    title: 'Support this app',
    message: 'It stays free, with no ads and no account. Thanks for using it.',
    supportLabel: 'Support · R\$ 9,90 once',
    onSupport: () => log?.add('support'),
    rateLabel: rate ? 'Rate on Google Play' : null,
    onRate: rate ? () => log?.add('rate') : null,
    dismissLabel: 'No thanks',
    onDismiss: () => log?.add('dismiss'),
    announcement: 'Support this app, card',
  ),
);

void main() {
  group('SupportCard', () {
    testWidgets('equal buttons, announced once, never focused', (tester) async {
      final said = _announcements(tester);
      final log = <String>[];
      await pumpSerenity(tester, _card(log: log));
      expect(said, ['Support this app, card']);
      final sizes = [
        for (final label in [
          'Support · R\$ 9,90 once',
          'Rate on Google Play',
          'No thanks',
        ])
          tester.getSize(find.widgetWithText(SerenityButton, label)),
      ];
      expect(sizes.toSet(), hasLength(1), reason: 'same size');
      final variants = tester
          .widgetList<SerenityButton>(find.byType(SerenityButton))
          .map((b) => b.variant)
          .toSet();
      expect(variants, {SerenityButtonVariant.secondary});
      // Nothing in the card holds focus: it stays where it was.
      expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());
      await tester.tap(find.text('Support · R\$ 9,90 once'));
      await tester.tap(find.text('Rate on Google Play'));
      await tester.tap(find.text('No thanks'));
      expect(log, ['support', 'rate', 'dismiss']);
      // Rebuilding doesn't announce again.
      await pumpSerenity(tester, _card(log: log), variant: GoldenVariant.dark);
      expect(said, hasLength(1));
      await expectAccessible(tester);
    });

    testWidgets('no Rate button without onRate (iOS)', (tester) async {
      _announcements(tester);
      await pumpSerenity(tester, _card(rate: false));
      expect(find.byType(SerenityButton), findsNWidgets(2));
      expect(find.text('Rate on Google Play'), findsNothing);
    });
  });

  group('EmptyState and ErrorState', () {
    testWidgets('empty: sentence and a way forward', (tester) async {
      var cleared = 0;
      await pumpSerenity(
        tester,
        EmptyState(
          message: 'No unit matches "fathom".',
          actionLabel: 'Clear search',
          onAction: () => cleared++,
        ),
      );
      await tester.tap(find.text('Clear search'));
      expect(cleared, 1);
      expect(
        tester.getSemantics(find.bySemanticsLabel('No unit matches "fathom".')),
        matchesSemantics(label: 'No unit matches "fathom".'),
      );
      await expectAccessible(tester);
    });

    testWidgets('error: cause and next step, a live region', (tester) async {
      await pumpSerenity(
        tester,
        const ErrorState(
          cause: 'The file could not be read.',
          nextStep: 'Pick another file or try again.',
        ),
      );
      expect(
        tester.getSemantics(
          find.bySemanticsLabel(
            'The file could not be read. Pick another file or try again.',
          ),
        ),
        matchesSemantics(
          label: 'The file could not be read. Pick another file or try again.',
          isLiveRegion: true,
        ),
      );
      expect(find.byType(SerenityButton), findsNothing);
      await expectAccessible(tester);
    });

    test('non-const construction', () {
      // ignore: prefer_const_constructors
      expect(EmptyState(message: 'm').message, 'm');
      // ignore: prefer_const_constructors
      expect(ErrorState(cause: 'c', nextStep: 'n').nextStep, 'n');
    });
  });

  testGoldens(
    'support card',
    _card,
    file: 'support_card',
    act: (tester) async => _announcements(tester),
  );

  testGoldens(
    'support card without Rate',
    () => _card(rate: false),
    file: 'support_card_ios',
    variants: ValueVariant({GoldenVariant.light}),
  );

  testGoldens(
    'empty and error states',
    () => SizedBox(
      width: 288,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EmptyState(
            message: 'No unit matches "fathom".',
            actionLabel: 'Clear search',
            onAction: () {},
          ),
          ErrorState(
            cause: 'The file could not be read.',
            nextStep: 'Pick another file or try again.',
            actionLabel: 'Try again',
            onAction: () {},
          ),
        ],
      ),
    ),
    file: 'states',
    screen: false,
  );
}
