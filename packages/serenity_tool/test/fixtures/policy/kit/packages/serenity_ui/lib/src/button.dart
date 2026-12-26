import 'package:flutter/widgets.dart';
import 'package:serenity_time/serenity_time.dart';

/// A button. Reads time only through [Clock]. "DateTime.now()" in a string
/// or a comment is fine: Timer(Duration.zero, f);
class SerenityButton {
  SerenityButton(this.clock, this.child);

  final Clock clock;
  final Widget child;

  String get label => 'pressed at ${clock.now()} with $child';
}
