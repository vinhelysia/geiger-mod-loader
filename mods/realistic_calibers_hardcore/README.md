# Realistic Calibers: Hardcore Ammo Tiers & Ballistics (`realistic_calibers_hardcore` v1.0.0)

CurseForge-style hardcore ballistics & tiered ammunition add-on for **`realistic_calibers` (`>= 1.0.0`)** on **`1.920.1.2+`** (**Windows PC** & **Geiger Offline**, `ModLoader v4.0` / Lua 5.1).

## Core Features

1. **Authentic Real-World Tiered Ammunition (Zero Fictional Loads)**
   - **Low Tier (`Flesh / Expanding` — `HP`, `JHP`, `SP`, `RIP`, `Warmageddon`, `TAC-X`, `PS12A`, `Lead`)**: `1.35x–1.65x` unarmored flesh lethality and high bleed chance against mutants, animals, and unarmored enemies, but stops cold against ballistic armor plates.
   - **Mid Tier (`Service Ball / FMJ` — `FMJ`, `PS`, `M882`, `M855`, `M80`, `LPS`, `SP-5`, `M33`)**: Balanced baseline damage and GOST Class 2–4 armor penetration.
   - **High Tier (`Armor-Piercing` — `PBM`, `7N31`, `SS190`, `AP-M`, `7N40/BS`, `M995`, `DVC12`, `BP/MAI AP`, `SP-6`, `M61`, `7N37`, `PS12B`, `.338 AP`, `M903 SLAP`, `B-32 API`)**: Over-penetrates unarmored flesh (`0.82x–0.92x`), increases barrel wear (`1.25x–1.45x`), and punches straight through GOST Class 4–6 heavy armor (`45%–80%` direct HP bypass even against `4,000+` armor raiders).
   - **Strict Real-Life Research**: Calibers without real-world military AP rounds (`.22 LR`, `7.62x38mmR Nagant`, `7.63x25mm Mauser`, `.32 ACP`, `.357 Magnum`, `.50 AE`, `10.75x58mmR Berdan`, `4.73x33mm Caseless`) cap at their true historical tiers; military-only anti-materiel/service calibers (`5.8x42mm`, `12.7x108mm`, `4.73x33mm`) omit fictional civilian hollow-points.

2. **Diverse Tactical Shotgun & Launcher Munitions**
   - **`12x70mm` (6 Tactical Shells)**: `8.5mm Magnum Buckshot` (Cone AoE), `RIP Expanding Slug` (`1.65x` flesh + cripple), `Flechette` (`2.25x` armor plate shredder + multi-bleed), `Poleva-6u Hunting Slug` (range `4` mid-tier slug), `AP-20 Sabot Slug` (Class 4 AP slug), and `Dragon's Breath` (zirconium incendiary fire cone + panic).
   - **`23x75mmR` KS-23 (3 Tactical Shells)**: `Shrapnel-25` (heavy buckshot cone), `Barrikada` (solid steel Class-5 slug + cover destruction), and `Zvezda` (Spetsnaz flashbang stun cone).
   - **`40x46mm` Grenade (3 Tactical Rounds)**: `M406 HE Frag`, `M433 HEDP` (shaped-charge armor/cover breaker), and `M576 MP-APERS` (40mm close-defense buckshot canister).

3. **GOST Class 1–6 Penetration Engine & Smart Visibility**
   - Maps all vanilla and modded armors and enemy armor pools (`0` to `4,300+`) onto **GOST Classes 0–6**, replacing vanilla bullet-sponge armor bars with real penetration, blunt-stop deflection, plate shredding, and over-penetration physics.
   - **Universal Inventory + `1-AP` In-Battle Ammo Switcher**: Cycle compatible ammo tiers on any vanilla, seasonal, or modded firearm from its inventory card or directly inside combat via the **`[AMMO]`** HUD plate (`1 AP` tactical reload).
   - **Dynamic Visibility Sync**: Automatically hides all tiers of any caliber that has no active firearm using it, while staying 100% save-safe.
