import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

/// [text] in body style in a box [width] wide.
Widget _boxed(
  String text, {
  double width = 288,
  int? maxLines,
  bool softWrap = true,
}) => SizedBox(
  width: width,
  child: Builder(
    builder: (context) => Text(
      text,
      maxLines: maxLines,
      softWrap: softWrap,
      style: SerenityTheme.of(context).typography.body,
    ),
  ),
);

Matcher _failsWith(String message) => throwsA(
  isA<TestFailure>().having((e) => e.message, 'message', contains(message)),
);

void main() {
  setUpAll(loadSerenityFonts);

  testWidgets('words that wrap between them pass', (tester) async {
    await expectWordSafe(
      tester,
      _boxed('Breathe in for four, hold, breathe out, hold (empty).'),
    );
  });

  testWidgets('a word broken across lines fails, naming the break', (
    tester,
  ) async {
    await pumpSerenity(tester, _boxed('Configurações', width: 60));
    expect(() => expectNoBrokenWords(tester), _failsWith('inside a word'));
  });

  testWidgets('a break after a hyphen or a space passes', (tester) async {
    await pumpSerenity(tester, _boxed('pre-set 4-7-8 box', width: 60));
    expectNoBrokenWords(tester);
  });

  testWidgets('text past its last line fails', (tester) async {
    await pumpSerenity(
      tester,
      _boxed('one two three four five six', width: 60, maxLines: 1),
    );
    expect(() => expectNoBrokenWords(tester), _failsWith('cut'));
  });

  testWidgets('text wider than its box fails', (tester) async {
    await pumpSerenity(
      tester,
      _boxed('one two three four', width: 60, softWrap: false),
    );
    expect(() => expectNoBrokenWords(tester), _failsWith('overflows'));
  });

  testWidgets('an overflowing row fails', (tester) async {
    await pumpSerenity(
      tester,
      const SizedBox(
        width: 100,
        child: Row(children: [SizedBox(width: 200, height: 10)]),
      ),
    );
    expect(() => expectNoBrokenWords(tester), _failsWith('reported an error'));
  });

  testWidgets('within checks only that subtree', (tester) async {
    await pumpSerenity(
      tester,
      Column(
        children: [
          _boxed('Configurações', width: 60),
          KeyedSubtree(key: const Key('ok'), child: _boxed('Fine')),
        ],
      ),
    );
    expectNoBrokenWords(tester, within: find.byKey(const Key('ok')));
    expect(() => expectNoBrokenWords(tester), _failsWith('inside a word'));
  });

  testWidgets('expectWordSafe pumps at the scale and width, then acts', (
    tester,
  ) async {
    var acted = false;
    await expectWordSafe(
      tester,
      Builder(
        builder: (context) {
          final media = MediaQuery.of(context);
          expect(media.textScaler.scale(10), 30);
          expect(media.size.width, 360);
          expect(Localizations.localeOf(context), const Locale('pt'));
          return const SizedBox();
        },
      ),
      textScale: 3,
      width: 360,
      locale: const Locale('pt'),
      screen: true,
      act: (tester) async => acted = true,
    );
    expect(acted, isTrue);
  });
}
