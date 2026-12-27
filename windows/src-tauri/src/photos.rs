//! App-owned photo copies, separate from the overlay's settings writer.
use base64::{engine::general_purpose::STANDARD, Engine};
use serde::{Deserialize, Serialize};
use std::{
    collections::HashMap,
    fs,
    path::{Path, PathBuf},
    sync::Mutex,
    time::{SystemTime, UNIX_EPOCH},
};
use tauri::{AppHandle, Emitter, Manager};
static WRITE: Mutex<()> = Mutex::new(());
#[derive(Clone, Serialize, Deserialize)]
pub struct Crop {
    pub x: f64,
    pub y: f64,
    pub zoom: f64,
}
#[derive(Clone, Copy, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum LocketDesign {
    Oval,
    Rectangle,
    #[default]
    #[serde(other)]
    Heart,
}
#[derive(Clone, Serialize, Deserialize)]
pub struct Record {
    version: u8,
    asset: String,
    pub crop: Crop,
    pub note: String,
    #[serde(default)]
    pub design: LocketDesign,
}
#[derive(Serialize)]
pub struct Photo {
    record: Record,
    png: String,
}
#[derive(Serialize, Deserialize)]
struct PrintCollection {
    version: u8,
    photos: Vec<Record>,
}
#[derive(Deserialize)]
pub struct PrintInput {
    png: String,
    crop: Crop,
    note: String,
}
fn print_records(dir: &Path) -> Vec<Record> {
    let collection = fs::read(dir.join("photo-print.json"))
        .ok()
        .and_then(|bytes| serde_json::from_slice::<PrintCollection>(&bytes).ok());
    if let Some(collection) = collection {
        if collection.version == 2 && collection.photos.len() <= 7 {
            return collection
                .photos
                .into_iter()
                .filter(valid_record)
                .collect();
        }
        return Vec::new();
    }
    record(dir, "photo-print").into_iter().collect()
}
fn valid_record(r: &Record) -> bool {
    r.version == 1 && !r.asset.is_empty() && r.asset.chars().all(|c| c.is_ascii_digit() || c == '-')
}
fn valid_details(crop: &Crop, note: &str) -> bool {
    crop.x.is_finite()
        && crop.y.is_finite()
        && crop.zoom.is_finite()
        && (0.0..=1.0).contains(&crop.x)
        && (0.0..=1.0).contains(&crop.y)
        && (1.0..=6.0).contains(&crop.zoom)
        && note.len() <= 1024
        && !note.contains(['\r', '\n', '\u{2028}', '\u{2029}'])
}
fn save_print_collection(dir: &Path, photos: Vec<PrintInput>) -> Result<(), String> {
    if photos.is_empty() || photos.len() > 7 {
        return Err("Choose between one and seven photos.".into());
    }
    // Validate the entire draft before writing any images.
    let mut prepared = Vec::new();
    for photo in photos {
        if photo.png.len() > 28 * 1024 * 1024 || !valid_details(&photo.crop, &photo.note) {
            return Err("Invalid photo details.".into());
        }
        let bytes = STANDARD
            .decode(photo.png)
            .map_err(|_| "Could not read this photo.".to_string())?;
        valid_png(&bytes)?;
        prepared.push((photo.crop, photo.note, bytes));
    }
    fs::create_dir_all(dir).map_err(|e| e.to_string())?;
    let old = print_records(dir);
    let stamp = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_err(|e| e.to_string())?
        .as_nanos();
    let mut records = Vec::new();
    let mut written = Vec::new();
    let temporary = dir.join("photo-print.tmp");
    let commit = (|| -> Result<(), String> {
        for (index, (crop, note, bytes)) in prepared.into_iter().enumerate() {
            let asset = format!("{stamp}-{index}");
            let path = dir.join(format!("{asset}.png"));
            written.push(path.clone());
            fs::write(path, bytes).map_err(|e| e.to_string())?;
            records.push(Record {
                version: 1,
                asset,
                crop,
                note,
                design: LocketDesign::Heart,
            });
        }
        let bytes = serde_json::to_vec(&PrintCollection {
            version: 2,
            photos: records,
        })
        .map_err(|e| e.to_string())?;
        fs::write(&temporary, bytes).map_err(|e| e.to_string())?;
        fs::rename(&temporary, dir.join("photo-print.json")).map_err(|e| e.to_string())
    })();
    if let Err(error) = commit {
        for path in written {
            let _ = fs::remove_file(path);
        }
        let _ = fs::remove_file(temporary);
        return Err(error);
    }
    for record in old {
        let _ = fs::remove_file(dir.join(format!("{}.png", record.asset)));
    }
    Ok(())
}
#[tauri::command]
pub fn save_prints(app: AppHandle, photos: Vec<PrintInput>) -> Result<(), String> {
    let _lock = WRITE.lock().map_err(|e| e.to_string())?;
    save_print_collection(&directory(&app)?, photos)?;
    let _ = app.emit("photos-changed", "photo-print");
    Ok(())
}
fn key(slug: &str) -> Result<&str, String> {
    match slug {
        "photo-print" | "locket" => Ok(slug),
        _ => Err("Unknown photo charm".into()),
    }
}
fn directory(app: &AppHandle) -> Result<PathBuf, String> {
    app.path()
        .app_data_dir()
        .map(|p| p.join("Photos"))
        .map_err(|e| e.to_string())
}
fn record(dir: &Path, slug: &str) -> Option<Record> {
    let bytes = fs::read(dir.join(format!("{slug}.json"))).ok()?;
    let r: Record = serde_json::from_slice(&bytes).ok()?;
    (r.version == 1
        && !r.asset.is_empty()
        && r.asset.chars().all(|c| c.is_ascii_digit() || c == '-'))
    .then_some(r)
}
fn valid_png(data: &[u8]) -> Result<(), String> {
    if data.len() < 24 || data.len() > 20 * 1024 * 1024 || &data[..8] != b"\x89PNG\r\n\x1a\n" {
        return Err("This photo could not be saved as PNG.".into());
    }
    let w = u32::from_be_bytes(data[16..20].try_into().unwrap());
    let h = u32::from_be_bytes(data[20..24].try_into().unwrap());
    if w == 0 || h == 0 || w > 2048 || h > 2048 {
        return Err("The prepared photo is too large.".into());
    }
    tauri::image::Image::from_bytes(data).map_err(|_| "This photo is damaged.".to_string())?;
    Ok(())
}
fn save(
    dir: &Path,
    slug: &str,
    data: &[u8],
    crop: Crop,
    note: String,
    design: LocketDesign,
) -> Result<(), String> {
    key(slug)?;
    valid_png(data)?;
    if !crop.x.is_finite()
        || !crop.y.is_finite()
        || !crop.zoom.is_finite()
        || !(0.0..=1.0).contains(&crop.x)
        || !(0.0..=1.0).contains(&crop.y)
        || !(1.0..=6.0).contains(&crop.zoom)
        || note.len() > 1024
        || note.contains(['\r', '\n', '\u{2028}', '\u{2029}'])
    {
        return Err("Invalid photo details.".into());
    }
    fs::create_dir_all(dir).map_err(|e| e.to_string())?;
    let old = record(dir, slug);
    let asset = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_err(|e| e.to_string())?
        .as_nanos()
        .to_string();
    let image = dir.join(format!("{asset}.png"));
    fs::write(&image, data).map_err(|e| e.to_string())?;
    let r = Record {
        version: 1,
        asset,
        crop,
        design: if slug == "locket" {
            design
        } else {
            LocketDesign::Heart
        },
        note: if slug == "photo-print" {
            note
        } else {
            String::new()
        },
    };
    let temporary = dir.join(format!("{slug}.tmp"));
    let commit = (|| -> Result<(), String> {
        let bytes = serde_json::to_vec(&r).map_err(|e| e.to_string())?;
        fs::write(&temporary, bytes).map_err(|e| e.to_string())?;
        fs::rename(&temporary, dir.join(format!("{slug}.json"))).map_err(|e| e.to_string())
    })();
    if let Err(e) = commit {
        let _ = fs::remove_file(image);
        let _ = fs::remove_file(temporary);
        return Err(e);
    }
    if let Some(old) = old {
        let _ = fs::remove_file(dir.join(format!("{}.png", old.asset)));
    }
    Ok(())
}
#[tauri::command]
pub fn load_photos(app: AppHandle) -> Result<HashMap<String, Vec<Photo>>, String> {
    let _lock = WRITE.lock().map_err(|e| e.to_string())?;
    let dir = directory(&app)?;
    let mut result = HashMap::new();
    for slug in ["photo-print", "locket"] {
        let records = if slug == "photo-print" {
            print_records(&dir)
        } else {
            record(&dir, slug).into_iter().collect()
        };
        let mut loaded = Vec::new();
        for r in records {
            let path = dir.join(format!("{}.png", r.asset));
            if fs::metadata(&path).map(|m| m.len()).unwrap_or(u64::MAX) > 20 * 1024 * 1024 {
                continue;
            }
            if let Ok(data) = fs::read(path) {
                if valid_png(&data).is_ok() {
                    loaded.push(Photo {
                        record: r,
                        png: STANDARD.encode(data),
                    });
                }
            }
        }
        if !loaded.is_empty() {
            result.insert(slug.into(), loaded);
        }
    }
    Ok(result)
}
#[tauri::command]
pub fn save_photo(
    app: AppHandle,
    slug: String,
    png: String,
    crop: Crop,
    note: String,
    design: Option<LocketDesign>,
) -> Result<(), String> {
    let _lock = WRITE.lock().map_err(|e| e.to_string())?;
    if png.len() > 28 * 1024 * 1024 {
        return Err("This photo is too large.".into());
    }
    let data = STANDARD
        .decode(png)
        .map_err(|_| "Could not read this photo.".to_string())?;
    save(
        &directory(&app)?,
        &slug,
        &data,
        crop,
        note,
        design.unwrap_or_default(),
    )?;
    let _ = app.emit("photos-changed", &slug);
    Ok(())
}
#[tauri::command]
pub fn remove_photo(app: AppHandle, slug: String) -> Result<(), String> {
    let _lock = WRITE.lock().map_err(|e| e.to_string())?;
    key(&slug)?;
    let dir = directory(&app)?;
    let records = if slug == "photo-print" {
        print_records(&dir)
    } else {
        record(&dir, &slug).into_iter().collect()
    };
    if !records.is_empty() {
        fs::remove_file(dir.join(format!("{slug}.json"))).map_err(|e| e.to_string())?;
        for r in records {
            let _ = fs::remove_file(dir.join(format!("{}.png", r.asset)));
        }
    }
    let _ = app.emit("photos-changed", &slug);
    Ok(())
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn print_collection_migrates_and_rolls_back_failed_commit() {
        let dir = std::env::temp_dir().join(format!("ld-collection-{}", std::process::id()));
        let png = include_bytes!("../../../site/public/charms/nazar.png");
        let crop = || Crop {
            x: 0.4,
            y: 0.6,
            zoom: 2.0,
        };
        save(
            &dir,
            "photo-print",
            png,
            crop(),
            "legacy".into(),
            LocketDesign::Heart,
        )
        .unwrap();
        let old = print_records(&dir);
        assert_eq!(old.len(), 1);
        let draft = |i| PrintInput {
            png: STANDARD.encode(png),
            crop: crop(),
            note: format!("photo {i}"),
        };
        save_print_collection(&dir, (0..7).map(draft).collect()).unwrap();
        let saved = print_records(&dir);
        assert_eq!(saved.len(), 7);
        assert_eq!(saved[6].note, "photo 6");
        assert_eq!(saved[0].crop.zoom, 2.0);
        assert!(!dir.join(format!("{}.png", old[0].asset)).exists());
        let before = fs::read(dir.join("photo-print.json")).unwrap();
        assert!(save_print_collection(&dir, (0..8).map(draft).collect()).is_err());
        fs::create_dir(dir.join("photo-print.tmp")).unwrap();
        assert!(save_print_collection(&dir, vec![draft(1)]).is_err());
        assert_eq!(fs::read(dir.join("photo-print.json")).unwrap(), before);
        assert_eq!(fs::read_dir(&dir).unwrap().count(), 9); // seven images, manifest, forced failure directory
        fs::remove_dir(dir.join("photo-print.tmp")).unwrap();
        save_print_collection(&dir, vec![draft(1)]).unwrap();
        assert_eq!(print_records(&dir).len(), 1);
        assert_eq!(fs::read_dir(&dir).unwrap().count(), 2);
        fs::remove_dir_all(dir).unwrap();
    }
    #[test]
    fn legacy_and_unknown_designs_default_to_heart() {
        let legacy = r#"{"version":1,"asset":"1-1","crop":{"x":0.5,"y":0.5,"zoom":2},"note":""}"#;
        let record: Record = serde_json::from_str(legacy).unwrap();
        assert_eq!(record.design, LocketDesign::Heart);
        assert_eq!(
            serde_json::from_str::<LocketDesign>(r#""future""#).unwrap(),
            LocketDesign::Heart
        );
        for design in [
            LocketDesign::Heart,
            LocketDesign::Oval,
            LocketDesign::Rectangle,
        ] {
            let record = Record {
                design,
                ..record.clone()
            };
            let restored: Record =
                serde_json::from_slice(&serde_json::to_vec(&record).unwrap()).unwrap();
            assert_eq!(restored.design, design);
            assert_eq!(restored.crop.zoom, 2.0);
        }
    }
    #[test]
    fn rejects_paths_and_oversized_png_before_decode() {
        assert!(key("../private").is_err());
        let mut png = b"\x89PNG\r\n\x1a\n00000000".to_vec();
        png.extend_from_slice(&30000u32.to_be_bytes());
        png.extend_from_slice(&30000u32.to_be_bytes());
        assert!(valid_png(&png).is_err());
    }
    #[test]
    fn replacement_failure_preserves_independent_photo() {
        let dir = std::env::temp_dir().join(format!("ld-photo-cycle-{}", std::process::id()));
        let png = include_bytes!("../../../site/public/charms/nazar.png");
        let crop = || Crop {
            x: 0.5,
            y: 0.5,
            zoom: 1.0,
        };
        save(
            &dir,
            "photo-print",
            png,
            crop(),
            "before".into(),
            LocketDesign::Heart,
        )
        .unwrap();
        save(
            &dir,
            "locket",
            png,
            crop(),
            String::new(),
            LocketDesign::Heart,
        )
        .unwrap();
        let old = record(&dir, "photo-print").unwrap().asset;
        fs::create_dir(dir.join("photo-print.tmp")).unwrap();
        assert!(save(
            &dir,
            "photo-print",
            png,
            crop(),
            "failed".into(),
            LocketDesign::Heart
        )
        .is_err());
        assert_eq!(record(&dir, "photo-print").unwrap().asset, old);
        assert!(dir.join(format!("{old}.png")).exists());
        fs::remove_dir(dir.join("photo-print.tmp")).unwrap();
        save(
            &dir,
            "photo-print",
            png,
            crop(),
            "after".into(),
            LocketDesign::Heart,
        )
        .unwrap();
        assert_eq!(record(&dir, "photo-print").unwrap().note, "after");
        assert!(!dir.join(format!("{old}.png")).exists());
        assert!(record(&dir, "locket").is_some());
        fs::remove_dir_all(dir).unwrap();
    }
    #[test]
    fn ignores_record_path_traversal() {
        let dir = std::env::temp_dir().join(format!("ld-photo-test-{}", std::process::id()));
        fs::create_dir_all(&dir).unwrap();
        fs::write(
            dir.join("locket.json"),
            br#"{"version":1,"asset":"../outside","crop":{"x":0.5,"y":0.5,"zoom":1},"note":""}"#,
        )
        .unwrap();
        assert!(record(&dir, "locket").is_none());
        fs::remove_dir_all(dir).unwrap();
    }
}
