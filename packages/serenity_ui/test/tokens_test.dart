import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

void main() {
  test('theme objects compare by value (G13)', () {
    final a = SerenityThemeData.resolve(
      brightness: Brightness.dark,
      highContrast: false,
    );
    final b = SerenityThemeData.resolve(
      brightness: Brightness.dark,
      highContrast: false,
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(
      a,
      isNot(
        SerenityThemeData.resolve(
          brightness: Brightness.light,
          highContrast: false,
        ),
      ),
    );
    expect(SerenityColors.light, isNot(SerenityColors.dark));
    expect(SerenityColors.light == SerenityColors.light, isTrue);
    expect(SerenityColors.light, isNot(Object()));
    const copy = SerenityColors(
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
    expect(copy, SerenityColors.light);
    expect(copy.hashCode, SerenityColors.light.hashCode);

    const t = SerenityTypography.standard;
    expect(t.withFontFamily('X'), t.withFontFamily('X'));
    expect(t.withFontFamily('X').hashCode, t.withFontFamily('X').hashCode);
    expect(t.withFontFamily('X'), isNot(t));
    expect(t.withFontFamily('X').numeric.large.fontFamily, 'X');
    expect(
      SerenityNumericStyles.standard.hashCode,
      SerenityNumericStyles.standard.hashCode,
    );
    expect(t.numeric.medium.fontFeatures, [const FontFeature.tabularFigures()]);
  });

  test('scales', () {
    expect(
      [SerenityIconSize.s, SerenityIconSize.m, SerenityIconSize.l],
      [20, 24, 32],
    );
    expect(SerenityStroke.hairline < SerenityStroke.regular, isTrue);
    expect(SerenityStroke.bold, 4);
    expect(SerenityElevation.flat, isEmpty);
    expect(SerenityElevation.sheet, isNotEmpty);
    expect(SerenityMotion.standard.transform(1), 1);
    expect([
      SerenityMotion.short,
      SerenityMotion.medium,
      SerenityMotion.long,
    ], [100, 200, 300].map((ms) => Duration(milliseconds: ms)));
  });

  testWidgets('motion is zero when the user reduces motion', (tester) async {
    late Duration normal;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          normal = SerenityMotion.of(context, SerenityMotion.medium);
          return const SizedBox();
        },
      ),
    );
    expect(normal, SerenityMotion.medium);

    setAccessibility(tester, reduceMotion: true);
    late Duration reduced;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          reduced = SerenityMotion.of(context, SerenityMotion.medium);
          return const SizedBox(width: 1);
        },
      ),
    );
    expect(reduced, Duration.zero);
  });

  test('icons: unique code points from the Lucide private-use area', () {
    final points = SerenityIcons.all.values.map((i) => i.codePoint).toSet();
    expect(points, hasLength(SerenityIcons.all.length));
    for (final icon in SerenityIcons.all.values) {
      expect(icon.codePoint, inInclusiveRange(0xE000, 0xF8FF));
      expect(icon.fontFamily, 'lucide');
      expect(icon.fontPackage, 'serenity_ui');
    }
    expect(SerenityIcons.chevronRight.matchTextDirection, isTrue);
    expect(SerenityIcons.settings.matchTextDirection, isFalse);
  });

  testGoldens('every icon', () {
    const theme = SerenityTypography.standard;
    return SizedBox(
      width: 288,
      child: Wrap(
        spacing: SerenitySpacing.s,
        runSpacing: SerenitySpacing.s,
        children: [
          for (final e in SerenityIcons.all.entries)
            SizedBox(
              width: 88,
              child: Column(
                children: [
                  Icon(e.value, size: SerenityIconSize.m),
                  Text(
                    e.key,
                    style: theme.caption,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }, file: 'icons');

  testGoldens(
    'numeric styles',
    () {
      const n = SerenityNumericStyles.standard;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('12.5', style: n.small),
          Text('1,024', style: n.medium),
          Text('88', style: n.large),
        ],
      );
    },
    file: 'numeric',
    variants: goldenVariants(),
  );
}
