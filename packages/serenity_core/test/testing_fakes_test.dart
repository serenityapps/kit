import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';

void main() {
  test('MemoryKeyValueStore stores every type and fails on demand', () async {
    final store = MemoryKeyValueStore();
    await store.setBool('b', true);
    await store.setInt('i', 1);
    await store.setDouble('d', 1.5);
    await store.setString('s', 's');
    expect(store.values, {'b': true, 'i': 1, 'd': 1.5, 's': 's'});
    await store.remove('b');
    expect(store.get('b'), isNull);
    store.writeError = const FormatException('no');
    expect(await store.setInt('i', 2), isA<Error<void>>());
    expect(store.get('i'), 1);
  });

  test(
    'MemoryKeyValueBackend stores every type and throws on demand',
    () async {
      final backend = MemoryKeyValueBackend();
      await backend.setBool('b', true);
      await backend.setInt('i', 1);
      await backend.setDouble('d', 1.5);
      await backend.setString('s', 's');
      await backend.remove('b');
      expect(backend.keys, {'i', 'd', 's'});
      backend.writeError = const FormatException('no');
      expect(() => backend.setString('s', 't'), throwsFormatException);
      expect(backend.get('s'), 's');
    },
  );

  test('memoryPrefs defaults to the app key "test"', () {
    expect(memoryPrefs().appKey, 'test');
  });
}
