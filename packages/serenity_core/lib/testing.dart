/// Test-only library of serenity_core: fakes of its interfaces.
library;

import 'dart:math';

import 'src/id_generator.dart';

/// A deterministic [IdGenerator] for tests: the same [seed] gives the same
/// sequence of version 4 UUIDs. Never use it in app code.
final class SeededIdGenerator implements IdGenerator {
  SeededIdGenerator([int seed = 0]) : _random = Random(seed);

  final Random _random;

  @override
  String uuidV4() => uuidV4From(_random);
}
