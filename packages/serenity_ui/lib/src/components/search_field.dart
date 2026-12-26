import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'icon_button.dart';

/// A search box: magnifier, [hint] while empty (also its label for screen
/// readers), and a clear button labelled [clearLabel] while it has text.
class SerenitySearchField extends StatefulWidget {
  const SerenitySearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.clearLabel,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.autofocus = false,
  });

  final TextEditingController controller;

  /// "Search units".
  final String hint;

  /// "Clear search".
  final String clearLabel;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  State<SerenitySearchField> createState() => _SerenitySearchFieldState();
}

class _SerenitySearchFieldState extends State<SerenitySearchField> {
  FocusNode? _own;

  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    _focus.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.removeListener(_changed);
    _own?.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  void _clear() {
    widget.controller.clear();
    widget.onChanged?.call('');
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final empty = widget.controller.text.isEmpty;
    final focused = _focus.hasFocus;
    final style = theme.typography.body.copyWith(color: c.onSurface);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(SerenityRadius.l),
        border: Border.all(
          color: focused ? c.focus : c.outline,
          width: focused ? 2 : 1,
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: serenityMinTouchTarget),
        child: Row(
          children: [
            const SizedBox(width: SerenitySpacing.m),
            ExcludeSemantics(
              child: Icon(
                SerenityIcons.search,
                size: SerenityIconSize.s,
                color: c.onSurfaceMuted,
              ),
            ),
            const SizedBox(width: SerenitySpacing.s),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _focus.requestFocus,
                child: Semantics(
                  textField: true,
                  label: widget.hint,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: SerenitySpacing.s + SerenitySpacing.xs,
                    ),
                    child: Stack(
                      children: [
                        if (empty)
                          ExcludeSemantics(
                            child: Text(
                              widget.hint,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: style.copyWith(color: c.onSurfaceMuted),
                            ),
                          ),
                        EditableText(
                          controller: widget.controller,
                          focusNode: _focus,
                          autofocus: widget.autofocus,
                          style: style,
                          cursorColor: c.focus,
                          backgroundCursorColor: c.outline,
                          textInputAction: TextInputAction.search,
                          onChanged: widget.onChanged,
                          onSubmitted: widget.onSubmitted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (!empty)
              SerenityIconButton(
                icon: SerenityIcons.x,
                label: widget.clearLabel,
                onPressed: _clear,
                size: SerenityIconSize.s,
              )
            else
              const SizedBox(width: SerenitySpacing.m),
          ],
        ),
      ),
    );
  }
}
