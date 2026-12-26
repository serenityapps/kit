import 'package:serenity_text/serenity_text.dart';
import 'package:test/test.dart';

void main() {
  final en = SignificantFormatter('en');
  final pt = SignificantFormatter('pt-BR');

  group('auto (10 significant digits)', () {
    final cases = <(double, String, String)>[
      (0, '0', '0'),
      (-0.0, '0', '0'),
      (1, '1', '1'),
      (212, '212', '212'),
      (1234.5, '1,234.5', '1.234,5'),
      (-1234.5, '-1,234.5', '-1.234,5'),
      (0.30000000000000004, '0.3', '0,3'),
      (1 / 3, '0.3333333333', '0,3333333333'),
      (2 / 3, '0.6666666667', '0,6666666667'),
      (3.280839895013123, '3.280839895', '3,280839895'),
      (1234567.891234, '1,234,567.891', '1.234.567,891'),
      (123456789012, '123,456,789,012', '123.456.789.012'),
      (999999999999999, '999,999,999,999,999', '999.999.999.999.999'),
      (9.99999999999, '10', '10'),
      (0.000123456789012, '0.000123456789', '0,000123456789'),
      (0.000001, '0.000001', '0,000001'),
      (0.0000009, '9E-7', '9E-7'),
      (1.23456789012e-9, '1.23456789E-9', '1,23456789E-9'),
      (-2.5e-8, '-2.5E-8', '-2,5E-8'),
      (1e15, '1E15', '1E15'),
      (6.02214076e23, '6.02214076E23', '6,02214076E23'),
      (1.79e308, '1.79E308', '1,79E308'),
    ];
    for (final (v, inEn, inPt) in cases) {
      test('$v', () {
        expect(en.format(v), inEn);
        expect(pt.format(v), inPt);
      });
    }
  });

  test('a smaller significant-digit limit', () {
    const p = DigitPrecision.auto(maxSignificant: 3);
    expect(en.format(3.280839895013123, p: p), '3.28');
    expect(en.format(1234.5, p: p), '1,235');
    expect(en.format(0.00012345, p: p), '0.000123');
    expect(en.format(1.23456e-9, p: p), '1.23E-9');
  });

  group('fixed decimals', () {
    final cases = <(double, int, String, String)>[
      (3.14159, 2, '3.14', '3,14'),
      (3.1, 2, '3.10', '3,10'),
      (2.5, 0, '3', '3'),
      (1234.5678, 3, '1,234.568', '1.234,568'),
      (-0.001, 2, '0.00', '0,00'),
      (-1.005, 1, '-1.0', '-1,0'),
      (0, 4, '0.0000', '0,0000'),
      (1e-9, 8, '0.00000000', '0,00000000'),
      (
        1e20,
        1,
        '100,000,000,000,000,000,000.0',
        '100.000.000.000.000.000.000,0',
      ),
      (2e21, 2, '2E21', '2E21'),
    ];
    for (final (v, d, inEn, inPt) in cases) {
      test('$v with $d', () {
        expect(en.format(v, p: DigitPrecision.fixed(d)), inEn);
        expect(pt.format(v, p: DigitPrecision.fixed(d)), inPt);
      });
    }
  });

  test('grouping can be left out', () {
    expect(en.format(1234567.5, grouping: false), '1234567.5');
    expect(pt.format(1234567.5, grouping: false), '1234567,5');
    expect(en.format(12, grouping: false), '12');
  });

  test(
    'locale symbols: pt-PT no-break space, es, es-MX, fa digits, ar minus',
    () {
      expect(
        SignificantFormatter('pt-PT').format(1234567.5),
        '1\u00a0234\u00a0567,5',
      );
      expect(SignificantFormatter('es').format(1234.5), '1.234,5');
      expect(SignificantFormatter('es-MX').format(1234.5), '1,234.5');
      expect(SignificantFormatter('fa').format(12.5), '۱۲٫۵');
      expect(SignificantFormatter('ar').format(-1.5e-9), '\u200e-1.5E\u200e-9');
      expect(SignificantFormatter('xx').format(1000), '1,000');
    },
  );

  test('NaN and infinities use locale symbols', () {
    expect(en.format(double.nan), 'NaN');
    expect(en.format(double.infinity), '∞');
    expect(en.format(double.negativeInfinity), '-∞');
  });

  test('what it writes, the parser reads back', () {
    final values = [1234.5, -0.000123456789, 1.5e-9, 6.02e23, 0.75, 1e15];
    for (final locale in ['en', 'pt-BR', 'pt-PT', 'es', 'es-MX', 'ar']) {
      final f = SignificantFormatter(locale);
      final parser = LocaleNumberParser(locale);
      for (final v in values) {
        final text = f.format(v);
        final read = parser.parse(text) as NumberOk;
        expect(
          read.value,
          closeTo(v, v.abs() * 1e-9),
          reason: '$locale "$text"',
        );
      }
    }
  });

  test('DigitPrecision values', () {
    const auto = DigitPrecision.auto();
    expect(auto.isAuto, isTrue);
    expect(auto.decimals, isNull);
    expect(auto.maxSignificant, 10);
    expect(auto, const DigitPrecision.auto(maxSignificant: 10));
    expect(auto.hashCode, const DigitPrecision.auto().hashCode);
    expect(auto, isNot(const DigitPrecision.auto(maxSignificant: 4)));
    expect(auto.toString(), 'DigitPrecision.auto(maxSignificant: 10)');
    const fixed = DigitPrecision.fixed(2);
    expect(fixed.isAuto, isFalse);
    expect(fixed.decimals, 2);
    expect(fixed, const DigitPrecision.fixed(2));
    expect(fixed, isNot(const DigitPrecision.fixed(3)));
    expect(fixed, isNot(auto));
    expect(fixed.toString(), 'DigitPrecision.fixed(2)');
  });
}
