import 'angles.dart';

/// A switch with two thresholds, so a value that hovers near one of them
/// doesn't flap: it turns on when the value rises above [enter] and off when
/// it falls below [exit]; in between it keeps its state. For a switch that
/// turns on when a value falls, feed it the negated value.
final class Hysteresis {
  /// [exit] must be below [enter]. The switch starts in [initial] state.
  Hysteresis({required this.enter, required this.exit, this.initial = false}) {
    checkFinite(enter, 'enter');
    checkFinite(exit, 'exit');
    if (exit >= enter) {
      throw ArgumentError.value(exit, 'exit', 'must be below enter ($enter)');
    }
    _on = initial;
  }

  /// Above this value the switch turns on.
  final double enter;

  /// Below this value the switch turns off.
  final double exit;

  /// The state before the first [update] and after [reset].
  final bool initial;

  late bool _on;

  /// Whether the switch is on.
  bool get isOn => _on;

  /// Feeds one value and returns the new state. [value] must be finite.
  bool update(double value) {
    checkFinite(value, 'value');
    if (_on) {
      if (value < exit) _on = false;
    } else if (value > enter) {
      _on = true;
    }
    return _on;
  }

  /// Back to [initial].
  void reset() => _on = initial;
}
