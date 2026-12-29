import 'hysteresis.dart';
import 'samples.dart';

/// Picks the axis a compass should read (compass F2): the back camera once
/// `|pitch|` rises above [enterBackCamera] (65°), the screen's top again once
/// it falls below [exitBackCamera] (55°). In between the axis stays as it
/// was, so a phone held near 60° doesn't flap. Starts on
/// [PointingAxis.screenTop].
final class PointingAxisSelector {
  PointingAxisSelector({this.enterBackCamera = 65, this.exitBackCamera = 55})
    : _switch = Hysteresis(enter: enterBackCamera, exit: exitBackCamera);

  final double enterBackCamera;
  final double exitBackCamera;
  final Hysteresis _switch;

  /// The axis picked by the last [select] ([PointingAxis.screenTop] before
  /// the first).
  PointingAxis get axis =>
      _switch.isOn ? PointingAxis.backCamera : PointingAxis.screenTop;

  /// Feeds one heading sample and returns the axis to read; the heading
  /// itself is `h.along(axis)`.
  PointingAxis select(Heading h) {
    _switch.update(h.pitch.abs());
    return axis;
  }

  /// Back to [PointingAxis.screenTop], e.g. when the sensor restarts.
  void reset() => _switch.reset();
}
