import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/elevation.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'pressable.dart';

/// One entry of a [SerenityChip]'s menu.
@immutable
class SerenityChipAction {
  const SerenityChipAction({required this.label, required this.onSelected});

  final String label;
  final VoidCallback onSelected;
}

/// A compact choice or shortcut (favourites, recents, filters). Chips sit in
/// a `Wrap`, never in a sideways-scrolling row (D28).
///
/// - [selected] makes it a toggle chip: a check mark and a filled background
///   show the state, not colour alone (D30).
/// - [onRemove] adds a × button labelled [removeLabel].
/// - [actions] open a menu on long press; a trailing "more" button labelled
///   [actionsLabel] opens the same menu with a tap (D30), and screen readers
///   get each action in their actions list.
///
/// Every label is a parameter: apps localise them.
class SerenityChip extends StatefulWidget {
  const SerenityChip({
    super.key,
    required this.label,
    required this.onTap,
    this.selected,
    this.onRemove,
    this.removeLabel,
    this.actions = const [],
    this.actionsLabel,
    this.closeMenuLabel,
  }) : assert(onRemove == null || removeLabel != null, 'label the × button');

  final String label;
  final VoidCallback? onTap;
  final bool? selected;
  final VoidCallback? onRemove;
  final String? removeLabel;
  final List<SerenityChipAction> actions;
  final String? actionsLabel;

  /// What screen readers call the area outside the open menu ("Close menu").
  final String? closeMenuLabel;

  @override
  State<SerenityChip> createState() => _SerenityChipState();
}

class _SerenityChipState extends State<SerenityChip> {
  final _menu = OverlayPortalController();

  void _open() => _menu.show();

  void _close() => _menu.hide();

  void _pick(SerenityChipAction a) {
    _close();
    a.onSelected();
  }

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final on = widget.selected ?? false;
    final hasMenu = widget.actions.isNotEmpty;
    assert(
      !hasMenu ||
          (widget.actionsLabel != null && widget.closeMenuLabel != null),
      'label the more button and the menu close',
    );
    final enabled = widget.onTap != null;
    final shape = BorderRadius.circular(SerenityRadius.l);
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _menu,
      overlayChildBuilder: (context, info) => _Menu(
        anchor: MatrixUtils.transformRect(
          info.childPaintTransform,
          Offset.zero & info.childSize,
        ),
        actions: widget.actions,
        closeLabel: widget.closeMenuLabel ?? '',
        onPick: _pick,
        onDismiss: _close,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: on ? c.surfaceVariant : c.surface,
          borderRadius: shape,
          border: Border.all(
            color: on ? c.primary : c.outline,
            width: on ? SerenityStroke.regular : SerenityStroke.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: PressableFeedback(
                onTap: widget.onTap,
                onLongPress: hasMenu ? _open : null,
                onLongPressHint: widget.actionsLabel,
                semanticLabel: widget.label,
                selected: widget.selected,
                customActions: {
                  for (final a in widget.actions)
                    CustomSemanticsAction(label: a.label): () => _pick(a),
                },
                borderRadius: shape,
                builder: (context, state) => Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: SerenitySpacing.m - SerenitySpacing.xs,
                    vertical: SerenitySpacing.xs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (on) ...[
                        Icon(
                          SerenityIcons.check,
                          size: SerenityIconSize.s,
                          color: c.primary,
                        ),
                        const SizedBox(width: SerenitySpacing.xs),
                      ],
                      Flexible(
                        child: Text(
                          widget.label,
                          style: theme.typography.label.copyWith(
                            color: enabled ? c.onSurface : c.onSurfaceMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (hasMenu)
              _TrailingButton(
                icon: SerenityIcons.ellipsisVertical,
                label: widget.actionsLabel!,
                onTap: enabled ? _open : null,
              ),
            if (widget.onRemove != null)
              _TrailingButton(
                icon: SerenityIcons.x,
                label: widget.removeLabel!,
                onTap: widget.onRemove,
              ),
          ],
        ),
      ),
    );
  }
}

class _TrailingButton extends StatelessWidget {
  const _TrailingButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = SerenityTheme.of(context).colors;
    return PressableFeedback(
      onTap: onTap,
      semanticLabel: label,
      borderRadius: BorderRadius.circular(SerenityRadius.l),
      builder: (context, state) => Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Icon(
          icon,
          size: SerenityIconSize.s,
          color: state.enabled ? c.onSurface : c.onSurfaceMuted,
        ),
      ),
    );
  }
}

/// The chip menu: a list under (or above) the chip; a tap outside or
/// Escape closes it.
class _Menu extends StatelessWidget {
  const _Menu({
    required this.anchor,
    required this.actions,
    required this.closeLabel,
    required this.onPick,
    required this.onDismiss,
  });

  final Rect anchor;
  final List<SerenityChipAction> actions;
  final String closeLabel;
  final ValueChanged<SerenityChipAction> onPick;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onDismiss},
      child: FocusScope(
        autofocus: true,
        child: Stack(
          children: [
            Positioned.fill(
              child: Semantics(
                container: true,
                label: closeLabel,
                button: true,
                onTap: onDismiss,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onDismiss,
                ),
              ),
            ),
            CustomSingleChildLayout(
              delegate: _MenuLayout(anchor),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 160, maxWidth: 280),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(SerenityRadius.m),
                    border: Border.all(color: c.outline),
                    boxShadow: SerenityElevation.sheet,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: SerenitySpacing.xs,
                    ),
                    child: IntrinsicWidth(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final a in actions)
                            PressableFeedback(
                              onTap: () => onPick(a),
                              semanticLabel: a.label,
                              borderRadius: BorderRadius.zero,
                              builder: (context, state) => Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: SerenitySpacing.m,
                                  vertical: SerenitySpacing.s,
                                ),
                                child: Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    a.label,
                                    style: theme.typography.body.copyWith(
                                      color: c.onSurface,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuLayout extends SingleChildLayoutDelegate {
  _MenuLayout(this.anchor);

  final Rect anchor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size child) {
    final x = anchor.left.clamp(0.0, size.width - child.width);
    final below = anchor.bottom;
    final y = below + child.height <= size.height
        ? below
        : (anchor.top - child.height).clamp(0.0, size.height - child.height);
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_MenuLayout old) => old.anchor != anchor;
}
