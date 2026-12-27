#!/bin/bash
# One release, every channel. The runbook is RELEASE.md; this is the part
# of it a script can do.
#
#   scripts/ship.sh 1.7            # Mac direct + Mac App Store
#   scripts/ship.sh 1.7 1.2.0      # …and stamp Windows 1.2.0 for the same push
#   scripts/ship.sh --check        # only the pre-flight checks, change nothing
#
# In order:
#   1. pre-flight: both Mac channels compile, the Windows shell type-checks,
#      the shared physics tests pass, the site and the Windows page build
#   2. scripts/release.sh <v>      direct channel: sign, notarize, DMG, appcast
#   3. scripts/make-mas.sh <v>     Store channel: sandboxed .pkg
#   4. scripts/upload-mas.sh       Store channel: deliver to App Store Connect
#   5. stamp the Windows version   (CI builds it on push; release-windows.sh
#                                   lays it out afterwards)
# then it prints what is left for hands: release notes, the clean-machine
# test, the App Store Connect version record, the push.
#
# Steps 3–4 are not optional and there is no flag to skip them: the Store
# carries the same version as the direct channel, always (decided Sept 22).
set -euo pipefail
cd "$(dirname "$0")/.."

CHECK_ONLY=0
MAC_VERSION=""
WIN_VERSION=""
for arg in "$@"; do
  case "$arg" in
    --check) CHECK_ONLY=1 ;;
    *) if [ -z "$MAC_VERSION" ]; then MAC_VERSION=$arg; else WIN_VERSION=$arg; fi ;;
  esac
done
if [ "$CHECK_ONLY" = 0 ] && [ -z "$MAC_VERSION" ]; then
  echo "usage: scripts/ship.sh <mac version> [windows version]   |   scripts/ship.sh --check" >&2
  exit 1
fi

step() { echo; echo "==> $*"; }
fail() { echo "error: $*" >&2; exit 1; }

# --- pre-flight -----------------------------------------------------------
step "pre-flight: working tree"
[ -z "$(git status --porcelain --untracked-files=no)" ] \
  || fail "uncommitted changes — a release is cut from a commit, not a working tree."

if [ -n "$MAC_VERSION" ]; then
  CURRENT=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Packaging/Info.plist)
  # Sparkle and App Store Connect both refuse a version that does not go up.
  HIGHEST=$(printf '%s\n%s\n' "$CURRENT" "$MAC_VERSION" | sort -V | tail -1)
  [ "$MAC_VERSION" != "$CURRENT" ] && [ "$HIGHEST" = "$MAC_VERSION" ] \
    || fail "Mac version $MAC_VERSION must be higher than the current $CURRENT."
  grep -q "RELEASE NOTES HERE" site/public/appcast.xml \
    && fail "site/public/appcast.xml still holds the previous release's RELEASE NOTES HERE placeholder."
fi
if [ -n "$WIN_VERSION" ]; then
  WIN_CURRENT=$(node -p "require('./windows/src-tauri/tauri.conf.json').version")
  WIN_HIGHEST=$(printf '%s\n%s\n' "$WIN_CURRENT" "$WIN_VERSION" | sort -V | tail -1)
  [ "$WIN_VERSION" != "$WIN_CURRENT" ] && [ "$WIN_HIGHEST" = "$WIN_VERSION" ] \
    || fail "Windows version $WIN_VERSION must be higher than the current $WIN_CURRENT."
fi

step "pre-flight: Mac, direct channel compiles"
swift build -c release --arch arm64 --arch x86_64 2>&1 | tail -1

step "pre-flight: Mac, Store channel compiles (no Sparkle, no private symbols)"
LUCKYDANGLE_BUILD_CHANNEL=mas swift build -c release --arch arm64 --arch x86_64 --scratch-path .build-mas 2>&1 | tail -1
MAS_BIN=$(LUCKYDANGLE_BUILD_CHANNEL=mas swift build -c release --arch arm64 --arch x86_64 --scratch-path .build-mas --show-bin-path)/LuckyDangle
nm "$MAS_BIN" | grep -q -E "CGSSetConnectionProperty|CGSMainConnectionID" \
  && fail "private CGS symbols in the Store binary."
otool -L "$MAS_BIN" | grep -q -i sparkle && fail "the Store binary links Sparkle."

step "pre-flight: shared physics tests (the feel is pinned)"
(cd site && node --test tests/*.test.mjs 2>&1 | tail -3)

step "pre-flight: site builds"
npm run build --prefix site 2>&1 | tail -1

# No Windows machine here: this is everything a Mac can prove about the
# Windows build — the Rust shell type-checks, clippy is quiet, the page
# bundles. CI builds the real installer on push (RELEASE.md, "Windows").
step "pre-flight: Windows shell type-checks and its page bundles"
(cd windows/src-tauri && cargo check 2>&1 | tail -1 && cargo clippy -- -D warnings 2>&1 | tail -1)
npm run build --prefix windows 2>&1 | tail -1

if [ "$CHECK_ONLY" = 1 ]; then
  echo; echo "pre-flight clean. Nothing changed."
  exit 0
fi

# --- Mac, direct channel ----------------------------------------------------
step "Mac direct $MAC_VERSION: release.sh (sign, notarize, DMG, appcast)"
scripts/release.sh "$MAC_VERSION"

# --- Mac, App Store ---------------------------------------------------------
step "Mac App Store $MAC_VERSION: make-mas.sh"
scripts/make-mas.sh "$MAC_VERSION"
PKG=dist/mas/LuckyDangle-$MAC_VERSION-mas.pkg
[ -f "$PKG" ] || fail "$PKG was not produced."

step "Mac App Store $MAC_VERSION: deliver to App Store Connect"
scripts/upload-mas.sh "$PKG"

# --- Windows ---------------------------------------------------------------
if [ -n "$WIN_VERSION" ]; then
  step "Windows $WIN_VERSION: stamp (CI builds it when this push lands)"
  scripts/release-windows.sh "$WIN_VERSION" | grep -v "git add windows" || true
fi

# --- what is left for hands -------------------------------------------------
cat <<EOF

==> built and delivered. Left for hands, in this order (RELEASE.md):

  1. Release notes: replace RELEASE NOTES HERE in site/public/appcast.xml.
  2. Clean-machine test: mv .build /tmp; mount dist/LuckyDangle-$MAC_VERSION.dmg,
     launch it, open Settings › General; mv /tmp/.build . afterwards.
  3. App Store Connect → Lucky Dangle → + Version $MAC_VERSION → What's New
     (the same notes) → Build: choose $MAC_VERSION (appears 5–30 min after
     delivery) → Save → Add for Review → Submit. Release: automatic.
  4. git add -A site Packaging windows && git commit -m "Ship $MAC_VERSION" && git push
     (Sparkle updates every direct Mac; the site deploys; Windows CI builds.)
EOF
if [ -n "$WIN_VERSION" ]; then
  cat <<EOF
  5. When the Windows build is green: scripts/release-windows.sh $WIN_VERSION,
     then git add site/public/windows && git commit -m "Ship Windows $WIN_VERSION" && git push
EOF
fi
