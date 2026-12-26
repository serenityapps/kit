import 'package:flutter/painting.dart';

/// The two elevations: everything is flat except sheets (and dialogs),
/// which also carry an outline so they stand out in dark schemes too.
abstract final class SerenityElevation {
  static const List<BoxShadow> flat = [];

  static const List<BoxShadow> sheet = [
    BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 4)),
  ];
}
