# Geiger UI Framework 2.0.4 (`id: geiger_loot_ui_framework`)

Import and enable `geiger_loot_ui_framework.zip` in **Geiger Launcher** (PC) or **Geiger Mod Loader** (Android). The mod keeps ID `"geiger_loot_ui_framework"` for full compatibility with existing mods while expanding into the unified **Geiger UI Framework** for ModLoader 3.2+. Restart the game after changing enabled mods.

## 2.0.4: Greenhouse construction fix

If **Build** used to stop at **00:01** after a workbench mod was disabled, update this framework, restart the game, and load your save. On Android, sync the update before launching. No save editing or extra workbench mod is required.

Camp resource spending now skips unavailable workbenches just as the resource counter does. Their saved entries remain intact if the mod is enabled again. The original game still charges the usual power and materials.

## Features
- **Progressive Camp Base Expansion (`v2.0.0`):**
  Adds **BASE** and **ZOOM** buttons directly onto the Day R Camp toolbar (`ui_camp_navigator`), styled with vanilla parchment/leather (`bg_paper.jpg`, `button_gray2.png`, `russo_one.ttf`):
  - **Tier 0 — Standard Camp (`28 × 14`)**: 4 collision-free inner mod plots (`I1..I4`).
  - **Tier 1 — Expanded Compound (`42 × 21`)**: 16 unlocked mod plots (`I1..I4`, `W1..W4`, `E1..E4`, `N1..N2`, `S1..S2`), upgradeable with camp materials (`15` Plank, `30` Nail, `40` Scrap Metal) or free in Sandbox.
  - **Tier 2 — Fortified Base (`56 × 28`)**: 28 unlocked mod plots, upgradeable with (`12` Metal Plate, `20` Steel, `30` Screw, `8` Simple Part) or free in Sandbox.
  - Uses seamless mirrored perimeter tiles from your currently equipped camp skin (standard, premium, or seasonal) plus dynamic panning bounds and `1.0x / 0.72x / 0.52x` camera zoom.
  - Lists all modded workbenches with **GO** (pan camera to bench) and **MOVE** (re-assign live to the next open unlocked plot), saved per save slot.
- **Scrollable Loot & Peek Grids:** Clipped, scrollable 4-column location & building peek previews above Search/flashlight with bronze scrollbar track & thumb.
- **Caps Shop Auto-Reflow & Shared Localization:** `FW.computeShopStatLayout`, `FW.registerLocalization`, `FW.resolveStringRef`, and `FW.addLocationLoot`.

## For Mod Authors

Declare dependency cleanly (ID stays `geiger_loot_ui_framework` for backwards compatibility):
```json
"dependencies": [{ "id": "geiger_loot_ui_framework", "min_version": "2.0.0", "optional": true }]
```

### Registering a Modded Camp Workbench (`GeigerCampFramework.registerBench`)
```lua
local camp = _G.GeigerCampFramework or (ModAPI.getFramework and ModAPI.getFramework("geiger_camp_framework", "2.0.0"))
if camp and type(camp.registerBench) == "function" then
    camp.registerBench({
        id = "my_custom_bench",
        name = "My Custom Bench",
        preferredPlot = "W1",      -- optional plot id ("I1".."I4", "W1".."W4", etc.)
        preferredZone = "west",    -- optional zone ("west", "east", "north", "south", "far_*")
        defaultX = -4.2,           -- standalone fallback x if framework not installed
        defaultY = -2.95,          -- standalone fallback y if framework not installed
    })
end
```

When `geiger_loot_ui_framework` is enabled, `camp_framework.lua` assigns your bench a collision-free unlocked plot (honoring player moves in the Camp Expansion UI across saves).
