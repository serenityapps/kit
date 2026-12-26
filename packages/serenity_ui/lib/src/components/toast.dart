import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:serenity_time/serenity_time.dart';

import '../announce.dart';
import '../theme.dart';
import '../tokens/elevation.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'pressable.dart';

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

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final action = widget.actionLabel;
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
                  child: Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: SerenitySpacing.m,
                          ),
                          child: Text(
                            widget.message,
                            style: theme.typography.body.copyWith(
                              color: c.surface,
                            ),
                          ),
                        ),
                      ),
                      if (action != null)
                        PressableFeedback(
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
                              child: Text(
                                action,
                                style: theme.typography.label.copyWith(
                                  color: c.surface,
                                  decoration: TextDecoration.underline,
                                  decorationColor: c.surface,
                                ),
                              ),
                            ),
                          ),
                        ),
                      PressableFeedback(
                        onTap: widget.handle.dismiss,
                        semanticLabel: widget.closeLabel,
                        overlayColor: c.surface.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(
                          serenityMinTouchTarget / 2,
                        ),
                        builder: (context, state) => Center(
                          widthFactor: 1,
                          heightFactor: 1,
                          child: Icon(
                            SerenityIcons.x,
                            size: SerenityIconSize.m,
                            color: c.surface,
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
      ),
    );
  }
}
