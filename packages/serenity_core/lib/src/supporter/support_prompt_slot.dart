import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:serenity_ui/serenity_ui.dart';

import '../architecture/log.dart';
import '../architecture/result.dart';
import '../l10n/core_localizations.dart';
import '../links/safe_launcher.dart';
import '../shell/about_info.dart';
import '../shell/support_actions.dart';
import 'store_rating.dart';
import 'support_prompt_policy.dart';

/// Where a screen may show the unrequested supporter card (PLATFORM §7.5,
/// ARC-18). Put it in the normal layout flow below the screen's primary
/// content, never over a live preview, dial, gauge, waveform or timer, and
/// never on a screen where something records, measures, plays or scans.
///
/// It shows [SupportCard] once the [policy] allows it, the store has a
/// price, the user isn't a supporter and [isIdle] is true (the screen's
/// declared idle moment). Showing it retires it at once, so it lives for
/// this visit only; buttons: "Support · <price> once", "Rate on Google Play"
/// (Android only, CR-04), "No thanks". Empty otherwise.
class SupportPromptSlot extends StatefulWidget {
  const SupportPromptSlot({
    super.key,
    required this.policy,
    required this.supporter,
    required this.isIdle,
    required this.about,
    required this.launcher,
  });

  final SupportPromptPolicy policy;
  final SupportActions supporter;

  /// The app's idle rule for this screen (e.g. units: no field focused and
  /// no result change for 2 s).
  final ValueListenable<bool> isIdle;
  final AboutInfo about;
  final SafeLauncher launcher;

  @override
  State<SupportPromptSlot> createState() => _SupportPromptSlotState();
}

class _SupportPromptSlotState extends State<SupportPromptSlot> {
  bool _showing = false;
  bool _done = false;

  /// The price was asked for once already in this visit.
  bool _askedForPrice = false;

  @override
  void initState() {
    super.initState();
    widget.isIdle.addListener(_check);
    widget.supporter.addListener(_check);
    _check();
  }

  @override
  void didUpdateWidget(SupportPromptSlot old) {
    super.didUpdateWidget(old);
    if (old.isIdle != widget.isIdle) {
      old.isIdle.removeListener(_check);
      widget.isIdle.addListener(_check);
    }
    if (old.supporter != widget.supporter) {
      old.supporter.removeListener(_check);
      widget.supporter.addListener(_check);
    }
    _check();
  }

  @override
  void dispose() {
    widget.isIdle.removeListener(_check);
    widget.supporter.removeListener(_check);
    super.dispose();
  }

  bool get _storeHasPrice =>
      widget.supporter.availability == SupportAvailability.available &&
      widget.supporter.price != null;

  void _check() {
    if (_done) return;
    if (_showing) {
      // Never after a purchase or to a supporter.
      if (widget.supporter.isSupporter) _close();
      return;
    }
    _askForPriceOnceEligible();
    final show = widget.policy.shouldShow(
      isSupporter: widget.supporter.isSupporter,
      storeHasPrice: _storeHasPrice,
      idle: widget.isIdle.value,
    );
    if (!show) return;
    _record(widget.policy.markShown());
    setState(() => _showing = true);
  }

  /// The card waits for the store's price. It is asked for the first time
  /// the policy allows the card, which on a cold start is usually after the
  /// first build: the launch's session is counted asynchronously. Asked in a
  /// microtask, because this can run during a build and the answer notifies
  /// every listener of [SupportPromptSlot.supporter].
  void _askForPriceOnceEligible() {
    if (_askedForPrice ||
        !widget.policy.eligible ||
        widget.supporter.isSupporter ||
        widget.supporter.availability == SupportAvailability.available) {
      return;
    }
    _askedForPrice = true;
    scheduleMicrotask(() {
      if (mounted && !_done) unawaited(widget.supporter.refresh());
    });
  }

  void _close() {
    _done = true;
    if (mounted) setState(() => _showing = false);
  }

  void _record(Future<Result<void>> write) => unawaited(
    write.then((r) {
      if (r is Error<void>) Log.warn('Saving the supporter card state failed');
    }),
  );

  void _answer(SupportChoice choice) {
    _record(widget.policy.recordChoice(choice));
    _close();
  }

  @override
  Widget build(BuildContext context) {
    if (!_showing) return const SizedBox.shrink();
    final l = CoreLocalizations.of(context);
    final rate = !ratesOnAppStore;
    return SupportCard(
      title: l.supportCardTitle,
      message: l.supportCardMessage(widget.about.appName),
      announcement: l.supportCardAnnouncement,
      supportLabel: l.supportOnce(widget.supporter.price ?? ''),
      onSupport: () {
        _answer(SupportChoice.support);
        unawaited(widget.supporter.support()); // outcome shows in Settings
      },
      rateLabel: rate ? l.rateOnGooglePlay : null,
      onRate: rate
          ? () {
              _answer(SupportChoice.rate);
              unawaited(openStoreRating(widget.about, widget.launcher));
            }
          : null,
      dismissLabel: l.noThanks,
      onDismiss: () => _answer(SupportChoice.declined),
    );
  }
}
