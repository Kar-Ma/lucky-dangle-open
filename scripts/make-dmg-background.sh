#!/bin/bash
# Regenerate Packaging/dmg-background.tiff from DMGBackgroundView (the DMG
# install window's art). Run after changing the view; commit the result.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build
TMP=$(mktemp -d)
LUCKYDANGLE_RENDER_DMGBG="$TMP/bg.png" .build/debug/LuckyDangle
# One multi-representation TIFF: Finder picks 1x or 2x per display.
tiffutil -cathidpicheck "$TMP/bg.png" "$TMP/bg@2x.png" \
  -out Packaging/dmg-background.tiff
rm -rf "$TMP"
echo "wrote Packaging/dmg-background.tiff"
