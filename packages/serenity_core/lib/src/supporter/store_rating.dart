import 'package:flutter/foundation.dart';

import '../architecture/result.dart';
import '../links/safe_launcher.dart';
import '../shell/about_info.dart';
import '../store_links.dart';

/// Whether this device rates through the App Store (iOS, macOS) rather than
/// Google Play.
bool get ratesOnAppStore =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

/// Opens the page where the user rates the app, because they asked: the
/// Play listing (the Play app, then the web page), or the App Store's
/// write-review page. Never the in-app review prompt (ANTI 9, CR-04).
Future<Result<void>> openStoreRating(
  AboutInfo about,
  SafeLauncher launcher,
) async {
  if (ratesOnAppStore) {
    return launcher.open(StoreLinks.appStoreReview(about.appStoreId!));
  }
  final opened = await launcher.open(StoreLinks.playListing(about.appId));
  if (opened case Error(error: LinkNotOpened())) {
    return launcher.open(StoreLinks.playListingWeb(about.appId));
  }
  return opened;
}
