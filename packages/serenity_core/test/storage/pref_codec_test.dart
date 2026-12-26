import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';

enum _Kind { run, ride }

class _Totals {
  const _Totals(this.byKind);
  final Map<String, int> byKind;

  static Result<_Totals> fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      return const Result.error(FormatException('Not a map'));
    }
    final out = <String, int>{};
    for (final MapEntry(:key, :value) in json.entries) {
      if (value is! int) {
        return const Result.error(FormatException('Not an int'));
      }
      out[key] = value;
    }
    return Result.ok(_Totals(out));
  }

  static Object? toJson(_Totals t) => t.byKind;
}

void main() {
  late MemoryKeyValueStore store;

  setUp(() => store = MemoryKeyValueStore());

  Future<Object?> roundTrip<T>(PrefCodec<T> codec, T value) async {
    expect(await codec.write(store, 'k', value), isA<Ok<void>>());
    final stored = store.get('k')!;
    return (codec.decode(stored) as Ok<T>).value;
  }

  void expectCorrupt<T>(PrefCodec<T> codec, List<Object> stored) {
    for (final s in stored) {
      expect(codec.decode(s), isA<Error<T>>(), reason: '$s');
    }
  }

  test('bool', () async {
    expect(await roundTrip(PrefCodec.boolean, true), true);
    expect(store.get('k'), true);
    expectCorrupt(PrefCodec.boolean, [1, 'true', 0.0]);
  });

  test('int', () async {
    expect(await roundTrip(PrefCodec.integer, -3), -3);
    expectCorrupt(PrefCodec.integer, [1.5, '3', false]);
  });

  test('double, accepting an int read back', () async {
    expect(await roundTrip(PrefCodec.float64, 2.5), 2.5);
    expect((PrefCodec.float64.decode(2) as Ok<double>).value, 2.0);
    expectCorrupt(PrefCodec.float64, ['2.5', true]);
  });

  test('String', () async {
    expect(await roundTrip(PrefCodec.string, 'héllo'), 'héllo');
    expectCorrupt(PrefCodec.string, [1, true]);
  });

  test('enum by name', () async {
    // Built at run time too, so the constructor itself runs under coverage.
    final codec = EnumByNameCodec<_Kind>(List.of(_Kind.values));
    expect(await roundTrip(codec, _Kind.ride), _Kind.ride);
    expect(store.get('k'), 'ride');
    expectCorrupt(codec, ['walk', 1, 'Ride']);
  });

  test('json map family', () async {
    final codec = JsonPrefCodec<_Totals>(
      fromJson: _Totals.fromJson,
      // A closure, so the codec is built at run time and covered.
      toJson: (t) => _Totals.toJson(t),
    );
    final back = await roundTrip(codec, const _Totals({'run': 3, 'ride': 1}));
    expect((back! as _Totals).byKind, {'run': 3, 'ride': 1});
    expect(store.get('k'), '{"run":3,"ride":1}');
    expectCorrupt(codec, [
      42, // not a string
      '{"run":', // not JSON
      '[1, 2]', // JSON, wrong shape
      '{"run": "3"}', // wrong value type
    ]);
  });

  test('write failures come back as errors', () async {
    store.writeError = const FormatException('read-only');
    expect(await PrefCodec.boolean.write(store, 'k', true), isA<Error<void>>());
    expect(store.values, isEmpty);
  });
}
