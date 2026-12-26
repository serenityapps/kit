import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/elevation.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'icon_button.dart';
import 'modal.dart';

/// A bottom sheet: a titled panel over a scrim, for lists of choices
/// (categories, all favourites, more options). It closes with its ×
/// button, a tap on the scrim, or back; no drag is needed (D30). Content
/// scrolls when it is taller than 90 % of the screen.
abstract final class SerenitySheet {
  /// Pushes a sheet; completes with what the content pops (`Navigator.pop`)
  /// or null when closed. [closeLabel] names the × button and the scrim.
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required String closeLabel,
    required WidgetBuilder builder,
  }) => Navigator.of(context).push(
    SerenityModalRoute<T>(
      barrierLabel: closeLabel,
      slideUp: true,
      builder: (context) => _Sheet(
        title: title,
        closeLabel: closeLabel,
        child: Builder(builder: builder),
      ),
    ),
  );
}

class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.title,
    required this.closeLabel,
    required this.child,
  });

  final String title;
  final String closeLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final height = MediaQuery.sizeOf(context).height;
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 600, maxHeight: height * 0.9),
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: title,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(SerenityRadius.l),
              ),
              border: Border.all(color: c.outline),
              boxShadow: SerenityElevation.sheet,
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: SerenitySpacing.m,
                      end: SerenitySpacing.xs,
                      top: SerenitySpacing.xs,
                    ),
                    child: Row(
                      children: [
                        Expanded(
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
                        SerenityIconButton(
                          icon: SerenityIcons.x,
                          label: closeLabel,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  Flexible(child: SingleChildScrollView(child: child)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
