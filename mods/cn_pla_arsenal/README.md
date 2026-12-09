# China PLA & Norinco 5.8x42mm Arsenal (`v1.1.0`)

Adds 7 iconic Chinese PLA & Norinco firearms (QSZ-92 5.8mm, QCW-05 Suppressed SMG, Type 81-1, QBZ-95-1, EFT 3D QBZ-191, QBU-88 DMR, QJB-95-1 LMG) chambered in 5.8x42mm DBP87 and 7.62x39mm with Escape from Tarkov 3D QBZ-191 artwork, Tarkov gunshot & bolt audio, 1-tap Dual-Ammo switching, Workbench crafting, and seamless realistic_calibers + realistic_calibers_hardcore + asia_world_expansion integration.

## Firearms Included (7)

| ID | Name (EN / VI) | Primary Caliber | AP | Damage × Shots | Range | Bench |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `cn_qsz92` | **QSZ-92 (5.8mm) Service Pistol** / *Súng ngắn QSZ-92 (5.8mm)* | `ammo_58x42` | 1 AP | 235–295 ×2 | R3 | L2 |
| `cn_qcw05` | **QCW-05 Suppressed Bullpup SMG** / *Tiểu liên giảm thanh QCW-05* | `ammo_58x42` | 1 AP | 310–390 ×4 | R4 | L3 |
| `cn_type81` | **Type 81-1 Assault Rifle** / *Súng trường tấn công Kiểu 81-1* | `ammo_762x39` | 2 AP | 500–625 ×3 | R5 | L3 |
| `cn_qbz95` | **QBZ-95-1 Bullpup Rifle** / *Súng trường tấn công QBZ-95-1* | `ammo_58x42` | 2 AP | 600–750 ×4 | R6 | L4 |
| `cn_qbz191` | **QBZ-191 Modern Rifle** / *Súng trường tấn công QBZ-191* | `ammo_58x42` | 2 AP | 660–825 ×4 | R6 | L4 |
| `cn_qbu88` | **QBU-88 Bullpup Marksman Rifle** / *Súng bắn tỉa QBU-88 (5.8mm)* | `ammo_58x42` | 1 AP | 355–445 ×2 | R7 | L4 |
| `cn_qjb95` | **QJB-95-1 Squad Machine Gun** / *Trung liên QJB-95-1 (5.8mm)* | `ammo_58x42` | 3 AP | 1090–1360 ×6 | R6 | L5 |

## Shared Calibers (Idempotent with `realistic_calibers`)

- `ammo_58x42` + `shell_58x42`
- `ammo_762x39` + `shell_762x39`

## Dual-Ammo Switching (EN / VI / RU)

All modern-caliber firearms include a 1-tap durability-preserving ammo switch button inside inventory item info (`Realistic Caliber` <-> `Vanilla Soviet Surplus`).

## Standalone & Asia Modpack Compatibility

- **Standalone:** Load by itself on Day R Survival `1.920.1.2+` (stocks high-tier vanilla eastern traders and loot).
- **Modpack:** Required dependency of `asia_world_expansion` (`v1.6.0+`), which automatically delegates regional distribution to real-world Vietnam/China survivor bases, military buildings, bandit drops, and quest milestones. Compatible with `realistic_calibers` (`v1.1.0`) and `realistic_calibers_hardcore` (`v1.1.0`).
