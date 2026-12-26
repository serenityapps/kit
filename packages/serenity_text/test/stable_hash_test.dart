import 'package:serenity_text/serenity_text.dart';
import 'package:test/test.dart';

void main() {
  // FNV-1a 64 vectors: the first four are from the FNV reference test suite
  // (isthe.com/chongo/tech/comp/fnv); the UTF-8 ones were computed with an
  // independent implementation and pin the byte encoding.
  final vectors = <(String, String)>[
    ('', 'cbf29ce484222325'),
    ('a', 'af63dc4c8601ec8c'),
    ('foobar', '85944171f73967e8'),
    ('chongo was here!\n', '46810940eff5f915'),
    ('b', 'af63df4c8601f1a5'),
    ('ação', '74b2e70b31a1c349'),
    ('en|voice-1|Take your pills', 'cc4d7c13fee4f8dc'),
    ('日本語', 'ee9ee2b5c854ef87'),
    ('😀', 'feff073875020288'),
  ];
  for (final (input, hash) in vectors) {
    test('"$input"', () => expect(stableHash(input), hash));
  }

  test('always 16 lowercase hex digits', () {
    for (var i = 0; i < 200; i++) {
      expect(stableHash('$i'), matches(RegExp(r'^[0-9a-f]{16}$')));
    }
  });
}
