use std::fs;
use std::io::Read;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

use anyhow::{bail, Context, Result};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use zip::ZipArchive;

use crate::bootstrap;
use crate::car::CarArchive;
use crate::extract::{extract_assets_from_source, read_car_from_source};
use crate::installer;
use crate::lua51::{op_bx, opcode, LuaChunk, Op};
use crate::patches::{apply_patches, PatchConfig, PatchReport, PatchTarget};
use crate::runtime;

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct GameVersionInfo {
    pub version: String,
    pub version_code: Option<u64>,
}

#[derive(Debug, Clone)]
pub struct LocalPackageCandidate {
    pub path: PathBuf,
    pub info: GameVersionInfo,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum RemoteVersionCheck {
    UpToDate { remote: String },
    UpdateAvailable { remote: String },
    Unavailable(String),
}

pub fn parse_version_tuple(v: &str) -> Vec<u64> {
    v.trim()
        .trim_start_matches(['v', 'V'])
        .split('.')
        .filter_map(|part| {
            let digits: String = part.chars().take_while(|c| c.is_ascii_digit()).collect();
            if digits.is_empty() {
                None
            } else {
                digits.parse::<u64>().ok()
            }
        })
        .collect()
}

pub fn is_version_newer(candidate: &str, current: &str) -> bool {
    let mut a = parse_version_tuple(candidate);
    let mut b = parse_version_tuple(current);
    if a.is_empty() || b.is_empty() {
        return false;
    }
    let max_len = a.len().max(b.len());
    a.resize(max_len, 0);
    b.resize(max_len, 0);
    a > b
}

pub fn detect_version_from_car(car: &CarArchive) -> Result<GameVersionInfo> {
    let raw = car
        .get("main.lu")
        .context("main.lu missing from resource.car")?;
    let chunk = LuaChunk::parse(raw).context("failed to parse main.lu")?;
    let code = &chunk.proto.code;
    let consts = &chunk.proto.consts;

    let mut version: Option<String> = None;
    let mut version_code: Option<u64> = None;

    for i in 1..code.len() {
        let cur = code[i];
        if opcode(cur) == Op::SetGlobal as u32 {
            let gname = consts.get(op_bx(cur) as usize).and_then(|c| c.as_str());
            let prev = code[i - 1];
            if opcode(prev) == Op::LoadK as u32 {
                let kc = consts.get(op_bx(prev) as usize);
                match gname {
                    Some("CURRENT_VERSION") => {
                        if let Some(s) = kc.and_then(|c| c.as_str()) {
                            version = Some(s.to_string());
                        }
                    }
                    Some("VERSION_CODE") => {
                        if let Some(n) = kc.and_then(|c| c.as_num()) {
                            if n.is_finite() && n >= 0.0 {
                                version_code = Some(n as u64);
                            }
                        }
                    }
                    _ => {}
                }
            }
        }
    }

    let version = version.context("CURRENT_VERSION not found in main.lu")?;
    Ok(GameVersionInfo {
        version,
        version_code,
    })
}

pub fn detect_version_from_source(source: &Path) -> Result<GameVersionInfo> {
    if let Ok(f) = fs::File::open(source) {
        if let Ok(mut zip) = ZipArchive::new(f) {
            if let Ok(mut mf) = zip.by_name("manifest.json") {
                let mut raw = String::new();
                if mf.read_to_string(&mut raw).is_ok() {
                    if let Ok(val) = serde_json::from_str::<serde_json::Value>(&raw) {
                        if let Some(ver) = val.get("version_name").and_then(|v| v.as_str()) {
                            let vc = val
                                .get("version_code")
                                .and_then(|v| v.as_str().and_then(|s| s.parse::<u64>().ok()).or_else(|| v.as_u64()));
                            return Ok(GameVersionInfo {
                                version: ver.to_string(),
                                version_code: vc,
                            });
                        }
                    }
                }
            }
        }
    }

    let raw_car = read_car_from_source(source)?;
    let car = CarArchive::parse(&raw_car)?;
    detect_version_from_car(&car)
}

pub fn read_installed_version(runtime_dir: &Path) -> Option<GameVersionInfo> {
    let manifest_path = runtime_dir.join("launcher_manifest.json");
    if let Ok(raw) = fs::read_to_string(&manifest_path) {
        if let Ok(val) = serde_json::from_str::<serde_json::Value>(&raw) {
            if let Some(ver) = val.get("game_version").and_then(|v| v.as_str()) {
                let vc = val.get("version_code").and_then(|v| v.as_u64());
                return Some(GameVersionInfo {
                    version: ver.to_string(),
                    version_code: vc,
                });
            }
        }
    }
    let res_dir = {
        let primary = runtime::resource_dir_for(runtime_dir);
        if primary.join("mods").is_dir() {
            primary
        } else {
            let nested = runtime_dir.join("Resources");
            if nested.join("mods").is_dir() {
                nested
            } else {
                primary
            }
        }
    };
    let car_path = res_dir.join("dayr_patched.car");
    if let Ok(raw_car) = fs::read(car_path) {
        if let Ok(car) = CarArchive::parse(&raw_car) {
            if let Ok(info) = detect_version_from_car(&car) {
                return Some(info);
            }
        }
    }
    None
}

pub fn find_newer_local_packages(
    dirs: &[PathBuf],
    installed_version: &str,
) -> Vec<LocalPackageCandidate> {
    let mut found = Vec::new();
    let mut seen_paths = std::collections::HashSet::new();

    for dir in dirs {
        let Ok(rd) = fs::read_dir(dir) else {
            continue;
        };
        for entry in rd.flatten() {
            let p = entry.path();
            if !p.is_file() {
                continue;
            }
            if !seen_paths.insert(p.clone()) {
                continue;
            }
            let lower = p
                .file_name()
                .and_then(|s| s.to_str())
                .unwrap_or("")
                .to_ascii_lowercase();
            let is_pkg = (lower.ends_with(".xapk") || lower.ends_with(".apk"))
                && !lower.contains("offline_mod_signed")
                && !lower.contains("modloader_signed")
                && (lower.contains("day") || lower.contains("shaber"));
            if !is_pkg {
                continue;
            }
            if let Ok(info) = detect_version_from_source(&p) {
                if is_version_newer(&info.version, installed_version) {
                    found.push(LocalPackageCandidate { path: p, info });
                }
            }
        }
    }

    found.sort_by(|a, b| {
        parse_version_tuple(&b.info.version).cmp(&parse_version_tuple(&a.info.version))
    });
    found
}

fn extract_highest_play_version(html: &str) -> Option<String> {
    let bytes = html.as_bytes();
    let mut best: Option<(Vec<u64>, String)> = None;

    for i in 0..bytes.len() {
        if bytes[i] != b'1' || bytes.get(i + 1) != Some(&b'.') {
            continue;
        }
        if i > 0 && (bytes[i - 1].is_ascii_alphanumeric() || bytes[i - 1] == b'.') {
            continue;
        }
        let mut end = i + 2;
        while end < bytes.len() && (bytes[end].is_ascii_digit() || bytes[end] == b'.') {
            end += 1;
        }
        let slice = &html[i..end];
        let trimmed = slice.trim_end_matches('.');
        let tuple = parse_version_tuple(trimmed);
        // Day R Play versions are 1.8xx..1.9xx+ with at least 3 numeric segments (e.g. 1.920.1.2)
        if tuple.len() >= 3 && tuple.len() <= 4 && tuple[0] == 1 && tuple[1] >= 800 && tuple[1] <= 2999 {
            let replace = match &best {
                None => true,
                Some((cur_t, _)) => &tuple > cur_t,
            };
            if replace {
                best = Some((tuple, trimmed.to_string()));
            }
        }
    }

    best.map(|(_, s)| s)
}

pub fn check_google_play_version(installed_version: &str) -> RemoteVersionCheck {
    let url = "https://play.google.com/store/apps/details?id=com.gm_shaber.dayr&hl=en&gl=US";
    let agent = ureq::AgentBuilder::new()
        .timeout(std::time::Duration::from_secs(10))
        .build();
    let resp = match agent
        .get(url)
        .set(
            "User-Agent",
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
        )
        .call()
    {
        Ok(r) => r,
        Err(e) => return RemoteVersionCheck::Unavailable(format!("Play Store unreachable: {e}")),
    };
    let html = match resp.into_string() {
        Ok(s) => s,
        Err(e) => {
            return RemoteVersionCheck::Unavailable(format!("Play Store read failed: {e}"))
        }
    };
    let Some(remote) = extract_highest_play_version(&html) else {
        return RemoteVersionCheck::Unavailable(
            "Could not parse version string from Play Store page".to_string(),
        );
    };
    if is_version_newer(&remote, installed_version) {
        RemoteVersionCheck::UpdateAvailable { remote }
    } else {
        RemoteVersionCheck::UpToDate { remote }
    }
}

/// Pure-Rust RFC 1321 MD5 uppercase hex digest used by macOS Corona Simulator
/// (`GetUniqueName` in `Rtt_MacPlatform.mm`: `<lastPathComponent>-<UPPERCASE_MD5>`).
pub fn md5_hex_uppercase(input: &[u8]) -> String {
    const S: [u32; 64] = [
        7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
        5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
        4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
        6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21,
    ];
    const K: [u32; 64] = [
        0xd76aa478, 0xe8c7b756, 0x242070db, 0xc1bdceee,
        0xf57c0faf, 0x4787c62a, 0xa8304613, 0xfd469501,
        0x698098d8, 0x8b44f7af, 0xffff5bb1, 0x895cd7be,
        0x6b901122, 0xfd987193, 0xa679438e, 0x49b40821,
        0xf61e2562, 0xc040b340, 0x265e5a51, 0xe9b6c7aa,
        0xd62f105d, 0x02441453, 0xd8a1e681, 0xe7d3fbc8,
        0x21e1cde6, 0xc33707d6, 0xf4d50d87, 0x455a14ed,
        0xa9e3e905, 0xfcefa3f8, 0x676f02d9, 0x8d2a4c8a,
        0xfffa3942, 0x8771f681, 0x6d9d6122, 0xfde5380c,
        0xa4beea44, 0x4bdecfa9, 0xf6bb4b60, 0xbebfbc70,
        0x289b7ec6, 0xeaa127fa, 0xd4ef3085, 0x04881d05,
        0xd9d4d039, 0xe6db99e5, 0x1fa27cf8, 0xc4ac5665,
        0xf4292244, 0x432aff97, 0xab9423a7, 0xfc93a039,
        0x655b59c3, 0x8f0ccc92, 0xffeff47d, 0x85845dd1,
        0x6fa87e4f, 0xfe2ce6e0, 0xa3014314, 0x4e0811a1,
        0xf7537e82, 0xbd3af235, 0x2ad7d2bb, 0xeb86d391,
    ];

    let mut msg = input.to_vec();
    let bit_len = (input.len() as u64).wrapping_mul(8);
    msg.push(0x80);
    while msg.len() % 64 != 56 {
        msg.push(0);
    }
    msg.extend_from_slice(&bit_len.to_le_bytes());

    let mut a0: u32 = 0x67452301;
    let mut b0: u32 = 0xefcdab89;
    let mut c0: u32 = 0x98badcfe;
    let mut d0: u32 = 0x10325476;

    for chunk in msg.chunks_exact(64) {
        let mut m = [0u32; 16];
        for (i, w) in chunk.chunks_exact(4).enumerate() {
            m[i] = u32::from_le_bytes([w[0], w[1], w[2], w[3]]);
        }
        let (mut a, mut b, mut c, mut d) = (a0, b0, c0, d0);
        for i in 0..64 {
            let (f, g) = match i {
                0..=15 => ((b & c) | ((!b) & d), i),
                16..=31 => ((d & b) | ((!d) & c), (5 * i + 1) % 16),
                32..=47 => (b ^ c ^ d, (3 * i + 5) % 16),
                _ => (c ^ (b | (!d)), (7 * i) % 16),
            };
            let temp = d;
            d = c;
            c = b;
            b = b.wrapping_add(
                a.wrapping_add(f)
                    .wrapping_add(K[i])
                    .wrapping_add(m[g])
                    .rotate_left(S[i]),
            );
            a = temp;
        }
        a0 = a0.wrapping_add(a);
        b0 = b0.wrapping_add(b);
        c0 = c0.wrapping_add(c);
        d0 = d0.wrapping_add(d);
    }

    let mut digest = [0u8; 16];
    digest[0..4].copy_from_slice(&a0.to_le_bytes());
    digest[4..8].copy_from_slice(&b0.to_le_bytes());
    digest[8..12].copy_from_slice(&c0.to_le_bytes());
    digest[12..16].copy_from_slice(&d0.to_le_bytes());
    digest.iter().map(|b| format!("{b:02X}")).collect()
}

pub fn macos_simulator_sandbox_folder_name(resource_dir: &Path) -> Option<String> {
    let clean_str = resource_dir
        .to_str()?
        .trim_end_matches(['/', '\\']);
    if clean_str.is_empty() {
        return None;
    }
    let prefix = Path::new(clean_str).file_name()?.to_str()?;
    let hash = md5_hex_uppercase(clean_str.as_bytes());
    Some(format!("{prefix}-{hash}"))
}

#[cfg(any(not(target_os = "windows"), test))]
fn dir_has_save_files(dir: &Path) -> bool {
    if !dir.is_dir() {
        return false;
    }
    dir.join("profile.txt").is_file()
        || dir.join("data_1.txt").is_file()
        || fs::read_dir(dir)
            .ok()
            .map(|rd| {
                rd.flatten().any(|e| {
                    e.file_name()
                        .to_str()
                        .map(is_allowed_save_file)
                        .unwrap_or(false)
                })
            })
            .unwrap_or(false)
}

#[cfg(any(not(target_os = "windows"), test))]
fn pick_best_save_documents_dir(candidates: Vec<PathBuf>) -> Option<PathBuf> {
    let mut best_with_saves: Option<(u64, PathBuf)> = None;
    let mut first_existing: Option<PathBuf> = None;

    for doc_dir in candidates {
        if !doc_dir.is_dir() {
            continue;
        }
        if first_existing.is_none() {
            first_existing = Some(doc_dir.clone());
        }
        if dir_has_save_files(&doc_dir) {
            let stamp = fs::metadata(doc_dir.join("data_1.txt"))
                .or_else(|_| fs::metadata(doc_dir.join("profile.txt")))
                .or_else(|_| fs::metadata(&doc_dir))
                .map(|m| modified_unix_secs(&m))
                .unwrap_or(0);
            if best_with_saves.as_ref().map(|(s, _)| stamp >= *s).unwrap_or(true) {
                best_with_saves = Some((stamp, doc_dir));
            }
        }
    }
    best_with_saves.map(|(_, p)| p).or(first_existing)
}

#[cfg(not(target_os = "windows"))]
fn default_runtime_resource_candidates() -> Vec<PathBuf> {
    let mut out = Vec::new();
    if let Ok(cwd) = std::env::current_dir() {
        out.push(cwd.join("pc-runtime").join("Resources"));
    }
    if let Ok(exe) = std::env::current_exe() {
        if let Some(p) = exe.parent() {
            out.push(p.join("pc-runtime").join("Resources"));
        }
    }
    out
}

pub fn find_pc_save_dir() -> Option<PathBuf> {
    #[cfg(target_os = "windows")]
    {
        if let Ok(appdata) = std::env::var("APPDATA") {
            let p = PathBuf::from(appdata).join("DayR").join("Documents");
            if p.is_dir() {
                return Some(p);
            }
        }
    }
    #[cfg(target_os = "macos")]
    {
        if let Ok(home) = std::env::var("HOME") {
            let app_sup = PathBuf::from(home).join("Library/Application Support");
            let sim_root = app_sup.join("Corona Simulator");
            let mut candidates = Vec::new();

            for res_cand in default_runtime_resource_candidates() {
                let canon = fs::canonicalize(&res_cand).unwrap_or(res_cand);
                if let Some(folder) = macos_simulator_sandbox_folder_name(&canon) {
                    candidates.push(sim_root.join(folder).join("Documents"));
                }
            }
            candidates.push(app_sup.join("DayR").join("Documents"));

            if let Ok(rd) = fs::read_dir(&sim_root) {
                let mut subs: Vec<PathBuf> = rd.flatten().map(|e| e.path()).collect();
                subs.sort();
                for sub in subs {
                    let name = sub
                        .file_name()
                        .and_then(|s| s.to_str())
                        .unwrap_or("")
                        .to_ascii_lowercase();
                    if name.starts_with("resources-")
                        || name.starts_with("day r")
                        || name.starts_with("dayr")
                        || name.starts_with("geiger")
                    {
                        candidates.push(sub.join("Documents"));
                    }
                }
            }
            return pick_best_save_documents_dir(candidates);
        }
    }
    #[cfg(all(not(target_os = "windows"), not(target_os = "macos")))]
    {
        if let Ok(home) = std::env::var("HOME") {
            let h = PathBuf::from(&home);
            let mut candidates = Vec::new();

            for sandbox_root in [
                h.join(".Solar2D/Sandbox"),
                h.join("snap/solar2d/current/.Solar2D/Sandbox"),
            ] {
                if let Ok(rd) = fs::read_dir(&sandbox_root) {
                    let mut subs: Vec<PathBuf> = rd.flatten().map(|e| e.path()).collect();
                    subs.sort();
                    for sub in subs {
                        let name = sub
                            .file_name()
                            .and_then(|s| s.to_str())
                            .unwrap_or("")
                            .to_ascii_lowercase();
                        if name.starts_with("resources")
                            || name.starts_with("day r")
                            || name.starts_with("dayr")
                            || name.starts_with("geiger")
                        {
                            candidates.push(sub.join("Documents"));
                        }
                    }
                }
            }

            let mut wine_prefixes = vec![h.join(".wine")];
            if let Ok(wp) = std::env::var("WINEPREFIX") {
                wine_prefixes.insert(0, PathBuf::from(wp));
            }
            for wp in wine_prefixes {
                let users_dir = wp.join("drive_c/users");
                if let Ok(rd) = fs::read_dir(&users_dir) {
                    for u in rd.flatten() {
                        candidates.push(u.path().join("AppData/Roaming/DayR/Documents"));
                    }
                }
            }

            candidates.push(h.join(".local/share/DayR/Documents"));
            return pick_best_save_documents_dir(candidates);
        }
    }
    None
}

pub fn resolve_or_default_pc_save_dir(runtime_dir: Option<&Path>) -> Option<PathBuf> {
    if let Some(existing) = find_pc_save_dir() {
        return Some(existing);
    }
    #[cfg(target_os = "windows")]
    {
        let _ = runtime_dir;
        return std::env::var("APPDATA")
            .ok()
            .map(|a| PathBuf::from(a).join("DayR").join("Documents"));
    }
    #[cfg(target_os = "macos")]
    {
        let home = PathBuf::from(std::env::var("HOME").ok()?);
        let res_dir = runtime_dir
            .map(crate::runtime::resource_dir_for)
            .unwrap_or_else(|| PathBuf::from("pc-runtime/Resources"));
        let canon = fs::canonicalize(&res_dir).unwrap_or(res_dir);
        if let Some(folder) = macos_simulator_sandbox_folder_name(&canon) {
            return Some(
                home.join("Library/Application Support/Corona Simulator")
                    .join(folder)
                    .join("Documents"),
            );
        }
        return Some(home.join("Library/Application Support/DayR/Documents"));
    }
    #[cfg(all(not(target_os = "windows"), not(target_os = "macos")))]
    {
        let home = PathBuf::from(std::env::var("HOME").ok()?);
        if let Some(rt) = runtime_dir {
            if rt.join("DayR.exe").is_file() && crate::runtime::find_solar2d(None, Some(rt)).is_none() {
                let wp = std::env::var("WINEPREFIX")
                    .map(PathBuf::from)
                    .unwrap_or_else(|_| home.join(".wine"));
                let user = std::env::var("USER").unwrap_or_else(|_| "steamuser".to_string());
                return Some(
                    wp.join("drive_c/users")
                        .join(user)
                        .join("AppData/Roaming/DayR/Documents"),
                );
            }
        }
        return Some(home.join(".Solar2D/Sandbox/Resources/Documents"));
    }
}

fn copy_dir_recursive(src: &Path, dst: &Path) -> Result<usize> {
    fs::create_dir_all(dst)?;
    let mut count = 0usize;
    for entry in fs::read_dir(src)? {
        let entry = entry?;
        let sp = entry.path();
        let dp = dst.join(entry.file_name());
        if sp.is_dir() {
            count += copy_dir_recursive(&sp, &dp)?;
        } else if sp.is_file() {
            fs::copy(&sp, &dp)?;
            count += 1;
        }
    }
    Ok(count)
}

fn backup_dir_to_root(
    save_dir: &Path,
    backup_root: &Path,
    version_tag: &str,
) -> Result<Option<(PathBuf, usize)>> {
    if !save_dir.is_dir() {
        return Ok(None);
    }
    let entries: Vec<_> = fs::read_dir(save_dir)?.flatten().collect();
    if entries.is_empty() {
        return Ok(None);
    }

    let safe_tag: String = version_tag
        .chars()
        .map(|c| {
            if c.is_ascii_alphanumeric() || c == '.' || c == '-' {
                c
            } else {
                '_'
            }
        })
        .collect();
    let ts = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);
    let mut dest = backup_root.join(format!("backup_{safe_tag}_{ts}"));
    let mut n = 1u32;
    while dest.exists() {
        dest = backup_root.join(format!("backup_{safe_tag}_{ts}_{n}"));
        n += 1;
    }
    let files = copy_dir_recursive(save_dir, &dest)?;
    if files == 0 {
        let _ = fs::remove_dir_all(&dest);
        return Ok(None);
    }
    Ok(Some((dest, files)))
}

pub fn backup_pc_saves(backup_root: &Path, version_tag: &str) -> Result<Option<(PathBuf, usize)>> {
    let Some(save_dir) = find_pc_save_dir() else {
        return Ok(None);
    };
    backup_dir_to_root(&save_dir, backup_root, version_tag)
}

pub fn is_allowed_save_file(name: &str) -> bool {
    if name.is_empty() || name.contains('/') || name.contains('\\') || name.contains("..") {
        return false;
    }
    if matches!(
        name,
        "profile.txt" | "profile_backup.txt" | "setting.lua" | "config.cfg" | "settings.json"
    ) {
        return true;
    }
    if let Some(rest) = name.strip_prefix("data_") {
        if let Some(digits) = rest.strip_suffix("_backup.txt") {
            return !digits.is_empty() && digits.chars().all(|c| c.is_ascii_digit());
        }
        if let Some(digits) = rest.strip_suffix(".txt") {
            return !digits.is_empty() && digits.chars().all(|c| c.is_ascii_digit());
        }
    }
    if let Some(rest) = name.strip_prefix("moddata_") {
        if let Some(id) = rest.strip_suffix(".json") {
            return !id.is_empty()
                && id.len() <= 64
                && id
                    .chars()
                    .all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-');
        }
    }
    false
}

/// Export all Day R save files in `save_dir` into a portable `.zip` compatible with Android `DayRModManager`.
pub const SAVE_META_FILE: &str = "dayr_save_meta.json";

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct SavedModRef {
    pub id: String,
    #[serde(default)]
    pub name: String,
    #[serde(default)]
    pub version: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
struct SaveMetaFile {
    schema: u32,
    mods: Vec<SavedModRef>,
}

pub fn export_pc_saves_zip(save_dir: &Path, out_zip: &Path) -> Result<usize> {
    export_pc_saves_zip_with_mods(save_dir, out_zip, None)
}

pub fn export_pc_saves_zip_with_mods(
    save_dir: &Path,
    out_zip: &Path,
    active_mods: Option<&[SavedModRef]>,
) -> Result<usize> {
    if !save_dir.is_dir() {
        bail!("PC save directory not found: {}", save_dir.display());
    }
    let mut entries: Vec<(String, PathBuf)> = Vec::new();
    for entry in fs::read_dir(save_dir)? {
        let entry = entry?;
        let p = entry.path();
        if !p.is_file() {
            continue;
        }
        let Some(name) = p.file_name().and_then(|s| s.to_str()) else {
            continue;
        };
        if is_allowed_save_file(name) {
            entries.push((name.to_string(), p));
        }
    }
    entries.sort_by(|a, b| a.0.cmp(&b.0));
    if entries.is_empty() {
        bail!("No save files found in {}", save_dir.display());
    }

    if let Some(parent) = out_zip.parent() {
        fs::create_dir_all(parent)?;
    }
    let tmp_zip = out_zip.with_extension("zip.tmp");
    let file = fs::File::create(&tmp_zip)?;
    let mut zw = zip::ZipWriter::new(file);
    let opts = zip::write::SimpleFileOptions::default()
        .compression_method(zip::CompressionMethod::Deflated);

    for (name, path) in &entries {
        zw.start_file(name, opts)?;
        let bytes = fs::read(path)?;
        std::io::Write::write_all(&mut zw, &bytes)?;
    }
    if let Some(mods) = active_mods {
        let meta = SaveMetaFile {
            schema: 1,
            mods: mods.to_vec(),
        };
        let meta_bytes = serde_json::to_vec_pretty(&meta)?;
        zw.start_file(SAVE_META_FILE, opts)?;
        std::io::Write::write_all(&mut zw, &meta_bytes)?;
    }
    zw.finish()?;
    if out_zip.exists() {
        fs::remove_file(out_zip)?;
    }
    fs::rename(&tmp_zip, out_zip)?;
    Ok(entries.len())
}

pub fn read_save_zip_meta(in_zip: &Path) -> Result<Option<Vec<SavedModRef>>> {
    let f = fs::File::open(in_zip)
        .with_context(|| format!("failed to open save zip {}", in_zip.display()))?;
    let mut archive = ZipArchive::new(f)
        .with_context(|| format!("invalid save zip {}", in_zip.display()))?;

    for i in 0..archive.len() {
        let mut entry = archive.by_index(i)?;
        if entry.is_dir() {
            continue;
        }
        let raw_name = entry.name().replace('\\', "/");
        if raw_name.contains("..") || raw_name.starts_with('/') {
            continue;
        }
        let leaf = if let Some((_top, rest)) = raw_name.split_once('/') {
            if rest.contains('/') {
                continue;
            }
            rest
        } else {
            raw_name.as_str()
        };
        if leaf == SAVE_META_FILE {
            let mut buf = Vec::new();
            entry.read_to_end(&mut buf)?;
            if let Ok(meta) = serde_json::from_slice::<SaveMetaFile>(&buf) {
                return Ok(Some(meta.mods));
            }
            return Ok(Some(Vec::new()));
        }
    }
    Ok(None)
}

/// Import a portable `.zip` save (from Android Save Vault or PC backup) into `save_dir` after backing up existing saves.
pub fn import_pc_saves_zip(
    in_zip: &Path,
    save_dir: &Path,
    backup_root: &Path,
) -> Result<(usize, Option<PathBuf>)> {
    let f = fs::File::open(in_zip)
        .with_context(|| format!("failed to open save zip {}", in_zip.display()))?;
    let mut archive = ZipArchive::new(f)
        .with_context(|| format!("invalid save zip {}", in_zip.display()))?;

    let mut parsed: Vec<(String, Vec<u8>)> = Vec::new();
    let mut total_bytes = 0usize;
    for i in 0..archive.len() {
        let mut entry = archive.by_index(i)?;
        if entry.is_dir() {
            continue;
        }
        let raw_name = entry.name().replace('\\', "/");
        if raw_name.contains("..") || raw_name.starts_with('/') {
            bail!("blocked unsafe path `{}` in save zip", entry.name());
        }
        // Accept root files (`data_1.txt`) or one-level folder (`Documents/data_1.txt`)
        let leaf = if let Some((_top, rest)) = raw_name.split_once('/') {
            if rest.contains('/') {
                continue;
            }
            rest
        } else {
            raw_name.as_str()
        };
        if !is_allowed_save_file(leaf) {
            continue;
        }
        let mut buf = Vec::new();
        entry.read_to_end(&mut buf)?;
        total_bytes = total_bytes.saturating_add(buf.len());
        if total_bytes > 32 * 1024 * 1024 {
            bail!("save zip exceeds 32 MB limit");
        }
        parsed.push((leaf.to_string(), buf));
    }

    if parsed.is_empty() {
        bail!("no valid save files found in `{}`", in_zip.display());
    }

    fs::create_dir_all(save_dir)?;
    let backup_dir = backup_dir_to_root(save_dir, backup_root, "pre_import")?
        .map(|(p, _)| p);

    let mut staged: Vec<(PathBuf, PathBuf)> = Vec::new();
    let stage_res: Result<()> = (|| {
        for (name, bytes) in &parsed {
            let tmp = save_dir.join(format!("{name}.dayrtmp"));
            let dst = save_dir.join(name);
            fs::write(&tmp, bytes)?;
            staged.push((tmp, dst));
        }
        Ok(())
    })();

    if let Err(e) = stage_res {
        for (tmp, _) in staged {
            let _ = fs::remove_file(tmp);
        }
        return Err(e);
    }

    for (tmp, dst) in staged {
        if dst.exists() {
            fs::remove_file(&dst)?;
        }
        fs::rename(&tmp, &dst)?;
    }

    Ok((parsed.len(), backup_dir))
}

pub fn clear_pc_asset_cache() -> Result<usize> {
    #[cfg(target_os = "windows")]
    {
        let Ok(local) = std::env::var("LOCALAPPDATA") else {
            return Ok(0);
        };
        // Safety guard: strictly target CachedFiles under LOCALAPPDATA\DayR; never touch APPDATA\DayR\Documents.
        let cache_dir = PathBuf::from(local).join("DayR").join("CachedFiles");
        if !cache_dir.is_dir() {
            return Ok(0);
        }
        let mut removed = 0usize;
        for entry in fs::read_dir(&cache_dir)? {
            let entry = entry?;
            let p = entry.path();
            if p.is_dir() {
                fs::remove_dir_all(&p)?;
            } else if p.is_file() {
                fs::remove_file(&p)?;
            }
            removed += 1;
        }
        return Ok(removed);
    }
    #[cfg(target_os = "macos")]
    {
        let Ok(home) = std::env::var("HOME") else {
            return Ok(0);
        };
        let sim_root = PathBuf::from(home).join("Library/Application Support/Corona Simulator");
        let mut removed = 0usize;
        for res_cand in default_runtime_resource_candidates() {
            let canon = fs::canonicalize(&res_cand).unwrap_or(res_cand);
            if let Some(folder) = macos_simulator_sandbox_folder_name(&canon) {
                for cache_sub in ["Caches", "CachedFiles"] {
                    let cdir = sim_root.join(&folder).join(cache_sub);
                    if cdir.is_dir() {
                        for entry in fs::read_dir(&cdir)? {
                            let p = entry?.path();
                            if p.is_dir() {
                                fs::remove_dir_all(&p)?;
                            } else if p.is_file() {
                                fs::remove_file(&p)?;
                            }
                            removed += 1;
                        }
                    }
                }
            }
        }
        return Ok(removed);
    }
    #[cfg(all(not(target_os = "windows"), not(target_os = "macos")))]
    {
        let Ok(home) = std::env::var("HOME") else {
            return Ok(0);
        };
        let h = PathBuf::from(home);
        let mut removed = 0usize;
        for cdir in [
            h.join(".Solar2D/Sandbox/Resources/CachedFiles"),
            h.join("snap/solar2d/current/.Solar2D/Sandbox/Resources/CachedFiles"),
        ] {
            if cdir.is_dir() {
                for entry in fs::read_dir(&cdir)? {
                    let p = entry?.path();
                    if p.is_dir() {
                        fs::remove_dir_all(&p)?;
                    } else if p.is_file() {
                        fs::remove_file(&p)?;
                    }
                    removed += 1;
                }
            }
        }
        Ok(removed)
    }
}

pub fn validate_save_backup_readable(backup_dir: &Path) -> Result<usize> {
    if !backup_dir.is_dir() {
        bail!("backup dir {} does not exist", backup_dir.display());
    }
    let mut files = 0usize;
    for e in fs::read_dir(backup_dir)? {
        if e?.path().is_file() {
            files += 1;
        }
    }
    Ok(files)
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PcSaveBackupEntry {
    pub path: PathBuf,
    pub display_name: String,
    pub is_zip: bool,
    pub file_count: usize,
    pub total_bytes: u64,
    pub modified_secs: u64,
    pub saved_mods: Option<Vec<SavedModRef>>,
}

fn modified_unix_secs(meta: &fs::Metadata) -> u64 {
    meta.modified()
        .ok()
        .and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok())
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

/// Lists PC save snapshots (both `.zip` archives and auto-backup directories) under `backup_root`,
/// newest first.
pub fn list_pc_save_backups(backup_root: &Path) -> Vec<PcSaveBackupEntry> {
    let mut entries = Vec::new();
    let Ok(rd) = fs::read_dir(backup_root) else {
        return entries;
    };

    for item in rd.flatten() {
        let path = item.path();
        let Ok(meta) = item.metadata() else {
            continue;
        };
        let display_name = item.file_name().to_string_lossy().to_string();
        let modified_secs = modified_unix_secs(&meta);

        if meta.is_file()
            && path
                .extension()
                .and_then(|s| s.to_str())
                .map(|s| s.eq_ignore_ascii_case("zip"))
                .unwrap_or(false)
        {
            let saved_mods = read_save_zip_meta(&path).ok().flatten();
            let file_count = fs::File::open(&path)
                .ok()
                .and_then(|f| zip::ZipArchive::new(f).ok())
                .map(|mut arc| {
                    let mut count = 0usize;
                    for i in 0..arc.len() {
                        if let Ok(zf) = arc.by_index(i) {
                            if !zf.is_dir() {
                                if let Some(leaf) = zf.name().rsplit(['/', '\\']).next() {
                                    if is_allowed_save_file(leaf) {
                                        count += 1;
                                    }
                                }
                            }
                        }
                    }
                    count
                })
                .unwrap_or(0);
            entries.push(PcSaveBackupEntry {
                path,
                display_name,
                is_zip: true,
                file_count,
                total_bytes: meta.len(),
                modified_secs,
                saved_mods,
            });
        } else if meta.is_dir() {
            let mut file_count = 0usize;
            let mut total_bytes = 0u64;
            if let Ok(sub_rd) = fs::read_dir(&path) {
                for sub in sub_rd.flatten() {
                    let sp = sub.path();
                    if let Ok(sm) = sub.metadata() {
                        if sm.is_file() {
                            if let Some(name) = sp.file_name().and_then(|s| s.to_str()) {
                                if is_allowed_save_file(name) {
                                    file_count += 1;
                                    total_bytes = total_bytes.saturating_add(sm.len());
                                }
                            }
                        }
                    }
                }
            }
            if file_count > 0 {
                entries.push(PcSaveBackupEntry {
                    path,
                    display_name,
                    is_zip: false,
                    file_count,
                    total_bytes,
                    modified_secs,
                    saved_mods: None,
                });
            }
        }
    }

    entries.sort_by(|a, b| {
        b.modified_secs
            .cmp(&a.modified_secs)
            .then_with(|| b.display_name.cmp(&a.display_name))
    });
    entries
}

pub struct PreparePcReport {
    pub version_info: GameVersionInfo,
    pub previous_version: Option<GameVersionInfo>,
    pub patch_report: PatchReport,
    pub backup_info: Option<(PathBuf, usize)>,
    pub cache_cleared: usize,
    pub files_written: usize,
    pub bytes_written: u64,
    pub native_exe: Option<PathBuf>,
}

fn sha256_hex(bytes: &[u8]) -> String {
    let mut h = Sha256::new();
    h.update(bytes);
    h.finalize().iter().map(|b| format!("{b:02x}")).collect()
}

/// Shared prepare & save-safe update pipeline used by both `dayr-cli` and `DayR-Launcher`.
pub fn prepare_pc_runtime<F>(
    source: &Path,
    out_dir: &Path,
    solar2d_dir: Option<&Path>,
    mut patch_cfg: PatchConfig,
    skip_assets: bool,
    backup_saves: bool,
    mut progress: F,
) -> Result<PreparePcReport>
where
    F: FnMut(f32, &str),
{
    progress(0.06, "Checking installed version & reading package...");
    let prev_ver = read_installed_version(out_dir);
    let raw_car = read_car_from_source(source)?;
    let src_hash = sha256_hex(&raw_car);
    let mut car = CarArchive::parse(&raw_car)?;
    if !car.round_trip_matches(&raw_car)? {
        bail!("unmodified resource.car round-trip check failed");
    }
    let version_info = detect_version_from_car(&car)?;

    let backup_info = if backup_saves {
        progress(0.12, "Backing up PC saves before applying update...");
        let backup_root = out_dir.parent().unwrap_or(out_dir).join("save-backups");
        let tag = prev_ver
            .as_ref()
            .map(|v| v.version.as_str())
            .unwrap_or(&version_info.version);
        backup_pc_saves(&backup_root, tag)?
    } else {
        None
    };

    let version_changed = prev_ver
        .as_ref()
        .map(|p| p.version != version_info.version)
        .unwrap_or(false);
    let cache_cleared = if version_changed {
        progress(0.18, "Clearing stale CachedFiles for new game version...");
        clear_pc_asset_cache().unwrap_or(0)
    } else {
        0
    };

    progress(0.25, "Applying Lua bytecode patches (signature scan)...");
    patch_cfg.target = PatchTarget::PcDesktop;
    let patch_report = apply_patches(&mut car, &patch_cfg)?;
    let patched_car = car.serialize()?;
    let patched_hash = sha256_hex(&patched_car);

    fs::create_dir_all(out_dir)?;
    let res_dir = out_dir.join("Resources");
    bootstrap::write_bootstrap_files(&res_dir, &version_info)?;
    fs::write(res_dir.join("dayr_patched.car"), &patched_car)?;
    let _ = bootstrap::refresh_runtime_scripts(&res_dir);

    let (files_written, bytes_written) = if skip_assets {
        (0usize, 0u64)
    } else {
        progress(0.42, "Extracting game assets while preserving Resources/mods...");
        let stats = extract_assets_from_source(source, &res_dir)?;
        (stats.files_written, stats.bytes_written)
    };

    #[cfg(target_os = "windows")]
    let native_exe = Some(installer::assemble_native_win32_app(
        out_dir,
        solar2d_dir,
        |pct, msg| progress(pct, msg),
    )?);
    #[cfg(target_os = "macos")]
    let native_exe: Option<PathBuf> = {
        let _ = solar2d_dir;
        installer::ensure_macos_plugins(out_dir, |pct, msg| progress(pct, msg))?;
        None
    };
    #[cfg(all(not(target_os = "windows"), not(target_os = "macos")))]
    let native_exe: Option<PathBuf> = {
        let _ = installer::ensure_linux_plugins(out_dir, |pct, msg| progress(pct, msg));
        if crate::runtime::find_solar2d(solar2d_dir, Some(out_dir)).is_none()
            && installer::locate_win32_template(out_dir, solar2d_dir).is_some()
        {
            Some(installer::assemble_native_win32_app(
                out_dir,
                solar2d_dir,
                |pct, msg| progress(pct, msg),
            )?)
        } else {
            None
        }
    };

    let manifest = serde_json::json!({
        "game_version": version_info.version,
        "version_code": version_info.version_code,
        "source_file": source.display().to_string(),
        "source_car_sha256": src_hash,
        "patched_car_sha256": patched_hash,
        "patch_config": patch_cfg,
        "applied_patches": patch_report.applied,
        "patch_warnings": patch_report.warnings,
        "modules_patched": patch_report.modules_patched,
        "total_modules": patch_report.total_modules,
        "assets_extracted_files": files_written,
        "assets_extracted_bytes": bytes_written,
    });
    fs::write(
        out_dir.join("launcher_manifest.json"),
        serde_json::to_vec_pretty(&manifest)?,
    )?;

    progress(1.0, "Deployment ready.");
    Ok(PreparePcReport {
        version_info,
        previous_version: prev_ver,
        patch_report,
        backup_info,
        cache_cleared,
        files_written,
        bytes_written,
        native_exe,
    })
}

pub const APP_VERSION: &str = env!("CARGO_PKG_VERSION");
pub const GITHUB_LATEST_RELEASE_API: &str =
    "https://api.github.com/repos/vinhelysia/geiger-mod-loader/releases/latest";
pub const GITHUB_RELEASES_URL: &str = "https://github.com/vinhelysia/geiger-mod-loader/releases";
pub const WINDOWS_RELEASE_ASSET: &str = "Geiger-Launcher.exe";
pub const MACOS_RELEASE_ASSET: &str = "Geiger-Launcher-macOS-universal.tar.gz";
pub const LINUX_RELEASE_ASSET: &str = "Geiger-Launcher-Linux-x86_64.tar.gz";

pub fn current_platform_release_asset() -> &'static str {
    #[cfg(target_os = "windows")]
    {
        WINDOWS_RELEASE_ASSET
    }
    #[cfg(target_os = "macos")]
    {
        MACOS_RELEASE_ASSET
    }
    #[cfg(all(not(target_os = "windows"), not(target_os = "macos")))]
    {
        LINUX_RELEASE_ASSET
    }
}
const MIN_LAUNCHER_DOWNLOAD_BYTES: u64 = 65_536;
const MAX_LAUNCHER_DOWNLOAD_BYTES: u64 = 256 * 1024 * 1024;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct AppReleaseInfo {
    pub tag: String,
    pub version: String,
    pub name: String,
    pub html_url: String,
    pub notes: String,
    pub asset_name: Option<String>,
    pub download_url: Option<String>,
    pub asset_size: Option<u64>,
    pub expected_sha256: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum AppUpdateCheck {
    UpToDate {
        current: String,
        latest: String,
    },
    UpdateAvailable {
        current: String,
        release: AppReleaseInfo,
    },
    Unavailable(String),
}

pub fn normalize_release_tag(tag: &str) -> String {
    tag.trim().trim_start_matches(['v', 'V']).to_string()
}

fn parse_sha256_digest(raw: &str) -> Option<String> {
    let trimmed = raw.trim();
    let hex_part = trimmed
        .strip_prefix("sha256:")
        .or_else(|| trimmed.strip_prefix("SHA256:"))
        .unwrap_or(trimmed);
    if hex_part.len() == 64 && hex_part.bytes().all(|b| b.is_ascii_hexdigit()) {
        Some(hex_part.to_ascii_lowercase())
    } else {
        None
    }
}

pub fn parse_github_release_json(raw_json: &str, expected_asset_name: &str) -> Result<AppReleaseInfo> {
    let val: serde_json::Value =
        serde_json::from_str(raw_json).context("invalid GitHub release JSON")?;
    let tag = val
        .get("tag_name")
        .and_then(|v| v.as_str())
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .context("release JSON missing tag_name")?
        .to_string();
    let version = normalize_release_tag(&tag);
    if parse_version_tuple(&version).is_empty() {
        bail!("release tag '{tag}' does not contain a valid version number");
    }

    let name = val
        .get("name")
        .and_then(|v| v.as_str())
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or(&tag)
        .to_string();

    let html_url = val
        .get("html_url")
        .and_then(|v| v.as_str())
        .map(str::trim)
        .filter(|s| s.starts_with("https://"))
        .unwrap_or(GITHUB_RELEASES_URL)
        .to_string();

    let notes = val
        .get("body")
        .and_then(|v| v.as_str())
        .unwrap_or("")
        .trim()
        .to_string();

    let mut asset_name: Option<String> = None;
    let mut download_url: Option<String> = None;
    let mut asset_size: Option<u64> = None;
    let mut expected_sha256: Option<String> = None;

    if let Some(assets) = val.get("assets").and_then(|v| v.as_array()) {
        let exact = assets.iter().find(|a| {
            a.get("name")
                .and_then(|v| v.as_str())
                .map(|n| n.eq_ignore_ascii_case(expected_asset_name))
                .unwrap_or(false)
        });
        let matched = exact.or_else(|| {
            let exp_lower = expected_asset_name.to_ascii_lowercase();
            if exp_lower.ends_with(".exe") {
                assets.iter().find(|a| {
                    a.get("name")
                        .and_then(|v| v.as_str())
                        .map(|n| {
                            let lower = n.to_ascii_lowercase();
                            lower.ends_with(".exe") && lower.contains("launcher")
                        })
                        .unwrap_or(false)
                })
            } else if exp_lower.contains("macos") || exp_lower.contains("darwin") {
                assets.iter().find(|a| {
                    a.get("name")
                        .and_then(|v| v.as_str())
                        .map(|n| {
                            let lower = n.to_ascii_lowercase();
                            lower.contains("launcher")
                                && (lower.contains("macos") || lower.contains("darwin"))
                                && (lower.ends_with(".tar.gz") || lower.ends_with(".tgz"))
                        })
                        .unwrap_or(false)
                })
            } else if exp_lower.contains("linux") {
                assets.iter().find(|a| {
                    a.get("name")
                        .and_then(|v| v.as_str())
                        .map(|n| {
                            let lower = n.to_ascii_lowercase();
                            lower.contains("launcher")
                                && lower.contains("linux")
                                && (lower.ends_with(".tar.gz") || lower.ends_with(".tgz"))
                        })
                        .unwrap_or(false)
                })
            } else {
                None
            }
        });

        if let Some(asset) = matched {
            let a_name = asset
                .get("name")
                .and_then(|v| v.as_str())
                .map(str::trim)
                .filter(|s| !s.is_empty())
                .map(str::to_string);
            let a_url = asset
                .get("browser_download_url")
                .and_then(|v| v.as_str())
                .map(str::trim)
                .filter(|s| s.starts_with("https://"))
                .map(str::to_string);
            if a_url.is_some() {
                asset_name = a_name;
                download_url = a_url;
                asset_size = asset.get("size").and_then(|v| v.as_u64());
                expected_sha256 = asset
                    .get("digest")
                    .and_then(|v| v.as_str())
                    .and_then(parse_sha256_digest);
            }
        }
    }

    Ok(AppReleaseInfo {
        tag,
        version,
        name,
        html_url,
        notes,
        asset_name,
        download_url,
        asset_size,
        expected_sha256,
    })
}

pub fn evaluate_app_update(current_version: &str, release: AppReleaseInfo) -> AppUpdateCheck {
    let current = normalize_release_tag(current_version);
    if is_version_newer(&release.version, &current) {
        AppUpdateCheck::UpdateAvailable { current, release }
    } else {
        AppUpdateCheck::UpToDate {
            current,
            latest: release.version,
        }
    }
}

pub fn check_github_app_update(current_version: &str) -> AppUpdateCheck {
    let agent = ureq::AgentBuilder::new()
        .timeout(std::time::Duration::from_secs(12))
        .build();
    let ua = format!("Geiger-Launcher/{}", normalize_release_tag(current_version));
    let resp = match agent
        .get(GITHUB_LATEST_RELEASE_API)
        .set("User-Agent", &ua)
        .set("Accept", "application/vnd.github+json")
        .set("X-GitHub-Api-Version", "2022-11-28")
        .call()
    {
        Ok(r) => r,
        Err(ureq::Error::Status(404, _)) => {
            return AppUpdateCheck::Unavailable("No GitHub releases published yet".to_string());
        }
        Err(ureq::Error::Status(403 | 429, _)) => {
            return AppUpdateCheck::Unavailable("GitHub API rate limit reached".to_string());
        }
        Err(e) => {
            return AppUpdateCheck::Unavailable(format!("GitHub unreachable: {e}"));
        }
    };

    let body = match resp.into_string() {
        Ok(s) => s,
        Err(e) => {
            return AppUpdateCheck::Unavailable(format!("GitHub response read failed: {e}"));
        }
    };

    match parse_github_release_json(&body, current_platform_release_asset()) {
        Ok(release) => evaluate_app_update(current_version, release),
        Err(e) => AppUpdateCheck::Unavailable(format!("Invalid release metadata: {e}")),
    }
}

fn updater_sibling_path(base: &Path, suffix: &str) -> PathBuf {
    let mut os = base.as_os_str().to_os_string();
    os.push(suffix);
    PathBuf::from(os)
}

pub fn cleanup_stale_updater_files(current_exe: &Path) {
    for suffix in [".old", ".new", ".download.tmp"] {
        let p = updater_sibling_path(current_exe, suffix);
        if p.is_file() {
            let _ = fs::remove_file(p);
        }
    }
}

pub fn download_launcher_update<F>(
    release: &AppReleaseInfo,
    current_exe: &Path,
    mut on_progress: F,
) -> Result<PathBuf>
where
    F: FnMut(f32, String),
{
    use std::io::Write;

    let url = release
        .download_url
        .as_deref()
        .with_context(|| {
            format!(
                "GitHub release has no {} asset",
                current_platform_release_asset()
            )
        })?;
    if !url.starts_with("https://") {
        bail!("refusing non-HTTPS update URL");
    }

    on_progress(0.05, format!("Connecting to GitHub for v{}...", release.version));
    let agent = ureq::AgentBuilder::new()
        .timeout(std::time::Duration::from_secs(60))
        .build();
    let resp = agent
        .get(url)
        .set("User-Agent", &format!("Geiger-Launcher/{APP_VERSION}"))
        .call()
        .with_context(|| format!("failed to download update from {url}"))?;

    let content_len = resp
        .header("Content-Length")
        .and_then(|s| s.parse::<u64>().ok())
        .or(release.asset_size);

    if let Some(expected_len) = content_len {
        if expected_len > MAX_LAUNCHER_DOWNLOAD_BYTES {
            bail!("update binary exceeds 256 MB limit ({expected_len} bytes)");
        }
    }

    let tmp_path = updater_sibling_path(current_exe, ".download.tmp");
    let staged_path = updater_sibling_path(current_exe, ".new");
    let _ = fs::remove_file(&tmp_path);

    let download_res: Result<()> = (|| {
        let mut reader = resp.into_reader();
        let mut out = fs::File::create(&tmp_path)
            .with_context(|| format!("failed to create {}", tmp_path.display()))?;
        let mut hasher = Sha256::new();
        let mut buf = [0u8; 65_536];
        let mut total: u64 = 0;

        loop {
            let n = reader.read(&mut buf)?;
            if n == 0 {
                break;
            }
            total += n as u64;
            if total > MAX_LAUNCHER_DOWNLOAD_BYTES {
                bail!("downloaded update exceeds 256 MB limit");
            }
            out.write_all(&buf[..n])?;
            hasher.update(&buf[..n]);

            if let Some(len) = content_len.filter(|&l| l > 0) {
                let frac = (total as f32 / len as f32).clamp(0.0, 1.0);
                let mb_done = total as f32 / (1024.0 * 1024.0);
                let mb_total = len as f32 / (1024.0 * 1024.0);
                on_progress(
                    0.1 + frac * 0.85,
                    format!("Downloading v{} ({mb_done:.1} / {mb_total:.1} MB)...", release.version),
                );
            } else {
                let mb_done = total as f32 / (1024.0 * 1024.0);
                on_progress(
                    0.5,
                    format!("Downloading v{} ({mb_done:.1} MB)...", release.version),
                );
            }
        }
        out.flush()?;

        if total < MIN_LAUNCHER_DOWNLOAD_BYTES {
            bail!("downloaded file too small ({total} bytes)");
        }

        if let Some(expected) = release.expected_sha256.as_deref() {
            let actual = format!("{:x}", hasher.finalize());
            if !actual.eq_ignore_ascii_case(expected) {
                bail!("SHA-256 mismatch: expected {expected}, got {actual}");
            }
        }
        Ok(())
    })();

    if let Err(e) = download_res {
        let _ = fs::remove_file(&tmp_path);
        return Err(e);
    }

    if staged_path.exists() {
        let _ = fs::remove_file(&staged_path);
    }

    let is_tar_gz = release
        .asset_name
        .as_deref()
        .unwrap_or(url)
        .to_ascii_lowercase();
    if is_tar_gz.ends_with(".tar.gz") || is_tar_gz.ends_with(".tgz") {
        let f = fs::File::open(&tmp_path)?;
        let gz = flate2::read::GzDecoder::new(f);
        let mut archive = tar::Archive::new(gz);
        let mut extracted_bin = false;
        for entry in archive.entries()? {
            let mut entry = entry?;
            if !entry.header().entry_type().is_file() {
                continue;
            }
            let p = entry.path()?;
            let Some(fname) = p.file_name().and_then(|s| s.to_str()) else {
                continue;
            };
            if fname == "Geiger-Launcher" || fname == "Geiger-Launcher.exe" {
                let mut bin_bytes = Vec::new();
                entry.read_to_end(&mut bin_bytes)?;
                validate_native_launcher_magic(&bin_bytes)?;
                fs::write(&staged_path, &bin_bytes)
                    .with_context(|| format!("failed to write {}", staged_path.display()))?;
                extracted_bin = true;
                break;
            }
        }
        let _ = fs::remove_file(&tmp_path);
        if !extracted_bin {
            bail!("update archive did not contain a `Geiger-Launcher` executable");
        }
    } else {
        let head = {
            let mut f = fs::File::open(&tmp_path)?;
            let mut h = [0u8; 4];
            let n = f.read(&mut h)?;
            h[..n].to_vec()
        };
        validate_native_launcher_magic(&head)?;
        fs::rename(&tmp_path, &staged_path)
            .with_context(|| format!("failed to stage update at {}", staged_path.display()))?;
    }

    #[cfg(unix)]
    crate::runtime::ensure_executable_permission(&staged_path);

    on_progress(0.98, format!("Verified v{}, preparing restart...", release.version));
    Ok(staged_path)
}

fn validate_native_launcher_magic(bytes: &[u8]) -> Result<()> {
    #[cfg(target_os = "windows")]
    {
        if bytes.len() < 2 || &bytes[..2] != b"MZ" {
            bail!("downloaded file is not a valid Windows executable (missing MZ header)");
        }
    }
    #[cfg(target_os = "macos")]
    {
        if bytes.len() < 4 {
            bail!("downloaded macOS binary is truncated");
        }
        let magic = u32::from_be_bytes([bytes[0], bytes[1], bytes[2], bytes[3]]);
        let valid = matches!(
            magic,
            0xCAFE_BABE | 0xFEED_FACF | 0xCFFA_EDFE | 0xFEED_FACE | 0xCEFA_EDFE
        );
        if !valid {
            bail!("downloaded file is not a valid macOS Mach-O binary (magic 0x{magic:08x})");
        }
    }
    #[cfg(all(not(target_os = "windows"), not(target_os = "macos")))]
    {
        if bytes.len() < 4 || &bytes[..4] != b"\x7FELF" {
            bail!("downloaded file is not a valid Linux ELF executable");
        }
    }
    Ok(())
}

fn validate_cmd_path(path: &Path) -> Result<String> {
    let s = path
        .to_str()
        .context("executable path is not valid UTF-8")?;
    if s.is_empty() || s.contains('\r') || s.contains('\n') || s.contains('"') {
        bail!("unsafe path characters for self-updater: {s}");
    }
    Ok(s.to_string())
}

pub fn build_windows_self_replace_script(
    pid: u32,
    current_exe: &Path,
    staged_exe: &Path,
) -> Result<String> {
    let target = validate_cmd_path(current_exe)?;
    let staged = validate_cmd_path(staged_exe)?;
    let backup = format!("{target}.old");
    Ok(format!(
        "@echo off\r\n\
setlocal\r\n\
set \"TARGET={target}\"\r\n\
set \"STAGED={staged}\"\r\n\
set \"BACKUP={backup}\"\r\n\
set /a COUNT=0\r\n\
:wait_loop\r\n\
tasklist /FI \"PID eq {pid}\" /FO CSV /NH 2>NUL | find \"\\\"{pid}\\\"\" >NUL\r\n\
if %errorlevel%==0 (\r\n\
  set /a COUNT+=1\r\n\
  if %COUNT% GEQ 60 goto do_replace\r\n\
  ping -n 2 127.0.0.1 >NUL\r\n\
  goto wait_loop\r\n\
)\r\n\
:do_replace\r\n\
if exist \"%BACKUP%\" del /F /Q \"%BACKUP%\" >NUL 2>&1\r\n\
if exist \"%TARGET%\" move /Y \"%TARGET%\" \"%BACKUP%\" >NUL 2>&1\r\n\
move /Y \"%STAGED%\" \"%TARGET%\" >NUL 2>&1\r\n\
if errorlevel 1 (\r\n\
  if exist \"%BACKUP%\" move /Y \"%BACKUP%\" \"%TARGET%\" >NUL 2>&1\r\n\
  goto cleanup\r\n\
)\r\n\
start \"\" \"%TARGET%\"\r\n\
if exist \"%BACKUP%\" del /F /Q \"%BACKUP%\" >NUL 2>&1\r\n\
:cleanup\r\n\
(goto) 2>NUL & del \"%~f0\"\r\n"
    ))
}

#[cfg(target_os = "windows")]
pub fn launch_windows_self_replace(current_exe: &Path, staged_exe: &Path) -> Result<()> {
    use std::os::windows::process::CommandExt;

    const CREATE_NO_WINDOW: u32 = 0x0800_0000;
    let pid = std::process::id();
    let script = build_windows_self_replace_script(pid, current_exe, staged_exe)?;
    let script_path = std::env::temp_dir().join(format!("geiger_launcher_update_{pid}.cmd"));
    fs::write(&script_path, script)
        .with_context(|| format!("failed to write updater script {}", script_path.display()))?;

    std::process::Command::new("cmd.exe")
        .args(["/C", &script_path.to_string_lossy()])
        .creation_flags(CREATE_NO_WINDOW)
        .spawn()
        .context("failed to launch detached updater script")?;
    Ok(())
}

pub fn build_unix_self_replace_script(
    pid: u32,
    current_exe: &Path,
    staged_exe: &Path,
) -> Result<String> {
    let target = validate_cmd_path(current_exe)?;
    let staged = validate_cmd_path(staged_exe)?;
    let esc_t = target.replace('\'', "'\\''");
    let esc_s = staged.replace('\'', "'\\''");
    Ok(format!(
        "#!/bin/sh\n\
         TARGET='{esc_t}'\n\
         STAGED='{esc_s}'\n\
         BACKUP=\"$TARGET.old\"\n\
         i=0\n\
         while kill -0 {pid} 2>/dev/null; do\n\
           i=$((i + 1))\n\
           [ \"$i\" -ge 60 ] && break\n\
           sleep 1\n\
         done\n\
         chmod 755 \"$STAGED\" || exit 1\n\
         rm -f \"$BACKUP\"\n\
         [ -f \"$TARGET\" ] && mv -f \"$TARGET\" \"$BACKUP\"\n\
         if mv -f \"$STAGED\" \"$TARGET\"; then\n\
           rm -f \"$BACKUP\"\n\
           nohup \"$TARGET\" >/dev/null 2>&1 &\n\
         else\n\
           [ -f \"$BACKUP\" ] && mv -f \"$BACKUP\" \"$TARGET\"\n\
         fi\n\
         rm -f \"$0\"\n"
    ))
}

#[cfg(not(target_os = "windows"))]
pub fn launch_windows_self_replace(current_exe: &Path, staged_exe: &Path) -> Result<()> {
    let pid = std::process::id();
    let script = build_unix_self_replace_script(pid, current_exe, staged_exe)?;
    let script_path = std::env::temp_dir().join(format!("geiger_launcher_update_{pid}.sh"));
    fs::write(&script_path, script)
        .with_context(|| format!("failed to write updater script {}", script_path.display()))?;
    crate::runtime::ensure_executable_permission(&script_path);
    std::process::Command::new("/bin/sh")
        .arg(&script_path)
        .spawn()
        .context("failed to spawn detached Unix updater script")?;
    Ok(())
}

#[derive(Debug, Default)]
struct PcModScanStats {
    file_count: usize,
    total_bytes: u64,
    has_bytecode_cache: bool,
    lua_files: Vec<String>,
}

fn collect_pc_mod_stats(root: &Path, cur: &Path, stats: &mut PcModScanStats) {
    let Ok(rd) = fs::read_dir(cur) else {
        return;
    };
    let mut entries: Vec<PathBuf> = rd.flatten().map(|e| e.path()).collect();
    entries.sort();
    for p in entries {
        let Some(fname) = p.file_name().and_then(|s| s.to_str()) else {
            continue;
        };
        if fname == ".dayr_cache.lu" {
            stats.has_bytecode_cache = true;
        }
        if fname.starts_with('.') {
            continue;
        }
        if p.is_dir() {
            collect_pc_mod_stats(root, &p, stats);
        } else if p.is_file() {
            stats.file_count += 1;
            if let Ok(meta) = p.metadata() {
                stats.total_bytes = stats.total_bytes.saturating_add(meta.len());
            }
            if let Ok(rel) = p.strip_prefix(root) {
                let rel_s = rel.to_string_lossy().replace('\\', "/");
                if rel_s.to_ascii_lowercase().ends_with(".lua") {
                    stats.lua_files.push(rel_s);
                }
            }
        }
    }
}

fn locate_pc_runtime_log(runtime_dir: &Path, filename: &str) -> Option<PathBuf> {
    let mut candidates = vec![
        runtime_dir.join(filename),
        runtime_dir.join("Documents").join(filename),
        runtime_dir.join("Resources").join(filename),
    ];
    if let Some(save_dir) = find_pc_save_dir() {
        candidates.push(save_dir.join(filename));
    }
    candidates.into_iter().find(|p| p.is_file())
}

fn read_text_capped(path: &Path, max_bytes: usize) -> Option<String> {
    let data = fs::read(path).ok()?;
    if data.len() <= max_bytes {
        Some(String::from_utf8_lossy(&data).into_owned())
    } else {
        let tail = &data[data.len() - max_bytes..];
        Some(format!(
            "[... truncated to last {} KB ...]\n{}",
            max_bytes / 1024,
            String::from_utf8_lossy(tail)
        ))
    }
}

fn gather_pc_debug_payload(
    runtime_dir: &Path,
    launcher_logs: &[String],
) -> (
    String,
    String,
    String,
    Option<String>,
    String,
    Option<String>,
    Option<String>,
) {
    let res_dir = {
        let primary = runtime::resource_dir_for(runtime_dir);
        if primary.join("mods").is_dir() {
            primary
        } else {
            let nested = runtime_dir.join("Resources");
            if nested.join("mods").is_dir() {
                nested
            } else {
                primary
            }
        }
    };
    let mods_dir = res_dir.join("mods");
    let discovered = bootstrap::discover_mods(&mods_dir);
    let installed_ver = read_installed_version(runtime_dir)
        .map(|v| v.version)
        .unwrap_or_else(|| "unknown".to_string());

    let now_secs = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);

    let enabled_count = discovered.iter().filter(|m| m.enabled).count();
    let mut cached_count = 0usize;
    let mut mods_txt = String::new();
    let mut mods_json_arr = Vec::with_capacity(discovered.len());

    for m in &discovered {
        let mut st = PcModScanStats::default();
        let mod_path = mods_dir.join(&m.entry_name);
        let entry_exists = match m.kind {
            bootstrap::ModKind::FolderLua => {
                if mod_path.is_dir() {
                    collect_pc_mod_stats(&mod_path, &mod_path, &mut st);
                    st.lua_files.sort();
                    mod_path.join(&m.entry_script).is_file()
                } else {
                    false
                }
            }
            bootstrap::ModKind::FlatJson => {
                if mod_path.is_file() {
                    st.file_count = 1;
                    st.total_bytes = mod_path.metadata().map(|md| md.len()).unwrap_or(0);
                    true
                } else {
                    false
                }
            }
        };
        if st.has_bytecode_cache {
            cached_count += 1;
        }
        mods_txt.push_str(&format!(
            "{} {} v{} ({}) | files={} | size={:.1} KB | luac={} | entry={}",
            if m.enabled { "[ON ]" } else { "[OFF]" },
            m.id,
            m.version,
            match m.kind {
                bootstrap::ModKind::FolderLua => "folder",
                bootstrap::ModKind::FlatJson => "json",
            },
            st.file_count,
            (st.total_bytes as f64) / 1024.0,
            st.has_bytecode_cache,
            m.entry_script,
        ));
        if !st.lua_files.is_empty() {
            mods_txt.push_str(&format!(" | lua={}", st.lua_files.join(",")));
        }
        mods_txt.push('\n');

        mods_json_arr.push(serde_json::json!({
            "id": m.id,
            "name": m.name,
            "version": m.version,
            "author": m.author,
            "enabled": m.enabled,
            "kind": match m.kind {
                bootstrap::ModKind::FolderLua => "folder",
                bootstrap::ModKind::FlatJson => "json",
            },
            "entry": m.entry_script,
            "entry_exists": entry_exists,
            "has_bytecode_cache": st.has_bytecode_cache,
            "file_count": st.file_count,
            "total_bytes": st.total_bytes,
            "lua_files": st.lua_files,
        }));
    }
    if mods_txt.is_empty() {
        mods_txt.push_str("(no mods installed)\n");
    }

    let mods_json = serde_json::to_string_pretty(&mods_json_arr).unwrap_or_else(|_| "[]".into());
    let modloader_log_path = locate_pc_runtime_log(runtime_dir, "dayr_modloader.log");
    let crash_log_path = locate_pc_runtime_log(runtime_dir, "dayr_pc_error.log");
    let modloader_log = modloader_log_path
        .as_deref()
        .and_then(|p| read_text_capped(p, 2 * 1024 * 1024));
    let crash_log = crash_log_path
        .as_deref()
        .and_then(|p| read_text_capped(p, 1024 * 1024));
    let mod_index = read_text_capped(&mods_dir.join("mod_index.json"), 2 * 1024 * 1024);

    let launcher_log = if launcher_logs.is_empty() {
        "(no launcher log lines recorded)\n".to_string()
    } else {
        launcher_logs.join("\n") + "\n"
    };

    let summary = format!(
        "=== GEIGER MOD LOADER PC DEBUG BUNDLE ===\n\
         Timestamp (unix): {now_secs}\n\
         Geiger Launcher: v{APP_VERSION}\n\
         OS / Arch: {} / {}\n\
         Runtime Dir: {}\n\
         Resources Dir: {}\n\
         Mods Dir: {}\n\
         Game Version: {installed_ver}\n\
         Installed Mods: {} total, {enabled_count} enabled, {} disabled (bytecode_cached={cached_count})\n\
         dayr_modloader.log: {}\n\
         dayr_pc_error.log: {}\n",
        std::env::consts::OS,
        std::env::consts::ARCH,
        runtime_dir.display(),
        res_dir.display(),
        mods_dir.display(),
        discovered.len(),
        discovered.len().saturating_sub(enabled_count),
        modloader_log_path
            .as_ref()
            .map(|p| p.display().to_string())
            .unwrap_or_else(|| "(not found)".to_string()),
        crash_log_path
            .as_ref()
            .map(|p| p.display().to_string())
            .unwrap_or_else(|| "(none)".to_string()),
    );

    (
        summary,
        mods_txt,
        mods_json,
        mod_index,
        launcher_log,
        modloader_log,
        crash_log,
    )
}

pub fn build_pc_debug_summary(runtime_dir: &Path, launcher_logs: &[String]) -> String {
    let (summary, mods_txt, _mods_json, _mod_index, launcher_log, modloader_log, crash_log) =
        gather_pc_debug_payload(runtime_dir, launcher_logs);
    let mut out = String::new();
    out.push_str(&summary);
    out.push_str("\n--- INSTALLED MODS ---\n");
    out.push_str(&mods_txt);
    out.push_str("\n--- LAUNCHER LOG ---\n");
    out.push_str(&launcher_log);
    if let Some(ml) = modloader_log {
        out.push_str("\n--- DAYR_MODLOADER.LOG ---\n");
        out.push_str(&ml);
    }
    if let Some(cl) = crash_log {
        out.push_str("\n--- DAYR_PC_ERROR.LOG ---\n");
        out.push_str(&cl);
    }
    out
}

pub fn export_pc_debug_zip(
    runtime_dir: &Path,
    launcher_logs: &[String],
    dest_zip: &Path,
) -> Result<usize> {
    if let Some(parent) = dest_zip.parent() {
        fs::create_dir_all(parent)?;
    }
    let (summary, mods_txt, mods_json, mod_index, launcher_log, modloader_log, crash_log) =
        gather_pc_debug_payload(runtime_dir, launcher_logs);

    let file = fs::File::create(dest_zip)
        .with_context(|| format!("failed to create debug zip {}", dest_zip.display()))?;
    let mut zw = zip::ZipWriter::new(file);
    let opts = zip::write::SimpleFileOptions::default()
        .compression_method(zip::CompressionMethod::Deflated);

    let mut written = 0usize;
    let mut write_entry = |name: &str, body: &str| -> Result<()> {
        zw.start_file(name, opts)?;
        std::io::Write::write_all(&mut zw, body.as_bytes())?;
        written += 1;
        Ok(())
    };

    write_entry("summary.txt", &summary)?;
    write_entry("installed_mods.txt", &mods_txt)?;
    write_entry("installed_mods.json", &mods_json)?;
    write_entry("launcher_log.txt", &launcher_log)?;
    if let Some(idx) = &mod_index {
        write_entry("mod_index.json", idx)?;
    }
    if let Some(ml) = &modloader_log {
        write_entry("dayr_modloader.log", ml)?;
    }
    if let Some(cl) = &crash_log {
        write_entry("dayr_pc_error.log", cl)?;
    }

    zw.finish()?;
    Ok(written)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn semver_comparison_handles_multi_segment_dayr_versions() {
        assert!(is_version_newer("1.921.0", "1.920.1.2"));
        assert!(is_version_newer("1.920.1.10", "1.920.1.2"));
        assert!(is_version_newer("1.920.2.0", "1.920.1.2"));
        assert!(!is_version_newer("1.920.1.2", "1.920.1.2"));
        assert!(!is_version_newer("1.914.1.2", "1.920.1.2"));
    }

    #[test]
    fn play_store_version_extractor_picks_valid_highest_version() {
        let html = r#"stuff "1.914.1.2" old "1.2.3" noise "1.925.0.1" end"#;
        assert_eq!(
            extract_highest_play_version(html).as_deref(),
            Some("1.925.0.1")
        );
    }

    #[test]
    fn save_zip_export_import_round_trip_and_auto_backup() {
        let base = std::env::temp_dir().join(format!("dayr_save_zip_test_{}", std::process::id()));
        let _ = fs::remove_dir_all(&base);
        let save_a = base.join("save_a");
        let save_b = base.join("save_b");
        let backups = base.join("backups");
        fs::create_dir_all(&save_a).unwrap();
        fs::create_dir_all(&save_b).unwrap();

        fs::write(save_a.join("data_1.txt"), b"SAVE_PAYLOAD_1").unwrap();
        fs::write(save_a.join("profile.txt"), b"PROFILE_1").unwrap();
        fs::write(save_a.join("moddata_relics.json"), b"{\"found\":3}").unwrap();
        fs::write(save_a.join("moddata_.json"), b"BAD").unwrap();
        fs::write(save_a.join("moddata_bad space.json"), b"BAD").unwrap();
        fs::write(save_a.join("ignored.log"), b"IGNORE").unwrap();

        let zip_path = base.join("exported_save.zip");
        let exported = export_pc_saves_zip(&save_a, &zip_path).unwrap();
        assert_eq!(exported, 3);

        fs::write(save_b.join("data_1.txt"), b"OLD_SAVE_B").unwrap();
        let (imported, backup_dir) = import_pc_saves_zip(&zip_path, &save_b, &backups).unwrap();
        assert_eq!(imported, 3);
        let bdir = backup_dir.expect("expected pre_import backup dir");
        assert_eq!(fs::read(bdir.join("data_1.txt")).unwrap(), b"OLD_SAVE_B");
        assert_eq!(fs::read(save_b.join("data_1.txt")).unwrap(), b"SAVE_PAYLOAD_1");
        assert_eq!(fs::read(save_b.join("profile.txt")).unwrap(), b"PROFILE_1");
        assert_eq!(fs::read(save_b.join("moddata_relics.json")).unwrap(), b"{\"found\":3}");
        assert!(!save_b.join("moddata_.json").exists());
        assert!(!save_b.join("moddata_bad space.json").exists());
        assert!(!save_b.join("ignored.log").exists());

        let _ = fs::remove_dir_all(&base);
    }

    #[test]
    fn save_zip_meta_round_trip_and_import_ignores_meta_file() {
        let base = std::env::temp_dir().join(format!("dayr_save_meta_test_{}", std::process::id()));
        let _ = fs::remove_dir_all(&base);
        let save_a = base.join("save_a");
        let save_b = base.join("save_b");
        let backups = base.join("backups");
        fs::create_dir_all(&save_a).unwrap();
        fs::create_dir_all(&save_b).unwrap();

        fs::write(save_a.join("data_1.txt"), b"SAVE_META_1").unwrap();
        let mods = vec![SavedModRef {
            id: "arsenal_9x39".to_string(),
            name: "Arsenal 9x39".to_string(),
            version: "1.2.0".to_string(),
        }];
        let zip_path = base.join("exported_with_meta.zip");
        let exported = export_pc_saves_zip_with_mods(&save_a, &zip_path, Some(&mods)).unwrap();
        assert_eq!(exported, 1);

        let parsed_meta = read_save_zip_meta(&zip_path)
            .unwrap()
            .expect("expected dayr_save_meta.json");
        assert_eq!(parsed_meta, mods);

        let (imported, _) = import_pc_saves_zip(&zip_path, &save_b, &backups).unwrap();
        assert_eq!(imported, 1);
        assert!(save_b.join("data_1.txt").is_file());
        assert!(!save_b.join(SAVE_META_FILE).exists());

        let _ = fs::remove_dir_all(&base);
    }

    #[test]
    fn list_pc_save_backups_finds_zips_with_meta_and_folder_snapshots() {
        let base = std::env::temp_dir().join(format!("dayr_list_backups_test_{}", std::process::id()));
        let _ = fs::remove_dir_all(&base);
        let save_a = base.join("save_a");
        let backups = base.join("backups");
        let dir_snap = backups.join("backup_1.920_1000");
        fs::create_dir_all(&save_a).unwrap();
        fs::create_dir_all(&dir_snap).unwrap();

        fs::write(save_a.join("data_1.txt"), b"ZIP_SAVE").unwrap();
        fs::write(dir_snap.join("profile.txt"), b"DIR_SAVE").unwrap();

        let mods = vec![SavedModRef {
            id: "test_mod".to_string(),
            name: "Test Mod".to_string(),
            version: "1.0.0".to_string(),
        }];
        let zip_path = backups.join("slot1.zip");
        export_pc_saves_zip_with_mods(&save_a, &zip_path, Some(&mods)).unwrap();

        let listed = list_pc_save_backups(&backups);
        assert_eq!(listed.len(), 2);

        let zip_entry = listed.iter().find(|e| e.is_zip).expect("expected zip entry");
        assert_eq!(zip_entry.display_name, "slot1.zip");
        assert_eq!(zip_entry.file_count, 1);
        assert_eq!(zip_entry.saved_mods.as_ref(), Some(&mods));

        let dir_entry = listed.iter().find(|e| !e.is_zip).expect("expected folder entry");
        assert_eq!(dir_entry.display_name, "backup_1.920_1000");
        assert_eq!(dir_entry.file_count, 1);
        assert!(dir_entry.saved_mods.is_none());

        let _ = fs::remove_dir_all(&base);
    }

    #[test]
    fn app_version_comparison_handles_v_prefix_tags() {
        assert_eq!(parse_version_tuple("v1.3.1"), vec![1, 3, 1]);
        assert!(is_version_newer("v1.3.1", "1.3.0"));
        assert!(is_version_newer("1.4.0", "v1.3.0"));
        assert!(!is_version_newer("v1.3.0", "1.3.0"));
        assert!(!is_version_newer("v1.2.9", "1.3.0"));
    }

    #[test]
    fn four_part_patch_version_compares_correctly() {
        assert_eq!(parse_version_tuple("1.5.7.1"), vec![1, 5, 7, 1]);
        assert!(is_version_newer("1.5.7.1", "1.5.7"));
        assert!(is_version_newer("v1.5.7.1", "1.5.7"));
        assert!(is_version_newer(APP_VERSION, "1.5.7.1"));
        assert!(!is_version_newer(APP_VERSION, APP_VERSION));
        assert!(!is_version_newer("1.5.7.1", APP_VERSION));
        assert!(is_version_newer("1.7.5", "1.7.4"));
        assert!(is_version_newer("1.7.6", "1.7.5"));
        assert!(is_version_newer("1.7.7", "1.7.6"));
        assert!(is_version_newer("1.7.8", "1.7.7"));
        assert!(is_version_newer("1.7.9", "1.7.8"));
        assert!(is_version_newer("99.0.0", APP_VERSION));
    }

    #[test]
    fn github_release_parser_extracts_windows_asset_and_sha256() {
        let json = r#"{
            "tag_name": "v1.7.0",
            "name": "v1.7.0: Self-Updater Hotfix",
            "html_url": "https://github.com/vinhelysia/geiger-mod-loader/releases/tag/v1.7.0",
            "body": "Fixes and improvements.",
            "assets": [
                {
                    "name": "GeigerModManager.apk",
                    "size": 123456,
                    "browser_download_url": "https://github.com/vinhelysia/geiger-mod-loader/releases/download/v1.7.0/GeigerModManager.apk"
                },
                {
                    "name": "Geiger-Launcher.exe",
                    "size": 9876543,
                    "digest": "sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
                    "browser_download_url": "https://github.com/vinhelysia/geiger-mod-loader/releases/download/v1.7.0/Geiger-Launcher.exe"
                }
            ]
        }"#;

        let info = parse_github_release_json(json, WINDOWS_RELEASE_ASSET).unwrap();
        assert_eq!(info.tag, "v1.7.0");
        assert_eq!(info.version, "1.7.0");
        assert_eq!(info.asset_name.as_deref(), Some("Geiger-Launcher.exe"));
        assert_eq!(info.asset_size, Some(9_876_543));
        assert_eq!(
            info.expected_sha256.as_deref(),
            Some("0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")
        );

        match evaluate_app_update("1.6.1", info.clone()) {
            AppUpdateCheck::UpdateAvailable { current, release } => {
                assert_eq!(current, "1.6.1");
                assert_eq!(release.version, "1.7.0");
            }
            other => panic!("expected UpdateAvailable, got {other:?}"),
        }

        assert!(matches!(
            evaluate_app_update("1.7.0", info),
            AppUpdateCheck::UpToDate { .. }
        ));
    }

    #[test]
    fn github_release_parser_rejects_non_https_and_handles_missing_asset() {
        let json = r#"{
            "tag_name": "v1.4.0",
            "html_url": "http://insecure.example.com/release",
            "assets": [
                {
                    "name": "Geiger-Launcher.exe",
                    "browser_download_url": "http://insecure.example.com/Geiger-Launcher.exe"
                }
            ]
        }"#;
        let info = parse_github_release_json(json, WINDOWS_RELEASE_ASSET).unwrap();
        assert_eq!(info.html_url, GITHUB_RELEASES_URL);
        assert!(info.download_url.is_none());
        assert!(info.asset_name.is_none());
    }

    #[test]
    fn windows_self_replace_script_contains_rollback_and_rejects_bad_chars() {
        let script = build_windows_self_replace_script(
            4242,
            Path::new(r"C:\Games\Geiger\Geiger-Launcher.exe"),
            Path::new(r"C:\Games\Geiger\Geiger-Launcher.exe.new"),
        )
        .unwrap();
        assert!(script.contains("tasklist /FI \"PID eq 4242\""));
        assert!(script.contains("move /Y \"%TARGET%\" \"%BACKUP%\""));
        assert!(script.contains("move /Y \"%STAGED%\" \"%TARGET%\""));
        assert!(script.contains("if errorlevel 1"));
        assert!(script.contains("move /Y \"%BACKUP%\" \"%TARGET%\""));
        assert!(script.contains("start \"\" \"%TARGET%\""));
        assert!(script.contains("del \"%~f0\""));

        assert!(build_windows_self_replace_script(
            1,
            Path::new("C:\\Bad\"Quote\\Game.exe"),
            Path::new("C:\\Bad\\Game.exe.new"),
        )
        .is_err());
    }

    #[test]
    fn md5_and_macos_simulator_sandbox_name_match_corona_spec() {
        // RFC 1321 standard test vectors
        assert_eq!(md5_hex_uppercase(b""), "D41D8CD98F00B204E9800998ECF8427E");
        assert_eq!(md5_hex_uppercase(b"abc"), "900150983CD24FB0D6963F7D28E17F72");
        assert_eq!(
            md5_hex_uppercase(b"message digest"),
            "F96B697D7CB7938D525A2F31AAF161D0"
        );

        let folder =
            macos_simulator_sandbox_folder_name(Path::new("/Users/vinh/Geiger/pc-runtime/Resources/"))
                .unwrap();
        let expected_md5 = md5_hex_uppercase(b"/Users/vinh/Geiger/pc-runtime/Resources");
        assert_eq!(folder, format!("Resources-{expected_md5}"));

        let tmp = std::env::temp_dir().join(format!("dayr_pick_save_test_{}", std::process::id()));
        let _ = fs::remove_dir_all(&tmp);
        let empty_doc = tmp.join("empty_sandbox/Documents");
        let active_doc = tmp.join("active_sandbox/Documents");
        fs::create_dir_all(&empty_doc).unwrap();
        fs::create_dir_all(&active_doc).unwrap();
        fs::write(active_doc.join("profile.txt"), b"save").unwrap();
        let chosen = pick_best_save_documents_dir(vec![empty_doc, active_doc.clone()]).unwrap();
        assert_eq!(chosen, active_doc);
        let _ = fs::remove_dir_all(&tmp);
    }

    #[test]
    fn github_release_parser_matches_macos_and_linux_archives_and_unix_updater_script() {
        let json = r#"{
            "tag_name": "v1.8.0",
            "html_url": "https://github.com/vinhelysia/geiger-mod-loader/releases/tag/v1.8.0",
            "assets": [
                {
                    "name": "Geiger-Launcher-macOS-universal.tar.gz",
                    "size": 12345678,
                    "browser_download_url": "https://github.com/vinhelysia/geiger-mod-loader/releases/download/v1.8.0/Geiger-Launcher-macOS-universal.tar.gz"
                },
                {
                    "name": "Geiger-Launcher-Linux-x86_64.tar.gz",
                    "size": 11223344,
                    "browser_download_url": "https://github.com/vinhelysia/geiger-mod-loader/releases/download/v1.8.0/Geiger-Launcher-Linux-x86_64.tar.gz"
                }
            ]
        }"#;

        let mac_info = parse_github_release_json(json, MACOS_RELEASE_ASSET).unwrap();
        assert_eq!(
            mac_info.asset_name.as_deref(),
            Some("Geiger-Launcher-macOS-universal.tar.gz")
        );
        let lin_info = parse_github_release_json(json, LINUX_RELEASE_ASSET).unwrap();
        assert_eq!(
            lin_info.asset_name.as_deref(),
            Some("Geiger-Launcher-Linux-x86_64.tar.gz")
        );

        let sh = build_unix_self_replace_script(
            999,
            Path::new("/Users/vinh/Geiger Launcher/Geiger-Launcher"),
            Path::new("/Users/vinh/Geiger Launcher/Geiger-Launcher.new"),
        )
        .unwrap();
        assert!(sh.contains("while kill -0 999"));
        assert!(sh.contains("chmod 755 \"$STAGED\""));
        assert!(sh.contains("mv -f \"$STAGED\" \"$TARGET\""));
    }

    #[test]
    fn export_pc_debug_zip_includes_mods_index_and_logs() {
        let base = std::env::temp_dir().join(format!("dayr_pc_debug_zip_{}", std::process::id()));
        let _ = fs::remove_dir_all(&base);
        let rt = base.join("runtime");
        let res = rt.join("Resources");
        fs::create_dir_all(&res).unwrap();
        fs::write(res.join("main.lua"), "-- main").unwrap();
        let mods = res.join("mods");
        let mod_a = mods.join("asia_world_expansion");
        fs::create_dir_all(&mod_a).unwrap();
        fs::write(
            mod_a.join("mod.json"),
            r#"{"id":"asia_world_expansion","name":"Asia","version":"1.7.1","entry":"init.lua"}"#,
        )
        .unwrap();
        fs::write(mod_a.join("init.lua"), "-- init").unwrap();
        fs::write(mod_a.join("asia_cities_1.lua"), "return {}").unwrap();
        fs::write(mods.join("mod_index.json"), r#"{"schema":2,"mods":[]}"#).unwrap();
        fs::write(rt.join("dayr_modloader.log"), "[ModLoader] sample log line\n").unwrap();

        let dest = base.join("out").join("debug_bundle.zip");
        let logs = vec!["Booted launcher".to_string(), "Synced mods".to_string()];
        let count = export_pc_debug_zip(&rt, &logs, &dest).unwrap();
        assert!(count >= 5);
        assert!(dest.is_file());

        let zf_file = fs::File::open(&dest).unwrap();
        let mut za = ZipArchive::new(zf_file).unwrap();
        let mut names = Vec::new();
        for i in 0..za.len() {
            names.push(za.by_index(i).unwrap().name().to_string());
        }
        for req in [
            "summary.txt",
            "installed_mods.txt",
            "installed_mods.json",
            "launcher_log.txt",
            "mod_index.json",
            "dayr_modloader.log",
        ] {
            assert!(names.contains(&req.to_string()), "missing {req} in debug zip");
        }
        let mut mj = String::new();
        za.by_name("installed_mods.json").unwrap().read_to_string(&mut mj).unwrap();
        assert!(mj.contains("asia_world_expansion"));
        assert!(mj.contains("asia_cities_1.lua"));

        let _ = fs::remove_dir_all(&base);
    }
}
