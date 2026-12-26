import 'package:flutter/widgets.dart';

/// Type scale. Colors are applied by the theme, sizes scale with the
/// user's text size setting through [MediaQuery.textScalerOf]. The system
/// font everywhere; serenityapps bundle no font.
@immutable
class SerenityTypography {
  const SerenityTypography({
    required this.display,
    required this.title,
    required this.body,
    required this.label,
    required this.caption,
    this.numeric = SerenityNumericStyles.standard,
  });

  final TextStyle display;
  final TextStyle title;
  final TextStyle body;
  final TextStyle label;
  final TextStyle caption;

  /// Big readouts, with tabular figures so changing digits don't jitter.
  final SerenityNumericStyles numeric;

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
    numeric: SerenityNumericStyles(
      small: numeric.small.copyWith(fontFamily: family),
      medium: numeric.medium.copyWith(fontFamily: family),
      large: numeric.large.copyWith(fontFamily: family),
    ),
  );

  @override
  bool operator ==(Object other) =>
      other is SerenityTypography &&
      other.display == display &&
      other.title == title &&
      other.body == body &&
      other.label == label &&
      other.caption == caption &&
      other.numeric == numeric;

  @override
  int get hashCode =>
      Object.hash(display, title, body, label, caption, numeric);
}

/// Display sizes for numbers (48, 72, 96) with tabular figures.
@immutable
class SerenityNumericStyles {
  const SerenityNumericStyles({
    required this.small,
    required this.medium,
    required this.large,
  });

  final TextStyle small;
  final TextStyle medium;
  final TextStyle large;

  static const _tabular = [FontFeature.tabularFigures()];

  static const standard = SerenityNumericStyles(
    small: TextStyle(
      fontSize: 48,
      height: 1.1,
      fontWeight: FontWeight.w600,
      fontFeatures: _tabular,
    ),
    medium: TextStyle(
      fontSize: 72,
      height: 1.05,
      fontWeight: FontWeight.w600,
      fontFeatures: _tabular,
    ),
    large: TextStyle(
      fontSize: 96,
      height: 1,
      fontWeight: FontWeight.w600,
      fontFeatures: _tabular,
    ),
  );

  @override
  bool operator ==(Object other) =>
      other is SerenityNumericStyles &&
      other.small == small &&
      other.medium == medium &&
      other.large == large;

  @override
  int get hashCode => Object.hash(small, medium, large);
}

/// Test hook: when set, [SerenityThemeData.resolve] draws every style in
/// this font family instead of the system font. `serenity_test` sets it to a
/// bundled font so goldens show real text on every machine. Apps never set
/// it: serenityapps ship no font of their own.
String? debugSerenityFontFamily;
