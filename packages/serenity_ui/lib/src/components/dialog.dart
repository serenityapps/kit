import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/elevation.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'button.dart';
import 'icon_button.dart';
import 'modal.dart';

/// One outcome of a [SerenityDialog]: its button says what happens
/// ("Delete 3 items", "Keep"), never "OK" or "Yes" (D21).
@immutable
class SerenityDialogAction<T> {
  const SerenityDialogAction({
    required this.label,
    required this.value,
    this.primary = false,
  });

  final String label;
  final T value;

  /// The one filled button; the others are outlined.
  final bool primary;
}

/// A question that needs an answer before going on. Buttons are named for
/// their outcome; × , a tap on the scrim and back close it with null, so
/// closing never picks an outcome.
abstract final class SerenityDialog {
  /// Completes with the picked action's value, or null when closed.
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required List<SerenityDialogAction<T>> actions,
    required String closeLabel,
    String? message,
  }) {
    assert(actions.isNotEmpty, 'a dialog needs an outcome');
    return Navigator.of(context).push(
      SerenityModalRoute<T>(
        barrierLabel: closeLabel,
        slideUp: false,
        builder: (context) => _Dialog<T>(
          title: title,
          message: message,
          actions: actions,
          closeLabel: closeLabel,
        ),
      ),
    );
  }
}

class _Dialog<T> extends StatelessWidget {
  const _Dialog({
    required this.title,
    required this.message,
    required this.actions,
    required this.closeLabel,
  });

  final String title;
  final String? message;
  final List<SerenityDialogAction<T>> actions;
  final String closeLabel;

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final message = this.message;
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(SerenitySpacing.l),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              explicitChildNodes: true,
              label: title,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(SerenityRadius.l),
                  border: Border.all(color: c.outline),
                  boxShadow: SerenityElevation.sheet,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsetsDirectional.only(
                    start: SerenitySpacing.l,
                    end: SerenitySpacing.xs,
                    top: SerenitySpacing.xs,
                    bottom: SerenitySpacing.l,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(
                                top: SerenitySpacing.m,
                              ),
                              child: Semantics(
                                header: true,
                                child: Text(
                                  title,
                                  style: theme.typography.title.copyWith(
                                    color: c.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SerenityIconButton(
                            icon: SerenityIcons.x,
                            label: closeLabel,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: SerenitySpacing.m,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (message != null) ...[
                              const SizedBox(height: SerenitySpacing.s),
                              Text(
                                message,
                                style: theme.typography.body.copyWith(
                                  color: c.onSurface,
                                ),
                              ),
                            ],
                            const SizedBox(height: SerenitySpacing.l),
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: SerenitySpacing.s,
                              runSpacing: SerenitySpacing.s,
                              children: [
                                for (final a in actions)
                                  SerenityButton(
                                    label: a.label,
                                    variant: a.primary
                                        ? SerenityButtonVariant.primary
                                        : SerenityButtonVariant.secondary,
                                    onPressed: () =>
                                        Navigator.of(context).pop(a.value),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
