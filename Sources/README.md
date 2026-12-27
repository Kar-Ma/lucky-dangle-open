# Mac app

Swift, SwiftUI and AppKit, built with Swift Package Manager. macOS 14+.
There is no Xcode project, on purpose.

```sh
swift build
swift run
swift test
scripts/make-app.sh        # dist/LuckyDangle.app, universal, ad-hoc signed
```

## Map

| File | What it is | Take it alone? |
|---|---|---|
| `LuckyDangle/RopeModel.swift` | The Verlet rope | With two small edits. See [docs/ARCHITECTURE.md](../docs/ARCHITECTURE.md#lifting-the-rope) |
| `LuckyDangle/AppDelegate.swift` | The overlay panel, click-through hit testing, menus, rituals | The panel and hit-testing parts need only AppKit |
| `LuckyDangle/HangDisplay.swift` | Choosing and remembering a display | Yes |
| `LuckyDangle/AppResources.swift` | Safe resource bundle lookup for a packaged SPM app | Yes, and you should |
| `LuckyDangle/Charm.swift`, `CharmView.swift`, `BeadsView.swift`, `CordDressing.swift` | The catalog and how a charm is assembled on the cord | Together |
| `LuckyDangle/*View.swift` | One file per charm | Each needs its artwork, which is not open. See `LICENSE-ART.md` |
| `LuckyDangle/PhotoCharm*.swift` | Photo print and locket: import, crop, store | Together |
| `LuckyDangle/OwnershipStamp.swift` + `LicensingCore/` | Offline Ed25519 token verification | `LicensingCore` stands alone (CryptoKit) |
| `LuckyDangle/SettingsView.swift` | Settings and the gallery | No |

Depends on `Vendor/KeyboardShortcuts` (MIT, patched: see below) and, for
the direct channel, Sparkle.

## One thing to copy even if you copy nothing else

Never load resources with `Bundle.module` in an app you package from SPM.
Its fallback is an absolute path into your `.build` folder, so the app
works on your Mac and crashes on every other one. Use the lookup in
`AppResources.swift`. The vendored KeyboardShortcuts carries the same fix.

## Two variants

`LUCKYDANGLE_BUILD_CHANNEL=mas` sets the `LUCKYDANGLE_MAS` compile flag:
no Sparkle, no private cursor API, sandboxed. `scripts/make-mas.sh --dev`
builds it signed for your own Mac.
