import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:serenity_time/serenity_time.dart';

import '../announce.dart';
import '../theme.dart';
import '../tokens/elevation.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'pressable.dart';
import 'word_safe_text.dart';

/// A short message at the bottom of the screen with an optional action,
/// usually Undo (UX-06, D21, D30).
///
/// - It stays for at least [SerenityToast.minimumDuration] (6 s), or the
///   platform's recommended accessibility timeout when that is longer.
/// - While a screen reader is on it has no timer at all: it stays until the
///   user acts or closes it, so no one has to race it.
/// - It is announced politely ([announcement], e.g. "Deleted Read. Undo
///   available") and never takes focus; its action and close buttons are in
///   the semantics tree, reachable by swipe or explore.
/// - A new toast replaces the one showing.
/// - The action sits beside the message while every word of the message
///   fits there; when one doesn't (2× text on a 320 dp phone: "Parado"
///   beside "Desfazer"), the action and close buttons go on a row below the
///   message, so the message never breaks inside a word.
abstract final class SerenityToast {
  static const minimumDuration = Duration(seconds: 6);

  /// Shows a toast in the nearest [Overlay]. Labels are the app's,
  /// localised. [platformTimeout] is the platform's recommended timeout
  /// (Android `getRecommendedTimeoutMillis`), when the app knows it.
  static SerenityToastHandle show(
    BuildContext context, {
    required String message,
    required String closeLabel,
    String? actionLabel,
    VoidCallback? onAction,
    String? announcement,
    Clock clock = const SystemClock(),
    Duration platformTimeout = Duration.zero,
  }) {
    assert(
      (actionLabel == null) == (onAction == null),
      'an action needs both a label and a callback',
    );
    final overlay = Overlay.of(context);
    _showing[overlay]?.dismiss();
    final handle = SerenityToastHandle._();
    final timeout = platformTimeout > minimumDuration
        ? platformTimeout
        : minimumDuration;
    final entry = OverlayEntry(
      builder: (context) => _Toast(
        handle: handle,
        message: message,
        closeLabel: closeLabel,
        actionLabel: actionLabel,
        onAction: onAction,
        announcement: announcement ?? message,
        clock: clock,
        timeout: timeout,
      ),
    );
    handle._remove = () {
      entry.remove();
      if (identical(_showing[overlay], handle)) _showing[overlay] = null;
    };
    _showing[overlay] = handle;
    overlay.insert(entry);
    return handle;
  }

  static final Expando<SerenityToastHandle> _showing = Expando();
}

/// Controls one shown toast.
class SerenityToastHandle {
  SerenityToastHandle._();

  late final VoidCallback _remove;
  bool _showing = true;

  /// Whether the toast is still on screen.
  bool get isShowing => _showing;

  /// Removes the toast; does nothing when it is already gone.
  void dismiss() {
    if (!_showing) return;
    _showing = false;
    _remove();
  }
}

class _Toast extends StatefulWidget {
  const _Toast({
    required this.handle,
    required this.message,
    required this.closeLabel,
    required this.actionLabel,
    required this.onAction,
    required this.announcement,
    required this.clock,
    required this.timeout,
  });

  final SerenityToastHandle handle;
  final String message;
  final String closeLabel;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String announcement;
  final Clock clock;
  final Duration timeout;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> {
  Timer? _timer;
  bool _announced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    _timer = MediaQuery.accessibleNavigationOf(context)
        ? null
        : widget.clock.timer(widget.timeout, widget.handle.dismiss);
    if (!_announced) {
      _announced = true;
      unawaited(announcePolitely(context, widget.announcement));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _act() {
    widget.handle.dismiss();
    widget.onAction!();
  }

  /// The message with the action and close buttons beside it, or below it
  /// when a word of the message wouldn't fit beside them in [width].
  Widget _layout(BuildContext context, double width) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final action = widget.actionLabel;
    final messageStyle = theme.typography.body.copyWith(color: c.surface);
    final actionStyle = theme.typography.label.copyWith(
      color: c.surface,
      decoration: TextDecoration.underline,
      decorationColor: c.surface,
    );
    var buttons = serenityMinTouchTarget;
    if (action != null) {
      final label =
          lineWidth(context, action, actionStyle) + 2 * SerenitySpacing.s;
      buttons += label > serenityMinTouchTarget
          ? label
          : serenityMinTouchTarget;
    }
    final beside =
        widestWord(context, [widget.message], messageStyle) <= width - buttons;
    final actionButton = action == null
        ? null
        : PressableFeedback(
            onTap: _act,
            semanticLabel: action,
            overlayColor: c.surface.withValues(alpha: 0.16),
            builder: (context, state) => Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: SerenitySpacing.s,
              ),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: WordSafeText(action, style: actionStyle),
              ),
            ),
          );
    final close = PressableFeedback(
      onTap: widget.handle.dismiss,
      semanticLabel: widget.closeLabel,
      overlayColor: c.surface.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(serenityMinTouchTarget / 2),
      builder: (context, state) => Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Icon(
          SerenityIcons.x,
          size: SerenityIconSize.m,
          color: c.surface,
        ),
      ),
    );
    if (beside) {
      return Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: SerenitySpacing.m),
              child: Text(widget.message, style: messageStyle),
            ),
          ),
          ?actionButton,
          close,
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            top: SerenitySpacing.m,
            end: SerenitySpacing.s,
          ),
          child: WordSafeText(widget.message, style: messageStyle),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (actionButton != null) Flexible(child: actionButton),
            close,
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = SerenityTheme.of(context).colors;
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.all(SerenitySpacing.m),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.onSurface,
                  borderRadius: BorderRadius.circular(SerenityRadius.m),
                  boxShadow: SerenityElevation.sheet,
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: SerenitySpacing.m,
                    end: SerenitySpacing.xs,
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) =>
                        _layout(context, constraints.maxWidth),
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
