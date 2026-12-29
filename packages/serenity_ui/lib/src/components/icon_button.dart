import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/spacing.dart';
import 'pressable.dart';

/// An icon-only button (D13): a 48 × 48 target, [label] for screen readers,
/// and the same label shown as a tooltip while the button is long-pressed
/// or hovered. With [selected] it is an on/off toggle (e.g. favourite),
/// shown by a filled background as well as colour (D30).
///
/// [prominent] draws the screen's main action (a timer's start or pause) as
/// a 72 × 72 circle filled with the primary colour.
class SerenityIconButton extends StatefulWidget {
  const SerenityIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.onLongPress,
    this.selected,
    this.size = SerenityIconSize.m,
    this.prominent = false,
  });

  final IconData icon;

  /// Required: what the button does ("Settings", "Swap units").
  final String label;
  final VoidCallback? onPressed;

  /// Runs on long press as well as showing the tooltip (a stepper's repeat);
  /// screen readers tap instead, so it isn't offered to them.
  final VoidCallback? onLongPress;
  final bool? selected;
  final double size;
  final bool prominent;

  /// Side of a [prominent] button.
  static const prominentDimension = 72.0;

  @override
  State<SerenityIconButton> createState() => _SerenityIconButtonState();
}

class _SerenityIconButtonState extends State<SerenityIconButton> {
  final _tooltip = OverlayPortalController();

  void _show() => _tooltip.show();

  // A pointer that went down on the button still reports its up after the
  // button is gone (a stepper removed mid-hold).
  void _hide() {
    if (mounted) _tooltip.hide();
  }

  void _longPress() {
    _show();
    widget.onLongPress?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final on = widget.selected ?? false;
    final dimension = widget.prominent
        ? SerenityIconButton.prominentDimension
        : serenityMinTouchTarget;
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
            onLongPress: widget.onPressed == null ? null : _longPress,
            longPressInSemantics: false,
            semanticLabel: widget.label,
            toggled: widget.selected,
            borderRadius: BorderRadius.all(Radius.circular(dimension / 2)),
            builder: (context, state) => SizedBox.square(
              dimension: dimension,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.prominent
                      ? (state.enabled ? c.primary : c.surfaceVariant)
                      : (on ? c.surfaceVariant : null),
                  shape: BoxShape.circle,
                  border: on ? Border.all(color: c.primary) : null,
                ),
                child: Center(
                  child: Icon(
                    widget.icon,
                    size: widget.size,
                    color: !state.enabled
                        ? c.onSurfaceMuted
                        : (widget.prominent
                              ? c.onPrimary
                              : (on ? c.primary : c.onSurface)),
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
