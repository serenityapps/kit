import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/spacing.dart';
import 'pressable.dart';

/// An icon-only button (D13): a 48 × 48 target, [label] for screen readers,
/// and the same label shown as a tooltip while the button is long-pressed
/// or hovered. With [selected] it is an on/off toggle (e.g. favourite),
/// shown by a filled background as well as colour (D30).
class SerenityIconButton extends StatefulWidget {
  const SerenityIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.selected,
    this.size = SerenityIconSize.m,
  });

  final IconData icon;

  /// Required: what the button does ("Settings", "Swap units").
  final String label;
  final VoidCallback? onPressed;
  final bool? selected;
  final double size;

  @override
  State<SerenityIconButton> createState() => _SerenityIconButtonState();
}

class _SerenityIconButtonState extends State<SerenityIconButton> {
  final _tooltip = OverlayPortalController();

  void _show() => _tooltip.show();

  void _hide() => _tooltip.hide();

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final on = widget.selected ?? false;
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _tooltip,
      overlayChildBuilder: (context, info) => CustomSingleChildLayout(
        delegate: _AboveLayout(
          MatrixUtils.transformRect(
            info.childPaintTransform,
            Offset.zero & info.childSize,
          ),
        ),
        child: IgnorePointer(child: _Bubble(label: widget.label)),
      ),
      child: MouseRegion(
        onEnter: (_) => _show(),
        onExit: (_) => _hide(),
        child: Listener(
          onPointerUp: (_) => _hide(),
          onPointerCancel: (_) => _hide(),
          child: PressableFeedback(
            onTap: widget.onPressed,
            onLongPress: widget.onPressed == null ? null : _show,
            longPressInSemantics: false,
            semanticLabel: widget.label,
            toggled: widget.selected,
            borderRadius: const BorderRadius.all(
              Radius.circular(serenityMinTouchTarget / 2),
            ),
            builder: (context, state) => SizedBox.square(
              dimension: serenityMinTouchTarget,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: on ? c.surfaceVariant : null,
                  shape: BoxShape.circle,
                  border: on ? Border.all(color: c.primary) : null,
                ),
                child: Center(
                  child: Icon(
                    widget.icon,
                    size: widget.size,
                    color: !state.enabled
                        ? c.onSurfaceMuted
                        : (on ? c.primary : c.onSurface),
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

/// Places the tooltip centred above [target], kept inside the overlay.
class _AboveLayout extends SingleChildLayoutDelegate {
  _AboveLayout(this.target);

  final Rect target;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size child) {
    final x = (target.center.dx - child.width / 2).clamp(
      0.0,
      size.width - child.width,
    );
    final above = target.top - SerenitySpacing.xs - child.height;
    final y = above >= 0 ? above : target.bottom + SerenitySpacing.xs;
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_AboveLayout old) => old.target != target;
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colors.onSurface,
          borderRadius: BorderRadius.circular(SerenityRadius.s),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SerenitySpacing.s,
            vertical: SerenitySpacing.xs,
          ),
          child: Text(
            label,
            style: theme.typography.caption.copyWith(
              color: theme.colors.surface,
            ),
          ),
        ),
      ),
    );
  }
}
