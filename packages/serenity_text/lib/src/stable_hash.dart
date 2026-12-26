import 'dart:convert';

/// FNV-1a 64-bit hash of [s]'s UTF-8 bytes, as 16 lowercase hex digits.
///
/// The only hash allowed in anything persisted (file names, cache keys,
/// stored ids): unlike `hashCode` or `Object.hash` it is the same on every
/// run, platform and Dart version. Not a cryptographic hash. Relies on
/// 64-bit wrapping int arithmetic (Dart VM and AOT; not dart2js).
String stableHash(String s) {
  var hash = 0xcbf29ce484222325; // FNV-1a 64 offset basis
  for (final byte in utf8.encode(s)) {
    hash ^= byte;
    hash *= 0x100000001b3; // FNV 64 prime; wraps modulo 2^64
  }
  return (hash >>> 32).toRadixString(16).padLeft(8, '0') +
      (hash & 0xffffffff).toRadixString(16).padLeft(8, '0');
}
