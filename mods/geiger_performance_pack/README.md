# Geiger Performance Suite v1.3.1

Version 1.3.1 speeds up the portable Lua map decoder by reusing the current map segment across short runs. Native decoding and PC autosave acceleration remain available.

Install or update `geiger_performance_pack` from the Geiger Mod Catalog. You can also import `geiger_performance_pack.zip` as a local mod. Enable it and relaunch on PC, or use **Sync & Launch** on Android. The pack runs on Day R 1.920.1.2 with ModLoader v4.0 and uses the installed game APK.

## Included optimizations

- PC save encryption: the desktop runtime encrypts every save through a pure-Lua AES-256-CBC shim (`plugin_openssl_compat.lua`), about 4 ms per KB. On a heavy mod set the autosave is ~34 KB, so each autosave froze the game for ~140 ms. The pack swaps in a table-driven implementation that produces the same bytes (checked against the shim at load; on any mismatch or runtime error the shim stays in charge). Android uses the native OpenSSL plugin and is not touched. Disable with `_G.GEIGER_PERF_DISABLE = { aes = true }`.
- The biome decoder uses a native accelerator when the host provides it. Older builds get the optimized Lua decoder from the pack. Both preserve the game's packed biome values and first biome positions. The pack reuses a compatible decoder already installed by the loader.
- Workbench blueprint caching and list virtualization, plus Caps Shop virtualization and filters. The pack loads these Lua modules only if the loader lacks the corresponding engine.
- Adaptive Lua garbage collection settings and a boot-time check for oversized asset caches.

## Publishing updates

Make portable Lua performance changes in this folder, bump the version in `mod.json` and `init.lua`, and run `python -B scripts/build_geiger_perf_mod.py` from the repository root. Publish the generated ZIP and its catalog entry in the same commit. Existing installs pick up the new version through the mod catalog.

Update Vietnamese dictionary caching through the Vietnamese Translation mod. Native plugin changes, the Android manager and APK builder, and sync code that runs before mods load are shipped by the host application.
