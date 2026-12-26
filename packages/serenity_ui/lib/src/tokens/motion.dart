import 'package:flutter/widgets.dart';

/// Animation durations and the one curve. Every animation reads its
/// duration through [of], which gives zero when the user asked the system to
/// reduce motion.
abstract final class SerenityMotion {
  static const short = Duration(milliseconds: 100);
  static const medium = Duration(milliseconds: 200);
  static const long = Duration(milliseconds: 300);

  /// Fast start, gentle stop.
  static const Curve standard = Cubic(0.2, 0, 0, 1);

  /// [duration], or [Duration.zero] when animations are disabled.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}
