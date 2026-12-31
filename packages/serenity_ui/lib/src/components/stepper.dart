import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:serenity_time/serenity_time.dart';

import '../theme.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'icon_button.dart';
import 'word_safe_text.dart';

/// A whole-number value with − and + buttons (PLATFORM §5, W5): rounds,
/// cycles, or a duration in milliseconds in 500 ms steps (breathe's pattern
/// editor, where a hold may be 0). Integers keep 0.5 s steps exact.
///
/// Holding a button repeats the step: the first repeat comes with the long
/// press, then one every [repeatInterval], and every [fastRepeatInterval]
/// after [repeatsBeforeFast] repeats; it stops on release and at [min] or
/// [max]. The repeat runs on [clock], so tests drive it with a `FakeClock`.
///
/// The label and value are one semantics node with the value, and increase
/// and decrease actions (swipe up or down with a screen reader); the
/// buttons are separate labelled 48 × 48 targets ([decreaseLabel],
/// [increaseLabel]), each disabled at its bound.
///
/// The label sits beside the buttons while every word of it fits there next
/// to the widest value. When one doesn't (a long word at 2× text on a
/// 320 dp phone: "Inspirar", "Sostener"), the label goes on its own line
/// above the − value + row, which keeps to the end; the label never breaks
/// inside a word. Steppers shown together pass each other's labels as
/// [siblingLabels], so they all switch together and their rows line up.
class Stepper extends StatefulWidget {
  const Stepper({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.valueText,
    required this.decreaseLabel,
    required this.increaseLabel,
    this.min = 0,
    required this.max,
    this.step = 1,
    this.spokenValue,
    this.siblingLabels = const [],
    this.clock = const SystemClock(),
  }) : assert(min <= max),
       assert(step > 0);

  /// What the value is ("In", "Rounds").
  final String label;
  final int value;

  /// Null disables the whole control.
  final ValueChanged<int>? onChanged;

  /// The value as shown ("5.5 s", "12").
  final String Function(int value) valueText;

  /// What screen readers say for a value ("5.5 seconds"); [valueText] when
  /// null.
  final String Function(int value)? spokenValue;

  /// The − button's label ("Decrease In").
  final String decreaseLabel;

  /// The + button's label ("Increase In").
  final String increaseLabel;
  final int min;
  final int max;
  final int step;

  /// The labels of the steppers shown with this one (a pattern editor's
  /// rows): when one of their words doesn't fit beside the buttons, this
  /// label goes above its buttons too.
  final List<String> siblingLabels;
  final Clock clock;

  /// The most values measured to find the widest; a longer range measures
  /// only [min] and [max], so the layout never flips as the value changes.
  static const measuredValues = 400;

  static const repeatInterval = Duration(milliseconds: 150);
  static const fastRepeatInterval = Duration(milliseconds: 60);
  static const repeatsBeforeFast = 8;

  @override
  State<Stepper> createState() => _StepperState();
}

class _StepperState extends State<Stepper> {
  Timer? _repeat;
  int _repeats = 0;

  /// The value the next step starts from: the parent may not have rebuilt
  /// between two repeats.
  late int _value = widget.value;

  @override
  void didUpdateWidget(Stepper old) {
    super.didUpdateWidget(old);
    _value = widget.value;
    if (widget.onChanged == null) _stop();
  }

  int? _next(int direction) {
    if (widget.onChanged == null) return null;
    final next = (_value + direction * widget.step).clamp(
      widget.min,
      widget.max,
    );
    return next == _value ? null : next;
  }

  /// Steps once; false when the bound is reached.
  bool _stepBy(int direction) {
    final next = _next(direction);
    if (next == null) return false;
    _value = next;
    widget.onChanged!(next);
    return _next(direction) != null;
  }

  void _startRepeat(int direction) {
    _stop();
    if (!_stepBy(direction)) return;
    _schedule(direction, Stepper.repeatInterval);
  }

  void _schedule(int direction, Duration interval) {
    _repeat = widget.clock.periodic(interval, (timer) {
      if (!_stepBy(direction)) {
        _stop();
        return;
      }
      _repeats++;
      if (_repeats == Stepper.repeatsBeforeFast) {
        timer.cancel();
        _schedule(direction, Stepper.fastRepeatInterval);
      }
    });
  }

  void _stop() {
    _repeat?.cancel();
    _repeat = null;
    _repeats = 0;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  Widget _button(int direction, IconData icon, String label) {
    final enabled = _next(direction) != null;
    return Listener(
      onPointerUp: (_) => _stop(),
      onPointerCancel: (_) => _stop(),
      child: SerenityIconButton(
        icon: icon,
        label: label,
        onPressed: enabled ? () => _stepBy(direction) : null,
        onLongPress: enabled ? () => _startRepeat(direction) : null,
      ),
    );
  }

  /// Whether every word of every label fits beside the buttons and the
  /// widest value in [width].
  bool _labelsFit(
    BuildContext context,
    double width,
    TextStyle labelStyle,
    TextStyle valueStyle,
  ) {
    final w = widget;
    final count = (w.max - w.min) ~/ w.step + 1;
    final values = count <= Stepper.measuredValues
        ? [for (var i = 0; i < count; i++) w.min + i * w.step]
        : [w.min, w.max];
    var widestValue = 0.0;
    for (final v in values) {
      final drawn = lineWidth(context, w.valueText(v), valueStyle);
      if (drawn > widestValue) widestValue = drawn;
    }
    final room =
        width - SerenitySpacing.s - 2 * serenityMinTouchTarget - widestValue;
    return widestWord(context, [w.label, ...w.siblingLabels], labelStyle) <=
        room;
  }

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final enabled = widget.onChanged != null;
    final spoken = widget.spokenValue ?? widget.valueText;
    final up = _next(1);
    final down = _next(-1);
    final labelStyle = theme.typography.label.copyWith(
      color: enabled ? c.onSurface : c.onSurfaceMuted,
    );
    final valueStyle = theme.typography.title.copyWith(
      color: enabled ? c.onSurface : c.onSurfaceMuted,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Widget hidden(int v) => Visibility(
      visible: false,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: Text(widget.valueText(v), style: valueStyle),
    );
    Widget label(Widget text) => Semantics(
      container: true,
      label: widget.label,
      value: spoken(widget.value),
      increasedValue: up == null ? null : spoken(up),
      decreasedValue: down == null ? null : spoken(down),
      onIncrease: up == null ? null : () => _stepBy(1),
      onDecrease: down == null ? null : () => _stepBy(-1),
      excludeSemantics: true,
      child: text,
    );
    // Read by the label's node. Wide enough for the widest of min, max and
    // the value, so the buttons don't move as the value changes.
    final value = ExcludeSemantics(
      child: Stack(
        alignment: Alignment.center,
        children: [
          hidden(widget.min),
          hidden(widget.max),
          Text(widget.valueText(widget.value), style: valueStyle),
        ],
      ),
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 2,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final minus = _button(-1, SerenityIcons.minus, widget.decreaseLabel);
          final plus = _button(1, SerenityIcons.plus, widget.increaseLabel);
          if (_labelsFit(
            context,
            constraints.maxWidth,
            labelStyle,
            valueStyle,
          )) {
            return Row(
              children: [
                Expanded(child: label(Text(widget.label, style: labelStyle))),
                const SizedBox(width: SerenitySpacing.s),
                minus,
                value,
                plus,
              ],
            );
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              label(WordSafeText(widget.label, style: labelStyle)),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  minus,
                  // Scaled down only when even the row alone is too narrow.
                  Flexible(
                    child: FittedBox(fit: BoxFit.scaleDown, child: value),
                  ),
                  plus,
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
