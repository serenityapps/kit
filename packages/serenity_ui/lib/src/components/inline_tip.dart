import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'icon_button.dart';

/// A tip placed next to the control it explains (D04). One tap on × closes
/// it; the app records that, never shows it again, and lists it in
/// Settings → Help. Presentational: the app decides when it shows.
class InlineTip extends StatelessWidget {
  const InlineTip({
    super.key,
    required this.message,
    required this.closeLabel,
    required this.onClose,
    this.icon = SerenityIcons.lightbulb,
  });

  final String message;

  /// The × button's label ("Close tip").
  final String closeLabel;
  final VoidCallback onClose;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surfaceVariant,
          borderRadius: BorderRadius.circular(SerenityRadius.m),
          border: Border.all(color: c.outline),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: SerenitySpacing.m,
            top: SerenitySpacing.xs,
            bottom: SerenitySpacing.xs,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: SerenitySpacing.s + 2),
                child: ExcludeSemantics(
                  child: Icon(icon, size: SerenityIconSize.s, color: c.primary),
                ),
              ),
              const SizedBox(width: SerenitySpacing.s),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: SerenitySpacing.s,
                  ),
                  child: Text(
                    message,
                    style: theme.typography.body.copyWith(color: c.onSurface),
                  ),
                ),
              ),
              SerenityIconButton(
                icon: SerenityIcons.x,
                label: closeLabel,
                onPressed: onClose,
                size: SerenityIconSize.s,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
