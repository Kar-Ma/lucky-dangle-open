//! The Windows shell around the shared charm.
//!
//! Everything visible is drawn by the webview from `windows/src/overlay.js`;
//! this half owns the things a web page cannot do — a transparent always-on-top
//! window that does not steal clicks, a cursor poll, the tray, global hotkeys,
//! autostart, the `luckydangle://` scheme, the settings file, and charm packs.

mod hang;
mod photos;
mod settings;
mod stamp;
mod tray;

use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::time::Duration;

use serde::Serialize;
use tauri::{
    AppHandle, Emitter, Manager, WebviewUrl, WebviewWindowBuilder, WindowEvent,
};
use tauri_plugin_autostart::MacosLauncher;
use tauri_plugin_global_shortcut::{Code, Modifiers, Shortcut, ShortcutState};

pub use settings::Settings;

/// How tall the overlay needs to be: the rope's rest length plus the longest
/// charm's body and a margin for a hard swing. Logical pixels.
const OVERLAY_HEIGHT: f64 = 420.0;

/// The cursor poll. The Mac app polls at 30 Hz; Windows gets 60 so the grab
/// feels immediate, which it can afford — this is a `GetCursorPos` equivalent
/// in Rust, not a webview round trip.
const POLL_HZ: u64 = 60;

/// Shared with the poll thread so it knows whether the window is currently
/// grabbable — while it is, the OS delivers real events and the poll stands
/// down rather than fighting the drag.
pub struct Interactive(pub Arc<AtomicBool>);

/// What the poll thread last saw, readable over `invoke`.
///
/// The poll talks to the page by emitting events; if THAT is the broken link,
/// asking the page what it received tells you nothing. Commands travel the
/// other direction, so parking the poll's own view here means the diagnostics
/// readout can show what Rust believes even when nothing it emits arrives.
#[derive(Default, Clone, Serialize)]
pub struct PollStatus {
    pub ticks: u64,
    pub emits: u64,
    pub cursor: [f64; 2],
    pub window_at: [f64; 2],
    pub window_size: [f64; 2],
    pub inside: bool,
    pub last_error: String,
}
pub struct Poll(pub Arc<std::sync::Mutex<PollStatus>>);

/// The renderer decides, per frame, whether the cursor is touching painted
/// charm; this is how it tells the window to start or stop catching clicks.
#[tauri::command]
fn ownership_summary(app: AppHandle) -> Option<stamp::Owner> {
    stamp::owner(&app)
}

#[tauri::command]
fn set_interactive(
    app: AppHandle,
    state: tauri::State<'_, Interactive>,
    interactive: bool,
) -> Result<(), String> {
    state.0.store(interactive, Ordering::Relaxed);
    if let Some(win) = app.get_webview_window("charm") {
        win.set_ignore_cursor_events(!interactive)
            .map_err(|e| e.to_string())?;
    }
    Ok(())
}

/// What the poll sends the renderer each tick: the cursor in window-relative
/// logical pixels, and whether it is over the window at all.
#[derive(Clone, Serialize)]
struct CursorReport {
    x: f64,
    y: f64,
    inside: bool,
}

/// One instruction to the renderer. Everything the tray, the hotkeys and the
/// deep links do arrives as one of these.
#[derive(Clone, Serialize, Default)]
pub struct Command {
    pub kind: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub slug: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub value: Option<f64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub glyph: Option<String>,
}

impl Command {
    pub fn new(kind: &str) -> Self {
        Self { kind: kind.into(), ..Default::default() }
    }
    pub fn with_slug(kind: &str, slug: String) -> Self {
        Self { kind: kind.into(), slug: Some(slug), ..Default::default() }
    }
}

pub fn send(app: &AppHandle, cmd: Command) {
    let _ = app.emit("command", cmd);
}

/// `luckydangle://bless` — the whole blessing, the same scheme the Mac app
/// registers so a friend's link works on either platform.
fn handle_deep_link(app: &AppHandle, urls: &[String]) {
    for url in urls {
        // "Make it yours": the signed ownership stamp from the buyer's
        // welcome email. Handled on the raw URL (tokens are case-sensitive);
        // a good one is celebrated with the blessing ritual.
        let lower = url.to_ascii_lowercase();
        if lower.starts_with("luckydangle://yours") {
            if let Some((_, query)) = url.split_once('?') {
                if let Some(token) = query
                    .split('&')
                    .find_map(|pair| pair.strip_prefix("license="))
                {
                    if stamp::adopt(app, token).is_some() {
                        send(app, Command::new("bless"));
                    }
                }
            }
            continue;
        }
        let action = url
            .trim_start_matches("luckydangle://")
            .trim_end_matches('/')
            .to_ascii_lowercase();
        // The Mac app's vocabulary, verbatim: bless is the advertised one,
        // `ritual` is its silent alias, and the plainer verbs stay for scripts
        // that want exactly one thing.
        match action.as_str() {
            "bless" | "ritual" => send(app, Command::new("bless")),
            "dangle" => send(app, Command::new("dangle-on")),
            "undangle" => send(app, Command::new("dangle-off")),
            "flick" => send(app, Command::new("flick")),
            other => {
                // luckydangle://charm/nazar
                if let Some(slug) = other.strip_prefix("charm/") {
                    send(app, Command::with_slug("charm", slug.to_string()));
                }
            }
        }
    }
}

/// Open the settings window, or focus it if it is already up.
///
/// Split in two on purpose: `#[tauri::command]` on a `pub` function at the
/// crate root collides with `generate_handler!` in the same module (the
/// generated macro ends up imported twice), so the command stays private and
/// the tray calls this plain helper.
pub fn open_settings_window(app: &AppHandle, tab: &str) -> Result<(), String> {
    if let Some(win) = app.get_webview_window("settings") {
        let _ = win.show();
        let _ = win.set_focus();
        let _ = win.emit("settings-tab", tab);
        return Ok(());
    }
    let url = format!("settings.html?tab={tab}");
    WebviewWindowBuilder::new(app, "settings", WebviewUrl::App(url.into()))
        .title("Lucky Dangle Settings")
        // The Mac settings window is 840 x 700; matching it keeps the three
        // gallery columns and the card proportions identical across platforms.
        .inner_size(840.0, 700.0)
        .min_inner_size(660.0, 520.0)
        .resizable(true)
        .center()
        .build()
        .map_err(|e| e.to_string())?;
    Ok(())
}

#[tauri::command]
fn show_settings(app: AppHandle, tab: Option<String>) -> Result<(), String> {
    open_settings_window(&app, tab.as_deref().unwrap_or("gallery"))
}

// ---------------------------------------------------------------------------
// Hotkeys
// ---------------------------------------------------------------------------

/// The Mac app's defaults are ⌃D and ⌃S. Those cannot come across as-is:
/// on Windows Ctrl+S is Save in essentially every application, and a global
/// grab would break saving system-wide. Ctrl+Alt keeps the D/S mnemonics
/// while leaving the universal shortcuts alone.
fn hotkey_dangle() -> Shortcut {
    Shortcut::new(Some(Modifiers::CONTROL | Modifiers::ALT), Code::KeyD)
}
fn hotkey_ritual() -> Shortcut {
    Shortcut::new(Some(Modifiers::CONTROL | Modifiers::ALT), Code::KeyS)
}

/// Registers whichever global hotkeys are still free, one at a time, and
/// says whether both are now held. Individually, because when another
/// process owns just one of them the other should still work; idempotent,
/// because the retry loop calls it again and already-held keys must not
/// grow second handlers.
fn register_hotkeys(app: &AppHandle) -> bool {
    use tauri_plugin_global_shortcut::GlobalShortcutExt;
    let gs = app.global_shortcut();
    let mut all = true;
    if !gs.is_registered(hotkey_dangle()) {
        let h = app.clone();
        all &= gs
            .on_shortcut(hotkey_dangle(), move |_app, _shortcut, event| {
                if event.state() == ShortcutState::Pressed {
                    send(&h, Command::new("toggle-dangle"));
                }
            })
            .is_ok();
    }
    if !gs.is_registered(hotkey_ritual()) {
        let h = app.clone();
        all &= gs
            .on_shortcut(hotkey_ritual(), move |_app, _shortcut, event| {
                if event.state() == ShortcutState::Pressed {
                    send(&h, Command::new("ritual"));
                }
            })
            .is_ok();
    }
    all
}

// ---------------------------------------------------------------------------
// App
// ---------------------------------------------------------------------------

/// The panic hook is the crash fix that actually matters: both 1.0.0
/// crash reports (Windows 11, WebView2 present and ruled out by a customer's
/// screenshot) died as bare panic-aborts (0xc0000409 — this crate builds
/// with panic = "abort") leaving nothing to inspect. The hook runs before
/// the abort, on any thread, writes what broke to a file the customer can
/// send, and says so out loud. Installed first thing in main(), before any
/// startup code that could panic.
#[cfg(windows)]
pub fn install_crash_reporter() {
    std::panic::set_hook(Box::new(|info| {
        let location = info
            .location()
            .map(|l| format!("{}:{}", l.file(), l.line()))
            .unwrap_or_else(|| "unknown location".into());
        let message = info
            .payload()
            .downcast_ref::<&str>()
            .map(|s| s.to_string())
            .or_else(|| info.payload().downcast_ref::<String>().cloned())
            .unwrap_or_else(|| "unknown panic".into());
        let backtrace = std::backtrace::Backtrace::force_capture();
        let dir = std::env::var("LOCALAPPDATA")
            .map(std::path::PathBuf::from)
            .unwrap_or_else(|_| std::env::temp_dir())
            .join("LuckyDangle");
        let _ = std::fs::create_dir_all(&dir);
        let log = dir.join("crash.log");
        let _ = std::fs::write(
            &log,
            format!(
                "Lucky Dangle crash report\nversion: {}\nwhere: {}\nwhat: {}\n\nbacktrace:\n{}\n",
                env!("CARGO_PKG_VERSION"),
                location,
                message,
                backtrace,
            ),
        );
        rfd::MessageDialog::new()
            .set_level(rfd::MessageLevel::Error)
            .set_title("Lucky Dangle hit a problem")
            .set_description(format!(
                "Lucky Dangle crashed, and wrote a small report to:\n{}\n\nPlease email that file to hello@luckydangle.com and we will fix this. Sorry for the stumble.",
                log.display(),
            ))
            .show();
    }));
}

#[cfg(not(windows))]
pub fn install_crash_reporter() {}

/// Without the Edge WebView2 runtime the app cannot draw a single pixel:
/// 1.0.0 customers whose installer silently failed to download it got a
/// bare panic-abort (Event ID 1000, 0xc0000409) and a phantom tray icon.
/// The installer now carries the runtime (webviewInstallMode:
/// offlineInstaller), and this guard turns any remaining broken-runtime
/// machine into a plain explanation instead of a silent crash.
#[cfg(windows)]
fn ensure_webview2() {
    if tauri::webview_version().is_ok() {
        return;
    }
    rfd::MessageDialog::new()
        .set_level(rfd::MessageLevel::Error)
        .set_title("Lucky Dangle cannot start")
        .set_description(
            "A Windows component Lucky Dangle needs is missing or broken: \
the Microsoft Edge WebView2 Runtime.

Install it from:
https://developer.microsoft.com/en-us/microsoft-edge/webview2/

then open Lucky Dangle again. If it keeps happening, email hello@luckydangle.com and we will help.",
        )
        .show();
    std::process::exit(1);
}

pub fn run() {
    #[cfg(windows)]
    ensure_webview2();

    let interactive = Arc::new(AtomicBool::new(false));
    let poll_health = Arc::new(std::sync::Mutex::new(PollStatus::default()));

    tauri::Builder::default()
        // Must be first: a second launch (or a deep link) hands its argv to
        // the running instance instead of starting a second charm.
        .plugin(tauri_plugin_single_instance::init(|app, argv, _cwd| {
            let urls: Vec<String> = argv
                .iter()
                .filter(|a| a.starts_with("luckydangle://"))
                .cloned()
                .collect();
            if urls.is_empty() {
                // Launched again with no link: treat it as "show me the charm".
                send(app, Command::new("dangle-on"));
            } else {
                handle_deep_link(app, &urls);
            }
        }))
        .plugin(tauri_plugin_deep_link::init())
        .plugin(tauri_plugin_opener::init())
        .plugin(tauri_plugin_process::init())
        .plugin(tauri_plugin_updater::Builder::new().build())
        .plugin(tauri_plugin_global_shortcut::Builder::new().build())
        .plugin(tauri_plugin_autostart::init(
            MacosLauncher::LaunchAgent,
            None,
        ))
        .manage(Interactive(interactive.clone()))
        .manage(Poll(poll_health.clone()))
        .manage(tray::TrayMenu(std::sync::Mutex::new(None)))
        .invoke_handler(tauri::generate_handler![
            ownership_summary,
            photos::load_photos,
            photos::save_photo,
            photos::save_prints,
            photos::remove_photo,
            settings::load_settings,
            settings::save_settings,
            set_interactive,
            show_settings,
            tray::refresh_tray,
            tray::popup_menu,
            set_autostart,
            sync_overlay,
            hang::list_displays,
            open_url,
            check_for_updates,
            diagnostics,
        ])
        .setup(move |app| {
            let handle = app.handle().clone();

            // ---- The overlay window ----------------------------------
            // Transparent, undecorated, always on top, absent from the
            // taskbar and Alt-Tab: a charm is furniture, not an app window.
            let win = WebviewWindowBuilder::new(app, "charm", WebviewUrl::default())
                .title("Lucky Dangle")
                .transparent(true)
                .decorations(false)
                .always_on_top(true)
                .skip_taskbar(true)
                .shadow(false)
                .resizable(false)
                .focused(false)
                .visible(false)
                .build()?;

            let chosen = settings::load_settings(handle.clone()).hang_display;
            position_overlay(&win, &chosen)?;

            // Click-through until the renderer says the cursor is on the charm.
            win.set_ignore_cursor_events(true)?;
            win.show()?;

            // ---- Tray ------------------------------------------------
            tray::build(app)?;

            // ---- Global hotkeys --------------------------------------
            // The first crash.log ever returned (1.1.1, a Win11 Lenovo):
            // "HotKey already registered" — a not-yet-exited predecessor,
            // or any other app owning Ctrl+Alt+D — failed the setup hook,
            // and a failed setup killed the whole charm. Hotkeys are a
            // garnish, never the meal: take what is free now, quietly
            // retry for a minute (an updating predecessor lets go within
            // seconds), and hang the charm regardless.
            if !register_hotkeys(&handle) {
                let h = handle.clone();
                std::thread::spawn(move || {
                    for _ in 0..12 {
                        std::thread::sleep(std::time::Duration::from_secs(5));
                        let h2 = h.clone();
                        // The actual grab is thread-affine on Windows, so
                        // every attempt goes through the main thread.
                        let _ = h.run_on_main_thread(move || {
                            let _ = register_hotkeys(&h2);
                        });
                    }
                });
            }

            // ---- Deep links ------------------------------------------
            {
                use tauri_plugin_deep_link::DeepLinkExt;
                // Registering at runtime is what makes `luckydangle://` work
                // from a dev build; the installer registers it properly.
                #[cfg(debug_assertions)]
                let _ = app.deep_link().register_all();

                let h = handle.clone();
                app.deep_link().on_open_url(move |event| {
                    let urls: Vec<String> =
                        event.urls().iter().map(|u| u.to_string()).collect();
                    handle_deep_link(&h, &urls);
                });
            }

            // ---- Cursor poll -----------------------------------------
            // The window ignores the cursor, so the webview hears no mouse
            // moves; Rust watches instead and reports.
            //
            // This poll NEVER stops, and that is deliberate. It used to pause
            // while the window was interactive, on the reasoning that real
            // pointer events had taken over — but if the window failed to
            // actually start catching the cursor (a blocked IPC call, a
            // security product intercepting, a failed set_ignore_cursor_events),
            // then no pointer events arrived either, and nothing was left
            // running that could undo the state. The charm hung there
            // ungrabbable forever. Now the poll is also the watchdog: whatever
            // else goes wrong, it keeps reporting, and the renderer can always
            // climb back out.
            let poll_win = win.clone();
            let poll_app = handle.clone();
            let health = poll_health.clone();
            std::thread::spawn(move || {
                let period = Duration::from_millis(1000 / POLL_HZ);
                // Last report sent, so a still cursor costs nothing.
                let mut last: Option<(f64, f64, bool)> = None;
                let mut ticks: u64 = 0;
                let mut monitors = hang::signature(&poll_win);

                loop {
                    std::thread::sleep(period);

                    ticks += 1;

                    // Tauri has no monitor-change event, so once a second the
                    // poll compares what is attached with what was. The page
                    // owns the stored choice; it re-fits the strip (the chosen
                    // monitor left, or came back) and rebuilds the tray.
                    if ticks % POLL_HZ == 0 {
                        let now = hang::signature(&poll_win);
                        if now != monitors {
                            monitors = now;
                            send(&poll_app, Command::new("displays-changed"));
                        }
                    }

                    // Named individually rather than pattern-matched as a
                    // tuple: when one of these fails on a machine you cannot
                    // reach, "something returned Err" is not a clue.
                    let readings = (|| -> Result<_, String> {
                        let cursor = poll_win.cursor_position()
                            .map_err(|e| format!("cursor_position: {e}"))?;
                        let pos = poll_win.outer_position()
                            .map_err(|e| format!("outer_position: {e}"))?;
                        let size = poll_win.inner_size()
                            .map_err(|e| format!("inner_size: {e}"))?;
                        let scale = poll_win.scale_factor()
                            .map_err(|e| format!("scale_factor: {e}"))?;
                        Ok((cursor, pos, size, scale))
                    })();

                    let (cursor, pos, size, _scale) = match readings {
                        Ok(v) => v,
                        Err(e) => {
                            if let Ok(mut st) = health.lock() {
                                st.ticks = ticks;
                                st.last_error = e;
                            }
                            continue;
                        }
                    };

                    // Window-relative PHYSICAL pixels, deliberately.
                    //
                    // The two halves of the app do not agree on what a logical
                    // pixel is. On the first Windows machine this ever ran on —
                    // a 150%-scaled display — Tauri reported scale_factor 1.25
                    // while the webview reported devicePixelRatio 1.5, so the
                    // same strip was "1536 x 420" to Rust and "1280 x 350" to
                    // the page. Cursor positions converted here arrived 1.2x
                    // too large and the charm could never be touched.
                    //
                    // Physical pixels are the one unit both sides measure the
                    // same way. The page divides by its own devicePixelRatio,
                    // which is the number that actually governs where the charm
                    // is drawn.
                    let x = cursor.x - pos.x as f64;
                    let y = cursor.y - pos.y as f64;
                    let w = size.width as f64;
                    let h = size.height as f64;
                    let inside = x >= 0.0 && y >= 0.0 && x < w && y < h;

                    // Only talk to the webview when it can act on the news:
                    // while the cursor is over the strip the charm hangs in,
                    // and on the one tick it leaves. The cursor spends almost
                    // all its life elsewhere on the screen, and a 60 Hz stream
                    // of "still not here" was pure IPC load — enough to make
                    // the whole app feel sluggish on a modest laptop.
                    let was_inside = last.is_some_and(|l| l.2);
                    let moved = last
                        .map(|l| (l.0 - x).abs() >= 1.0 || (l.1 - y).abs() >= 1.0)
                        .unwrap_or(true);

                    // A slow heartbeat even when the cursor is nowhere near, so
                    // the renderer can tell "nothing is happening" apart from
                    // "nothing is reaching me" — the difference between a quiet
                    // app and a broken one.
                    let heartbeat = ticks % (POLL_HZ * 2) == 0;

                    if (inside && moved) || inside != was_inside || heartbeat {
                        // Emit through the app handle, the same road the tray's
                        // commands travel and are known to arrive on.
                        let err = poll_app.emit("cursor", CursorReport { x, y, inside }).err();
                        if let Ok(mut st) = health.lock() {
                            st.emits += 1;
                            if let Some(e) = err {
                                st.last_error = format!("emit: {e}");
                            }
                        }
                        last = Some((x, y, inside));
                    }

                    if let Ok(mut st) = health.lock() {
                        st.ticks = ticks;
                        st.cursor = [x, y];
                        st.window_at = [pos.x as f64, pos.y as f64];
                        st.window_size = [w, h];
                        st.inside = inside;
                    }
                }
            });

            Ok(())
        })
        .on_window_event(|window, event| {
            if let WindowEvent::CloseRequested { api, .. } = event {
                // Closing the overlay would leave a trayless ghost; the tray's
                // Quit is the only way out. The settings window closes freely.
                if window.label() == "charm" {
                    api.prevent_close();
                    let _ = window.hide();
                }
            }
        })
        .run(tauri::generate_context!())
        .expect("error while running Lucky Dangle");
}

/// Span the full width of the chosen monitor (the primary one unless the
/// user picked another), hugging the top edge — the charm hangs from the top
/// of the screen, like the Mac.
fn position_overlay(win: &tauri::WebviewWindow, chosen: &str) -> tauri::Result<()> {
    if let Some(monitor) = hang::resolve(win, chosen) {
        let scale = monitor.scale_factor();
        let size = monitor.size().to_logical::<f64>(scale);
        let pos = monitor.position().to_logical::<f64>(scale);
        win.set_position(tauri::LogicalPosition::new(pos.x, pos.y))?;
        win.set_size(tauri::LogicalSize::new(size.width, OVERLAY_HEIGHT))?;
    }
    Ok(())
}

/// A snapshot of what the Rust half believes, for the diagnostics readout.
/// When the app misbehaves on a machine you cannot reach, this plus a photo
/// of the screen is the entire debugging session.
#[derive(Serialize)]
pub struct Diagnostics {
    version: String,
    window: [f64; 2],
    position: [f64; 2],
    scale: f64,
    cursor: [f64; 2],
    ignoring_cursor: bool,
    poll: PollStatus,
}

#[tauri::command]
fn diagnostics(
    app: AppHandle,
    state: tauri::State<'_, Interactive>,
    poll: tauri::State<'_, Poll>,
) -> Result<Diagnostics, String> {
    let win = app.get_webview_window("charm").ok_or("no window")?;
    let scale = win.scale_factor().map_err(|e| e.to_string())?;
    let size = win.inner_size().map_err(|e| e.to_string())?;
    let pos = win.outer_position().map_err(|e| e.to_string())?;
    let cur = win.cursor_position().unwrap_or(tauri::PhysicalPosition::new(-1.0, -1.0));
    Ok(Diagnostics {
        version: app.package_info().version.to_string(),
        window: [size.width as f64 / scale, size.height as f64 / scale],
        position: [pos.x as f64, pos.y as f64],
        scale,
        cursor: [(cur.x - pos.x as f64) / scale, (cur.y - pos.y as f64) / scale],
        ignoring_cursor: !state.0.load(Ordering::Relaxed),
        poll: poll.0.lock().map(|s| s.clone()).unwrap_or_default(),
    })
}

/// Fit the overlay to the top of the chosen monitor (`display` is the page's
/// stored `hangDisplay`; the primary monitor when it is empty or away), using
/// the ratio the PAGE reports rather than the one the window system does.
///
/// A move between monitors with different scaling changes the page's
/// devicePixelRatio only AFTER the window has landed, so the page calls this
/// again when it sees the ratio change and the height comes out right on the
/// second pass.
///
/// Same disagreement as the cursor poll: sizing by Tauri's scale factor on a
/// 150%-scaled display produced a strip 350 CSS pixels tall instead of the 420
/// the charm needs to swing in. The page's devicePixelRatio is the number that
/// decides how tall the strip really is, so the page hands it over and the
/// window is set in physical pixels from there.
///
/// `async` on purpose, with the window work handed to the main thread. As a
/// plain synchronous command this deadlocked: it ran on the main thread and
/// then asked the main thread to resize a window, and the call never came
/// back. The page was awaiting it at the time, so the render loop never
/// started and the charm never appeared at all.
#[tauri::command]
async fn sync_overlay(app: AppHandle, dpr: f64, display: Option<String>) -> Result<(), String> {
    let display = display.unwrap_or_default();
    let dpr = if dpr.is_finite() && dpr > 0.1 { dpr } else { 1.0 };
    let handle = app.clone();
    app.run_on_main_thread(move || {
        let Some(win) = handle.get_webview_window("charm") else { return };
        let Some(monitor) = hang::resolve(&win, &display) else { return };
        let size = *monitor.size();
        let pos = *monitor.position();
        let _ = win.set_position(tauri::PhysicalPosition::new(pos.x, pos.y));
        let _ = win.set_size(tauri::PhysicalSize::new(
            size.width,
            (OVERLAY_HEIGHT * dpr).round() as u32,
        ));
    })
    .map_err(|e| e.to_string())
}

/// Open a link in the user's own browser or mail client. Only ever called
/// with URLs this app wrote — never with anything a charm pack supplied.
#[tauri::command]
fn open_url(app: AppHandle, url: String) -> Result<(), String> {
    use tauri_plugin_opener::OpenerExt;
    app.opener().open_url(url, None::<&str>).map_err(|e| e.to_string())
}

/// Look for a newer charm, and fetch it if there is one. Returns the new
/// version string, or None when this is already the newest.
///
/// The Mac has Sparkle; this is its twin — a signed manifest at a known URL,
/// checked on demand and once quietly at launch, so testers update themselves
/// instead of being handed files one at a time.
#[tauri::command]
async fn check_for_updates(app: AppHandle) -> Result<Option<String>, String> {
    use tauri_plugin_updater::UpdaterExt;
    // The plugin's own agent ("tauri-plugin-updater/x") says nothing about
    // which app version is asking; the site's reach counters parse this one
    // (site/server/reach.mjs), same shape as Sparkle's on the Mac.
    let agent = format!("LuckyDangle/{} (Windows)", app.package_info().version);
    let updater = app
        .updater_builder()
        .header("User-Agent", agent)
        .map_err(|e| e.to_string())?
        .build()
        .map_err(|e| e.to_string())?;
    match updater.check().await {
        Ok(Some(update)) => {
            let version = update.version.clone();
            update
                .download_and_install(|_, _| {}, || {})
                .await
                .map_err(|e| e.to_string())?;
            Ok(Some(version))
        }
        Ok(None) => Ok(None),
        Err(e) => Err(e.to_string()),
    }
}

/// Hang at login. The Mac app uses SMAppService; on Windows this is the
/// registry Run key, which the autostart plugin owns.
#[tauri::command]
fn set_autostart(app: AppHandle, enabled: bool) -> Result<(), String> {
    use tauri_plugin_autostart::ManagerExt;
    let mgr = app.autolaunch();
    if enabled {
        mgr.enable().map_err(|e| e.to_string())
    } else {
        mgr.disable().map_err(|e| e.to_string())
    }
}
