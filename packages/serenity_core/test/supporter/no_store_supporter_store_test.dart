import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

import '../shell/harness.dart';

void main() {
  const store = NoStoreSupporterStore();

  test('no product, no purchase, no restore, no updates', () async {
    expect(store.sellsNothing, isTrue);
    final loaded = await store.loadProduct() as Error<SupporterProduct>;
    expect(
      loaded.error.toString(),
      'StoreUnavailable: this app sells no supporter purchase',
    );
    final reason = ['offline'].join();
    expect(StoreUnavailable(reason).reason, 'offline');
    const product = SupporterProduct(id: 'x.supporter', price: '1');
    expect(await store.buy(product), isA<Error<void>>());
    expect(await store.restore(), isA<Error<void>>());
    expect(await store.updates.isEmpty, isTrue);
    expect(store.updates.isBroadcast, isTrue);
    await store.dispose();
    await store.dispose(); // nothing to close
  });

  test('SupporterController defaults to it: unavailable, no price', () async {
    final controller = SupporterController(
      prefs: memoryPrefs(),
      clock: FakeClock(),
    );
    addTearDown(controller.dispose);
    expect(controller.sellsNothing, isTrue);
    expect(controller.availability, SupportAvailability.unavailable);
    await controller.refresh(); // nothing to ask the store for
    expect(controller.availability, SupportAvailability.unavailable);
    expect(controller.price, isNull);
    await controller.support();
    expect(controller.pending, isFalse);
    await controller.restore();
    expect(controller.lastOutcome, SupportOutcome.failed);
  });

  test('a store that sells nothing is never asked for a product', () async {
    final fake = FakeSupporterStore(sellsNothing: true);
    final controller = SupporterController(
      store: fake,
      prefs: memoryPrefs(),
      clock: FakeClock(),
    );
    addTearDown(controller.dispose);
    await controller.refresh();
    expect(fake.calls, isEmpty);
    expect(controller.availability, SupportAvailability.unavailable);
    expect(FakeSupporterStore().sellsNothing, isFalse);
  });

  testWidgets('the card never shows without a store price (§7.5)', (
    tester,
  ) async {
    final clock = FakeClock(start: DateTime(2026, 3, 1, 9));
    final prefs = memoryPrefs(appKey: 'units');
    final policy = SupportPromptPolicy(prefs: prefs, clock: clock);
    await policy.startSession();
    await policy.startSession();
    clock.elapse(const Duration(days: 1));
    await policy.startSession();
    await policy.addUsage(const Duration(minutes: 10));
    expect(policy.eligible, isTrue);
    final controller = SupporterController(prefs: prefs, clock: clock);
    addTearDown(controller.dispose);
    await pumpScreen(
      tester,
      SupportPromptSlot(
        policy: policy,
        supporter: controller,
        isIdle: ValueNotifier(true),
        about: AboutInfo(
          appName: 'Units',
          appId: 'org.serenityapps.units',
          sourceUrl: Uri.parse('https://github.com/serenityapps/units'),
        ),
        launcher: SafeLauncher(port: FakeUrlLauncherPort()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SupportCard), findsNothing);
    expect(controller.availability, SupportAvailability.unavailable);
    expect(policy.shown, isFalse);
  });
}
