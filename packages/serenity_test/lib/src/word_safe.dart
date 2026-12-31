import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden.dart';
import 'pump.dart';

/// Pumps [child] with [pumpSerenity] at [textScale] on a phone [width]
/// logical pixels wide (the narrowest apps are checked at, D40), in
/// [locale], runs [act] (show a toast, open a sheet), then
/// [expectNoBrokenWords].
///
/// Run it once per locale the app ships, with the app's real strings: a word
/// that fits in English can break in Portuguese.
Future<void> expectWordSafe(
  WidgetTester tester,
  Widget child, {
  double textScale = 2,
  double width = 320,
  Locale locale = const Locale('en'),
  Iterable<LocalizationsDelegate<dynamic>>? localizationsDelegates,
  bool screen = false,
  Future<void> Function(WidgetTester tester)? act,
}) async {
  await pumpSerenity(
    tester,
    child,
    variant: GoldenVariant(
      'word-safe',
      textScale: textScale,
      size: Size(width, GoldenVariant.phone.height),
    ),
    locale: locale,
    localizationsDelegates: localizationsDelegates,
    screen: screen,
  );
  await tester.pump();
  await act?.call(tester);
  expectNoBrokenWords(tester);
}

/// Fails when, in what is on screen now (below [within] when given):
///
/// - a line of text breaks inside a word ("Breath / e in", "Para / do");
/// - text is cut: past its `maxLines`, ellipsized, or wider or taller than
///   its box;
/// - a layout overflowed (a `Row` or `Column` too small for its children)
///   or reported another error since the last pump.
///
/// A break between two letters or digits is inside a word; a break after a
/// space, a hyphen or other punctuation is not. Text fields are not checked.
void expectNoBrokenWords(WidgetTester tester, {Finder? within}) {
  final error = tester.takeException();
  if (error != null) fail('the layout reported an error: $error');
  final texts = within == null
      ? find.byType(RichText)
      : find.descendant(of: within, matching: find.byType(RichText));
  final problems = [
    for (final element in texts.evaluate())
      ?_problem(element.renderObject! as RenderParagraph),
  ];
  if (problems.isNotEmpty) fail(problems.join('\n'));
}

String? _problem(RenderParagraph paragraph) {
  final text = paragraph.text.toPlainText(includeSemanticsLabels: false);
  if (paragraph.didExceedMaxLines) return '"$text" is cut at its last line';
  final drawn = paragraph.textSize;
  final box = paragraph.size;
  if (drawn.width > box.width + _epsilon ||
      drawn.height > box.height + _epsilon) {
    return '"$text" (${_size(drawn)}) overflows its box (${_size(box)})';
  }
  for (var i = 1; i < text.length; i++) {
    if (!_wordChar.hasMatch(text[i - 1]) || !_wordChar.hasMatch(text[i])) {
      continue;
    }
    final before = paragraph.getOffsetForCaret(
      TextPosition(offset: i - 1),
      Rect.zero,
    );
    final after = paragraph.getOffsetForCaret(
      TextPosition(offset: i),
      Rect.zero,
    );
    if (after.dy > before.dy + _epsilon) {
      return '"$text" breaks a line inside a word: '
          '"${text.substring(0, i)} / ${text.substring(i)}"';
    }
  }
  return null;
}

String _size(Size s) =>
    '${s.width.toStringAsFixed(1)} × ${s.height.toStringAsFixed(1)}';

const _epsilon = 0.5;

/// A letter or a digit, in any script.
final _wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);
