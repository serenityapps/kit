import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/src/l10n/core_localizations.dart'
    show lookupCoreLocalizations;
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

CoreLocalizations _l(String locale) => lookupCoreLocalizations(Locale(locale));

void main() {
  test('volume labels in every locale', () {
    String all(CoreLocalizations l) {
      final v = l.volumeLabels(l.volume);
      return [
        v.decrease,
        v.increase,
        v.percent(60),
        v.spokenPercent(60),
        v.spokenPercent(0),
        l.volumeTest,
      ].join('|');
    }

    expect(
      all(_l('en')),
      'Decrease Volume|Increase Volume|60%|60 percent|0 percent|Test',
    );
    expect(
      all(_l('pt')),
      'Diminuir Volume|Aumentar Volume|60%|60 por cento|0 por cento|Testar',
    );
    expect(
      all(_l('es')),
      'Disminuir Volumen|Aumentar Volumen|60 %|60 por ciento|0 por ciento|'
      'Probar',
    );
  });

  testWidgets('the volume slider reads core texts in es', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpSerenity(
      tester,
      Builder(
        builder: (context) {
          final l = CoreLocalizations.of(context);
          return SizedBox(
            width: 288,
            child: VolumeSlider(
              label: 'Sonidos',
              value: 0.6,
              labels: l.volumeLabels('Sonidos'),
              onChanged: (_) {},
              trailing: SerenityButton(label: l.volumeTest, onPressed: () {}),
            ),
          );
        },
      ),
      locale: const Locale('es'),
      localizationsDelegates: CoreLocalizations.localizationsDelegates,
    );
    final node = tester.getSemantics(find.bySemanticsLabel('Sonidos'));
    expect(node.value, '60 por ciento');
    expect(node.increasedValue, '70 por ciento');
    expect(find.text('60 %'), findsOneWidget);
    expect(find.bySemanticsLabel('Aumentar Sonidos'), findsOneWidget);
    expect(find.bySemanticsLabel('Probar'), findsOneWidget);
    await expectAccessible(tester);
    handle.dispose();
  });
}
