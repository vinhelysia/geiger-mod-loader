# Wasteland Specializations & Perk Overhaul (`wasteland_perk_overhaul` v1.0.1)

**1.0.1:** The native Character menu now opens the redesigned Skills screen. This update fixes offset taps, two-finger zoom and touches that previously reached the game behind the skill tree on Xiaomi. Existing perks, saves and reset pricing are unchanged.

Replaces Day R Survival's RNG 5-card level-up lottery and 30-Cap paywalls with an authentic **360° Radial Hexagon-Box Specialization Matrix** covering **all 114 perks** (`90` vanilla character perks + `24` custom `wpo_*` specializations including **8 Rank-4 Keystones**).

## Key Features
- **All 114 Perks Unlockable**:
  - Includes all `90` vanilla perks (restoring `scavenger`, `moonshiner`, `skillful_fingers`, `ny_speed_winter`, `thrift_*`, `lover_*`, and all `20` seasonal `hw_perk1..10` / `ny_perk1..10` perks with standard 1-point learn/refund rules) alongside `24` custom `wpo_*` specializations across 4 color-coded branches (**Firearms & Ballistics**, **Tactical Command**, **Survival & Medicine**, **Industry & Logistics**).
- **Levels 2–100 = 284 Perk Points**:
  - Scales Lv.2–100 level-up rewards (`2` pts/level early, `3` pts/level from Lv.15 onward = `284` total points) so reaching Level 100 unlocks and maxes **100%** of all 114 perks.
  - Idempotent save reconciliation automatically grants missing scaled points on existing saves and clamps over-rank legacy entries (`thrift_*` 5 -> 3) cleanly.
- **Standalone Day R Parchment & Hexagon UI**:
  - 100% standalone — requires **zero external UI framework dependencies** (`"dependencies": []`).
  - Built with weathered metallic hexagon frames (`wpo_hex_core.png`, `wpo_hex_t1..4.png`) over Day R's native kraft parchment and stitched leather aesthetic (`ZERO` circular medals), featuring a collapsible EN/VI `PERK DOSSIER`, **PC cursor-anchored mousewheel zoom + drag pan**, **Android 2-finger pinch-to-zoom**, and responsive desktop/tablet/phone layouts.
- **Vanilla Fixes & Cross-Mod Synergy**:
  - Fixes unreachable Lv.101 `artilleryman` (**Gunner** -> Lv.55) and Lv.88 `range_launcher` (Lv.42).
  - Tags SMGs (`PPSh`, `PPS`, `MP40`, `MP5`, `QCW`, `K-50M`, etc.) with `submachine_gun_tag` so both **SMG Specialist** and `tactical_battlefield` suppression activate natively.
- **0-Cap Offline Economy, Loadouts & Safe Uninstall**:
  - **Free** single-rank refunds and respecs at Hero `Lv <= 15`, inside **Survivor Settlements**, or at an active **Camp** (`250` Black Rubles per single rank refund / `1,000` Black Rubles per tree or full respec in the field).
  - Save/swap **3 Build Loadouts** (`A / B / C`) and use 1-click **Safe Uninstall** to strip all `wpo_*` IDs cleanly from `character.perkTable` before disabling the mod.
