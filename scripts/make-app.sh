#!/bin/bash
# Builds dist/LuckyDangle.app from the release binary. No Xcode needed: an app
# bundle is just a folder convention plus an Info.plist. Ad-hoc signed, good
# for this Mac; real signing/notarization comes with the ship kit.
set -euo pipefail
cd "$(dirname "$0")/.."

# Universal build (Intel + Apple silicon). The two-arch build writes to
# .build/apple/Products/Release/ instead of .build/release/ — same binary
# and bundle names, different directory, hence BUILD_DIR.
SWIFT_BUILD_ARGS=(-c release --arch arm64 --arch x86_64)
if [ "${LUCKYDANGLE_DISABLE_SWIFTPM_SANDBOX:-0}" = "1" ]; then
  SWIFT_BUILD_ARGS+=(--disable-sandbox)
fi
swift build "${SWIFT_BUILD_ARGS[@]}"
# Ask SwiftPM where the products went; never hardcode it. The two-arch
# directory moved from .build/apple/Products to .build/out/Products with a
# toolchain update, and the old path kept a stale Sept binary that the Store
# script packaged without a murmur (found Sept 19).
BUILD_DIR=$(swift build "${SWIFT_BUILD_ARGS[@]}" --show-bin-path)

APP=dist/LuckyDangle.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks"

cp Packaging/Info.plist "$APP/Contents/Info.plist"
cp "$BUILD_DIR/LuckyDangle" "$APP/Contents/MacOS/LuckyDangle"

# Sparkle: the binary links @rpath/Sparkle.framework; in the bundle that
# lives in Contents/Frameworks, so embed the SPM artifact and point an
# rpath at it (the build's own rpaths cover only the .build layout).
SPARKLE=.build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework
cp -R "$SPARKLE" "$APP/Contents/Frameworks/"
install_name_tool -add_rpath "@executable_path/../Frameworks" "$APP/Contents/MacOS/LuckyDangle"
if [ -f Packaging/AppIcon.icns ]; then
  cp Packaging/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi

# macOS 26 (Tahoe) shows legacy .icns shrunken on a system backing tile;
# the flush squircle needs the Icon Composer format. Packaging/AppIcon.icon
# (hand-authored icon.json + full-bleed layer) compiles to Assets.car,
# which Tahoe prefers via CFBundleIconName while 14/15 keep the classic
# grid .icns above. actool also emits its own icns + plist — discarded:
# ours are already right.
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

# KeyboardShortcuts ships localized strings in a resource bundle; SPM's
# generated accessor looks for it next to the executable and in Resources.
if [ -d "$BUILD_DIR/KeyboardShortcuts_KeyboardShortcuts.bundle" ]; then
  cp -R "$BUILD_DIR/KeyboardShortcuts_KeyboardShortcuts.bundle" "$APP/Contents/Resources/"
fi
# Our own resources (charm artwork masters) travel the same way.
if [ -d "$BUILD_DIR/LuckyDangle_LuckyDangle.bundle" ]; then
  cp -R "$BUILD_DIR/LuckyDangle_LuckyDangle.bundle" "$APP/Contents/Resources/"
fi

# Sign inside-out: Sparkle's nested XPC services and helpers first, then
# the framework, then the app. Ad-hoc for now; the release script will do
# the same dance with the Developer ID identity + hardened runtime.
codesign --force --sign - --deep "$APP/Contents/Frameworks/Sparkle.framework"
codesign --force --sign - "$APP"
echo "built $APP"
