import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:serenity_time/serenity_time.dart';

import '../announce.dart';
import '../theme.dart';
import '../tokens/spacing.dart';
import 'button.dart';

/// When a [BigReadout] tells screen-reader users that its value changed
/// (UX-07, D29). Never on every keystroke, and at most once per
/// [BigReadout.throttle].
enum AnnounceChanges {
  /// Only on focus, or with the Announce button.
  off,

  /// When the app-defined [BigReadout.band] changes (behind the app setting
  /// "Announce changes").
  band,

  /// Every value that has settled ([BigReadout.settle] without a new one),
  /// for readouts that change only from the user's own input (units' result).
  always,
}

/// Display sizes of a [BigReadout]'s value: 48, 72 or 96.
enum ReadoutSize { small, medium, large }

/// A big value with its unit, in tabular figures so changing digits don't
/// jitter, scaled down to fit rather than clipped.
///
/// It is one semantics node that reads [spokenValue] ("Result, 3.107
/// miles"); never a live region. While a screen reader is on, an Announce
/// button labelled [announceLabel] reads it on demand. With
/// [announceChanges] it also announces politely when the value changes, at
/// most once per 2 s with a trailing throttle: a change inside the window is
/// announced (latest value only) when the window closes.
///
/// [decorate] wraps the value part, e.g. in a `CopyableValue`, which then
/// owns the node.
class BigReadout extends StatefulWidget {
  const BigReadout({
    super.key,
    required this.text,
    required this.spokenValue,
    required this.announceLabel,
    this.unit,
    this.size = ReadoutSize.medium,
    this.announceChanges = AnnounceChanges.off,
    this.band,
    this.settle = const Duration(milliseconds: 500),
    this.clock = const SystemClock(),
    this.decorate,
  });

  /// The value as shown ("3.107", "—").
  final String text;

  /// The unit symbol shown after it ("mi").
  final String? unit;

  /// What screen readers say: value with unit and context.
  final String spokenValue;

  /// The Announce button's label.
  final String announceLabel;
  final ReadoutSize size;
  final AnnounceChanges announceChanges;

  /// With [AnnounceChanges.band]: the current band; a change is announced.
  final Object? band;

  /// With [AnnounceChanges.always]: how long a value must stay to count.
  final Duration settle;
  final Clock clock;
  final Widget Function(BuildContext context, Widget value)? decorate;

  /// At most one change announcement per this window.
  static const throttle = Duration(seconds: 2);

  @override
  State<BigReadout> createState() => _BigReadoutState();
}

class _BigReadoutState extends State<BigReadout> {
  late final Stopwatch _since = widget.clock.stopwatch()..start();
  Duration? _lastAnnounced;
  Timer? _settle;
  Timer? _trailing;

  @override
  void didUpdateWidget(BigReadout old) {
    super.didUpdateWidget(old);
    switch (widget.announceChanges) {
      case AnnounceChanges.off:
        _settle?.cancel();
      case AnnounceChanges.band:
        if (widget.band != old.band) _request();
      case AnnounceChanges.always:
        if (widget.spokenValue != old.spokenValue) {
          _settle?.cancel();
          _settle = widget.clock.timer(widget.settle, _request);
        }
    }
  }

  /// Announces now, or when the throttle window closes.
  void _request() {
    if (_trailing != null) return;
    final last = _lastAnnounced;
    final now = _since.elapsed;
    if (last == null || now - last >= BigReadout.throttle) {
      _announce();
    } else {
      _trailing = widget.clock.timer(BigReadout.throttle - (now - last), () {
        _trailing = null;
        _announce();
      });
    }
  }

  void _announce() {
    if (!mounted) return;
    _lastAnnounced = _since.elapsed;
    unawaited(announcePolitely(context, widget.spokenValue));
  }

  @override
  void dispose() {
    _settle?.cancel();
    _trailing?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final numeric = theme.typography.numeric;
    final style = switch (widget.size) {
      ReadoutSize.small => numeric.small,
      ReadoutSize.medium => numeric.medium,
      ReadoutSize.large => numeric.large,
    };
    final unit = widget.unit;
    Widget value = Semantics(
      container: true,
      label: widget.spokenValue,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(widget.text, style: style.copyWith(color: c.onSurface)),
            if (unit != null) ...[
              const SizedBox(width: SerenitySpacing.s),
              Text(
                unit,
                style: theme.typography.title.copyWith(color: c.onSurfaceMuted),
              ),
            ],
          ],
        ),
      ),
    );
    value = widget.decorate?.call(context, value) ?? value;
    if (!MediaQuery.accessibleNavigationOf(context)) return value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        value,
        const SizedBox(height: SerenitySpacing.s),
        SerenityButton(
          label: widget.announceLabel,
          variant: SerenityButtonVariant.secondary,
          onPressed: () => announcePolitely(context, widget.spokenValue),
        ),
      ],
    );
  }
}
