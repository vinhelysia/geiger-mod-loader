# Vietnam Z111 & Resistance Arsenal (`v1.1.0`)

Adds 6 authentic Vietnamese resistance and Z111 Factory firearms (K-50M, SN-9P, STV-022, STV-215, STV-380, SBT-12M7) with custom hand-painted icons, white HUD combat silhouettes, Escape from Tarkov gunshot & magazine audio, 1-tap Dual-Ammo switching (EN/VI/RU), Workbench recipes, and seamless realistic_calibers + realistic_calibers_hardcore + asia_world_expansion compatibility.

## Firearms Included (6)

| ID | Name (EN / VI) | Primary Caliber | AP | Damage × Shots | Range | Bench |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `vn_k50m` | **K-50M Submachine Gun** / *Tiểu liên K-50M* | `tt_ammo` | 1 AP | 155–205 ×3 | R3 | L2 |
| `vn_sn9p` | **SN-9P Tactical SMG (Z111)** / *Tiểu liên SN-9P (Z111)* | `ammo_9x19_nato` | 1 AP | 255–325 ×3 | R4 | L3 |
| `vn_stv022` | **STV-022 Compact Carbine** / *Súng trường STV-022* | `ammo_762x39` | 1 AP | 295–375 ×2 | R4 | L3 |
| `vn_stv215` | **STV-215 Tactical Carbine** / *Súng trường STV-215* | `ammo_762x39` | 2 AP | 510–640 ×3 | R5 | L3 |
| `vn_stv380` | **STV-380 Service Rifle** / *Súng trường tấn công STV-380* | `ammo_762x39` | 2 AP | 635–795 ×4 | R6 | L4 |
| `vn_sbt12m7` | **SBT-12M7 Anti-Materiel Rifle** / *Súng bắn tỉa hạng nặng SBT-12M7* | `ammo_127x108` | 2 AP | 940–1180 ×1 | R8 | L5 |

## Shared Calibers (Idempotent with `realistic_calibers`)

- `ammo_762x39` + `shell_762x39`
- `ammo_127x108` + `shell_127x108`
- `ammo_9x19_nato` + `shell_9x19_nato`

## Dual-Ammo Switching (EN / VI / RU)

All modern-caliber firearms include a 1-tap durability-preserving ammo switch button inside inventory item info (`Realistic Caliber` <-> `Vanilla Soviet Surplus`).

## Standalone & Asia Modpack Compatibility

- **Standalone:** Load by itself on Day R Survival `1.920.1.2+` (stocks high-tier vanilla eastern traders and loot).
- **Modpack:** Required dependency of `asia_world_expansion` (`v1.6.0+`), which automatically delegates regional distribution to real-world Vietnam/China survivor bases, military buildings, bandit drops, and quest milestones. Compatible with `realistic_calibers` (`v1.1.0`) and `realistic_calibers_hardcore` (`v1.1.0`).
