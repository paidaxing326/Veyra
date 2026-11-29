#!/bin/bash
# Build a Release Veyra.app and package it as a DMG + ZIP for local installation.
#
# Usage: tools/package-app.sh [output-dir]
#
# The build is ad-hoc signed (no Developer ID). If the artifact is downloaded from
# the internet, macOS Gatekeeper will quarantine it — right-click → Open, or run:
#   xattr -cr /Applications/Veyra.app
set -euo pipefail

cd "$(dirname "$0")/.."
OUT_DIR="${1:-$HOME/Desktop/Veyra-Builds}"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' .build/Release/Build/Products/Release/Veyra.app/Contents/Info.plist 2>/dev/null || echo '0.0.0')"
SHA="$(git rev-parse --short HEAD)"
DATE="$(date +%Y%m%d)"
NAME="Veyra-${VERSION}-${SHA}-${DATE}"

echo "==> Building Release"
xcodebuild -project Veyra.xcodeproj -scheme Veyra -configuration Release \
  -derivedDataPath .build/Release build >/tmp/veyra-release-build.log 2>&1 || {
    echo "Build failed — see /tmp/veyra-release-build.log"; tail -30 /tmp/veyra-release-build.log; exit 1; }

APP=".build/Release/Build/Products/Release/Veyra.app"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")"
NAME="Veyra-${VERSION}-${SHA}-${DATE}"

mkdir -p "$OUT_DIR"
echo "==> Packaging $NAME"
rm -f "$OUT_DIR/$NAME.dmg" "$OUT_DIR/$NAME.zip"
hdiutil create -volname "Veyra" -srcfolder "$APP" -ov -format UDZO "$OUT_DIR/$NAME.dmg" >/dev/null
ditto -c -k --sequesterRsrc --keepParent "$APP" "$OUT_DIR/$NAME.zip"

# Only the newest build stays in the output folder. Everything the user needs to
# install is this pair; older DMGs just pile up on the Desktop and get installed by
# mistake.
echo "==> Pruning older builds"
find "$OUT_DIR" -maxdepth 1 -type f \( -name 'Veyra-*.dmg' -o -name 'Veyra-*.zip' \) ! -name "$NAME.*" -delete

cat <<INFO

==> Done
  DMG: $OUT_DIR/$NAME.dmg
  ZIP: $OUT_DIR/$NAME.zip

  Install: open the DMG and drag Veyra.app to /Applications.
  Gatekeeper (only if downloaded): xattr -cr /Applications/Veyra.app
INFO
