import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:serenity_time/serenity_time.dart';

import '../announce.dart';
import '../theme.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'menu_panel.dart';
import 'pressable.dart';

/// A value that copies with one tap (units' result, all-units rows).
///
/// The app copies in [onCopy] (through core's `ClipboardService`); the
/// value then shows [copiedLabel] with a check mark for [confirmFor] and
/// screen readers hear it politely. [onCopy] null disables copying (e.g.
/// "Too large to show"). [moreActions] (other copy forms) open on long press
/// or from a trailing "more" button labelled [moreLabel] (tap alternative,
/// D30), and are screen-reader actions too.
class CopyableValue extends StatefulWidget {
  const CopyableValue({
    super.key,
    required this.child,
    required this.semanticLabel,
    required this.copyHint,
    required this.copiedLabel,
    required this.onCopy,
    this.moreActions = const [],
    this.moreLabel,
    this.closeMenuLabel,
    this.clock = const SystemClock(),
    this.confirmFor = const Duration(seconds: 2),
  });

  final Widget child;

  /// What screen readers read for the value.
  final String semanticLabel;

  /// Read as "double tap to …" ("copy").
  final String copyHint;

  /// Shown and announced after a copy ("Copied").
  final String copiedLabel;
  final VoidCallback? onCopy;
  final List<MenuEntry> moreActions;
  final String? moreLabel;
  final String? closeMenuLabel;
  final Clock clock;
  final Duration confirmFor;

  @override
  State<CopyableValue> createState() => _CopyableValueState();
}

class _CopyableValueState extends State<CopyableValue> {
  final _menu = OverlayPortalController();
  Timer? _confirm;

  void _copy() {
    widget.onCopy!();
    _confirm?.cancel();
    setState(() {
      _confirm = widget.clock.timer(widget.confirmFor, () {
        if (mounted) setState(() => _confirm = null);
      });
    });
    unawaited(announcePolitely(context, widget.copiedLabel));
  }

  void _pick(MenuEntry e) {
    _menu.hide();
    e.onSelected();
  }

  @override
  void dispose() {
    _confirm?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final more = widget.moreActions;
    assert(
      more.isEmpty ||
          (widget.moreLabel != null && widget.closeMenuLabel != null),
      'label the more button and the menu close',
    );
    final enabled = widget.onCopy != null;
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _menu,
      overlayChildBuilder: (context, info) => MenuPanel(
        anchor: MatrixUtils.transformRect(
          info.childPaintTransform,
          Offset.zero & info.childSize,
        ),
        actions: [
          for (final e in more) (label: e.label, onSelected: () => _pick(e)),
        ],
        closeLabel: widget.closeMenuLabel ?? '',
        onDismiss: _menu.hide,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: PressableFeedback(
                  onTap: enabled ? _copy : null,
                  onTapHint: widget.copyHint,
                  onLongPress: more.isEmpty ? null : _menu.show,
                  onLongPressHint: widget.moreLabel,
                  semanticLabel: widget.semanticLabel,
                  customActions: {
                    for (final e in more)
                      CustomSemanticsAction(label: e.label): () => _pick(e),
                  },
                  builder: (context, state) => Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: widget.child,
                  ),
                ),
              ),
              if (more.isNotEmpty)
                PressableFeedback(
                  onTap: enabled ? _menu.show : null,
                  semanticLabel: widget.moreLabel!,
                  borderRadius: BorderRadius.circular(
                    serenityMinTouchTarget / 2,
                  ),
                  builder: (context, state) => Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Icon(
                      SerenityIcons.ellipsisVertical,
                      size: SerenityIconSize.m,
                      color: state.enabled ? c.onSurface : c.onSurfaceMuted,
                    ),
                  ),
                ),
            ],
          ),
          if (_confirm != null)
            ExcludeSemantics(
              child: Row(
                children: [
                  Icon(
                    SerenityIcons.check,
                    size: SerenityIconSize.s,
                    color: c.success,
                  ),
                  const SizedBox(width: SerenitySpacing.xs),
                  Text(
                    widget.copiedLabel,
                    style: theme.typography.caption.copyWith(color: c.success),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
