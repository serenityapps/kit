import 'dart:ui' show Color;

/// Semantic color roles shared by every serenityapps app.
///
/// Apps never use raw colors: they read roles from [SerenityTheme]. Every
/// role is contrast-tested in all four schemes; values compare by value.
class SerenityColors {
  const SerenityColors({
    required this.background,
    required this.surface,
    required this.surfaceVariant,
    required this.onBackground,
    required this.onSurface,
    required this.onSurfaceMuted,
    required this.primary,
    required this.onPrimary,
    required this.outline,
    required this.focus,
    required this.danger,
    required this.success,
    required this.warning,
    required this.scrim,
    required this.gaugeTrack,
    required this.gaugeNeedle,
    required this.chartSeries1,
    required this.chartSeries2,
    required this.chartSeries3,
    required this.chartSeries4,
  });

  final Color background;
  final Color surface;
  final Color surfaceVariant;
  final Color onBackground;
  final Color onSurface;
  final Color onSurfaceMuted;
  final Color primary;
  final Color onPrimary;
  final Color outline;
  final Color focus;
  final Color danger;

  /// Text and icons that report success, on surface.
  final Color success;

  /// Text and icons that warn, on surface.
  final Color warning;

  /// Translucent layer behind sheets and dialogs.
  final Color scrim;

  /// Unfilled part of a gauge or progress track (decoration; the value is never shown by the track alone).
  final Color gaugeTrack;

  /// Needle or fill of a gauge; meets 3:1 against surface and gaugeTrack (4.5:1 in high contrast).
  final Color gaugeNeedle;

  /// Chart series colours; always paired with a text label, never the only signal (D30).
  final Color chartSeries1;
  final Color chartSeries2;
  final Color chartSeries3;
  final Color chartSeries4;

  List<Color> get _all => [
    background,
    surface,
    surfaceVariant,
    onBackground,
    onSurface,
    onSurfaceMuted,
    primary,
    onPrimary,
    outline,
    focus,
    danger,
    success,
    warning,
    scrim,
    gaugeTrack,
    gaugeNeedle,
    chartSeries1,
    chartSeries2,
    chartSeries3,
    chartSeries4,
  ];

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! SerenityColors) return false;
    final a = _all;
    final b = other._all;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_all);

  static const light = SerenityColors(
    background: Color(0xFFF7F8FA),
    surface: Color(0xFFFFFFFF),
    surfaceVariant: Color(0xFFEEF1F4),
    onBackground: Color(0xFF1B1F23),
    onSurface: Color(0xFF1B1F23),
    onSurfaceMuted: Color(0xFF55606B),
    primary: Color(0xFF2F5D7C),
    onPrimary: Color(0xFFFFFFFF),
    outline: Color(0xFF8A96A3),
    focus: Color(0xFF1D4ED8),
    danger: Color(0xFFB3261E),
    success: Color(0xFF1E6B3A),
    warning: Color(0xFF8A5100),
    scrim: Color(0x66000000),
    gaugeTrack: Color(0xFFC5CDD5),
    gaugeNeedle: Color(0xFF2F5D7C),
    chartSeries1: Color(0xFF2F5D7C),
    chartSeries2: Color(0xFFA14F00),
    chartSeries3: Color(0xFF1E7559),
    chartSeries4: Color(0xFF7B4FA0),
  );

  static const dark = SerenityColors(
    background: Color(0xFF121417),
    surface: Color(0xFF1C1F24),
    surfaceVariant: Color(0xFF262A30),
    onBackground: Color(0xFFE8EAED),
    onSurface: Color(0xFFE8EAED),
    onSurfaceMuted: Color(0xFFA9B1BA),
    primary: Color(0xFF8EC1E3),
    onPrimary: Color(0xFF0B1A24),
    outline: Color(0xFF6B7682),
    focus: Color(0xFF93C5FD),
    danger: Color(0xFFF2B8B5),
    success: Color(0xFF7DD3A0),
    warning: Color(0xFFF2C46D),
    scrim: Color(0x99000000),
    gaugeTrack: Color(0xFF454C55),
    gaugeNeedle: Color(0xFF8EC1E3),
    chartSeries1: Color(0xFF8EC1E3),
    chartSeries2: Color(0xFFF5A35C),
    chartSeries3: Color(0xFF6FD1B0),
    chartSeries4: Color(0xFFC7A4E8),
  );

  static const highContrastLight = SerenityColors(
    background: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceVariant: Color(0xFFF0F0F0),
    onBackground: Color(0xFF000000),
    onSurface: Color(0xFF000000),
    onSurfaceMuted: Color(0xFF2B2B2B),
    primary: Color(0xFF0B3A57),
    onPrimary: Color(0xFFFFFFFF),
    outline: Color(0xFF000000),
    focus: Color(0xFF0033CC),
    danger: Color(0xFF7A0000),
    success: Color(0xFF0B4A24),
    warning: Color(0xFF5C3600),
    scrim: Color(0x99000000),
    gaugeTrack: Color(0xFFB0B0B0),
    gaugeNeedle: Color(0xFF000000),
    chartSeries1: Color(0xFF0B3A57),
    chartSeries2: Color(0xFF6E3400),
    chartSeries3: Color(0xFF0B5A40),
    chartSeries4: Color(0xFF4B2A70),
  );

  static const highContrastDark = SerenityColors(
    background: Color(0xFF000000),
    surface: Color(0xFF000000),
    surfaceVariant: Color(0xFF141414),
    onBackground: Color(0xFFFFFFFF),
    onSurface: Color(0xFFFFFFFF),
    onSurfaceMuted: Color(0xFFE0E0E0),
    primary: Color(0xFFBFE3FF),
    onPrimary: Color(0xFF000000),
    outline: Color(0xFFFFFFFF),
    focus: Color(0xFFFFD60A),
    danger: Color(0xFFFFB4AB),
    success: Color(0xFF9CF5C0),
    warning: Color(0xFFFFD27A),
    scrim: Color(0xCC000000),
    gaugeTrack: Color(0xFF6A6A6A),
    gaugeNeedle: Color(0xFFFFFFFF),
    chartSeries1: Color(0xFFBFE3FF),
    chartSeries2: Color(0xFFFFC08A),
    chartSeries3: Color(0xFF9CF0D0),
    chartSeries4: Color(0xFFE0C8FF),
  );
}

/// Calm fixed colors for a `SerenityColorPicker`'s presets (breathe's colour
/// guide fills the screen with one). Unlike [SerenityColors] they are the
/// same in every scheme: the user picks the colour itself. Mid-tones, so a
/// guide can brighten and darken them. Each is shown with a name (core's
/// `ColorPickerStrings.calmColors`), never as a colour alone (D30).
abstract final class SerenityPresetColors {
  static const ocean = Color(0xFF2F6F9F);
  static const lagoon = Color(0xFF2A8C82);
  static const sage = Color(0xFF7A9E7E);
  static const sand = Color(0xFFD9B26F);
  static const sunset = Color(0xFFE08A6A);
  static const rose = Color(0xFFC97B94);
  static const lavender = Color(0xFF9A86C2);
  static const slate = Color(0xFF5E6B78);

  /// Every preset, in the order a picker shows them.
  static const all = [ocean, lagoon, sage, sand, sunset, rose, lavender, slate];

  static const _black = Color(0xFF000000);
  static const _white = Color(0xFFFFFFFF);

  /// Black or white, whichever contrasts more with [color] (at least 4.5:1
  /// for any opaque colour): a check mark drawn on a swatch.
  static Color contentOn(Color color) =>
      color.computeLuminance() > 0.179 ? _black : _white;
}
