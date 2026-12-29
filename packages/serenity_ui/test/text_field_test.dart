import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

const _counter = TextFieldCounterLabels(shown: _shown, spoken: _spoken);

String _shown(int length, int max) => '$length/$max';
String _spoken(int remaining) => '$remaining characters left';

Finder get _field => find.bySemanticsLabel('Name');

Finder get _clear => find.byWidgetPredicate(
  (w) => w is SerenityIconButton && w.label == 'Clear Name',
);

EditableText _editable(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText));

/// Pumps [field] in a 288 wide box, as an app's sheet would hold it.
Future<void> _pump(
  WidgetTester tester,
  Widget field, {
  GoldenVariant variant = GoldenVariant.light,
}) =>
    pumpSerenity(tester, SizedBox(width: 288, child: field), variant: variant);

TextEditingController _controller(String text) {
  final controller = TextEditingController(text: text);
  addTearDown(controller.dispose);
  return controller;
}

void main() {
  test('counter labels hold their texts', () {
    // Built at run time (not const), so coverage sees the constructor.
    final shown = [_shown].single;
    final labels = TextFieldCounterLabels(shown: shown, spoken: _spoken);
    expect(labels.shown(3, 40), '3/40');
    expect(labels.spoken(37), '37 characters left');
  });

  testWidgets('a labelled text field; helper and characters left as hint', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      SerenityTextField(
        label: 'Name',
        controller: _controller('Calm'),
        helperText: 'Optional',
        maxLength: 40,
        counter: _counter,
      ),
    );
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('Optional'), findsOneWidget);
    expect(find.text('4/40'), findsOneWidget);
    final node = tester.getSemantics(_field);
    expect(node.flagsCollection.isTextField, isTrue);
    expect(node.flagsCollection.isEnabled, Tristate.isTrue);
    expect(node.hint, 'Optional\n36 characters left');
    // The visible label, helper and counter aren't read twice.
    expect(find.bySemanticsLabel('Optional'), findsNothing);
    expect(find.bySemanticsLabel('4/40'), findsNothing);
    handle.dispose();
  });

  testWidgets('no hint without helper, error or counter', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      SerenityTextField(label: 'Name', controller: _controller('')),
    );
    expect(tester.getSemantics(_field).hint, isEmpty);
    // Nothing under the field.
    expect(find.byType(Row), findsOneWidget);
    handle.dispose();
  });

  testWidgets('typing reports changes and updates the counter', (tester) async {
    final handle = tester.ensureSemantics();
    final changes = <String>[];
    final controller = _controller('');
    await _pump(
      tester,
      SerenityTextField(
        label: 'Name',
        controller: controller,
        onChanged: changes.add,
        maxLength: 10,
        counter: _counter,
      ),
    );
    expect(find.text('0/10'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'Morning');
    await tester.pump();
    expect(changes, ['Morning']);
    expect(find.text('7/10'), findsOneWidget);
    expect(tester.getSemantics(_field).hint, '3 characters left');
    handle.dispose();
  });

  testWidgets('maxLength cuts a paste; an emoji counts as one', (tester) async {
    final controller = _controller('');
    await _pump(
      tester,
      SerenityTextField(
        label: 'Name',
        controller: controller,
        maxLength: 5,
        counter: _counter,
      ),
    );
    await tester.enterText(find.byType(EditableText), 'Breathe in');
    expect(controller.text, 'Breat');
    await tester.pump();
    expect(find.text('5/5'), findsOneWidget);
    // Thumbs up with a skin tone: two code points, one character.
    await tester.enterText(find.byType(EditableText), 'Hi 👍🏽');
    await tester.pump();
    expect(controller.text, 'Hi 👍🏽');
    expect(find.text('4/5'), findsOneWidget);
  });

  testWidgets('one line: a pasted line break is dropped', (tester) async {
    final controller = _controller('');
    await _pump(
      tester,
      SerenityTextField(label: 'Name', controller: controller),
    );
    await tester.enterText(find.byType(EditableText), 'Box\nbreathing');
    expect(controller.text, isNot(contains('\n')));
    expect(_editable(tester).maxLines, 1);
  });

  testWidgets('maxLength without counter limits but shows no count', (
    tester,
  ) async {
    final controller = _controller('');
    await _pump(
      tester,
      SerenityTextField(label: 'Name', controller: controller, maxLength: 3),
    );
    await tester.enterText(find.byType(EditableText), 'Calm');
    expect(controller.text, 'Cal');
    expect(find.textContaining('/'), findsNothing);
  });

  testWidgets('a counter needs a maxLength', (tester) async {
    expect(
      () => SerenityTextField(
        label: 'Name',
        controller: _controller(''),
        counter: _counter,
      ),
      throwsAssertionError,
    );
    expect(
      () => SerenityTextField(
        label: 'Name',
        controller: _controller(''),
        maxLength: 0,
      ),
      throwsAssertionError,
    );
  });

  testWidgets('the error replaces the helper, is announced and in the hint', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      SerenityTextField(
        label: 'Name',
        controller: _controller('Calm'),
        helperText: 'Optional',
        errorText: 'Use another name',
        maxLength: 40,
        counter: _counter,
      ),
    );
    expect(find.text('Optional'), findsNothing);
    expect(find.text('Use another name'), findsOneWidget);
    final error = tester.getSemantics(find.text('Use another name'));
    expect(error.flagsCollection.isLiveRegion, isTrue);
    expect(
      tester.getSemantics(_field).hint,
      'Use another name\n36 characters left',
    );
    await expectAccessible(tester);
    handle.dispose();
  });

  testWidgets('keyboard: action, capitalization, no autocorrect by default', (
    tester,
  ) async {
    final submitted = <String>[];
    await _pump(
      tester,
      SerenityTextField(
        label: 'Name',
        controller: _controller('Calm'),
        onSubmitted: submitted.add,
      ),
    );
    var field = _editable(tester);
    expect(field.keyboardType, TextInputType.text);
    expect(field.textInputAction, TextInputAction.done);
    expect(field.textCapitalization, TextCapitalization.sentences);
    expect(field.autocorrect, isFalse);
    expect(field.enableSuggestions, isTrue);
    expect(field.smartDashesType, SmartDashesType.disabled);
    expect(field.smartQuotesType, SmartQuotesType.disabled);
    expect(field.readOnly, isFalse);

    await tester.showKeyboard(find.byType(EditableText));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(submitted, ['Calm']);

    await _pump(
      tester,
      SerenityTextField(
        label: 'Name',
        controller: _controller(''),
        textInputAction: TextInputAction.next,
        textCapitalization: TextCapitalization.words,
        autocorrect: true,
        enableSuggestions: false,
      ),
    );
    field = _editable(tester);
    expect(field.textInputAction, TextInputAction.next);
    expect(field.textCapitalization, TextCapitalization.words);
    expect(field.autocorrect, isTrue);
    expect(field.enableSuggestions, isFalse);
    expect(field.smartDashesType, SmartDashesType.enabled);
    expect(field.smartQuotesType, SmartQuotesType.enabled);
  });

  testWidgets('a tap anywhere in the box focuses; autofocus', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await _pump(
      tester,
      SerenityTextField(
        label: 'Name',
        controller: _controller(''),
        focusNode: focus,
      ),
    );
    expect(focus.hasFocus, isFalse);
    // The box's start padding, outside the editable text.
    final box = tester.getRect(find.byType(EditableText));
    await tester.tapAt(box.centerLeft - const Offset(8, 0));
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    await _pump(
      tester,
      SerenityTextField(
        key: const ValueKey('auto'),
        label: 'Name',
        controller: _controller(''),
        autofocus: true,
      ),
    );
    await tester.pump();
    expect(_editable(tester).focusNode.hasFocus, isTrue);
  });

  testWidgets('clear button: only with text, clears and keeps focus', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final changes = <String>[];
    final controller = _controller('');
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await _pump(
      tester,
      SerenityTextField(
        label: 'Name',
        controller: controller,
        focusNode: focus,
        onChanged: changes.add,
        clearLabel: 'Clear Name',
      ),
    );
    expect(_clear, findsNothing);
    await tester.enterText(find.byType(EditableText), 'Calm');
    await tester.pump();
    expect(_clear, findsOneWidget);
    expect(find.bySemanticsLabel('Clear Name'), findsOneWidget);
    expect(tester.getSize(_clear).height, greaterThanOrEqualTo(48));
    focus.unfocus();
    await tester.pump();
    await tester.tap(_clear);
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(changes, ['Calm', '']);
    expect(focus.hasFocus, isTrue);
    expect(_clear, findsNothing);
    handle.dispose();
  });

  testWidgets('no clear button without a label', (tester) async {
    await _pump(
      tester,
      SerenityTextField(label: 'Name', controller: _controller('Calm')),
    );
    expect(find.byType(SerenityIconButton), findsNothing);
  });

  testWidgets('disabled: muted, not editable or focusable, no clear', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final controller = _controller('Calm');
    Widget field({required bool enabled}) => SerenityTextField(
      label: 'Name',
      controller: controller,
      focusNode: focus,
      clearLabel: 'Clear Name',
      enabled: enabled,
      autofocus: true,
    );

    await _pump(tester, field(enabled: true));
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    await _pump(tester, field(enabled: false));
    await tester.pump();
    expect(focus.hasFocus, isFalse);
    expect(_clear, findsNothing);
    final editable = _editable(tester);
    expect(editable.readOnly, isTrue);
    final theme = SerenityTheme.of(tester.element(find.byType(EditableText)));
    expect(editable.style.color, theme.colors.onSurfaceMuted);
    expect(
      tester.getSemantics(_field).flagsCollection.isEnabled,
      Tristate.isFalse,
    );
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    expect(focus.hasFocus, isFalse);

    await _pump(tester, field(enabled: true));
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    handle.dispose();
  });

  testWidgets('a new controller or focus node takes over', (tester) async {
    final first = _controller('One');
    final second = _controller('Two');
    final focus = FocusNode();
    addTearDown(focus.dispose);
    Widget field(TextEditingController controller, FocusNode? node) =>
        SerenityTextField(
          label: 'Name',
          controller: controller,
          focusNode: node,
          clearLabel: 'Clear Name',
        );

    await _pump(tester, field(first, null));
    await _pump(tester, field(second, focus));
    expect(find.text('Two'), findsOneWidget);
    // The old controller no longer rebuilds the field; the new one does.
    first.text = '';
    second.text = '';
    await tester.pump();
    expect(_clear, findsNothing);
    second.text = 'Three';
    await tester.pump();
    expect(_clear, findsOneWidget);
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    // Back to its own node.
    await _pump(tester, field(second, null));
    expect(_editable(tester).focusNode, isNot(focus));
  });

  testWidgets('right to left: the counter sits at the left end', (
    tester,
  ) async {
    await _pump(
      tester,
      SerenityTextField(
        label: 'Name',
        controller: _controller('Calm'),
        helperText: 'Optional',
        maxLength: 40,
        counter: _counter,
      ),
      variant: GoldenVariant.rtl,
    );
    expect(
      tester.getCenter(find.text('4/40')).dx,
      lessThan(tester.getCenter(find.text('Optional')).dx),
    );
  });

  testWidgets('text scaling capped at 2x, nothing overflows', (tester) async {
    await _pump(
      tester,
      SerenityTextField(
        label: 'Name of the pattern',
        controller: _controller('Evening wind down'),
        helperText: 'Shown on the chip on the home screen',
        maxLength: 40,
        counter: _counter,
        clearLabel: 'Clear Name',
      ),
      variant: const GoldenVariant('3x', textScale: 3),
    );
    expect(tester.takeException(), isNull);
    final context = tester.element(find.text('17/40'));
    expect(MediaQuery.textScalerOf(context).scale(1), 2);
    await expectAccessible(tester);
  });

  testWidgets('passes the accessibility suite in high contrast dark', (
    tester,
  ) async {
    await _pump(
      tester,
      SerenityTextField(
        label: 'Name',
        controller: _controller('Calm'),
        helperText: 'Optional',
        maxLength: 40,
        counter: _counter,
        clearLabel: 'Clear Name',
      ),
      variant: GoldenVariant.highContrastDark,
    );
    await expectAccessible(tester);
  });

  testGoldens(
    'text field',
    () => SizedBox(
      width: 288,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SerenityTextField(
            label: 'Name',
            controller: TextEditingController(text: 'Evening calm'),
            helperText: 'Optional',
            maxLength: 40,
            counter: _counter,
            clearLabel: 'Clear Name',
          ),
          const SizedBox(height: SerenitySpacing.m),
          SerenityTextField(
            label: 'Name',
            controller: TextEditingController(text: 'Box'),
            errorText: 'You already have a pattern called Box',
            maxLength: 40,
            counter: _counter,
          ),
          const SizedBox(height: SerenitySpacing.m),
          SerenityTextField(
            label: 'Label',
            controller: TextEditingController(text: 'Preset'),
            helperText: 'Presets keep their names',
            enabled: false,
          ),
        ],
      ),
    ),
    file: 'text_field',
  );
}
