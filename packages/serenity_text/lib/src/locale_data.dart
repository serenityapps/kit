import 'package:intl/intl.dart';
import 'package:intl/number_symbols.dart';
import 'package:intl/number_symbols_data.dart';

/// The intl number symbols for [locale] ("en", "en-US", "pt_BR", ...).
///
/// Falls back from the full tag to its language ("es-AR" reads "es") and then
/// to "en", so an unknown locale never throws.
NumberSymbols numberSymbolsFor(String locale) {
  final name = Intl.verifiedLocale(
    locale,
    NumberFormat.localeExists,
    onFailure: (_) => 'en',
  )!;
  return numberFormatSymbols[name] as NumberSymbols;
}

/// The zero digits of the decimal digit blocks the kit reads and writes:
/// ASCII, Arabic-Indic, extended Arabic-Indic, Devanagari, Bengali, Myanmar
/// and fullwidth.
const digitZeros = <int>[0x30, 0x660, 0x6F0, 0x966, 0x9E6, 0x1040, 0xFF10];

/// [c] as an ASCII digit code unit when it is a digit of a known block, else -1.
int asciiDigit(int c) {
  for (final zero in digitZeros) {
    if (c >= zero && c <= zero + 9) return 0x30 + c - zero;
  }
  return -1;
}

/// The region subtag of a BCP 47 [tag], uppercase: an ISO 3166 alpha-2 code
/// or a UN M.49 number ("419"); null if the tag has none.
///
/// Accepts "-" or "_" between subtags, a script ("zh-Hant-TW") and trailing
/// variants or extensions ("en-US-u-ca-gregory").
String? regionOf(String tag) {
  final parts = tag.trim().split(RegExp('[-_]'));
  var i = 1;
  if (i < parts.length && RegExp(r'^[A-Za-z]{4}$').hasMatch(parts[i])) i++;
  if (i < parts.length && RegExp(r'^([A-Za-z]{2}|\d{3})$').hasMatch(parts[i])) {
    return parts[i].toUpperCase();
  }
  return null;
}
