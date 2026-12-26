import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/spacing.dart';

/// The title of a group of rows (settings sections, search results by
/// category). A heading for screen readers, so they can jump between groups.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          SerenitySpacing.m,
          SerenitySpacing.l,
          SerenitySpacing.m,
          SerenitySpacing.xs,
        ),
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: theme.typography.label.copyWith(color: theme.colors.primary),
          ),
        ),
      ),
    );
  }
}
