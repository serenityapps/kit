import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/src/l10n/core_localizations.dart'
    show lookupCoreLocalizations;
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

CoreLocalizations _l(String locale) => lookupCoreLocalizations(Locale(locale));

Widget _picker(Color value) => Builder(
  builder: (context) {
    final l = CoreLocalizations.of(context);
    return SerenityColorPicker(
      label: l.color,
      value: value,
      presets: l.calmColors,
      labels: l.colorPickerLabels,
      onChanged: (_) {},
    );
  },
);

void main() {
  test('colour picker labels in every locale', () {
    String all(CoreLocalizations l) {
      final c = l.colorPickerLabels;
      return [
        l.color,
        c.custom,
        c.customName(c.family(ColorFamily.blue)),
        c.hue,
        c.saturation,
        c.brightness,
        c.degrees(200),
        c.spokenHue(200, c.family(ColorFamily.teal)),
        c.percent(60),
        c.spokenPercent(60),
      ].join('|');
    }

    expect(
      all(_l('en')),
      'Color|Custom color|Custom (blue)|Hue|Saturation|Brightness|200°|'
      '200 degrees, teal|60%|60 percent',
    );
    expect(
      all(_l('pt')),
      'Cor|Cor personalizada|Personalizada (azul)|Matiz|Saturação|Brilho|'
      '200°|200 graus, verde-azulado|60%|60 por cento',
    );
    expect(
      all(_l('es')),
      'Color|Color personalizado|Personalizado (azul)|Tono|Saturación|'
      'Brillo|200°|200 grados, verde azulado|60 %|60 por ciento',
    );
  });

  test('every family and preset has a name', () {
    final names = {
      'en': [
        'red orange yellow green teal blue purple pink gray black white',
        'Ocean|Lagoon|Sage|Sand|Sunset|Rose|Lavender|Slate',
      ],
      'pt': [
        'vermelho laranja amarelo verde verde-azulado azul roxo rosa cinza '
            'preto branco',
        'Oceano|Laguna|Sálvia|Areia|Pôr do sol|Rosa|Lavanda|Ardósia',
      ],
      'es': [
        'rojo naranja amarillo verde verde azulado azul morado rosa gris '
            'negro blanco',
        'Océano|Laguna|Salvia|Arena|Atardecer|Rosa|Lavanda|Pizarra',
      ],
    };
    for (final e in names.entries) {
      final l = _l(e.key);
      expect(
        ColorFamily.values.map(l.colorPickerLabels.family).join(' '),
        e.value[0],
        reason: e.key,
      );
      final presets = l.calmColors;
      expect(presets.map((p) => p.name).join('|'), e.value[1], reason: e.key);
      expect(presets.map((p) => p.color), SerenityPresetColors.all);
    }
  });

  testWidgets('the colour picker reads core texts in pt', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpSerenity(
      tester,
      SizedBox(width: 288, child: _picker(SerenityPresetColors.sunset)),
      locale: const Locale('pt'),
      localizationsDelegates: CoreLocalizations.localizationsDelegates,
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Cor')).value,
      'Pôr do sol',
    );
    expect(find.bySemanticsLabel('Ardósia'), findsOneWidget);
    expect(find.text('Cor personalizada'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Matiz')).value,
      endsWith('graus, laranja'),
    );
    await expectAccessible(tester);
    handle.dispose();
  });

  group('word safe', () {
    setUpAll(loadSerenityFonts);
    for (final locale in ['en', 'pt', 'es']) {
      testWidgets('the colour picker is word safe at 2x in $locale', (
        tester,
      ) async {
        for (final value in [
          SerenityPresetColors.lavender,
          const HSVColor.fromAHSV(1, 180, 0.4, 0.6).toColor(),
        ]) {
          await expectWordSafe(
            tester,
            _picker(value),
            locale: Locale(locale),
            localizationsDelegates: CoreLocalizations.localizationsDelegates,
          );
        }
      });
    }
  });
}
