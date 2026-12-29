# BelAZ-A75 "Burevestnik" Nuclear Skyship (`belaz_nuclear_skyship` v1.0.0)

Turns the iconic BelAZ nuclear dump truck into a colossal **flying nuclear skyship** — without modifying or breaking the vanilla `belaz` (100% compatible with `belaz_infinite_durability` and existing saves).

## Stats
- **True All-Terrain Flight** (`isFlyingTransport = true`, `0` penalty across water, oceans, mountains, forests, swamps, wasteland, coast)
- **Speed**: `180 km/h` (3.6x faster than vanilla BelAZ)
- **Cargo Capacity**: `500 tonnes` (`500,000,000 g`)
- **Fuel**: **None** (self-sustaining Cherenkov nuclear core)
- **Durability**: **Unbreakable** (uses `vehicle` template with no depreciation or breakdown)
- **Radiation Shielding**: `+10` passive resistance while equipped
- **Overworld Sprite**: Custom animated 96-frame `2040x2040` floating skyship sprite sheet with hover bob and pulsing cyan Cherenkov glow

---

## Path 1: Try-Hard Endgame Questline — *Project "Burevestnik"*
1. Complete the vanilla BelAZ quest (**Moving Town**) in Irkutsk (`npcKeyTable.belaz >= 3`).
2. **Project Burevestnik** automatically unlocks in your Quest Journal — visit **Chief Designer Korolev** at **Irkutsk Base**.
3. Raid three endgame landmarks across the wasteland (bring heavy firepower and your BelAZ — the prototypes weigh **60 tonnes** combined!):
   - **Krasnoyarsk-26 Vault** (`reactor_rad_bears`) → **RBMK-M Compact Core** (15t)
   - **Baikonur Launch Bunker** (`bandit_hell`) → **VTOL Ion-Turbine Thrusters** (20t)
   - **Severodvinsk Drydock** (`base_bandit_10`) → **Icebreaker Gyro-Keel** (25t)
4. Return to Korolev in Irkutsk to receive the **Project "Burevestnik" Blueprint** (non-consuming check on the 3 prototypes).
5. Convert your vanilla BelAZ into the flying **BelAZ-A75 Nuclear Skyship** at your **Camp Workbench Lv.5** or directly at the **Irkutsk Skyship Drydock**. *(Zero vanilla `reactor_part` required, so you can never soft-lock after finishing the first BelAZ quest.)*

---

## Path 2: Cheat / Sandbox Access (Offline Saves Only)
- **Caps Shop** (*Survival* tab, no level or quest gate):
  - **BelAZ-A75 Nuclear Skyship** — `100,000 Caps` (uses custom vertical transport showcase card)
  - **Skyship Engineering Kit** (Blueprint + all 3 prototypes) — `50,000 Caps`
- **Built-in Mod Menu**:
  - **PC**: Press **`F9`** (unused hotkey across all workspace mods)
  - **Android**: Tap the compact top-left **`SKYSHIP`** HUD pill
  - Includes 1-click **Spawn & Equip Skyship**, **Spawn Vanilla BelAZ**, **Grant Quest Subsystems & Blueprint**, **Grant Workbench Lv.5 Materials**, **Complete First BelAZ Quest & Start Skyship Quest**, and **Teleport to Irkutsk Base**.
- **Quartermaster Item Spawner**: Automatically appears inside **`item_spawner_pc` (`F8`)** and **`item_spawner_android`** under **Vehicles** and **Parts**.

---

## Installation
- **Windows PC**: Packaged into `mod_packages/belaz_nuclear_skyship.zip` and installed to `pc-runtime/Resources/mods/belaz_nuclear_skyship`.
- **Android (Offline)**: Import `belaz_nuclear_skyship.zip` in `GeigerModManager.apk` → **MODS** → **SYNC & LAUNCH DAY R**.

Compatible with Day R Survival `1.920.1.2+` / `1.922.3.5` (ModLoader v4.0 "Forge Core", Lua 5.1).
