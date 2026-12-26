import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/elevation.dart';
import '../tokens/spacing.dart';
import 'pressable.dart';

/// One menu entry: what it says and what it does.
typedef MenuEntry = ({String label, VoidCallback onSelected});

/// A one-level menu in an overlay, under (or above) [anchor]; a tap outside
/// or Escape closes it. Used by `SerenityChip` and `CopyableValue`; not
/// exported.
class MenuPanel extends StatelessWidget {
  const MenuPanel({
    super.key,
    required this.anchor,
    required this.actions,
    required this.closeLabel,
    required this.onDismiss,
  });

  final Rect anchor;
  final List<MenuEntry> actions;
  final String closeLabel;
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
              delegate: _PanelLayout(anchor),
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
                              onTap: a.onSelected,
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

class _PanelLayout extends SingleChildLayoutDelegate {
  _PanelLayout(this.anchor);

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
  bool shouldRelayout(_PanelLayout old) => old.anchor != anchor;
}
