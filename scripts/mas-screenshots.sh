#!/bin/bash
# Mac App Store screenshots (STORES.md C8): capture the main display and fit
# it to Apple's 2880×1800 (16:10). The built-in display here is 3024×1964, a
# touch taller than 16:10, so the bottom strip is cropped — the charm, the
# menu bar and the Settings window all live in the top of the frame.
#
#   scripts/mas-screenshots.sh shot 1-hero     # → dist/mas/screenshots/1-hero.png
#   scripts/mas-screenshots.sh check           # sizes of everything captured so far
#
# Stage first with scripts/mas-screenshot-backdrop.swift (see its header).
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=dist/mas/screenshots
mkdir -p "$OUT"

case "${1:-}" in
  shot)
    name="${2:?usage: mas-screenshots.sh shot <name>}"
    raw=$(mktemp -t ldshot).png
    screencapture -x -m "$raw"              # -m main display only; the cursor is left out
    w=$(sips -g pixelWidth "$raw" | awk '/pixelWidth/ {print $2}')
    h=$(sips -g pixelHeight "$raw" | awk '/pixelHeight/ {print $2}')
    crop_h=$(( w * 10 / 16 ))
    if [ "$crop_h" -gt "$h" ]; then echo "error: display is wider than 16:10 (${w}x${h})" >&2; exit 1; fi
    # sips crops around the centre unless --cropOffset FOLLOWS -c and is
    # non-zero (0 0 means "centre"); 1 1 pins the crop to the top-left, so
    # the menu bar edge is kept and only the bottom strip goes
    sips -c "$crop_h" "$w" --cropOffset 1 1 "$raw" --out "$OUT/$name.png" >/dev/null
    sips -z 1800 2880 "$OUT/$name.png" >/dev/null
    rm -f "$raw"
    echo "wrote $OUT/$name.png (2880x1800)"
    ;;
  check)
    for f in "$OUT"/*.png; do
      [ -e "$f" ] || { echo "no screenshots yet in $OUT"; exit 0; }
      printf '%s  %sx%s\n' "$f" \
        "$(sips -g pixelWidth "$f" | awk '/pixelWidth/ {print $2}')" \
        "$(sips -g pixelHeight "$f" | awk '/pixelHeight/ {print $2}')"
    done
    ;;
  *)
    sed -n '2,11p' "$0"; exit 1 ;;
esac
