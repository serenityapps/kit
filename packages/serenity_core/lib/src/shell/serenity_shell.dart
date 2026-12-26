import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:serenity_ui/serenity_ui.dart';

import '../l10n/core_localizations.dart';
import 'appearance.dart';

/// The app's root: a [SerenityApp] that follows the user's Settings →
/// Appearance and always has core's shared strings ([CoreLocalizations]) and
/// the widgets localizations for every supported locale. Pushed
/// [SerenityScaffold]s get their Back button labelled with core's "Back".
///
/// [localizationsDelegates] are the app's own (its `AppLocalizations`).
class SerenityShell extends StatelessWidget {
  const SerenityShell({
    super.key,
    required this.title,
    required this.appearance,
    required this.home,
    this.localizationsDelegates = const [],
    this.supportedLocales = CoreLocalizations.supportedLocales,
    this.locale,
  });

  final String title;
  final AppearanceSettings appearance;
  final Widget home;
  final Iterable<LocalizationsDelegate<dynamic>> localizationsDelegates;
  final Iterable<Locale> supportedLocales;
  final Locale? locale;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: appearance,
    builder: (context, value, _) => SerenityApp(
      title: title,
      appearance: value,
      locale: locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: [
        ...localizationsDelegates,
        CoreLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      backLabel: (context) => CoreLocalizations.of(context).back,
      home: home,
    ),
  );
}

/// The labelled gear at the trailing end of every top-level screen's app
/// bar (PLATFORM §5, UX-03): put it in [SerenityScaffold.actions].
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SerenityIconButton(
    icon: SerenityIcons.settings,
    label: CoreLocalizations.of(context).settingsOpen,
    onPressed: onPressed,
  );
}
