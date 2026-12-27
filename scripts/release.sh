#!/bin/bash
# Ship a release: build → Developer ID sign (hardened runtime) → notarize →
# staple → DMG → Sparkle EdDSA signature → appcast item. After this script,
# a release is: upload the DMG + add the printed item to appcast.xml.
#
# One-time setup (only Karthik can do these — they touch his Apple account):
#   1. Developer ID Application certificate in the login Keychain:
#      Xcode → Settings → Accounts → Manage Certificates → + →
#      "Developer ID Application". The script auto-detects it.
#   2. Notarization credentials, stored once under a keychain profile:
#      xcrun notarytool store-credentials luckydangle-notary \
#        --apple-id <apple-id> --team-id <TEAMID> \
#        --password <app-specific password from appleid.apple.com>
#
# Usage: scripts/release.sh 1.0
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=${1:?usage: scripts/release.sh <version>}
NOTARY_PROFILE=luckydangle-notary
SPARKLE_BIN=.build/artifacts/sparkle/Sparkle/bin
DOWNLOAD_BASE=https://luckydangle.app/releases

IDENTITY=$(security find-identity -v -p codesigning | awk -F'"' '/Developer ID Application/ {print $2; exit}')
if [ -z "$IDENTITY" ]; then
  echo "error: no 'Developer ID Application' certificate in the keychain." >&2
  echo "Create one: Xcode → Settings → Accounts → Manage Certificates → +." >&2
  exit 1
fi
echo "signing as: $IDENTITY"

# Stamp the version (Sparkle compares CFBundleVersion; one number, both keys).
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" Packaging/Info.plist
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $VERSION" Packaging/Info.plist

./scripts/make-app.sh
APP=dist/LuckyDangle.app

# Re-sign inside-out with the real identity + hardened runtime (make-app.sh
# ad-hoc signs for local runs; notarization requires this dance instead).
FW="$APP/Contents/Frameworks/Sparkle.framework"
sign() { codesign --force --timestamp --options runtime --sign "$IDENTITY" "$@"; }
for xpc in "$FW"/Versions/B/XPCServices/*.xpc; do sign "$xpc"; done
sign "$FW/Versions/B/Autoupdate"
sign "$FW/Versions/B/Updater.app"
sign "$FW"
sign "$APP"
codesign --verify --deep --strict "$APP"

# DMG: the designed drag-to-Applications window (background art, pinned
# icons — scripts/build-dmg.sh; art regenerates via make-dmg-background.sh).
DMG=dist/LuckyDangle-$VERSION.dmg
./scripts/build-dmg.sh "$APP" "$DMG"
sign "$DMG"

echo "submitting to Apple notary service (takes ~5-15 min)…"
xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$DMG"

# Sparkle signature for the update feed (private key lives in the Keychain).
SIG=$("$SPARKLE_BIN/sign_update" "$DMG" | tr -d '\n')
ITEM=dist/appcast-item-$VERSION.xml
cat > "$ITEM" <<EOF
        <item>
            <title>Lucky Dangle $VERSION</title>
            <pubDate>$(date -R)</pubDate>
            <description><![CDATA[
                <p>RELEASE NOTES HERE — say what charm arrived.</p>
            ]]></description>
            <sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
            <enclosure url="$DOWNLOAD_BASE/LuckyDangle-$VERSION.dmg"
                sparkle:version="$VERSION"
                $SIG
                type="application/octet-stream"/>
        </item>
EOF

# Feed the site: the versioned DMG, the download page's link pointed at
# it, and the new item inserted newest-first under the appcast marker.
APPCAST=site/public/appcast.xml
cp "$DMG" "site/public/releases/LuckyDangle-$VERSION.dmg"
sed -i '' -E \
  -e "s|/releases/LuckyDangle-[0-9A-Za-z.-]+\.dmg|/releases/LuckyDangle-$VERSION.dmg|" \
  -e "s|data-download-version=\"[0-9A-Za-z.-]+\"|data-download-version=\"$VERSION\"|" \
  site/src/pages/you-just-got-lucky.astro
awk -v itemfile="$ITEM" '
  { print }
  /release\.sh:insert-marker/ {
    while ((getline line < itemfile) > 0) print line
    close(itemfile)
  }
' "$APPCAST" > "$APPCAST.tmp" && mv "$APPCAST.tmp" "$APPCAST"
xmllint --noout "$APPCAST"

echo
echo "released: $DMG (notarized + stapled)"
echo "site updated: releases/ DMGs + appcast item (marked RELEASE NOTES"
echo "HERE — edit site/public/appcast.xml with real notes), then commit"
echo "site/ and push: Vercel deploys, every dangle learns the news."
