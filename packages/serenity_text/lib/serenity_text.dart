/// Foundation layer, pure Dart: number parsing and formatting, search folding,
/// stable hashing and regional defaults. No package:flutter.
library;

export 'src/fold.dart' show foldForSearch;
export 'src/number_parser.dart'
    show
        LocaleNumberParser,
        NumberInvalid,
        NumberInvalidReason,
        NumberOk,
        NumberParse;
export 'src/region_defaults.dart'
    show DistanceUnit, MeasurementSystem, PaperSize, RegionDefaults, VolumeUnit;
export 'src/significant_formatter.dart'
    show DigitPrecision, SignificantFormatter;
export 'src/stable_hash.dart' show stableHash;
