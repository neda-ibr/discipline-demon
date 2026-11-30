#!/bin/bash
# Runs the core package tests and the app tests.
set -euo pipefail
cd "$(dirname "$0")/.."
swift test --package-path DisciplineCore 2>&1 | tail -1
xcodebuild -project DisciplineDemon.xcodeproj -scheme DisciplineDemon \
  -destination 'platform=macOS' -derivedDataPath build/dd test 2>&1 \
  | grep -E "error:|✘|Test run with|\*\* TEST" | tail -5
