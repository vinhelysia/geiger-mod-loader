# Realistic Caliber Overhaul (`realistic_calibers` v1.0.0)

Cross-platform real-world ammunition overhaul and dynamic caliber compatibility layer for **`1.920.1.2+`** on **Windows PC** and **Geiger Offline** (`ModLoader v4.0` / Lua 5.1).

## Core Features

1. **100% Real-World Vanilla & Event Firearm Calibers**
   - **9x18mm Makarov** (`pm_ammo` / `pm_shell`): Makarov PM (`pm`, `pm_bronze`, `pm_award`, `pm_dual`, `pm_broken`), PB Silenced (`pb`, `pb_dual`), Stechkin APS (`aps`, `aps_dual`, `aps_broken`), OTs-02 Kiparis (`emba_pp`), PP-19 Bizon (`hf26_ar`).
   - **7.62x25mm Tokarev** (`tt_ammo` / `tt_shell`): TT-33 (`tt`, `tt_dual`, `tt_broken`), PPS-43 (`pps`, `pps_broken`, `fwl26_pps`), PPSh-41 (`ppsh`, `ppsh_broken`).
   - **7.62x38mmR Nagant** (`nagant_ammo` / `nagant_shell`): Nagant M1895 (`nagant`, `nagant_award`, `nagant_dual`, `nagant_broken`), Nagant Carbine (`revolver_rifle`).
   - **7.63x25mm Mauser** (`ammo_763x25_mauser` / `shell_763x25_mauser`): Mauser C96 (`mauser`, `mauser_dual`, `ch26_pistol`).
   - **.32 ACP / 7.65x17mmSR** (`ammo_32_acp` / `shell_32_acp`): Škorpion vz. 61 (`scorpion_pistol`, `scorpion_pistol_dual`), Type 64 (`ch_pistol`).
   - **9x19mm Parabellum** (`ammo_9x19_nato` / `shell_9x19_nato`): MP 40 (`mp40`), Mini-Uzi (`smug_pistol`, `smug_pistol_dual`), TEC-9 (`fwl26_smg`, `fwl26_smg_2`), plus Beretta M9, MP5A3, Saiga-9, STM-9.
   - **.50 Action Express** (`ammo_50_ae` / `shell_50_ae`): Desert Eagle & Magnum Gold (`desert_eagle`, `desert_eagle_dual`, `desert_eagle_gold`, `desert_eagle_gold_dual`, `desert_eagle_gold_broken`, `smug26_pistol`).
   - **12.7x55mm STs-130 (PS12B)** (`ammo_127x55_ps12b` / `shell_127x55`): Armorpiercer RSh-12 (`armorpiercer`, `armorpiercer_dual`), plus ASh-12 & RSh-12.
   - **12x70mm Buckshot** (`shotgun_ammo` / `shotgun_shell`): IZH-18, TOZ-34, TOZ-87, MTs-255, Saiga-12, Pepperbox, Jackhammer, SPAS-12, QBS-09, Striker-12, M1887.
   - **23x75mmR (4-Gauge)** (`ammo_23x75r` / `shell_23x75r`): KS-23 (`ks23`).
   - **5.45x39mm PS** (`ak74_ammo` / `ak74_shell`): AK-74 (`ak74_single`, `ak74_broken`), AKS-74U (`aks74u`, `aks74u_broken`, `jack_aksu`), AN-94 (`abakan`), RPK-74 (`rpk74`, `rpk74_broken`), Vector-A (`emba_ar`).
   - **7.62x39mm PS (M43)** (`ammo_762x39` / `shell_762x39`): AKM (`akm`, `jack26_ar`), AKMS (`akms`), Golden AK-47 (`ak47_gold`), SKS (`hf26_rifle`, `crvn26_sniper`), RPK (`jack26_mg`).
   - **9x39mm SP-6** (`ammo_9x39` / `shell_9x39`): VSS Vintorez (`vss`, `fwl26_vss`), plus AS Val, AS VAL MOD.4, SR-3M Vikhr, 9A-91, VSK-94.
   - **7.62x54mmR LPS** (`mosin_ammo` / `mosin_shell`): Mosin-Nagant, SVT-40, SVD, SVU, SVK, DP-27, Maxim, RP-46, PKM, GShG-7.62.
   - **10.75x58mmR Berdan** (`ammo_1075x58r` / `shell_1075x58r`): Berdan II M1870 (`berdan`).

2. **Seamless Multi-Mod Unification (31 Calibers)**
   - Shares exact item and shell IDs with `nato_us_arsenal`, `ru_civilian_arsenal`, `arsenal_9x39`, `ash12_127x55`, `ak50_m21`, and total-conversion packs (`.45 ACP`, `.357 Magnum`, `5.7x28mm`, `12G Slug`, `5.56x45mm`, `7.62x51mm`, `.50 BMG`, `40x46mm HE`, `5.45 7N40`, `7.62 MAI AP`, `.366 TKM`, `5.8x42mm`, `12.7x108mm`, `.338 Lapua Magnum`, `.22 LR`, `4.73x33mm Caseless`).

3. **Dynamic Caliber Visibility Engine**
   - Any caliber without an active firearm using it (across standard guns, enabled weapon mods, or seasonal guns owned in the player's save) is **temporarily hidden** (`isHideUI = true`, `recipe.notVisible = true`, excluded from Workbench, Loot, Lootboxes, Traders, Caps Shop, and Item Spawner) while staying registered in `itemlist` so saves never break.
   - Enabling a weapon mod or acquiring a matching gun automatically reveals that caliber everywhere.
