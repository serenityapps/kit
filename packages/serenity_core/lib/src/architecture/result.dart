// Result lives in the foundation layer since PLT-32a (kit ADR 0009), so
// serenity_time's versioned formats can return it; core keeps this path and
// its export so existing imports keep working.
export 'package:serenity_time/serenity_time.dart' show Error, Ok, Result;
