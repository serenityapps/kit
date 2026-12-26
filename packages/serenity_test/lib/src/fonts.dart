import 'package:flutter/services.dart';
import 'package:serenity_ui/serenity_ui.dart';

/// Family name of the bundled test font (Roboto, Apache-2.0).
const serenityTestFontFamily = 'SerenityTestSans';

Future<void>? _loaded;

/// Loads the bundled test font and serenity_ui's icon font, and points
/// [debugSerenityFontFamily] at the test font,
/// so text in goldens is real glyphs rather than the test engine's boxes,
/// identical on every Linux machine at the pinned Flutter version. Apps ship
/// the system font; this font exists only in tests.
///
/// Call it from `setUpAll`, never inside a widget test: loading a font makes
/// the engine announce a font change, which schedules a frame the widget
/// test would leave pending ([testGoldens] registers it for you). The font
/// loads once per test isolate.
Future<void> loadSerenityFonts() {
  debugSerenityFontFamily = serenityTestFontFamily;
  return _loaded ??= _load();
}

Future<void> _load() async {
  final text = FontLoader(serenityTestFontFamily);
  for (final file in ['Roboto-Regular.ttf', 'Roboto-Bold.ttf']) {
    text.addFont(rootBundle.load(testAssetKey('assets/fonts/$file')));
  }
  // serenity_ui's icon font, under the family name `IconData` resolves to.
  final icons = FontLoader('packages/serenity_ui/lucide')
    ..addFont(rootBundle.load('packages/serenity_ui/assets/fonts/lucide.ttf'));
  await Future.wait([text.load(), icons.load()]);
}

/// Asset key of serenity_test's own [path], as other packages' tests see it.
String testAssetKey(String path) => 'packages/serenity_test/$path';
