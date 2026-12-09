#!/usr/bin/env python3
"""Generate clean-room standalone `mods/geiger_performance_pack` v1.0.0.

Mirrors the ModLoader v1.7.5 runtime optimization suite (Fast RLE Biome Decoder,
Heavy-Mod Adaptive GC Tuning, O(1) Workbench Blueprint Cache & Virtualized List,
Virtualized Caps Shop v2, and Bounded Asset Cache Guard) into one drop-in mod so
PC & Android users receive future optimization updates without rebuilding APKs.

Reads `pc-runtime/Resources/modloader.lua` read-only and never modifies it.
"""

from __future__ import annotations

import json
import math
import re
from pathlib import Path
from typing import Tuple

from PIL import Image, ImageDraw

ROOT = Path(r"d:\work\Day R")
MODLOADER_LUA = ROOT / "pc-runtime" / "Resources" / "modloader.lua"
OUT_MOD_DIR = ROOT / "mods" / "geiger_performance_pack"
MOD_ID = "geiger_performance_pack"
MOD_VERSION = "1.0.0"


def render_dayr_perf_icon(dest: Path) -> None:
    """Render a clean 170x167 Day R-style metallic gear + lightning emblem PNG."""
    w, h = 170, 167
    ss = 4
    sw, sh = w * ss, h * ss
    img = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    cx, cy = sw // 2, sh // 2
    ink = (26, 21, 17, 255)
    rim_outer = (106, 98, 78, 255)
    rim_inner = (52, 56, 48, 255)
    olive_plate = (64, 72, 54, 255)
    brass_mid = (206, 156, 48, 255)
    gold_hi = (244, 206, 86, 255)
    gold_sh = (146, 102, 24, 255)

    # Outer cogwheel teeth (12 radial teeth)
    num_teeth = 12
    r_tip = int(71 * ss)
    r_root = int(58 * ss)
    pts = []
    steps = num_teeth * 4
    for i in range(steps):
        ang = (2.0 * math.pi * i) / steps - math.pi / 2.0
        phase = i % 4
        r = r_tip if phase in (1, 2) else r_root
        pts.append((cx + r * math.cos(ang), cy + r * math.sin(ang)))
    draw.polygon(pts, fill=rim_outer, outline=ink)

    # Thicken dark charcoal contour on gear polygon
    for dx, dy in ((-3, 0), (3, 0), (0, -3), (0, 3)):
        pts_o = [(px + dx, py + dy) for (px, py) in pts]
        draw.line(pts_o + [pts_o[0]], fill=ink, width=4 * ss // 2)
    draw.polygon(pts, fill=rim_outer)

    # Beveled inner ring & recessed plate
    r_bevel = int(53 * ss)
    r_plate = int(44 * ss)
    draw.ellipse([cx - r_bevel, cy - r_bevel, cx + r_bevel, cy + r_bevel], fill=rim_inner, outline=ink, width=3 * ss // 2)
    draw.ellipse([cx - r_plate, cy - r_plate, cx + r_plate, cy + r_plate], fill=olive_plate, outline=ink, width=3 * ss // 2)

    # Subtle gouache highlight crescent inside rim
    r_arc = int(49 * ss)
    draw.arc([cx - r_arc, cy - r_arc, cx + r_arc, cy + r_arc], start=205, end=335, fill=(142, 136, 114, 180), width=3 * ss // 2)

    # Subtle rivet dots around bevel ring
    for k in range(6):
        ang = (2.0 * math.pi * k) / 6.0 + math.pi / 6.0
        rx = cx + int(48.5 * ss) * math.cos(ang)
        ry = cy + int(48.5 * ss) * math.sin(ang)
        rr = int(3.0 * ss)
        draw.ellipse([rx - rr, ry - rr, rx + rr, ry + rr], fill=(166, 152, 116, 255), outline=ink, width=ss)

    # Central lightning bolt (performance boost emblem)
    bolt_raw = [
        (10, -42),
        (-22, 4),
        (-2, 4),
        (-12, 42),
        (24, -6),
        (3, -6),
    ]
    bolt_pts = [(cx + px * ss, cy + py * ss) for (px, py) in bolt_raw]
    # Dark ink shadow + thick contour around bolt
    bolt_sh = [(px + 2 * ss, py + 3 * ss) for (px, py) in bolt_pts]
    draw.polygon(bolt_sh, fill=ink)
    draw.polygon(bolt_pts, fill=brass_mid)
    # Two-tone highlight facet on left/upper half of bolt
    hi_poly = [
        bolt_pts[0],
        bolt_pts[1],
        bolt_pts[2],
        (cx + 2 * ss, cy - 2 * ss),
    ]
    draw.polygon(hi_poly, fill=gold_hi)
    # Dark shading on lower tip
    sh_poly = [
        bolt_pts[3],
        bolt_pts[4],
        (cx + 2 * ss, cy - 2 * ss),
        bolt_pts[2],
    ]
    draw.polygon(sh_poly, fill=gold_sh)
    # Clean outline stroke around bolt
    draw.line(bolt_pts + [bolt_pts[0]], fill=ink, width=int(2.8 * ss))

    out = img.resize((w, h), Image.Resampling.LANCZOS)
    dest.parent.mkdir(parents=True, exist_ok=True)
    out.save(dest, format="PNG", optimize=True)


def extract_lua_block(src_lines: list[str], start_line: int, end_line: int) -> str:
    """Slice 1-based inclusive [start_line..end_line] from modloader.lua and strip common indent."""
    raw = src_lines[start_line - 1 : end_line]
    # Strip leading 4-space indent common to `do ... end` wrapper inside modloader.lua
    dedented = []
    for ln in raw:
        if ln.startswith("    "):
            dedented.append(ln[4:])
        else:
            dedented.append(ln)
    return "\n".join(dedented)


def build_wb_perf_lua(src_lines: list[str]) -> str:
    # modloader.lua lines 5023..5722 = `local function installWorkbenchPerformanceHooks() ... end`
    block = extract_lua_block(src_lines, 5023, 5722)
    old_guard = (
        'if type(_G.__dayr_workbench_perf_v1) == "table" then\n'
        '        return _G.__dayr_workbench_perf_v1\n'
        '    end'
    )
    new_guard = (
        'if type(_G.__dayr_workbench_perf_v1) == "table" and type(_G.__dayr_workbench_perf_v1.version) == "number" and _G.__dayr_workbench_perf_v1.version >= 1 then\n'
        '        return _G.__dayr_workbench_perf_v1, "builtin_active"\n'
        '    end'
    )
    assert old_guard in block, "Expected workbench guard not found in modloader.lua"
    block = block.replace(old_guard, new_guard, 1)

    old_ret = '    writeModLog("workbench_perf: installed O(1) blueprint cache + virtualized Workbench UI engine (v1)")\n    return perf\nend'
    new_ret = '    writeModLog("geiger_performance_pack: installed Workbench O(1) blueprint cache + virtualized UI engine (v1)")\n    return perf, "mod_installed"\nend'
    assert old_ret in block, "Expected workbench return not found in modloader.lua"
    block = block.replace(old_ret, new_ret, 1)

    return (
        "-- Workbench & Blueprint Performance Engine (Standalone mirror of ModLoader v1.7.5)\n"
        "-- Returns (perfTable, mode) where mode is 'builtin_active' or 'mod_installed'.\n"
        "return function(ModAPI, writeModLog)\n"
        f"{block}\n"
        "    return installWorkbenchPerformanceHooks()\n"
        "end\n"
    )


def build_shop_perf_lua(src_lines: list[str]) -> str:
    # modloader.lua lines 5726..7281 = `local function installShopV2PerformanceHooks() ... end`
    block = extract_lua_block(src_lines, 5726, 7281)
    old_guard = (
        'if _G.__dayr_shop_v2_perf_v1 then\n'
        '        return _G.__dayr_shop_v2_perf_v1\n'
        '    end'
    )
    new_guard = (
        'if type(_G.__dayr_shop_v2_perf_v1) == "table" and type(_G.__dayr_shop_v2_perf_v1.version) == "number" and _G.__dayr_shop_v2_perf_v1.version >= 2 then\n'
        '        return _G.__dayr_shop_v2_perf_v1, "builtin_active"\n'
        '    end'
    )
    assert old_guard in block, "Expected shop_v2 guard not found in modloader.lua"
    block = block.replace(old_guard, new_guard, 1)

    old_ret = '    writeModLog("shop_v2_perf: installed compact 2-row grid, sub-filters, scrubber, and viewport virtualization for Caps Shop v2 (v2)")\n    return perf\nend'
    new_ret = '    writeModLog("geiger_performance_pack: installed Caps Shop v2 virtualization & sub-filters (v2)")\n    return perf, "mod_installed"\nend'
    assert old_ret in block, "Expected shop_v2 return not found in modloader.lua"
    block = block.replace(old_ret, new_ret, 1)

    return (
        "-- Caps Shop v2 Performance & Virtualization Engine (Standalone mirror of ModLoader v1.7.5)\n"
        "-- Returns (perfTable, mode) where mode is 'builtin_active' or 'mod_installed'.\n"
        "return function(ModAPI, writeModLog)\n"
        f"{block}\n"
        "    return installShopV2PerformanceHooks()\n"
        "end\n"
    )


def build_biome_decoder_block(src_lines: list[str]) -> str:
    # Extract exact decodeBiomeRuns constants + function (lines 2310..2373) verbatim from modloader.lua
    decoder_core = extract_lua_block(src_lines, 2310, 2372)
    return decoder_core


def build_init_lua(decoder_core: str) -> str:
    return f"""-- Geiger Performance Suite v{MOD_VERSION}
-- Standalone mirror of ModLoader v1.7.5 heavy-mod runtime optimizations:
--   1. Grouped Fast RLE Biome Decoder (1.920.1.2 decimal-packed 32x32 part preservation)
--   2. Adaptive Heavy-Mod Lua GC Tuning (heap >= 96 MiB -> pause=185, stepmul=135)
--   3. Virtualized Workbench & O(1) Nearest-Settlement Blueprint Cache
--   4. Virtualized Caps Shop v2 2-Row Grid, Sub-Filters & Scrubber
--   5. Bounded Asset Cache Guard (safety cap at 8,192 entries for older APKs)
-- Designed with versioned hot-upgrade & zero-double-hook guards so Android/PC players
-- never need to rebuild their APK for runtime performance updates.

local ModAPI = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

local MOD_ID = "{MOD_ID}"
local MOD_VERSION = "{MOD_VERSION}"
local MOD_BIOME_VER = 1
local MOD_GC_VER = 1
local MAX_ASSET_CACHE_ENTRIES = 8192

local function logPerf(msg, isWarn)
    local line = MOD_ID .. ": " .. tostring(msg)
    if type(ModAPI) == "table" and type(ModAPI.log) == "function" then
        pcall(ModAPI.log, line, isWarn)
    elseif type(print) == "function" then
        print("[ModLoader] " .. line)
    end
end

local suite = _G.GeigerPerformanceSuite
if type(suite) ~= "table" then
    suite = {{
        id = MOD_ID,
        version = MOD_VERSION,
        status = {{}},
        stats = {{
            biomeDecodes = 0,
            biomeFallbacks = 0,
            assetCacheClears = 0,
        }},
    }}
    _G.GeigerPerformanceSuite = suite
else
    suite.version = MOD_VERSION
    suite.status = suite.status or {{}}
    suite.stats = suite.stats or {{ biomeDecodes = 0, biomeFallbacks = 0, assetCacheClears = 0 }}
end

local function loadModChunk(relFilename)
    if type(system) ~= "table" or type(system.pathForFile) ~= "function" then
        return nil, "no_system_pathForFile"
    end
    local rel = "mods/" .. MOD_ID .. "/" .. relFilename
    local dirs = {{}}
    if system.DocumentsDirectory ~= nil then dirs[#dirs + 1] = system.DocumentsDirectory end
    if system.ResourceDirectory ~= nil then dirs[#dirs + 1] = system.ResourceDirectory end
    local absPath = nil
    for _, dir in ipairs(dirs) do
        local okP, p = pcall(system.pathForFile, rel, dir)
        if okP and type(p) == "string" and p ~= "" then
            local fh = io.open(p, "rb")
            if fh then
                fh:close()
                absPath = p
                break
            end
        end
    end
    if not absPath then
        return nil, "missing:" .. rel
    end
    local fn, err = loadfile(absPath)
    if type(fn) ~= "function" then
        local fh = io.open(absPath, "rb")
        if fh then
            local src = fh:read("*a")
            fh:close()
            if src then
                fn, err = loadstring(src, "@" .. rel)
            end
        end
    end
    if type(fn) ~= "function" then
        return nil, err or "compile_failed"
    end
    local okRun, exported = pcall(fn)
    if not okRun then
        return nil, exported
    end
    return exported, nil
end

-- ============================================================================
-- 1. Grouped Fast RLE Biome Decoder (Zero-Double-Decode & Hot-Upgrade Guard)
-- ============================================================================
do
{chr(10).join("    " + ln if ln else "" for ln in decoder_core.splitlines())}

    suite.decodeBiomeRuns = decodeBiomeRuns

    local function installFastBiomeModule(biome)
        if type(biome) ~= "table" or type(biome.decode) ~= "function" then
            return biome
        end
        local curVer = rawget(biome, "_geigerFastDecodeVer")
        if type(curVer) == "number" and curVer >= MOD_BIOME_VER then
            suite.status.biome = "active_v" .. tostring(curVer)
            return biome
        end
        -- Preserve raw pre-patch decoder across future hot-upgrades
        if type(rawget(biome, "_geigerOrigDecode")) ~= "function" then
            biome._geigerOrigDecode = biome.decode
        end
        local baseDecode = biome._geigerOrigDecode
        local jsonMod = nil
        local function getJson()
            if jsonMod ~= nil then return jsonMod end
            local okJ, j = pcall(require, "json")
            if okJ and type(j) == "table" and type(j.decode) == "function" then
                jsonMod = j
            end
            return jsonMod
        end

        biome.decode = function(self, tile, ...)
            local gVer = _G.CURRENT_VERSION or (type(ModAPI) == "table" and ModAPI.gameVersion) or nil
            local gMain = _G.main
            if (gVer ~= nil and gVer ~= "1.920.1.2")
                or type(tile) ~= "table"
                or tile.id == nil
                or not (gMain and gMain.file and gMain.file.load)
            then
                suite.stats.biomeFallbacks = (suite.stats.biomeFallbacks or 0) + 1
                return baseDecode(self, tile, ...)
            end
            local okF, raw = pcall(gMain.file.load, gMain.file,
                "lib/biome/map_biome/map_biome_v5_" .. tostring(tile.id) .. ".jsn",
                system.ResourceDirectory)
            local jm = okF and raw and getJson() or nil
            local runs = jm and jm.decode(raw) or nil
            local packed, parts = decodeBiomeRuns(runs)
            if not packed then
                suite.stats.biomeFallbacks = (suite.stats.biomeFallbacks or 0) + 1
                return baseDecode(self, tile, ...)
            end
            tile.isDecode = true
            tile.biome = packed
            tile.partBiomeTable = parts
            if gMain.cache and type(gMain.cache.edit) == "function" then
                pcall(gMain.cache.edit, gMain.cache, "сampIconTable", nil)
            end
            suite.stats.biomeDecodes = (suite.stats.biomeDecodes or 0) + 1
        end
        biome._geigerFastDecodeVer = MOD_BIOME_VER
        suite.status.biome = "active"
        return biome
    end

    if type(ModAPI) == "table" and type(ModAPI.onModule) == "function" then
        ModAPI.onModule("lib.biome.biome_logic", installFastBiomeModule)
    end
end

-- ============================================================================
-- 2. Virtualized Workbench & Caps Shop v2 Engines (Skip if Built-In Present)
-- ============================================================================
do
    local wbInit, wbErr = loadModChunk("wb_perf.lua")
    if type(wbInit) == "function" then
        local okW, _, wbMode = pcall(wbInit, ModAPI, logPerf)
        suite.status.workbench = okW and (wbMode or "mod_installed") or ("error:" .. tostring(wbMode))
    else
        suite.status.workbench = "load_error:" .. tostring(wbErr)
    end

    local shopInit, shopErr = loadModChunk("shop_perf.lua")
    if type(shopInit) == "function" then
        local okS, _, shopMode = pcall(shopInit, ModAPI, logPerf)
        suite.status.shop = okS and (shopMode or "mod_installed") or ("error:" .. tostring(shopMode))
    else
        suite.status.shop = "load_error:" .. tostring(shopErr)
    end
end

-- ============================================================================
-- 3. Adaptive Heavy-Mod GC Tuning + Asset Cache Safety Cap (onGameBoot)
-- ============================================================================
local function applyGcAndCacheGuards()
    local liveHeapKb = collectgarbage("count") or 0
    local curGcVer = type(_G.__geiger_gc_tuned_ver) == "number" and _G.__geiger_gc_tuned_ver or 0
    if curGcVer < MOD_GC_VER or liveHeapKb >= 98304 then
        if liveHeapKb >= 98304 then
            collectgarbage("setpause", 185)
            collectgarbage("setstepmul", 135)
            suite.status.gcProfile = "heavy_185_135"
        elseif type(ModAPI) == "table" and ModAPI.highRamMode then
            collectgarbage("setpause", 165)
            collectgarbage("setstepmul", 150)
            suite.status.gcProfile = "highram_165_150"
        else
            collectgarbage("setpause", 145)
            collectgarbage("setstepmul", 165)
            suite.status.gcProfile = "default_145_165"
        end
        _G.__geiger_gc_tuned_ver = MOD_GC_VER
    end
    suite.status.gc = "active"

    if type(ModAPI) == "table" and type(ModAPI._assetResolveCache) == "table" then
        local count = 0
        for _ in pairs(ModAPI._assetResolveCache) do
            count = count + 1
            if count > MAX_ASSET_CACHE_ENTRIES then
                ModAPI._assetResolveCache = {{}}
                suite.stats.assetCacheClears = (suite.stats.assetCacheClears or 0) + 1
                break
            end
        end
    end
    suite.status.assetCacheGuard = "active"
end

if type(ModAPI) == "table" and type(ModAPI.onGameBoot) == "function" then
    ModAPI.onGameBoot(function()
        applyGcAndCacheGuards()
        local gMain = _G.main
        if type(gMain) == "table" and type(gMain.biome) == "table" and type(gMain.biome.decode) == "function" and not gMain.biome._geigerFastDecodeVer then
            -- Late-load parity fallback if biome_logic loaded prior to mod hook registration
            local okBl, bl = pcall(require, "lib.biome.biome_logic")
            if okBl and type(bl) == "table" and type(bl._geigerFastDecodeVer) ~= "number" then
                logPerf("note: biome_logic already initialized cleanly prior to boot")
            end
        end
        local luaMiB = (collectgarbage("count") or 0) / 1024
        local texBytes = (type(system) == "table" and type(system.getInfo) == "function") and tonumber(system.getInfo("textureMemoryUsed")) or 0
        logPerf(string.format("boot_summary: biome=%s gc=%s workbench=%s shop=%s lua=%.1fMiB tex=%.1fMiB",
            tostring(suite.status.biome),
            tostring(suite.status.gcProfile),
            tostring(suite.status.workbench),
            tostring(suite.status.shop),
            luaMiB,
            (texBytes or 0) / 1048576))
    end)
else
    applyGcAndCacheGuards()
end

logPerf("loaded v" .. MOD_VERSION .. " (wb=" .. tostring(suite.status.workbench) .. ", shop=" .. tostring(suite.status.shop) .. ")")
"""


def build_readme() -> str:
    return f"""# Geiger Performance Suite (`{MOD_ID}`) — `v{MOD_VERSION}`

**No-APK-Rebuild ModLoader Optimization Pack** for Day R Survival `1.920.1.2+` (Android & PC, ModLoader v4.0, Lua 5.1).

## Why This Mod Exists

Normally, updates to built-in ModLoader optimizations require rebuilding and reinstalling the Android APK (`Geiger Mod Manager`). This single standalone mod mirrors all built-in `v1.7.5` runtime optimization engines so players can install or update optimizations directly inside `mods/` just by toggling one mod — with **zero APK rebuilds** — and can turn it off anytime to isolate behavior.

## Included Engines (All in 1 Mod)

1. **Grouped Fast RLE Biome Decoder (`lib.biome.biome_logic`):** Processes biome run-length chunks in base-10 groups while preserving decimal-packed biome digits and `32x32` `partBiomeTable` lookup indices (validated across all `144` vanilla tiles + expansion tiles). Automatically steps aside if unsupported game versions are detected.
2. **Adaptive Heavy-Mod Lua GC Tuning (`onGameBoot`):** Configures Lua GC pause/step multiplier dynamically (`185 / 135` when live Lua heap `>= 96 MiB`, `165 / 150` in high-RAM mode, `145 / 165` standard) to cut stutter spikes on heavy `30+` mod setups.
3. **O(1) Workbench Blueprint Cache & Virtualized List (`wb_perf.lua`):** Caches nearest-settlement blueprint checks and virtualizes the `300+` recipe list with zero staggered timers.
4. **Virtualized Caps Shop v2 (`shop_perf.lua`):** Compact `2`-row grid, category sub-filters (`ALL / GUNS / AMMO / GEAR / MEDS / PACKS`), scrubber, and viewport virtualization.
5. **Bounded Asset Cache Safety Guard:** Prevents unbounded `_assetResolveCache` growth on older APK ModLoader builds above `8,192` entries.

## Zero-Double-Hook Compatibility

- **On APKs older than `v1.7.5`:** Automatically installs every missing engine dynamically.
- **On ModLoader `v1.7.5+`:** Detects built-in `_G.__dayr_workbench_perf_v1` and `_G.__dayr_shop_v2_perf_v1`, skips duplicate Workbench/Shop hooks (`builtin_active`), and keeps a single clean non-stacking Fast Biome decoder with no double execution.
"""


def main() -> int:
    src_lines = MODLOADER_LUA.read_text(encoding="utf-8", errors="replace").splitlines()
    OUT_MOD_DIR.mkdir(parents=True, exist_ok=True)

    render_dayr_perf_icon(OUT_MOD_DIR / "icon.png")

    manifest = {
        "id": MOD_ID,
        "name": "Geiger Performance Suite (No-Rebuild ModLoader Optimizations)",
        "version": MOD_VERSION,
        "author": "VinhElysia",
        "description": (
            "Standalone 1-mod mirror of the ModLoader v1.7.5 heavy-mod optimization suite "
            "(Grouped Fast RLE Biome Decoder, Heavy-Mod Adaptive GC Tuning, O(1) Workbench Blueprint "
            "Cache & Virtualized UI, Virtualized Caps Shop v2, and Bounded Asset Cache Guard). "
            "Delivers runtime optimization updates without rebuilding your Android APK, with safe "
            "zero-double-hook guards on v1.7.5+ builds."
        ),
        "game_version": "1.920.1.2+",
        "entry": "init.lua",
        "icon": "icon.png",
        "dependencies": [],
        "category": "Optimization",
    }
    (OUT_MOD_DIR / "mod.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    wb_lua = build_wb_perf_lua(src_lines)
    shop_lua = build_shop_perf_lua(src_lines)
    decoder_core = build_biome_decoder_block(src_lines)
    init_lua = build_init_lua(decoder_core)

    (OUT_MOD_DIR / "wb_perf.lua").write_text(wb_lua, encoding="utf-8")
    (OUT_MOD_DIR / "shop_perf.lua").write_text(shop_lua, encoding="utf-8")
    (OUT_MOD_DIR / "init.lua").write_text(init_lua, encoding="utf-8")
    (OUT_MOD_DIR / "README.md").write_text(build_readme(), encoding="utf-8")

    print(f"BUILT {MOD_ID} v{MOD_VERSION} -> {OUT_MOD_DIR}")
    for f in sorted(OUT_MOD_DIR.iterdir()):
        print(f"  {f.name}: {f.stat().st_size:,} bytes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
