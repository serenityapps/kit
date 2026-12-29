import 'package:serenity_ui/serenity_ui.dart';

import 'l10n/core_localizations.dart';

/// Core's localized texts for serenity_ui's timer components (W5): the
/// spoken time of a `TimerReadout` and the labels of `TransportControls`
/// and `Stepper`, in en, pt and es. serenity_ui takes its texts as
/// parameters; apps pass these.
extension TimerStrings on CoreLocalizations {
  /// [duration] rounded up to whole seconds, as a `TimerReadout` shows it,
  /// in words: "12 seconds", "1 minute 5 seconds" (pt "1 minuto e 5
  /// segundos"), "2 hours"; zero parts are left out, and zero is
  /// "0 seconds".
  String spokenDuration(Duration duration) {
    final total = TimerReadout.wholeSeconds(duration).inSeconds;
    final parts = [
      if (total >= 3600) durationHours(total ~/ 3600),
      if (total ~/ 60 % 60 > 0) durationMinutes(total ~/ 60 % 60),
      if (total % 60 > 0 || total == 0) durationSeconds(total % 60),
    ];
    if (parts.length == 1) return parts[0];
    if (parts.length == 2) return durationJoin2(parts[0], parts[1]);
    return durationJoin3(parts[0], parts[1], parts[2]);
  }

  /// A `TimerReadout`'s default spoken label: "12 seconds left".
  String spokenTimeLeft(Duration remaining) =>
      timeLeft(spokenDuration(remaining));

  /// The labels of `TransportControls`.
  TransportLabels get transportLabels => TransportLabels(
    start: transportStart,
    pause: transportPause,
    resume: transportResume,
    stop: transportStop,
    skip: transportSkip,
    back: transportBack,
  );
}
