import 'package:flutter/widgets.dart';
import 'package:serenity_ui/serenity_ui.dart';

import '../l10n/core_localizations.dart';

/// A pushed shell screen: [SerenityScaffold] with a labelled Back button
/// before the title (iOS has no system Back button).
class ShellPage extends StatelessWidget {
  const ShellPage({super.key, required this.title, required this.body});

  final String title;
  final Widget body;

  @override
  Widget build(BuildContext context) => SerenityScaffold(
    title: title,
    leading: SerenityIconButton(
      icon: SerenityIcons.arrowLeft,
      label: CoreLocalizations.of(context).back,
      onPressed: () => Navigator.of(context).maybePop(),
    ),
    body: body,
  );
}

/// Pushes [page] with the shared route.
Future<void> pushShellPage(BuildContext context, Widget page) =>
    Navigator.of(context).push(SerenityPageRoute<void>(builder: (_) => page));

/// A paragraph in a shell screen's body: body text with side padding.
class ShellParagraph extends StatelessWidget {
  const ShellParagraph(this.text, {super.key, this.muted = false});

  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: SerenitySpacing.m,
        vertical: SerenitySpacing.s,
      ),
      child: Text(
        text,
        style: theme.typography.body.copyWith(
          color: muted ? theme.colors.onSurfaceMuted : theme.colors.onSurface,
        ),
      ),
    );
  }
}
