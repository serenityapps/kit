import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

/// breathe's pattern editor and Stop toast, as it ships them (BRE-4, BRE-9).
class _Strings {
  const _Strings(
    this.locale,
    this.steps,
    this.stopped,
    this.undo, {
    this.toastStacks = true,
  });

  final Locale locale;
  final List<String> steps;
  final String stopped;
  final String undo;

  /// Whether a word of [stopped] has no room beside [undo] at 2×.
  final bool toastStacks;
}

const _breathe = [
  _Strings(
    Locale('en'),
    ['Breathe in', 'Hold (full)', 'Breathe out', 'Hold (empty)'],
    'Stopped',
    'Undo',
    toastStacks: false,
  ),
  _Strings(
    Locale('pt'),
    ['Inspirar', 'Segurar (cheio)', 'Expirar', 'Segurar (vazio)'],
    'Parado',
    'Desfazer',
  ),
  _Strings(
    Locale('es'),
    ['Inhalar', 'Sostener (lleno)', 'Exhalar', 'Sostener (vacío)'],
    'Detenido',
    'Deshacer',
  ),
];

/// Seconds in 0.5 s steps, the way breathe's pattern editor shows them.
String _seconds(int ms) {
  final s = ms / 1000;
  return '${s == s.roundToDouble() ? s.toInt() : s} s';
}

/// A stepper over breathe's step range (0 to 20 s in 0.5 s steps) that
/// keeps its value.
class _Step extends StatefulWidget {
  const _Step(
    this.label, {
    this.siblings = const [],
    this.initial = 4000,
    this.max = 20000,
    this.step = 500,
    this.valueText = _seconds,
    this.clock,
    this.onValue,
  });

  final String label;
  final List<String> siblings;
  final int initial;
  final int max;
  final int step;
  final String Function(int) valueText;
  final FakeClock? clock;
  final ValueChanged<int>? onValue;

  @override
  State<_Step> createState() => _StepState();
}

class _StepState extends State<_Step> {
  late int value = widget.initial;

  @override
  Widget build(BuildContext context) => Stepper(
    label: widget.label,
    siblingLabels: widget.siblings,
    value: value,
    max: widget.max,
    step: widget.step,
    valueText: widget.valueText,
    spokenValue: (v) => '${_seconds(v).replaceAll(' s', '')} seconds',
    decreaseLabel: 'Decrease ${widget.label}',
    increaseLabel: 'Increase ${widget.label}',
    clock: widget.clock ?? FakeClock(),
    onChanged: (v) {
      widget.onValue?.call(v);
      setState(() => value = v);
    },
  );
}

/// breathe's pattern editor: the four step rows, switching together.
Widget _editor(List<String> steps) => Column(
  mainAxisSize: MainAxisSize.min,
  children: [for (final s in steps) _Step(s, siblings: steps)],
);

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is SerenityIconButton && w.label == label);

/// Whether the stepper labelled [label] has its label above its buttons.
bool _stacked(WidgetTester tester, String label) =>
    tester.getRect(_button('Increase $label')).top >=
    tester.getRect(find.text(label)).bottom;

/// A screen with a button that shows breathe's Stop toast.
Widget _toastScreen(String message, String? action) => Builder(
  builder: (context) => Center(
    child: SerenityButton(
      label: 'Stop',
      onPressed: () => SerenityToast.show(
        context,
        message: message,
        actionLabel: action,
        onAction: action == null ? null : () {},
        closeLabel: 'Close',
        clock: FakeClock(),
      ),
    ),
  ),
);

Future<void> _showToast(WidgetTester tester) async {
  tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
    SystemChannels.accessibility,
    (_) async => null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          SystemChannels.accessibility,
          null,
        ),
  );
  await tester.tap(find.text('Stop'));
  await tester.pump();
}

void main() {
  setUpAll(loadSerenityFonts);

  group('Stepper at 2× text on a 320 dp phone', () {
    for (final s in _breathe) {
      testWidgets('${s.locale}: no word breaks, the rows stack together', (
        tester,
      ) async {
        await expectWordSafe(tester, _editor(s.steps), locale: s.locale);
        for (final step in s.steps) {
          expect(_stacked(tester, step), isTrue, reason: step);
        }
        await expectAccessible(tester);
      });
    }

    testWidgets('a short label alone stays beside its buttons', (tester) async {
      await expectWordSafe(tester, const _Step('In'));
      expect(_stacked(tester, 'In'), isFalse);
      expect(
        tester.getCenter(find.text('In')).dy,
        tester.getCenter(find.text('4 s')).dy,
      );
    });

    testWidgets('a sibling with a word that has no room stacks this one', (
      tester,
    ) async {
      await expectWordSafe(
        tester,
        const _Step('In', siblings: ['Out', 'Up to me']),
      );
      // Every word of "Up to me" fits beside the buttons; "Inspirar" at 2×
      // doesn't.
      expect(_stacked(tester, 'In'), isFalse);
      await expectWordSafe(tester, const _Step('In', siblings: ['Inspirar']));
      expect(_stacked(tester, 'In'), isTrue);
    });

    testWidgets('the label above the row, the buttons at the end', (
      tester,
    ) async {
      await expectWordSafe(tester, const _Step('Inspirar'));
      final stepper = tester.getRect(find.byType(Stepper));
      expect(tester.getRect(_button('Increase Inspirar')).right, stepper.right);
      expect(tester.getRect(find.text('Inspirar')).left, stepper.left);
    });

    testWidgets('a word wider than the whole line is drawn smaller', (
      tester,
    ) async {
      await expectWordSafe(tester, const _Step('Atemzugsverlängerung'));
      expect(_stacked(tester, 'Atemzugsverlängerung'), isTrue);
    });

    testWidgets('a range too long to measure value by value uses min and max', (
      tester,
    ) async {
      expect(Stepper.measuredValues, 400);
      await expectWordSafe(
        tester,
        const _Step('Rounds', initial: 1, max: 1000, step: 1, valueText: _n),
        textScale: 1,
      );
      expect(_stacked(tester, 'Rounds'), isFalse);
    });
  });

  group('Stepper stacked', () {
    testWidgets('one adjustable node with value, increase and decrease', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await expectWordSafe(tester, const _Step('Inspirar', initial: 5500));
      expect(_stacked(tester, 'Inspirar'), isTrue);
      final finder = find.bySemanticsLabel('Inspirar');
      var node = tester.getSemantics(finder);
      expect(node.value, '5.5 seconds');
      expect(node.increasedValue, '6 seconds');
      expect(node.decreasedValue, '5 seconds');
      expect(
        node.getSemanticsData().hasAction(SemanticsAction.increase),
        isTrue,
      );
      tester.semantics.increase(find.semantics.byLabel('Inspirar'));
      await tester.pump();
      node = tester.getSemantics(finder);
      expect(node.value, '6 seconds');
      tester.semantics.decrease(find.semantics.byLabel('Inspirar'));
      await tester.pump();
      expect(tester.getSemantics(finder).value, '5.5 seconds');
      expect(find.bySemanticsLabel('Increase Inspirar'), findsOneWidget);
      expect(find.bySemanticsLabel('Decrease Inspirar'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('hold repeats on the clock and stops on release', (
      tester,
    ) async {
      final clock = FakeClock();
      final values = <int>[];
      await expectWordSafe(
        tester,
        _Step(
          'Respiración',
          initial: 0,
          max: 100,
          step: 1,
          valueText: _n,
          clock: clock,
          onValue: values.add,
        ),
      );
      expect(_stacked(tester, 'Respiración'), isTrue);
      final gesture = await tester.startGesture(
        tester.getCenter(_button('Increase Respiración')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
      expect(values, [1]);
      clock.elapse(Stepper.repeatInterval * Stepper.repeatsBeforeFast);
      expect(values.last, 1 + Stepper.repeatsBeforeFast);
      clock.elapse(Stepper.fastRepeatInterval);
      expect(values.last, 2 + Stepper.repeatsBeforeFast);
      await gesture.up();
      await tester.pump();
      final last = values.last;
      clock.elapse(const Duration(seconds: 2));
      expect(values.last, last);
      expect(clock.pendingTimers, 0);
      await tester.tap(_button('Decrease Respiración'));
      await tester.pump();
      expect(values.last, last - 1);
    });

    testWidgets('disabled: both buttons off, no actions', (tester) async {
      final handle = tester.ensureSemantics();
      await expectWordSafe(
        tester,
        const Stepper(
          label: 'Sostener',
          value: 4000,
          max: 20000,
          step: 500,
          valueText: _seconds,
          decreaseLabel: 'Decrease Sostener',
          increaseLabel: 'Increase Sostener',
          onChanged: null,
        ),
      );
      expect(_stacked(tester, 'Sostener'), isTrue);
      for (final b in ['Increase Sostener', 'Decrease Sostener']) {
        expect(tester.widget<SerenityIconButton>(_button(b)).onPressed, isNull);
      }
      final data = tester
          .getSemantics(find.bySemanticsLabel('Sostener'))
          .getSemanticsData();
      expect(data.hasAction(SemanticsAction.increase), isFalse);
      handle.dispose();
    });
  });

  group('SerenityToast at 2× text on a 320 dp phone', () {
    for (final s in _breathe) {
      testWidgets('${s.locale}: "${s.stopped}" whole beside "${s.undo}" or '
          'above it', (tester) async {
        await expectWordSafe(
          tester,
          _toastScreen(s.stopped, s.undo),
          locale: s.locale,
          screen: true,
          act: _showToast,
        );
        final message = tester.getRect(find.text(s.stopped));
        final action = tester.getRect(find.bySemanticsLabel(s.undo));
        final close = tester.getRect(find.bySemanticsLabel('Close'));
        expect(action.top >= message.bottom, s.toastStacks);
        expect(close.top, action.top, reason: 'one row: action, then close');
        expect(close.left, greaterThan(action.left));
        await expectAccessible(tester);
      });
    }

    testWidgets('at 1× the action stays beside the message', (tester) async {
      await expectWordSafe(
        tester,
        _toastScreen('Parado', 'Desfazer'),
        textScale: 1,
        screen: true,
        act: _showToast,
      );
      expect(
        tester.getCenter(find.text('Parado')).dy,
        tester.getCenter(find.text('Desfazer')).dy,
      );
    });

    testWidgets('no action: close goes below only for a word without room', (
      tester,
    ) async {
      await expectWordSafe(
        tester,
        _toastScreen('Detenido', null),
        screen: true,
        act: _showToast,
      );
      expect(
        tester.getCenter(find.text('Detenido')).dy,
        tester.getCenter(find.bySemanticsLabel('Close')).dy,
      );
      await expectWordSafe(
        tester,
        _toastScreen('Atemzugsverlängerung', null),
        screen: true,
        act: _showToast,
      );
      expect(
        tester.getRect(find.bySemanticsLabel('Close')).top,
        greaterThanOrEqualTo(
          tester.getRect(find.text('Atemzugsverlängerung')).bottom,
        ),
      );
    });

    testWidgets('the action below still acts and dismisses', (tester) async {
      var undone = 0;
      await expectWordSafe(
        tester,
        Builder(
          builder: (context) => Center(
            child: SerenityButton(
              label: 'Stop',
              onPressed: () => SerenityToast.show(
                context,
                message: 'Parado',
                actionLabel: 'Desfazer',
                onAction: () => undone++,
                closeLabel: 'Fechar',
                clock: FakeClock(),
              ),
            ),
          ),
        ),
        locale: const Locale('pt'),
        screen: true,
        act: _showToast,
      );
      await tester.tap(find.text('Desfazer'));
      await tester.pump();
      expect(undone, 1);
      expect(find.text('Parado'), findsNothing);
    });
  });

  group('SerenityScaffold title at 2× text on a 320 dp phone', () {
    for (final title in ['Settings', 'Configurações', 'Configuración']) {
      testWidgets('"$title" whole, after the Back button', (tester) async {
        await expectWordSafe(
          tester,
          SerenityScaffold(
            title: title,
            leading: SerenityIconButton(
              icon: SerenityIcons.arrowLeft,
              label: 'Back',
              onPressed: () {},
            ),
            body: const SizedBox(),
          ),
          screen: true,
        );
        expect(find.text(title), findsOneWidget);
        await expectAccessible(tester);
      });
    }
  });

  group('WordSafeText', () {
    Future<TextScaler> scalerOf(WidgetTester tester, String text) async {
      await pumpSerenity(
        tester,
        SizedBox(
          width: 200,
          child: Builder(
            builder: (context) => WordSafeText(
              text,
              style: SerenityTheme.of(context).typography.title,
              textAlign: TextAlign.center,
            ),
          ),
        ),
        variant: GoldenVariant.light2x,
      );
      expectNoBrokenWords(tester);
      return tester.widget<Text>(find.text(text)).textScaler!;
    }

    testWidgets('words that fit: the ambient scale, wrapping between words', (
      tester,
    ) async {
      final scaler = await scalerOf(tester, 'Breathe in and breathe out');
      expect(scaler.scale(10), 20);
      expect(
        tester.widget<Text>(find.byType(Text)).textAlign,
        TextAlign.center,
      );
    });

    testWidgets('a word wider than the line: smaller, just enough to fit', (
      tester,
    ) async {
      final scaler = await scalerOf(tester, 'Configurações');
      expect(scaler.scale(10), lessThan(20));
      expect(scaler.scale(10), greaterThan(10));
    });

    testWidgets('no width limit: the ambient scale', (tester) async {
      await pumpSerenity(
        tester,
        const UnconstrainedBox(child: WordSafeText('Configurações')),
      );
      expect(
        tester.widget<Text>(find.text('Configurações')).textScaler!.scale(10),
        10,
      );
    });
  });

  testGoldens(
    'stepper rows stacked at 2× (breathe editor, pt)',
    () => SizedBox(width: 288, child: _editor(_breathe[1].steps)),
    file: 'stepper_stacked',
  );

  testGoldens(
    'toast with the action below at 2× (pt)',
    () => _toastScreen('Parado', 'Desfazer'),
    file: 'toast_stacked',
    screen: true,
    act: _showToast,
  );

  testGoldens(
    'scaffold title drawn smaller at 2× (pt)',
    () => SerenityScaffold(
      title: 'Configurações',
      leading: SerenityIconButton(
        icon: SerenityIcons.arrowLeft,
        label: 'Voltar',
        onPressed: () {},
      ),
      body: const SizedBox(),
    ),
    file: 'scaffold_long_title',
    screen: true,
  );
}

String _n(int v) => '$v';
