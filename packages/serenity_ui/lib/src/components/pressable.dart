import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/spacing.dart';
import 'focus_ring.dart';

/// What a [PressableFeedback] reports to the widget it wraps.
@immutable
class PressState {
  const PressState({
    required this.enabled,
    required this.pressed,
    required this.focused,
  });

  final bool enabled;
  final bool pressed;
  final bool focused;
}

/// The one interaction layer of every tappable serenity component: a target
/// of at least 48 × 48, one semantics node (button, label, enabled, selected
/// or toggled, tap and long-press actions with hints), keyboard activation
/// (Enter, Space), the [FocusRing], and a pressed overlay in colour alpha
/// (never `Opacity`, G14).
///
/// Disabled when [onTap] is null; the wrapped widget picks its disabled
/// colours from [PressState.enabled].
class PressableFeedback extends StatefulWidget {
  const PressableFeedback({
    super.key,
    required this.onTap,
    required this.semanticLabel,
    required this.builder,
    this.onLongPress,
    this.onLongPressHint,
    this.onTapHint,
    this.selected,
    this.toggled,
    this.checked,
    this.inMutuallyExclusiveGroup = false,
    this.customActions = const {},
    this.borderRadius = const BorderRadius.all(
      Radius.circular(SerenityRadius.m),
    ),
    this.minSize = const Size.square(serenityMinTouchTarget),
    this.focusNode,
    this.autofocus = false,
    this.overlayColor,
    this.onPressedChanged,
    this.longPressInSemantics = true,
  });

  final VoidCallback? onTap;

  /// What screen readers say; the visual content is excluded.
  final String semanticLabel;
  final Widget Function(BuildContext context, PressState state) builder;

  /// A long-press action. Never the only way to reach something (D30): the
  /// component also offers a tap path.
  final VoidCallback? onLongPress;

  /// Screen readers announce these as "double tap to …".
  final String? onLongPressHint;
  final String? onTapHint;

  /// For choices (radio, segment, chip).
  final bool? selected;

  /// For on/off controls (switch, favourite).
  final bool? toggled;

  /// For radio buttons and check boxes.
  final bool? checked;

  /// With [checked]: one of a radio group.
  final bool inMutuallyExclusiveGroup;

  /// Extra actions screen readers list for this node (a chip's menu).
  final Map<CustomSemanticsAction, VoidCallback> customActions;
  final BorderRadius borderRadius;
  final Size minSize;
  final FocusNode? focusNode;
  final bool autofocus;

  /// The pressed overlay; `onSurface` at 12 % when null.
  final Color? overlayColor;

  /// Told when the pointer goes down on or leaves the target.
  final ValueChanged<bool>? onPressedChanged;

  /// False when [onLongPress] only repeats what screen readers already hear
  /// (an icon button's visual tooltip), so it isn't offered as an action.
  final bool longPressInSemantics;

  @override
  State<PressableFeedback> createState() => _PressableFeedbackState();
}

class _PressableFeedbackState extends State<PressableFeedback> {
  bool _focused = false;
  bool _pressed = false;

  bool get _enabled => widget.onTap != null;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
    widget.onPressedChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = SerenityTheme.of(context).colors;
    final state = PressState(
      enabled: _enabled,
      pressed: _pressed,
      focused: _focused,
    );
    final overlay =
        widget.overlayColor ?? colors.onSurface.withValues(alpha: 0.12);
    return Semantics(
      container: true,
      button: true,
      enabled: _enabled,
      focusable: _enabled,
      selected: widget.selected,
      toggled: widget.toggled,
      checked: widget.checked,
      inMutuallyExclusiveGroup: widget.inMutuallyExclusiveGroup,
      customSemanticsActions: _enabled && widget.customActions.isNotEmpty
          ? widget.customActions
          : null,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.onTap,
      onTapHint: widget.onTapHint,
      onLongPress: _enabled && widget.longPressInSemantics
          ? widget.onLongPress
          : null,
      onLongPressHint: widget.onLongPressHint,
      child: FocusableActionDetector(
        enabled: _enabled,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onLongPress: _enabled ? widget.onLongPress : null,
          onTapDown: _enabled ? (_) => _setPressed(true) : null,
          onTapUp: _enabled ? (_) => _setPressed(false) : null,
          onTapCancel: _enabled ? () => _setPressed(false) : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: widget.minSize.width,
              minHeight: widget.minSize.height,
            ),
            child: FocusRing(
              focused: _focused,
              borderRadius: widget.borderRadius,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: widget.borderRadius,
                  color: _pressed ? overlay : null,
                ),
                child: widget.builder(context, state),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
