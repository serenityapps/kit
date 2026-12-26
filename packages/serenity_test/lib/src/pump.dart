import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

import 'accessibility.dart';
import 'golden.dart';

/// Key of the boundary [pumpSerenity] puts around what it pumps; goldens
/// capture it.
const goldenBoundaryKey = ValueKey<String>('serenity_test.golden');

/// Pumps [child] inside a real [SerenityApp], rendered as [variant] says:
/// the view is sized, and the platform's brightness, high-contrast setting
/// and text scale are set, so the app resolves its theme the way it would on
/// a device. Every setting is reset when the test ends.
///
/// A component ([screen] false) is centred on the screen and framed by
/// padding on the theme's background; a screen fills the view and its golden
/// includes the app's overlay. Text uses the
/// test font once [loadSerenityFonts] has run (in `setUpAll`).
Future<void> pumpSerenity(
  WidgetTester tester,
  Widget child, {
  GoldenVariant variant = GoldenVariant.light,
  Locale locale = const Locale('en'),
  Iterable<LocalizationsDelegate<dynamic>>? localizationsDelegates,
  Iterable<Locale>? supportedLocales,
  bool screen = false,
}) async {
  applyVariant(tester, variant);
  final app = SerenityApp(
    title: 'serenity_test',
    locale: locale,
    localizationsDelegates: localizationsDelegates,
    supportedLocales: supportedLocales ?? [locale],
    home: Directionality(
      textDirection: variant.textDirection,
      child: screen
          ? child
          // Scrolls, so a component taller than the screen at 2× text is
          // captured whole instead of overflowing.
          : Center(
              child: SingleChildScrollView(child: _Frame(child: child)),
            ),
    ),
  );
  // A screen golden captures the whole app, overlays (sheets, toasts,
  // tooltips) included.
  await tester.pumpWidget(
    screen ? RepaintBoundary(key: goldenBoundaryKey, child: app) : app,
  );
}

/// Sizes the view and sets the platform settings of [variant]; resets them
/// when the test ends.
void applyVariant(WidgetTester tester, GoldenVariant variant) {
  tester.view
    ..physicalSize = variant.size
    ..devicePixelRatio = 1;
  tester.platformDispatcher
    ..platformBrightnessTestValue = variant.brightness
    ..textScaleFactorTestValue = variant.textScale;
  setAccessibility(tester, highContrast: variant.highContrast);
  addTearDown(tester.view.reset);
}

class _Frame extends StatelessWidget {
  const _Frame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    key: goldenBoundaryKey,
    child: ColoredBox(
      color: SerenityTheme.of(context).colors.background,
      child: Padding(
        padding: const EdgeInsets.all(SerenitySpacing.m),
        child: child,
      ),
    ),
  );
}
