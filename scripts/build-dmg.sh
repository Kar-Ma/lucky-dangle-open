#!/bin/bash
# Build the drag-to-Applications DMG with the designed install window:
# background art, pinned icon positions, no chrome. Used by release.sh;
# runnable alone for layout testing (the DMG is unsigned here — release.sh
# signs, notarizes, staples).
#
# Usage: scripts/build-dmg.sh <path/to/LuckyDangle.app> <out.dmg>
set -euo pipefail
cd "$(dirname "$0")/.."

APP=${1:?usage: scripts/build-dmg.sh <app> <out.dmg>}
DMG=${2:?usage: scripts/build-dmg.sh <app> <out.dmg>}
VOLNAME="Lucky Dangle"
BG=Packaging/dmg-background.tiff

# A same-named volume would make Finder's layout scripting ambiguous (it
# bit us: a forgotten mounted 0.9.2 DMG swallowed the layout).
if [ -d "/Volumes/$VOLNAME" ]; then
  echo "error: a volume named '$VOLNAME' is already mounted — eject it first." >&2
  exit 1
fi

STAGE=$(mktemp -d)
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
mkdir "$STAGE/.background"
cp "$BG" "$STAGE/.background/background.tiff"
# The volume icon must ride in the stage: hdiutil sizes the image to the
# source folder with no slack, so a post-mount copy hits disk-full.
cp Packaging/AppIcon.icns "$STAGE/.VolumeIcon.icns"

# Read-write image first: Finder writes the layout into its .DS_Store.
RW=$(mktemp -d)/rw.dmg
hdiutil create -volname "$VOLNAME" -srcfolder "$STAGE" -ov -format UDRW \
  -fs HFS+ "$RW" >/dev/null
rm -rf "$STAGE"

MOUNT=$(hdiutil attach -readwrite -noverify -noautoopen "$RW" | \
  awk -F'\t' '/\/Volumes\// {print $3; exit}')
trap 'hdiutil detach "$MOUNT" -quiet 2>/dev/null || true' EXIT

# Finder registers a fresh mount on its own schedule; under load (a release
# build just saturated the machine) the layout scripting below can outrun it
# and die with "Can't get disk" (-1728, bit us twice cutting 1.2). Wait until
# Finder actually lists the disk before telling it anything.
for _ in $(seq 1 30); do
  if osascript -e "tell application \"Finder\" to exists disk \"$VOLNAME\"" 2>/dev/null | grep -q true; then
    break
  fi
  sleep 1
done

# (The volume icon is dressed AFTER the Finder layout below — Finder's
# `update` deletes .VolumeIcon.icns and clears the custom-icon bit.)

# The window: 660×400 content, icon view, 100pt icons, both wells on one
# line at y=190 — the coordinates DMGBackgroundView is drawn around.
osascript <<EOF
tell application "Finder"
    tell disk "$VOLNAME"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {200, 140, 860, 540}
        set opts to the icon view options of container window
        set arrangement of opts to not arranged
        set icon size of opts to 100
        set text size of opts to 12
        set background picture of opts to file ".background:background.tiff"
        set position of item "LuckyDangle.app" of container window to {165, 190}
        set position of item "Applications" of container window to {495, 190}
        close
        open
        update without registering applications
        delay 1
        close
    end tell
end tell
EOF

# The mounted volume wears the app icon instead of a generic drive. Last,
# deliberately: Finder's `update` above deletes .VolumeIcon.icns, so it is
# restored after Finder is done. (The stage carried a copy purely so
# hdiutil sizes the image with room for this one.)
cp Packaging/AppIcon.icns "$MOUNT/.VolumeIcon.icns"
SetFile -a C "$MOUNT"

sync
hdiutil detach "$MOUNT" -quiet
trap - EXIT

rm -f "$DMG"
hdiutil convert "$RW" -format UDZO -o "$DMG" >/dev/null
rm -f "$RW"
echo "built $DMG"
