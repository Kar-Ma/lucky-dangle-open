//! Settings, stored as JSON beside the app's data.
//!
//! The key names are the Mac app's UserDefaults keys, verbatim, so both
//! products describe their state in the same words and a future sync has
//! nothing to translate.

use serde::{Deserialize, Serialize};
use tauri::{AppHandle, Manager};

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(default)]
pub struct Settings {
    pub charm: String,
    #[serde(rename = "anchorFraction")]
    pub anchor_fraction: f64,
    #[serde(rename = "charmZoom")]
    pub charm_zoom: f64,
    #[serde(rename = "cordScale")]
    pub cord_scale: f64,
    pub dangled: bool,
    #[serde(rename = "customEmojiGlyph")]
    pub custom_emoji_glyph: String,
    #[serde(rename = "snowGlobeScene")]
    pub snow_globe_scene: String,
    #[serde(rename = "darumaEyes")]
    pub daruma_eyes: u8,
    #[serde(rename = "drishtiColor")]
    pub drishti_color: u8,
    /// Kept so the file round-trips, but Windows has no supported API for
    /// "behind your windows, above the wallpaper" — only the undocumented
    /// WorkerW hack, which breaks across Windows updates. v1 ships without it.
    #[serde(rename = "sentToBack")]
    pub sent_to_back: bool,
    #[serde(rename = "launchAtLogin")]
    pub launch_at_login: bool,
    /// Which monitor the charm hangs from; "" is the main display. See
    /// `hang.rs` for what the string holds on Windows.
    #[serde(rename = "hangDisplay")]
    pub hang_display: String,
}

impl Default for Settings {
    fn default() -> Self {
        Self {
            charm: "nazar".into(),
            // Right-hang, the app's default since Aug 14.
            anchor_fraction: 0.82,
            charm_zoom: 1.0,
            cord_scale: 1.0,
            dangled: true,
            snow_globe_scene: "Cabin".into(),
            custom_emoji_glyph: "🍀".into(),
            daruma_eyes: 0,
            drishti_color: 0,
            sent_to_back: false,
            launch_at_login: false,
            hang_display: String::new(),
        }
    }
}

fn path(app: &AppHandle) -> Option<std::path::PathBuf> {
    let dir = app.path().app_config_dir().ok()?;
    std::fs::create_dir_all(&dir).ok()?;
    Some(dir.join("settings.json"))
}

#[tauri::command]
pub fn load_settings(app: AppHandle) -> Settings {
    path(&app)
        .and_then(|p| std::fs::read_to_string(p).ok())
        .and_then(|s| serde_json::from_str(&s).ok())
        .unwrap_or_default()
}

#[tauri::command]
pub fn save_settings(app: AppHandle, settings: Settings) {
    if let Some(p) = path(&app) {
        if let Ok(json) = serde_json::to_string_pretty(&settings) {
            // A charm's placement is not worth crashing over.
            let _ = std::fs::write(p, json);
        }
    }
}
