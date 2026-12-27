import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:serenity_time/serenity_time.dart';

import '../architecture/result.dart';
import '../shell/support_actions.dart';
import '../storage/pref_codec.dart';
import '../storage/prefs.dart';
import 'no_store_supporter_store.dart';
import 'supporter_store.dart';

/// [SupportActions] on a [SupporterStore]: Settings → Support and rate and
/// the supporter card read it. Remembers a supporter in backed-up prefs, so
/// the card never shows to one, also after a restore of the phone.
///
/// [store] defaults to [NoStoreSupporterStore]: it [sellsNothing], so no
/// price, no card and no store call. An app
/// that sells the supporter purchase passes serenity_billing's
/// `InAppPurchaseSupporterStore`.
class SupporterController extends ChangeNotifier implements SupportActions {
  SupporterController({
    SupporterStore store = const NoStoreSupporterStore(),
    required Prefs prefs,
    required Clock clock,
    this.restoreWait = const Duration(seconds: 5),
  }) : _store = store,
       _prefs = prefs,
       _clock = clock {
    _subscription = _store.updates.listen(_onUpdate);
  }

  /// `<app>.v1.supporter`: the user owns the supporter purchase.
  static const supporterKey = PrefKey<bool>(
    'supporter',
    version: 1,
    fallback: false,
    codec: PrefCodec.boolean,
  );

  /// How long a restore may stay silent before it counts as "nothing to
  /// restore" (the stores send nothing when they find nothing).
  final Duration restoreWait;

  final SupporterStore _store;
  final Prefs _prefs;
  final Clock _clock;
  late final StreamSubscription<PurchaseUpdate> _subscription;
  Timer? _restoreTimer;
  SupporterProduct? _product;
  bool _loading = false;
  bool _loadFailed = false;

  @override
  bool get sellsNothing => _store.sellsNothing;

  @override
  SupportAvailability get availability => _product != null
      ? SupportAvailability.available
      : ((_loadFailed && !_loading) || sellsNothing
            ? SupportAvailability.unavailable
            : SupportAvailability.loading);

  @override
  String? get price => _product?.price;

  @override
  bool get isSupporter => _prefs.read(supporterKey);

  @override
  bool pending = false;

  @override
  SupportOutcome? lastOutcome;

  @override
  Future<void> refresh() async {
    if (_loading || sellsNothing) return; // nothing to ask the store for
    _loading = true;
    notifyListeners();
    final loaded = await _store.loadProduct();
    _loading = false;
    switch (loaded) {
      case Ok(:final value):
        _product = value;
        _loadFailed = false;
      case Error():
        _loadFailed = true;
    }
    notifyListeners();
  }

  @override
  Future<void> support() async {
    final product = _product;
    if (product == null || pending) return;
    _setPending();
    if (await _store.buy(product) is Error<void>) {
      _finish(SupportOutcome.failed);
    }
  }

  @override
  Future<void> restore() async {
    if (pending) return;
    _setPending();
    if (await _store.restore() is Error<void>) {
      _finish(SupportOutcome.failed);
      return;
    }
    _restoreTimer?.cancel();
    _restoreTimer = _clock.timer(restoreWait, () {
      if (pending) _finish(SupportOutcome.nothingToRestore);
    });
  }

  void _setPending() {
    pending = true;
    lastOutcome = null;
    notifyListeners();
  }

  Future<void> _onUpdate(PurchaseUpdate update) async {
    switch (update) {
      case PurchaseUpdate.pending:
        pending = true;
        notifyListeners();
      case PurchaseUpdate.purchased || PurchaseUpdate.restored:
        await _prefs.write(supporterKey, true);
        _finish(
          update == PurchaseUpdate.purchased
              ? SupportOutcome.purchased
              : SupportOutcome.restored,
        );
      case PurchaseUpdate.cancelled:
        _finish(SupportOutcome.cancelled);
      case PurchaseUpdate.failed:
        _finish(SupportOutcome.failed);
    }
  }

  void _finish(SupportOutcome outcome) {
    _restoreTimer?.cancel();
    pending = false;
    lastOutcome = outcome;
    notifyListeners();
  }

  @override
  void dispose() {
    _restoreTimer?.cancel();
    unawaited(_subscription.cancel()); // nothing waits on the cancel
    super.dispose();
  }
}
