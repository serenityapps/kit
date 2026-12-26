import 'package:flutter/widgets.dart';

/// Type scale. Colors are applied by the theme, sizes scale with the
/// user's text size setting through [MediaQuery.textScalerOf].
class SerenityTypography {
  const SerenityTypography({
    required this.display,
    required this.title,
    required this.body,
    required this.label,
    required this.caption,
  });

  final TextStyle display;
  final TextStyle title;
  final TextStyle body;
  final TextStyle label;
  final TextStyle caption;

  static const standard = SerenityTypography(
    display: TextStyle(fontSize: 34, height: 1.2, fontWeight: FontWeight.w600),
    title: TextStyle(fontSize: 20, height: 1.3, fontWeight: FontWeight.w600),
    body: TextStyle(fontSize: 16, height: 1.5),
    label: TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w600),
    caption: TextStyle(fontSize: 13, height: 1.4),
  );

  /// The same scale drawn in [family] instead of the system font.
  SerenityTypography withFontFamily(String family) => SerenityTypography(
    display: display.copyWith(fontFamily: family),
    title: title.copyWith(fontFamily: family),
    body: body.copyWith(fontFamily: family),
    label: label.copyWith(fontFamily: family),
    caption: caption.copyWith(fontFamily: family),
  );
}

/// Test hook: when set, [SerenityThemeData.resolve] draws every style in
/// this font family instead of the system font. `serenity_test` sets it to a
/// bundled font so goldens show real text on every machine. Apps never set
/// it: serenityapps ship no font of their own.
String? debugSerenityFontFamily;
