# Geiger UI Framework 2.2.0 (`id: geiger_loot_ui_framework`)

Import and enable `geiger_loot_ui_framework.zip` in **Geiger Launcher** (PC) or **Geiger Mod Loader** (Android). The mod keeps ID `"geiger_loot_ui_framework"` for full compatibility with existing mods while expanding into the unified **Geiger UI Framework** for ModLoader 3.2+. Restart the game after changing enabled mods.

## 2.2.0: windows for other mods (`FW.ui`)

- New `ui_kit.lua`: paper windows, buttons, item cards and scrolling grids in the look of the camp plot manager.
- Grids scroll by drag, bar or mouse wheel, draw rows only when they come near, and keep their place when a window is redrawn.
- While a kit window is open, the wheel does not zoom the map behind it.
- Nothing changes for mods that already use the framework.

## 2.1.1: Android touch fix, full-size camp, free Crack and read slots

- **One finger pans, two fingers zoom.** The vanilla camp touch listener is now the single owner of both gestures. Every contact holds its own touch focus, contacts silent for `600 ms` are dropped, and a pinch needs two live fingers. A one-finger drag never changes zoom.
- **Camp opens at `1.0x`** on the camp core (clamped to the screen's zoom bounds, maximum `1.35x`-`1.5x`), so benches are their vanilla size.
- **Sharper ground.** `camp_skin1` draws four `2048x1024` tiles (`bg/camp_ground_*.jpg`), cut from one `4096x2048` painting quilted from the original backdrop. Nothing is mirrored. The four textures take about `32 MB`.
- **Crack and read** (`safe_bench`): `6` concurrent slots, no paid-slot tile. Owners of the vanilla collection keep its extra slot and time bonus. Items queued stay in the save if the mod is removed.

## 2.1.0: Pure-native Camp screen, seamless ground, auto-tier

- **Zero extra HUD buttons.** The Camp screen stays pure vanilla Day R — no floating `BASE` / `ZOOM` toolbar, no extra overlay buttons. The old `showCampToolbar` API remains as a no-op so older add-ons keep working.
- **Seamless camp ground.** On `camp_skin1`, the clearing renders the bundled `2048x1024` seamless backdrop across the full `56 x 28` footprint and hides the darkened vanilla `camp_land1..4.jpg` tiles plus border props. Other camp skins are extended with mirrored ground tiles and a warm-dirt seam veil instead of a black void.
- **Live auto-tier sizing.** The effective base tier follows the number of active modded workbenches: `1–4` stays at Tier 0 (`36 x 18`), `5–16` unlocks Tier 1 (`46 x 23`), `17+` unlocks Tier 2 (`56 x 28`). Zero modded benches leaves the vanilla `28 x 14` camp and its bounds untouched.
- **Invisible gesture zoom.** Two-finger pinch-to-zoom (focal-anchored, per-contact focus ownership) and mouse-wheel zoom over the Camp screen. Both coexist with the vanilla one-finger drag pan and bench taps; pinch never fires a bench tap, and wheel zoom is ignored while a camp modal is open.
- **Plot manager modal.** `CF.openManager()` (also available from `GeigerCampFramework.openManager()`) opens a parchment/leather panel built from vanilla chrome (`bg_paper.jpg`, `edge_leather.png`, `leather_corner.png`, `name_bg.png`, `shop_button2.png`, `button_gray2.png`) and vanilla sounds. It shows a 56 x 28 top-down plot map with tier borders, muted vanilla bench markers, and 28 color-coded plots (free / occupied-selected / occupied-other / locked). Tap a free plot to move the selected modded bench there; `GO` focuses the camera on it. Text uses HiDPI oversampling and fits every layout (desktop, 2K landscape, 2K portrait), in English or Vietnamese following the game language setting.
- **Collision-safe bench layout.** Registered mods keep `>= 3.4u` spacing from all ten vanilla benches, the survivor exclusion circle, and every other modded bench, inside the tier buildable bounds. Arms / firearms / gunsmith / ammo benches group West and North-West; crafting and other benches balance across East, South, and North. Player moves are remembered per save slot.
- **Greenhouse construction fix (2.0.4).** Camp resource spending skips unavailable workbenches just as the resource counter does, so Build no longer stalls on a disabled workbench mod.

## Tiers and plots

| Tier | Size | Unlocked plots | Notes |
| --- | --- | --- | --- |
| Tier 0 | `36 x 18` | 4 (`I1..I4`) | Auto at 1–4 modded benches; buildable perimeter cue (ochre dashed line + soft dimming) |
| Tier 1 | `46 x 23` | 16 (`I1..I4`, `W1..W4`, `E1..E4`, `N1..N2`, `S1..S2`) | Auto at 5–16 modded benches; manual cost `15` Plank, `30` Nail, `40` Scrap Metal |
| Tier 2 | `56 x 28` | 28 (`+ FW1..FW4`, `FE1..FE4`, `FN1..FN2`, `FS1..FS2`) | Auto at 17+ modded benches; manual cost `12` Metal Plate, `20` Steel, `30` Screw, `8` Simple Part |

Manual expansion APIs (`CF.expandFree`, `CF.expandWithCost`, `CF.setTier`) still work and raise the tier floor; the effective tier is the higher of manual and auto tier.

## Public API

- `_G.GeigerUIFramework` / `_G.GeigerCampFramework` and ModLoader provides `geiger_camp_framework` + `geiger_ui_framework`.
- Camp: `registerBench`, `assignBenchCoords`, `listModdedBenches`, `moveBench`, `cycleNextPlot`, `setTier`, `expandFree`, `expandWithCost`, `openManager`, `showCampToolbar` (no-op), `hideCampToolbar`, `TIERS`, `PLOTS`.
- Loot/shop/localization: `FW.registerLocalization`, `FW.resolveStringRef`, `FW.addLocationLoot`, `FW.computeShopStatLayout`, `hookCampResourceSpend`.

## For Mod Authors

Declare dependency cleanly (ID stays `geiger_loot_ui_framework` for backwards compatibility):
```json
"dependencies": [{ "id": "geiger_loot_ui_framework", "min_version": "2.1.0", "optional": true }]
```

### Drawing a window with the kit (`geiger_ui_kit`)

```lua
local ui = ModAPI.getFramework("geiger_ui_kit", "2.2.0")
local win = ui.open({ id = "my_window", w = 860, h = 560, title = "Supplies", line = "What is left", onClose = function() end })
local b, U = win.body, win.U -- the free area in pixels; one unit is 1/720 of the short screen side
ui.text(win, "Pick one", b.x, b.y + 10 * U, 18, { max = b.w })
ui.grid(win, { key = "items", x = b.x, y = b.y + 30 * U, w = b.w, h = b.h - 100 * U, count = #items, cols = 6, cellH = 110 * U,
    draw = function(parent, i, cx, cy, w, h)
        ui.card(win, { parent = parent, cx = cx, cy = cy, w = w, h = h, image = items[i].image, name = items[i].name, qty = "x3" })
    end,
    onTap = function(i) choose(items[i]) end })
ui.button(win, b.x + b.w / 2, b.y + b.h - 28 * U, 300 * U, 52 * U, "TAKE", "green", function() ui.close(win) end)
```

Positions and sizes are pixels, font sizes are units. Opening the same `id` again redraws the window in place. Also there: `ui.layer(id)` for a strip without a frame,
`ui.section`, `ui.box`, `ui.image`, `ui.isOpen(id)`, `ui.metrics()`, `ui.font("title" | "mono" | "body")`, `ui.COLORS` and `ui.setWheel(id, fn)` for a mod's own wheel use while no window is open.

### Registering a Modded Camp Workbench (`GeigerCampFramework.registerBench`)
```lua
local camp = _G.GeigerCampFramework or (ModAPI.getFramework and ModAPI.getFramework("geiger_camp_framework", "2.1.0"))
if camp and type(camp.registerBench) == "function" then
    camp.registerBench({
        id = "my_custom_bench",
        name = "My Custom Bench",
        preferredPlot = "I1",      -- optional plot id ("I1".."I4", "W1".."W4", etc.)
        preferredZone = "west",    -- optional zone ("west", "east", "north", "south", "far_*")
        defaultX = -4.2,           -- standalone fallback x if framework not installed
        defaultY = -2.95,          -- standalone fallback y if framework not installed
    })
end
```

When `geiger_loot_ui_framework` is enabled, `camp_framework.lua` assigns your bench a collision-free unlocked plot. Preferred plots and zones are honored when free; arms benches stay in West/North-West, and player moves through the plot manager are pinned per save slot.
