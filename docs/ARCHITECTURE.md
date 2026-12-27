# Architecture

Three apps share one idea: a charm hangs from a simulated cord at the top
of the screen.

```
Sources/LuckyDangle     Mac app (Swift, SwiftUI, AppKit)        own rope: RopeModel.swift
Sources/LicensingCore   Ed25519 token verification (Swift)
site/                   Website + store + backend (Astro, Vercel functions)
  src/lib/rope.mjs        the rope, in JavaScript  ─┐
  src/lib/charms.mjs      the charm catalog        ─┤ imported by windows/
  public/charms|fonts|sounds                       ─┘ (symlinked into windows/public)
windows/                Windows app (Tauri v2: Rust shell, JS drawing)
scripts/                Build, package, sign and release
```

There are two rope implementations, Swift and JavaScript. The website and
the Windows app share the JavaScript one. `site/tests/rope.test.mjs` pins
the JavaScript feel; Swift parity is judged by eye, deliberately.

## The rope

- 12 points, 15.5 pt segments.
- Position Verlet integration, damping 0.98, gravity 0.125 per step.
- 5 constraint passes per step, stretch clamped at 1.4×.
- A two-sine "wind" so it is never perfectly still.
- Fixed 1/120 s steps with an accumulator, whatever the display rate.
- Interaction: drag and release, flick, dangle/undangle (a dip, then a
  0.3 s lift), brushing it with the cursor, and sliding the anchor along
  the top edge when held high.

### Lifting the rope

**JavaScript.** `site/src/lib/rope.mjs` has no DOM and no npm
dependencies. It imports one constant object, `ROPE`, from `charms.mjs`.
Copy `rope.mjs` and inline:

```js
const ROPE = { count: 12, segment: 15.5, rest: 170.5, hangY: -4 };
```

You supply the frame loop: call it with elapsed time and draw the points.
`site/tests/rope.test.mjs` shows every entry point in use.

**Swift.** `RopeModel.swift` does not compile alone. It refers to `Charm`
(for `hangOffset`) and `PhotoRitualState`. To lift it: copy the file,
replace the `charm` property with a `hangOffset: Double`, and delete
`photoRitual` and its two `close()` calls. Foundation and AppKit are then
all it needs. Drive it from a `CADisplayLink` as `CharmHostingView` does.

## The Mac overlay

`AppDelegate.setUpPanel()` creates a borderless, non-activating, clear
`NSPanel` as wide as the screen and 640 pt tall, at status-bar level, on
all Spaces and over full-screen apps.

- **Click-through.** `ignoresMouseEvents` starts true. A 30 Hz poll of
  `NSEvent.mouseLocation` (no permissions needed) flips it off only while
  the pointer is near the charm.
- **Send to back.** A lower window level puts the charm behind your
  windows; hit testing then also checks which window is under the pointer.
- **Hang from.** `HangDisplay.swift` remembers a display by UUID and comes
  home to the main display if that one is unplugged.
- **Power.** At rest the view publishes every fifth frame; fully retracted,
  the display link parks.
- **Private API.** Exactly one use: setting the hover cursor from a
  background app. The `LUCKYDANGLE_MAS` compile flag removes it, along with
  Sparkle, for the Mac App Store build.

## The Windows overlay

Rust (`windows/src-tauri/src/`) owns the transparent window, a 60 Hz
cursor poll, the tray, global hotkeys, deep links, the updater and a panic
hook that writes `crash.log`. JavaScript (`windows/src/overlay.js`) does
all drawing, physics and hit testing.

Traps that cost real days:

- Send **physical pixels** over IPC and divide by `devicePixelRatio` in
  the page. Tauri's scale factor and the webview's can disagree.
- Never stop the cursor poll; it is also the watchdog.
- Never await window calls during boot.
- Run Authenticode signing inside Tauri's bundle step, or it invalidates
  the updater's own signature.
- No spaces in installer file names.

## Charms

The catalog is an `enum Charm` in Swift and a `CHARMS` array in
`charms.mjs`. Bodies are PNG masters; code draws the cord, most beads and
every moving part.

**Add a charm on web and Windows:** put the PNG in `site/public/charms`,
add one `CHARMS` entry, update the count in `site/tests/new-charms.test.mjs`.
A `flick` ritual needs nothing more.

**Add a charm on Mac:**

1. PNG into `Sources/LuckyDangle/Resources`, and a `.copy` line in `Package.swift`.
2. A view that loads it through `AppResources.bundle`. Never `Bundle.module`:
   it crashes on every Mac but the one that built it.
3. A case in `Charm`, and its exhaustive switches.
4. An attach point and a `charmBody` case in `CharmView`.
5. A menu icon in `AppDelegate.drawnCharmIcon`.

## Developer switches (Mac)

The debug binary renders to a PNG and exits when asked, which is how
visual changes get checked without launching the app:

```sh
LUCKYDANGLE_RENDER_PREVIEW=/tmp/charm.png .build/debug/LuckyDangle
LUCKYDANGLE_SETTINGS_TAB=general LUCKYDANGLE_RENDER_SETTINGS=/tmp/settings.png .build/debug/LuckyDangle
```

Others: `LUCKYDANGLE_PREVIEW_CHARM`, `LUCKYDANGLE_CUSTOM_EMOJI`,
`LUCKYDANGLE_PHYSICS_TEST`, `LUCKYDANGLE_CURSOR_DEBUG`,
`LUCKYDANGLE_BUILD_CHANNEL=mas`. Search the source for `LUCKYDANGLE_`.

In the browser, the site exposes `window.__dangle` (`select`, `ritual`,
`toggle`, `setEmoji`, `advance(seconds)`) for headless checks.

## If you fork

Replace these before you ship anything, or your build points at my
infrastructure:

- Sparkle feed URL and public key: `Packaging/Info.plist`.
- Tauri updater endpoint and public key: `windows/src-tauri/tauri.conf.json`.
- Ownership stamp public key: `Sources/LuckyDangle/OwnershipStamp.swift`,
  `windows/src-tauri/src/stamp.rs`.
- Stripe payment links: `site/src/pages/index.astro`, `discount.astro`.
- Bundle identifier and signing settings: `Packaging/`, `scripts/`,
  `windows/scripts/sign.ps1`.
- The artwork and the name. See `LICENSE-ART.md`.
