import 'package:flutter_test/flutter_test.dart';

/// The accessibility suite every screen and component passes (ENGINEERING
/// §12): Android and iOS tap-target sizes, labelled tap targets and text
/// contrast. Turns semantics on for the check if the test hasn't.
Future<void> expectAccessible(WidgetTester tester) async {
  final handle = tester.ensureSemantics();
  try {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  } finally {
    handle.dispose();
  }
}

/// Sets platform accessibility features for this test, e.g. [screenReader]
/// (TalkBack or VoiceOver on, which Flutter reports as
/// `MediaQuery.accessibleNavigation`). A feature left null keeps its current
/// value, so this combines with a golden variant's high contrast. Reset when
/// the test ends.
void setAccessibility(
  WidgetTester tester, {
  bool? highContrast,
  bool? screenReader,
  bool? reduceMotion,
  bool? boldText,
}) {
  final now = tester.platformDispatcher.accessibilityFeatures;
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(
        highContrast: highContrast ?? now.highContrast,
        accessibleNavigation: screenReader ?? now.accessibleNavigation,
        disableAnimations: reduceMotion ?? now.disableAnimations,
        boldText: boldText ?? now.boldText,
      );
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}
