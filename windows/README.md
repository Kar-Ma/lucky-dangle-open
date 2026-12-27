# Windows app

Tauri v2. Rust owns the window and the system; JavaScript draws.

This folder is not standalone. It imports the rope and the charm catalog
from the website through a Vite alias (`@shared` → `../site/src/lib`), and
`public/charms`, `public/fonts` and `public/sounds` are symlinks into
`site/public`. Take `site/src/lib` with it, or copy those in.

```sh
npm install
cargo tauri dev            # the real app (also runs on macOS for development)
npm run dev                # the drawing alone, in a browser
```

Installers are built and signed by `.github/workflows/windows-build.yml`.
Without signing secrets it builds unsigned and says so.

## Map

| File | What it is |
|---|---|
| `src-tauri/src/lib.rs` | Transparent always-on-top window, 60 Hz cursor poll, hotkeys, deep links, updater, crash log |
| `src-tauri/src/hang.rs` | Choosing a monitor |
| `src-tauri/src/tray.rs` | Tray menu |
| `src-tauri/src/stamp.rs` | Ed25519 ownership stamp verification |
| `src-tauri/src/photos.rs`, `settings.rs` | Persistence |
| `src/overlay.js` | Drawing, physics stepping, hit testing |
| `src/settings.js`, `photo-editor.js` | Settings window and photo charms |
| `scripts/sign.ps1` | Azure Artifact Signing hook, run inside Tauri's bundle step |

## Traps

- **DPI.** Pass physical pixels from Rust and divide by
  `devicePixelRatio` in the page. Tauri's scale factor and the webview's
  disagreed at 150%, and the charm could not be grabbed.
- **The cursor poll is also the watchdog.** Do not pause it to save power.
- **Do not await window calls during boot.**
- **Sign inside the bundle step.** Signing afterwards invalidates the
  updater signature.
- **A taken global hotkey must not be fatal.** It was, once.
- **No "send to back".** Windows has no supported way to do it.

`TESTING.md` has the manual checklist for when real hardware is available.

Forking: change the updater endpoint and public key in
`src-tauri/tauri.conf.json`, the stamp key in `stamp.rs`, and the signing
account in `scripts/sign.ps1`.
