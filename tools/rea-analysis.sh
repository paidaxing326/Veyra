#!/usr/bin/env bash
set -euo pipefail

# Static REA analysis for the locally installed TickTick macOS app.
# Requires: Node.js 22+ and network access for the npx package.
# Usage: tools/rea-analysis.sh [output-dir]
# Output defaults to docs/reverse-engineering/raw (git-ignored).

APP="${TICKTICK_APP:-/Applications/TickTick.app}"
OUT="${1:-docs/reverse-engineering/raw}"
REA=(npx -y rea-agents@6.10.1)

mkdir -p "$OUT"
if [[ ! -d "$APP" ]]; then
  echo "TickTick.app not found at $APP" >&2
  exit 1
fi

"${REA[@]}" inspect-desktop-application "$APP" --json > "$OUT/desktop.json"
"${REA[@]}" inspect-signature "$APP" --json > "$OUT/signature.json"
"${REA[@]}" inspect-plist "$APP" --json > "$OUT/plist.json"
"${REA[@]}" inspect-asset-catalog "$APP" --limit 100 --json > "$OUT/assets.json"
"${REA[@]}" decode-interface-builder "$APP" --max-documents 20 --json > "$OUT/nibs.json"
"${REA[@]}" audit-release-exposure "$APP" --json > "$OUT/exposure.json"

lipo -thin arm64 "$APP/Contents/MacOS/TickTick" -output /tmp/TickTick_arm64
"${REA[@]}" inspect-macho /tmp/TickTick_arm64 --json > "$OUT/macho_main.json"
"${REA[@]}" inspect-binary-hardening /tmp/TickTick_arm64 --json > "$OUT/hardening_main.json"
"${REA[@]}" inspect-native-dispatch-metadata /tmp/TickTick_arm64 --max-records 20000 --json > "$OUT/dispatch_main.json"

echo "REA static analysis written to $OUT"
