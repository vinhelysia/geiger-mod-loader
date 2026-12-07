# Wasteland PMC Squadmate (`mercenary_companion` v1.1.0)

Hire specialized corporate PMC & Stalker contractors at Survivor Settlements across the USSR, equip them with real vanilla or modded firearms, ammunition, armor, and medical supplies, issue timed overworld orders, and command them directly or via Tactical AI on `7x7`, `12x9`, and `15x10` battlefields alongside pets and LAN Co-op allies.

## Features
- **High-Stakes Corporate PMC Contract & Casualty Fine**:
  - **Permanent Combat KIA & Zero Corpse Looting**: If a contracted PMC dies in battle (or your squad is defeated), they are **Killed in Action (KIA)** permanently and **every weapon, armor suit, ammo stack, and medical pouch item they were carrying is lost forever on the battlefield** (gear transfers and dismissal are locked during active combat).
  - **Mandatory Company Casualty Fine**: Losing a company contractor triggers a **Syndicate Blacklist** requiring a large **Company Casualty Fine** (`4x` full contract value plus veteran rank indemnity, minimum `1,500` settlement currency or `300` Caps) payable at any Survivor Settlement or via Field Radio before the Company allows you to hire another PMC.
- **100% Save-Safe Clean-Room Persistence**: Stores all contractor progression, Company Fine ledger, and equipped gear in `moddata_mercenary_companion.json` (`ModAPI.registerSaveData`) with zero custom item or ally IDs written into `main.character`. Living contractors outside combat can freely swap gear or have their contract terminated cleanly.
- **4 Specialized Operator Archetypes (`Lv.1–50`)**:
  - **Breacher (`Vityaz`)** — High HP, +15% CQB/Shotgun/SMG/Melee damage, +12 kg carry bonus.
  - **Marksman (`Sokol`)** — +1 Rifle range, +12% Crit chance, +15% search speed, +1 recon light.
  - **Field Medic (`Doc`)** — +50% medical healing efficiency, automatic post-battle Field Triage, +16 kg carry bonus.
  - **Heavy Gunner (`Molot`)** — +25 kg carry capacity (up to +50 kg at Lv.50), +45 base battle armor, +20% armor damage.
- **Authentic Gear, Ammo Pouch & Durability Economy**: Equip any vanilla or modded armor and up to 3 weapons (automatically expands to **5 belt slots** when `tactical_battlefield` is active). Every shot consumes real rounds from the Mercenary's Ammo Pouch, recovers spent brass casings (`shell_*`), and applies authentic firearm durability wear.
- **Direct Player Turn Control vs. Autonomous Tactical AI**: Switch freely between Direct Command (`isControlPlayer = true`) and Autonomous Tactical AI (`isControlPlayer = false` with cover-seeking and automatic low-HP field triage).
- **Overworld Dispatch Orders**: Assign operators to Active Escort, Camp Perimeter Watch, Urban Scavenge (`2h`), Wilderness Hunt (`2h`), or Field Gear Maintenance (`1h`).
- **Bilingual UI**: Full English and Tiếng Việt support (`Y` hotkey on PC or draggable safe-area Squad HUD Pill on PC & Android).
