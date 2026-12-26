import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/spacing.dart';

/// The visible keyboard-focus indicator: a 3 px ring in the theme's focus
/// colour, drawn over the edge of [child] while [focused]. Every focusable
/// serenity component shows it (ENGINEERING §11).
class FocusRing extends StatelessWidget {
  const FocusRing({
    super.key,
    required this.focused,
    required this.child,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(SerenityRadius.m),
    ),
  });

  /// Ring width, in logical pixels.
  static const double width = 3;

  final bool focused;
  final Widget child;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: BoxDecoration(
      borderRadius: borderRadius,
      border: focused
          ? Border.all(
              color: SerenityTheme.of(context).colors.focus,
              width: width,
            )
          : null,
    ),
    child: child,
  );
}
