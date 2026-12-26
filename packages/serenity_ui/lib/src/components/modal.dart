import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/motion.dart';

/// The route under `SerenitySheet` and `SerenityDialog`: a scrim that closes
/// it on tap (announced with [barrierLabel]), back/Escape close it too, and
/// a short entrance that is instant when the user reduces motion.
class SerenityModalRoute<T> extends PopupRoute<T> {
  SerenityModalRoute({
    required this.builder,
    required this.barrierLabel,
    required this.slideUp,
    super.settings,
  });

  final WidgetBuilder builder;

  /// True for sheets (slide up), false for dialogs (fade).
  final bool slideUp;

  @override
  final String barrierLabel;

  @override
  bool get barrierDismissible => true;

  @override
  Color? get barrierColor => null;

  @override
  Duration get transitionDuration => SerenityMotion.medium;

  @override
  Widget buildModalBarrier() => Builder(
    builder: (context) => ModalBarrier(
      color: SerenityTheme.of(context).colors.scrim,
      semanticsLabel: barrierLabel,
      onDismiss: () => Navigator.of(context).maybePop(),
    ),
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: SerenityMotion.standard,
    );
    return slideUp
        ? SlideTransition(
            position: Tween(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          )
        : FadeTransition(opacity: curved, child: child);
  }
}
