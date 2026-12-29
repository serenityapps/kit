import 'package:flutter/widgets.dart';

import '../tokens/icons.dart';
import '../tokens/motion.dart';
import '../tokens/spacing.dart';
import 'icon_button.dart';

/// Where a timer's transport is.
enum TransportState { stopped, running, paused }

/// The texts of [TransportControls], as screen readers and tooltips say
/// them. Core's `CoreLocalizations.transportLabels` builds them in en, pt
/// and es.
@immutable
class TransportLabels {
  const TransportLabels({
    required this.start,
    required this.pause,
    required this.resume,
    required this.stop,
    required this.skip,
    required this.back,
  });

  final String start;
  final String pause;
  final String resume;
  final String stop;

  /// Skip to the next phase.
  final String skip;

  /// Back to the start of the phase (or the previous one).
  final String back;
}

/// A timer's controls (PLATFORM §5, W5): the main action, Start, Pause or
/// Resume, as a large filled button, with Stop, Back and Skip as icon
/// buttons beside it (breathe: pause/resume and stop; interval-timer: back,
/// pause/resume, skip and stop).
///
/// Stop, Back and Skip show only when their callback is set, and are
/// disabled while [state] is [TransportState.stopped]. Every button is at
/// least 48 × 48 with its label as screen-reader text and tooltip. The main
/// button's icon cross-fades, instantly when reduce motion is on.
///
/// Media controls keep their left-to-right order in right-to-left
/// languages, like a tape's direction, so the row and its skip icons are
/// not mirrored.
class TransportControls extends StatelessWidget {
  const TransportControls({
    super.key,
    required this.state,
    required this.labels,
    required this.onPlay,
    required this.onPause,
    this.onStop,
    this.onSkip,
    this.onBack,
  });

  final TransportState state;
  final TransportLabels labels;

  /// Start when stopped, resume when paused.
  final VoidCallback onPlay;
  final VoidCallback onPause;
  final VoidCallback? onStop;
  final VoidCallback? onSkip;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final active = state != TransportState.stopped;
    final (icon, label, action) = switch (state) {
      TransportState.running => (SerenityIcons.pause, labels.pause, onPause),
      TransportState.paused => (SerenityIcons.play, labels.resume, onPlay),
      TransportState.stopped => (SerenityIcons.play, labels.start, onPlay),
    };
    Widget secondary(IconData icon, String label, VoidCallback? onPressed) =>
        SerenityIconButton(
          icon: icon,
          label: label,
          onPressed: active ? onPressed : null,
        );
    final main = SerenityIconButton(
      key: ValueKey(state),
      icon: icon,
      label: label,
      size: SerenityIconSize.l,
      prominent: true,
      onPressed: action,
    );
    final fade = SerenityMotion.of(context, SerenityMotion.short);
    final onStop = this.onStop;
    final onBack = this.onBack;
    final onSkip = this.onSkip;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: SerenitySpacing.m,
        runSpacing: SerenitySpacing.s,
        children: [
          if (onStop != null)
            secondary(SerenityIcons.square, labels.stop, onStop),
          if (onBack != null)
            secondary(SerenityIcons.skipBack, labels.back, onBack),
          if (fade == Duration.zero)
            main
          else
            AnimatedSwitcher(duration: fade, child: main),
          if (onSkip != null)
            secondary(SerenityIcons.skipForward, labels.skip, onSkip),
        ],
      ),
    );
  }
}
