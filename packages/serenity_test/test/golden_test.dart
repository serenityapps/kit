import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

class _Sample extends StatelessWidget {
  const _Sample();

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Sample: 12.5 km', style: theme.typography.title),
        Text('Body text, bold below', style: theme.typography.body),
        Text('Label', style: theme.typography.label),
      ],
    );
  }
}

void main() {
  test('variants', () {
    expect(goldenVariants().values.map((v) => v.name), [
      'light',
      'dark',
      'light-2x',
      'hc-dark',
    ]);
    expect(goldenVariants(rtl: true).values.last, GoldenVariant.rtl);
    expect(tabletVariant().values.single.size, GoldenVariant.tabletSize);
    expect(GoldenVariant.highContrastDark.toString(), 'hc-dark');
    expect(testAssetKey('a.ttf'), 'packages/serenity_test/a.ttf');
  });

  testGoldens('sample component', () => const _Sample(), file: 'sample');

  testGoldens(
    'sample screen on a tablet',
    () => const SerenityScaffold(title: 'Screen', body: _Sample()),
    file: 'sample_screen',
    variants: tabletVariant(),
    screen: true,
    act: (tester) async => tester.pump(),
  );

  testWidgets('pumpSerenity applies the variant and resets it', (tester) async {
    await pumpSerenity(
      tester,
      const _Sample(),
      variant: GoldenVariant.highContrastDark,
    );
    final context = tester.element(find.byType(_Sample));
    final media = MediaQuery.of(context);
    expect(media.platformBrightness, Brightness.dark);
    expect(media.highContrast, isTrue);
    expect(
      SerenityTheme.of(context).colors,
      same(SerenityColors.highContrastDark),
    );
    expect(
      SerenityTheme.of(context).typography.body.fontFamily,
      serenityTestFontFamily,
    );
    await expectGolden('sample', GoldenVariant.highContrastDark);
  });
}
