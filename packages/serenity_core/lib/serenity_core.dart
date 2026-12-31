/// Shared app plumbing for serenityapps: the Settings shell and its screens
/// (Help and about, licences, privacy, diagnostics, Support and rate), core's
/// shared strings ([CoreLocalizations], en/pt/es), the supporter purchase
/// and card (SupporterStore, SupportPromptPolicy, SupportPromptSlot; the
/// store itself is opt in, in serenity_billing),
/// foreground usage tracking, store links, typed preferences, id generation,
/// texts for serenity_ui's timer components ([TimerStrings]), volume
/// slider ([VolumeStrings]), text field ([TextFieldStrings]) and colour
/// picker ([ColorPickerStrings]),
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
export 'src/color_picker_strings.dart';
export 'src/device/audio_session_policy.dart';
export 'src/device/clipboard_service.dart';
export 'src/device/haptics.dart';
export 'src/device/live_source_lifecycle.dart';
export 'src/device/screen_awake.dart';
export 'src/device/share_service.dart';
export 'src/id_generator.dart' show IdGenerator, SecureIdGenerator;
export 'src/l10n/core_localizations.dart' show CoreLocalizations;
export 'src/links/safe_launcher.dart';
export 'src/picked_file.dart';
export 'src/shell/about_info.dart';
export 'src/shell/appearance.dart';
export 'src/shell/diagnostics_screen.dart';
export 'src/shell/help_and_about_screen.dart';
export 'src/shell/licences_screen.dart';
export 'src/shell/serenity_shell.dart';
export 'src/shell/settings_screen.dart';
export 'src/shell/shell_page.dart';
export 'src/shell/support_actions.dart';
export 'src/shell/support_and_rate_screen.dart';
export 'src/storage/key_value_backend.dart';
export 'src/storage/key_value_store.dart';
export 'src/storage/key_value_store_opener.dart';
export 'src/storage/pref_codec.dart';
export 'src/storage/prefs.dart';
export 'src/store_links.dart';
export 'src/supporter/no_store_supporter_store.dart';
export 'src/supporter/store_rating.dart';
export 'src/supporter/support_prompt_policy.dart';
export 'src/supporter/support_prompt_slot.dart';
export 'src/supporter/supporter_controller.dart';
export 'src/supporter/supporter_store.dart';
export 'src/text_field_strings.dart';
export 'src/timer_strings.dart';
export 'src/usage_tracker.dart';
export 'src/volume_strings.dart';
