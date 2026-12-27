#!/bin/bash
# The Mac App Store twin of make-app.sh + release.sh (plan: STORES.md).
#
#   scripts/make-mas.sh              # Store build: signed app + .pkg for Transporter
#   scripts/make-mas.sh --dev        # sandboxed build signed for THIS Mac, to run and test
#   scripts/make-mas.sh 1.7          # stamp a version into the Store build first
#
# What differs from the direct channel: the `mas` build channel compiles out
# Sparkle, the private cursor API and the purchase nudge; the bundle carries
# no Sparkle.framework, gets the App Sandbox entitlement and an embedded
# provisioning profile, is signed with the Apple Distribution identity, and
# is wrapped by productbuild into the .pkg App Store Connect accepts. The
# direct DMG pipeline (release.sh) is untouched.
#
# One-time setup, Karthik's hands (STORES.md K1/K4):
#   - Certificates, in Xcode → Settings → Accounts → Manage Certificates → +:
#       "Apple Distribution" and "Mac Installer Distribution".
#   - Provisioning profile: developer.apple.com → Profiles → + → Mac App
#     Store Connect, App ID com.karthikmahadevan.LuckyDangle; download it to
#       Packaging/LuckyDangle-MAS.provisionprofile   (git-ignored)
set -euo pipefail
cd "$(dirname "$0")/.."

MODE=store
VERSION=""
for arg in "$@"; do
  case "$arg" in
    --dev) MODE=dev ;;
    *) VERSION="$arg" ;;
  esac
done

SCRATCH=.build-mas
OUT=dist/mas
APP=$OUT/LuckyDangle.app      # same file name as the direct app: the Store
                              # install replaces /Applications/LuckyDangle.app
ENTITLEMENTS=Packaging/LuckyDangle-MAS.entitlements
PROFILE=Packaging/LuckyDangle-MAS.provisionprofile

# --- identities ---------------------------------------------------------
find_identity() {  # $1..: acceptable certificate name prefixes, first wins
  # no "-p codesigning": an installer certificate is not a code-signing
  # identity, so that policy filter hides it (found the hard way, Sept 19)
  local ids; ids=$(security find-identity -v)
  for name in "$@"; do
    local hit; hit=$(echo "$ids" | awk -F'"' -v n="$name" 'index($2, n) == 1 {print $2; exit}')
    if [ -n "$hit" ]; then echo "$hit"; return; fi
  done
}
if [ "$MODE" = dev ]; then
  APP_IDENTITY=$(find_identity "Apple Development")
  [ -n "$APP_IDENTITY" ] || { echo "error: no 'Apple Development' certificate in the keychain." >&2; exit 1; }
else
  APP_IDENTITY=$(find_identity "Apple Distribution" "3rd Party Mac Developer Application")
  PKG_IDENTITY=$(find_identity "Mac Installer Distribution" "3rd Party Mac Developer Installer")
  if [ -z "$APP_IDENTITY" ] || [ -z "$PKG_IDENTITY" ]; then
    echo "error: the Store build needs both 'Apple Distribution' and 'Mac Installer" >&2
    echo "Distribution' certificates (Xcode → Settings → Accounts → Manage Certificates)." >&2
    echo "Found: app='${APP_IDENTITY:-none}' pkg='${PKG_IDENTITY:-none}'. Use --dev meanwhile." >&2
    exit 1
  fi
  [ -f "$PROFILE" ] || { echo "error: $PROFILE missing (Mac App Store Connect profile for the App ID)." >&2; exit 1; }
fi
echo "signing as: $APP_IDENTITY"

# --- build (universal, mas channel, own scratch path) --------------------
LUCKYDANGLE_BUILD_CHANNEL=mas swift build -c release --arch arm64 --arch x86_64 --scratch-path "$SCRATCH"
# Ask SwiftPM where the products went; never hardcode it. A toolchain update
# moved the two-arch output from apple/Products to out/Products, and the old
# path silently supplied a stale binary (found Sept 19).
BUILD_DIR=$(LUCKYDANGLE_BUILD_CHANNEL=mas swift build -c release --arch arm64 --arch x86_64 --scratch-path "$SCRATCH" --show-bin-path)

# The one gate that matters for App Review: no private window-server
# symbol may survive in the Store binary.
if nm "$BUILD_DIR/LuckyDangle" | grep -q -E "CGSSetConnectionProperty|CGSMainConnectionID"; then
  echo "error: private CGS symbols in the mas binary — the LUCKYDANGLE_MAS guards slipped." >&2
  exit 1
fi
if otool -L "$BUILD_DIR/LuckyDangle" | grep -q -i sparkle; then
  echo "error: the mas binary still links Sparkle." >&2
  exit 1
fi

# --- bundle --------------------------------------------------------------
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Packaging/Info.plist "$APP/Contents/Info.plist"
PLIST="$APP/Contents/Info.plist"
pb() { /usr/libexec/PlistBuddy -c "$1" "$PLIST"; }
for key in SUEnableAutomaticChecks SUFeedURL SUPublicEDKey; do pb "Delete :$key" 2>/dev/null || true; done
pb "Add :LSApplicationCategoryType string public.app-category.lifestyle"
pb "Add :ITSAppUsesNonExemptEncryption bool false"
pb "Set :NSHumanReadableCopyright © 2026 Karthik Mahadevan B.V."
if [ -n "$VERSION" ]; then
  pb "Set :CFBundleShortVersionString $VERSION"
  pb "Set :CFBundleVersion $VERSION"
fi
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST")

cp "$BUILD_DIR/LuckyDangle" "$APP/Contents/MacOS/LuckyDangle"
cp Packaging/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# Tahoe's flush squircle (see make-app.sh for the why).
if [ -d Packaging/AppIcon.icon ]; then
  ACTMP=$(mktemp -d)
  xcrun actool Packaging/AppIcon.icon --compile "$ACTMP" \
    --output-format human-readable-text --platform macosx \
    --minimum-deployment-target 14.0 --app-icon AppIcon \
    --include-all-app-icons \
    --output-partial-info-plist "$ACTMP/partial.plist" >/dev/null
  cp "$ACTMP/Assets.car" "$APP/Contents/Resources/Assets.car"
  rm -rf "$ACTMP"
fi
# Resource bundles travel into Contents/Resources (AppResources.bundle
# looks there — never Bundle.module, see CLAUDE.md).
cp -R "$BUILD_DIR/KeyboardShortcuts_KeyboardShortcuts.bundle" "$APP/Contents/Resources/"
cp -R "$BUILD_DIR/LuckyDangle_LuckyDangle.bundle" "$APP/Contents/Resources/"
# SwiftPM stamps CFBundleExecutable into these resource-only bundles; App
# Store validation (90261) rejects a bundle that names an executable it
# does not contain. They are loaded by path, so the key is dead weight.
for b in KeyboardShortcuts_KeyboardShortcuts LuckyDangle_LuckyDangle; do
  RESOURCE_PLIST="$APP/Contents/Resources/$b.bundle/Contents/Info.plist"
  if /usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$RESOURCE_PLIST" >/dev/null 2>&1; then
    plutil -remove CFBundleExecutable "$RESOURCE_PLIST"
  fi
done
if [ "$MODE" = store ]; then
  cp "$PROFILE" "$APP/Contents/embedded.provisionprofile"
fi

# --- sign ----------------------------------------------------------------
# No nested code: the resource bundles carry no executables, so one signature
# with the sandbox entitlement covers the app.
# A profile downloaded in a browser carries com.apple.quarantine, and cp
# copies it into the bundle; App Store validation (91109) refuses any
# quarantined file. Clear extended attributes before the signature seals them.
xattr -cr "$APP"
SIGN_ENTITLEMENTS=$ENTITLEMENTS
if [ "$MODE" = store ]; then
  # TestFlight refuses a Mac build whose signature lacks the application
  # and team identifiers (ITMS-90886); take both from the embedded profile
  # so the signature can never disagree with it.
  SIGN_ENTITLEMENTS=$(mktemp -t ldmas).entitlements
  PROFILE_PLIST=$(mktemp -t ldmas).plist
  security cms -D -i "$PROFILE" > "$PROFILE_PLIST"
  APP_ID=$(plutil -extract 'Entitlements.com\.apple\.application-identifier' raw "$PROFILE_PLIST")
  TEAM_ID=$(plutil -extract 'Entitlements.com\.apple\.developer\.team-identifier' raw "$PROFILE_PLIST")
  cp "$ENTITLEMENTS" "$SIGN_ENTITLEMENTS"
  plutil -insert 'com\.apple\.application-identifier' -string "$APP_ID" "$SIGN_ENTITLEMENTS"
  plutil -insert 'com\.apple\.developer\.team-identifier' -string "$TEAM_ID" "$SIGN_ENTITLEMENTS"
  rm -f "$PROFILE_PLIST"
fi
codesign --force --timestamp --options runtime --sign "$APP_IDENTITY" \
  --entitlements "$SIGN_ENTITLEMENTS" "$APP"
codesign --verify --deep --strict "$APP"
codesign -d --entitlements - "$APP" 2>&1 | grep -q "com.apple.security.app-sandbox" \
  || { echo "error: the sandbox entitlement did not take." >&2; exit 1; }
echo "built $APP ($VERSION, $MODE, sandboxed)"

if [ "$MODE" = dev ]; then
  echo "run it:  open $APP     (kill with: pkill -x LuckyDangle)"
  echo "watch:   log stream --predicate 'eventMessage CONTAINS \"deny\" AND processImagePath CONTAINS \"LuckyDangle\"'"
  exit 0
fi

# --- package -------------------------------------------------------------
PKG=$OUT/LuckyDangle-$VERSION-mas.pkg
rm -f "$PKG"
productbuild --component "$APP" /Applications --sign "$PKG_IDENTITY" "$PKG"
pkgutil --check-signature "$PKG" | head -3
echo
echo "packaged: $PKG"
echo "next: open -a Transporter, drag the .pkg in, Deliver. Then App Store"
echo "Connect → the build appears under TestFlight / the version's Build."
