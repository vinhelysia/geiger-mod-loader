# Day R heavy-mod performance setup

## Perf pack 1.4.0 and World Terrain Blend 1.0.2 tuning · 18 December 2026

`geiger_performance_pack` `v1.4.0` adds stepped GC for the battle `collectgarbage("collect")` (`gc_perf.lua`), memoized map tile updates (`map_perf.lua`, key includes tile id, part, qx, qy, atlas, filter and season), a native AES-256-CBC encrypt path (`plugin.geiger_native.aes256_cbc_encrypt`, self-tested byte-identical to the shim on lengths 0/1/15/16/17 and to the shim-verified T-table path on 4096/16384; the first version tested 65536 bytes against the slow shim and cost ~210 ms of boot, now 40.7 ms in run `..205518_00a96c`) and an opt-in timing probe (`DAYR_GEIGER_PERF_PROBE=1`, `_G.GEIGER_PERF_PROBE` or `Documents/geiger_perf_probe.flag`). Kill switches via `_G.GEIGER_PERF_DISABLE`: `gc_collect`, `map_memo`, `aes`, `aes_native`. `world_terrain_blend` can be forced with `DAYR_WTB_QUALITY=high|lite|vanilla|auto` (logs `source=env`).

Measured with `tools/dayr-autotest/stress_full_pack.py --seconds 150` (35 mods, 0 unhandled, 0 diagnostic errors in every run):

| Metric | Baseline (`..181342_f5130e` / `..181715_f003b8`) | Final (`..204031_51b94f` / `..204921_5d4f24`) |
| --- | ---: | ---: |
| Median `battleMs` | 337.5 / 275.5 (mean 306.5) | 147.5 / 152.5 (mean 150.0) |
| `p95Ms` (max over battles) | 18 / 19 | 18 / 19 |
| `worstMs` (max) | 528.8 / 619.4 | 311.3 / 278.1 |
| `privateMiB` (max) | 753.1 / 736.5 | 723.0 / 723.6 |
| Save (`game.save`) | about 24-26 ms | about 5 ms (probe run `..203655_2d012c`) |
| Battle GC collect | 89-185 ms | 4 ms stepped (live) |
| Quest arrow (`getArrowDataList`) | 131.6 ms total per run, max 0.3 ms per call, 0.4 ms per frame | unchanged, per-frame memo skipped by its gate |

One extra final-configuration run (`..204338_d0b9a8`) showed `p95Ms` 24-29 from its first battle on and median `battleMs` 157.95; the next identical run returned to 17-19, so it is treated as host noise, not a regression.

WTB tiers (`..202331_1cab30` lite, `..30a4b0` vanilla, default high in the rest): each logs the requested quality; lite renders blended terrain, vanilla loads with no errors but its `03_world_hanoi.png` was covered by the daily-reward popup. Two earlier vanilla runs aborted with a harness `[Errno 22]` after the first battle.

On Android `gc_perf.lua` doubles its per-frame slice to 3 ms (`system.getInfo("platform") == "android"`), because automatic GC stays paused between slices until the deferred cycle ends; every cycle now logs `gc_collect: deferred cycle done in N frames, W ms wall, G ms GC work`. On the PC host a cycle took 57-139 frames, 0.97-2.66 s wall and 92-215 ms of GC work (run `..20261219_013840_96f4d4`). The Android path is untested on a device; the stock 1.922.3.5 XAPK `resource.car` is byte-identical to `dayr_patched.car` for `lib.battle.battle_master` and `lib.map.map`, so both hooks match there. Post-guard PC runs (`..013840_96f4d4`, `..014044_605a21`) were taken while another game used ~40% CPU; an A/B run of the pre-guard file under the same load (`..014303_6e8ed3`) landed in the same battleMs range, so those runs are not comparable to the table above.

The native AES export exists only in a locally built `pc-runtime/plugin_geiger_native.dll`; installs that use the DLL embedded in `geiger-launcher/assets` stay on the Lua T-table path until the launcher is rebuilt with the new DLL.

---

## Windows 1.922.3.5 full-pack audit and optimization · 17 December 2026

Day R `1.922.3.5` (`version_code = 9220305`) was unpacked and patched into `pc-runtime/`, updated across `Geiger-Launcher.exe` / `GeigerModManager.apk` (`v1.8.1`), `geiger_performance_pack` (`v1.3.3`), `escape_from_dayr` (`v4.4.2`), `geiger_lan_coop` (`v2.3.4`), `vietnamese_translation` (`v2.1.5`), and verified with all `34` gameplay mods plus staged `asia_world_expansion` (`35` loaded including the test probe).

### Isolated Lua 5.1 parity & benchmark deltas

| Component | Before | Updated | Allocation delta | Parity verified |
| --- | ---: | ---: | ---: | --- |
| `MODLOADER_LUA` `resolveAsset` (`v1.8.1`, 200k hits / misses / mixed) | 78.0 / 76.0 / 83.0 ms | 47.5 / 60.5 / 58.5 ms (-39.1% / -20.4% / -29.5%) | Zero extra scans on canonical paths | 800/800 path & `display.newImageRect` checks match |
| `escape_from_dayr` `12,127`-building viewport transform (`v4.4.2`, 15 wide frames) | 211.0 ms | 46.5 ms (-78.0%) | 111,377.2 -> 120.8 KiB (-99.9%) | 930/930 rows match across wide/medium/street zoom + `onTap` IDs |
| Workbench `makeSyncVisibleSlots` (`1,200` slots, 900 scrolls) | 29.5 ms | 13.0 ms (-55.9%) | O(window) row delta reconciliation | 1,097/1,097 slot & visibility checks match |
| Caps Shop v2 `syncVisibleShopCards` (`180` offers, 2,000 scrolls) | 69.5 ms | 53.0 ms (-23.7%) | 562.5 -> 0.0 KiB (-100.0%) | Exact `totalSlots`, `materializedSlots`, and `categoryWidths` match |
| `geiger_lan_coop` idle `enterFrame` (`v2.3.4`) | 1 table alloc/frame | 0 table allocs/frame | Eliminates `(ctrl.loopbackPeers or {})` while idle | Guard preserves empty-list semantics |

### Live Windows `DayR.exe` `1.922.3.5` full-pack stress results

Report: `outputs/mcp_tests/20261217_170215_asia_world_expansion_57154a/stress_report.json` (`157.15 s` active loop, `179.31 s` total, `8,840` frames, `9` completed multi-round battles including `depot_skirmish` and `factory_tagilla_squad_saiga`, `2` live battle Vietnamese reloads, `2` game saves, **`0` unhandled errors**, **`0` diagnostic errors**, **`0` crashes**):

| Destination / Scenario | Dec 10 (`1.920.1.2`) | Dec 17 (`1.922.3.5`, `v1.8.1`) | Breakdown (`biomeDecodeMs` / `battleMs` / `p95Ms` / `privateMiB`) |
| --- | ---: | ---: | --- |
| Hanoi (`night`) | 958 ms | **155.4 ms** (-83.8%) | `143.3 ms` decode / `295.8 ms` battle / `21 ms` p95 / `617.6 MiB` |
| Beijing (`urban`) | 778 ms | **72.3 ms** (-90.7%) | `63.8 ms` decode / `446.4 ms` battle / `19 ms` p95 / `649.6 MiB` |
| Da Nang (`convoy`) | 690 ms | **101.9 ms** (-85.2%) | `90.9 ms` decode / `458.9 ms` battle / `18 ms` p95 / `604.0 MiB` |
| Saigon (`reinf`, battle lang reload `297.5 ms`) | 197 ms | **24.0 ms** (-87.8%) | `16.4 ms` decode / `383.6 ms` battle / `18 ms` p95 / `664.1 MiB` |
| `depot_skirmish` | — | **46.1 ms** | `32.0 ms` decode / `296.8 ms` battle / `25 ms` p95 / `735.2 MiB` |
| `factory_tagilla_squad_saiga` | `0xFFFFFFFF` exit | **36.9 ms (PASS)** | `28.2 ms` decode / `409.4 ms` battle / `25 ms` p95 / `741.1 MiB` |
| `mutant` | — | **14.5 ms** | `5.6 ms` decode / `461.7 ms` battle / `25 ms` p95 / `690.9 MiB` |
| Warm repeat (`night` / `urban`, 2nd lang reload `330.1 ms`) | — | **20.2 ms / 27.5 ms** | `9.9 ms` / `17.0 ms` decode / `24–25 ms` p95 / `731.4–738.5 MiB` |

Live UI & biome telemetry on `1.922.3.5`: `perfBiomeStatus = "native_v2"`, `perfAesStatus = "active"`, `43/43` world decodes native with `0` fallbacks (`outputs/mcp_tests/20261217_160332` archived metrics + `20261217_160726`/`160955` unobstructed UI screenshots), and `63/63` checks passed in `tools/dayr-autotest/run_autotest.py --mod dev_mods/escape_from_dayr` (`45` live screenshots, `0` errors). All automated test runners (`run_autotest.py`, `dayr_mod_mcp`) now mute audio by default via `DAYR_TEST_MUTE=1` (`--unmute` / `DAYR_TEST_UNMUTE=1` to re-enable). Android physical device execution and macOS/Linux hosts remain unverified on hardware.

---

## Windows audit and mod update · 10 December 2026

Day R 1.920.1.2 loaded 32 installed mods plus the isolated test probe. With High RAM enabled, the loader reported 31 bytecode hits and 183.6 ms for mod discovery. The test opened inventory and the shop, decoded four map destinations and entered a night battle. The settled map and battle screenshots rendered correctly. The probe recorded zero unhandled or loader errors. It did not confirm a separate camp window.

| Change | Before | Updated | What was measured |
| --- | ---: | ---: | --- |
| Smart Navigator 1.1.4 | 726.7 ms | 268.7 ms | Median time to calculate nine walking routes in the running game, five alternating trials per version |
| Wasteland PMC Squadmate 1.1.2 | 506 ms | 113 ms | Median for 90,000 carry, search and light formula calls over seven Lua 5.1 trials with two active companions and a simulated item registry |
| Geiger Online & LAN Co-op 2.3.3 | 3 scans | 1 scan | Network adapter enumeration during initialization, verified with eight offline and simulated network configurations |

Smart Navigator groups locations into horizontal bands so each line-of-sight sample checks nearby shapes in their original priority order. The Windows comparison ran both versions with native acceleration, warmed tile data and route memoization disabled. Tiles 67, 51 and 85 had 168, 149 and 129 locations. The seven detours and two direct routes matched in mode and waypoint coordinates to 12 decimal places. The portable Lua decoder also matched all 144 installed tiles byte for byte. Tests covered 24,579 coordinate boundaries, a 1,024 × 1,024 overlay, 25,000 continuous samples and 2,400 shape edges.

Companion world bonuses now read role and level directly. The test matched 900 formula results and compared full combat stats across roles and levels. Co-op shares the startup adapter list and identity, rebuilds room codes for a saved custom port and rescans on manual refresh. Live peer connections and Android device behavior remain unverified.

The final three-second samples measured 21 ms p95 frame time on the world screen and 19 ms in battle. Launch timings and frame intervals varied across runs. These samples cannot establish a general FPS or startup improvement. The earlier long-session exit described below remains unresolved.

### Audit coverage

REA with Ghidra identified the x86 Windows executable. REA also inventoried the source XAPK. The repository CAR parser traversed all 1,207 Lua 5.1 modules and checked the relevant formula, map and biome constants. This covers the archive inventory and selected runtime behavior. Individual native functions and every game scenario were outside the verified coverage.

All 149 Lua files checked across source, development and installed mod folders compiled. One copy of each of 41 distinct mods passed validation and CAR simulation. Ten mods produced asset warnings. The three updated packages passed without warnings, and their archive hashes and installed Lua contents matched the catalog and release files.

- Windows run with High RAM enabled, including route timings and screenshots, under `outputs/mcp_tests/20261210_204305_pc_qol_72a81d/`
- Previous 32-mod comparison under `outputs/mcp_tests/20261210_204108_pc_qol_c65ac6/`
- REA executable overview `ev_17e00ec3aebb488ea498c720ea27aaad638dd3d198d9852537f042cbb218c9ba`
- REA XAPK inspection `ev_0d09da4940c1a32e849d21a00169ad306c6cc85b6cfc8a44d48ef0dba3bca027`

## Earlier 31-mod setup

Open the rebuilt workspace launcher. It reads the workspace configuration and refreshes the installed runtime on launch. The optimized loader is already compiled in `pc-runtime/Resources/modloader.lu`. [Geiger Launcher release](https://github.com/vinhelysia/geiger-mod-loader/releases/tag/v1.7.5)

New desktop configurations default to **Game archive cache** off. On the test PC that saves up to 45.5 MiB of resident CAR data, plus temporary allocation during the read. For an existing heavy mod profile, turn the cache off in Settings. Keep one version of each mod ID in the active pack, and use a fresh profile when comparing packs that add items, quests, or maps.

## What changed

- The Day R 1.920.1.2 biome decoder processes runs in groups, preserving the game's decimal-packed biome values and the first occurrence of each biome in every 32 × 32 part. Unsupported game versions and tile data that fail validation use the original decoder. The new path uses the existing active tile set and needs no extra decoded tile cache.
- Geiger now uses one mod scan and one compiler lookup to prepare a Windows launch. The index uses the cache results from that scan, and mods disabled in their manifests skip bytecode compilation.
- Vietnamese Translation tracks ten required and flag keys while building the base virtual module. It previously built a second map of every localization key. The incomplete-table recovery remains active.
- Solar2D now manages texture lifetime. The shared loader previously made an extra texture request on the draw path and could retain the first 512 images for the entire session, regardless of their decoded size and whether they were still visible.
- The asset resolver caches only registered paths, shares cache keys between slash variants, and caps the cache at 8,192 results. Re-registering a path from a different source refreshes its Documents/Resources precedence even when the relative filename is identical.
- Both modes use the existing heavy-heap GC settings when the live Lua heap is at least 96 MiB at the boot checkpoint. On smaller heaps, the optional headroom setting uses pause 165 and step multiplier 150 in place of the old High-RAM pause of 320 and multiplier of 100.
- Boot logs now record Lua heap, Solar2D texture memory, and whether the CAR is resident. The launcher reports setup errors and discards stale loader bytecode when the source changes so a missing compiler can fall back to the updated Lua source.

## Project and mod audit

| Area | Finding |
| --- | --- |
| Installed Windows runtime | Day R 1.920.1.2, ModLoader 4.0, 45.5 MiB CAR. The shipped executable is 32-bit and already has Large Address Aware enabled. Physical RAM upgrades alone cannot lift the process address-space ceiling. |
| Rust launcher and Lua loader | Existing indexed discovery, entry bytecode caches, boot timings, and virtualized Workbench and Caps Shop already address several common bottlenecks. The release launcher rebuilt successfully and all 35 library tests passed. |
| Android manager | Sync builds a manifest from relative paths, file sizes, and timestamps. Asia's file count makes cold sync and packaging a separate cost from renderer memory. The debug APK built offline with JDK 17, passed signature verification, and embeds the new loader byte-for-byte. [Android signed release](https://github.com/vinhelysia/geiger-mod-loader/releases/tag/v1.7.5) |
| Native plugin and alternate launchers | The native code includes biome decoding and route search. The Godot launcher and the Studio generators are separate build paths. The 32-bit process limit and common asset resolver are the immediate runtime constraints measured here. |
| Source, development, and installed mods | 31 repo manifests, 15 development manifests, and 31 installed manifests in active folders. The three sets contain 37 unique IDs. All 102 checked Lua files compiled, and all 37 distinct mods passed source validation and CAR simulation. The legacy installed framework was validated from a temporary copy without its generated bytecode cache. Ten mods still report asset-convention warnings. |
| Distribution | Scanned the central directories of 41 ZIPs under `mods/` and `mod_packages/`. They contain zero game archives, APKs, native libraries, or compiled Lua entries. |
| Version drift | Six installed versions lag the repo: `arsenal_9x39`, `battle_fx_overhaul`, `belaz_infinite_durability`, `combat_stims`, `relics_of_the_road`, and `wasteland_caps`. Seven dev copies also differ from current repo versions. Resolve versions on a cloned profile before using the same pack for benchmarks or distributing it. |

### Texture budgets

The last column sums `width × height × 4` for each mod's PNGs. It estimates decoded RGBA workload if every PNG were loaded together, before GPU padding, mipmaps, JPEGs, or artwork from the base game. Use it to find which content deserves a scene-specific memory test.

| Mod and source | Files | Disk MiB | PNGs | Decoded RGBA MiB |
| --- | ---: | ---: | ---: | ---: |
| Asia World Expansion, dev | 2,341 | 49.9 | 2,054 | 129.3 |
| Relics of the Road 0.2.2, repo | 55 | 37.6 | 42 | 70.7 |
| Battle Decor, repo | 110 | 19.7 | 108 | 34.9 |
| Depot Skirmish, repo | 19 | 7.9 | 17 | 15.7 |
| Escape from Day R, dev | 184 | 5.5 | 163 | 14.4 |

### Heavy-pack configuration

1. Keep `geiger_loot_ui_framework` current for loot and item mods. Pair `realistic_calibers_hardcore` with `realistic_calibers`, and `battle_prop_blend` with `battle_ground`. Older installed mods can name `dayr_loot_ui_framework`. The loader accepts that legacy dependency via the current framework. Keep one active framework provider.
2. Run Asia World Expansion and the Asia/Vietnam prototype in separate test profiles because their regional map and location data overlap. Qualify additional terrain or battle layers in their target scenes before adding them to a campaign. The test pack included the installed Battle Ground, Battle Water, Battle Prop Blend, Tactical Battlefield, and Battle FX Overhaul. Battle Decor was disabled, and the test used the smaller installed Relics of the Road 0.2.1.
3. For slow startup, compare `ready`, `boot_top`, and `bytecode_hits` after two launches of the same pack. For in-game stutter, capture frame intervals, Lua heap, texture memory, and process private bytes while repeating the same map pan, dense settlement, battle, and inventory route. Restart between packs, begin with the archive cache off, and change one mod or setting per run.
4. Prioritize repeatable in-game failures before enabling more visual layers. Use the original Asia World Expansion 1.1.0 when comparing the 31-mod results below. Asia World Expansion 1.5.0 requires two additional arsenal mods.

## Verification

- Isolated Windows boot sample (`outputs/mcp_tests/20261209_144503_asia_world_expansion_cc472a/autotest_report.json` in the test workspace). Loaded 31 gameplay mods plus the test probe, including Asia World Expansion. Mod discovery took 365.5 ms with 11 bytecode cache hits. During a 222-frame title-screen sample, p95 frame time was 17.5 ms and the worst interval was 30.9 ms. The probe reported 218.0 MiB Lua heap and 41.5 MiB engine-reported texture memory. These measurements describe this host and test scene.
- The full-pack campaign test passed map streaming across the expansion seam, 13 regional bases, a Hanoi-to-Saigon train journey, regional traders and workshops, encounter registration, and completion of the expedition quest. No Lua runtime or loader errors were reported. The screenshot rerun dismissed the Mercenary Companion dossier during scripted steps so it could not cover the map and trader views. Campaign test report (`outputs/mcp_tests/20261209_144738_asia_world_expansion_115c52/live_test_report.json` in the test workspace)
- A Lua 5.1 test of the deployed bytecode covered source precedence after re-registration, normalized path aliases, and display redirection. It verified zero extra texture loads, no cache entries for 10,000 unregistered lookups, and a bounded cache across 9,000 registered aliases.
- The archived nil `barrel` error was reproduced during a night battle by supplying an incomplete cached English localization table. The game's localization generator uses `strings.barrel.name` to construct fermentation names before post-load hooks run. Vietnamese Translation now validates the base rows and retries from the game modules when the cache is incomplete. The original condition that produced incomplete data in the archived session is unknown. Reproduction (`outputs/mcp_tests/20261209_145932_asia_world_expansion_6a1b8c/autotest_report.json` in the test workspace) · Passing regression (`outputs/mcp_tests/20261209_175823_asia_world_expansion_e73f2b/autotest_report.json` in the test workspace)
- Android device runtime, macOS, and Linux remain unverified.

### In-game loading measurements

The test runner timed the same scripted jumps with the original 31-mod lineup and the archived Asia World Expansion 1.1.0. World jump includes biome decoding, map movement, and the immediate map update. Baseline (`outputs/mcp_tests/20261209_180908_asia_world_expansion_d05362/stress_report.json` in the test workspace) · Updated runtime (`outputs/mcp_tests/20261209_181206_asia_world_expansion_a3df93/stress_report.json` in the test workspace)

| Destination | Original world jump | Updated world jump |
| --- | ---: | ---: |
| Hanoi | 958 ms | 476 ms |
| Beijing | 778 ms | 365 ms |
| Da Nang | 690 ms | 293 ms |
| Saigon | 197 ms | 44 ms |

The offline parity check compared all 144 installed game tiles and 29 expansion tiles against the original CAR decoder. Every packed biome value and first-entry index matched. The comparison passed in Lua 5.1 and went from 12.1 to 3.1 seconds across the 173 tiles. Live samples include additional engine work and vary with system load.

Mod discovery took 374 ms in the original profiled session and 331 ms in the updated session. The launcher scan improvement reduces duplicate file and compiler lookups. The discovery log measures in-game loader work after the process has started.

The median world jump over the first six matched scenarios fell from 579 ms to 268 ms. The longest observed frame interval fell from 970 ms to 494 ms. Battle launch and ordinary frame pacing still vary with the scene and system load. The longer optimized run completed 12 scripted battles with 19 player turn advances over 208 seconds. It passed the localization crash regression. DayR.exe then exited during the second Factory encounter launch with Windows process code `0xFFFFFFFF` and no captured Lua traceback. The retry exited with the same process code while finishing the convoy encounter. Windows returned no matching crash report, so the cause of these exits remains open. Longer Windows run (`outputs/mcp_tests/20261209_181206_asia_world_expansion_a3df93/stress_report.json` in the test workspace) · Combat retry (`outputs/mcp_tests/20261209_181705_asia_world_expansion_78eb75/stress_report.json` in the test workspace)

A separate run with all 31 mods passed 35 map jumps and five rounds of language switching and saving. The median map jump was 230 ms. Repeated map loading report (`outputs/mcp_tests/20261209_181905_asia_world_expansion_5d8be2/map_profile.json` in the test workspace)

In the original test workspace, run the Windows stress test with Python and `psutil` installed. It uses the local Day R harness and archived expansion package. The runner checks the exact mod IDs, stages the archived expansion, starts a fresh campaign, and keeps results under `outputs/mcp_tests`.

```powershell
python -B tools/dayr-autotest/stress_full_pack.py --seconds 720
```
