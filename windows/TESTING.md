# Windows verification

**September 22 update:** the current release process permits automated preflight
and signed Windows CI without a borrowed Windows-machine test. The older field
checklist below is useful when hardware is available, not an additional release
gate. Current binaries are signed; the historical unsigned-build section is not
the current distribution state.

## Personal photo charms

- Run shared tests from `site/`, `npm run build` from `windows/`, and
  `cargo test --lib` / `cargo clippy --all-targets -- -D warnings` in `src-tauri/`.
- With Vite running and Playwright available, run
  `node windows/tests/photo-charms.browser.cjs` from the repository root.
  Set `NODE_PATH` if Playwright is external and `CHROME_EXECUTABLE` if necessary.
  This uses mocked Tauri IPC; Rust persistence is exercised by the Rust tests.
- Optional native review: import JPEG/PNG; check drag crop, caption fit, failed
  import preserving the old photo, cancel, reload, replacement and removal.
  Locket opens/closes/reverses, gallery actions stay local, tray icon stays generic.
  Grab both rear body and open lid; transparent margins pass through. Test at
  differing DPI, display transfer, lock/sleep, reduced motion, and interrupted drag.
- The new shared font folder must be materialized in CI just like charm art.

## Historical borrowed-laptop checklist

*(Historical premise: written before launch, when nothing had met a real
Windows cursor. Windows has since shipped — 1.1.0 is live and field-tested.
The checklist remains useful for release candidates. Currently wanted: one
real-Windows walk of the "Make it yours" stamp — open a genuine signed
/yours link, confirm About says whose luck it holds — and one install on a
machine without WebView2 once the bundled-runtime build ships.)*

## Before you go: get the build

The Mac can't produce a Windows binary, so GitHub builds it.

1. Push the branch (or hit **Run workflow** on the *Windows build* workflow in
   the Actions tab).
2. When it goes green, download the artifact — `lucky-dangle-windows`:

```bash
gh release download windows-ci --repo Kar-Ma/lucky-dangle --dir ~/Desktop/luckydangle-win
```

(Since Sept 23 the build lives on the rolling `windows-ci` pre-release,
not as an Actions artifact.)

That gives you two files:

| File | Use it when |
| --- | --- |
| `Lucky Dangle_0.1.0_x64-setup.exe` | Normal install. Registers `luckydangle://` and the login item. **Test with this one.** |
| `LuckyDangle-portable.exe` | Nothing gets installed — good if your friend would rather you didn't. No deep links, no autostart. |

**The repo is private, so the laptop can't download these itself.** Put them on
a USB stick, or upload them somewhere you can reach from his machine. Do this
tonight, not in front of him.

## The SmartScreen wall

The build is **unsigned** — no certificate yet. Windows will say
**"Windows protected your PC"** and offer only a *Don't run* button.

> Click **More info**, then **Run anyway**.

This is expected and it is the single biggest open problem for actually
selling this. Even once signed, Microsoft's reputation system needs weeks and
hundreds of clean installs before the warning stops. Watch your friend's face
when it appears — that reaction is the thing to design around.

## The checklist

Work down it in order. The first four are the ones that could sink the whole
approach; everything below is polish.

### 1. Click-through — the one that matters most

The charm hangs from the top of the screen. Everything except the charm itself
must behave as if the app isn't there.

- [ ] Click the desktop *behind* the charm's window — does it select icons?
- [ ] Drag-select a box across the top of the screen
- [ ] Click a browser tab, a menu bar, a title bar under the overlay strip
- [ ] Right-click the desktop under it

If any of these are swallowed, the cursor poll isn't flipping the window back
to click-through. That's `set_interactive` in `lib.rs` and the `pointermove`
handler in `overlay.js`.

### 2. The grab

- [ ] Move the cursor onto the charm — does it turn into a grab hand?
- [ ] Grab it, swing it, let go — does it carry the throw?
- [ ] Does it feel like the Mac app? Put them side by side if you can.
- [ ] Drag it up to the top edge and let go — does the anchor slide, and is it
      still there after a quit and relaunch?
- [ ] Click without moving — does the ritual fire?

### 3. Does it stay out of the way

- [ ] Alt-Tab — the charm must not appear as a window
- [ ] Check the taskbar — it must not be there either
- [ ] Open something full-screen (a video, a game). The overlay **will** draw
      over borderless-fullscreen. Note how bad it looks; the fix is a
      foreground-window check that auto-hides, not yet written.

### 4. DPI and monitors

This is where Windows usually breaks things.

- [ ] What's the laptop's display scaling? (Settings → System → Display →
      Scale.) 125% and 150% are the common ones and are the risky cases.
- [ ] Is the charm the right size, or tiny/huge?
- [ ] Does the grab work where the charm *looks*, or is the hit area offset?
      An offset here means the physical/logical pixel conversion in the cursor
      poll is wrong.
- [ ] Plug in a second monitor if there is one. The charm should stay on the
      primary, matching the Mac app.

### 5. Tray and shortcuts

- [ ] Tray icon present, near the clock (it may be hidden under the `^`)
- [ ] **Left click** the tray icon — charm hides, click again, it's back
- [ ] Right click — the full menu
- [ ] Every charm in *Choose a charm* switches, and each hangs at its own height
- [ ] <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>D</kbd> hangs and unhangs from anywhere
- [ ] <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>S</kbd> performs the ritual
- [ ] **Confirm <kbd>Ctrl</kbd>+<kbd>S</kbd> still saves normally** in Notepad
      or Word. It must — the app deliberately doesn't take it — but prove it.

### 6. Settings window

- [ ] *Settings…* opens; the gallery shows every charm hanging
- [ ] Clicking a card changes the real charm
- [ ] The three sliders move the live charm as you drag
- [ ] *Hang it at login* — tick it, reboot if he'll let you, confirm it returns

### 7. Charm packs

- [ ] *Open my charms folder* opens Explorer with a `README.txt` in it
- [ ] Make a folder with any PNG and this `charm.json`:

```json
{ "name": "Test", "image": "whatever.png", "frame": [64, 84] }
```

- [ ] *Reload charms* — does it appear in the menu and the gallery?
- [ ] Does it hang and swing like a real one?

### 8. Deep links (installer build only)

In the Run box (<kbd>Win</kbd>+<kbd>R</kbd>):

- [ ] `luckydangle://bless`
- [ ] `luckydangle://dangle` / `luckydangle://undangle`

### 9. Leaving cleanly

- [ ] *Quit Lucky Dangle* from the tray actually exits (check Task Manager)
- [ ] Uninstall: Settings → Apps → Lucky Dangle → Uninstall
- [ ] Delete the leftovers: `%APPDATA%\app.luckydangle.desktop`

Do this before you leave. He lent you his laptop.

## Bring back

Even rough notes are enough, but these three are worth being precise about:

1. **What the display scaling was** (100/125/150%) and whether the grab lined
   up with the charm.
2. **Whether anything got swallowed** — any click that should have gone to
   Windows and didn't.
3. **Whether it feels like the Mac app.** That's the whole product. If the
   swing is stiff or the throw is dead, nothing else on this list matters.

Photos or a phone video of the swing beat a description.

## "Hang from" on two monitors (added Sept 19, 2026)

Built and exercised only on the Mac dev shell with a virtual display; this
is the real-Windows walk it still needs. Best case: two monitors at
DIFFERENT scaling (say 100% and 150%) — that is where the risk lives.

1. One monitor: the tray has no "Hang from" item and Settings › Position has
   no "Hang from" row. Nothing else changed.
2. Plug in the second monitor. Within a second or two the tray gains
   **Hang from Display 2 · WxH** (the numbers should match Windows' own
   Display settings). Settings › Position gains the row.
3. Click it. The charm pulls up, then drops in on the other monitor, at the
   same left/center/right spot. **Grab it, throw it, right-click it** — the
   hit area must sit on the charm, not beside it (scaling bug if not).
4. Turn on *Show diagnostics* there: `page … x 420` should still say 420 CSS
   px tall. 350 or 630 means the ratio re-fit did not run.
5. The tray item now names the first monitor. Click it; the charm goes back.
6. Choose the second monitor again, then unplug it. The charm comes home to
   the main display by itself. Plug it back in: the charm returns.
7. Quit and relaunch with both attached: it starts on the chosen monitor.
8. Three monitors, if anyone has them: the item becomes a "Hang from"
   submenu with a checkmark.
