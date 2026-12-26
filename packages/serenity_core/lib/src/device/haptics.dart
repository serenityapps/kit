import 'package:flutter/services.dart';

import '../architecture/log.dart';
import '../architecture/result.dart';
import '../native/haptics_port.dart';
import '../storage/pref_codec.dart';
import '../storage/prefs.dart';

/// In-app haptic feedback. Core's Haptics row is the only switch for it
/// (PLATFORM §2.3): apps never add their own "Vibrate" setting for UI
/// feedback, and every call is silent when the switch is off.
abstract interface class Haptics {
  /// The app offers haptics at all (`serenity.yaml` `haptics: true`). When
  /// false, Settings shows no Haptics row and every call does nothing.
  bool get available;

  /// The user's switch, and [available].
  bool get enabled;

  Future<Result<void>> setEnabled(bool on);

  /// A selection changed (a picker detent, a segment).
  Future<Result<void>> selection();

  /// Something finished well (saved, copied).
  Future<Result<void>> success();

  /// Something needs attention.
  Future<Result<void>> warning();

  /// Something failed.
  Future<Result<void>> error();

  /// A light tap for a repeated step (a counter, a stepper).
  Future<Result<void>> tick();
}

/// [Haptics] on Flutter's `HapticFeedback`, switched by a backed-up pref.
class SystemHaptics implements Haptics {
  /// [available] is the app's `serenity.yaml` `haptics` flag.
  SystemHaptics({
    required this.available,
    required Prefs prefs,
    HapticsPort port = const SystemHapticsPort(),
  }) : _prefs = prefs,
       _port = port;

  /// The user's switch: `<app>.v1.haptics`, on by default.
  static const enabledKey = PrefKey<bool>(
    'haptics',
    version: 1,
    fallback: true,
    codec: PrefCodec.boolean,
  );

  @override
  final bool available;

  final Prefs _prefs;
  final HapticsPort _port;

  @override
  bool get enabled => available && _prefs.read(enabledKey);

  @override
  Future<Result<void>> setEnabled(bool on) => _prefs.write(enabledKey, on);

  @override
  Future<Result<void>> selection() => _play(_port.selectionClick);

  @override
  Future<Result<void>> success() => _play(_port.successNotification);

  @override
  Future<Result<void>> warning() => _play(_port.warningNotification);

  @override
  Future<Result<void>> error() => _play(_port.errorNotification);

  @override
  Future<Result<void>> tick() => _play(_port.lightImpact);

  Future<Result<void>> _play(Future<void> Function() feedback) async {
    if (!enabled) return const Result.ok(null);
    try {
      await feedback();
      return const Result.ok(null);
    } on PlatformException catch (e, s) {
      Log.warn('Haptic feedback failed', e, s);
      return Result.error(e, s);
    }
  }
}

/// Port over Flutter's `HapticFeedback`.
abstract interface class HapticsPort {
  Future<void> selectionClick();

  Future<void> successNotification();

  Future<void> warningNotification();

  Future<void> errorNotification();

  Future<void> lightImpact();
}
