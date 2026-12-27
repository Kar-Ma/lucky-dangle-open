# Scripts

How an SPM Mac app gets packaged, signed and released without Xcode, and
the helpers around the store. The story behind them is in
[docs/SHIPPING.md](../docs/SHIPPING.md).

| Script | Does | Runs for you? |
|---|---|---|
| `make-app.sh` | Builds `dist/LuckyDangle.app`, universal, ad-hoc signed | Yes |
| `build-dmg.sh`, `make-dmg-background.sh` | Styled DMG | Yes (needs Finder access) |
| `make-icon.sh` | App icon from the app's own renderer | Yes |
| `ship.sh` | Pre-flight plus all three channels. `--check` is pre-flight only | `--check` yes; the rest needs certificates |
| `release.sh` | Sign, notarise, staple, Sparkle signature, appcast entry | Needs Developer ID, a notary profile, a Sparkle key |
| `make-mas.sh`, `upload-mas.sh` | Sandboxed Mac App Store build and upload | `--dev` with an Apple Development certificate |
| `release-windows.sh` | Stamps the Windows version; later fetches the signed CI build | Stamping yes |
| `hooks/pre-push`, `install-hooks.sh` | Refuses a push that releases to one Mac channel alone | Yes |
| `provision-enterprise.mjs` | Creates a company with seats | Needs the database |
| `mint-stamp.mjs` | Mints a "Make it yours" link by hand | Needs the signing key |
| `migrate-licensing-db.mjs`, `maybe-migrate-preview.mjs`, `inspect-licensing-store.mjs` | Database migrations and inspection | Needs the database |
| `prepare-wallpapers.cjs`, `mas-screenshots.sh`, `*.swift` | Asset preparation | Mostly need source art that is not in this copy |
