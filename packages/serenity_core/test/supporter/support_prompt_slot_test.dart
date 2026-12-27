import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

import '../shell/harness.dart';

class _Setup {
  _Setup({bool card = true, FakeSupportActions? support})
    : support = support ?? FakeSupportActions() {
    policy = SupportPromptPolicy(prefs: prefs, clock: clock, cardEnabled: card);
  }

  final prefs = memoryPrefs(appKey: 'units');
  final clock = FakeClock(start: DateTime(2026, 3, 1, 9));
  final idle = ValueNotifier(true);
  final port = FakeUrlLauncherPort();
  final FakeSupportActions support;
  late final SupportPromptPolicy policy;

  /// 3 sessions on 2 days, 10 minutes: every time rule met.
  Future<void> ready() async {
    await policy.startSession();
    await policy.startSession();
    clock.elapse(const Duration(days: 1));
    await policy.startSession();
    await policy.addUsage(const Duration(minutes: 10));
  }

  Widget slot() => Column(
    children: [
      const Text('Result'),
      SupportPromptSlot(
        policy: policy,
        supporter: support,
        isIdle: idle,
        about: AboutInfo(
          appName: 'Units',
          appId: 'org.serenityapps.units',
          sourceUrl: Uri.parse('https://github.com/serenityapps/units'),
        ),
        launcher: SafeLauncher(port: port),
      ),
    ],
  );
}

Future<void> _pump(WidgetTester tester, _Setup s) async {
  await pumpScreen(tester, s.slot());
}

final _card = find.byType(SupportCard);

void main() {
  testWidgets('not before the rules are met', (tester) async {
    final s = _Setup();
    await _pump(tester, s);
    expect(_card, findsNothing);
    expect(s.policy.shown, isFalse);
  });

  testWidgets('shows with the price, announced, Android buttons', (
    tester,
  ) async {
    final s = _Setup();
    await s.ready();
    final announcements = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      (message) async {
        final data = (message! as Map)['data'] as Map;
        announcements.add(data['message'] as String);
        return null;
      },
    );
    await _pump(tester, s);
    expect(_card, findsOneWidget);
    expect(find.text('Support this app'), findsOneWidget);
    expect(find.textContaining('Units is free'), findsOneWidget);
    expect(find.text('Support · US\$ 2.99 once'), findsOneWidget);
    expect(find.text('Rate on Google Play'), findsOneWidget);
    expect(find.text('No thanks'), findsOneWidget);
    expect(announcements, ['Support this app, card']);
    // Retired at once: ignoring it counts as No thanks.
    await tester.pump();
    expect(s.policy.shown, isTrue);
    expect(s.policy.choice, SupportChoice.declined);
    await expectAccessible(tester);
  });

  testWidgets('iOS: no Rate button on the card (CR-04)', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final s = _Setup();
      await s.ready();
      await _pump(tester, s);
      expect(_card, findsOneWidget);
      expect(find.textContaining('Rate'), findsNothing);
      expect(find.text('No thanks'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('one session only: leaving the screen ends it for good', (
    tester,
  ) async {
    final s = _Setup();
    await s.ready();
    await _pump(tester, s);
    expect(_card, findsOneWidget);
    await pumpScreen(tester, const SizedBox()); // left the screen
    await _pump(tester, s);
    expect(_card, findsNothing);
    expect(s.policy.choice, SupportChoice.declined);
  });

  testWidgets('waits for the idle moment', (tester) async {
    final s = _Setup();
    await s.ready();
    s.idle.value = false;
    await _pump(tester, s);
    expect(_card, findsNothing);
    s.idle.value = true;
    await tester.pump();
    expect(_card, findsOneWidget);
    s.idle.value = false; // stays once shown
    await tester.pump();
    expect(_card, findsOneWidget);
  });

  testWidgets('offline: asks for the price and waits for it', (tester) async {
    final s = _Setup(
      support: FakeSupportActions(
        availability: SupportAvailability.unavailable,
        price: null,
      ),
    );
    await s.ready();
    await _pump(tester, s);
    expect(s.support.calls, ['refresh']);
    expect(_card, findsNothing);
    s.support.update(
      availability: SupportAvailability.available,
      price: r'R$ 9,90',
    );
    await tester.pump();
    expect(find.text(r'Support · R$ 9,90 once'), findsOneWidget);
  });

  testWidgets('cold start: asks for the price once it becomes eligible', (
    tester,
  ) async {
    final s = _Setup(
      support: FakeSupportActions(
        availability: SupportAvailability.loading,
        price: null,
      ),
    );
    // Day 2 of use with 10 minutes, but the launch's session (the 3rd) is
    // counted only after the first build, as UsageTracker.start does.
    await s.policy.startSession();
    s.clock.elapse(const Duration(days: 1));
    await s.policy.startSession();
    await s.policy.addUsage(const Duration(minutes: 10));
    await _pump(tester, s);
    expect(s.policy.eligible, isFalse);
    expect(s.support.calls, isEmpty);

    await s.policy.startSession();
    expect(s.policy.eligible, isTrue);
    s.idle.value = false; // the screen's next idle change runs the check
    await tester.pump();
    expect(s.support.calls, ['refresh']);
    s.idle.value = true;
    await tester.pump();
    expect(s.support.calls, ['refresh'], reason: 'asked once per visit');
    expect(_card, findsNothing);

    s.support.update(
      availability: SupportAvailability.available,
      price: r'R$ 9,90',
    );
    await tester.pump();
    expect(find.text(r'Support · R$ 9,90 once'), findsOneWidget);
  });

  testWidgets('never to a supporter, and gone after a purchase', (
    tester,
  ) async {
    final s = _Setup(support: FakeSupportActions(isSupporter: true));
    await s.ready();
    await _pump(tester, s);
    expect(_card, findsNothing);
    expect(s.support.calls, isEmpty);

    final t = _Setup();
    await t.ready();
    await _pump(tester, t);
    expect(_card, findsOneWidget);
    t.support.update(isSupporter: true); // bought in Settings meanwhile
    await tester.pump();
    expect(_card, findsNothing);
  });

  testWidgets('card: false shows nothing', (tester) async {
    final s = _Setup(card: false);
    await s.ready();
    await _pump(tester, s);
    expect(_card, findsNothing);
  });

  testWidgets('Support starts the purchase and closes the card', (
    tester,
  ) async {
    final s = _Setup();
    await s.ready();
    await _pump(tester, s);
    await tester.tap(find.text('Support · US\$ 2.99 once'));
    await tester.pumpAndSettle();
    expect(s.support.calls, ['support']);
    expect(s.policy.choice, SupportChoice.support);
    expect(_card, findsNothing);
  });

  testWidgets('Rate opens the Play listing and closes the card', (
    tester,
  ) async {
    final s = _Setup();
    await s.ready();
    await _pump(tester, s);
    await tester.tap(find.text('Rate on Google Play'));
    await tester.pumpAndSettle();
    expect(s.port.launched.single.scheme, 'market');
    expect(s.policy.choice, SupportChoice.rate);
    expect(_card, findsNothing);
  });

  testWidgets('No thanks closes it for good', (tester) async {
    final s = _Setup();
    await s.ready();
    await _pump(tester, s);
    await tester.tap(find.text('No thanks'));
    await tester.pumpAndSettle();
    expect(_card, findsNothing);
    expect(s.policy.choice, SupportChoice.declined);
    s.idle.value = false;
    s.idle.value = true;
    await tester.pump();
    expect(_card, findsNothing);
  });

  testWidgets('a failed write is logged, the card still shows', (tester) async {
    final stores = memoryKeyValueStores();
    final s = _Setup();
    final policy = SupportPromptPolicy(
      prefs: memoryPrefs(stores: stores),
      clock: s.clock,
    );
    await policy.startSession();
    await policy.startSession();
    s.clock.elapse(const Duration(days: 1));
    await policy.startSession();
    await policy.addUsage(const Duration(minutes: 10));
    (stores.backedUp as MemoryKeyValueStore).writeError = Exception('full');
    Log.clear();
    await pumpScreen(
      tester,
      SupportPromptSlot(
        policy: policy,
        supporter: s.support,
        isIdle: s.idle,
        about: AboutInfo(
          appName: 'Units',
          appId: 'org.serenityapps.units',
          sourceUrl: Uri.parse('https://github.com/serenityapps/units'),
        ),
        launcher: SafeLauncher(port: s.port),
      ),
    );
    expect(_card, findsOneWidget);
    expect(Log.recent.last, contains('supporter card state failed'));
  });
}
