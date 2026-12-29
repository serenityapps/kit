import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

const _labels = VolumeLabels(
  decrease: 'Decrease Volume',
  increase: 'Increase Volume',
  percent: _percent,
  spokenPercent: _spoken,
);

String _percent(int p) => '$p%';
String _spoken(int p) => '$p percent';

class _Harness extends StatefulWidget {
  const _Harness({
    super.key,
    this.initial = 0.6,
    this.step = 0.1,
    this.changes,
    this.ends,
    this.enabled = true,
    this.trailing,
  });

  final double initial;
  final double step;
  final List<double>? changes;
  final List<double>? ends;
  final bool enabled;
  final Widget? trailing;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late double value = widget.initial;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 288,
    child: VolumeSlider(
      label: 'Volume',
      value: value,
      labels: _labels,
      step: widget.step,
      trailing: widget.trailing,
      onChangeEnd: widget.ends?.add,
      onChanged: widget.enabled
          ? (v) {
              widget.changes?.add(v);
              setState(() => value = v);
            }
          : null,
    ),
  );
}

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is SerenityIconButton && w.label == label);

bool _enabled(WidgetTester tester, String label) =>
    tester.widget<SerenityIconButton>(_button(label)).onPressed != null;

Finder get _slider => find.bySemanticsLabel('Volume');

String _value(WidgetTester tester) {
  final handle = tester.ensureSemantics();
  final value = tester.getSemantics(_slider).value;
  handle.dispose();
  return value;
}

/// How far the fill reaches, 0 to 1.
double _fill(WidgetTester tester) => tester
    .widget<FractionallySizedBox>(find.byType(FractionallySizedBox))
    .widthFactor!;

Rect _track(WidgetTester tester) => tester.getRect(
  find
      .ancestor(
        of: find.byType(FractionallySizedBox),
        matching: find.byType(GestureDetector),
      )
      .first,
);

/// The point of the track at [f] (0 = start, 1 = end), left to right.
Offset _at(WidgetTester tester, double f) {
  final r = _track(tester);
  const half = VolumeSlider.thumbSize / 2;
  return Offset(r.left + half + f * (r.width - 2 * half), r.center.dy);
}

void main() {
  test('labels hold their texts', () {
    final words = ['Diminuir', 'Aumentar'];
    final labels = VolumeLabels(
      decrease: words[0],
      increase: words[1],
      percent: _percent,
      spokenPercent: _spoken,
    );
    expect([labels.decrease, labels.increase], words);
    expect(labels.percent(5), '5%');
    expect(labels.spokenPercent(5), '5 percent');
  });

  testWidgets('shows the label and percent; one slider node', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpSerenity(tester, const _Harness());
    expect(find.text('Volume'), findsOneWidget);
    expect(find.text('60%'), findsOneWidget);
    final node = tester.getSemantics(_slider);
    expect(node.label, 'Volume');
    expect(node.value, '60 percent');
    expect(node.increasedValue, '70 percent');
    expect(node.decreasedValue, '50 percent');
    expect(node.flagsCollection.isSlider, isTrue);
    expect(find.bySemanticsLabel('60%'), findsNothing);
    expect(find.bySemanticsLabel('Increase Volume'), findsOneWidget);
    expect(find.bySemanticsLabel('Decrease Volume'), findsOneWidget);
    expect(tester.getSize(_button('Increase Volume')), const Size.square(48));
    await expectAccessible(tester);
    handle.dispose();
  });

  testWidgets('buttons step to the next multiple, disabled at the bounds', (
    tester,
  ) async {
    final changes = <double>[];
    final ends = <double>[];
    await pumpSerenity(
      tester,
      _Harness(initial: 0.55, changes: changes, ends: ends),
    );
    await tester.tap(_button('Increase Volume'));
    await tester.pumpAndSettle();
    await tester.tap(_button('Decrease Volume'));
    await tester.pumpAndSettle();
    await tester.tap(_button('Decrease Volume'));
    await tester.pumpAndSettle();
    expect(changes, [0.6, 0.5, 0.4]);
    expect(ends, [0.6, 0.5, 0.4]);
    for (var i = 0; i < 4; i++) {
      await tester.tap(_button('Decrease Volume'));
      await tester.pumpAndSettle();
    }
    expect(changes.last, 0);
    expect(find.text('0%'), findsOneWidget);
    expect(_enabled(tester, 'Decrease Volume'), isFalse);
    expect(_enabled(tester, 'Increase Volume'), isTrue);

    await pumpSerenity(tester, const _Harness(key: Key('b'), initial: 1.7));
    expect(find.text('100%'), findsNWidgets(2), reason: 'one holds the width');
    expect(_enabled(tester, 'Increase Volume'), isFalse);
  });

  testWidgets('a custom step', (tester) async {
    final changes = <double>[];
    await pumpSerenity(
      tester,
      _Harness(initial: 0.9, step: 0.25, changes: changes),
    );
    await tester.tap(_button('Increase Volume'));
    await tester.pumpAndSettle();
    await tester.tap(_button('Decrease Volume'));
    expect(changes, [1, 0.75]);
  });

  testWidgets('screen reader increase and decrease; none past a bound', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final ends = <double>[];
    await pumpSerenity(tester, _Harness(ends: ends));
    final node = find.semantics.byLabel('Volume');
    tester.semantics.increase(node);
    await tester.pumpAndSettle();
    expect(_value(tester), '70 percent');
    tester.semantics.decrease(node);
    await tester.pumpAndSettle();
    tester.semantics.decrease(node);
    await tester.pumpAndSettle();
    expect(_value(tester), '50 percent');
    expect(ends, [0.7, 0.6, 0.5]);

    await pumpSerenity(tester, const _Harness(key: Key('b'), initial: 0));
    final data = tester.getSemantics(_slider).getSemanticsData();
    expect(data.hasAction(SemanticsAction.decrease), isFalse);
    expect(data.hasAction(SemanticsAction.increase), isTrue);
    expect(data.decreasedValue, isEmpty);
    handle.dispose();
  });

  testWidgets('tap and drag set any percent; the end is reported once', (
    tester,
  ) async {
    final changes = <double>[];
    final ends = <double>[];
    await pumpSerenity(tester, _Harness(changes: changes, ends: ends));
    await tester.tapAt(_at(tester, 0.25));
    await tester.pump();
    expect(changes, [0.25]);
    expect(ends, [0.25]);
    expect(find.text('25%'), findsOneWidget);

    final gesture = await tester.startGesture(_at(tester, 0.25));
    await gesture.moveTo(_at(tester, 0.5));
    await tester.pump();
    expect(_fill(tester), 0.5, reason: 'a drag is not animated');
    await gesture.moveTo(_at(tester, 0.5) + const Offset(0, 2));
    await gesture.moveTo(_track(tester).centerRight + const Offset(40, 0));
    await gesture.up();
    await tester.pump();
    expect(changes.last, 1);
    expect(ends, [0.25, 1]);

    final cancelled = await tester.startGesture(_at(tester, 0.9));
    await cancelled.moveTo(_at(tester, 0.1));
    await cancelled.cancel();
    await tester.pump();
    expect(changes.last, 0.1);
    expect(ends.last, 0.1);
  });

  testWidgets('disabled mid-drag: the next step slides again', (tester) async {
    final changes = <double>[];
    Widget slider({required bool enabled}) => SizedBox(
      width: 288,
      child: VolumeSlider(
        label: 'Volume',
        value: changes.isEmpty ? 0.5 : changes.last,
        labels: _labels,
        onChanged: enabled ? changes.add : null,
      ),
    );
    await pumpSerenity(tester, slider(enabled: true));
    final gesture = await tester.startGesture(_at(tester, 0.5));
    await gesture.moveTo(_at(tester, 0.2));
    await pumpSerenity(tester, slider(enabled: true));
    await pumpSerenity(tester, slider(enabled: false));
    await gesture.up();
    await pumpSerenity(tester, slider(enabled: true));
    await tester.tap(_button('Increase Volume'));
    await pumpSerenity(tester, slider(enabled: true));
    await tester.pump(const Duration(milliseconds: 20));
    expect(changes.last, 0.3);
    expect(_fill(tester), inExclusiveRange(0.2, 0.3));
  });

  testWidgets('right to left: the track fills from the right', (tester) async {
    final changes = <double>[];
    await pumpSerenity(
      tester,
      _Harness(changes: changes),
      variant: GoldenVariant.rtl,
    );
    expect(
      tester.getCenter(_button('Decrease Volume')).dx,
      greaterThan(tester.getCenter(_button('Increase Volume')).dx),
    );
    await tester.tapAt(_at(tester, 0.2));
    expect(changes, [0.8]);
  });

  testWidgets('keyboard: arrows step, Home and End jump', (tester) async {
    final changes = <double>[];
    await pumpSerenity(tester, _Harness(changes: changes));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final ring = find.descendant(
      of: find.byType(VolumeSlider),
      matching: find.byWidgetPredicate((w) => w is FocusRing && w.focused),
    );
    expect(ring, findsOneWidget);
    for (final key in [
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.end,
      LogicalKeyboardKey.home,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
    expect(changes, [0.7, 0.8, 0.7, 0.6, 1, 0]);
  });

  testWidgets('keyboard in right to left: arrows follow the direction', (
    tester,
  ) async {
    final changes = <double>[];
    await pumpSerenity(
      tester,
      _Harness(changes: changes),
      variant: GoldenVariant.rtl,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(changes, [0.7, 0.6]);
  });

  testWidgets('a step slides the thumb, at once with reduce motion', (
    tester,
  ) async {
    await pumpSerenity(tester, const _Harness(initial: 0));
    await tester.tap(_button('Increase Volume'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(_fill(tester), inExclusiveRange(0, 0.1));
    await tester.pumpAndSettle();
    expect(_fill(tester), 0.1);

    setAccessibility(tester, reduceMotion: true);
    await tester.tap(_button('Increase Volume'));
    await tester.pump();
    expect(_fill(tester), 0.2);
  });

  testWidgets('disabled: no buttons, actions or gestures', (tester) async {
    final handle = tester.ensureSemantics();
    final ends = <double>[];
    await pumpSerenity(tester, _Harness(enabled: false, ends: ends));
    expect(_enabled(tester, 'Increase Volume'), isFalse);
    expect(_enabled(tester, 'Decrease Volume'), isFalse);
    final data = tester.getSemantics(_slider).getSemanticsData();
    expect(data.hasAction(SemanticsAction.increase), isFalse);
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    await tester.tapAt(_at(tester, 0.2));
    expect(ends, isEmpty);
    expect(find.text('60%'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('trailing sits on the label row; text scaling capped at 2x', (
    tester,
  ) async {
    var tests = 0;
    await pumpSerenity(
      tester,
      _Harness(
        trailing: SerenityButton(label: 'Test', onPressed: () => tests++),
      ),
      variant: const GoldenVariant('3x', textScale: 3),
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getCenter(find.text('Test')).dy,
      lessThan(tester.getCenter(_button('Increase Volume')).dy),
    );
    await tester.tap(find.text('Test'));
    expect(tests, 1);
    final context = tester.element(find.text('60%'));
    expect(MediaQuery.textScalerOf(context).scale(1), 2);
    await expectAccessible(tester);
  });

  testGoldens(
    'volume slider',
    () => SizedBox(
      width: 288,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          VolumeSlider(
            label: 'Sound cues',
            value: 0.6,
            labels: _labels,
            onChanged: (_) {},
            trailing: SerenityButton(
              label: 'Test',
              variant: SerenityButtonVariant.secondary,
              onPressed: () {},
            ),
          ),
          const SizedBox(height: SerenitySpacing.m),
          VolumeSlider(
            label: 'Rain',
            value: 0,
            labels: _labels,
            onChanged: (_) {},
          ),
          const SizedBox(height: SerenitySpacing.m),
          const VolumeSlider(
            label: 'Master',
            value: 1,
            labels: _labels,
            onChanged: null,
          ),
        ],
      ),
    ),
    file: 'volume_slider',
  );
}
