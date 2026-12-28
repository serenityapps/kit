import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/src/l10n/core_localizations.dart'
    show lookupCoreLocalizations;
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

CoreLocalizations _l(String locale) => lookupCoreLocalizations(Locale(locale));

void main() {
  test('text field labels in every locale', () {
    String all(CoreLocalizations l) {
      final c = l.textFieldCounter;
      return [
        l.textFieldClear('X'),
        c.shown(12, 40),
        c.spoken(28),
        c.spoken(1),
        c.spoken(0),
      ].join('|');
    }

    expect(
      all(_l('en')),
      'Clear X|12/40|28 characters left|1 character left|0 characters left',
    );
    expect(
      all(_l('pt')),
      'Limpar X|12/40|Restam 28 caracteres|Resta 1 caractere|'
      'Restam 0 caracteres',
    );
    expect(
      all(_l('es')),
      'Borrar X|12/40|Quedan 28 caracteres|Queda 1 carácter|'
      'Quedan 0 caracteres',
    );
  });

  testWidgets('the text field reads core texts in pt', (tester) async {
    final handle = tester.ensureSemantics();
    final controller = TextEditingController(text: 'Calma');
    addTearDown(controller.dispose);
    await pumpSerenity(
      tester,
      Builder(
        builder: (context) {
          final l = CoreLocalizations.of(context);
          return SizedBox(
            width: 288,
            child: SerenityTextField(
              label: 'Nome',
              controller: controller,
              maxLength: 40,
              counter: l.textFieldCounter,
              clearLabel: l.textFieldClear('Nome'),
            ),
          );
        },
      ),
      locale: const Locale('pt'),
      localizationsDelegates: CoreLocalizations.localizationsDelegates,
    );
    expect(find.text('5/40'), findsOneWidget);
    final node = tester.getSemantics(find.bySemanticsLabel('Nome'));
    expect(node.hint, 'Restam 35 caracteres');
    expect(find.bySemanticsLabel('Limpar Nome'), findsOneWidget);
    await expectAccessible(tester);
    handle.dispose();
  });
}
