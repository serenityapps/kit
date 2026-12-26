# serenity_versions

No code. Its dependencies are the app-only third-party packages listed in `policy.yaml` `app_direct_dependencies` and `app_direct_dev_dependencies`, so `pubspec.lock` at the kit root resolves them together with every kit package. Add a package here before any app may use it.

Its one test, `test/import_everything_test.dart`, imports every `serenity_*` library together with `package:flutter/widgets.dart` and must compile (roadmap `specs/PLATFORM.md` §1); `serenity_tool policy` fails when a library is missing from it. Each new kit library is added there in the PR that creates it.
