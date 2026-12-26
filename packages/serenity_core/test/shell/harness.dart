import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_test/serenity_test.dart';

/// Everything a shell screen test touches, with fakes.
class ShellFixture {
  ShellFixture({
    bool haptics = true,
    List<HelpTip> tips = const [],
    LicenceSources licences = const LicenceSources(
      packages: _noPackages,
      assets: _noAssets,
    ),
    String? appStoreId,
    FakeSupportActions? support,
  }) : hapticsFake = FakeHaptics(available: haptics),
       support = support ?? FakeSupportActions() {
    services = ShellServices(
      about: AboutInfo(
        appName: 'Units',
        appId: 'org.serenityapps.units',
        sourceUrl: Uri.parse('https://github.com/serenityapps/units'),
        version: '1.0.0',
        appStoreId: appStoreId,
      ),
      appearance: appearance,
      haptics: hapticsFake,
      launcher: SafeLauncher(port: port),
      clipboard: clipboard,
      support: this.support,
      tips: tips,
      licences: licences,
    );
  }

  final prefs = memoryPrefs(appKey: 'units');
  late final appearance = AppearanceSettings(prefs);
  final FakeHaptics hapticsFake;
  final port = FakeUrlLauncherPort();
  final clipboard = FakeClipboardService();
  final FakeSupportActions support;
  late final ShellServices services;
}

Stream<LicenseEntry> _noPackages() => const Stream.empty();

Future<List<ThirdPartyAsset>> _noAssets() async => const [];

const coreDelegates = <LocalizationsDelegate<dynamic>>[
  CoreLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
];

/// Pumps [screen] as the app's home with core's strings in [locale].
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  Locale locale = const Locale('en'),
  GoldenVariant variant = GoldenVariant.light,
}) async {
  await pumpSerenity(
    tester,
    screen,
    variant: variant,
    locale: locale,
    localizationsDelegates: coreDelegates,
    screen: true,
  );
  await tester.pumpAndSettle();
}

/// The text of the screen's title header.
Finder titled(String title) => find.text(title);

/// One golden per variant of a whole shell screen with core's strings.
void testScreenGoldens(
  String description,
  Widget Function() build, {
  required String file,
  ValueVariant<GoldenVariant>? variants,
  Future<void> Function(WidgetTester tester)? act,
}) {
  final all = variants ?? goldenVariants(rtl: true);
  setUpAll(loadSerenityFonts);
  testWidgets(
    description,
    (tester) async {
      final variant = all.currentValue!;
      await pumpScreen(tester, build(), variant: variant);
      await act?.call(tester);
      await expectGolden(file, variant);
    },
    variant: all,
    tags: 'golden',
  );
}
