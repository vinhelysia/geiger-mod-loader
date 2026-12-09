# Geiger Performance Suite (`geiger_performance_pack`) — `v1.0.0`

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
