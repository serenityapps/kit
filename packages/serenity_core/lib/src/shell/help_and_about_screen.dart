import 'package:flutter/widgets.dart';
import 'package:serenity_ui/serenity_ui.dart';

import '../architecture/result.dart';
import '../l10n/core_localizations.dart';
import 'diagnostics_screen.dart';
import 'licences_screen.dart';
import 'settings_screen.dart';
import 'shell_page.dart';

/// Settings → Help and about (PLATFORM §2.3): Help and tips, then About —
/// version, "This app collects no data", Apache 2.0, source code,
/// Open-source licences, Privacy and Diagnostics.
class HelpAndAboutScreen extends StatefulWidget {
  const HelpAndAboutScreen({super.key, required this.services});

  final ShellServices services;

  @override
  State<HelpAndAboutScreen> createState() => _HelpAndAboutScreenState();
}

class _HelpAndAboutScreenState extends State<HelpAndAboutScreen> {
  bool _linkFailed = false;

  Future<void> _openSource() async {
    setState(() => _linkFailed = false);
    final opened = await widget.services.launcher.open(
      widget.services.about.sourceUrl,
    );
    if (opened is Error<void> && mounted) setState(() => _linkFailed = true);
  }

  @override
  Widget build(BuildContext context) {
    final l = CoreLocalizations.of(context);
    final s = widget.services;
    return ShellPage(
      title: l.helpAndAbout,
      body: ListView(
        children: [
          SectionHeader(title: l.helpSection),
          SettingsRow.link(
            title: l.helpAndTips,
            onTap: () => pushShellPage(context, TipsScreen(services: s)),
          ),
          SectionHeader(title: l.aboutSection),
          SettingsRow.value(title: l.version, value: s.about.version),
          ShellParagraph(l.collectsNoData),
          SettingsRow.value(title: l.licence, value: l.licenceValue),
          SettingsRow.link(
            title: l.sourceCode,
            external: true,
            onTap: _openSource,
          ),
          if (_linkFailed)
            Semantics(liveRegion: true, child: ShellParagraph(l.linkFailed)),
          SettingsRow.link(
            title: l.openSourceLicences,
            onTap: () => pushShellPage(context, LicencesScreen(services: s)),
          ),
          SettingsRow.link(
            title: l.privacy,
            onTap: () => pushShellPage(context, const PrivacyScreen()),
          ),
          SettingsRow.link(
            title: l.diagnostics,
            onTap: () => pushShellPage(context, DiagnosticsScreen(services: s)),
          ),
        ],
      ),
    );
  }
}

/// Help and tips: the app's [ShellServices.tips].
class TipsScreen extends StatelessWidget {
  const TipsScreen({super.key, required this.services});

  final ShellServices services;

  @override
  Widget build(BuildContext context) {
    final l = CoreLocalizations.of(context);
    final theme = SerenityTheme.of(context);
    final tips = services.tips;
    return ShellPage(
      title: l.helpAndTips,
      body: tips.isEmpty
          ? EmptyState(message: l.helpNoTips, icon: SerenityIcons.lightbulb)
          : ListView(
              children: [
                for (final tip in tips)
                  MergeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.all(SerenitySpacing.m),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              tip.title,
                              style: theme.typography.label.copyWith(
                                color: theme.colors.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(height: SerenitySpacing.xs),
                          Text(
                            tip.body,
                            style: theme.typography.body.copyWith(
                              color: theme.colors.onSurfaceMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Privacy: what the app does with data (nothing leaves the phone).
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = CoreLocalizations.of(context);
    return ShellPage(
      title: l.privacy,
      body: ListView(
        children: [
          ShellParagraph(l.privacyNoData),
          ShellParagraph(l.privacyOnDevice),
          ShellParagraph(l.privacyPurchases),
          ShellParagraph(l.privacyDiagnostics),
        ],
      ),
    );
  }
}
