import 'package:serenity_ui/serenity_ui.dart';

import 'l10n/core_localizations.dart';

/// Core's localized texts for serenity_ui's `SerenityColorPicker`, in en, pt
/// and es. Apps label the picker [color] unless it has a name of its own
/// ("Guide color") and pass [calmColors] as its presets.
extension ColorPickerStrings on CoreLocalizations {
  /// The texts of a `SerenityColorPicker`: "Custom color", "Custom (blue)",
  /// "Hue", "Saturation", "Brightness", "200°", "200 degrees, blue", "60%"
  /// and "60 percent".
  ColorPickerLabels get colorPickerLabels => ColorPickerLabels(
    custom: colorCustom,
    customName: colorCustomName,
    family: (f) => colorFamily(f.name),
    hue: colorHue,
    saturation: colorSaturation,
    brightness: colorBrightness,
    degrees: colorDegrees,
    spokenHue: colorHueSpoken,
    percent: volumePercent,
    spokenPercent: volumeSpoken,
  );

  /// serenity_ui's `SerenityPresetColors` with their names: Ocean, Lagoon,
  /// Sage, Sand, Sunset, Rose, Lavender and Slate.
  List<NamedColor> get calmColors => [
    NamedColor(colorOcean, SerenityPresetColors.ocean),
    NamedColor(colorLagoon, SerenityPresetColors.lagoon),
    NamedColor(colorSage, SerenityPresetColors.sage),
    NamedColor(colorSand, SerenityPresetColors.sand),
    NamedColor(colorSunset, SerenityPresetColors.sunset),
    NamedColor(colorRose, SerenityPresetColors.rose),
    NamedColor(colorLavender, SerenityPresetColors.lavender),
    NamedColor(colorSlate, SerenityPresetColors.slate),
  ];
}
