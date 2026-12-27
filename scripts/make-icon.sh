#!/bin/bash
# Renders the app icon (IconView.swift) and packs it into Packaging/AppIcon.icns.
# Rerun after changing the icon artwork; make-app.sh picks the .icns up.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build
TMP=$(mktemp -d)
LUCKYDANGLE_RENDER_ICON="$TMP/icon_1024.png" .build/debug/LuckyDangle

ICONSET="$TMP/AppIcon.iconset"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  sips -z $size $size "$TMP/icon_1024.png" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -z $double $double "$TMP/icon_1024.png" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done

iconutil -c icns "$ICONSET" -o Packaging/AppIcon.icns
rm -rf "$TMP"
echo "wrote Packaging/AppIcon.icns"
