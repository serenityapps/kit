import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';
import 'package:serenity_time/testing.dart';

void main() {
  late FakeSupporterStore store;
  late FakeClock clock;
  late Prefs prefs;
  late SupporterController controller;
  late int notified;

  setUp(() {
    store = FakeSupporterStore();
    clock = FakeClock();
    prefs = memoryPrefs();
    controller = SupporterController(store: store, prefs: prefs, clock: clock);
    notified = 0;
    controller.addListener(() => notified++);
  });

  tearDown(() async {
    controller.dispose();
    await store.dispose();
  });

  test('loads the price from the store', () async {
    expect(controller.availability, SupportAvailability.loading);
    expect(controller.price, isNull);
    final first = controller.refresh();
    await controller.refresh(); // ignored while loading
    await first;
    expect(store.calls, ['load']);
    expect(controller.availability, SupportAvailability.available);
    expect(controller.price, 'US\$ 2.99');
    expect(notified, 2);
  });

  test('no product: unavailable, and a later refresh can fix it', () async {
    final product = store.product;
    store.product = null;
    await controller.refresh();
    expect(controller.availability, SupportAvailability.unavailable);
    store.product = product;
    await controller.refresh();
    expect(controller.availability, SupportAvailability.available);
  });

  test('purchase: pending, then a remembered supporter', () async {
    await controller.support(); // no product yet: nothing happens
    expect(store.calls, isEmpty);
    await controller.refresh();
    await controller.support();
    expect(controller.pending, isTrue);
    await controller.support(); // already pending
    expect(store.calls, ['load', 'buy']);
    store.emit(PurchaseUpdate.pending);
    expect(controller.pending, isTrue);
    store.emit(PurchaseUpdate.purchased);
    await pumpEventQueue();
    expect(controller.pending, isFalse);
    expect(controller.lastOutcome, SupportOutcome.purchased);
    expect(controller.isSupporter, isTrue);
    expect(prefs.read(SupporterController.supporterKey), isTrue);
  });

  test('cancelled, failed, and a buy that does not start', () async {
    await controller.refresh();
    await controller.support();
    store.emit(PurchaseUpdate.cancelled);
    await pumpEventQueue();
    expect(controller.lastOutcome, SupportOutcome.cancelled);
    await controller.support();
    store.emit(PurchaseUpdate.failed);
    await pumpEventQueue();
    expect(controller.lastOutcome, SupportOutcome.failed);
    store.error = Exception('no store');
    await controller.support();
    expect(controller.pending, isFalse);
    expect(controller.lastOutcome, SupportOutcome.failed);
    expect(controller.isSupporter, isFalse);
  });

  test('restore: found, or nothing after the wait', () async {
    await controller.restore();
    expect(controller.pending, isTrue);
    await controller.restore(); // already pending
    store.emit(PurchaseUpdate.restored);
    await pumpEventQueue();
    expect(controller.lastOutcome, SupportOutcome.restored);
    expect(controller.isSupporter, isTrue);
    clock.elapse(const Duration(seconds: 10)); // the wait was cancelled
    expect(controller.lastOutcome, SupportOutcome.restored);

    final fresh = SupporterController(
      store: store,
      prefs: memoryPrefs(),
      clock: clock,
    );
    addTearDown(fresh.dispose);
    await fresh.restore();
    clock.elapse(const Duration(seconds: 4));
    expect(fresh.pending, isTrue);
    clock.elapse(const Duration(seconds: 1));
    expect(fresh.pending, isFalse);
    expect(fresh.lastOutcome, SupportOutcome.nothingToRestore);
    expect(store.calls, ['restore', 'restore']);
  });

  test('a restore the store refuses fails at once', () async {
    store.error = Exception('no store');
    await controller.restore();
    expect(controller.lastOutcome, SupportOutcome.failed);
    expect(controller.pending, isFalse);
  });
}
