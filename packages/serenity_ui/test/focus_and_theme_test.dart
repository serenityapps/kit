import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

Widget _host(Widget child) => SerenityApp(
  title: 'test',
  home: SerenityScaffold(
    title: 'Screen',
    body: Center(child: child),
  ),
);

void main() {
  testWidgets('button shows a focus ring and activates from the keyboard', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(SerenityButton(label: 'Go', onPressed: () => taps++)),
    );

    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    final border = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .map((b) => (b.decoration as BoxDecoration).border)
        .whereType<Border>()
        .firstWhere((b) => b.top.width == 3);
    expect(border.top.width, 3);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(taps, 1);
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  testWidgets('list tile shows its trailing widget', (tester) async {
    await tester.pumpWidget(
      _host(
        SerenityListTile(
          title: 'Length',
          trailing: const Text('m'),
          onTap: () {},
        ),
      ),
    );
    expect(find.text('m'), findsOneWidget);
  });

  testWidgets('theme notifies dependents only when its data changes', (
    tester,
  ) async {
    _Probe.builds = 0;
    Widget themed(SerenityThemeData data) => Directionality(
      textDirection: TextDirection.ltr,
      child: SerenityTheme(data: data, child: const _Probe()),
    );

    const light = SerenityThemeData(colors: SerenityColors.light);
    const dark = SerenityThemeData(colors: SerenityColors.dark);
    await tester.pumpWidget(themed(light));
    await tester.pumpWidget(themed(light));
    expect(_Probe.builds, 1);
    await tester.pumpWidget(themed(dark));
    expect(_Probe.builds, 2);
  });
}

class _Probe extends StatelessWidget {
  const _Probe();

  static int builds = 0;

  @override
  Widget build(BuildContext context) {
    SerenityTheme.of(context);
    builds++;
    return const SizedBox();
  }
}
