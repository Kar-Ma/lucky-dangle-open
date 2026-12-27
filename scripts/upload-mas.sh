#!/bin/bash
# Deliver a Store .pkg to App Store Connect from the command line — the
# scripted twin of dragging it onto Transporter. Called by ship.sh; runs on
# its own too:
#
#   scripts/upload-mas.sh dist/mas/LuckyDangle-1.7-mas.pkg
#
# One-time setup, Karthik's hands (RELEASE.md, "Store credentials"):
#   App Store Connect → Users and Access → Integrations → App Store Connect
#   API → Team Keys → + (name "luckydangle-ship", access App Manager).
#   Download the .p8 ONCE into  ~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8
#   and write the two ids into  Packaging/asc-api.env  (git-ignored):
#       ASC_KEY_ID=ABC123DEFG
#       ASC_ISSUER_ID=12345678-1234-1234-1234-123456789012
#
# On success it leaves  <pkg>.uploaded  beside the package: the pre-push
# guard (scripts/hooks/pre-push) looks for that file, so a Mac release can
# never go to the direct channel without the same version reaching the Store.
set -euo pipefail
cd "$(dirname "$0")/.."

PKG=${1:?usage: scripts/upload-mas.sh <path to LuckyDangle-<version>-mas.pkg>}
[ -f "$PKG" ] || { echo "error: $PKG does not exist (scripts/make-mas.sh <version> builds it)." >&2; exit 1; }
ENV=Packaging/asc-api.env

if [ ! -f "$ENV" ]; then
  cat >&2 <<EOF
error: $ENV is missing, so the .pkg cannot be delivered from here.

Either create the App Store Connect API key (see the header of this script,
five minutes, once) — or deliver by hand: open -a Transporter, drag in
    $PKG
press Deliver, and then record it so the pre-push guard lets the release
through:
    touch $PKG.uploaded
EOF
  exit 1
fi
# shellcheck disable=SC1090
source "$ENV"
: "${ASC_KEY_ID:?ASC_KEY_ID missing from $ENV}"
: "${ASC_ISSUER_ID:?ASC_ISSUER_ID missing from $ENV}"
KEYFILE=$HOME/.appstoreconnect/private_keys/AuthKey_$ASC_KEY_ID.p8
[ -f "$KEYFILE" ] || { echo "error: $KEYFILE missing (the .p8 downloaded with the key)." >&2; exit 1; }

# Validation first: it is the same checks App Store Connect runs on receipt
# (ITMS-90xxx), but it answers in a minute instead of an email an hour later.
echo "validating ${PKG} with App Store Connect…"
xcrun altool --validate-app -f "$PKG" -t macos \
  --apiKey "$ASC_KEY_ID" --apiIssuer "$ASC_ISSUER_ID" --output-format normal

echo "uploading ${PKG}…"
xcrun altool --upload-app -f "$PKG" -t macos \
  --apiKey "$ASC_KEY_ID" --apiIssuer "$ASC_ISSUER_ID" --output-format normal

date -R > "$PKG.uploaded"
echo
echo "delivered. App Store Connect processes it for 5–30 minutes, then it"
echo "appears under the app's TestFlight tab and can be chosen for a version."
echo "Recorded in $PKG.uploaded (the pre-push guard reads it)."
