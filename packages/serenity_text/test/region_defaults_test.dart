import 'package:intl/date_symbol_data_local.dart';
import 'package:serenity_text/serenity_text.dart';
import 'package:test/test.dart';

void main() {
  const mon = DateTime.monday;
  const sun = DateTime.sunday;
  const metric = MeasurementSystem.metric;
  const a4 = PaperSize.a4;
  const letter = PaperSize.letter;
  const km = DistanceUnit.km;
  const mi = DistanceUnit.mi;
  const ml = VolumeUnit.ml;

  // locale, firstWeekday, measurement, paper, distance, volume
  final table =
      <(String, int, MeasurementSystem, PaperSize, DistanceUnit, VolumeUnit)>[
        ('en-US', sun, MeasurementSystem.us, letter, mi, VolumeUnit.usFlOz),
        ('en-GB', mon, MeasurementSystem.uk, a4, mi, ml),
        ('pt-BR', sun, metric, a4, km, ml),
        ('pt-PT', sun, metric, a4, km, ml),
        ('es-MX', sun, metric, letter, km, ml),
        ('es-ES', mon, metric, a4, km, ml),
        ('de-DE', mon, metric, a4, km, ml),
        ('en-LR', mon, MeasurementSystem.us, a4, mi, ml),
      ];
  for (final (locale, weekday, measurement, paper, distance, volume) in table) {
    test(locale, () {
      final r = RegionDefaults.of(locale);
      expect(r.region, locale.substring(3));
      expect(r.firstWeekday, weekday);
      expect(r.measurement, measurement);
      expect(r.paper, paper);
      expect(r.distance, distance);
      expect(r.volume, volume);
    });
  }

  test('other week starts and Myanmar', () {
    expect(RegionDefaults.forRegion('EG').firstWeekday, DateTime.saturday);
    expect(RegionDefaults.forRegion('MV').firstWeekday, DateTime.friday);
    final mm = RegionDefaults.of('my-MM');
    expect(mm.measurement, MeasurementSystem.us);
    expect(mm.distance, mi);
    expect(mm.volume, ml);
    expect(mm.firstWeekday, sun);
  });

  test('the region comes from the tag, whatever the language or separator', () {
    expect(RegionDefaults.of('en_DE').firstWeekday, mon);
    expect(RegionDefaults.of('en-DE').region, 'DE');
    expect(RegionDefaults.of('zh-Hant-TW').region, 'TW');
    expect(RegionDefaults.of('en-us-u-ca-gregory').region, 'US');
    expect(RegionDefaults.of('es-419').region, '419');
    expect(RegionDefaults.forRegion('us'), RegionDefaults.of('en-US'));
  });

  test('no region gives the world defaults', () {
    for (final r in [
      RegionDefaults.of('pt'),
      RegionDefaults.of(''),
      RegionDefaults.forRegion(null),
    ]) {
      expect(r.region, isNull);
      expect(r.firstWeekday, mon);
      expect(r.measurement, metric);
      expect(r.paper, a4);
      expect(r.distance, km);
      expect(r.volume, ml);
    }
    expect(RegionDefaults.of('es-419').paper, a4);
  });

  test('first weekday agrees with intl for the locales intl has', () {
    final symbols = dateTimeSymbolMap();
    for (final locale in [
      'en_US',
      'en_GB',
      'pt_BR',
      'pt_PT',
      'es_MX',
      'es_ES',
      'de',
      'en_CA',
      'en_IN',
      'fr_CA',
      'ja',
      'zh_CN',
    ]) {
      final region = switch (locale) {
        'de' => 'DE',
        'ja' => 'JP',
        _ => locale.substring(3),
      };
      // intl: 0 = Monday … 6 = Sunday.
      final intlDay = symbols[locale]!.FIRSTDAYOFWEEK + 1;
      expect(
        RegionDefaults.forRegion(region).firstWeekday,
        intlDay,
        reason: locale,
      );
    }
  });

  test('value type', () {
    final us = RegionDefaults.of('en-US');
    expect(us, RegionDefaults.of('es-US'));
    expect(us.hashCode, RegionDefaults.of('es-US').hashCode);
    expect(us, isNot(RegionDefaults.of('en-GB')));
    expect(
      us.toString(),
      'RegionDefaults(US: firstWeekday 7, us, letter, mi, usFlOz)',
    );
  });
}
