#!/bin/bash
# Runs all logic tests, then checks the app builds.
set -euo pipefail
cd "$(dirname "$0")/.."
swift test --package-path DisciplineCore 2>&1 | grep -E "error:|✘|Test run with"
xcodebuild -project DisciplineDemon.xcodeproj -scheme DisciplineDemon \
  -destination 'platform=macOS' -derivedDataPath build/dd build 2>&1 \
  | grep -E "error:|\*\* BUILD" | tail -5
