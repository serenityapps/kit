import 'package:meta/meta.dart';

import 'locale_data.dart';

/// Which family of units a region uses day to day.
enum MeasurementSystem {
  /// SI units.
  metric,

  /// US customary (US, Liberia, Myanmar).
  us,

  /// The UK mix: metric for most things, miles, pints and stones for some.
  uk,
}

/// Default paper size for printing and PDFs.
enum PaperSize { a4, letter }

/// Default unit for road and walking distances.
enum DistanceUnit { km, mi }

/// Default unit for drink volumes.
enum VolumeUnit { ml, usFlOz }

/// Regional defaults that apps would otherwise guess one by one: one table,
/// keyed by the locale's region (country) code, so units, steps, water and
/// pdf-tools agree.
///
/// Sources: CLDR 48 supplemental data (weekData firstDay, measurementData,
/// paperSize). A locale without a region, or a region not in a table, gets the
/// world default (CLDR "001"): Monday, metric, A4, km, ml.
@immutable
final class RegionDefaults {
  const RegionDefaults._({
    required this.region,
    required this.firstWeekday,
    required this.measurement,
    required this.paper,
    required this.distance,
    required this.volume,
  });

  /// Defaults for a BCP 47 [locale] ("en-US", "pt_BR", "es-419"), from its
  /// region subtag. Use the device locale, not the app's language: an
  /// English-speaking phone in Germany starts weeks on Monday.
  static RegionDefaults of(String locale) => forRegion(regionOf(locale));

  /// Defaults for an ISO 3166 alpha-2 [region] code (any case); null gives
  /// the world defaults.
  static RegionDefaults forRegion(String? region) {
    final r = region?.toUpperCase();
    return RegionDefaults._(
      region: r,
      firstWeekday: _sunday.contains(r)
          ? DateTime.sunday
          : _saturday.contains(r)
          ? DateTime.saturday
          : r == 'MV'
          ? DateTime.friday
          : DateTime.monday,
      measurement: switch (r) {
        'US' || 'LR' || 'MM' => MeasurementSystem.us,
        'GB' => MeasurementSystem.uk,
        _ => MeasurementSystem.metric,
      },
      paper: _letter.contains(r) ? PaperSize.letter : PaperSize.a4,
      distance: switch (r) {
        'US' || 'GB' || 'LR' || 'MM' => DistanceUnit.mi,
        _ => DistanceUnit.km,
      },
      volume: r == 'US' ? VolumeUnit.usFlOz : VolumeUnit.ml,
    );
  }

  /// The uppercase region code these defaults were read for; null if none.
  final String? region;

  /// First day of the week, as a [DateTime] weekday ([DateTime.monday] = 1
  /// to [DateTime.sunday] = 7). Not intl's FIRSTDAYOFWEEK, where 0 is Monday.
  final int firstWeekday;

  final MeasurementSystem measurement;
  final PaperSize paper;
  final DistanceUnit distance;
  final VolumeUnit volume;

  @override
  bool operator ==(Object other) =>
      other is RegionDefaults &&
      other.region == region &&
      other.firstWeekday == firstWeekday &&
      other.measurement == measurement &&
      other.paper == paper &&
      other.distance == distance &&
      other.volume == volume;

  @override
  int get hashCode =>
      Object.hash(region, firstWeekday, measurement, paper, distance, volume);

  @override
  String toString() =>
      'RegionDefaults($region: firstWeekday $firstWeekday, ${measurement.name}, '
      '${paper.name}, ${distance.name}, ${volume.name})';

  // CLDR 48 weekData: <firstDay day="sun">, <firstDay day="sat">; "fri" is MV.
  static const _sunday = {
    'AG', 'AS', 'BD', 'BR', 'BS', 'BT', 'BW', 'BZ', 'CA', 'CO', 'DM', 'DO', //
    'ET', 'GT', 'GU', 'HK', 'HN', 'ID', 'IL', 'IN', 'IS', 'JM', 'JP', 'KE',
    'KH', 'KR', 'LA', 'MH', 'MM', 'MO', 'MT', 'MX', 'MZ', 'NI', 'NP', 'PA',
    'PE', 'PH', 'PK', 'PR', 'PT', 'PY', 'SA', 'SG', 'SV', 'TH', 'TT', 'TW',
    'UM', 'US', 'VE', 'VI', 'WS', 'YE', 'ZA', 'ZW',
  };
  static const _saturday = {
    'AF', 'BH', 'DJ', 'DZ', 'EG', 'IQ', 'IR', 'JO', 'KW', 'LY', 'OM', 'QA', //
    'SD', 'SY',
  };

  // CLDR paperSize type="US-Letter".
  static const _letter = {
    'BZ', 'CA', 'CL', 'CO', 'CR', 'GT', 'MX', 'NI', 'PA', 'PH', 'PR', 'SV', //
    'US', 'VE',
  };
}
