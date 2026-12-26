import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

Widget _host(Widget child) => SerenityApp(
  title: 'test',
  home: SerenityScaffold(
    title: 'Screen',
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

void main() {
  testWidgets(
    'strict: accepts numbers with either separator and reports changes',
    (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final changes = <String>[];
      await tester.pumpWidget(
        _host(
          SerenityNumberField(
            label: 'Value',
            controller: controller,
            onChanged: changes.add,
            input: NumberFieldInput.strict,
          ),
        ),
      );

      await tester.enterText(find.byType(EditableText), '-12,5');
      expect(controller.text, '-12,5');
      await tester.enterText(find.byType(EditableText), '3.75');
      expect(controller.text, '3.75');
      expect(changes, ['-12,5', '3.75']);
    },
  );

  testWidgets('strict: rejects letters and a second separator', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        SerenityNumberField(
          label: 'Value',
          controller: controller,
          input: NumberFieldInput.strict,
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), '12');
    await tester.enterText(find.byType(EditableText), '12a');
    expect(controller.text, '12');
    await tester.enterText(find.byType(EditableText), '1.2.3');
    expect(controller.text, '12');
  });

  testWidgets('strict: no minus sign when negatives are off', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        SerenityNumberField(
          label: 'Value',
          controller: controller,
          allowNegative: false,
          input: NumberFieldInput.strict,
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), '-4');
    expect(controller.text, isEmpty);
  });

  testWidgets('is a labeled text field and shows its error', (tester) async {
    final handle = tester.ensureSemantics();
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        SerenityNumberField(
          label: 'Value',
          controller: controller,
          errorText: 'Enter a number',
        ),
      ),
    );
    final node = tester.getSemantics(find.bySemanticsLabel('Value'));
    expect(node.flagsCollection.isTextField, isTrue);
    expect(find.text('Enter a number'), findsOneWidget);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('free text is the default and keeps what the parser reads', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final changes = <String>[];
    await tester.pumpWidget(
      _host(
        SerenityNumberField(
          label: 'Value',
          controller: controller,
          onChanged: changes.add,
        ),
      ),
    );
    const inputs = ['1,234.5', '1 1/2', '\u22122', '5 km', '1.234,5', '½'];
    for (final text in inputs) {
      await tester.enterText(find.byType(EditableText), text);
      expect(controller.text, text);
    }
    expect(changes, inputs);
  });

  testWidgets('free text: one line, cut to the maximum length', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(SerenityNumberField(label: 'Value', controller: controller)),
    );
    await tester.enterText(find.byType(EditableText), '12\n5 km');
    expect(controller.text, isNot(contains('\n')));
    await tester.enterText(find.byType(EditableText), '9' * 100);
    expect(controller.text, '9' * SerenityNumberField.maxFreeTextLength);
  });

  testWidgets('numeric keyboard, no autocorrect or smart dashes', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    for (final input in NumberFieldInput.values) {
      for (final negative in [true, false]) {
        await tester.pumpWidget(
          _host(
            SerenityNumberField(
              label: 'Value',
              controller: controller,
              input: input,
              allowNegative: negative,
            ),
          ),
        );
        final field = tester.widget<EditableText>(find.byType(EditableText));
        expect(
          field.keyboardType,
          TextInputType.numberWithOptions(decimal: true, signed: negative),
        );
        expect(field.autocorrect, isFalse);
        expect(field.enableSuggestions, isFalse);
        expect(field.smartDashesType, SmartDashesType.disabled);
        expect(field.smartQuotesType, SmartQuotesType.disabled);
      }
    }
  });

  testWidgets('free text field passes the accessibility suite', (tester) async {
    final controller = TextEditingController(text: '1 1/2');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        SerenityNumberField(
          label: 'Value',
          controller: controller,
          errorText: 'Enter a number',
        ),
      ),
    );
    await expectAccessible(tester);
  });

  testGoldens(
    'number field with free text',
    () => SizedBox(
      width: 288,
      child: SerenityNumberField(
        label: 'Value',
        controller: TextEditingController(text: '\u22121 1/2 km'),
      ),
    ),
    file: 'number_field_free',
  );
}
