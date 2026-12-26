import 'package:intl/number_symbols.dart';
import 'package:meta/meta.dart';

import 'locale_data.dart';

/// How many digits [SignificantFormatter] shows.
@immutable
final class DigitPrecision {
  /// Up to [maxSignificant] (1 to 15) significant digits, trailing zeros trimmed;
  /// scientific notation below 1e-6 and at or above 1e15 in magnitude.
  /// Whole digits are never rounded away, so 123456789012 stays whole.
  const DigitPrecision.auto({this.maxSignificant = 10})
    : decimals = null,
      assert(maxSignificant >= 1 && maxSignificant <= 15);

  /// Exactly [decimals] digits after the decimal mark (0 to 20).
  const DigitPrecision.fixed(int this.decimals)
    : maxSignificant = 10,
      assert(decimals >= 0 && decimals <= 20);

  /// Null for auto.
  final int? decimals;

  /// The significant-digit limit of auto; 10 for fixed (used only for the
  /// scientific fallback at 1e21 and above).
  final int maxSignificant;

  bool get isAuto => decimals == null;

  @override
  bool operator ==(Object other) =>
      other is DigitPrecision &&
      other.decimals == decimals &&
      other.maxSignificant == maxSignificant;

  @override
  int get hashCode => Object.hash(decimals, maxSignificant);

  @override
  String toString() => isAuto
      ? 'DigitPrecision.auto(maxSignificant: $maxSignificant)'
      : 'DigitPrecision.fixed($decimals)';
}

/// Formats doubles for people: locale decimal mark, grouping, minus sign and
/// digits, with [DigitPrecision] deciding how many digits show.
///
/// Digits come from Dart's correctly rounded `toStringAs*` methods, not from
/// intl's NumberFormat, which loses digits past about 15 fraction digits.
/// Grouping is in threes (the lakh pattern of en-IN is not applied).
class SignificantFormatter {
  /// A formatter for a BCP 47 [locale]; unknown locales fall back to their
  /// language and then to "en".
  SignificantFormatter(String locale) : _symbols = numberSymbolsFor(locale);

  final NumberSymbols _symbols;

  /// [v] formatted with precision [p]; [grouping] false leaves out the
  /// grouping marks (for "Read as 1234" hints and copy fields).
  String format(
    double v, {
    DigitPrecision p = const DigitPrecision.auto(),
    bool grouping = true,
  }) {
    if (v.isNaN) return _symbols.NAN;
    final negative = v < 0;
    final abs = v.abs();
    if (abs.isInfinite) {
      return '${negative ? _symbols.MINUS_SIGN : ''}${_symbols.INFINITY}';
    }
    final String plain;
    final decimals = p.decimals;
    if (decimals != null) {
      plain = abs >= 1e21
          ? _scientific(abs, p.maxSignificant)
          : abs.toStringAsFixed(decimals);
    } else if (abs == 0) {
      plain = '0';
    } else if (abs < 1e-6 || abs >= 1e15) {
      plain = _scientific(abs, p.maxSignificant);
    } else {
      // Digits after the mark so that maxSignificant digits show in all:
      // 1234.5678 (exponent 3) keeps 6, 0.00012345 (exponent -4) keeps 13.
      final fraction = p.maxSignificant - _exponentOf(abs) - 1;
      plain = _trimZeros(abs.toStringAsFixed(fraction < 0 ? 0 : fraction));
    }
    final isZero = !plain.codeUnits.any((c) => c > 0x30 && c <= 0x39);
    final sign = negative && !isZero ? _symbols.MINUS_SIGN : '';
    return '$sign${_localize(plain, grouping)}';
  }

  /// Power of ten of [abs]'s leading digit, exact (no log10 rounding).
  static int _exponentOf(double abs) {
    final e = abs.toStringAsExponential();
    return int.parse(e.substring(e.indexOf('e') + 1));
  }

  static String _scientific(double abs, int maxSignificant) {
    final e = abs.toStringAsExponential(maxSignificant - 1);
    final at = e.indexOf('e');
    final exponent = int.parse(e.substring(at + 1));
    return '${_trimZeros(e.substring(0, at))}E$exponent';
  }

  static String _trimZeros(String s) {
    if (!s.contains('.')) return s;
    var end = s.length;
    while (s.codeUnitAt(end - 1) == 0x30) {
      end--;
    }
    if (s.codeUnitAt(end - 1) == 0x2E) end--;
    return s.substring(0, end);
  }

  /// Replaces ".", "-" and ASCII digits in [plain] with the locale's symbols
  /// and groups the whole part.
  String _localize(String plain, bool grouping) {
    final at = plain.indexOf('E');
    final mantissa = at < 0 ? plain : plain.substring(0, at);
    final dot = mantissa.indexOf('.');
    var whole = dot < 0 ? mantissa : mantissa.substring(0, dot);
    if (grouping && whole.length > 3) {
      final out = StringBuffer();
      for (var i = 0; i < whole.length; i++) {
        if (i > 0 && (whole.length - i) % 3 == 0) out.write(_symbols.GROUP_SEP);
        out.write(whole[i]);
      }
      whole = out.toString();
    }
    final text = StringBuffer(_digits(whole));
    if (dot >= 0) {
      text
        ..write(_symbols.DECIMAL_SEP)
        ..write(_digits(mantissa.substring(dot + 1)));
    }
    if (at >= 0) {
      final exponent = plain.substring(at + 1);
      text
        ..write(_symbols.EXP_SYMBOL)
        ..write(exponent.startsWith('-') ? _symbols.MINUS_SIGN : '')
        ..write(_digits(exponent.replaceFirst('-', '')));
    }
    return text.toString();
  }

  String _digits(String ascii) {
    final zero = _symbols.ZERO_DIGIT.codeUnitAt(0);
    if (zero == 0x30) return ascii;
    return String.fromCharCodes(
      ascii.codeUnits.map((c) => c >= 0x30 && c <= 0x39 ? zero + c - 0x30 : c),
    );
  }
}
