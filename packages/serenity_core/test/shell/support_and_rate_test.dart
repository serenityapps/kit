import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_test/serenity_test.dart';

import 'harness.dart';

void main() {
  testWidgets('shows the store price once and buys', (tester) async {
    final support = FakeSupportActions(nextOutcome: SupportOutcome.purchased);
    final f = ShellFixture(support: support);
    await pumpScreen(tester, SupportAndRateScreen(services: f.services));
    expect(support.calls, isEmpty); // available: no refresh
    expect(find.textContaining('free, with no ads'), findsOneWidget);
    await tester.tap(find.text('Support · US\$ 2.99 once'));
    await tester.pumpAndSettle();
    expect(support.calls, ['support']);
    expect(find.text('Thank you for your support!'), findsOneWidget);
    expect(find.text('You support this app. Thank you!'), findsOneWidget);
    expect(find.textContaining('once'), findsNothing);
  });

  testWidgets('pending: rows wait, then the outcome shows', (tester) async {
    final support = FakeSupportActions();
    final f = ShellFixture(support: support);
    await pumpScreen(tester, SupportAndRateScreen(services: f.services));
    await tester.tap(find.text('Restore purchase'));
    await tester.pumpAndSettle();
    expect(find.text('Waiting for the store…'), findsOneWidget);
    await tester.tap(find.text('Restore purchase'));
    await tester.tap(find.text('Support · US\$ 2.99 once'));
    expect(support.calls, ['restore']);

    support.update(
      pending: false,
      lastOutcome: SupportOutcome.nothingToRestore,
    );
    await tester.pumpAndSettle();
    expect(
      find.text('No purchase to restore for this store account.'),
      findsOneWidget,
    );
  });

  testWidgets('each outcome has its line; cancelled has none', (tester) async {
    const lines = {
      SupportOutcome.restored: 'Purchase restored. Thank you!',
      SupportOutcome.failed: 'The store reported a problem. Try again later.',
      SupportOutcome.cancelled: null,
    };
    for (final MapEntry(key: outcome, value: line) in lines.entries) {
      final support = FakeSupportActions(nextOutcome: outcome);
      final f = ShellFixture(support: support);
      await pumpScreen(tester, SupportAndRateScreen(services: f.services));
      await tester.tap(find.text('Restore purchase'));
      await tester.pumpAndSettle();
      if (line != null) {
        expect(find.text(line), findsOneWidget);
      } else {
        expect(find.textContaining('Thank you'), findsNothing);
        expect(find.textContaining('problem'), findsNothing);
      }
    }
  });

  testWidgets('loading and unavailable ask the store again', (tester) async {
    final support = FakeSupportActions(
      availability: SupportAvailability.loading,
      price: null,
    );
    final f = ShellFixture(support: support);
    await pumpScreen(tester, SupportAndRateScreen(services: f.services));
    expect(support.calls, ['refresh']);
    expect(find.text('Getting the price…'), findsOneWidget);
    support.update(availability: SupportAvailability.unavailable);
    await tester.pump();
    expect(
      find.text('The store isn’t available right now. Try again later.'),
      findsOneWidget,
    );
    expect(find.text('Restore purchase'), findsOneWidget);
  });

  testWidgets('a supporter sees thanks and no refresh', (tester) async {
    final support = FakeSupportActions(
      availability: SupportAvailability.unavailable,
      isSupporter: true,
    );
    final f = ShellFixture(support: support);
    await pumpScreen(tester, SupportAndRateScreen(services: f.services));
    expect(support.calls, isEmpty);
    expect(find.text('You support this app. Thank you!'), findsOneWidget);
  });

  testWidgets('Android: Rate opens the Play listing, then the web page', (
    tester,
  ) async {
    final f = ShellFixture();
    await pumpScreen(tester, SupportAndRateScreen(services: f.services));
    await tester.tap(find.text('Rate on Google Play'));
    await tester.pumpAndSettle();
    expect(f.port.launched.single.toString(), startsWith('market://details'));

    f.port.opens = false;
    await tester.tap(find.text('Rate on Google Play'));
    await tester.pumpAndSettle();
    expect(f.port.launched.last.host, 'play.google.com');
    expect(find.text('Couldn’t open the link.'), findsOneWidget);
  });

  testWidgets('iOS: no Rate row before the App Store id exists', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final f = ShellFixture();
      await pumpScreen(tester, SupportAndRateScreen(services: f.services));
      expect(find.textContaining('Rate'), findsNothing);
      expect(find.text('Restore purchase'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('iOS: Rate opens the App Store review page', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final f = ShellFixture(appStoreId: '123456');
      await pumpScreen(tester, SupportAndRateScreen(services: f.services));
      await tester.tap(find.text('Rate on the App Store'));
      await tester.pumpAndSettle();
      expect(
        f.port.launched.single.toString(),
        'https://apps.apple.com/app/id123456?action=write-review',
      );
      expect(find.text('Couldn’t open the link.'), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('an app that sells nothing: free line and Rate, no store', (
    tester,
  ) async {
    final support = FakeSupportActions(
      availability: SupportAvailability.unavailable,
      price: null,
      sellsNothing: true,
    );
    final f = ShellFixture(support: support);
    await pumpScreen(tester, SupportAndRateScreen(services: f.services));
    expect(support.calls, isEmpty); // no refresh
    expect(
      find.text('This app is free, with no ads and no tracking.'),
      findsOneWidget,
    );
    expect(find.textContaining('purchase'), findsNothing);
    expect(find.textContaining('store'), findsNothing);
    expect(find.textContaining('Support'), findsOneWidget); // the title
    expect(find.text('Restore purchase'), findsNothing);

    f.port.opens = false;
    await tester.tap(find.text('Rate on Google Play'));
    await tester.pumpAndSettle();
    expect(f.port.launched.last.host, 'play.google.com');
    expect(find.text('Couldn’t open the link.'), findsOneWidget);
  });

  testWidgets('sells nothing, iOS before the App Store id: the line only', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final f = ShellFixture(support: FakeSupportActions(sellsNothing: true));
      await pumpScreen(tester, SupportAndRateScreen(services: f.services));
      expect(find.textContaining('Rate'), findsNothing);
      expect(find.text('Restore purchase'), findsNothing);
      expect(find.textContaining('free'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('sells nothing: the line in pt and es', (tester) async {
    const lines = {
      'pt': 'Este app é gratuito, sem anúncios e sem rastreamento.',
      'es': 'Esta app es gratuita, sin anuncios y sin rastreo.',
    };
    for (final MapEntry(key: locale, value: line) in lines.entries) {
      final f = ShellFixture(support: FakeSupportActions(sellsNothing: true));
      await pumpScreen(
        tester,
        SupportAndRateScreen(services: f.services),
        locale: Locale(locale),
      );
      expect(find.text(line), findsOneWidget);
    }
  });

  testWidgets('sells nothing: passes the accessibility suite', (tester) async {
    final f = ShellFixture(support: FakeSupportActions(sellsNothing: true));
    await pumpScreen(tester, SupportAndRateScreen(services: f.services));
    await expectAccessible(tester);
  });

  testWidgets('passes the accessibility suite', (tester) async {
    final f = ShellFixture();
    await pumpScreen(tester, SupportAndRateScreen(services: f.services));
    await expectAccessible(tester);
  });

  testScreenGoldens(
    'support and rate',
    () => SupportAndRateScreen(services: ShellFixture().services),
    file: 'support_and_rate',
    variants: goldenVariants(),
  );

  testScreenGoldens(
    'support and rate, sells nothing',
    () => SupportAndRateScreen(
      services: ShellFixture(support: FakeSupportActions(sellsNothing: true))
          .services,
    ),
    file: 'support_and_rate_free',
    variants: goldenVariants(),
  );
}
