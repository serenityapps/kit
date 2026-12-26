import 'package:share_plus/share_plus.dart';

import '../device/share_service.dart';

/// Adapter: [SharePort] on [SharePlus.instance]. No logic.
class SharePlusPort implements SharePort {
  const SharePlusPort();
  @override
  Future<ShareResult> share(ShareParams params) =>
      SharePlus.instance.share(params);
}
