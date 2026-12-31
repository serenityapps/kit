import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

const _presets = [
  NamedColor('Ocean', SerenityPresetColors.ocean),
  NamedColor('Lagoon', SerenityPresetColors.lagoon),
  NamedColor('Sage', SerenityPresetColors.sage),
  NamedColor('Sand', SerenityPresetColors.sand),
  NamedColor('Sunset', SerenityPresetColors.sunset),
  NamedColor('Rose', SerenityPresetColors.rose),
  NamedColor('Lavender', SerenityPresetColors.lavender),
  NamedColor('Slate', SerenityPresetColors.slate),
];

final _labels = ColorPickerLabels(
  custom: 'Custom color',
  customName: (family) => 'Custom ($family)',
  family: (family) => family.name,
  hue: 'Hue',
  saturation: 'Saturation',
  brightness: 'Brightness',
  degrees: (d) => '$d°',
  spokenHue: (d, family) => '$d degrees, $family',
  percent: (p) => '$p%',
  spokenPercent: (p) => '$p percent',
);

class _Harness extends StatefulWidget {
  const _Harness({
    this.initial = SerenityPresetColors.ocean,
    this.changes,
    this.ends,
    this.enabled = true,
  });

  final Color initial;
  final List<Color>? changes;
  final List<Color>? ends;
  final bool enabled;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late Color value = widget.initial;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 288,
    child: SerenityColorPicker(
      label: 'Color',
      value: value,
      presets: _presets,
      labels: _labels,
      onChangeEnd: widget.ends?.add,
      onChanged: widget.enabled
          ? (c) {
              widget.changes?.add(c);
              setState(() => value = c);
            }
          : null,
    ),
  );
}

Finder _slider(String label) => find.byWidgetPredicate(
  (w) =>
      w is Semantics &&
      w.properties.label == label &&
      (w.properties.slider ?? false),
);

Finder _swatch(String name) => find.byWidgetPredicate(
  (w) => w is PressableFeedback && w.semanticLabel == name,
);

SemanticsData _node(WidgetTester tester, String label) {
  final handle = tester.ensureSemantics();
  final data = tester.getSemantics(_slider(label)).getSemanticsData();
  handle.dispose();
  return data;
}

String _value(WidgetTester tester, String label) => _node(tester, label).value;

Rect _track(WidgetTester tester, String label) => tester.getRect(
  find
      .descendant(of: _slider(label), matching: find.byType(GestureDetector))
      .first,
);

/// The point of [label]'s track at [f] (0 = left edge, 1 = right edge).
Offset _at(WidgetTester tester, String label, double f) {
  final r = _track(tester, label);
  const half = SerenityColorPicker.thumbSize / 2;
  return Offset(r.left + half + f * (r.width - 2 * half), r.center.dy);
}

HSVColor _hsv(Color c) => HSVColor.fromColor(c);

/// Hue exactly 200°, saturation 47 %, brightness 50 %.
const _blue = Color(0xFF446C80);

void main() {
  test('labels and named colours hold their texts', () {
    expect(_labels.custom, 'Custom color');
    expect(_labels.customName('blue'), 'Custom (blue)');
    expect(_labels.family(ColorFamily.teal), 'teal');
    expect(
      [_labels.hue, _labels.saturation, _labels.brightness],
      ['Hue', 'Saturation', 'Brightness'],
    );
    expect(_labels.degrees(5), '5°');
    expect(_labels.spokenHue(5, 'red'), '5 degrees, red');
    expect(_labels.percent(5), '5%');
    expect(_labels.spokenPercent(5), '5 percent');
    // Not const, so the constructor runs.
    final names = ['Sand'];
    final n = NamedColor(names.first, SerenityPresetColors.sand);
    expect((n.name, n.color), ('Sand', SerenityPresetColors.sand));
  });

  test('colour families: hue ranges, grays, black and white', () {
    final hues = {
      0.0: ColorFamily.red,
      30.0: ColorFamily.orange,
      60.0: ColorFamily.yellow,
      120.0: ColorFamily.green,
      180.0: ColorFamily.teal,
      220.0: ColorFamily.blue,
      270.0: ColorFamily.purple,
      320.0: ColorFamily.pink,
      350.0: ColorFamily.red,
      400.0: ColorFamily.orange,
    };
    for (final e in hues.entries) {
      expect(ColorFamily.ofHue(e.key), e.value, reason: '${e.key}°');
    }
    expect(ColorFamily.of(const Color(0xFF050505)), ColorFamily.black);
    expect(ColorFamily.of(const Color(0xFFFFFFFF)), ColorFamily.white);
    expect(ColorFamily.of(const Color(0xFF808080)), ColorFamily.gray);
    expect(ColorFamily.of(SerenityPresetColors.ocean), ColorFamily.blue);
    expect(ColorFamily.of(SerenityPresetColors.lagoon), ColorFamily.teal);
    expect(ColorFamily.of(SerenityPresetColors.sand), ColorFamily.orange);
    expect(SerenityPresetColors.all, hasLength(8));
  });

  testWidgets('preview, swatches and sliders are labelled nodes', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpSerenity(tester, const _Harness());
    final preview = tester.getSemantics(find.bySemanticsLabel('Color'));
    expect(preview.value, 'Ocean');
    expect(find.text('Ocean'), findsOneWidget);
    final ocean = tester.getSemantics(find.bySemanticsLabel('Ocean'));
    expect(ocean.flagsCollection.isSelected, Tristate.isTrue);
    expect(ocean.flagsCollection.isButton, isTrue);
    final sand = tester.getSemantics(find.bySemanticsLabel('Sand'));
    expect(sand.flagsCollection.isSelected, Tristate.isFalse);
    expect(tester.getSize(_swatch('Sand')), const Size.square(48));
    final hsv = _hsv(SerenityPresetColors.ocean);
    final hue = hsv.hue.round();
    expect(_value(tester, 'Hue'), '$hue degrees, blue');
    expect(
      _value(tester, 'Saturation'),
      '${(hsv.saturation * 100).round()} percent',
    );
    expect(
      _value(tester, 'Brightness'),
      '${(hsv.value * 100).round()} percent',
    );
    expect(find.text('$hue°'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Custom color')).flagsCollection.isHeader,
      isTrue,
    );
    expect(find.byIcon(SerenityIcons.check), findsOneWidget);
    await expectAccessible(tester);
    handle.dispose();
  });

  testWidgets('a swatch picks its colour exactly', (tester) async {
    final changes = <Color>[];
    final ends = <Color>[];
    await pumpSerenity(tester, _Harness(changes: changes, ends: ends));
    await tester.tap(_swatch('Sand'));
    await tester.pump();
    expect(changes, [SerenityPresetColors.sand]);
    expect(ends, [SerenityPresetColors.sand]);
    expect(find.text('Sand'), findsOneWidget);
    final icon = tester.widget<Icon>(find.byIcon(SerenityIcons.check));
    expect(
      icon.color,
      SerenityPresetColors.contentOn(SerenityPresetColors.sand),
    );
  });

  testWidgets('screen reader steps every channel; a custom colour is named', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final changes = <Color>[];
    final ends = <Color>[];
    await pumpSerenity(
      tester,
      _Harness(initial: _blue, changes: changes, ends: ends),
    );
    expect(find.text('Custom (blue)'), findsOneWidget);
    final hue = _node(tester, 'Hue');
    expect(hue.increasedValue, '210 degrees, blue');
    expect(hue.decreasedValue, '190 degrees, teal');
    tester.semantics.increase(find.semantics.byLabel('Hue'));
    await tester.pump();
    expect(_value(tester, 'Hue'), '210 degrees, blue');
    tester.semantics.decrease(find.semantics.byLabel('Saturation'));
    await tester.pump();
    expect(_value(tester, 'Saturation'), '45 percent');
    tester.semantics.increase(find.semantics.byLabel('Brightness'));
    await tester.pump();
    expect(_value(tester, 'Brightness'), '55 percent');
    expect(changes, hasLength(3));
    expect(ends, changes);
    final last = _hsv(changes.last);
    expect(last.hue, closeTo(210, 0.5));
    expect(last.saturation, closeTo(0.45, 0.01));
    expect(last.value, closeTo(0.55, 0.01));
    handle.dispose();
  });

  testWidgets('no actions past an end', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpSerenity(
      tester,
      _Harness(initial: const HSVColor.fromAHSV(1, 0, 1, 1).toColor()),
    );
    final hue = _node(tester, 'Hue');
    expect(hue.hasAction(SemanticsAction.decrease), isFalse);
    expect(hue.hasAction(SemanticsAction.increase), isTrue);
    final saturation = _node(tester, 'Saturation');
    expect(saturation.hasAction(SemanticsAction.increase), isFalse);
    expect(saturation.increasedValue, isEmpty);
    handle.dispose();
  });

  testWidgets('a gray keeps its hue while it comes back unchanged', (
    tester,
  ) async {
    final changes = <Color>[];
    final initial = const HSVColor.fromAHSV(1, 200, 0.05, 0.5).toColor();
    final hue = _hsv(initial).hue.round();
    await pumpSerenity(tester, _Harness(initial: initial, changes: changes));
    final handle = tester.ensureSemantics();
    tester.semantics.decrease(find.semantics.byLabel('Saturation'));
    await tester.pump();
    handle.dispose();
    expect(_value(tester, 'Saturation'), '0 percent');
    expect(_value(tester, 'Hue'), startsWith('$hue degrees'));
    expect(find.text('Custom (gray)'), findsOneWidget);
    expect(_hsv(changes.single).saturation, 0);
  });

  testWidgets('a new value from outside resets the sliders', (tester) async {
    Widget picker(Color c) => SizedBox(
      width: 288,
      child: SerenityColorPicker(
        label: 'Color',
        value: c,
        presets: _presets,
        labels: _labels,
        onChanged: (_) {},
      ),
    );
    await pumpSerenity(tester, picker(SerenityPresetColors.ocean));
    await pumpSerenity(tester, picker(SerenityPresetColors.ocean));
    await pumpSerenity(tester, picker(const Color(0x80FF0000)));
    expect(_value(tester, 'Hue'), '0 degrees, red');
    expect(_value(tester, 'Brightness'), '100 percent');
    expect(find.text('Custom (red)'), findsOneWidget);
  });

  testWidgets('tap and drag set any value; the end is reported once', (
    tester,
  ) async {
    final changes = <Color>[];
    final ends = <Color>[];
    await pumpSerenity(
      tester,
      _Harness(initial: _blue, changes: changes, ends: ends),
    );
    await tester.tapAt(_at(tester, 'Brightness', 0.25));
    await tester.pump();
    expect(_value(tester, 'Brightness'), '25 percent');
    expect(ends, hasLength(1));

    final gesture = await tester.startGesture(_at(tester, 'Hue', 0.2));
    await gesture.moveTo(_at(tester, 'Hue', 0.5));
    await tester.pump();
    expect(_value(tester, 'Hue'), '180 degrees, teal');
    await gesture.moveTo(_at(tester, 'Hue', 0.5) + const Offset(0, 2));
    await gesture.moveTo(
      _track(tester, 'Hue').centerRight + const Offset(40, 0),
    );
    await gesture.up();
    await tester.pump();
    expect(_value(tester, 'Hue'), '359 degrees, red');
    expect(ends, hasLength(2));

    final cancelled = await tester.startGesture(_at(tester, 'Saturation', 0.9));
    await cancelled.moveTo(_at(tester, 'Saturation', 0.1));
    await cancelled.cancel();
    await tester.pump();
    expect(_value(tester, 'Saturation'), '10 percent');
    expect(ends, hasLength(3));
    expect(_hsv(ends.last).saturation, closeTo(0.1, 0.01));
  });

  testWidgets('disabled mid-drag: no end, and steps work again', (
    tester,
  ) async {
    final changes = <Color>[];
    var enabled = true;
    late StateSetter set;
    await pumpSerenity(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return SizedBox(
            width: 288,
            child: SerenityColorPicker(
              label: 'Color',
              value: changes.isEmpty
                  ? const HSVColor.fromAHSV(1, 100, 0.5, 0.5).toColor()
                  : changes.last,
              presets: _presets,
              labels: _labels,
              onChanged: enabled ? changes.add : null,
            ),
          );
        },
      ),
    );
    final gesture = await tester.startGesture(_at(tester, 'Saturation', 0.5));
    await gesture.moveTo(_at(tester, 'Saturation', 0.2));
    set(() => enabled = false);
    await tester.pump();
    await gesture.up();
    set(() => enabled = true);
    await tester.pump();
    final handle = tester.ensureSemantics();
    tester.semantics.increase(find.semantics.byLabel('Saturation'));
    handle.dispose();
    expect(_hsv(changes.last).saturation, closeTo(0.25, 0.01));
  });

  testWidgets('right to left: tracks start at the right', (tester) async {
    final changes = <Color>[];
    await pumpSerenity(
      tester,
      _Harness(initial: _blue, changes: changes),
      variant: GoldenVariant.rtl,
    );
    await tester.tapAt(_at(tester, 'Brightness', 0.2));
    await tester.pump();
    expect(_value(tester, 'Brightness'), '80 percent');
  });

  testWidgets('keyboard: arrows step, Home and End jump', (tester) async {
    final changes = <Color>[];
    await pumpSerenity(tester, _Harness(initial: _blue, changes: changes));
    // Eight swatches, then the hue slider.
    for (var i = 0; i < 9; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.pump();
    final ring = find.descendant(
      of: _slider('Hue'),
      matching: find.byWidgetPredicate((w) => w is FocusRing && w.focused),
    );
    expect(ring, findsOneWidget);
    final seen = <String>[];
    for (final key in [
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.end,
      LogicalKeyboardKey.home,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
      seen.add(_value(tester, 'Hue').split(' ').first);
    }
    expect(seen, ['210', '220', '210', '200', '359', '0']);
  });

  testWidgets('keyboard in right to left: arrows follow the direction', (
    tester,
  ) async {
    await pumpSerenity(
      tester,
      const _Harness(initial: _blue),
      variant: GoldenVariant.rtl,
    );
    for (var i = 0; i < 10; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(_value(tester, 'Saturation'), '50 percent');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(_value(tester, 'Saturation'), '45 percent');
  });

  testWidgets('disabled: no taps, actions or gestures', (tester) async {
    final handle = tester.ensureSemantics();
    final ends = <Color>[];
    await pumpSerenity(tester, _Harness(enabled: false, ends: ends));
    final data = _node(tester, 'Hue');
    expect(data.hasAction(SemanticsAction.increase), isFalse);
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    final sand = tester.getSemantics(find.bySemanticsLabel('Sand'));
    expect(sand.flagsCollection.isEnabled, Tristate.isFalse);
    await tester.tap(_swatch('Sand'), warnIfMissed: false);
    await tester.tapAt(_at(tester, 'Hue', 0.2));
    expect(ends, isEmpty);
    expect(find.text('Ocean'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('text scaling capped at 2x; nothing overflows', (tester) async {
    await pumpSerenity(
      tester,
      const _Harness(),
      variant: const GoldenVariant('3x', textScale: 3),
    );
    expect(tester.takeException(), isNull);
    final context = tester.element(find.text('Custom color'));
    expect(MediaQuery.textScalerOf(context).scale(1), 2);
    await expectAccessible(tester);
  });

  testWidgets('word safe at 2x on a 320 dp phone', (tester) async {
    await expectWordSafe(tester, const _Harness());
  });

  testGoldens('color picker', () => const _Harness(), file: 'color_picker');

  testGoldens(
    'color picker, custom colour and disabled',
    () => SizedBox(
      width: 288,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SerenityColorPicker(
            label: 'Guide color',
            value: const HSVColor.fromAHSV(1, 280, 0.35, 0.8).toColor(),
            presets: _presets,
            labels: _labels,
            onChanged: (_) {},
          ),
          const SizedBox(height: SerenitySpacing.l),
          SerenityColorPicker(
            label: 'Color',
            value: SerenityPresetColors.sand,
            presets: _presets.sublist(0, 4),
            labels: _labels,
            onChanged: null,
          ),
        ],
      ),
    ),
    file: 'color_picker_custom',
  );
}
