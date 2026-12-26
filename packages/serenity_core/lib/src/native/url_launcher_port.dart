import 'package:url_launcher/url_launcher.dart';

import '../links/safe_launcher.dart';

/// Adapter: [UrlLauncherPort] on `launchUrl`, always in an external app.
class UrlLauncherPluginPort implements UrlLauncherPort {
  const UrlLauncherPluginPort();
  @override
  Future<bool> launch(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);
}
