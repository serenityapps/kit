import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/src/l10n/core_localizations.dart'
    show lookupCoreLocalizations;
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

CoreLocalizations _l(String locale) => lookupCoreLocalizations(Locale(locale));

void main() {
  group('spokenTimeLeft', () {
    const cases = <Duration>[
      Duration.zero,
      Duration(milliseconds: 300),
      Duration(seconds: 12),
      Duration(minutes: 1),
      Duration(minutes: 1, seconds: 5),
      Duration(hours: 1),
      Duration(hours: 2, seconds: 1),
      Duration(hours: 1, minutes: 2, seconds: 5),
      Duration(hours: 3, minutes: 1),
    ];

    test('en', () {
      expect(cases.map(_l('en').spokenTimeLeft), [
        '0 seconds left',
        '1 second left',
        '12 seconds left',
        '1 minute left',
        '1 minute 5 seconds left',
        '1 hour left',
        '2 hours 1 second left',
        '1 hour 2 minutes 5 seconds left',
        '3 hours 1 minute left',
      ]);
    });

    test('pt', () {
      expect(cases.map(_l('pt').spokenTimeLeft), [
        'Tempo restante: 0 segundos',
        'Tempo restante: 1 segundo',
        'Tempo restante: 12 segundos',
        'Tempo restante: 1 minuto',
        'Tempo restante: 1 minuto e 5 segundos',
        'Tempo restante: 1 hora',
        'Tempo restante: 2 horas e 1 segundo',
        'Tempo restante: 1 hora, 2 minutos e 5 segundos',
        'Tempo restante: 3 horas e 1 minuto',
      ]);
    });

    test('es', () {
      expect(cases.map(_l('es').spokenTimeLeft), [
        'Tiempo restante: 0 segundos',
        'Tiempo restante: 1 segundo',
        'Tiempo restante: 12 segundos',
        'Tiempo restante: 1 minuto',
        'Tiempo restante: 1 minuto y 5 segundos',
        'Tiempo restante: 1 hora',
        'Tiempo restante: 2 horas y 1 segundo',
        'Tiempo restante: 1 hora, 2 minutos y 5 segundos',
        'Tiempo restante: 3 horas y 1 minuto',
      ]);
    });

    test('rounds up like the readout', () {
      expect(
        _l('en').spokenDuration(const Duration(milliseconds: 11001)),
        '12 seconds',
      );
    });
  });

  test('transport and stepper labels in every locale', () {
    String all(CoreLocalizations l) {
      final t = l.transportLabels;
      return [
        t.start,
        t.pause,
        t.resume,
        t.stop,
        t.skip,
        t.back,
        l.stepperDecrease('X'),
        l.stepperIncrease('X'),
      ].join('|');
    }

    expect(
      all(_l('en')),
      'Start|Pause|Resume|Stop|Skip to next|Back to start|Decrease X|Increase X',
    );
    expect(
      all(_l('pt')),
      'Iniciar|Pausar|Retomar|Parar|Pular para o próximo|Voltar ao início|'
      'Diminuir X|Aumentar X',
    );
    expect(
      all(_l('es')),
      'Iniciar|Pausar|Reanudar|Detener|Saltar al siguiente|Volver al inicio|'
      'Disminuir X|Aumentar X',
    );
  });

  testWidgets('the timer components read core texts in pt', (tester) async {
    await pumpSerenity(
      tester,
      Builder(
        builder: (context) {
          final l = CoreLocalizations.of(context);
          return SizedBox(
            width: 288,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TimerReadout(
                  remaining: const Duration(seconds: 65),
                  spokenLabel: l.spokenTimeLeft,
                ),
                TransportControls(
                  state: TransportState.running,
                  labels: l.transportLabels,
                  onPlay: () {},
                  onPause: () {},
                  onStop: () {},
                ),
                Stepper(
                  label: 'Ciclos',
                  value: 15,
                  min: 1,
                  max: 200,
                  valueText: (v) => '$v',
                  decreaseLabel: l.stepperDecrease('Ciclos'),
                  increaseLabel: l.stepperIncrease('Ciclos'),
                  onChanged: (_) {},
                ),
              ],
            ),
          );
        },
      ),
      locale: const Locale('pt'),
      localizationsDelegates: CoreLocalizations.localizationsDelegates,
    );
    expect(
      find.bySemanticsLabel('Tempo restante: 1 minuto e 5 segundos'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Pausar'), findsOneWidget);
    expect(find.bySemanticsLabel('Parar'), findsOneWidget);
    expect(find.bySemanticsLabel('Aumentar Ciclos'), findsOneWidget);
    await expectAccessible(tester);
  });
}
