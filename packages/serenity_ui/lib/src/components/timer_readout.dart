import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'big_readout.dart' show ReadoutSize;
import 'pressable.dart';

/// The time left on a timer as a giant `m:ss` (or `h:mm:ss` from one hour
/// on), in tabular figures so the digits don't jitter as they change, scaled
/// down to fit its box rather than clipped (PLATFORM §5, W5).
///
/// The time is rounded up to whole seconds, the way a countdown reads: 0.3 s
/// left shows `0:01`, and `0:00` only at the end.
///
/// It is one semantics node that reads [spokenLabel] for the rounded time
/// ("12 seconds left"; apps add context, "12 seconds left in Work, round 3
/// of 8"); never a live region, so it is read on focus and never every
/// second (UX-07). Core's `CoreLocalizations.spokenTimeLeft` gives the
/// localized default.
///
/// With [onTap] (focus-timer: tap the readout when stopped to pick a
/// duration) it is a button with [onTapHint].
class TimerReadout extends StatelessWidget {
  const TimerReadout({
    super.key,
    required this.remaining,
    required this.spokenLabel,
    this.size = ReadoutSize.large,
    this.showHours = false,
    this.color,
    this.onTap,
    this.onTapHint,
  });

  /// Time left; negative counts as zero.
  final Duration remaining;

  /// What screen readers say for the time left, already rounded up to whole
  /// seconds as shown.
  final String Function(Duration remaining) spokenLabel;
  final ReadoutSize size;

  /// Always `h:mm:ss`, also under one hour (a sleep timer set in hours).
  final bool showHours;

  /// The digits' colour; `onSurface` when null.
  final Color? color;
  final VoidCallback? onTap;
  final String? onTapHint;

  /// The most text scaling the digits follow; past it they only fill their
  /// box.
  static const maxTextScale = 2.0;

  /// [remaining] rounded up to whole seconds, never negative.
  static Duration wholeSeconds(Duration remaining) {
    final micros = remaining.inMicroseconds;
    if (micros <= 0) return Duration.zero;
    return Duration(
      seconds:
          (micros + Duration.microsecondsPerSecond - 1) ~/
          Duration.microsecondsPerSecond,
    );
  }

  /// `m:ss`, or `h:mm:ss` from one hour on or with [showHours]; rounded up
  /// to whole seconds.
  static String format(Duration remaining, {bool showHours = false}) {
    final total = wholeSeconds(remaining).inSeconds;
    final h = total ~/ 3600;
    final m = total ~/ 60 % 60;
    final s = (total % 60).toString().padLeft(2, '0');
    if (h > 0 || showHours) return '$h:${m.toString().padLeft(2, '0')}:$s';
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final numeric = theme.typography.numeric;
    final style = switch (size) {
      ReadoutSize.small => numeric.small,
      ReadoutSize.medium => numeric.medium,
      ReadoutSize.large => numeric.large,
    };
    final rounded = wholeSeconds(remaining);
    final spoken = spokenLabel(rounded);
    final digits = MediaQuery.withClampedTextScaling(
      maxScaleFactor: maxTextScale,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          format(rounded, showHours: showHours),
          maxLines: 1,
          softWrap: false,
          style: style.copyWith(color: color ?? theme.colors.onSurface),
        ),
      ),
    );
    final onTap = this.onTap;
    if (onTap == null) {
      return Semantics(
        container: true,
        label: spoken,
        excludeSemantics: true,
        child: digits,
      );
    }
    return PressableFeedback(
      onTap: onTap,
      onTapHint: onTapHint,
      semanticLabel: spoken,
      builder: (context, state) => digits,
    );
  }
}
