#!/usr/bin/env bash
# Builds NotchStudio.app into ./build and zips it.
#
#   ./scripts/build-app.sh             # Apple silicon or Intel, whichever Mac you're on
#   ./scripts/build-app.sh --universal # one app for both
#
# The app is signed "ad hoc" (no Apple Developer account needed). macOS will ask you to
# confirm the first time you open it: right-click the app › Open.
set -euo pipefail

cd "$(dirname "$0")/.."

ARCH_FLAGS=()
if [[ "${1:-}" == "--universal" ]]; then
  ARCH_FLAGS=(--arch arm64 --arch x86_64)
fi

swift build -c release ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"}
BIN_DIR="$(swift build -c release ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} --show-bin-path)"

APP="build/NotchStudio.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/NotchStudio" "$APP/Contents/MacOS/NotchStudio"
cp Supporting/Info.plist "$APP/Contents/Info.plist"

codesign --force --sign - "$APP"

(cd build && rm -f NotchStudio.zip && ditto -c -k --keepParent NotchStudio.app NotchStudio.zip)
echo "Built $APP and build/NotchStudio.zip"
