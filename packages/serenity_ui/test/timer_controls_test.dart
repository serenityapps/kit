import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_time/serenity_time.dart' show Clock;
import 'package:serenity_ui/serenity_ui.dart';

String _left(Duration d) => '${d.inSeconds} seconds left';

const _labels = TransportLabels(
  start: 'Start',
  pause: 'Pause',
  resume: 'Resume',
  stop: 'Stop',
  skip: 'Skip to next',
  back: 'Back to start',
);

/// Seconds in 0.5 s steps, the way breathe's pattern editor shows them.
String _seconds(int ms) {
  final s = ms / 1000;
  return '${s == s.roundToDouble() ? s.toInt() : s} s';
}

class _Harness extends StatefulWidget {
  const _Harness({
    this.initial = 4000,
    this.max = 20000,
    this.step = 500,
    this.spoken = true,
    this.clock,
    this.onValue,
  });

  final int initial;
  final int max;
  final int step;
  final bool spoken;
  final Clock? clock;
  final ValueChanged<int>? onValue;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late int value = widget.initial;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 288,
    child: Stepper(
      label: 'In',
      value: value,
      max: widget.max,
      step: widget.step,
      valueText: _seconds,
      spokenValue: widget.spoken
          ? (v) => '${_seconds(v).replaceAll(' s', '')} seconds'
          : null,
      decreaseLabel: 'Decrease In',
      increaseLabel: 'Increase In',
      clock: widget.clock ?? FakeClock(),
      onChanged: (v) {
        widget.onValue?.call(v);
        setState(() => value = v);
      },
    ),
  );
}

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is SerenityIconButton && w.label == label);

/// The value the stepper labelled 'In' reads to screen readers.
String _value(WidgetTester tester) {
  final handle = tester.ensureSemantics();
  final value = tester.getSemantics(find.bySemanticsLabel('In')).value;
  handle.dispose();
  return value;
}

bool _enabled(WidgetTester tester, String label) =>
    tester.widget<SerenityIconButton>(_button(label)).onPressed != null;

void main() {
  group('TimerReadout', () {
    test('format rounds up to whole seconds, h:mm:ss from one hour', () {
      String f(Duration d, {bool hours = false}) =>
          TimerReadout.format(d, showHours: hours);
      expect(f(Duration.zero), '0:00');
      expect(f(const Duration(milliseconds: -400)), '0:00');
      expect(f(const Duration(microseconds: 1)), '0:01');
      expect(f(const Duration(milliseconds: 300)), '0:01');
      expect(f(const Duration(seconds: 12)), '0:12');
      expect(f(const Duration(seconds: 59, milliseconds: 1)), '1:00');
      expect(f(const Duration(seconds: 61)), '1:01');
      expect(f(const Duration(minutes: 59, seconds: 59)), '59:59');
      expect(f(const Duration(hours: 1)), '1:00:00');
      expect(f(const Duration(hours: 1, minutes: 2, seconds: 5)), '1:02:05');
      expect(f(const Duration(hours: 12, seconds: 9)), '12:00:09');
      expect(f(const Duration(seconds: 65), hours: true), '0:01:05');
      expect(
        TimerReadout.wholeSeconds(const Duration(milliseconds: 11001)),
        const Duration(seconds: 12),
      );
      expect(
        TimerReadout.wholeSeconds(const Duration(seconds: -3)),
        Duration.zero,
      );
    });

    testWidgets('one plain node reading the rounded time, never live', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      Duration? spokenFor;
      await pumpSerenity(
        tester,
        TimerReadout(
          remaining: const Duration(milliseconds: 11200),
          spokenLabel: (d) {
            spokenFor = d;
            return _left(d);
          },
        ),
      );
      expect(spokenFor, const Duration(seconds: 12));
      expect(find.text('0:12'), findsOneWidget);
      final node = tester.getSemantics(
        find.bySemanticsLabel('12 seconds left'),
      );
      expect(node.flagsCollection.isLiveRegion, isFalse);
      expect(node.flagsCollection.isButton, isFalse);
      final text = tester.widget<Text>(find.text('0:12'));
      expect(
        text.style!.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(text.style!.fontSize, 96);
      await expectAccessible(tester);
      handle.dispose();
    });

    testWidgets('sizes, colour and hours', (tester) async {
      const color = Color(0xFF123456);
      await pumpSerenity(
        tester,
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TimerReadout(
              remaining: Duration(seconds: 5),
              spokenLabel: _left,
              size: ReadoutSize.small,
              color: color,
            ),
            TimerReadout(
              remaining: Duration(seconds: 5),
              spokenLabel: _left,
              size: ReadoutSize.medium,
              showHours: true,
            ),
          ],
        ),
      );
      final small = tester.widget<Text>(find.text('0:05'));
      expect(small.style!.fontSize, 48);
      expect(small.style!.color, color);
      expect(tester.widget<Text>(find.text('0:00:05')).style!.fontSize, 72);
    });

    testWidgets('scales down to fit its box instead of clipping', (
      tester,
    ) async {
      await pumpSerenity(
        tester,
        const SizedBox(
          width: 120,
          child: TimerReadout(
            remaining: Duration(hours: 10, minutes: 59, seconds: 59),
            spokenLabel: _left,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(FittedBox)).width,
        lessThanOrEqualTo(120),
      );
      expect(
        tester.getSize(find.text('10:59:59')).width,
        greaterThan(120),
        reason: 'laid out at full size, then scaled down',
      );
    });

    testWidgets('follows text scaling up to 2x only', (tester) async {
      await pumpSerenity(
        tester,
        TimerReadout(
          remaining: const Duration(seconds: 5),
          spokenLabel: (d) => 'five',
        ),
        variant: const GoldenVariant('3x', textScale: 3),
      );
      final context = tester.element(find.text('0:05'));
      expect(MediaQuery.textScalerOf(context).scale(1), 2);
    });

    testWidgets('with onTap it is a button', (tester) async {
      var taps = 0;
      await pumpSerenity(
        tester,
        TimerReadout(
          remaining: const Duration(minutes: 25),
          spokenLabel: (d) => '25 minutes left in Focus',
          onTap: () => taps++,
          onTapHint: 'change duration',
        ),
      );
      final handle = tester.ensureSemantics();
      final node = tester.getSemantics(
        find.bySemanticsLabel('25 minutes left in Focus'),
      );
      expect(node.flagsCollection.isButton, isTrue);
      await tester.tap(find.text('25:00'));
      expect(taps, 1);
      await expectAccessible(tester);
      handle.dispose();
    });
  });

  group('TransportControls', () {
    Widget controls(
      TransportState state, {
      List<String>? log,
      bool all = true,
    }) => TransportControls(
      state: state,
      labels: _labels,
      onPlay: () => log?.add('play'),
      onPause: () => log?.add('pause'),
      onStop: () => log?.add('stop'),
      onBack: all ? () => log?.add('back') : null,
      onSkip: all ? () => log?.add('skip') : null,
    );

    testWidgets('stopped: Start, the others disabled', (tester) async {
      final log = <String>[];
      await pumpSerenity(tester, controls(TransportState.stopped, log: log));
      expect(_enabled(tester, 'Start'), isTrue);
      for (final label in ['Stop', 'Back to start', 'Skip to next']) {
        expect(_enabled(tester, label), isFalse, reason: label);
      }
      await tester.tap(_button('Start'));
      expect(log, ['play']);
      await expectAccessible(tester);
    });

    testWidgets('running: Pause, Stop, Back and Skip', (tester) async {
      final log = <String>[];
      await pumpSerenity(tester, controls(TransportState.running, log: log));
      for (final label in ['Pause', 'Stop', 'Back to start', 'Skip to next']) {
        await tester.tap(_button(label));
      }
      expect(log, ['pause', 'stop', 'back', 'skip']);
      expect(
        tester.widget<SerenityIconButton>(_button('Pause')).prominent,
        isTrue,
      );
      expect(
        tester.getSize(_button('Pause')),
        const Size.square(SerenityIconButton.prominentDimension),
      );
      await expectAccessible(tester);
    });

    testWidgets('paused: Resume plays', (tester) async {
      final log = <String>[];
      await pumpSerenity(tester, controls(TransportState.paused, log: log));
      await tester.tap(_button('Resume'));
      expect(log, ['play']);
    });

    test('labels hold their texts', () {
      final words = [
        'Iniciar',
        'Pausar',
        'Retomar',
        'Parar',
        'Pular',
        'Voltar',
      ];
      final labels = TransportLabels(
        start: words[0],
        pause: words[1],
        resume: words[2],
        stop: words[3],
        skip: words[4],
        back: words[5],
      );
      expect([
        labels.start,
        labels.pause,
        labels.resume,
        labels.stop,
        labels.skip,
        labels.back,
      ], words);
    });

    testWidgets('only the controls with a callback show', (tester) async {
      await pumpSerenity(tester, controls(TransportState.running, all: false));
      expect(_button('Stop'), findsOneWidget);
      expect(_button('Back to start'), findsNothing);
      expect(_button('Skip to next'), findsNothing);
    });

    testWidgets('keeps left-to-right order in right-to-left', (tester) async {
      await pumpSerenity(
        tester,
        controls(TransportState.running),
        variant: GoldenVariant.rtl,
      );
      final xs = [
        'Stop',
        'Back to start',
        'Pause',
        'Skip to next',
      ].map((l) => tester.getCenter(_button(l)).dx).toList();
      expect(xs, orderedEquals([...xs]..sort()));
    });

    testWidgets('main icon cross-fades, at once with reduce motion', (
      tester,
    ) async {
      await pumpSerenity(tester, controls(TransportState.running));
      await pumpSerenity(tester, controls(TransportState.paused));
      await tester.pump(const Duration(milliseconds: 50));
      expect(_button('Pause'), findsOneWidget);
      expect(_button('Resume'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(_button('Pause'), findsNothing);

      setAccessibility(tester, reduceMotion: true);
      await pumpSerenity(tester, controls(TransportState.running));
      await tester.pump();
      expect(_button('Resume'), findsNothing);
      expect(_button('Pause'), findsOneWidget);
    });
  });

  group('SerenityIconButton', () {
    testWidgets('a disabled prominent button is muted', (tester) async {
      await pumpSerenity(
        tester,
        const SerenityIconButton(
          icon: SerenityIcons.play,
          label: 'Start',
          prominent: true,
          onPressed: null,
        ),
      );
      final theme = SerenityThemeData.resolve(
        brightness: Brightness.light,
        highContrast: false,
      );
      final icon = tester.widget<Icon>(find.byIcon(SerenityIcons.play));
      expect(icon.color, theme.colors.onSurfaceMuted);
    });
  });

  group('Stepper', () {
    testWidgets('+ and - step, each disabled at its bound', (tester) async {
      await pumpSerenity(tester, const _Harness(initial: 500, max: 1000));
      expect(_value(tester), '0.5 seconds');
      await tester.tap(_button('Decrease In'));
      await tester.pump();
      expect(_value(tester), '0 seconds');
      expect(_enabled(tester, 'Decrease In'), isFalse);
      await tester.tap(_button('Increase In'));
      await tester.tap(_button('Increase In'));
      await tester.pump();
      expect(_value(tester), '1 seconds');
      expect(_enabled(tester, 'Increase In'), isFalse);
      await expectAccessible(tester);
    });

    testWidgets('one adjustable node with value, increase and decrease', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpSerenity(tester, const _Harness(initial: 5500));
      final finder = find.bySemanticsLabel('In');
      var node = tester.getSemantics(finder);
      expect(node.value, '5.5 seconds');
      expect(node.increasedValue, '6 seconds');
      expect(node.decreasedValue, '5 seconds');
      final node2 = find.semantics.byLabel('In');
      tester.semantics.increase(node2);
      await tester.pump();
      node = tester.getSemantics(finder);
      expect(node.value, '6 seconds');
      tester.semantics.decrease(node2);
      await tester.pump();
      tester.semantics.decrease(node2);
      await tester.pump();
      expect(tester.getSemantics(finder).value, '5 seconds');
      expect(find.bySemanticsLabel('Increase In'), findsOneWidget);
      expect(find.bySemanticsLabel('Decrease In'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('no actions past a bound; valueText spoken by default', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpSerenity(
        tester,
        const _Harness(initial: 0, max: 0, spoken: false),
      );
      final node = tester.getSemantics(find.bySemanticsLabel('In'));
      expect(node.value, '0 s');
      expect(node.increasedValue, isEmpty);
      expect(node.decreasedValue, isEmpty);
      expect(
        node.getSemanticsData().hasAction(SemanticsAction.increase),
        isFalse,
      );
      expect(
        node.getSemanticsData().hasAction(SemanticsAction.decrease),
        isFalse,
      );
      handle.dispose();
    });

    testWidgets('hold repeats on the clock, faster later, stops on release', (
      tester,
    ) async {
      final clock = FakeClock();
      final values = <int>[];
      await pumpSerenity(
        tester,
        _Harness(
          initial: 0,
          max: 100,
          step: 1,
          clock: clock,
          onValue: values.add,
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(_button('Increase In')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
      expect(values, [1], reason: 'the long press steps once');
      clock.elapse(Stepper.repeatInterval);
      expect(values.last, 2);
      clock.elapse(Stepper.repeatInterval * (Stepper.repeatsBeforeFast - 1));
      expect(values.last, 1 + Stepper.repeatsBeforeFast);
      clock.elapse(Stepper.fastRepeatInterval * 2);
      expect(values.last, 3 + Stepper.repeatsBeforeFast);
      await gesture.up();
      await tester.pump();
      final last = values.last;
      clock.elapse(const Duration(seconds: 5));
      expect(values.last, last);
      expect(clock.pendingTimers, 0);
    });

    testWidgets('hold stops at the bound and on pointer cancel', (
      tester,
    ) async {
      final clock = FakeClock();
      final values = <int>[];
      await pumpSerenity(
        tester,
        _Harness(
          initial: 2,
          max: 5,
          step: 1,
          clock: clock,
          onValue: values.add,
        ),
      );
      var gesture = await tester.startGesture(
        tester.getCenter(_button('Increase In')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
      clock.elapse(const Duration(seconds: 2));
      expect(values, [3, 4, 5]);
      expect(clock.pendingTimers, 0);
      await gesture.up();
      await tester.pump();

      gesture = await tester.startGesture(
        tester.getCenter(_button('Decrease In')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
      clock.elapse(Stepper.repeatInterval);
      expect(values.sublist(3), [4, 3]);
      await gesture.cancel();
      await tester.pump();
      clock.elapse(const Duration(seconds: 2));
      expect(values.sublist(3), [4, 3]);
      expect(clock.pendingTimers, 0);
    });

    testWidgets('a hold one step from the bound does not repeat', (
      tester,
    ) async {
      final clock = FakeClock();
      final values = <int>[];
      await pumpSerenity(
        tester,
        _Harness(
          initial: 4,
          max: 5,
          step: 1,
          clock: clock,
          onValue: values.add,
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(_button('Increase In')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
      expect(values, [5]);
      expect(clock.pendingTimers, 0);
      await gesture.up();
    });

    testWidgets('the repeat ends when disabled or removed', (tester) async {
      final clock = FakeClock();
      final values = <int>[];
      Widget harness({required bool enabled}) => Stepper(
        label: 'Rounds',
        value: values.isEmpty ? 1 : values.last,
        max: 99,
        valueText: (v) => '$v',
        decreaseLabel: 'Fewer rounds',
        increaseLabel: 'More rounds',
        clock: clock,
        onChanged: enabled ? values.add : null,
      );
      await pumpSerenity(tester, harness(enabled: true));
      final gesture = await tester.startGesture(
        tester.getCenter(_button('More rounds')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
      clock.elapse(Stepper.repeatInterval);
      // The parent never rebuilt with the new value: steps still go on from
      // the last one.
      expect(values, [2, 3]);
      await pumpSerenity(tester, harness(enabled: false));
      expect(clock.pendingTimers, 0);
      expect(_enabled(tester, 'More rounds'), isFalse);
      expect(_enabled(tester, 'Fewer rounds'), isFalse);
      await gesture.up();

      await pumpSerenity(tester, harness(enabled: true));
      final again = await tester.startGesture(
        tester.getCenter(_button('More rounds')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
      expect(clock.pendingTimers, 1);
      await pumpSerenity(tester, const SizedBox());
      expect(clock.pendingTimers, 0);
      await again.up();
    });

    testWidgets('long press shows the label as a tooltip', (tester) async {
      await pumpSerenity(tester, const _Harness());
      final gesture = await tester.startGesture(
        tester.getCenter(_button('Increase In')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
      expect(find.text('Increase In'), findsOneWidget);
      await gesture.up();
      await tester.pump();
      expect(find.text('Increase In'), findsNothing);
    });
  });

  testGoldens(
    'timer readout',
    () => const SizedBox(
      width: 288,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TimerReadout(remaining: Duration(seconds: 12), spokenLabel: _left),
          TimerReadout(
            remaining: Duration(minutes: 4),
            spokenLabel: _left,
            size: ReadoutSize.medium,
          ),
          TimerReadout(
            remaining: Duration(hours: 1, minutes: 2, seconds: 5),
            spokenLabel: _left,
            size: ReadoutSize.small,
          ),
          SizedBox(
            width: 120,
            child: TimerReadout(
              remaining: Duration(hours: 10, minutes: 59, seconds: 59),
              spokenLabel: _left,
            ),
          ),
        ],
      ),
    ),
    file: 'timer_readout',
  );

  testGoldens(
    'transport controls',
    () => SizedBox(
      width: 288,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TransportControls(
            state: TransportState.stopped,
            labels: _labels,
            onPlay: () {},
            onPause: () {},
            onStop: () {},
          ),
          const SizedBox(height: SerenitySpacing.m),
          TransportControls(
            state: TransportState.running,
            labels: _labels,
            onPlay: () {},
            onPause: () {},
            onStop: () {},
            onBack: () {},
            onSkip: () {},
          ),
          const SizedBox(height: SerenitySpacing.m),
          TransportControls(
            state: TransportState.paused,
            labels: _labels,
            onPlay: () {},
            onPause: () {},
            onStop: () {},
          ),
        ],
      ),
    ),
    file: 'transport_controls',
  );

  testGoldens(
    'stepper',
    () => SizedBox(
      width: 288,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stepper(
            label: 'In',
            value: 5500,
            max: 20000,
            step: 500,
            valueText: _seconds,
            decreaseLabel: 'Decrease In',
            increaseLabel: 'Increase In',
            onChanged: (_) {},
          ),
          Stepper(
            label: 'Hold',
            value: 0,
            max: 20000,
            step: 500,
            valueText: _seconds,
            decreaseLabel: 'Decrease Hold',
            increaseLabel: 'Increase Hold',
            onChanged: (_) {},
          ),
          Stepper(
            label: 'Cycles',
            value: 200,
            min: 1,
            max: 200,
            valueText: (v) => '$v',
            decreaseLabel: 'Fewer cycles',
            increaseLabel: 'More cycles',
            onChanged: (_) {},
          ),
          Stepper(
            label: 'Long break after',
            value: 4,
            min: 1,
            max: 12,
            valueText: (v) => '$v',
            decreaseLabel: 'Fewer blocks',
            increaseLabel: 'More blocks',
            onChanged: null,
          ),
        ],
      ),
    ),
    file: 'stepper',
  );
}
