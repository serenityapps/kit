#!/usr/bin/env bash
# Regenerates serenity_core's CoreLocalizations from l10n/*.arb (committed output).
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
flutter gen-l10n
dart format lib/src/l10n
if [ "$(cat build/untranslated.json)" != "{}" ]; then
  echo "untranslated messages:" >&2
  cat build/untranslated.json >&2
  exit 1
fi
