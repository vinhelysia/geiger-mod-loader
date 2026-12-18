# Wasteland Specializations & Perk Overhaul (`wasteland_perk_overhaul` v1.2.1)

Replaces Day R Survival's RNG 5-card level-up lottery and 30-Cap paywalls with an authentic **360° Radial Hexagon Field-Atlas Specialization Matrix** covering **all 126 perks** (`90` vanilla character perks + `36` custom `wpo_*` specializations including **8 Rank-4 Keystones** and **18 linked battle perks**).

## Field Atlas in v1.2.1

- The HUD, filter buttons, Dossier and confirmation dialogs use higher-resolution text on HiDPI and 2K displays. Map labels are drawn once at the resolution needed for close inspection and keep their logical size throughout a pinch or scroll.
- **FIT** shows all four branches at 50%. Desktop zoom stops at 215%. Mobile zoom tops out between 185% and 285% depending on the available map area and display density.
- At overview scale the selected perk keeps its caption. Zoom in to reveal Tier 3 and Keystone names plus owned and ready perks first. The remaining captions fade in at close range. Stronger ink and a lighter paper overlay bring out the map colors and badge outlines.

## Key Features
- **All 126 Perks Unlockable by Lv.150**:
  - Firearms & Ballistics (`33`), Tactical Command (`28`), Survival & Medicine (`32`), and Industry & Logistics (`33`) sit on a Soviet tactical field-atlas backdrop with 4 color-coded quadrants.
  - Includes all `90` vanilla perks (restoring `scavenger`, `moonshiner`, `skillful_fingers`, `ny_speed_winter`, `thrift_*`, `lover_*`, and all `20` seasonal `hw_perk1..10` / `ny_perk1..10` perks with standard 1-point learn/refund rules) alongside `24` Pack A specializations and `12` new **Pack B** skills:
    - **Firearms**: Demolitions Sapper, Suppressive Volley, Silent Stalker.
    - **Tactics**: Shock Trooper, Juggernaut Plating, Pack Leader.
    - **Survival**: Apex Hunter, Second Wind, Night & Polar Ranger.
    - **Industry**: Assembly Line, Fuel Alchemist, Master Botanist & Distiller.
- **Hero Max Level 100 -> 150 (Prestige Tier)**:
  - Rows `101..150` extend the level curve from row 100 (`7,829,044` EXP): step `620,000` at Lv.101 rising by `10,000` per level (`1,110,000` at Lv.150, cumulative `51,079,044` EXP), with a dedicated prestige level color at Lv.101+.
  - Level-up points are spread across all `149` levels `Lv.2..150`: `2` points per level for `Lv.2..132`, `3` points per level for `Lv.133..150` = **316 total points**, matching the full rank cost of all 126 perks.
  - Idempotent save reconciliation scales legacy saves cleanly and clamps over-rank legacy entries (`thrift_*` 5 -> 3).
- **Standalone Tactical Field-Atlas UI**:
  - 100% standalone — requires **zero external UI framework dependencies** (`"dependencies": []`).
  - Weathered metallic hexagon frames over a Soviet tactical field-atlas backdrop, collapsible EN/VI `PERK DOSSIER` with a compact mobile header that keeps Effect/Requirements visible above the action buttons, **PC cursor-anchored mousewheel zoom + drag pan**, **Android 2-finger pinch-to-zoom**, and responsive desktop/tablet/phone layouts.
- **Vanilla Fixes & Cross-Mod Synergy**:
  - Fixes unreachable Lv.101 `artilleryman` (**Gunner** -> Lv.55) and Lv.88 `range_launcher` (Lv.42).
  - Tags SMGs (`PPSh`, `PPS`, `MP40`, `MP5`, `QCW`, `K-50M`, etc.) with `submachine_gun_tag` and machine guns/SMGs with `wpo_volley_tag` so SMG/volley specializations activate natively.
- **0-Cap Offline Economy, Loadouts & Safe Uninstall**:
  - **Free** single-rank refunds and respecs at Hero `Lv <= 15`, inside **Survivor Settlements**, or at an active **Camp** (`250` Black Rubles per single rank refund / `1,000` Black Rubles per tree or full respec in the field).
  - Save/swap **3 Build Loadouts** (`A / B / C`) and use 1-click **Safe Uninstall**: strips every `wpo_*` ID from `character.perkTable`, returns custom points minus reconciled early grants, clears loadouts, and clamps any `Lv.101–150` hero (`level`, `levelMax`, and `exp` at the Lv.100 threshold) back to a valid vanilla `<= Lv.100` save.
