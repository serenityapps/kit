import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// Asks the screen reader to read [message] politely: after what it is
/// saying, without moving focus. For changes a live region can't express
/// (a toast appearing, a readout settling).
Future<void> announcePolitely(BuildContext context, String message) =>
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.of(context),
    );
