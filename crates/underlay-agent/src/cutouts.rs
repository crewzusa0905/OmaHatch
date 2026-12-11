//! Display cutout (`display-cutouts.json`) writer for desktop shells such as
//! Omarchy's Quickshell bar.
//!
//! Omarchy reads `/usr/share/omarchy-platform/display-cutouts.json` (symlinked
//! to `/run/underlay/display-cutouts.json` by `underlay-guest`) and watches it
//! for in-place changes:
//!
//! ```json
//! { "panels": [
//!   {"connector": "Virtual-1", "width": 3024, "height": 1964, "top": 64}
//! ] }
//! ```

use std::collections::BTreeMap;
use underlay_proto::Notch;

#[cfg(target_os = "linux")]
const CUTOUTS_DIR: &str = "/run/underlay";
#[cfg(target_os = "linux")]
const CUTOUTS_PATH: &str = "/run/underlay/display-cutouts.json";

/// Parses DRM `modes` lines (e.g. `3024x1964`) into unique `(width, height)` pairs.
pub fn parse_modes(text: &str) -> Vec<(u32, u32)> {
    let mut out = Vec::new();
    for line in text.lines() {
        let line = line.trim();
        let Some((w_str, rest)) = line.split_once('x') else {
            continue;
        };
        let h_end = rest.find(|c: char| !c.is_ascii_digit()).unwrap_or(rest.len());
        let (Ok(w), Ok(h)) = (w_str.parse::<u32>(), rest[..h_end].parse::<u32>()) else {
            continue;
        };
        if w > 0 && h > 0 && !out.contains(&(w, h)) {
            out.push((w, h));
        }
    }
    out
}

/// Formats `display-cutouts.json` for active notches and each scanout's DRM modes.
pub fn format_cutouts_json<F>(notches: &BTreeMap<u32, Notch>, mut modes_for: F) -> String
where
    F: FnMut(u32) -> Vec<(u32, u32)>,
{
    let mut entries = Vec::new();
    for (&scanout, notch) in notches {
        if notch.width == 0 || notch.height == 0 {
            continue;
        }
        let Some(num) = scanout.checked_add(1) else {
            continue;
        };
        let connector = format!("Virtual-{num}");
        for (width, height) in modes_for(scanout) {
            if width > 0 && height > notch.height {
                entries.push(format!(
                    "  {{\"connector\": \"{connector}\", \"width\": {width}, \"height\": {height}, \"top\": {}}}",
                    notch.height
                ));
            }
        }
    }
    if entries.is_empty() {
        "{ \"panels\": [] }\n".to_string()
    } else {
        format!("{{ \"panels\": [\n{}\n] }}\n", entries.join(",\n"))
    }
}

#[cfg(target_os = "linux")]
fn drm_modes_for_scanout(scanout: u32) -> Vec<(u32, u32)> {
    let Some(num) = scanout.checked_add(1) else {
        return Vec::new();
    };
    let suffix = format!("-Virtual-{num}");
    let Ok(entries) = std::fs::read_dir("/sys/class/drm") else {
        return Vec::new();
    };
    let mut all = Vec::new();
    for entry in entries.flatten() {
        let name = entry.file_name();
        if !name.to_string_lossy().ends_with(&suffix) {
            continue;
        }
        if let Ok(text) = std::fs::read_to_string(entry.path().join("modes")) {
            for mode in parse_modes(&text) {
                if !all.contains(&mode) {
                    all.push(mode);
                }
            }
        }
    }
    all
}

/// Writes `/run/underlay/display-cutouts.json` in place so file watchers keep
/// their inode watch across fullscreen/windowed transitions.
#[cfg(target_os = "linux")]
pub fn write_system_cutouts(notches: &BTreeMap<u32, Notch>) {
    use std::io::Write;
    use std::os::unix::fs::OpenOptionsExt;

    let json = format_cutouts_json(notches, drm_modes_for_scanout);
    let written = std::fs::create_dir_all(CUTOUTS_DIR).and_then(|()| {
        let mut f = std::fs::OpenOptions::new()
            .write(true)
            .create(true)
            .truncate(true)
            .mode(0o644)
            .open(CUTOUTS_PATH)?;
        f.write_all(json.as_bytes())?;
        f.flush()
    });
    if let Err(e) = written {
        eprintln!("writing {CUTOUTS_PATH}: {e}");
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_drm_modes_cleanly() {
        assert_eq!(
            parse_modes("3024x1964\n3024x1964\n2560x1600p60\ninvalid\n0x100\n"),
            vec![(3024, 1964), (2560, 1600)]
        );
    }

    #[test]
    fn formats_cutouts_for_notched_and_plain_displays() {
        let mut notches = BTreeMap::new();
        assert_eq!(
            format_cutouts_json(&notches, |_| vec![(3024, 1964)]),
            "{ \"panels\": [] }\n"
        );

        // Zero-height notch (e.g. windowed mode or external monitor) emits empty panels.
        notches.insert(
            0,
            Notch {
                scanout: 0,
                x: 0,
                y: 0,
                width: 0,
                height: 0,
            },
        );
        assert_eq!(
            format_cutouts_json(&notches, |_| vec![(3024, 1964)]),
            "{ \"panels\": [] }\n"
        );

        // Built-in MacBook panel on scanout 0 (Virtual-1) + external monitor without notch on scanout 1.
        notches.insert(
            0,
            Notch {
                scanout: 0,
                x: 1327,
                y: 0,
                width: 370,
                height: 64,
            },
        );
        notches.insert(
            1,
            Notch {
                scanout: 1,
                x: 0,
                y: 0,
                width: 0,
                height: 0,
            },
        );
        let json = format_cutouts_json(&notches, |s| match s {
            0 => vec![(3024, 1964)],
            _ => vec![(3840, 2160)],
        });
        assert_eq!(
            json,
            "{ \"panels\": [\n  {\"connector\": \"Virtual-1\", \"width\": 3024, \"height\": 1964, \"top\": 64}\n] }\n"
        );
    }
}
