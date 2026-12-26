import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/spacing.dart';
import 'pressable.dart';

/// One choice of a [SegmentedControl].
@immutable
class SegmentOption<T> {
  const SegmentOption(this.value, this.label);

  final T value;
  final String label;
}

/// A choice of 2 or 3 options (UX-05, D28, D33). Shown as segments while
/// every label fits on one line at the current width and text scale
/// (measured), otherwise as a vertical list of radio rows, so nothing is
/// clipped at 2× text or in long translations. More than 3 options use
/// chips or a sheet instead.
class SegmentedControl<T> extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.semanticLabel,
    required this.options,
    required this.value,
    required this.onChanged,
  }) : assert(options.length >= 2 && options.length <= 3, '2 or 3 options');

  /// The question the options answer, for screen readers ("Precision").
  final String semanticLabel;
  final List<SegmentOption<T>> options;
  final T value;

  /// Null disables every option.
  final ValueChanged<T>? onChanged;

  /// Horizontal padding inside each segment.
  static const double segmentPadding = SerenitySpacing.s;

  /// Whether every label fits on one line in a segment of [maxWidth] / n.
  static bool fits(BuildContext context, List<String> labels, double maxWidth) {
    final style = SerenityTheme.of(context).typography.label;
    final scaler = MediaQuery.textScalerOf(context);
    final available = maxWidth / labels.length - 2 * segmentPadding - 2;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      if (width > available) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: semanticLabel,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final labels = [for (final o in options) o.label];
        return fits(context, labels, constraints.maxWidth)
            ? _segments(context)
            : _radios(context);
      },
    ),
  );

  Widget _segments(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surfaceVariant,
        borderRadius: BorderRadius.circular(SerenityRadius.m),
        border: Border.all(color: c.outline),
      ),
      child: Row(
        children: [
          for (final o in options)
            Expanded(
              child: PressableFeedback(
                onTap: onChanged == null ? null : () => onChanged!(o.value),
                semanticLabel: o.label,
                selected: o.value == value,
                inMutuallyExclusiveGroup: true,
                builder: (context, state) {
                  final on = o.value == value;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      color: on ? c.primary : null,
                      borderRadius: BorderRadius.circular(SerenityRadius.m),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: segmentPadding,
                      ),
                      child: Center(
                        heightFactor: 1,
                        child: Text(
                          o.label,
                          maxLines: 1,
                          style: theme.typography.label.copyWith(
                            color: !state.enabled
                                ? c.onSurfaceMuted
                                : (on ? c.onPrimary : c.onSurface),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _radios(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final o in options)
        SerenityRadioRow(
          label: o.label,
          checked: o.value == value,
          onTap: onChanged == null ? null : () => onChanged!(o.value),
        ),
    ],
  );
}

/// One radio row: a circle (filled when [checked], so state isn't colour
/// alone) and a label that wraps freely. Used by [SegmentedControl]'s
/// fallback and by choice sheets.
class SerenityRadioRow extends StatelessWidget {
  const SerenityRadioRow({
    super.key,
    required this.label,
    required this.checked,
    required this.onTap,
  });

  final String label;
  final bool checked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    return PressableFeedback(
      onTap: onTap,
      semanticLabel: label,
      checked: checked,
      inMutuallyExclusiveGroup: true,
      builder: (context, state) {
        final ink = state.enabled ? c.primary : c.onSurfaceMuted;
        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SerenitySpacing.s,
            vertical: SerenitySpacing.s,
          ),
          child: Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: ink, width: SerenityStroke.regular),
                ),
                alignment: Alignment.center,
                child: checked
                    ? Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ink,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: SerenitySpacing.m),
              Expanded(
                child: Text(
                  label,
                  style: theme.typography.body.copyWith(
                    color: state.enabled ? c.onSurface : c.onSurfaceMuted,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
