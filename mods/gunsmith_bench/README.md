# Gunsmith Bench (`gunsmith_bench` v0.4.0)

Clean dovetail attachment customization mod for Day R Survival `1.920.1.2+` (PC & Android via ModLoader v4.0), featuring custom hand-matched `170x167` RGBA item/build icons and suppressed EFT weapon audio.

## Supported Rifles & Attachments
Supports **AKM** (`akm`) and **AK-74** (`ak74_single`) with 3 Russian dovetail/muzzle attachments:
- **OKP-7 Reflex Sight** (`gsp_okp7`) — +accuracy, slight handling bonus
- **PBS-1 Suppressor** (`gsp_pbs1`) — suppressed gunshot SFX (`sounds/gs_sup_ar.ogg`) and damped muzzle flash
- **PSO-1M2 4x24 Scope** (`gsp_pso1`) — +range and high-precision bonus (mutually exclusive with OKP-7 on the side dovetail rail)

Each rifle supports **6 states** (stock + all 5 valid combinations: `OKP-7`, `PSO-1`, `PBS-1`, `PBS-1 + OKP-7`, `PBS-1 + PSO-1`), backed by pre-rendered `assets/builds/<rifle>_<combo>.png` inventory icons.

## Companion Workbench Mod
Attachment parts (`gsp_okp7`, `gsp_pbs1`, `gsp_pso1`) can be crafted cleanly on the separate **Firearms & Ammunition Workbenches** mod (`firearms_workbenches`), while `gunsmith_bench` provides the standalone camp bench attachment UI (`gs_ui.lua`) and live stat/audio swapping (`gs_data.lua`, `gs_bench.lua`).
