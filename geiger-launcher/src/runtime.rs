use std::env;
use std::ffi::OsString;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Child, Command};

use anyhow::{bail, Context, Result};

pub fn find_solar2d(override_path: Option<&Path>, runtime_dir: Option<&Path>) -> Option<PathBuf> {
    if let Some(p) = override_path {
        if p.is_file() {
            return Some(p.to_path_buf());
        }
        if p.is_dir() {
            if let Some(found) = find_binary_recursive(p, 5) {
                return Some(found);
            }
        }
    }

    if let Ok(env_bin) = env::var("SOLAR2D_BIN") {
        let p = PathBuf::from(env_bin);
        if p.is_file() {
            return Some(p);
        }
        if p.is_dir() {
            if let Some(found) = find_binary_recursive(&p, 5) {
                return Some(found);
            }
        }
    }

    for portable_dir in portable_runtime_candidates(runtime_dir) {
        if portable_dir.is_dir() {
            if let Some(found) = find_binary_recursive(&portable_dir, 5) {
                return Some(found);
            }
        }
    }

    for candidate in platform_binary_names() {
        if let Some(found) = find_in_path(candidate) {
            return Some(found);
        }
    }

    for fixed in platform_standard_paths() {
        if fixed.is_file() {
            return Some(fixed);
        }
    }

    None
}

pub fn find_binary_recursive(dir: &Path, max_depth: usize) -> Option<PathBuf> {
    if !dir.is_dir() {
        return None;
    }
    let names = platform_binary_names();
    for bin_name in names {
        let direct = dir.join(bin_name);
        if direct.is_file() {
            return Some(direct);
        }
    }
    if max_depth == 0 {
        return None;
    }
    let Ok(rd) = fs::read_dir(dir) else {
        return None;
    };
    let mut subdirs = Vec::new();
    for entry in rd.flatten() {
        let p = entry.path();
        if p.is_dir() {
            subdirs.push(p);
        }
    }
    subdirs.sort();
    for sub in subdirs {
        if let Some(found) = find_binary_recursive(&sub, max_depth - 1) {
            return Some(found);
        }
    }
    None
}

fn portable_runtime_candidates(runtime_dir: Option<&Path>) -> Vec<PathBuf> {
    let mut dirs = Vec::new();
    if let Ok(exe) = env::current_exe() {
        if let Some(parent) = exe.parent() {
            dirs.push(parent.join("solar2d-runtime"));
        }
    }
    if let Some(rt) = runtime_dir {
        if let Some(parent) = rt.parent() {
            dirs.push(parent.join("solar2d-runtime"));
        }
    }
    if let Ok(cwd) = env::current_dir() {
        dirs.push(cwd.join("solar2d-runtime"));
    }
    dirs
}

fn find_in_path(bin: &str) -> Option<PathBuf> {
    let path_var = env::var_os("PATH")?;
    for dir in env::split_paths(&path_var) {
        let cand = dir.join(bin);
        if cand.is_file() {
            return Some(cand);
        }
    }
    None
}

#[cfg(target_os = "windows")]
pub fn platform_binary_names() -> &'static [&'static str] {
    &["Solar2D.exe", "Corona Simulator.exe"]
}

#[cfg(target_os = "macos")]
pub fn platform_binary_names() -> &'static [&'static str] {
    &["Corona Simulator", "Solar2D Simulator"]
}

#[cfg(all(not(target_os = "windows"), not(target_os = "macos")))]
pub fn platform_binary_names() -> &'static [&'static str] {
    &["Solar2D", "solar2d", "Solar2D-Simulator", "CoronaSimulator"]
}

#[cfg(target_os = "windows")]
fn platform_standard_paths() -> Vec<PathBuf> {
    let mut paths = vec![
        PathBuf::from(r"C:\Program Files (x86)\Solar2D\Simulator\Solar2D.exe"),
        PathBuf::from(r"C:\Program Files (x86)\Solar2D\Corona Simulator.exe"),
        PathBuf::from(r"C:\Program Files\Solar2D\Simulator\Solar2D.exe"),
        PathBuf::from(r"C:\Program Files (x86)\Corona Labs\Corona\Corona Simulator.exe"),
        PathBuf::from(r"C:\Program Files\Corona Labs\Corona\Corona Simulator.exe"),
    ];
    if let Ok(local) = env::var("LOCALAPPDATA") {
        paths.push(PathBuf::from(&local).join(r"Solar2D\Simulator\Solar2D.exe"));
        paths.push(PathBuf::from(&local).join(r"Programs\Solar2D\Solar2D.exe"));
    }
    paths
}

#[cfg(target_os = "macos")]
fn collect_macos_app_candidates(apps_root: &Path, out: &mut Vec<PathBuf>) {
    let Ok(rd) = fs::read_dir(apps_root) else {
        return;
    };
    let mut entries: Vec<PathBuf> = rd.flatten().map(|e| e.path()).collect();
    entries.sort();
    // Reverse sort so newer Corona-37xx folders win over older builds
    entries.reverse();
    for entry in entries {
        let Some(name) = entry.file_name().and_then(|s| s.to_str()) else {
            continue;
        };
        let lower = name.to_ascii_lowercase();
        if lower.ends_with(".app") && (lower.contains("corona") || lower.contains("solar2d")) {
            for bin in platform_binary_names() {
                out.push(entry.join("Contents/MacOS").join(bin));
            }
        } else if entry.is_dir() && (lower.starts_with("corona") || lower.starts_with("solar2d")) {
            if let Ok(sub_rd) = fs::read_dir(&entry) {
                let mut subs: Vec<PathBuf> = sub_rd.flatten().map(|e| e.path()).collect();
                subs.sort();
                for sub in subs {
                    if sub
                        .extension()
                        .and_then(|s| s.to_str())
                        .map(|e| e.eq_ignore_ascii_case("app"))
                        .unwrap_or(false)
                    {
                        for bin in platform_binary_names() {
                            out.push(sub.join("Contents/MacOS").join(bin));
                        }
                    }
                }
            }
        }
    }
}

#[cfg(target_os = "macos")]
fn platform_standard_paths() -> Vec<PathBuf> {
    let mut paths = Vec::new();
    collect_macos_app_candidates(Path::new("/Applications"), &mut paths);
    paths.extend([
        PathBuf::from("/Applications/Solar2D/Simulator/Solar2D Simulator.app/Contents/MacOS/Solar2D Simulator"),
        PathBuf::from("/Applications/Solar2D Simulator.app/Contents/MacOS/Solar2D Simulator"),
        PathBuf::from("/Applications/Corona/Corona Simulator.app/Contents/MacOS/Corona Simulator"),
    ]);
    if let Ok(home) = env::var("HOME") {
        let user_apps = PathBuf::from(&home).join("Applications");
        collect_macos_app_candidates(&user_apps, &mut paths);
        paths.push(
            user_apps.join("Solar2D/Simulator/Solar2D Simulator.app/Contents/MacOS/Solar2D Simulator"),
        );
    }
    paths
}

#[cfg(all(not(target_os = "windows"), not(target_os = "macos")))]
fn platform_standard_paths() -> Vec<PathBuf> {
    let mut paths = vec![
        PathBuf::from("/opt/solar2d/Solar2D"),
        PathBuf::from("/usr/local/bin/Solar2D"),
        PathBuf::from("/usr/bin/Solar2D"),
        PathBuf::from("/snap/bin/solar2d"),
        PathBuf::from("/var/lib/snapd/snap/bin/solar2d"),
    ];
    if let Ok(home) = env::var("HOME") {
        paths.push(PathBuf::from(&home).join(".local/bin/Solar2D"));
        paths.push(PathBuf::from(&home).join("Solar2D/Solar2D"));
    }
    paths
}

pub fn find_wine_binary() -> Option<PathBuf> {
    #[cfg(all(not(target_os = "windows"), not(target_os = "macos")))]
    {
        for cand in ["wine", "wine64"] {
            if let Some(p) = find_in_path(cand) {
                return Some(p);
            }
        }
    }
    None
}

#[cfg(unix)]
pub fn ensure_executable_permission(path: &Path) {
    use std::os::unix::fs::PermissionsExt;
    if let Ok(meta) = fs::metadata(path) {
        let mut perms = meta.permissions();
        let mode = perms.mode();
        if mode & 0o111 == 0 {
            perms.set_mode(mode | 0o755);
            let _ = fs::set_permissions(path, perms);
        }
    }
}

pub fn strip_verbatim_prefix(path: PathBuf) -> PathBuf {
    let s = path.to_string_lossy();
    if let Some(rest) = s.strip_prefix(r"\\?\UNC\") {
        PathBuf::from(format!(r"\\{rest}"))
    } else if let Some(rest) = s.strip_prefix(r"\\?\") {
        PathBuf::from(rest)
    } else {
        path
    }
}

pub fn build_solar2d_args(main_lua: &Path, no_console: bool) -> Vec<OsString> {
    let mut args = Vec::new();
    if no_console {
        #[cfg(target_os = "macos")]
        {
            args.push(OsString::from("-no-console"));
            args.push(OsString::from("YES"));
        }
        #[cfg(not(target_os = "macos"))]
        {
            args.push(OsString::from("-no-console"));
        }
    }
    args.push(main_lua.as_os_str().to_os_string());
    args
}

pub fn resource_dir_for(runtime_dir: &Path) -> PathBuf {
    let nested = runtime_dir.join("Resources");
    if nested.join("main.lua").is_file() || runtime_dir.join("DayR.exe").is_file() {
        nested
    } else {
        runtime_dir.to_path_buf()
    }
}

pub fn find_native_game_exe(runtime_dir: &Path) -> Option<PathBuf> {
    #[cfg(target_os = "windows")]
    {
        let exe = runtime_dir.join("DayR.exe");
        if exe.is_file() {
            return Some(exe);
        }
    }
    #[cfg(all(not(target_os = "windows"), not(target_os = "macos")))]
    {
        let native_elf = runtime_dir.join("DayR");
        if native_elf.is_file() {
            return Some(native_elf);
        }
        // On Linux, if no native Solar2D binary is installed, allow 1-click launch of portable DayR.exe via Wine
        if find_solar2d(None, Some(runtime_dir)).is_none() && find_wine_binary().is_some() {
            let win_exe = runtime_dir.join("DayR.exe");
            if win_exe.is_file() {
                return Some(win_exe);
            }
        }
    }
    let _ = runtime_dir;
    None
}

pub fn spawn_native_game(exe: &Path, runtime_dir: &Path) -> Result<Child> {
    if !exe.is_file() {
        bail!("native game executable `{}` not found", exe.display());
    }
    let is_pe_exe = exe
        .extension()
        .and_then(|s| s.to_str())
        .map(|s| s.eq_ignore_ascii_case("exe"))
        .unwrap_or(false);

    if is_pe_exe {
        let _ = crate::installer::enable_pe_large_address_aware(exe);
        let _ = crate::installer::bundle_optional_native_plugin_win32(runtime_dir);
    }
    #[cfg(unix)]
    if !is_pe_exe {
        ensure_executable_permission(exe);
    }

    let abs_exe = strip_verbatim_prefix(fs::canonicalize(exe).unwrap_or_else(|_| exe.to_path_buf()));
    let abs_dir =
        strip_verbatim_prefix(fs::canonicalize(runtime_dir).unwrap_or_else(|_| runtime_dir.to_path_buf()));

    #[cfg(all(not(target_os = "windows"), not(target_os = "macos")))]
    if is_pe_exe {
        let wine = find_wine_binary()
            .context("Wine (`wine` / `wine64`) is required to launch portable DayR.exe on Linux")?;
        let mut cmd = Command::new(&wine);
        cmd.arg(&abs_exe);
        cmd.current_dir(&abs_dir);
        // Suppress Wine Mono / Gecko installer dialogs on first run
        cmd.env("WINEDLLOVERRIDES", "mscoree,mshtml=");
        if env::var_os("WINEDEBUG").is_none() {
            cmd.env("WINEDEBUG", "-all");
        }
        return cmd
            .spawn()
            .with_context(|| format!("failed to launch {} via {}", abs_exe.display(), wine.display()));
    }

    let mut cmd = Command::new(&abs_exe);
    cmd.current_dir(&abs_dir);
    cmd.spawn()
        .with_context(|| format!("failed to launch {}", abs_exe.display()))
}

pub fn spawn_solar2d(solar2d_bin: &Path, runtime_dir: &Path, no_console: bool) -> Result<Child> {
    let res_dir = resource_dir_for(runtime_dir);
    let main_lua = res_dir.join("main.lua");
    if !main_lua.is_file() {
        bail!(
            "runtime directory `{}` is missing main.lua (run `prepare` first)",
            runtime_dir.display()
        );
    }
    #[cfg(unix)]
    ensure_executable_permission(solar2d_bin);
    let _ = crate::installer::ensure_platform_plugins_installed(runtime_dir);

    let abs_main = strip_verbatim_prefix(fs::canonicalize(&main_lua).unwrap_or(main_lua));
    let abs_dir = strip_verbatim_prefix(fs::canonicalize(&res_dir).unwrap_or(res_dir));

    let mut cmd = Command::new(solar2d_bin);
    cmd.args(build_solar2d_args(&abs_main, no_console));
    cmd.current_dir(&abs_dir);

    cmd.spawn()
        .with_context(|| format!("failed to launch {}", solar2d_bin.display()))
}

pub fn launch_solar2d(solar2d_bin: &Path, runtime_dir: &Path, no_console: bool) -> Result<()> {
    let mut child = spawn_solar2d(solar2d_bin, runtime_dir, no_console)?;
    let status = child.wait()?;
    if !status.success() {
        bail!("Solar2D exited with status {status}");
    }
    Ok(())
}

pub fn install_instructions() -> &'static str {
    #[cfg(target_os = "windows")]
    {
        "Windows setup:\n  1. Run: geiger-cli install-runtime --out solar2d-runtime\n     (or click GET PORTABLE SOLAR2D in Geiger-Launcher.exe)\n  2. Or install Solar2D-Windows-*.msi from https://github.com/coronalabs/corona/releases"
    }
    #[cfg(target_os = "macos")]
    {
        "macOS setup:\n  1. Click INSTALL & PLAY (or `geiger-cli install-runtime --out solar2d-runtime`) to download and unpack Solar2D + macOS plugins automatically.\n  2. Or install Solar2D-macOS-*.dmg into /Applications and run ./Geiger-Launcher."
    }
    #[cfg(all(not(target_os = "windows"), not(target_os = "macos")))]
    {
        "Linux setup:\n  1. Install either native Solar2D (`sudo snap install solar2d --classic`) OR Wine (`sudo apt install wine` / `sudo pacman -S wine` / `sudo dnf install wine`).\n  2. Click INSTALL & PLAY in ./Geiger-Launcher (or run `./geiger-cli install-runtime --out solar2d-runtime`)."
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn strip_verbatim_handles_standard_and_unc_paths() {
        assert_eq!(
            strip_verbatim_prefix(PathBuf::from(r"\\?\D:\work\Day R\pc-runtime\main.lua")),
            PathBuf::from(r"D:\work\Day R\pc-runtime\main.lua")
        );
        assert_eq!(
            strip_verbatim_prefix(PathBuf::from(r"\\?\UNC\server\share\main.lua")),
            PathBuf::from(r"\\server\share\main.lua")
        );
        assert_eq!(
            strip_verbatim_prefix(PathBuf::from(r"D:\work\Day R\pc-runtime\main.lua")),
            PathBuf::from(r"D:\work\Day R\pc-runtime\main.lua")
        );
    }

    #[test]
    fn build_solar2d_args_platform_no_console() {
        let main_lua = Path::new(r"D:\work\Day R\pc-runtime\main.lua");

        let with_no_console = build_solar2d_args(main_lua, true);
        #[cfg(not(target_os = "macos"))]
        {
            assert_eq!(
                with_no_console,
                vec![
                    OsString::from("-no-console"),
                    OsString::from(r"D:\work\Day R\pc-runtime\main.lua"),
                ]
            );
            assert!(!with_no_console.iter().any(|arg| arg == "YES"));
        }
        #[cfg(target_os = "macos")]
        {
            assert_eq!(
                with_no_console,
                vec![
                    OsString::from("-no-console"),
                    OsString::from("YES"),
                    OsString::from(r"D:\work\Day R\pc-runtime\main.lua"),
                ]
            );
        }

        let without_no_console = build_solar2d_args(main_lua, false);
        assert_eq!(
            without_no_console,
            vec![OsString::from(r"D:\work\Day R\pc-runtime\main.lua")]
        );
    }

    #[test]
    fn resource_dir_detects_nested_and_flat_layouts() {
        let base = std::env::temp_dir().join(format!("dayr_rt_test_{}", std::process::id()));
        let _ = fs::remove_dir_all(&base);
        fs::create_dir_all(&base).unwrap();
        assert_eq!(resource_dir_for(&base), base);

        let res = base.join("Resources");
        fs::create_dir_all(&res).unwrap();
        fs::write(res.join("main.lua"), "-- test").unwrap();
        assert_eq!(resource_dir_for(&base), res);

        let _ = fs::remove_dir_all(&base);
    }
}
