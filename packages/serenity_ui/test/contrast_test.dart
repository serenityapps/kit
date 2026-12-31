import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

double _channel(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color color) =>
    0.2126 * _channel(color.r) +
    0.7152 * _channel(color.g) +
    0.0722 * _channel(color.b);

/// WCAG 2 contrast ratio between two opaque colors.
double contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  final palettes = {
    'light': (SerenityColors.light, 4.5),
    'dark': (SerenityColors.dark, 4.5),
    'highContrastLight': (SerenityColors.highContrastLight, 7.0),
    'highContrastDark': (SerenityColors.highContrastDark, 7.0),
  };

  for (final entry in palettes.entries) {
    final (c, minimum) = entry.value;
    test('${entry.key}: text roles meet ${minimum}:1', () {
      final pairs = {
        'onBackground/background': (c.onBackground, c.background),
        'onSurface/surface': (c.onSurface, c.surface),
        'onSurfaceMuted/surface': (c.onSurfaceMuted, c.surface),
        'onSurfaceMuted/background': (c.onSurfaceMuted, c.background),
        'onPrimary/primary': (c.onPrimary, c.primary),
        'primary/surface': (c.primary, c.surface),
        'danger/surface': (c.danger, c.surface),
        'success/surface': (c.success, c.surface),
        'warning/surface': (c.warning, c.surface),
        'success/background': (c.success, c.background),
        'warning/background': (c.warning, c.background),
        'danger/background': (c.danger, c.background),
      };
      for (final pair in pairs.entries) {
        final ratio = contrast(pair.value.$1, pair.value.$2);
        expect(
          ratio,
          greaterThanOrEqualTo(minimum),
          reason: '${pair.key} is ${ratio.toStringAsFixed(2)}:1',
        );
      }
    });

    test('${entry.key}: focus ring and outline meet 3:1', () {
      expect(contrast(c.focus, c.surface), greaterThanOrEqualTo(3));
      expect(contrast(c.outline, c.surface), greaterThanOrEqualTo(3));
    });

    // Graphics (WCAG 1.4.11): 3:1, and 4.5:1 in the high-contrast schemes.
    final graphics = minimum == 7.0 ? 4.5 : 3.0;
    test('${entry.key}: gauge and chart colours meet $graphics:1', () {
      final pairs = {
        'gaugeNeedle/surface': (c.gaugeNeedle, c.surface),
        'gaugeNeedle/gaugeTrack': (c.gaugeNeedle, c.gaugeTrack),
        'chartSeries1/surface': (c.chartSeries1, c.surface),
        'chartSeries2/surface': (c.chartSeries2, c.surface),
        'chartSeries3/surface': (c.chartSeries3, c.surface),
        'chartSeries4/surface': (c.chartSeries4, c.surface),
      };
      for (final pair in pairs.entries) {
        final ratio = contrast(pair.value.$1, pair.value.$2);
        expect(
          ratio,
          greaterThanOrEqualTo(graphics),
          reason: '${pair.key} is ${ratio.toStringAsFixed(2)}:1',
        );
      }
      // The track is decoration, but still visible against the surface.
      expect(contrast(c.gaugeTrack, c.surface), greaterThanOrEqualTo(1.5));
      final series = {
        c.chartSeries1,
        c.chartSeries2,
        c.chartSeries3,
        c.chartSeries4,
      };
      expect(series, hasLength(4), reason: 'four distinct series colours');
    });

    test('${entry.key}: scrim dims at least a third', () {
      expect(c.scrim.a, greaterThanOrEqualTo(0.33));
    });
  }

  test('preset colours: the check mark meets 4.5:1 on every swatch', () {
    for (final color in SerenityPresetColors.all) {
      final on = SerenityPresetColors.contentOn(color);
      final ratio = contrast(on, color);
      expect(
        ratio,
        greaterThanOrEqualTo(4.5),
        reason: '$on on $color is ${ratio.toStringAsFixed(2)}:1',
      );
    }
    expect(SerenityPresetColors.all.toSet(), hasLength(8));
    // Near the threshold either answer must still reach 4.5:1.
    for (final grey in [0x75, 0x76, 0x77, 0x78, 0x79]) {
      final color = Color.fromARGB(255, grey, grey, grey);
      expect(
        contrast(SerenityPresetColors.contentOn(color), color),
        greaterThanOrEqualTo(4.5),
      );
    }
  });
}
