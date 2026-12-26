import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/src/id_generator.dart' show uuidV4From;
import 'package:serenity_core/testing.dart';

final _shape = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

void main() {
  group('SecureIdGenerator', () {
    final IdGenerator ids = SecureIdGenerator();

    test('ids have the v4 version and RFC 4122 variant bits', () {
      for (var i = 0; i < 1000; i++) {
        final id = ids.uuidV4();
        expect(id, matches(_shape));
        final hex = id.replaceAll('-', '');
        expect(int.parse(hex[12], radix: 16), 4, reason: 'version nibble');
        expect(int.parse(hex[16], radix: 16) >> 2, 2, reason: 'variant bits');
      }
    });

    test('100k ids are unique', () {
      final seen = <String>{};
      for (var i = 0; i < 100000; i++) {
        seen.add(ids.uuidV4());
      }
      expect(seen, hasLength(100000));
    });
  });

  group('SeededIdGenerator', () {
    test('the same seed gives the same ids', () {
      final a = SeededIdGenerator(42);
      final b = SeededIdGenerator(42);
      final c = SeededIdGenerator(43);
      final first = [for (var i = 0; i < 5; i++) a.uuidV4()];
      expect([for (var i = 0; i < 5; i++) b.uuidV4()], first);
      expect([for (var i = 0; i < 5; i++) c.uuidV4()], isNot(first));
      expect(SeededIdGenerator().uuidV4(), SeededIdGenerator(0).uuidV4());
    });

    test('ids are v4 and 100k of them are unique', () {
      final ids = SeededIdGenerator(7);
      final seen = <String>{};
      for (var i = 0; i < 100000; i++) {
        final id = ids.uuidV4();
        if (i < 1000) expect(id, matches(_shape));
        seen.add(id);
      }
      expect(seen, hasLength(100000));
    });
  });

  test('version and variant bits are forced whatever the random bytes', () {
    expect(uuidV4From(_Constant(0)), '00000000-0000-4000-8000-000000000000');
    expect(uuidV4From(_Constant(255)), 'ffffffff-ffff-4fff-bfff-ffffffffffff');
  });

  test('core re-exports the serenity_time Clock', () {
    const Clock clock = SystemClock();
    expect(clock.now(), isA<DateTime>());
  });
}

class _Constant implements Random {
  _Constant(this.value);

  final int value;

  @override
  int nextInt(int max) => value;

  @override
  bool nextBool() => throw UnimplementedError();

  @override
  double nextDouble() => throw UnimplementedError();
}
