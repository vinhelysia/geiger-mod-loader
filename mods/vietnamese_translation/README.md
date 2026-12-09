# Vietnamese Translation (`vietnamese_translation`) — 100% Complete (`v2.1.3`)

100% clean-room Vietnamese translation mod for **`1.920.1.2+`** (Windows, Android, macOS, and Linux, ModLoader v4.0), covering **all `19,830` vanilla strings**, **all `570` companion-mod strings**, and **native Vietnam Flag integration** in Day R's Language Settings.

## Features
- **Native Vietnam Flag in Game Settings (`vi` / `Tiếng Việt`)**: Adds a clean-room `128x128` Vietnam flag (`image/lang/vi.png`) directly into Day R's Main Menu Settings, In-Game Pause Settings, and `language_dialog` flag grid (`5x3` layout) while keeping genuine English (`en`) and all other base languages 100% intact, with instant live language switching and no restart required.
- **Full Vietnamese Diacritic Font Patch**: Redirects `russo_one` / `otomanopee` to `freemono_bold.ttf` (74/74 Vietnamese glyphs covered) whenever `Tiếng Việt` (`vi`) is active so `ă â đ ê ô ơ ư` and all tone marks render cleanly.
- **100% Vanilla Coverage** (`translations/`):
  - `01_menus_ui_core.json`: Menus, buttons, categories, dialogs, tutorials, loading tips, and core HUD/combat UI.
  - `02_survival_world.json` + `05_survival_perks_extra.json`: 100% of diseases, weather, biomes, perks, effects, enemies, world events, and companion commands.
  - `03_items_core.json` + `06_items_full.json`: 100% of weapons, ammo, armor, vests, backpacks, gas masks, camp buildings, tools, medicine, food, drinks, materials, collectibles, and vehicles.
  - `07_misc_ui_full.json`: 100% of remaining HUD, shop, clan, settlement, and system messages.
  - `08_cities_locations.json`: 100% of cities, towns, POIs, bases, and building names (`2,343` keys).
  - `09_quests_npcs.json`: 100% of quests, settlements, and NPC dialogue (`1,723` keys).
  - `10_story.json`: 100% of main story chapters (`1,156` keys).
  - `11_random_events_a.json`, `12_random_events_b.json`, `13_random_events_c.json`: 100% of random wasteland events (`6,476` keys).
- **100% Companion Mod Coverage** (`04_other_mods.json` — `570` unique keys across all published companion mods):
  - `realistic_calibers`
  - `realistic_calibers_hardcore`
  - `ak50_m21`
  - `arsenal_9x39`
  - `ash12_127x55`
  - `combat_stims`
  - `factory_tagilla_raid`
  - `nato_us_arsenal`
  - `relics_of_the_road`
  - `ru_civilian_arsenal`
  - `geiger_lan_coop` (automatically switches all LAN UI, HUD pills, and Main Menu buttons to Tiếng Việt when `vi` is selected)
  - `mercenary_companion` (automatically switches the Wasteland PMC Squadmate Dossier, Company Casualty Fine screens, Settlement Recruit board, and HUD pill to Tiếng Việt when `vi` is selected)
- **Game Language Setting**: Tap the **Vietnam Flag (`Tiếng Việt`)** in Day R's Main Menu or In-Game Settings (`vi` is selected automatically on first install; tap the English or Russian flag anytime to switch live without restarting).

## Verification Tooling
Run from the repository root (`geiger_mod_catalog` / `ModAPI` localization linter):
- Verifies all `20,413` keys across `translations/*.json` load cleanly with UTF-8 diacritics.

## Changelog
- **v2.1.3** recovers incomplete localization data during a live language switch and avoids building a duplicate index of the translation keys.
- **v2.1.2**: Lazy-loaded translation packs only when the active language is `"vi"` (deferring all ~20,400 strings when running in English/other languages while preserving `"Tiếng Việt"` in the language list and all companion-mod VI strings), cached the active-language check, and added a zero-allocation pass-through fast path in `display.newText`.
