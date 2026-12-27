#!/usr/bin/env bash
# The Windows twin of release.sh.
#
#   scripts/release-windows.sh 0.2.0
#
# The Mac path is sign -> notarize -> DMG -> Sparkle signature -> update the
# appcast. Windows is the same shape with different names: GitHub Actions
# builds and minisign-signs the installer, this pulls the result down and lays
# it out under site/public/windows/, and the app polls latest.json exactly the
# way the Mac app polls appcast.xml.
#
# This Mac cannot produce a Windows binary — no MSVC toolchain, no WebView2,
# no NSIS — so the build genuinely has to happen on the runner. What is left
# here is assembly.
set -euo pipefail

VERSION="${1:-}"
if [ -z "$VERSION" ]; then
  echo "usage: scripts/release-windows.sh <version>   e.g. 0.2.0" >&2
  exit 1
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONF="$ROOT/windows/src-tauri/tauri.conf.json"
CARGO="$ROOT/windows/src-tauri/Cargo.toml"
OUT="$ROOT/site/public/windows"

CURRENT=$(node -p "require('$CONF').version")
if [ "$CURRENT" != "$VERSION" ]; then
  echo "==> Stamping $VERSION (was $CURRENT)"
  node -e '
    const fs = require("fs");
    const [conf, version] = process.argv.slice(1);
    const c = JSON.parse(fs.readFileSync(conf, "utf8"));
    c.version = version;
    fs.writeFileSync(conf, JSON.stringify(c, null, 2) + "\n");
  ' "$CONF" "$VERSION"
  # Keep Cargo.toml in step so `cargo` and the bundle agree.
  perl -0pi -e "s/^version = \"[^\"]+\"/version = \"$VERSION\"/m" "$CARGO"

  echo "==> Commit and push the version bump, then run this again."
  echo "    git add windows && git commit -m \"Call it $VERSION\" && git push"
  exit 0
fi

echo "==> Waiting for the Windows build of $VERSION"
RUN=$(gh run list --workflow=windows-build.yml --limit 1 --json databaseId,status,conclusion,headSha \
        -q '.[0].databaseId')
gh run watch "$RUN" --exit-status >/dev/null || {
  echo "The Windows build failed. gh run view $RUN --log-failed" >&2
  exit 1
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
echo "==> Downloading the build (the windows-ci pre-release holds the latest)"
gh release download windows-ci --dir "$TMP" --clobber
BUILT=$(node -p "JSON.parse(require('fs').readFileSync('$TMP/latest.json','utf8')).version" 2>/dev/null || echo none)
if [ "$BUILT" != "$VERSION" ]; then
  echo "The windows-ci release holds $BUILT, not $VERSION — the build for this" >&2
  echo "version has not landed yet (or a later push replaced it). Run the" >&2
  echo "Windows build workflow on the right commit and try again." >&2
  exit 1
fi

SETUP=$(ls "$TMP"/*-setup.exe | head -1)
if [ ! -f "$TMP/latest.json" ]; then
  echo "No latest.json in the build — is the workflow up to date?" >&2
  exit 1
fi
if ! grep -q '"signature": "[^"]' "$TMP/latest.json"; then
  echo "The manifest has no signature. The TAURI_SIGNING_PRIVATE_KEY secret" >&2
  echo "is missing from the repo, and an unsigned update will be refused by" >&2
  echo "every installed copy." >&2
  exit 1
fi

echo "==> Laying it out under site/public/windows"
mkdir -p "$OUT"
cp "$SETUP" "$OUT/"
cp "$TMP/latest.json" "$OUT/latest.json"
# Keep the last few installers so someone mid-update is never left with a
# manifest pointing at a file that has been deleted underneath them.
ls -1t "$OUT"/*-setup.exe 2>/dev/null | tail -n +4 | xargs -r rm --

echo
echo "Ready. Nothing is live until the site deploys:"
echo "    git add site/public/windows windows && git commit -m \"Ship Windows $VERSION\" && git push"
echo
echo "Installed copies poll https://luckydangle.app/windows/latest.json and"
echo "will pick $VERSION up within a minute of the next launch."
