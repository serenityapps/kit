import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:serenity_time/serenity_time.dart';

import '../theme.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'icon_button.dart';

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
  final Clock clock;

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

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final enabled = widget.onChanged != null;
    final spoken = widget.spokenValue ?? widget.valueText;
    final up = _next(1);
    final down = _next(-1);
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
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 2,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              label: widget.label,
              value: spoken(widget.value),
              increasedValue: up == null ? null : spoken(up),
              decreasedValue: down == null ? null : spoken(down),
              onIncrease: up == null ? null : () => _stepBy(1),
              onDecrease: down == null ? null : () => _stepBy(-1),
              excludeSemantics: true,
              child: Text(
                widget.label,
                style: theme.typography.label.copyWith(
                  color: enabled ? c.onSurface : c.onSurfaceMuted,
                ),
              ),
            ),
          ),
          const SizedBox(width: SerenitySpacing.s),
          _button(-1, SerenityIcons.minus, widget.decreaseLabel),
          // Read by the label's node. Wide enough for the widest of min, max
          // and the value, so the buttons don't move as the value changes.
          ExcludeSemantics(
            child: Stack(
              alignment: Alignment.center,
              children: [
                hidden(widget.min),
                hidden(widget.max),
                Text(widget.valueText(widget.value), style: valueStyle),
              ],
            ),
          ),
          _button(1, SerenityIcons.plus, widget.increaseLabel),
        ],
      ),
    );
  }
}
