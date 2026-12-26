import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meta/meta.dart';

import 'fonts.dart';
import 'pump.dart';

/// One rendering condition for a golden image (ENGINEERING §12, PLATFORM §5).
@immutable
final class GoldenVariant {
  const GoldenVariant(
    this.name, {
    this.brightness = Brightness.light,
    this.highContrast = false,
    this.textScale = 1,
    this.size = phone,
    this.textDirection = TextDirection.ltr,
  });

  /// Logical size of a phone screen: the narrowest width apps are checked
  /// at (D40).
  static const phone = Size(320, 640);

  /// Logical size of a tablet screen (≥840 dp wide, D40).
  static const tabletSize = Size(1024, 768);

  static const light = GoldenVariant('light');
  static const dark = GoldenVariant('dark', brightness: Brightness.dark);
  static const light2x = GoldenVariant('light-2x', textScale: 2);
  static const highContrastDark = GoldenVariant(
    'hc-dark',
    brightness: Brightness.dark,
    highContrast: true,
  );
  static const tablet = GoldenVariant('tablet', size: tabletSize);
  static const rtl = GoldenVariant('rtl', textDirection: TextDirection.rtl);

  /// Used in file names: `<name>.<variant>.png`.
  final String name;
  final Brightness brightness;
  final bool highContrast;
  final double textScale;
  final Size size;
  final TextDirection textDirection;

  @override
  String toString() => name;
}

/// The four required variants: light, dark, light at 2× text and
/// high-contrast dark (critic CR-10).
ValueVariant<GoldenVariant> goldenVariants({bool rtl = false}) =>
    ValueVariant<GoldenVariant>({
      GoldenVariant.light,
      GoldenVariant.dark,
      GoldenVariant.light2x,
      GoldenVariant.highContrastDark,
      if (rtl) GoldenVariant.rtl,
    });

/// The one tablet size, light.
ValueVariant<GoldenVariant> tabletVariant() =>
    ValueVariant<GoldenVariant>({GoldenVariant.tablet});

/// Defines one golden test per variant: pumps [build] with [pumpSerenity]
/// and compares it with `goldens/<file>.<variant>.png` next to the test.
/// [screen] renders [build] as the whole screen instead of a component
/// framed by padding. [act] runs after the pump (tap, scroll, open). Tagged
/// `golden`; registers [loadSerenityFonts] in `setUpAll`.
@isTest
void testGoldens(
  String description,
  Widget Function() build, {
  required String file,
  ValueVariant<GoldenVariant>? variants,
  bool screen = false,
  Future<void> Function(WidgetTester tester)? act,
}) {
  final all = variants ?? goldenVariants(rtl: true);
  setUpAll(loadSerenityFonts);
  testWidgets(
    description,
    (tester) async {
      final variant = all.currentValue!;
      await pumpSerenity(tester, build(), variant: variant, screen: screen);
      await act?.call(tester);
      await expectGolden(file, variant);
    },
    variant: all,
    tags: 'golden',
  );
}

/// Compares the golden boundary (or the whole screen for screen goldens)
/// with `goldens/<file>.<variant>.png`.
Future<void> expectGolden(String file, GoldenVariant variant) => expectLater(
  find.byKey(goldenBoundaryKey),
  matchesGoldenFile('goldens/$file.${variant.name}.png'),
);
