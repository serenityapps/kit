/// Shared app plumbing for serenityapps: the one-time support notice,
/// foreground usage tracking, store links, typed preferences, id generation,
/// the [Clock] from serenity_time, and the architecture basics (Result,
/// commands, view model host, app scope, logging). Fakes for tests are in
/// `package:serenity_core/testing.dart`.
library;

export 'package:serenity_time/serenity_time.dart' show Clock, SystemClock;

export 'src/architecture/app_scope.dart';
export 'src/architecture/command.dart';
export 'src/architecture/error_handlers.dart';
export 'src/architecture/log.dart';
export 'src/architecture/result.dart';
export 'src/architecture/view_model_host.dart';
export 'src/device/clipboard_service.dart';
export 'src/device/haptics.dart';
export 'src/device/live_source_lifecycle.dart';
export 'src/device/screen_awake.dart';
export 'src/device/share_service.dart';
export 'src/id_generator.dart' show IdGenerator, SecureIdGenerator;
export 'src/links/safe_launcher.dart';
export 'src/picked_file.dart';
export 'src/storage/key_value_backend.dart';
export 'src/storage/key_value_store.dart';
export 'src/storage/key_value_store_opener.dart';
export 'src/storage/pref_codec.dart';
export 'src/storage/prefs.dart';
export 'src/store_links.dart';
export 'src/support_notice.dart';
export 'src/support_prompt.dart';
export 'src/usage_tracker.dart';
