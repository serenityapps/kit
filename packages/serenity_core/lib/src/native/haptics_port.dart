import 'package:flutter/services.dart';

import '../device/haptics.dart';

/// Adapter: [HapticsPort] on [HapticFeedback]. No logic.
class SystemHapticsPort implements HapticsPort {
  const SystemHapticsPort();
  @override
  Future<void> selectionClick() => HapticFeedback.selectionClick();
  @override
  Future<void> successNotification() => HapticFeedback.successNotification();
  @override
  Future<void> warningNotification() => HapticFeedback.warningNotification();
  @override
  Future<void> errorNotification() => HapticFeedback.errorNotification();
  @override
  Future<void> lightImpact() => HapticFeedback.lightImpact();
}
