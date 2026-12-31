/// Test harness for serenityapps (PLATFORM §2.3): golden variants, the
/// accessibility suite, pump helpers, `relaunch`, the pref-key contract and
/// the fakes of serenity_core and serenity_time. Dev dependency only.
library;

export 'package:serenity_core/testing.dart';
export 'package:serenity_time/testing.dart';

export 'src/accessibility.dart';
export 'src/fonts.dart';
export 'src/golden.dart';
export 'src/pref_key_contract.dart';
export 'src/pump.dart';
export 'src/relaunch.dart';
export 'src/word_safe.dart';
