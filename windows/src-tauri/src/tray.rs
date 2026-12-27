//! The tray icon and its menu — the Windows twin of the Mac app's menu-bar
//! item, in the same order and with the same words.
//!
//! The charm list is NOT written here. Rust does not know what charms exist;
//! the renderer owns `charms.mjs` and hands the list over via `refresh_tray`,
//! so the catalog stays in exactly one place and user packs appear in the menu
//! by the same route as first-party charms.

use serde::Deserialize;
use tauri::{
    image::Image,
    menu::{CheckMenuItem, IconMenuItem, IsMenuItem, Menu, MenuItem, PredefinedMenuItem, Submenu},
    tray::TrayIconBuilder,
    App, AppHandle, Manager, Runtime,
};

use crate::{send, Command};

/// The live menu, kept so a right-click on the charm itself can raise it.
/// Windows users reach for the right mouse button on the thing they can see,
/// not for an icon by the clock — the first person to try this build did
/// exactly that and got nothing.
pub struct TrayMenu(pub std::sync::Mutex<Option<Menu<tauri::Wry>>>);

/// What the menu needs to know about the moment it is being built. The Mac's
/// menu retitles itself — "Dangle" flips to "Undangle", and the ritual slot
/// carries the hanging charm's own words — so the renderer, which owns both
/// facts, hands them over with the charm list.
#[derive(Debug, Clone, Deserialize, Default)]
#[serde(default)]
pub struct MenuState {
    pub dangled: bool,
    /// The charm's own ritual wording: "Give it a flick", "Make a wish",
    /// "Hang a fresh garland" — never a generic label.
    pub ritual: String,
    /// The stored `hangDisplay`, so the "Hang from" slot knows where the
    /// charm is and can name where it is not.
    #[serde(rename = "hangDisplay")]
    pub hang_display: String,
}

/// One entry in the "Choose a charm" submenu, as the renderer describes it.
/// The icon is a small PNG the renderer rasterised from the charm's own art —
/// the Mac draws each charm at 16pt beside its name, and this is that.
#[derive(Debug, Clone, Deserialize)]
pub struct CharmEntry {
    pub slug: String,
    pub name: String,
    #[serde(default)]
    pub icon: Option<Vec<u8>>,
}

/// Menu ids that select a charm carry the slug, so the handler needs no state.
const CHARM_PREFIX: &str = "charm:";
/// Likewise for the "Hang from" slot: the id carries the monitor identity
/// ("" for the main display).
const HANG_PREFIX: &str = "hang:";

pub fn build(app: &App) -> tauri::Result<()> {
    let menu = menu_with_charms(app.handle(), &[], &MenuState::default(), true)?;
    remember(app.handle(), menu.clone());

    TrayIconBuilder::with_id("tray")
        .icon(app.default_window_icon().unwrap().clone())
        .tooltip("Lucky Dangle")
        .menu(&menu)
        // Left click toggles the charm — the quickest possible hide, and what
        // people reach for first. The menu stays on right click.
        .show_menu_on_left_click(false)
        .on_tray_icon_event(|tray, event| {
            use tauri::tray::{MouseButton, MouseButtonState, TrayIconEvent};
            if let TrayIconEvent::Click {
                button: MouseButton::Left,
                button_state: MouseButtonState::Up,
                ..
            } = event
            {
                send(tray.app_handle(), Command::new("toggle-dangle"));
            }
        })
        .on_menu_event(|app, event| {
            let id = event.id().as_ref();

            if let Some(slug) = id.strip_prefix(CHARM_PREFIX) {
                send(app, Command::with_slug("charm", slug.to_string()));
                return;
            }

            if let Some(display) = id.strip_prefix(HANG_PREFIX) {
                send(app, Command::with_slug("hang-display", display.to_string()));
                return;
            }

            match id {
                "toggle" => send(app, Command::new("toggle-dangle")),
                "ritual" => send(app, Command::new("ritual")),
                "settings" => {
                    let _ = crate::open_settings_window(app, "general");
                }
                "gallery" => {
                    let _ = crate::open_settings_window(app, "gallery");
                }
                "update" => send(app, Command::new("check-for-updates")),
                "diagnostics" => send(app, Command::new("diagnostics")),
                "quit" => app.exit(0),
                _ => {}
            }
        })
        .build(app)?;

    Ok(())
}

/// Rebuild the menu around a charm list. Called by the renderer at boot and
/// whenever packs are reloaded.
#[tauri::command]
pub fn refresh_tray(
    app: AppHandle,
    charms: Vec<CharmEntry>,
    state: MenuState,
) -> Result<(), String> {
    let menu = menu_with_charms(&app, &charms, &state, false).map_err(|e| e.to_string())?;
    remember(&app, menu.clone());
    let tray = app.tray_by_id("tray").ok_or("no tray")?;
    tray.set_menu(Some(menu)).map_err(|e| e.to_string())
}

fn remember(app: &AppHandle, menu: Menu<tauri::Wry>) {
    if let Some(state) = app.try_state::<TrayMenu>() {
        if let Ok(mut slot) = state.0.lock() {
            *slot = Some(menu);
        }
    }
}

/// Raise the tray menu at the cursor — the charm's own context menu.
#[tauri::command]
pub fn popup_menu(app: AppHandle) -> Result<(), String> {
    use tauri::menu::ContextMenu;
    let state = app.try_state::<TrayMenu>().ok_or("no menu state")?;
    let menu = state.0.lock().map_err(|_| "menu lock")?.clone();
    let menu = menu.ok_or("menu not built yet")?;
    let win = app.get_webview_window("charm").ok_or("no window")?;
    menu.popup(win.as_ref().window()).map_err(|e| e.to_string())
}

fn menu_with_charms<R: Runtime, M: Manager<R>>(
    app: &M,
    charms: &[CharmEntry],
    state: &MenuState,
    empty: bool,
) -> tauri::Result<Menu<R>> {
    // "Undangle" is the decided wording (PROJECT.md), and the whole menu keeps
    // one voice: every item is a verb phrase. The first Windows build said
    // "Hang / unhang", which is neither the word nor the shape.
    let dangle = MenuItem::with_id(
        app,
        "toggle",
        format!("{}\tCtrl+Alt+D", if state.dangled { "Undangle" } else { "Dangle" }),
        true,
        None::<&str>,
    )?;
    // One ritual slot for every charm, wearing that charm's own words.
    let ritual_label = if state.ritual.is_empty() { "Give it a flick" } else { &state.ritual };
    let ritual = MenuItem::with_id(
        app,
        "ritual",
        format!("{ritual_label}\tCtrl+Alt+S"),
        true,
        None::<&str>,
    )?;

    // The submenu is disabled until the renderer reports in — a menu that
    // says "Choose a charm" and then offers nothing is worse than a greyed one.
    let choose = Submenu::with_id(app, "choose", "Choose a charm", !empty)?;
    for c in charms {
        let id = format!("{CHARM_PREFIX}{}", c.slug);
        // An icon that will not decode is not worth losing the entry over.
        let icon = c.icon.as_deref().and_then(|bytes| Image::from_bytes(bytes).ok());
        match icon {
            Some(icon) => choose.append(&IconMenuItem::with_id(
                app, id, &c.name, true, Some(icon), None::<&str>,
            )?)?,
            None => choose.append(&MenuItem::with_id(app, id, &c.name, true, None::<&str>)?)?,
        }
    }

    // The "Hang from" slot only exists with a second monitor attached. With
    // exactly two it is one click, naming wherever the charm is not; with
    // more it opens into a list — the Mac's shape exactly.
    let displays = app
        .get_webview_window("charm")
        .map(|win| crate::hang::list(&win, &state.hang_display));
    let mut hang_one: Option<MenuItem<R>> = None;
    let mut hang_many: Option<Submenu<R>> = None;
    if let Some(d) = displays {
        if d.options.len() == 2 {
            if let Some(other) = d.options.iter().find(|o| o.id != d.selected) {
                let name = if other.id.is_empty() { &d.main_name } else { &other.name };
                hang_one = Some(MenuItem::with_id(
                    app,
                    format!("{HANG_PREFIX}{}", other.id),
                    format!("Hang from {name}"),
                    true,
                    None::<&str>,
                )?);
            }
        } else if d.options.len() > 2 {
            let sub = Submenu::with_id(app, "hang", "Hang from", true)?;
            for o in &d.options {
                sub.append(&CheckMenuItem::with_id(
                    app,
                    format!("{HANG_PREFIX}{}", o.id),
                    &o.name,
                    true,
                    o.id == d.selected,
                    None::<&str>,
                )?)?;
            }
            hang_many = Some(sub);
        }
    }

    let gallery = MenuItem::with_id(app, "gallery", "Open the gallery", true, None::<&str>)?;
    let settings = MenuItem::with_id(app, "settings", "Open settings", true, None::<&str>)?;
    // Left in the shipping menu on purpose: when something is wrong on a
    // machine you cannot reach, the fastest debugger is a photo of the screen.
    let diag = MenuItem::with_id(app, "diagnostics", "Show diagnostics", true, None::<&str>)?;
    let update = MenuItem::with_id(app, "update", "Check for updates", true, None::<&str>)?;
    let quit = MenuItem::with_id(app, "quit", "Quit Lucky Dangle", true, None::<&str>)?;
    let sep = || PredefinedMenuItem::separator(app);

    // The Mac's order, minus the depth item Windows has no supported API for.
    let (sep1, sep2, sep3) = (sep()?, sep()?, sep()?);
    let mut items: Vec<&dyn IsMenuItem<R>> = vec![&dangle, &ritual];
    if let Some(item) = &hang_one {
        items.push(item);
    }
    if let Some(sub) = &hang_many {
        items.push(sub);
    }
    items.extend_from_slice(&[
        &sep1, &choose, &gallery, &sep2, &settings, &diag, &sep3, &update, &quit,
    ]);
    Menu::with_items(app, &items)
}
