// Imports every public serenity_* library together with the widgets layer.
// Compiling proves the libraries load side by side; `serenity_tool policy`
// fails when a library is missing here or a public type name clashes
// (roadmap specs/PLATFORM.md §1). Add each new kit library in its own PR.
// ignore_for_file: unused_import

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_audio/serenity_audio.dart';
import 'package:serenity_audio/testing.dart';
import 'package:serenity_billing/serenity_billing.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';
import 'package:serenity_sensors/serenity_sensors.dart';
import 'package:serenity_sensors/testing.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:serenity_text/serenity_text.dart';
import 'package:serenity_time/serenity_time.dart';
import 'package:serenity_time/testing.dart';
import 'package:serenity_tool/serenity_tool.dart';
import 'package:serenity_ui/serenity_ui.dart';
import 'package:serenity_versions/serenity_versions.dart';

void main() {
  test('every kit library loads with package:flutter/widgets.dart', () {
    expect(runTool, isNotNull);
  });
}
