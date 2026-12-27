import 'soloud_loading.dart';
import 'soloud_streams.dart';

/// Loading and buffer-stream calls of the SoLoud adapter, in one base.
abstract class SoloudSources with SoloudLoading, SoloudStreams {}
