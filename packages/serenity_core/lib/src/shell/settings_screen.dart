import 'package:flutter/widgets.dart';
import 'package:serenity_ui/serenity_ui.dart';

import '../device/clipboard_service.dart';
import '../device/haptics.dart';
import '../l10n/core_localizations.dart';
import '../links/safe_launcher.dart';
import 'about_info.dart';
import 'appearance.dart';
import 'help_and_about_screen.dart';
import 'licences_screen.dart';
import 'shell_page.dart';
import 'support_actions.dart';
import 'support_and_rate_screen.dart';

/// What core's Settings screens need from the app's composition root.
@immutable
final class ShellServices {
  const ShellServices({
    required this.about,
    required this.appearance,
    required this.haptics,
    required this.launcher,
    required this.clipboard,
    required this.support,
    this.tips = const [],
    this.licences = const LicenceSources(),
  });

  final AboutInfo about;
  final AppearanceSettings appearance;

  /// Its [Haptics.available] (`serenity.yaml` `haptics`) decides whether the
  /// Haptics row exists.
  final Haptics haptics;
  final SafeLauncher launcher;
  final ClipboardService clipboard;
  final SupportActions support;

  /// Shown in Help and tips.
  final List<HelpTip> tips;
  final LicenceSources licences;
}

/// A titled group of the app's own settings rows.
@immutable
final class SettingsSection {
  const SettingsSection({required this.title, required this.rows});

  final String title;

  /// [SettingsRow]s (or other one-line rows).
  final List<Widget> rows;
}

/// Settings (PLATFORM §2.3, DECISIONS-round1 #1): the app's sections, then
/// core's rows — Appearance, Haptics (only when the app has haptics),
/// Support and rate, Help and about. An app adds at most [maxAppRows] rows,
/// so a screen never has more than 12 (D15); asserted in debug.
class SettingsScreen extends StatefulWidget {
  SettingsScreen({
    super.key,
    required this.services,
    this.appSections = const [],
  }) : assert(
         appRowCount(appSections) <= maxAppRows,
         'an app adds at most $maxAppRows settings rows, '
         'not ${appRowCount(appSections)}',
       );

  /// The most rows an app adds (core adds at most 4).
  static const int maxAppRows = 8;

  /// Rows across [sections].
  static int appRowCount(List<SettingsSection> sections) =>
      sections.fold(0, (n, s) => n + s.rows.length);

  /// A route to this screen with the shared transition.
  static Route<void> route({
    required ShellServices services,
    List<SettingsSection> appSections = const [],
  }) => SerenityPageRoute<void>(
    builder: (_) =>
        SettingsScreen(services: services, appSections: appSections),
  );

  final ShellServices services;
  final List<SettingsSection> appSections;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _pickAppearance(CoreLocalizations l) async {
    final appearance = widget.services.appearance;
    final picked = await SerenitySheet.show<SerenityAppearance>(
      context,
      title: l.appearance,
      closeLabel: l.close,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final a in SerenityAppearance.values)
            SerenityRadioRow(
              label: appearanceLabel(l, a),
              checked: a == appearance.value,
              onTap: () => Navigator.of(context).pop(a),
            ),
        ],
      ),
    );
    if (picked != null) await appearance.set(picked);
  }

  Future<void> _setHaptics(bool on) async {
    await widget.services.haptics.setEnabled(on);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = CoreLocalizations.of(context);
    final s = widget.services;
    return ShellPage(
      title: l.settingsTitle,
      body: ListView(
        children: [
          for (final section in widget.appSections) ...[
            SectionHeader(title: section.title),
            ...section.rows,
          ],
          SectionHeader(title: l.generalSection),
          ListenableBuilder(
            listenable: s.appearance,
            builder: (context, _) => SettingsRow.choice(
              title: l.appearance,
              value: appearanceLabel(l, s.appearance.value),
              onTap: () => _pickAppearance(l),
            ),
          ),
          if (s.haptics.available)
            SettingsRow.toggle(
              title: l.haptics,
              subtitle: l.hapticsSubtitle,
              on: s.haptics.enabled,
              onChanged: _setHaptics,
            ),
          SettingsRow.link(
            title: l.supportAndRate,
            onTap: () =>
                pushShellPage(context, SupportAndRateScreen(services: s)),
          ),
          SettingsRow.link(
            title: l.helpAndAbout,
            onTap: () =>
                pushShellPage(context, HelpAndAboutScreen(services: s)),
          ),
        ],
      ),
    );
  }
}

/// The localized name of an appearance choice.
String appearanceLabel(CoreLocalizations l, SerenityAppearance a) =>
    switch (a) {
      SerenityAppearance.system => l.appearanceSystem,
      SerenityAppearance.light => l.appearanceLight,
      SerenityAppearance.dark => l.appearanceDark,
    };
