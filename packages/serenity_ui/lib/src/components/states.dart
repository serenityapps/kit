import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'button.dart';

/// Nothing to show yet, said in one sentence, with an optional way forward
/// ("No unit matches "fathom".", "Clear search").
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.icon = SerenityIcons.searchX,
  }) : assert(
         (actionLabel == null) == (onAction == null),
         'an action needs both a label and a callback',
       );

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData icon;

  @override
  Widget build(BuildContext context) => _State(
    icon: icon,
    iconColor: SerenityTheme.of(context).colors.onSurfaceMuted,
    lines: [message],
    actionLabel: actionLabel,
    onAction: onAction,
    liveRegion: false,
  );
}

/// Something failed: what happened ([cause]) and what to do next
/// ([nextStep]), never a code alone. Announced as a live region when it
/// appears.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.cause,
    required this.nextStep,
    this.actionLabel,
    this.onAction,
    this.icon = SerenityIcons.circleAlert,
  }) : assert(
         (actionLabel == null) == (onAction == null),
         'an action needs both a label and a callback',
       );

  final String cause;
  final String nextStep;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData icon;

  @override
  Widget build(BuildContext context) => _State(
    icon: icon,
    iconColor: SerenityTheme.of(context).colors.danger,
    lines: [cause, nextStep],
    actionLabel: actionLabel,
    onAction: onAction,
    liveRegion: true,
  );
}

class _State extends StatelessWidget {
  const _State({
    required this.icon,
    required this.iconColor,
    required this.lines,
    required this.actionLabel,
    required this.onAction,
    required this.liveRegion,
  });

  final IconData icon;
  final Color iconColor;
  final List<String> lines;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final action = actionLabel;
    return Padding(
      padding: const EdgeInsets.all(SerenitySpacing.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Icon(icon, size: SerenityIconSize.l, color: iconColor),
          ),
          const SizedBox(height: SerenitySpacing.m),
          Semantics(
            container: true,
            liveRegion: liveRegion,
            label: lines.join(' '),
            excludeSemantics: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, line) in lines.indexed)
                  Text(
                    line,
                    textAlign: TextAlign.center,
                    style:
                        (i == 0
                                ? theme.typography.body
                                : theme.typography.caption)
                            .copyWith(
                              color: i == 0 ? c.onSurface : c.onSurfaceMuted,
                            ),
                  ),
              ],
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: SerenitySpacing.m),
            SerenityButton(
              label: action,
              variant: SerenityButtonVariant.secondary,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}
