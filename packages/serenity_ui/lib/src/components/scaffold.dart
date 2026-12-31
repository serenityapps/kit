import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'icon_button.dart';
import 'word_safe_text.dart';

/// Screen frame: a title header and a body, inside the safe area. [actions]
/// go after the title (the Settings gear). The title wraps only between
/// words and is drawn smaller when one word is wider than its line
/// ([WordSafeText]: "Configurações" at 2× text on a 320 dp phone).
///
/// On a pushed screen (the route can be popped) the scaffold puts a Back
/// button before the title: a [SerenityIconButton] with an arrow that
/// mirrors in right-to-left, labelled [backLabel] or, when that's null, the
/// nearest [SerenityBackLabel] (core's `SerenityShell` provides it), and
/// calling [Navigator.maybePop] (iOS has no system Back button). [leading]
/// replaces it. A pushed screen with neither a label nor [leading] fails an
/// assert, so no screen ships without a way back.
class SerenityScaffold extends StatelessWidget {
  const SerenityScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.leading,
    this.backLabel,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;

  /// Before the title, in place of the automatic Back button.
  final Widget? leading;

  /// Label of the automatic Back button ("Back"); the nearest
  /// [SerenityBackLabel] when null.
  final String? backLabel;

  Widget? _leading(BuildContext context) {
    if (leading != null) return leading;
    if (!(ModalRoute.of(context)?.impliesAppBarDismissal ?? false)) {
      return null;
    }
    final label = backLabel ?? SerenityBackLabel.maybeOf(context);
    assert(
      label != null,
      'SerenityScaffold "$title" is on a route that can pop but has no Back '
      'label: pass backLabel or leading, or put a SerenityBackLabel above the '
      "app's Navigator (SerenityApp.backLabel; core's SerenityShell does).",
    );
    if (label == null) return null;
    return SerenityIconButton(
      icon: SerenityIcons.arrowLeft,
      label: label,
      onPressed: () => Navigator.maybePop(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final leading = _leading(context);
    return ColoredBox(
      color: theme.colors.background,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                SerenitySpacing.m,
                SerenitySpacing.m,
                SerenitySpacing.m,
                SerenitySpacing.s,
              ),
              child: Row(
                children: [
                  if (leading != null) ...[
                    leading,
                    const SizedBox(width: SerenitySpacing.xs),
                  ],
                  Expanded(
                    child: Semantics(
                      container: true,
                      header: true,
                      child: WordSafeText(
                        title,
                        style: theme.typography.title.copyWith(
                          color: theme.colors.onBackground,
                        ),
                      ),
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

/// The localized label of [SerenityScaffold]'s automatic Back button for
/// every screen below it. [SerenityApp.backLabel] puts one above the
/// Navigator, so pushed routes see it too.
class SerenityBackLabel extends InheritedWidget {
  const SerenityBackLabel({
    super.key,
    required this.label,
    required super.child,
  });

  final String label;

  /// The nearest label, or null.
  static String? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SerenityBackLabel>()?.label;

  @override
  bool updateShouldNotify(SerenityBackLabel oldWidget) =>
      label != oldWidget.label;
}
