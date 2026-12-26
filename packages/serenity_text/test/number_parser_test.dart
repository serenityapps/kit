import 'package:serenity_text/serenity_text.dart';
import 'package:test/test.dart';

const _empty = NumberInvalid(NumberInvalidReason.empty);
const _incomplete = NumberInvalid(NumberInvalidReason.incomplete);
const _nan = NumberInvalid(NumberInvalidReason.notANumber);
const _misplaced = NumberInvalid(NumberInvalidReason.misplacedSeparator);
const _divZero = NumberInvalid(NumberInvalidReason.divisionByZero);
const _range = NumberInvalid(NumberInvalidReason.outOfRange);

NumberOk _ok(double v, {String? suffix}) => NumberOk(v, ignoredSuffix: suffix);
NumberOk _grouped(double v, {String? suffix}) =>
    NumberOk(v, readAs: v, ignoredSuffix: suffix);

/// (locale, input, expected). en = 1,234.5; pt = 1.234,5; es (Spain data,
/// also Argentina etc.) = 1.234,5; es-MX = 1,234.5; pt-PT groups with a space.
final _table = <(String, String, NumberParse)>[
  // The "1,000" bug: today's app reads it as 1 in en.
  ('en', '1,000', _grouped(1000)),
  ('en', '1,000,000', _grouped(1000000)),
  ('en', '1,234.5', _grouped(1234.5)),
  ('en', '1,5', _ok(1.5)),
  ('en', '1,23', _ok(1.23)),
  ('en', '1.234', _ok(1.234)),
  ('en', '1234,567', _ok(1234.567)),
  ('en', '1.234,5', _grouped(1234.5)),
  ('en', '1.000.000', _grouped(1000000)),
  ('en', '0.5', _ok(0.5)),
  ('en', '.5', _ok(0.5)),
  ('en', '5.', _ok(5)),
  ('en', '1,000,', _grouped(1000)),
  ('en', '1 234', _grouped(1234)),
  ('en', '1 234.5', _grouped(1234.5)),
  ('en', '1\u00a0234,5', _grouped(1234.5)),
  ('en', "1'234.5", _grouped(1234.5)),
  ('en', '1\u2019234', _grouped(1234)),
  ('en', '  42  ', _ok(42)),
  ('en', '-2', _ok(-2)),
  ('en', '\u22122', _ok(-2)),
  ('en', '\u2013 3.5', _ok(-3.5)),
  ('en', '+7', _ok(7)),
  ('en', '-0', _ok(0)),
  ('en', '3/4', _ok(0.75)),
  ('en', '1 1/2', _ok(1.5)),
  ('en', '-1 1/2', _ok(-1.5)),
  ('en', '1 1/2 cups', _ok(1.5, suffix: 'cups')),
  ('en', '1\u20444', _ok(0.25)),
  ('en', '\u00bd', _ok(0.5)),
  ('en', '2\u00bc', _ok(2.25)),
  ('en', '2 \u00be', _ok(2.75)),
  ('en', '5 km', _ok(5, suffix: 'km')),
  ('en', '5km', _ok(5, suffix: 'km')),
  ('en', '1,000 ft', _grouped(1000, suffix: 'ft')),
  ('en', '72 °F', _ok(72, suffix: '°F')),
  ('en', '5 eggs', _ok(5, suffix: 'eggs')),
  ('en', '5eggs', _ok(5, suffix: 'eggs')),
  ('en', '1.5E-7', _ok(1.5e-7)),
  ('en', '2e3', _ok(2000)),
  ('en', '1.23E+20 m', _ok(1.23e20, suffix: 'm')),
  ('en', '1e999', _range),
  ('en', '', _empty),
  ('en', '   ', _empty),
  ('en', '-', _incomplete),
  ('en', '.', _incomplete),
  ('en', '1/', _incomplete),
  ('en', 'abc', _nan),
  ('en', 'km 5', _nan),
  ('en', '-km', _nan),
  ('en', '1,2,3', _misplaced),
  ('en', '12 34', _misplaced),
  ('en', '1..2', _misplaced),
  ('en', '1,234.5.6', _misplaced),
  ('en', '1.234,567,8', _misplaced),
  ('en', '1234,567,890', _misplaced),
  ('en', '1,5 000', _misplaced),
  ('en', "'5", _misplaced),
  ('en', '.5.3', _misplaced),
  ('en', '1/0', _divZero),
  ('en', '1/2/3', _misplaced),
  ('en', '1.5/2', _misplaced),
  ('en', '1 2 3/4', _misplaced),
  ('en', '1.5 1/2', _misplaced),
  ('en', '\u00bd2', _misplaced),
  ('en', '1/2\u00bd', _misplaced),
  ('en', '1/2e3', _misplaced),
  ('pt', '1.000', _grouped(1000)),
  ('pt', '1,000', _ok(1)),
  ('pt', '1,5', _ok(1.5)),
  ('pt', '1.234,5', _grouped(1234.5)),
  ('pt', '1.5', _ok(1.5)),
  ('pt', '1 234,5', _grouped(1234.5)),
  ('pt', '1,234.5', _grouped(1234.5)),
  ('pt', '3/4', _ok(0.75)),
  ('pt', '1 1/2 xícara', _ok(1.5, suffix: 'xícara')),
  ('pt', '-0,25', _ok(-0.25)),
  ('pt', '1,23E-7', _ok(1.23e-7)),
  ('pt-BR', '2.500 km', _grouped(2500, suffix: 'km')),
  ('pt-PT', '1\u00a0234,5', _grouped(1234.5)),
  ('pt-PT', '1.234', _ok(1.234)),
  ('pt-PT', '1,234', _ok(1.234)),
  ('es', '1.000', _grouped(1000)),
  ('es', '1,5', _ok(1.5)),
  ('es', '2.345,67', _grouped(2345.67)),
  ('es', '1 1/2 taza', _ok(1.5, suffix: 'taza')),
  ('es-AR', '1.000,5', _grouped(1000.5)),
  ('es-MX', '1,000', _grouped(1000)),
  ('es-MX', '1.000', _ok(1)),
  ('es_419', '1,234.56', _grouped(1234.56)),
  ('es-ES', '5 km', _ok(5, suffix: 'km')),
  // Other scripts and look-alikes.
  ('en', '\u0661\u0662\u0663', _ok(123)),
  ('en', '\uff11\uff12', _ok(12)),
  ('ar-EG', '\u0661\u066b\u0665', _ok(1.5)),
  ('en', '\u200e-5', _ok(-5)),
  ('fr', '1\u202f234,5', _grouped(1234.5)),
  ('de-CH', "1'234.5", _grouped(1234.5)),
  ('xx', '1,000', _grouped(1000)),
];

void main() {
  test('the table has at least 40 cases in en, pt and es', () {
    for (final lang in ['en', 'pt', 'es']) {
      expect(_table.where((r) => r.$1.startsWith(lang)), isNotEmpty);
    }
    expect(_table.length, greaterThanOrEqualTo(40));
  });

  for (final (locale, input, expected) in _table) {
    test('$locale: "$input" → $expected', () {
      expect(LocaleNumberParser(locale).parse(input), expected);
    });
  }

  test('negative zero reads as zero', () {
    final r = LocaleNumberParser('en').parse('-0.0') as NumberOk;
    expect(r.value.isNegative, isFalse);
  });

  test('marks per locale', () {
    expect(LocaleNumberParser('en-US').groupingMark, ',');
    expect(LocaleNumberParser('en-US').decimalMark, '.');
    expect(LocaleNumberParser('pt-BR').groupingMark, '.');
    expect(LocaleNumberParser('pt-BR').decimalMark, ',');
    expect(LocaleNumberParser('pt-PT').groupingMark, ' ');
    expect(LocaleNumberParser('de-CH').groupingMark, "'");
  });

  test('value types', () {
    const a = NumberOk(1, readAs: 1, ignoredSuffix: 'km');
    expect(a, const NumberOk(1, readAs: 1, ignoredSuffix: 'km'));
    expect(
      a.hashCode,
      const NumberOk(1, readAs: 1, ignoredSuffix: 'km').hashCode,
    );
    expect(a, isNot(const NumberOk(1)));
    expect(a.toString(), 'NumberOk(1.0, readAs: 1.0, ignoredSuffix: km)');
    expect(_empty, const NumberInvalid(NumberInvalidReason.empty));
    expect(_empty, isNot(_nan));
    expect(_empty.hashCode, NumberInvalidReason.empty.hashCode);
    expect(_empty.toString(), 'NumberInvalid(empty)');
  });
}
