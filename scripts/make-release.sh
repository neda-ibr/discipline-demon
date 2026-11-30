#!/bin/bash
# Builds a Release copy of the app and zips it for GitHub Releases.
# Usage: scripts/make-release.sh 0.1.0
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${1:?usage: scripts/make-release.sh <version>}"

xcodebuild -project DisciplineDemon.xcodeproj -scheme DisciplineDemon -configuration Release \
  -destination 'platform=macOS' -derivedDataPath build/release \
  MARKETING_VERSION="$VERSION" build | grep -E "error:|\*\* BUILD" || true

APP="build/release/Build/Products/Release/Discipline Demon.app"
[ -d "$APP" ] || { echo "build failed"; exit 1; }
codesign --force --deep --sign - "$APP"
mkdir -p build
ZIP="build/DisciplineDemon-$VERSION.zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
echo "$ZIP"
