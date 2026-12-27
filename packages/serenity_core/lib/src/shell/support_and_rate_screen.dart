import 'package:flutter/widgets.dart';
import 'package:serenity_ui/serenity_ui.dart';

import '../architecture/result.dart';
import '../l10n/core_localizations.dart';
import '../supporter/store_rating.dart';
import 'settings_screen.dart';
import 'shell_page.dart';
import 'support_actions.dart';

/// Settings → Support and rate (PLATFORM §7.5): "Support · <price> once",
/// "Rate on Google Play" / "Rate on the App Store" (a page the user asked
/// for; never the in-app review prompt), "Restore purchase". Always
/// reachable, whatever the supporter card did. An app that sells nothing
/// ([SupportActions.sellsNothing]) gets one calm line that it is free and
/// Rate: no purchase row, no Restore, no store call.
class SupportAndRateScreen extends StatefulWidget {
  const SupportAndRateScreen({super.key, required this.services});

  final ShellServices services;

  @override
  State<SupportAndRateScreen> createState() => _SupportAndRateScreenState();
}

class _SupportAndRateScreenState extends State<SupportAndRateScreen> {
  /// The user pressed Support or Restore on this screen, so its outcome is
  /// shown once the store answers.
  bool _asked = false;
  bool _linkFailed = false;

  SupportActions get _support => widget.services.support;

  @override
  void initState() {
    super.initState();
    if (!_support.sellsNothing &&
        _support.availability != SupportAvailability.available &&
        !_support.isSupporter) {
      _support.refresh();
    }
  }

  Future<void> _ask(Future<void> Function() action) async {
    setState(() {
      _asked = true;
      _linkFailed = false;
    });
    await action();
  }

  Future<void> _rate() async {
    setState(() {
      _asked = false;
      _linkFailed = false;
    });
    final opened = await openStoreRating(
      widget.services.about,
      widget.services.launcher,
    );
    if (opened is Error<void> && mounted) setState(() => _linkFailed = true);
  }

  String? _status(CoreLocalizations l) {
    if (_linkFailed) return l.linkFailed;
    if (!_asked) return null;
    if (_support.pending) return l.supportPending;
    return switch (_support.lastOutcome) {
      SupportOutcome.purchased => l.supportPurchased,
      SupportOutcome.restored => l.supportRestored,
      SupportOutcome.nothingToRestore => l.supportNothingToRestore,
      SupportOutcome.failed => l.supportFailed,
      SupportOutcome.cancelled || null => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = CoreLocalizations.of(context);
    final canRate =
        !ratesOnAppStore || widget.services.about.appStoreId != null;
    return ShellPage(
      title: l.supportAndRate,
      body: ListenableBuilder(
        listenable: _support,
        builder: (context, _) {
          final s = _support;
          final status = _status(l);
          final rate = canRate
              ? SettingsRow.link(
                  title: ratesOnAppStore
                      ? l.rateOnAppStore
                      : l.rateOnGooglePlay,
                  external: true,
                  onTap: _rate,
                )
              : null;
          final statusLine = status == null
              ? null
              : Semantics(liveRegion: true, child: ShellParagraph(status));
          if (s.sellsNothing) {
            return ListView(
              children: [
                ShellParagraph(l.supportFreeApp, muted: true),
                ?rate,
                ?statusLine,
              ],
            );
          }
          return ListView(
            children: [
              ShellParagraph(l.supportExplainer, muted: true),
              if (s.isSupporter)
                ShellParagraph(l.supporterThanks)
              else
                switch (s.availability) {
                  SupportAvailability.available => SettingsRow.link(
                    title: l.supportOnce(s.price ?? ''),
                    onTap: s.pending ? null : () => _ask(s.support),
                  ),
                  SupportAvailability.loading => ShellParagraph(
                    l.supportPriceLoading,
                    muted: true,
                  ),
                  SupportAvailability.unavailable => ShellParagraph(
                    l.supportStoreUnavailable,
                    muted: true,
                  ),
                },
              ?rate,
              SettingsRow.link(
                title: l.restorePurchase,
                onTap: s.pending ? null : () => _ask(s.restore),
              ),
              ?statusLine,
            ],
          );
        },
      ),
    );
  }
}
