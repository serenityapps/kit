import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'core_localizations_en.dart';
import 'core_localizations_es.dart';
import 'core_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of CoreLocalizations
/// returned by `CoreLocalizations.of(context)`.
///
/// Applications need to include `CoreLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/core_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: CoreLocalizations.localizationsDelegates,
///   supportedLocales: CoreLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the CoreLocalizations.supportedLocales
/// property.
abstract class CoreLocalizations {
  CoreLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static CoreLocalizations of(BuildContext context) {
    return Localizations.of<CoreLocalizations>(context, CoreLocalizations)!;
  }

  static const LocalizationsDelegate<CoreLocalizations> delegate =
      _CoreLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
    Locale('pt'),
  ];

  /// Title of the Settings screen.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Label of the gear button that opens Settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsOpen;

  /// Label of the Back button on a pushed screen.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// Label of the button that closes a sheet.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// Header of the section with the settings every app has.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get generalSection;

  /// Settings row: light or dark look.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// Appearance choice: follow the phone's light or dark setting.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get appearanceSystem;

  /// Appearance choice: always light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get appearanceLight;

  /// Appearance choice: always dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get appearanceDark;

  /// Settings row: light vibrations on taps and results.
  ///
  /// In en, this message translates to:
  /// **'Haptics'**
  String get haptics;

  /// Subtitle of the Haptics row.
  ///
  /// In en, this message translates to:
  /// **'Light vibration on taps and results'**
  String get hapticsSubtitle;

  /// Settings row and screen title: one-time purchase, store rating, restore.
  ///
  /// In en, this message translates to:
  /// **'Support and rate'**
  String get supportAndRate;

  /// Settings row and screen title: tips, version, licences, privacy, diagnostics.
  ///
  /// In en, this message translates to:
  /// **'Help and about'**
  String get helpAndAbout;

  /// Text at the top of Support and rate. No guilt, no pressure.
  ///
  /// In en, this message translates to:
  /// **'This app is free, with no ads and no tracking. A one-time purchase supports its development. It unlocks nothing extra.'**
  String get supportExplainer;

  /// The one line on Support and rate when the app sells nothing (no supporter purchase): it is simply free. Calm, no guilt, no request.
  ///
  /// In en, this message translates to:
  /// **'This app is free, with no ads and no tracking.'**
  String get supportFreeApp;

  /// Button and row that buys the one-time supporter purchase. {price} is the store's local price, for example "US$ 2.99".
  ///
  /// In en, this message translates to:
  /// **'Support · {price} once'**
  String supportOnce(String price);

  /// Shown while the store loads the supporter price.
  ///
  /// In en, this message translates to:
  /// **'Getting the price…'**
  String get supportPriceLoading;

  /// Shown when the store can't be reached or has no product.
  ///
  /// In en, this message translates to:
  /// **'The store isn’t available right now. Try again later.'**
  String get supportStoreUnavailable;

  /// Shown to someone who already bought the supporter purchase.
  ///
  /// In en, this message translates to:
  /// **'You support this app. Thank you!'**
  String get supporterThanks;

  /// Row that opens the app's Google Play page.
  ///
  /// In en, this message translates to:
  /// **'Rate on Google Play'**
  String get rateOnGooglePlay;

  /// Row that opens the App Store review page.
  ///
  /// In en, this message translates to:
  /// **'Rate on the App Store'**
  String get rateOnAppStore;

  /// Row that restores an earlier supporter purchase.
  ///
  /// In en, this message translates to:
  /// **'Restore purchase'**
  String get restorePurchase;

  /// Shown while a purchase or restore is in progress.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the store…'**
  String get supportPending;

  /// Shown after the purchase completes.
  ///
  /// In en, this message translates to:
  /// **'Thank you for your support!'**
  String get supportPurchased;

  /// Shown after a restore found the purchase.
  ///
  /// In en, this message translates to:
  /// **'Purchase restored. Thank you!'**
  String get supportRestored;

  /// Shown after a restore found nothing.
  ///
  /// In en, this message translates to:
  /// **'No purchase to restore for this store account.'**
  String get supportNothingToRestore;

  /// Shown when a purchase or restore failed.
  ///
  /// In en, this message translates to:
  /// **'The store reported a problem. Try again later.'**
  String get supportFailed;

  /// Shown when no app could open a link.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open the link.'**
  String get linkFailed;

  /// Header of the help section.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get helpSection;

  /// Row and screen title: the app's tips.
  ///
  /// In en, this message translates to:
  /// **'Help and tips'**
  String get helpAndTips;

  /// Empty state of Help and tips.
  ///
  /// In en, this message translates to:
  /// **'No tips for this app yet.'**
  String get helpNoTips;

  /// Header of the about section.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutSection;

  /// Row title; its value is the app version.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// Statement in About. Must stay true: no analytics, no tracking.
  ///
  /// In en, this message translates to:
  /// **'This app collects no data.'**
  String get collectsNoData;

  /// Row title; its value is the app's licence.
  ///
  /// In en, this message translates to:
  /// **'Licence'**
  String get licence;

  /// Value of the Licence row.
  ///
  /// In en, this message translates to:
  /// **'Apache 2.0, free and open source'**
  String get licenceValue;

  /// Row that opens the app's source code page.
  ///
  /// In en, this message translates to:
  /// **'Source code'**
  String get sourceCode;

  /// Row and screen title: licences of the software and assets the app uses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get openSourceLicences;

  /// Header of the list of software packages.
  ///
  /// In en, this message translates to:
  /// **'Software'**
  String get licencesPackages;

  /// Header of the list of third-party assets.
  ///
  /// In en, this message translates to:
  /// **'Sounds, images and other files'**
  String get licencesAssets;

  /// Shown while licences load.
  ///
  /// In en, this message translates to:
  /// **'Loading licences…'**
  String get licencesLoading;

  /// Second line of an asset credit: who made it and its licence.
  ///
  /// In en, this message translates to:
  /// **'{author} · {licence}'**
  String assetCredit(String author, String licence);

  /// Row and screen title: what the app does with data.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacy;

  /// First paragraph of Privacy.
  ///
  /// In en, this message translates to:
  /// **'This app collects no data. It has no ads, no accounts, no analytics and no tracking.'**
  String get privacyNoData;

  /// Second paragraph of Privacy.
  ///
  /// In en, this message translates to:
  /// **'What you enter and your settings stay on this phone. Your settings can be part of your phone’s own backup, which you control.'**
  String get privacyOnDevice;

  /// Third paragraph of Privacy.
  ///
  /// In en, this message translates to:
  /// **'Google Play or the App Store handles the optional purchase. This app only learns whether you are a supporter.'**
  String get privacyPurchases;

  /// Fourth paragraph of Privacy.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics keeps recent app messages in memory on this phone. Nothing is sent. You can copy them yourself for a bug report.'**
  String get privacyDiagnostics;

  /// Row and screen title: recent app messages for bug reports.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get diagnostics;

  /// Text at the top of Diagnostics.
  ///
  /// In en, this message translates to:
  /// **'Recent app messages, kept in memory on this phone only. Nothing is sent anywhere. Copy them to add to a bug report.'**
  String get diagnosticsIntro;

  /// Diagnostics with no log lines.
  ///
  /// In en, this message translates to:
  /// **'No messages yet.'**
  String get diagnosticsEmpty;

  /// Button that copies the diagnostics text.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get diagnosticsCopy;

  /// Shown after the diagnostics text was copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get diagnosticsCopied;

  /// Shown when copying failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t copy. Try again.'**
  String get diagnosticsCopyFailed;

  /// Title of the supporter card. Never "Enjoying the app?" (ANTI-FEATURES 14).
  ///
  /// In en, this message translates to:
  /// **'Support this app'**
  String get supportCardTitle;

  /// Text of the supporter card. No guilt, no pressure; says that nothing changes.
  ///
  /// In en, this message translates to:
  /// **'{appName} is free, with no ads and no tracking. A one-time purchase supports its development. Nothing changes either way.'**
  String supportCardMessage(String appName);

  /// Read once by screen readers when the supporter card appears.
  ///
  /// In en, this message translates to:
  /// **'Support this app, card'**
  String get supportCardAnnouncement;

  /// Button that closes the supporter card for good. Never confirmshaming.
  ///
  /// In en, this message translates to:
  /// **'No thanks'**
  String get noThanks;

  /// Spoken part of a duration: whole hours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String durationHours(int count);

  /// Spoken part of a duration: whole minutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String durationMinutes(int count);

  /// Spoken part of a duration: whole seconds. Keep the =0 form: in Portuguese, plural rules would read 0 as singular.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 seconds} =1{1 second} other{{count} seconds}}'**
  String durationSeconds(int count);

  /// Joins two parts of a spoken duration: "1 minute 5 seconds".
  ///
  /// In en, this message translates to:
  /// **'{first} {second}'**
  String durationJoin2(String first, String second);

  /// Joins three parts of a spoken duration: "1 hour 2 minutes 5 seconds".
  ///
  /// In en, this message translates to:
  /// **'{first} {second} {third}'**
  String durationJoin3(String first, String second, String third);

  /// What screen readers say for a timer's readout: the time left.
  ///
  /// In en, this message translates to:
  /// **'{time} left'**
  String timeLeft(String time);

  /// Timer control: start the timer.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get transportStart;

  /// Timer control: pause the running timer.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get transportPause;

  /// Timer control: continue the paused timer.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get transportResume;

  /// Timer control: stop the timer (an Undo toast follows).
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get transportStop;

  /// Timer control: jump to the next phase.
  ///
  /// In en, this message translates to:
  /// **'Skip to next'**
  String get transportSkip;

  /// Timer control: go back to the start of the current phase.
  ///
  /// In en, this message translates to:
  /// **'Back to start'**
  String get transportBack;

  /// Label of a stepper's minus button; name is the stepper's label.
  ///
  /// In en, this message translates to:
  /// **'Decrease {name}'**
  String stepperDecrease(String name);

  /// Label of a stepper's plus button; name is the stepper's label.
  ///
  /// In en, this message translates to:
  /// **'Increase {name}'**
  String stepperIncrease(String name);

  /// Default label of a volume slider; screen readers say "Volume, 60 percent".
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get volume;

  /// A volume slider's value as shown, a whole percent from 0 to 100.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String volumePercent(int percent);

  /// A volume slider's value as screen readers say it.
  ///
  /// In en, this message translates to:
  /// **'{percent} percent'**
  String volumeSpoken(int percent);

  /// Button beside a volume slider that plays one cue at that volume.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get volumeTest;

  /// Label of the × button that empties a text field; name is the field's label ("Clear Name").
  ///
  /// In en, this message translates to:
  /// **'Clear {name}'**
  String textFieldClear(String name);

  /// A text field's character counter as shown under it: characters typed, then the most it takes.
  ///
  /// In en, this message translates to:
  /// **'{length}/{max}'**
  String textFieldCount(int length, int max);

  /// A text field's counter as screen readers say it: how many more characters fit. Keep the =0 form: in Portuguese, plural rules would read 0 as singular.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 characters left} =1{1 character left} other{{count} characters left}}'**
  String textFieldCharactersLeft(int count);

  /// Default label of a color picker; screen readers say "Color, Ocean".
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get color;

  /// Heading above a color picker's hue, saturation and brightness sliders.
  ///
  /// In en, this message translates to:
  /// **'Custom color'**
  String get colorCustom;

  /// Name of a picked color that is not one of the presets; color is the name of its family, from colorFamily ("Custom (blue)").
  ///
  /// In en, this message translates to:
  /// **'Custom ({color})'**
  String colorCustomName(String color);

  /// The coarse name of a color, lower case, used inside colorCustomName and colorHueSpoken. family is one of red, orange, yellow, green, teal, blue, purple, pink, gray, black, white.
  ///
  /// In en, this message translates to:
  /// **'{family, select, red{red} orange{orange} yellow{yellow} green{green} teal{teal} blue{blue} purple{purple} pink{pink} gray{gray} black{black} white{white} other{color}}'**
  String colorFamily(String family);

  /// Label of a color picker's hue slider.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get colorHue;

  /// Label of a color picker's saturation slider.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get colorSaturation;

  /// Label of a color picker's brightness slider.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get colorBrightness;

  /// A hue as shown beside its slider, whole degrees from 0 to 359.
  ///
  /// In en, this message translates to:
  /// **'{degrees}°'**
  String colorDegrees(int degrees);

  /// A hue as screen readers say it; color is its family's name from colorFamily ("200 degrees, blue").
  ///
  /// In en, this message translates to:
  /// **'{degrees} degrees, {color}'**
  String colorHueSpoken(int degrees, String color);

  /// Name of a preset color in a color picker (a calm ocean tone); screen readers say it instead of the color.
  ///
  /// In en, this message translates to:
  /// **'Ocean'**
  String get colorOcean;

  /// Name of a preset color in a color picker (a calm lagoon tone); screen readers say it instead of the color.
  ///
  /// In en, this message translates to:
  /// **'Lagoon'**
  String get colorLagoon;

  /// Name of a preset color in a color picker (a calm sage tone); screen readers say it instead of the color.
  ///
  /// In en, this message translates to:
  /// **'Sage'**
  String get colorSage;

  /// Name of a preset color in a color picker (a calm sand tone); screen readers say it instead of the color.
  ///
  /// In en, this message translates to:
  /// **'Sand'**
  String get colorSand;

  /// Name of a preset color in a color picker (a calm sunset tone); screen readers say it instead of the color.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get colorSunset;

  /// Name of a preset color in a color picker (a calm rose tone); screen readers say it instead of the color.
  ///
  /// In en, this message translates to:
  /// **'Rose'**
  String get colorRose;

  /// Name of a preset color in a color picker (a calm lavender tone); screen readers say it instead of the color.
  ///
  /// In en, this message translates to:
  /// **'Lavender'**
  String get colorLavender;

  /// Name of a preset color in a color picker (a calm slate tone); screen readers say it instead of the color.
  ///
  /// In en, this message translates to:
  /// **'Slate'**
  String get colorSlate;
}

class _CoreLocalizationsDelegate
    extends LocalizationsDelegate<CoreLocalizations> {
  const _CoreLocalizationsDelegate();

  @override
  Future<CoreLocalizations> load(Locale locale) {
    return SynchronousFuture<CoreLocalizations>(
      lookupCoreLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es', 'pt'].contains(locale.languageCode);

  @override
  bool shouldReload(_CoreLocalizationsDelegate old) => false;
}

CoreLocalizations lookupCoreLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return CoreLocalizationsEn();
    case 'es':
      return CoreLocalizationsEs();
    case 'pt':
      return CoreLocalizationsPt();
  }

  throw FlutterError(
    'CoreLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
