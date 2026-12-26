import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

void main() {
  testWidgets('expectAccessible passes an accessible button', (tester) async {
    await pumpSerenity(
      tester,
      SerenityButton(label: 'Convert', onPressed: () {}),
    );
    await expectAccessible(tester);
  });

  testWidgets('setAccessibility reports a screen reader', (tester) async {
    setAccessibility(tester, screenReader: true, reduceMotion: true);
    await pumpSerenity(tester, const SizedBox());
    final media = MediaQuery.of(tester.element(find.byType(SizedBox).last));
    expect(media.accessibleNavigation, isTrue);
    expect(media.disableAnimations, isTrue);
  });
}
