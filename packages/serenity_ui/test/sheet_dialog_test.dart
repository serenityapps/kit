import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

const _categories = ['Length', 'Mass', 'Temperature', 'Volume'];

Future<String?> _openSheet(BuildContext context) => SerenitySheet.show<String>(
  context,
  title: 'Category',
  closeLabel: 'Close',
  builder: (context) => Column(
    children: [
      for (final c in _categories)
        SerenityListTile(title: c, onTap: () => Navigator.of(context).pop(c)),
    ],
  ),
);

Future<bool?> _openDialog(BuildContext context, {String? message}) =>
    SerenityDialog.show<bool>(
      context,
      title: 'Delete 3 items?',
      message: message,
      closeLabel: 'Close',
      actions: const [
        SerenityDialogAction(label: 'Keep', value: false),
        SerenityDialogAction(
          label: 'Delete 3 items',
          value: true,
          primary: true,
        ),
      ],
    );

/// A screen whose button opens [open] and records what it completes with.
Widget _launcher<T>(
  Future<T?> Function(BuildContext) open,
  List<Object?> results,
) => Builder(
  builder: (context) => Center(
    child: SerenityButton(
      label: 'Open',
      onPressed: () async => results.add(await open(context)),
    ),
  ),
);

void main() {
  group('SerenitySheet', () {
    testWidgets('returns the pick; titled route; accessible', (tester) async {
      final results = <Object?>[];
      await pumpSerenity(tester, _launcher(_openSheet, results), screen: true);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Category'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Category')),
        matchesSemantics(label: 'Category', isHeader: true),
      );
      await expectAccessible(tester);
      await tester.tap(find.text('Mass'));
      await tester.pumpAndSettle();
      expect(results, ['Mass']);
      expect(find.text('Category'), findsNothing);
    });

    testWidgets('×, scrim, back and Escape close it with null', (tester) async {
      final results = <Object?>[];
      await pumpSerenity(tester, _launcher(_openSheet, results), screen: true);
      Future<void> open() async {
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
      }

      await open();
      await tester.tap(find.bySemanticsLabel('Close').last);
      await tester.pumpAndSettle();
      await open();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await open();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await open();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(results, [null, null, null, null]);
    });

    testWidgets('no slide when the user reduces motion', (tester) async {
      setAccessibility(tester, reduceMotion: true);
      await pumpSerenity(tester, _launcher(_openSheet, []), screen: true);
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.byType(SlideTransition), findsNothing);
      expect(find.text('Length'), findsOneWidget);
    });
  });

  test('route and action basics', () {
    final route = SerenityModalRoute<void>(
      builder: (_) => const SizedBox(),
      barrierLabel: 'Close',
      slideUp: false,
    );
    // The scrim colour comes from the theme in buildModalBarrier.
    expect(route.barrierColor, isNull);
    expect(route.barrierDismissible, isTrue);
    // ignore: prefer_const_constructors
    final action = SerenityDialogAction(label: 'Keep', value: 1);
    expect((action.label, action.value, action.primary), ('Keep', 1, false));
  });

  group('SerenityDialog', () {
    testWidgets('outcome buttons return their values', (tester) async {
      final results = <Object?>[];
      await pumpSerenity(
        tester,
        _launcher(
          (c) => _openDialog(c, message: 'They go to Recently deleted.'),
          results,
        ),
        screen: true,
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('They go to Recently deleted.'), findsOneWidget);
      await expectAccessible(tester);
      await tester.tap(find.text('Delete 3 items'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Close').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(results, [true, false, null, null]);
    });

    testWidgets('fades in', (tester) async {
      await pumpSerenity(
        tester,
        _launcher((c) => _openDialog(c), []),
        screen: true,
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(FadeTransition), findsWidgets);
      await tester.pumpAndSettle();
      expect(find.text('Delete 3 items?'), findsOneWidget);
    });
  });

  testGoldens(
    'sheet',
    () => _launcher(_openSheet, []),
    file: 'sheet',
    screen: true,
    act: (tester) async {
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
    },
  );

  testGoldens(
    'dialog',
    () => _launcher(
      (c) =>
          _openDialog(c, message: 'They go to Recently deleted for 30 days.'),
      [],
    ),
    file: 'dialog',
    screen: true,
    act: (tester) async {
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
    },
  );
}
