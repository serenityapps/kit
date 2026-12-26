import 'package:flutter/foundation.dart';

/// What core's About, Diagnostics and rating rows say about the app.
///
/// [appId] is `serenity.yaml` `id` (also the Android package name);
/// [version] comes from `--dart-define=SERENITY_VERSION` (PLATFORM §2.3).
@immutable
final class AboutInfo {
  const AboutInfo({
    required this.appName,
    required this.appId,
    required this.sourceUrl,
    this.version = buildVersion,
    this.appStoreId,
  });

  /// The version the build was made with, or `0.0.0-dev` without the define.
  static const String buildVersion = String.fromEnvironment(
    'SERENITY_VERSION',
    defaultValue: '0.0.0-dev',
  );

  /// The app's localized name.
  final String appName;

  /// `org.serenityapps.<name>`.
  final String appId;

  /// The app's source repository (`https://github.com/serenityapps/<repo>`).
  final Uri sourceUrl;

  final String version;

  /// The App Store's numeric id; null until the app is on the App Store,
  /// which hides "Rate on the App Store".
  final String? appStoreId;
}

/// One entry of Settings → Help and about → Help and tips. The app passes
/// its own localized tips (its inline tips are listed here too, D04).
@immutable
final class HelpTip {
  const HelpTip({required this.title, required this.body});

  final String title;
  final String body;
}
