import 'package:intl/number_symbols.dart';
import 'package:meta/meta.dart';

import 'locale_data.dart';

/// Why [LocaleNumberParser.parse] could not read a number.
enum NumberInvalidReason {
  /// Nothing but whitespace.
  empty,

  /// The start of a number and nothing more: "-", ".", "1/". Apps usually
  /// show no error while the user is still typing one.
  incomplete,

  /// The text does not start with a number ("abc", "km 5").
  notANumber,

  /// Separators that form no number in any reading ("1,2,3", "12 34", "1..2").
  misplacedSeparator,

  /// A fraction with a zero denominator ("1/0").
  divisionByZero,

  /// Too large for a double ("1e999").
  outOfRange,
}

/// The outcome of [LocaleNumberParser.parse]: [NumberOk] or [NumberInvalid].
@immutable
sealed class NumberParse {
  const NumberParse();
}

/// A number was read.
final class NumberOk extends NumberParse {
  const NumberOk(this.value, {this.readAs, this.ignoredSuffix});

  /// The number. Never NaN or infinite; never negative zero.
  final double value;

  /// Equal to [value] when a separator was read as grouping ("1,000" in en),
  /// so the app can show "Read as 1000"; null otherwise.
  final double? readAs;

  /// Trailing text after the number, trimmed ("5 km" gives "km"); null if none.
  final String? ignoredSuffix;

  @override
  bool operator ==(Object other) =>
      other is NumberOk &&
      other.value == value &&
      other.readAs == readAs &&
      other.ignoredSuffix == ignoredSuffix;

  @override
  int get hashCode => Object.hash(value, readAs, ignoredSuffix);

  @override
  String toString() =>
      'NumberOk($value, readAs: $readAs, ignoredSuffix: $ignoredSuffix)';
}

/// No number could be read; see [reason].
final class NumberInvalid extends NumberParse {
  const NumberInvalid(this.reason);

  final NumberInvalidReason reason;

  @override
  bool operator ==(Object other) =>
      other is NumberInvalid && other.reason == reason;

  @override
  int get hashCode => reason.hashCode;

  @override
  String toString() => 'NumberInvalid(${reason.name})';
}

/// Reads numbers the way people type and paste them.
///
/// - Decimal mark and grouping per locale, with a forgiving fallback: the
///   locale wins, and a single "." or "," followed by exactly three digits is
///   grouping only if it is the locale's grouping mark ("1,000" is 1000 in en
///   and 1 in pt; "1,5" is 1.5 in both). When both marks appear, the last one
///   is the decimal mark ("1.234,5" is 1234.5 in any locale). A mark that
///   repeats is grouping. Spaces (including no-break and thin spaces) and
///   apostrophes are always grouping.
/// - A sign: "-", "+", the Unicode minus and dashes.
/// - Fractions: "3/4", "1 1/2", "1½" and the other vulgar fraction characters.
/// - Exponents: "1.5E-7", as SignificantFormatter writes them.
/// - Digits from the Arabic-Indic, Devanagari, Bengali, Myanmar and fullwidth
///   blocks; bidi marks are dropped.
/// - Trailing text: "5 km" reads 5 with ignoredSuffix "km".
class LocaleNumberParser {
  /// A parser for a BCP 47 [locale] ("en", "pt-BR", "es_MX"); unknown locales
  /// fall back to their language and then to "en".
  LocaleNumberParser(String locale) : this._(numberSymbolsFor(locale));

  LocaleNumberParser._(NumberSymbols symbols)
    : _group = _mark(symbols.GROUP_SEP),
      _decimal = _mark(symbols.DECIMAL_SEP);

  /// The locale's grouping mark, normalized like the input.
  final String _group;

  /// The locale's decimal mark, normalized like the input.
  final String _decimal;

  /// The locale's grouping mark; " " for any space.
  String get groupingMark => _group;

  /// The locale's decimal mark.
  String get decimalMark => _decimal;

  static String _mark(String symbol) =>
      _normalize(symbol).trim().isEmpty ? ' ' : _normalize(symbol);

  static final _exponent = RegExp(r'[eE][+-]?\d+');

  NumberParse parse(String input) {
    final s = _normalize(input).trim();
    if (s.isEmpty) return const NumberInvalid(NumberInvalidReason.empty);
    var i = 0;
    var negative = false;
    if (s[0] == '-' || s[0] == '+') {
      negative = s[0] == '-';
      i = 1;
      while (i < s.length && s[i] == ' ') {
        i++;
      }
    }
    final start = i;
    while (i < s.length && _isNumberChar(s.codeUnitAt(i))) {
      i++;
    }
    var body = s.substring(start, i);
    var rest = s.substring(i);
    String? exponent;
    if (body.isNotEmpty && !body.endsWith(' ')) {
      final m = _exponent.matchAsPrefix(rest);
      if (m != null) {
        exponent = m[0]!.substring(1);
        rest = rest.substring(m.end);
      }
    }
    body = body.trim();
    rest = rest.trim();
    final suffix = rest.isEmpty ? null : rest;
    if (!body.runes.any((c) => _isDigit(c) || _vulgar.containsKey(c))) {
      return NumberInvalid(
        suffix == null
            ? NumberInvalidReason.incomplete
            : NumberInvalidReason.notANumber,
      );
    }
    final _Read read;
    if (body.contains('/') || body.runes.any(_vulgar.containsKey)) {
      if (exponent != null) {
        return const NumberInvalid(NumberInvalidReason.misplacedSeparator);
      }
      switch (_readFraction(body)) {
        case final NumberInvalid invalid:
          return invalid;
        case NumberOk(:final value):
          read = _Read(value);
      }
    } else {
      final decimal = _readDecimal(body);
      if (decimal == null) {
        return const NumberInvalid(NumberInvalidReason.misplacedSeparator);
      }
      final value = double.parse(
        exponent == null ? decimal.$1 : '${decimal.$1}e$exponent',
      );
      read = _Read(value, grouped: decimal.$2);
    }
    if (!read.value.isFinite) {
      return const NumberInvalid(NumberInvalidReason.outOfRange);
    }
    final signed = read.value == 0
        ? 0.0
        : (negative ? -read.value : read.value);
    return NumberOk(
      signed,
      readAs: read.grouped ? signed : null,
      ignoredSuffix: suffix,
    );
  }

  /// Reads digits with ".", ",", " " and "'" separators. Returns the number in
  /// Dart syntax and whether a separator was read as grouping, or null.
  (String, bool)? _readDecimal(String body) {
    final groups = <String>[''];
    final seps = <String>[];
    var pending = '';
    for (final c in body.split('')) {
      if (_isDigit(c.codeUnitAt(0))) {
        if (pending.isNotEmpty) {
          seps.add(pending);
          groups.add('');
          pending = '';
        }
        groups.last += c;
      } else {
        pending += c;
      }
    }
    // A single trailing separator is the user still typing: "1," reads 1.
    if (pending.length > 1 || seps.any((sep) => sep.length > 1)) return null;
    if (groups.first.isEmpty) {
      // Leading separator: only ".5" or ",5".
      if (groups.length != 2 || (seps.first != '.' && seps.first != ',')) {
        return null;
      }
      return ('0.${groups[1]}', false);
    }
    final marks = seps.where((sep) => sep == '.' || sep == ',').toList();
    if (marks.isEmpty) return _assemble(groups, seps, null);
    final kinds = marks.toSet();
    if (kinds.length == 2) {
      final last = seps.lastIndexWhere((sep) => sep == '.' || sep == ',');
      if (marks.where((sep) => sep == seps[last]).length != 1) return null;
      return _assemble(groups, seps, last);
    }
    if (marks.length > 1) return _assemble(groups, seps, null);
    final k = seps.indexOf(marks.single);
    if (marks.single == _group && groups[k + 1].length == 3) {
      final asGrouping = _assemble(groups, seps, null);
      if (asGrouping != null) return asGrouping;
    }
    return _assemble(groups, seps, k);
  }

  /// Joins [groups] with the separator at [decimalAt] (if any) as the decimal
  /// mark and every other separator as grouping; null if the grouping is not
  /// in groups of three or a separator follows the decimal mark.
  static (String, bool)? _assemble(
    List<String> groups,
    List<String> seps,
    int? decimalAt,
  ) {
    final whole = decimalAt == null ? groups.length : decimalAt + 1;
    if (whole < groups.length - 1) return null;
    if (whole > 1 && groups.first.length > 3) return null;
    for (var g = 1; g < whole; g++) {
      if (groups[g].length != 3) return null;
    }
    final integer = groups.take(whole).join();
    final text = decimalAt == null ? integer : '$integer.${groups.last}';
    return (text, whole > 1);
  }

  /// Reads "a/b", "w a/b", "½" and "w½".
  static NumberParse _readFraction(String body) {
    const misplaced = NumberInvalid(NumberInvalidReason.misplacedSeparator);
    final runes = body.runes.toList();
    final vulgarAt = runes.indexWhere(_vulgar.containsKey);
    String? whole;
    double fraction;
    if (vulgarAt >= 0) {
      if (vulgarAt != runes.length - 1 || body.contains('/')) return misplaced;
      final before = String.fromCharCodes(runes.take(vulgarAt)).trim();
      whole = before.isEmpty ? null : before;
      fraction = _vulgar[runes.last]!;
    } else {
      final parts = body.split('/');
      if (parts.length != 2) return misplaced;
      final denominator = parts[1].trim();
      if (denominator.isEmpty) {
        return const NumberInvalid(NumberInvalidReason.incomplete);
      }
      final left = parts[0].trim().split(RegExp(' +'));
      if (left.length > 2) return misplaced;
      final numerator = left.last;
      whole = left.length == 2 ? left.first : null;
      if (!_allDigits(numerator) || !_allDigits(denominator)) return misplaced;
      final d = double.parse(denominator);
      if (d == 0)
        return const NumberInvalid(NumberInvalidReason.divisionByZero);
      fraction = double.parse(numerator) / d;
    }
    if (whole != null && !_allDigits(whole)) return misplaced;
    return NumberOk((whole == null ? 0 : double.parse(whole)) + fraction);
  }

  static bool _allDigits(String s) =>
      s.isNotEmpty && s.codeUnits.every(_isDigit);

  static bool _isDigit(int c) => c >= 0x30 && c <= 0x39;

  static bool _isNumberChar(int c) =>
      _isDigit(c) ||
      c == 0x2E || // .
      c == 0x2C || // ,
      c == 0x27 || // '
      c == 0x2F || // /
      c == 0x20 ||
      _vulgar.containsKey(c);

  /// Maps look-alike characters to the ASCII ones the parser reads.
  static String _normalize(String input) {
    final out = StringBuffer();
    for (final c in input.runes) {
      final digit = asciiDigit(c);
      if (digit >= 0) {
        out.writeCharCode(digit);
      } else if (_drop.contains(c)) {
        continue;
      } else {
        final mapped = _map[c];
        if (mapped != null) {
          out.write(mapped);
        } else if (_spaces.contains(c)) {
          out.write(' ');
        } else {
          out.writeCharCode(c);
        }
      }
    }
    return out.toString();
  }

  /// Bidi marks and zero-width characters.
  static const _drop = {
    0x200B, 0x200C, 0x200D, 0x200E, 0x200F, 0x061C, 0xFEFF, //
    0x202A, 0x202B, 0x202C, 0x202D, 0x202E, 0x2066, 0x2067, 0x2068, 0x2069,
  };

  static const _spaces = {
    0x09, 0xA0, 0x1680, 0x2000, 0x2001, 0x2002, 0x2003, 0x2004, 0x2005, //
    0x2006, 0x2007, 0x2008, 0x2009, 0x200A, 0x202F, 0x205F, 0x3000,
  };

  static const _map = {
    0x2212: '-', // minus sign
    0x2010: '-', // hyphen
    0x2011: '-', // non-breaking hyphen
    0x2012: '-', // figure dash
    0x2013: '-', // en dash
    0xFE63: '-', // small hyphen-minus
    0xFF0D: '-', // fullwidth hyphen-minus
    0xFF0B: '+', // fullwidth plus
    0x2044: '/', // fraction slash
    0x2215: '/', // division slash
    0xFF0F: '/', // fullwidth solidus
    0x2019: "'", // right single quotation mark (Swiss grouping)
    0x066B: '.', // Arabic decimal separator
    0x066C: ',', // Arabic thousands separator
    0xFF0E: '.', // fullwidth full stop
    0xFF0C: ',', // fullwidth comma
  };

  static const _vulgar = <int, double>{
    0x00BD: 1 / 2,
    0x2153: 1 / 3,
    0x2154: 2 / 3,
    0x00BC: 1 / 4,
    0x00BE: 3 / 4,
    0x2155: 1 / 5,
    0x2156: 2 / 5,
    0x2157: 3 / 5,
    0x2158: 4 / 5,
    0x2159: 1 / 6,
    0x215A: 5 / 6,
    0x2150: 1 / 7,
    0x215B: 1 / 8,
    0x215C: 3 / 8,
    0x215D: 5 / 8,
    0x215E: 7 / 8,
    0x2151: 1 / 9,
    0x2152: 1 / 10,
  };
}

final class _Read {
  const _Read(this.value, {this.grouped = false});
  final double value;
  final bool grouped;
}
