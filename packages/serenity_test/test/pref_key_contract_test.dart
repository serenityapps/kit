import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_test/serenity_test.dart';

enum _Theme { light, dark }

void main() {
  test('an int key meets the contract', () async {
    await expectPrefKeyContract(
      const PrefKey<int>(
        'precision',
        version: 1,
        fallback: 4,
        codec: PrefCodec.integer,
      ),
      samples: [0, 7, -1],
      corrupt: ['seven', true],
      appKey: 'units',
    );
  });

  test('an enum key in the device-local store meets the contract', () async {
    await expectPrefKeyContract(
      const PrefKey<_Theme>(
        'theme',
        version: 2,
        fallback: _Theme.light,
        codec: EnumByNameCodec(_Theme.values),
        store: PrefStore.deviceLocal,
      ),
      samples: [_Theme.dark],
      corrupt: ['purple', 3],
    );
  });

  test('a key with a bad name fails the contract', () async {
    await expectLater(
      expectPrefKeyContract(
        const PrefKey<bool>(
          'Bad-name',
          version: 1,
          fallback: false,
          codec: PrefCodec.boolean,
        ),
        samples: [true],
      ),
      throwsA(isA<TestFailure>()),
    );
  });
}
