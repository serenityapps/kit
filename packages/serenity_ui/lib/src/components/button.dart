import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/spacing.dart';
import 'pressable.dart';

enum SerenityButtonVariant { primary, secondary }

/// Accessible button with a 48 x 48 minimum target and a visible focus ring.
/// Disabled when [onPressed] is null: drawn in muted colours (never
/// `Opacity`, G14) and announced as disabled.
class SerenityButton extends StatelessWidget {
  const SerenityButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = SerenityButtonVariant.primary,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final SerenityButtonVariant variant;

  /// Overrides [label] for screen readers when the visible text is not enough.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final primary = variant == SerenityButtonVariant.primary;
    return PressableFeedback(
      onTap: onPressed,
      semanticLabel: semanticLabel ?? label,
      overlayColor: (primary ? c.onPrimary : c.primary).withValues(alpha: 0.16),
      builder: (context, state) {
        final Color background;
        final Color foreground;
        final Color border;
        if (!state.enabled) {
          background = c.surfaceVariant;
          foreground = c.onSurfaceMuted;
          border = c.surfaceVariant;
        } else if (primary) {
          background = c.primary;
          foreground = c.onPrimary;
          border = c.primary;
        } else {
          background = c.surface;
          foreground = c.primary;
          border = c.outline;
        }
        return DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(SerenityRadius.m),
            border: Border.all(color: border),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: SerenitySpacing.l,
              vertical: SerenitySpacing.s,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: theme.typography.label.copyWith(color: foreground),
              ),
            ),
          ),
        );
      },
    );
  }
}
