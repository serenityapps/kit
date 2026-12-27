import 'package:flutter/foundation.dart';

import '../shell/support_actions.dart';

/// A [SupportActions] whose state tests set; [support] and [restore] record
/// the call and end with [nextOutcome] (or stay pending when it is null).
class FakeSupportActions extends ChangeNotifier implements SupportActions {
  FakeSupportActions({
    this.availability = SupportAvailability.available,
    this.price = 'US\$ 2.99',
    this.isSupporter = false,
    this.nextOutcome,
    this.sellsNothing = false,
  });

  @override
  bool sellsNothing;

  @override
  SupportAvailability availability;

  @override
  String? price;

  @override
  bool isSupporter;

  @override
  bool pending = false;

  @override
  SupportOutcome? lastOutcome;

  /// How the next [support] or [restore] ends; null keeps it pending.
  SupportOutcome? nextOutcome;

  /// `refresh`, `support` and `restore`, in call order.
  final List<String> calls = [];

  /// Changes the state and notifies, like the store answering.
  void update({
    SupportAvailability? availability,
    String? price,
    bool? isSupporter,
    bool? pending,
    SupportOutcome? lastOutcome,
  }) {
    this.availability = availability ?? this.availability;
    this.price = price ?? this.price;
    this.isSupporter = isSupporter ?? this.isSupporter;
    this.pending = pending ?? this.pending;
    this.lastOutcome = lastOutcome ?? this.lastOutcome;
    notifyListeners();
  }

  @override
  Future<void> refresh() async => calls.add('refresh');

  @override
  Future<void> support() => _act('support');

  @override
  Future<void> restore() => _act('restore');

  Future<void> _act(String name) async {
    calls.add(name);
    final outcome = nextOutcome;
    if (outcome == null) {
      update(pending: true);
    } else {
      lastOutcome = outcome;
      update(
        pending: false,
        isSupporter:
            outcome == SupportOutcome.purchased ||
                outcome == SupportOutcome.restored
            ? true
            : null,
      );
    }
  }
}
