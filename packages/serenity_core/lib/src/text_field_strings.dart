import 'package:serenity_ui/serenity_ui.dart';

import 'l10n/core_localizations.dart';

/// Core's localized texts for serenity_ui's `SerenityTextField`, in en, pt
/// and es: the character counter and, through [CoreLocalizations]'s
/// `textFieldClear(name)`, the clear button's label ("Clear Name").
extension TextFieldStrings on CoreLocalizations {
  /// The counter of a `SerenityTextField` with a `maxLength`: "12/40" under
  /// the field, "28 characters left" (pt "Restam 28 caracteres", es
  /// "Quedan 28 caracteres") for screen readers.
  TextFieldCounterLabels get textFieldCounter => TextFieldCounterLabels(
    shown: textFieldCount,
    spoken: textFieldCharactersLeft,
  );
}
