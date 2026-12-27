# Shipping

Three channels, always released together.

| Channel | Signed with | Updates |
|---|---|---|
| Direct Mac (DMG) | Developer ID, notarised, hardened runtime | Sparkle, EdDSA-signed feed at `/appcast.xml` |
| Mac App Store | Apple Distribution + Mac Installer Distribution, sandboxed | Apple |
| Windows installer | Azure Artifact Signing, organisation-validated | Tauri updater, minisign-verified `/windows/latest.json` |

## One run

```sh
scripts/ship.sh <mac-version> [windows-version]
```

**Pre-flight** (`--check` runs only this):

- The tracked tree is clean, versions go up, no placeholder release notes remain.
- Both Mac variants compile, universal.
- `nm` and `otool` confirm the Store binary contains no private symbols and no Sparkle.
- Shared physics tests, site build, `cargo check` and clippy with warnings as errors.

**Direct Mac** (`release.sh`): stamp the version, build, sign inside-out,
build the styled DMG, notarise, staple, create the Sparkle signature, copy
the DMG into the site, update the download link, insert the appcast item.

**Mac App Store** (`make-mas.sh`, `upload-mas.sh`): sandboxed build on its
own scratch path, embedded profile, signed `.pkg`, validate and upload.

**Windows**: the script only stamps the version. After the push, GitHub
Actions builds and signs. `release-windows.sh` then downloads the result,
checks its version and signature, and lays it into the site.

**Left for hands**: write the release notes, run the clean-machine test,
submit the version in App Store Connect, and push. Pushing deploys the
site, which publishes the update feeds. The script takes 20 to 30 minutes;
Windows CI another 10 to 15.

## Guards, and why each exists

| Guard | The incident |
|---|---|
| **Clean-machine test**: move `.build` away and launch the packaged app, including Settings | `Bundle.module` fell back to an absolute path that exists only on the build Mac. 0.9 crashed at launch elsewhere; 0.9.1 crashed on opening Settings through a vendored library. Both withdrawn the same evening |
| **Ask the compiler for the output path** (`--show-bin-path`) | A toolchain update moved the output folder and a stale binary was packaged without complaint |
| **Pre-push hook** refuses a new appcast version without its Store delivery, or with placeholder notes | Policy, written before it could happen: never release to one Mac channel alone |
| **DMG build refuses if a same-named volume is mounted**, and waits for Finder | A forgotten mounted DMG received the new layout; Finder timing failed twice |
| **`signtool verify` gates the Windows artefact**; physics tests gate the build | A signed installer that does not verify is worse than none |
| **Defender scan with an EICAR control** (`defender-check.yml`) | Early scans were "clean" because the runner excludes the drives being scanned. If the control is not detected, the scan proves nothing |
| **Panic hook writing `crash.log`** on Windows | Startup crashes were misdiagnosed until a customer's log showed a taken hotkey was fatal |

## What I could not automate

- **Antivirus reputation.** A new installer has a new hash, and some
  vendors block unknown hashes however clean the file is. Signing helps;
  it does not solve it.
- **Hardware.** I have no Windows PC. CI builds, signs and scans; real
  machines belong to customers. That is a known gap, and the crash log and
  the update channel are how I live with it.

## Running these yourself

`make-app.sh`, `build-dmg.sh` and `ship.sh --check` run on any Mac with
Swift, Node and Rust. Everything that signs or uploads needs your own
certificates, notary profile, Sparkle key, App Store Connect key or Azure
account. The Windows workflow builds unsigned, with a warning, when its
secrets are absent.
