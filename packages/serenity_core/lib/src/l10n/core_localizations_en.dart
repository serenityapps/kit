// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'core_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class CoreLocalizationsEn extends CoreLocalizations {
  CoreLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsOpen => 'Settings';

  @override
  String get back => 'Back';

  @override
  String get close => 'Close';

  @override
  String get generalSection => 'General';

  @override
  String get appearance => 'Appearance';

  @override
  String get appearanceSystem => 'System';

  @override
  String get appearanceLight => 'Light';

  @override
  String get appearanceDark => 'Dark';

  @override
  String get haptics => 'Haptics';

  @override
  String get hapticsSubtitle => 'Light vibration on taps and results';

  @override
  String get supportAndRate => 'Support and rate';

  @override
  String get helpAndAbout => 'Help and about';

  @override
  String get supportExplainer =>
      'This app is free, with no ads and no tracking. A one-time purchase supports its development. It unlocks nothing extra.';

  @override
  String get supportFreeApp => 'This app is free, with no ads and no tracking.';

  @override
  String supportOnce(String price) {
    return 'Support · $price once';
  }

  @override
  String get supportPriceLoading => 'Getting the price…';

  @override
  String get supportStoreUnavailable =>
      'The store isn’t available right now. Try again later.';

  @override
  String get supporterThanks => 'You support this app. Thank you!';

  @override
  String get rateOnGooglePlay => 'Rate on Google Play';

  @override
  String get rateOnAppStore => 'Rate on the App Store';

  @override
  String get restorePurchase => 'Restore purchase';

  @override
  String get supportPending => 'Waiting for the store…';

  @override
  String get supportPurchased => 'Thank you for your support!';

  @override
  String get supportRestored => 'Purchase restored. Thank you!';

  @override
  String get supportNothingToRestore =>
      'No purchase to restore for this store account.';

  @override
  String get supportFailed => 'The store reported a problem. Try again later.';

  @override
  String get linkFailed => 'Couldn’t open the link.';

  @override
  String get helpSection => 'Help';

  @override
  String get helpAndTips => 'Help and tips';

  @override
  String get helpNoTips => 'No tips for this app yet.';

  @override
  String get aboutSection => 'About';

  @override
  String get version => 'Version';

  @override
  String get collectsNoData => 'This app collects no data.';

  @override
  String get licence => 'Licence';

  @override
  String get licenceValue => 'Apache 2.0, free and open source';

  @override
  String get sourceCode => 'Source code';

  @override
  String get openSourceLicences => 'Open-source licences';

  @override
  String get licencesPackages => 'Software';

  @override
  String get licencesAssets => 'Sounds, images and other files';

  @override
  String get licencesLoading => 'Loading licences…';

  @override
  String assetCredit(String author, String licence) {
    return '$author · $licence';
  }

  @override
  String get privacy => 'Privacy';

  @override
  String get privacyNoData =>
      'This app collects no data. It has no ads, no accounts, no analytics and no tracking.';

  @override
  String get privacyOnDevice =>
      'What you enter and your settings stay on this phone. Your settings can be part of your phone’s own backup, which you control.';

  @override
  String get privacyPurchases =>
      'Google Play or the App Store handles the optional purchase. This app only learns whether you are a supporter.';

  @override
  String get privacyDiagnostics =>
      'Diagnostics keeps recent app messages in memory on this phone. Nothing is sent. You can copy them yourself for a bug report.';

  @override
  String get diagnostics => 'Diagnostics';

  @override
  String get diagnosticsIntro =>
      'Recent app messages, kept in memory on this phone only. Nothing is sent anywhere. Copy them to add to a bug report.';

  @override
  String get diagnosticsEmpty => 'No messages yet.';

  @override
  String get diagnosticsCopy => 'Copy';

  @override
  String get diagnosticsCopied => 'Copied';

  @override
  String get diagnosticsCopyFailed => 'Couldn’t copy. Try again.';

  @override
  String get supportCardTitle => 'Support this app';

  @override
  String supportCardMessage(String appName) {
    return '$appName is free, with no ads and no tracking. A one-time purchase supports its development. Nothing changes either way.';
  }

  @override
  String get supportCardAnnouncement => 'Support this app, card';

  @override
  String get noThanks => 'No thanks';

  @override
  String durationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String durationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String durationSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seconds',
      one: '1 second',
      zero: '0 seconds',
    );
    return '$_temp0';
  }

  @override
  String durationJoin2(String first, String second) {
    return '$first $second';
  }

  @override
  String durationJoin3(String first, String second, String third) {
    return '$first $second $third';
  }

  @override
  String timeLeft(String time) {
    return '$time left';
  }

  @override
  String get transportStart => 'Start';

  @override
  String get transportPause => 'Pause';

  @override
  String get transportResume => 'Resume';

  @override
  String get transportStop => 'Stop';

  @override
  String get transportSkip => 'Skip to next';

  @override
  String get transportBack => 'Back to start';

  @override
  String stepperDecrease(String name) {
    return 'Decrease $name';
  }

  @override
  String stepperIncrease(String name) {
    return 'Increase $name';
  }

  @override
  String get volume => 'Volume';

  @override
  String volumePercent(int percent) {
    return '$percent%';
  }

  @override
  String volumeSpoken(int percent) {
    return '$percent percent';
  }

  @override
  String get volumeTest => 'Test';

  @override
  String textFieldClear(String name) {
    return 'Clear $name';
  }

  @override
  String textFieldCount(int length, int max) {
    return '$length/$max';
  }

  @override
  String textFieldCharactersLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count characters left',
      one: '1 character left',
      zero: '0 characters left',
    );
    return '$_temp0';
  }

  @override
  String get color => 'Color';

  @override
  String get colorCustom => 'Custom color';

  @override
  String colorCustomName(String color) {
    return 'Custom ($color)';
  }

  @override
  String colorFamily(String family) {
    String _temp0 = intl.Intl.selectLogic(family, {
      'red': 'red',
      'orange': 'orange',
      'yellow': 'yellow',
      'green': 'green',
      'teal': 'teal',
      'blue': 'blue',
      'purple': 'purple',
      'pink': 'pink',
      'gray': 'gray',
      'black': 'black',
      'white': 'white',
      'other': 'color',
    });
    return '$_temp0';
  }

  @override
  String get colorHue => 'Hue';

  @override
  String get colorSaturation => 'Saturation';

  @override
  String get colorBrightness => 'Brightness';

  @override
  String colorDegrees(int degrees) {
    return '$degrees°';
  }

  @override
  String colorHueSpoken(int degrees, String color) {
    return '$degrees degrees, $color';
  }

  @override
  String get colorOcean => 'Ocean';

  @override
  String get colorLagoon => 'Lagoon';

  @override
  String get colorSage => 'Sage';

  @override
  String get colorSand => 'Sand';

  @override
  String get colorSunset => 'Sunset';

  @override
  String get colorRose => 'Rose';

  @override
  String get colorLavender => 'Lavender';

  @override
  String get colorSlate => 'Slate';
}
