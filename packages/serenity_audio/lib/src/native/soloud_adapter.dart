import 'package:flutter_soloud/flutter_soloud.dart';

import '../soloud_calls.dart';
import 'soloud_lifecycle.dart';
import 'soloud_sources.dart';
import 'soloud_voice_controls.dart';
import 'soloud_voices.dart';

/// Adapter: [SoloudCalls] on the `flutter_soloud` plugin.
class SoloudAdapter extends SoloudSources
    with SoloudLifecycle, SoloudVoices, SoloudVoiceControls
    implements SoloudCalls {
  SoloudAdapter(this.soloud);
  SoloudAdapter.shared() : this(SoLoud.instance);
  @override
  final SoLoud soloud;
}
