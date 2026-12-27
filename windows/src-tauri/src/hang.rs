//! Which monitor the charm hangs from — the Windows twin of the Mac's
//! `HangDisplay.swift`, behind the same settings key, `hangDisplay`.
//!
//! Empty means "Main display", which is what every install did before the
//! choice existed, so nobody's charm moves on update. A chosen monitor that
//! is unplugged resolves to the primary one and resolves back by itself when
//! it returns: there is no extra state, the resolver just runs again.
//!
//! The Mac identifies a display by a UUID the system keeps stable. Windows
//! offers nothing like it through tao — `Monitor::name()` is the GDI device
//! string (`\\.\DISPLAY2`), and those can renumber across reconnects — so the
//! stored identity is name + size + position, re-matched best-effort.

use serde::Serialize;
use tauri::{Monitor, Runtime, WebviewWindow};

/// One row of the "Hang from" list. `id` is "" for the main display.
#[derive(Debug, Clone, Serialize, PartialEq)]
pub struct DisplayOption {
    pub id: String,
    pub name: String,
}

/// What the settings window and the tray need: the rows, which one the
/// stored choice resolves to right now, and the primary monitor's own label
/// (the two-monitor menu item names the main display by what it is).
#[derive(Debug, Clone, Serialize)]
pub struct DisplayList {
    pub options: Vec<DisplayOption>,
    pub selected: String,
    #[serde(rename = "mainName")]
    pub main_name: String,
}

fn name_of(m: &Monitor) -> String {
    m.name().cloned().unwrap_or_default()
}

/// `\\.\DISPLAY2|2560x1440|1920,0`
fn identity(m: &Monitor) -> String {
    let (s, p) = (m.size(), m.position());
    format!("{}|{}x{}|{},{}", name_of(m), s.width, s.height, p.x, p.y)
}

/// "Display 2 · 2560×1440" — the number Windows' own Settings page shows,
/// which is the digit in the device string; the list position otherwise.
fn label(m: &Monitor, index: usize) -> String {
    let name = name_of(m);
    let number = name
        .strip_prefix(r"\\.\DISPLAY")
        .and_then(|n| n.parse::<usize>().ok())
        .unwrap_or(index + 1);
    format!("Display {number} · {}×{}", m.size().width, m.size().height)
}

fn same(a: &Monitor, b: &Monitor) -> bool {
    a.position() == b.position() && a.size() == b.size() && name_of(a) == name_of(b)
}

/// The stored identity split back into (name, size, position).
fn parts(id: &str) -> Option<(&str, &str, &str)> {
    let mut it = id.rsplitn(3, '|');
    let (pos, size, name) = (it.next()?, it.next()?, it.next()?);
    Some((name, size, pos))
}

/// Best-effort match of a stored identity against what is attached now:
/// the exact monitor; else the same device at the same size (it was moved
/// in the arrangement); else the same size in the same place (the device
/// strings renumbered). Anything looser would guess.
fn find<'a>(stored: &str, monitors: &'a [Monitor]) -> Option<&'a Monitor> {
    if stored.is_empty() {
        return None;
    }
    if let Some(m) = monitors.iter().find(|m| identity(m) == stored) {
        return Some(m);
    }
    let (name, size, pos) = parts(stored)?;
    let by = |f: &dyn Fn(&str, &str, &str) -> bool| {
        monitors.iter().find(|m| {
            let id = identity(m);
            parts(&id).is_some_and(|(n, s, p)| f(n, s, p))
        })
    };
    by(&|n, s, _| n == name && s == size).or_else(|| by(&|_, s, p| s == size && p == pos))
}

/// The monitor to span right now: the chosen one if it is attached,
/// otherwise the primary.
pub fn resolve<R: Runtime>(win: &WebviewWindow<R>, stored: &str) -> Option<Monitor> {
    let monitors = win.available_monitors().unwrap_or_default();
    find(stored, &monitors)
        .cloned()
        .or_else(|| win.primary_monitor().ok().flatten())
}

/// "Main display" plus every other attached monitor.
pub fn list<R: Runtime>(win: &WebviewWindow<R>, stored: &str) -> DisplayList {
    let monitors = win.available_monitors().unwrap_or_default();
    let primary = win.primary_monitor().ok().flatten();
    let is_primary = |m: &Monitor| primary.as_ref().is_some_and(|p| same(p, m));

    let mut options = vec![DisplayOption { id: String::new(), name: "Main display".into() }];
    let mut main_name = String::from("Main display");
    for (i, m) in monitors.iter().enumerate() {
        if is_primary(m) {
            main_name = label(m, i);
        } else {
            options.push(DisplayOption { id: identity(m), name: label(m, i) });
        }
    }

    let selected = find(stored, &monitors)
        .filter(|m| !is_primary(m))
        .map(identity)
        .unwrap_or_default();
    DisplayList { options, selected, main_name }
}

/// Everything attached, as one comparable string — the poll loop's cheap
/// hotplug check, since Tauri has no monitor-change event.
pub fn signature<R: Runtime>(win: &WebviewWindow<R>) -> String {
    let monitors = win.available_monitors().unwrap_or_default();
    monitors.iter().map(identity).collect::<Vec<_>>().join(";")
}

#[tauri::command]
pub fn list_displays(app: tauri::AppHandle, stored: String) -> Result<DisplayList, String> {
    use tauri::Manager;
    let win = app.get_webview_window("charm").ok_or("no window")?;
    Ok(list(&win, &stored))
}
