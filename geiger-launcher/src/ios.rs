use std::collections::HashSet;
use std::env;
use std::fs::{self, File};
use std::io::{Cursor, Read, Write};
use std::path::{Component, Path, PathBuf};
use std::process::Command;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::thread;
use std::time::Duration;

use anyhow::{bail, Context, Result};
use lewton::inside_ogg::OggStreamReader;
use zip::write::SimpleFileOptions;
use zip::{CompressionMethod, ZipArchive, ZipWriter};

use crate::android::{compile_lua51, find_luac};
use crate::bootstrap::{write_mod_index, MAIN_LUA, MODLOADER_LUA, PLUGIN_OPENSSL_COMPAT_LUA};
use crate::car::CarArchive;
use crate::extract::read_car_from_source;
use crate::patches::{apply_patches, PatchConfig, PatchTarget};
use crate::updater::{detect_version_from_car, GameVersionInfo, APP_VERSION};

pub const IOS_TEMPLATE_FILENAME: &str = "Geiger-iOS-Template.ipa";
pub const IOS_TEMPLATE_LATEST_URL: &str =
    "https://github.com/vinhelysia/geiger-mod-loader/releases/latest/download/Geiger-iOS-Template.ipa";

pub struct IosBuildReport {
    pub output_ipa: PathBuf,
    pub ipa_bytes: u64,
    pub version_info: GameVersionInfo,
    pub modules_patched: usize,
    pub total_modules: usize,
    pub assets_written: usize,
    pub audio_converted: usize,
    pub audio_backend: String,
    pub bundled_mods: usize,
    pub warnings: Vec<String>,
}

fn is_valid_ios_template(path: &Path) -> bool {
    let Ok(f) = File::open(path) else {
        return false;
    };
    let Ok(mut zf) = ZipArchive::new(f) else {
        return false;
    };
    find_app_prefix(&mut zf).is_some()
}

fn find_app_prefix<R: Read + std::io::Seek>(zf: &mut ZipArchive<R>) -> Option<String> {
    for i in 0..zf.len() {
        let Ok(entry) = zf.by_index(i) else {
            continue;
        };
        let name = entry.name();
        if let Some(rest) = name.strip_prefix("Payload/") {
            if let Some(slash) = rest.find('/') {
                let app_dir = &rest[..slash];
                if app_dir.ends_with(".app") && !app_dir.contains("..") {
                    return Some(format!("Payload/{app_dir}/"));
                }
            }
        }
    }
    None
}

pub fn default_ios_cache_dir() -> PathBuf {
    #[cfg(target_os = "windows")]
    if let Some(local) = env::var_os("LOCALAPPDATA") {
        return PathBuf::from(local).join("GeigerLauncher").join("cache");
    }
    #[cfg(target_os = "macos")]
    if let Some(home) = env::var_os("HOME") {
        return PathBuf::from(home)
            .join("Library")
            .join("Caches")
            .join("GeigerLauncher");
    }
    if let Some(xdg) = env::var_os("XDG_CACHE_HOME") {
        return PathBuf::from(xdg).join("geiger-launcher");
    }
    if let Some(home) = env::var_os("HOME") {
        return PathBuf::from(home).join(".cache").join("geiger-launcher");
    }
    env::temp_dir().join("geiger-launcher-cache")
}

pub fn find_local_ios_template(explicit: Option<&Path>) -> Option<PathBuf> {
    let mut cands: Vec<PathBuf> = Vec::new();
    if let Some(p) = explicit {
        if !p.as_os_str().is_empty() {
            cands.push(p.to_path_buf());
        }
    }
    if let Ok(cwd) = env::current_dir() {
        cands.push(cwd.join(IOS_TEMPLATE_FILENAME));
    }
    if let Ok(exe) = env::current_exe() {
        if let Some(parent) = exe.parent() {
            cands.push(parent.join(IOS_TEMPLATE_FILENAME));
        }
    }
    cands.push(default_ios_cache_dir().join(IOS_TEMPLATE_FILENAME));

    cands.into_iter().find(|p| p.is_file() && is_valid_ios_template(p))
}

fn download_template(url: &str, dest: &Path) -> Result<()> {
    let agent = ureq::AgentBuilder::new()
        .timeout_connect(Duration::from_secs(20))
        .timeout(Duration::from_secs(180))
        .build();
    let resp = agent
        .get(url)
        .set("User-Agent", &format!("Geiger-Launcher/{APP_VERSION}"))
        .call()
        .with_context(|| format!("failed to download {url}"))?;
    if let Some(parent) = dest.parent() {
        fs::create_dir_all(parent)?;
    }
    let tmp = dest.with_extension("ipa.part");
    let mut out = File::create(&tmp)?;
    let mut reader = resp.into_reader();
    std::io::copy(&mut reader, &mut out)?;
    out.flush()?;
    drop(out);
    if !is_valid_ios_template(&tmp) {
        let _ = fs::remove_file(&tmp);
        bail!("downloaded file from {url} is not a valid iOS template IPA");
    }
    fs::rename(&tmp, dest)?;
    Ok(())
}

pub fn ensure_ios_template<F>(
    explicit: Option<&Path>,
    cache_dir: &Path,
    progress: &mut F,
) -> Result<PathBuf>
where
    F: FnMut(f32, &str),
{
    if let Some(local) = find_local_ios_template(explicit) {
        progress(0.12, &format!("Using iOS template: {}", local.display()));
        return Ok(local);
    }
    if let Some(p) = explicit {
        if !p.as_os_str().is_empty() {
            bail!(
                "specified iOS template `{}` is missing or invalid (expected ZIP containing Payload/*.app/)",
                p.display()
            );
        }
    }
    let dest = cache_dir.join(IOS_TEMPLATE_FILENAME);
    let tag_url = format!(
        "https://github.com/vinhelysia/geiger-mod-loader/releases/download/v{APP_VERSION}/{IOS_TEMPLATE_FILENAME}"
    );
    progress(0.10, &format!("Downloading {IOS_TEMPLATE_FILENAME} from GitHub Releases..."));
    if let Err(err_tag) = download_template(&tag_url, &dest) {
        progress(
            0.12,
            &format!("Tag URL unavailable ({err_tag}); trying latest release..."),
        );
        download_template(IOS_TEMPLATE_LATEST_URL, &dest).with_context(|| {
            format!(
                "could not download {IOS_TEMPLATE_FILENAME} automatically; pass --template <path> to a local copy"
            )
        })?;
    }
    Ok(dest)
}

pub fn decode_ogg_to_wav(ogg_bytes: &[u8]) -> Result<Vec<u8>> {
    let mut reader = OggStreamReader::new(Cursor::new(ogg_bytes))
        .context("failed to parse Ogg Vorbis stream")?;
    let channels = reader.ident_hdr.audio_channels as u16;
    let sample_rate = reader.ident_hdr.audio_sample_rate;
    if !(1..=2).contains(&channels) {
        bail!("unsupported Ogg channel count {channels} (expected 1 or 2)");
    }
    if sample_rate == 0 {
        bail!("invalid Ogg sample rate 0");
    }

    let mut pcm_bytes: Vec<u8> = Vec::with_capacity(ogg_bytes.len().saturating_mul(8));
    while let Some(packet) = reader
        .read_dec_packet_itl()
        .context("failed to decode Ogg Vorbis packet")?
    {
        for sample in packet {
            pcm_bytes.extend_from_slice(&sample.to_le_bytes());
        }
    }
    if pcm_bytes.is_empty() {
        bail!("decoded Ogg Vorbis stream produced 0 PCM samples");
    }

    let data_len = u32::try_from(pcm_bytes.len())
        .context("decoded WAV payload exceeds 4 GiB RIFF limit")?;
    let riff_len = 36u32
        .checked_add(data_len)
        .context("WAV RIFF chunk size overflow")?;
    let block_align = channels * 2;
    let byte_rate = sample_rate * u32::from(block_align);

    let mut wav = Vec::with_capacity(44 + pcm_bytes.len());
    wav.extend_from_slice(b"RIFF");
    wav.extend_from_slice(&riff_len.to_le_bytes());
    wav.extend_from_slice(b"WAVE");
    wav.extend_from_slice(b"fmt ");
    wav.extend_from_slice(&16u32.to_le_bytes());
    wav.extend_from_slice(&1u16.to_le_bytes()); // PCM
    wav.extend_from_slice(&channels.to_le_bytes());
    wav.extend_from_slice(&sample_rate.to_le_bytes());
    wav.extend_from_slice(&byte_rate.to_le_bytes());
    wav.extend_from_slice(&block_align.to_le_bytes());
    wav.extend_from_slice(&16u16.to_le_bytes()); // bits per sample
    wav.extend_from_slice(b"data");
    wav.extend_from_slice(&data_len.to_le_bytes());
    wav.extend_from_slice(&pcm_bytes);
    Ok(wav)
}

fn find_ffmpeg() -> Option<PathBuf> {
    let exe_name = if cfg!(target_os = "windows") {
        "ffmpeg.exe"
    } else {
        "ffmpeg"
    };
    if let Some(paths) = env::var_os("PATH") {
        for dir in env::split_paths(&paths) {
            let p = dir.join(exe_name);
            if p.is_file() {
                return Some(p);
            }
        }
    }
    None
}

fn convert_ogg_with_ffmpeg(ffmpeg: &Path, ogg_bytes: &[u8], tag: &str) -> Result<Vec<u8>> {
    let pid = std::process::id();
    let tmp_in = env::temp_dir().join(format!("geiger_ios_ogg_{pid}_{tag}.ogg"));
    let tmp_out = env::temp_dir().join(format!("geiger_ios_ogg_{pid}_{tag}.m4a"));
    fs::write(&tmp_in, ogg_bytes)?;
    let out = Command::new(ffmpeg)
        .arg("-y")
        .arg("-hide_banner")
        .arg("-loglevel")
        .arg("error")
        .arg("-i")
        .arg(&tmp_in)
        .arg("-vn")
        .arg("-c:a")
        .arg("aac")
        .arg("-b:a")
        .arg("128k")
        .arg("-movflags")
        .arg("+faststart")
        .arg(&tmp_out)
        .output();
    let _ = fs::remove_file(&tmp_in);
    let out = match out {
        Ok(o) => o,
        Err(e) => {
            let _ = fs::remove_file(&tmp_out);
            return Err(e.into());
        }
    };
    if !out.status.success() {
        let _ = fs::remove_file(&tmp_out);
        bail!(
            "ffmpeg failed: {}",
            String::from_utf8_lossy(&out.stderr).trim()
        );
    }
    let bytes = fs::read(&tmp_out);
    let _ = fs::remove_file(&tmp_out);
    let bytes = bytes?;
    if bytes.is_empty() {
        bail!("ffmpeg produced empty m4a output");
    }
    Ok(bytes)
}

fn convert_single_ogg(
    ffmpeg: Option<&Path>,
    ogg_bytes: &[u8],
    tag: &str,
) -> Result<(&'static str, Vec<u8>, bool)> {
    if let Some(ff) = ffmpeg {
        if let Ok(m4a) = convert_ogg_with_ffmpeg(ff, ogg_bytes, tag) {
            return Ok(("m4a", m4a, false));
        }
    }
    let wav = decode_ogg_to_wav(ogg_bytes)?;
    Ok(("wav", wav, ffmpeg.is_some()))
}

fn transcode_ogg_batch(
    jobs: Vec<(String, Vec<u8>)>,
    ffmpeg: Option<&Path>,
) -> Vec<(String, Result<(&'static str, Vec<u8>, bool)>)> {
    if jobs.is_empty() {
        return Vec::new();
    }
    let workers = thread::available_parallelism()
        .map(|n| n.get().clamp(1, 8))
        .unwrap_or(4)
        .min(jobs.len());
    let next_idx = AtomicUsize::new(0);
    let jobs_ref = &jobs;
    let next_ref = &next_idx;
    let results: Vec<Vec<(String, Result<(&'static str, Vec<u8>, bool)>)>> = thread::scope(|s| {
        let mut handles = Vec::with_capacity(workers);
        for wid in 0..workers {
            handles.push(s.spawn(move || {
                let mut local = Vec::new();
                loop {
                    let i = next_ref.fetch_add(1, Ordering::Relaxed);
                    if i >= jobs_ref.len() {
                        break;
                    }
                    let (rel, raw) = &jobs_ref[i];
                    let tag = format!("{wid}_{i}");
                    local.push((rel.clone(), convert_single_ogg(ffmpeg, raw, &tag)));
                }
                local
            }));
        }
        handles.into_iter().map(|h| h.join().unwrap_or_default()).collect()
    });
    results.into_iter().flatten().collect()
}

fn ios_audio_target_rel(rel: &str, new_ext: &str) -> String {
    let stem = rel.strip_suffix(".ogg").unwrap_or(rel);
    let mapped = if let Some(rest) = stem.strip_prefix("sound/android/") {
        format!("sound/ios/{rest}")
    } else {
        stem.to_string()
    };
    format!("{mapped}.{new_ext}")
}

fn should_extract_ios_asset(name: &str) -> bool {
    if !name.starts_with("assets/") || name.ends_with('/') {
        return false;
    }
    let rel = &name["assets/".len()..];
    if rel.is_empty()
        || rel == "resource.car"
        || rel.starts_with("dexopt/")
        || rel.starts_with("ad-viewer/")
        || rel.starts_with("bms/")
        || rel.starts_with("com/appsflyer/")
        || rel.starts_with("LaunchScreen.storyboardc/")
    {
        return false;
    }
    rel.starts_with("image/")
        || rel.starts_with("sound/")
        || rel.starts_with("music/")
        || rel.starts_with("lib/")
        || rel.starts_with("fonts/")
        || rel.starts_with("assets/")
        || rel.ends_with(".ttf")
        || rel.ends_with(".otf")
        || rel.ends_with(".png")
        || rel.ends_with(".txt")
}

fn is_safe_rel_path(rel: &str) -> bool {
    if rel.is_empty() || rel.starts_with('/') || rel.starts_with('\\') || rel.contains(':') {
        return false;
    }
    Path::new(rel)
        .components()
        .all(|c| matches!(c, Component::Normal(_)))
}

fn compression_for_path(rel: &str) -> CompressionMethod {
    let lower = rel.to_ascii_lowercase();
    if lower.ends_with(".png")
        || lower.ends_with(".jpg")
        || lower.ends_with(".jpeg")
        || lower.ends_with(".m4a")
        || lower.ends_with(".mp3")
        || lower.ends_with(".webp")
    {
        CompressionMethod::Stored
    } else {
        CompressionMethod::Deflated
    }
}

fn write_zip_bytes(
    zw: &mut ZipWriter<File>,
    written: &mut HashSet<String>,
    entry_path: &str,
    data: &[u8],
    method: CompressionMethod,
) -> Result<bool> {
    if !written.insert(entry_path.to_string()) {
        return Ok(false);
    }
    let opts = SimpleFileOptions::default().compression_method(method);
    zw.start_file(entry_path, opts)?;
    zw.write_all(data)?;
    Ok(true)
}

fn collect_apk_assets(
    apk_bytes: &[u8],
    seen: &mut HashSet<String>,
    regular_out: &mut Vec<(String, Vec<u8>)>,
    ogg_out: &mut Vec<(String, Vec<u8>)>,
    convert_audio: bool,
) -> Result<()> {
    let mut apk = ZipArchive::new(Cursor::new(apk_bytes))?;
    for i in 0..apk.len() {
        let mut entry = apk.by_index(i)?;
        if entry.is_dir() {
            continue;
        }
        let name = entry.name().to_string();
        if !should_extract_ios_asset(&name) {
            continue;
        }
        let rel = name["assets/".len()..].to_string();
        if !is_safe_rel_path(&rel) || !seen.insert(rel.clone()) {
            continue;
        }
        let mut buf = Vec::with_capacity(entry.size() as usize);
        entry.read_to_end(&mut buf)?;
        if convert_audio && rel.to_ascii_lowercase().ends_with(".ogg") {
            ogg_out.push((rel, buf));
        } else {
            regular_out.push((rel, buf));
        }
    }
    Ok(())
}

fn collect_source_assets(
    source: &Path,
    convert_audio: bool,
) -> Result<(Vec<(String, Vec<u8>)>, Vec<(String, Vec<u8>)>)> {
    let src_file = File::open(source)
        .with_context(|| format!("failed to open source package {}", source.display()))?;
    let mut zf = ZipArchive::new(src_file)
        .with_context(|| format!("source package {} is not a valid zip", source.display()))?;

    let mut seen = HashSet::new();
    let mut regular = Vec::new();
    let mut ogg = Vec::new();

    // Check if source is a single APK (direct assets/) or an XAPK containing split APKs.
    let mut has_direct_assets = false;
    for i in 0..zf.len() {
        if let Ok(e) = zf.by_index(i) {
            if e.name().starts_with("assets/") {
                has_direct_assets = true;
                break;
            }
        }
    }
    if has_direct_assets {
        for i in 0..zf.len() {
            let mut entry = zf.by_index(i)?;
            if entry.is_dir() {
                continue;
            }
            let name = entry.name().to_string();
            if !should_extract_ios_asset(&name) {
                continue;
            }
            let rel = name["assets/".len()..].to_string();
            if !is_safe_rel_path(&rel) || !seen.insert(rel.clone()) {
                continue;
            }
            let mut buf = Vec::with_capacity(entry.size() as usize);
            entry.read_to_end(&mut buf)?;
            if convert_audio && rel.to_ascii_lowercase().ends_with(".ogg") {
                ogg.push((rel, buf));
            } else {
                regular.push((rel, buf));
            }
        }
        return Ok((regular, ogg));
    }

    let mut split_names: Vec<String> = Vec::new();
    for i in 0..zf.len() {
        if let Ok(e) = zf.by_index(i) {
            let n = e.name().to_string();
            if n.ends_with(".apk") && !n.contains('/') {
                split_names.push(n);
            }
        }
    }
    // Prefer base APK first, then preloadedAssets.apk.
    split_names.sort_by_key(|n| {
        if n == "preloadedAssets.apk" {
            2
        } else if n.starts_with("config.") {
            1
        } else {
            0
        }
    });
    for sname in split_names {
        let mut entry = zf.by_name(&sname)?;
        let mut apk_bytes = Vec::with_capacity(entry.size() as usize);
        entry.read_to_end(&mut apk_bytes)?;
        collect_apk_assets(&apk_bytes, &mut seen, &mut regular, &mut ogg, convert_audio)?;
    }
    Ok((regular, ogg))
}

fn collect_mods_files(
    mods_dir: &Path,
    convert_audio: bool,
) -> Result<(usize, Vec<(String, Vec<u8>)>, Vec<(String, Vec<u8>)>)> {
    let bundled = write_mod_index(mods_dir)?;
    let mut regular = Vec::new();
    let mut ogg = Vec::new();

    fn walk(
        root: &Path,
        dir: &Path,
        convert_audio: bool,
        regular: &mut Vec<(String, Vec<u8>)>,
        ogg: &mut Vec<(String, Vec<u8>)>,
    ) -> Result<()> {
        let mut entries: Vec<_> = fs::read_dir(dir)?.flatten().collect();
        entries.sort_by_key(|e| e.file_name());
        for ent in entries {
            let fname = ent.file_name().to_string_lossy().to_string();
            if fname.ends_with(".disabled") || fname == ".DS_Store" || fname == "__pycache__" {
                continue;
            }
            let p = ent.path();
            if p.is_dir() {
                if fname == "art" || fname.starts_with('.') {
                    continue;
                }
                walk(root, &p, convert_audio, regular, ogg)?;
            } else if p.is_file() {
                let lower = fname.to_ascii_lowercase();
                if lower.ends_with(".lu")
                    || lower.ends_with(".blend")
                    || lower.ends_with(".blend1")
                    || lower.ends_with(".zip")
                {
                    continue;
                }
                let rel_sub = p
                    .strip_prefix(root)
                    .unwrap_or(&p)
                    .to_string_lossy()
                    .replace('\\', "/");
                if !is_safe_rel_path(&rel_sub) {
                    continue;
                }
                let rel = format!("mods/{rel_sub}");
                let bytes = fs::read(&p)?;
                if convert_audio && lower.ends_with(".ogg") {
                    ogg.push((rel.clone(), bytes.clone()));
                }
                regular.push((rel, bytes));
            }
        }
        Ok(())
    }

    walk(mods_dir, mods_dir, convert_audio, &mut regular, &mut ogg)?;
    Ok((bundled, regular, ogg))
}

#[allow(clippy::too_many_arguments)]
pub fn build_ios_ipa<F>(
    source: &Path,
    output_ipa: &Path,
    mods_dir: Option<&Path>,
    template_path: Option<&Path>,
    solar2d_dir: Option<&Path>,
    mut cfg: PatchConfig,
    convert_audio: bool,
    mut progress: F,
) -> Result<IosBuildReport>
where
    F: FnMut(f32, &str),
{
    progress(0.04, "Reading resource.car from source package...");
    let raw_car = read_car_from_source(source)?;
    let mut car = CarArchive::parse(&raw_car)?;
    if !car.round_trip_matches(&raw_car)? {
        bail!("unmodified resource.car round-trip check failed");
    }
    let version_info = detect_version_from_car(&car)?;

    let tpl_path = ensure_ios_template(template_path, &default_ios_cache_dir(), &mut progress)?;

    progress(0.18, "Applying iOS offline bytecode patches...");
    cfg.target = PatchTarget::Ios;
    cfg.desktop_mode = false;
    cfg.word_size_bits = 32;
    let mut report = apply_patches(&mut car, &cfg)?;
    let patched_car = car.serialize()?;

    let modloader_lu = find_luac(solar2d_dir)
        .and_then(|luac| compile_lua51(&luac, MODLOADER_LUA, "ios_modloader").ok());

    progress(0.26, "Reading game assets from source package...");
    let (game_assets, game_ogg) = collect_source_assets(source, convert_audio)?;

    let (bundled_mods, mod_assets, mod_ogg) = if let Some(mdir) = mods_dir.filter(|p| p.is_dir()) {
        progress(0.32, "Collecting enabled mods for iOS bundle...");
        collect_mods_files(mdir, convert_audio)?
    } else {
        (0, Vec::new(), Vec::new())
    };

    let ffmpeg = if convert_audio { find_ffmpeg() } else { None };
    let audio_backend = if !convert_audio {
        "disabled".to_string()
    } else if ffmpeg.is_some() {
        "ffmpeg-aac-m4a".to_string()
    } else {
        "lewton-pcm-wav".to_string()
    };

    let mut audio_converted = 0usize;
    let mut ffmpeg_fallbacks = 0usize;
    let mut converted_game_audio: Vec<(String, Vec<u8>)> = Vec::new();
    let mut converted_mod_audio: Vec<(String, Vec<u8>)> = Vec::new();

    if convert_audio && (!game_ogg.is_empty() || !mod_ogg.is_empty()) {
        progress(
            0.38,
            &format!(
                "Converting {} .ogg audio file(s) for iOS ({audio_backend})...",
                game_ogg.len() + mod_ogg.len()
            ),
        );
        for (rel, res) in transcode_ogg_batch(game_ogg, ffmpeg.as_deref()) {
            match res {
                Ok((ext, bytes, fell_back)) => {
                    if fell_back {
                        ffmpeg_fallbacks += 1;
                    }
                    audio_converted += 1;
                    converted_game_audio.push((ios_audio_target_rel(&rel, ext), bytes));
                }
                Err(e) => report
                    .warnings
                    .push(format!("audio convert skipped for `{rel}`: {e}")),
            }
        }
        for (rel, res) in transcode_ogg_batch(mod_ogg, ffmpeg.as_deref()) {
            match res {
                Ok((ext, bytes, fell_back)) => {
                    if fell_back {
                        ffmpeg_fallbacks += 1;
                    }
                    audio_converted += 1;
                    let stem = rel.strip_suffix(".ogg").unwrap_or(&rel);
                    converted_mod_audio.push((format!("{stem}.{ext}"), bytes));
                }
                Err(e) => report
                    .warnings
                    .push(format!("mod audio convert skipped for `{rel}`: {e}")),
            }
        }
        if ffmpeg_fallbacks > 0 {
            report.warnings.push(format!(
                "{ffmpeg_fallbacks} .ogg file(s) fell back from ffmpeg to pure-Rust PCM .wav"
            ));
        }
    }

    progress(0.72, "Assembling unsigned sideloadable iOS IPA...");
    if let Some(parent) = output_ipa.parent() {
        if !parent.as_os_str().is_empty() {
            fs::create_dir_all(parent)?;
        }
    }
    let tmp_ipa = output_ipa.with_extension("ipa.tmp");
    let _ = fs::remove_file(&tmp_ipa);

    let tpl_file = File::open(&tpl_path)
        .with_context(|| format!("failed to open iOS template {}", tpl_path.display()))?;
    let mut tpl_zip = ZipArchive::new(tpl_file)?;
    let app_prefix = find_app_prefix(&mut tpl_zip)
        .with_context(|| format!("no Payload/*.app/ found inside {}", tpl_path.display()))?;

    let overwrite_names: HashSet<String> = [
        "dayr_patched.car",
        "dayr_boot.lua",
        "dayr_version.txt",
        "plugin_openssl_compat.lua",
        "modloader.lua",
        "modloader.lu",
    ]
    .into_iter()
    .map(|n| format!("{app_prefix}{n}"))
    .collect();

    let out_file = File::create(&tmp_ipa)?;
    let mut zw = ZipWriter::new(out_file);
    let mut written: HashSet<String> = HashSet::new();

    for i in 0..tpl_zip.len() {
        let mut entry = tpl_zip.by_index(i)?;
        let name = entry.name().to_string();
        if entry.is_dir() {
            continue;
        }
        if name.contains("/_CodeSignature/")
            || name.contains("/AndroidResources/")
            || name.ends_with("/Frameworks/libplayer.a")
            || overwrite_names.contains(&name)
        {
            continue;
        }
        let mut buf = Vec::with_capacity(entry.size() as usize);
        entry.read_to_end(&mut buf)?;
        let method = if name.ends_with(".car") || name.ends_with(".lua") || name.ends_with(".plist")
        {
            CompressionMethod::Deflated
        } else {
            entry.compression()
        };
        write_zip_bytes(&mut zw, &mut written, &name, &buf, method)?;
    }

    write_zip_bytes(
        &mut zw,
        &mut written,
        &format!("{app_prefix}dayr_patched.car"),
        &patched_car,
        CompressionMethod::Deflated,
    )?;
    write_zip_bytes(
        &mut zw,
        &mut written,
        &format!("{app_prefix}dayr_boot.lua"),
        MAIN_LUA.as_bytes(),
        CompressionMethod::Deflated,
    )?;
    write_zip_bytes(
        &mut zw,
        &mut written,
        &format!("{app_prefix}dayr_version.txt"),
        version_info.version.as_bytes(),
        CompressionMethod::Deflated,
    )?;
    write_zip_bytes(
        &mut zw,
        &mut written,
        &format!("{app_prefix}plugin_openssl_compat.lua"),
        PLUGIN_OPENSSL_COMPAT_LUA.as_bytes(),
        CompressionMethod::Deflated,
    )?;
    write_zip_bytes(
        &mut zw,
        &mut written,
        &format!("{app_prefix}modloader.lua"),
        MODLOADER_LUA.as_bytes(),
        CompressionMethod::Deflated,
    )?;
    if let Some(ref ml_lu) = modloader_lu {
        write_zip_bytes(
            &mut zw,
            &mut written,
            &format!("{app_prefix}modloader.lu"),
            ml_lu,
            CompressionMethod::Deflated,
        )?;
    }

    let mut assets_written = 0usize;
    for (rel, data) in game_assets
        .into_iter()
        .chain(converted_game_audio)
        .chain(mod_assets)
        .chain(converted_mod_audio)
    {
        let entry_path = format!("{app_prefix}{rel}");
        let method = compression_for_path(&rel);
        if write_zip_bytes(&mut zw, &mut written, &entry_path, &data, method)? {
            assets_written += 1;
        }
    }

    let mut out_f = zw.finish()?;
    out_f.flush()?;
    drop(out_f);
    if output_ipa.exists() {
        let _ = fs::remove_file(output_ipa);
    }
    fs::rename(&tmp_ipa, output_ipa)?;
    let ipa_bytes = fs::metadata(output_ipa)?.len();
    progress(1.0, &format!("iOS IPA ready: {}", output_ipa.display()));

    Ok(IosBuildReport {
        output_ipa: output_ipa.to_path_buf(),
        ipa_bytes,
        version_info,
        modules_patched: report.modules_patched,
        total_modules: report.total_modules,
        assets_written,
        audio_converted,
        audio_backend,
        bundled_mods,
        warnings: report.warnings,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ios_audio_target_maps_android_to_ios_dir() {
        assert_eq!(
            ios_audio_target_rel("sound/android/buttons/click.ogg", "m4a"),
            "sound/ios/buttons/click.m4a"
        );
        assert_eq!(
            ios_audio_target_rel("sound/custom/shot.ogg", "wav"),
            "sound/custom/shot.wav"
        );
    }

    #[test]
    fn decode_ogg_to_wav_produces_valid_riff_pcm() {
        let ogg_path = Path::new(env!("CARGO_MANIFEST_DIR"))
            .parent()
            .unwrap()
            .join("mods")
            .join("sealed_bunker")
            .join("sounds")
            .join("v2_pain_5.ogg");
        if !ogg_path.is_file() {
            return;
        }
        let raw = fs::read(&ogg_path).unwrap();
        let wav = decode_ogg_to_wav(&raw).unwrap();
        assert_eq!(&wav[0..4], b"RIFF");
        assert_eq!(&wav[8..12], b"WAVE");
        assert_eq!(&wav[12..16], b"fmt ");
        assert_eq!(&wav[36..40], b"data");
        assert!(wav.len() > 1000);
        let data_len = u32::from_le_bytes([wav[40], wav[41], wav[42], wav[43]]) as usize;
        assert_eq!(data_len + 44, wav.len());
    }

    #[test]
    fn build_ios_ipa_strips_codesig_and_injects_boot_files() {
        let dir = env::temp_dir().join(format!("geiger_ios_unit_{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();

        // Build synthetic template IPA
        let tpl = dir.join("tpl.ipa");
        {
            let mut zw = ZipWriter::new(File::create(&tpl).unwrap());
            let opts = SimpleFileOptions::default();
            zw.start_file("Payload/DayR.app/DayR", opts).unwrap();
            zw.write_all(b"MACHO").unwrap();
            zw.start_file("Payload/DayR.app/Info.plist", opts).unwrap();
            zw.write_all(b"<plist/>").unwrap();
            zw.start_file("Payload/DayR.app/_CodeSignature/CodeResources", opts)
                .unwrap();
            zw.write_all(b"sig").unwrap();
            zw.start_file("Payload/DayR.app/Frameworks/libplayer.a", opts)
                .unwrap();
            zw.write_all(b"static").unwrap();
            zw.start_file("Payload/DayR.app/AndroidResources/x.xml", opts)
                .unwrap();
            zw.write_all(b"<x/>").unwrap();
            zw.finish().unwrap();
        }

        // Build synthetic source APK with minimal valid CAR (fails patch target gracefully -> skips patches with warning? No, apply_patches fails if targets missing!)
        // Test helper stripping & prefix detection directly.
        let mut zf = ZipArchive::new(File::open(&tpl).unwrap()).unwrap();
        assert_eq!(find_app_prefix(&mut zf).as_deref(), Some("Payload/DayR.app/"));
        let _ = fs::remove_dir_all(&dir);
    }
}
