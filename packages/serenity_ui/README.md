# serenity_ui

The shared design system for every [serenityapps](https://github.com/serenityapps) app:
color, type and spacing tokens, a theme that follows the system's light, dark
and high-contrast settings, and accessible components. Built on Flutter's
widgets layer, with no Material or Cupertino dependency.

> Utility apps that just work. Free, open source (Apache 2.0), no ads,
> no tracking and no account.

## Use it in an app
```yaml
dependencies:
  serenity_ui:
    git:
      url: https://github.com/serenityapps/design-system
      ref: <commit sha>
```

```dart
import 'package:serenity_ui/serenity_ui.dart';

void main() => runApp(
  SerenityApp(
    title: 'Units',
    home: SerenityScaffold(
      title: 'Units',
      body: SerenityButton(label: 'Convert', onPressed: () {}),
    ),
  ),
);
```

## What's in v0.1
- Tokens: `SerenityColors` (light, dark, high contrast light and dark), `SerenityTypography`, `SerenitySpacing`, `SerenityRadius`.
- `SerenityApp`, `SerenityTheme`, `SerenityScaffold`, `SerenityButton`, `SerenityListTile`.

## Timer components (W5)
- `TimerReadout`: giant `m:ss` / `h:mm:ss` in tabular figures, rounded up to whole seconds, scaled to fit; one screen-reader node ("12 seconds left"), never a live region.
- `TransportControls`: Start / Pause / Resume as the main button, with optional Stop, Back and Skip.
- `Stepper`: − / + on a whole number (milliseconds for 0.5 s steps); hold to repeat; adjustable with a screen reader. The label goes on its own line above the buttons when one of its words has no room beside them; `siblingLabels` makes rows shown together switch together.
- `VolumeSlider`: 0 to 1 in whole percents; − / + step buttons (10 % by default) around a slider, the label and percent above, an optional trailing "Test" button; one screen-reader node ("Sound cues, 60 percent") with increase / decrease; arrow keys, Home and End.

Their texts are parameters; `serenity_core`'s `TimerStrings` (`spokenTimeLeft`, `transportLabels`, `stepperDecrease`/`stepperIncrease`) and `VolumeStrings` (`volumeLabels`) give them in en, pt and es. Goldens live in `test/goldens/` (light, dark, 2× text, high-contrast dark, right-to-left).

## Text field
- `SerenityTextField`: a labelled one-line field with optional helper or error (announced when it appears), `maxLength` with a "12/40" counter (screen readers hear "28 characters left"), an optional clear button, and no autocorrect by default. `serenity_core`'s `TextFieldStrings` (`textFieldCounter`, `textFieldClear`) gives its texts in en, pt and es.

## Color picker
- `SerenityColorPicker`: a preview (swatch, label and the colour's name), a row of named preset swatches (48 dp, the chosen one checked) and hue, saturation and brightness sliders with gradient tracks. Each slider is one screen-reader node ("Hue, 200 degrees, blue"; "Saturation, 40 percent") with increase / decrease, arrow keys, Home and End; a custom colour is named by its family ("Custom (blue)"), never by numbers alone. `SerenityPresetColors` holds eight calm mid-tones; `serenity_core`'s `ColorPickerStrings` (`colorPickerLabels`, `calmColors`, `color`) gives the texts and preset names in en, pt and es.

## Words never break
- `WordSafeText`: text that wraps only between words and is drawn smaller when one word is wider than its line. `SerenityScaffold` titles use it; `Stepper` and `SerenityToast` move their buttons below the text before a word would break.

## Accessibility guarantees (tested in CI)
- Text roles reach 4.5:1 contrast (7:1 in high contrast); focus ring and outlines 3:1.
- Touch targets at least 48 x 48; every control has a screen-reader label.
- Layouts hold at 200% text size, and no line breaks inside a word at 200% on a 320 dp phone (`serenity_test`'s `expectWordSafe`).

## License
Apache License 2.0. See [LICENSE](LICENSE).
