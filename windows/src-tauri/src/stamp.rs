//! The optional "Make it yours" ownership stamp.
//!
//! A signed token arrives through the buyer's welcome email or download page
//! (`luckydangle://yours?license=…`), is verified offline against the
//! embedded public key, and is stored beside the app settings. Purely
//! ceremonial: the charm hangs identically with or without it, and there is
//! deliberately no way to type a name in.

use base64::{engine::general_purpose, Engine as _};
use ed25519_dalek::{Signature, Verifier, VerifyingKey};
use serde::{Deserialize, Serialize};
use tauri::{AppHandle, Manager};

/// The public verification key (rotated Sept 1 2026) — the same constant the
/// Mac app embeds. The signing half lives only on the server.
const EMBEDDED_LICENSE_PUBLIC_KEY: &str = "rloClwlnJC+4MYCcGBeylfEIN+ZBR+ueOBExmITIfoY=";

#[derive(Default, Serialize, Deserialize)]
#[serde(default)]
struct StampState {
    token: Option<String>,
}

#[derive(Serialize)]
pub struct Owner {
    pub name: String,
    pub kind: String,
}

#[derive(Deserialize)]
struct LicensePayload {
    #[serde(rename = "v")]
    version: u8,
    #[serde(default)]
    kind: String,
    #[serde(rename = "name")]
    licensed_to: String,
}

fn path(app: &AppHandle) -> Result<std::path::PathBuf, String> {
    let dir = app.path().app_config_dir().map_err(|e| e.to_string())?;
    std::fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    Ok(dir.join("stamp.json"))
}

fn verify(token: &str) -> Option<LicensePayload> {
    let parts: Vec<&str> = token.split('.').collect();
    if parts.len() != 3 || parts[0] != "ldl1" || token.len() >= 4096 {
        return None;
    }
    let key_bytes = general_purpose::STANDARD
        .decode(EMBEDDED_LICENSE_PUBLIC_KEY)
        .ok()?;
    let key = VerifyingKey::from_bytes(&key_bytes.try_into().ok()?).ok()?;
    let signature_bytes = general_purpose::URL_SAFE_NO_PAD.decode(parts[2]).ok()?;
    let signature = Signature::from_slice(&signature_bytes).ok()?;
    let signed = format!("ldl1.{}", parts[1]);
    key.verify(signed.as_bytes(), &signature).ok()?;
    let payload_bytes = general_purpose::URL_SAFE_NO_PAD.decode(parts[1]).ok()?;
    let payload: LicensePayload = serde_json::from_slice(&payload_bytes).ok()?;
    if payload.version != 1 || payload.licensed_to.is_empty() {
        return None;
    }
    Some(payload)
}

/// Stores a valid token and returns its owner. Invalid tokens change nothing.
pub fn adopt(app: &AppHandle, token: &str) -> Option<Owner> {
    let payload = verify(token)?;
    let state = StampState { token: Some(token.to_owned()) };
    let json = serde_json::to_string_pretty(&state).ok()?;
    std::fs::write(path(app).ok()?, json).ok()?;
    Some(Owner { name: payload.licensed_to, kind: payload.kind })
}

/// The stored owner, re-verified on every read: a hand-edited file simply
/// reads as unstamped.
pub fn owner(app: &AppHandle) -> Option<Owner> {
    let state: StampState = std::fs::read_to_string(path(app).ok()?)
        .ok()
        .and_then(|s| serde_json::from_str(&s).ok())?;
    let payload = verify(state.token.as_deref()?)?;
    Some(Owner { name: payload.licensed_to, kind: payload.kind })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn invalid_tokens_never_verify() {
        assert!(verify("not-a-token").is_none());
        assert!(verify("ldl1.bad.bad").is_none());
    }
}
