import 'dart:math';

/// Makes the ids of new rows, intake file names and sessions. Held in the
/// app's dependencies so tests can swap in `SeededIdGenerator` from
/// `package:serenity_core/testing.dart`.
abstract interface class IdGenerator {
  /// A random RFC 4122 version 4 UUID in lower-case 8-4-4-4-12 hex form.
  String uuidV4();
}

/// The real [IdGenerator]: version 4 UUIDs from `Random.secure()`.
final class SecureIdGenerator implements IdGenerator {
  SecureIdGenerator() : _random = Random.secure();

  final Random _random;

  @override
  String uuidV4() => uuidV4From(_random);
}

/// A version 4 UUID built from 16 bytes of [random]. Shared by
/// [SecureIdGenerator] and the seeded test generator; not exported.
String uuidV4From(Random random) {
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 10 (RFC 4122)
  final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')];
  return '${hex.sublist(0, 4).join()}-${hex.sublist(4, 6).join()}-'
      '${hex.sublist(6, 8).join()}-${hex.sublist(8, 10).join()}-'
      '${hex.sublist(10).join()}';
}
