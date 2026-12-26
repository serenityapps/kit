import 'package:flutter/widgets.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_ui/serenity_ui.dart';

// Goldens for the components that existed before W1 (B10): four variants
// plus right-to-left each, and one tablet screen.
void main() {
  testGoldens(
    'buttons',
    () => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SerenityButton(label: 'Convert', onPressed: () {}),
        const SizedBox(height: SerenitySpacing.s),
        SerenityButton(
          label: 'All units',
          variant: SerenityButtonVariant.secondary,
          onPressed: () {},
        ),
        const SizedBox(height: SerenitySpacing.s),
        const SerenityButton(label: 'Unavailable', onPressed: null),
      ],
    ),
    file: 'button',
  );

  testGoldens(
    'list tile',
    () => SizedBox(
      width: 288,
      child: SerenityListTile(
        title: 'Length',
        subtitle: 'Metres, feet, miles',
        trailing: const Text('12'),
        onTap: () {},
      ),
    ),
    file: 'list_tile',
  );

  testGoldens(
    'number field with an error',
    () => SizedBox(
      width: 288,
      child: SerenityNumberField(
        label: 'Value',
        controller: TextEditingController(text: '12.5x'),
        errorText: 'Enter a number',
      ),
    ),
    file: 'number_field',
  );

  testGoldens(
    'scaffold',
    () => SerenityScaffold(
      title: 'Units',
      body: Center(
        child: SerenityButton(label: 'Convert', onPressed: () {}),
      ),
    ),
    file: 'scaffold',
    screen: true,
    variants: tabletVariant(),
  );

  testGoldens(
    'scaffold on a pushed screen: Back button',
    () => Navigator(
      onGenerateInitialRoutes: (_, _) => [
        SerenityPageRoute<void>(
          builder: (_) =>
              const SerenityScaffold(title: 'Units', body: SizedBox()),
        ),
        SerenityPageRoute<void>(
          builder: (_) => SerenityScaffold(
            title: 'From unit',
            backLabel: 'Back',
            body: Center(
              child: SerenityButton(label: 'Metre', onPressed: () {}),
            ),
          ),
        ),
      ],
    ),
    file: 'scaffold_back',
    screen: true,
  );
}
