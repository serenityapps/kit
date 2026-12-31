import 'package:flutter/widgets.dart';

/// Text that breaks lines only between words.
///
/// [Text] breaks a word that is wider than its line inside the word
/// ("Configuraç / ões" in a title at 2× text on a 320 dp phone). This draws
/// the text smaller instead, just enough for its widest word to fit, and
/// otherwise exactly as [Text] would: when every word fits, it is that
/// [Text] unchanged and wraps between words as usual.
class WordSafeText extends StatelessWidget {
  const WordSafeText(this.data, {super.key, this.style, this.textAlign});

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Text(
      data,
      style: style,
      textAlign: textAlign,
      textScaler: wordSafeScaler(context, data, style, constraints.maxWidth),
    ),
  );
}

/// The text scaler that lets every word of [text] fit in [maxWidth]: the
/// ambient one when its widest word fits, else a smaller linear one.
TextScaler wordSafeScaler(
  BuildContext context,
  String text,
  TextStyle? style,
  double maxWidth,
) {
  final scaler = MediaQuery.textScalerOf(context);
  final widest = widestWord(context, [text], style);
  if (widest <= maxWidth) return scaler;
  final size = DefaultTextStyle.of(context).style.merge(style).fontSize ?? 14;
  // Glyph advances grow with the font size; a hair under the exact ratio
  // keeps rounding from pushing the word back over the line.
  final factor = scaler.scale(size) / size * maxWidth / widest * 0.99;
  return TextScaler.linear(factor);
}

/// The width of the widest word of [texts] (split at white space), drawn in
/// [style] as a [Text] here would draw it: the ambient default style, text
/// scaler, direction and locale.
double widestWord(
  BuildContext context,
  Iterable<String> texts,
  TextStyle? style,
) {
  var widest = 0.0;
  for (final word in texts.expand((t) => t.split(_space))) {
    final width = lineWidth(context, word, style);
    if (width > widest) widest = width;
  }
  return widest;
}

/// The width of [text] on one line, drawn as [widestWord] draws a word.
double lineWidth(BuildContext context, String text, TextStyle? style) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

final _space = RegExp(r'\s+');
