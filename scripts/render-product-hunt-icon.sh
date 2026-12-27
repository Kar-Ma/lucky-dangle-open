#!/bin/bash
# Renders the Product Hunt thumbnail: a subtle, seamless Nazar sway on cobalt.
# Output follows Product Hunt's current recommendation: square 240 px GIF,
# under 3 MB, with a calm non-animated first frame.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/master" "$TMP/frames" Artwork/launch-social/product-hunt

# Three seconds at 12 fps. Start at rest and exclude the duplicate end frame
# so the pendulum closes seamlessly: angle = 5.5 sin(2πi/36).
for i in $(seq 0 35); do
  angle=$(awk -v i="$i" 'BEGIN { pi = atan2(0,-1); printf "%.6f", 5.5 * sin(2*pi*i/36) }')
  master=$(printf "%s/master/frame-%02d.png" "$TMP" "$i")
  frame=$(printf "%s/frames/frame-%02d.png" "$TMP" "$i")
  LUCKYDANGLE_RENDER_PRODUCT_HUNT_ICON="$master" \
    LUCKYDANGLE_PRODUCT_HUNT_ANGLE="$angle" \
    .build/debug/LuckyDangle >/dev/null
  sips -z 240 240 "$master" --out "$frame" >/dev/null
done

frames=("$TMP"/frames/frame-*.png)
xcrun swift scripts/assemble-gif.swift \
  Artwork/launch-social/product-hunt/lucky-dangle-product-hunt-icon-mist-blue.gif \
  0.083333 0 "${frames[@]}"

cp "$TMP/frames/frame-00.png" \
  Artwork/launch-social/product-hunt/lucky-dangle-product-hunt-icon-mist-blue-still.png

echo "wrote Artwork/launch-social/product-hunt/lucky-dangle-product-hunt-icon-mist-blue.gif"
echo "wrote Artwork/launch-social/product-hunt/lucky-dangle-product-hunt-icon-mist-blue-still.png"
