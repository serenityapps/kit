import 'package:wakelock_plus/wakelock_plus.dart';

import '../device/screen_awake.dart';

/// Adapter: [WakelockPort] on [WakelockPlus]. No logic.
class WakelockPlusPort implements WakelockPort {
  const WakelockPlusPort();
  @override
  Future<void> setEnabled(bool on) => WakelockPlus.toggle(enable: on);
}
