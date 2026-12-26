import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:serenity_ui/serenity_ui.dart';

import '../architecture/log.dart';
import '../architecture/result.dart';
import '../l10n/core_localizations.dart';
import 'settings_screen.dart';
import 'shell_page.dart';

/// Diagnostics (ENGINEERING §7): the in-memory [Log] buffer with a Copy
/// button. Nothing is collected or sent; copying is the user's act, and log
/// lines never hold user content.
class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({super.key, required this.services});

  final ShellServices services;

  /// The text Copy puts on the clipboard: one line about the build, then
  /// the log, oldest first.
  static String report(ShellServices services, Locale locale) {
    final about = services.about;
    return [
      '${about.appName} ${about.version} (${about.appId}) · '
          '${defaultTargetPlatform.name} · ${locale.toLanguageTag()}',
      ...Log.recent,
    ].join('\n');
  }

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  String? _status;

  Future<void> _copy(CoreLocalizations l) async {
    final text = DiagnosticsScreen.report(
      widget.services,
      Localizations.localeOf(context),
    );
    final copied = await widget.services.clipboard.copy(text);
    if (!mounted) return;
    final status = copied is Ok<void>
        ? l.diagnosticsCopied
        : l.diagnosticsCopyFailed;
    setState(() => _status = status);
    await announcePolitely(context, status);
  }

  @override
  Widget build(BuildContext context) {
    final l = CoreLocalizations.of(context);
    final theme = SerenityTheme.of(context);
    final lines = Log.recent;
    final report = DiagnosticsScreen.report(
      widget.services,
      Localizations.localeOf(context),
    ).split('\n').first;
    return ShellPage(
      title: l.diagnostics,
      body: ListView(
        children: [
          ShellParagraph(l.diagnosticsIntro, muted: true),
          Padding(
            padding: const EdgeInsets.all(SerenitySpacing.m),
            child: SerenityButton(
              label: l.diagnosticsCopy,
              variant: SerenityButtonVariant.secondary,
              onPressed: () => _copy(l),
            ),
          ),
          if (_status case final status?) ShellParagraph(status),
          ShellParagraph(report),
          if (lines.isEmpty)
            ShellParagraph(l.diagnosticsEmpty, muted: true)
          else
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: SerenitySpacing.m,
                  vertical: SerenitySpacing.xs,
                ),
                child: Text(
                  line,
                  style: theme.typography.caption.copyWith(
                    color: theme.colors.onSurface,
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
