import 'package:serenity_ui/serenity_ui.dart';

import 'l10n/core_localizations.dart';

/// Core's localized texts for serenity_ui's `VolumeSlider` (W5), in en, pt
/// and es. Apps label the slider [volume] unless it has a name of its own
/// ("Sound cues") and put a [volumeTest] button beside it where a cue can
/// be heard.
extension VolumeStrings on CoreLocalizations {
  /// The texts of a `VolumeSlider` labelled [name]: "Decrease [name]",
  /// "Increase [name]", "60%" (es "60 %") and "60 percent".
  VolumeLabels volumeLabels(String name) => VolumeLabels(
    decrease: stepperDecrease(name),
    increase: stepperIncrease(name),
    percent: volumePercent,
    spokenPercent: volumeSpoken,
  );
}
