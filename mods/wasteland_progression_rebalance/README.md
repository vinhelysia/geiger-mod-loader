# Wasteland Progression & Blueprint Rebalance (`wasteland_progression_rebalance` v1.0.0)

Standalone toggleable progression, economy, crafting, and combat balance mod for **`1.920.1.2+`** on **Windows PC** and **Geiger Offline** (`ModLoader v4.0` / Lua 5.1).

Zero custom inventory item IDs (`100%` save-safe to enable or disable on existing saves). Fully compatible with `realistic_calibers`, `realistic_calibers_hardcore`, `wasteland_caps`, and `vietnamese_translation`.

## Key Changes

1. **Native Settlement Blueprint Progression (`recipe_*`)**:
   - Removes finished modded firearms and early-game ammo/stim dumps from `trader_olonec` (Fishing Village) and starter traders.
   - Converts all **45 modded firearms** across `ak50_m21`, `arsenal_9x39`, `ash12_127x55`, `nato_us_arsenal`, and `ru_civilian_arsenal` into native Settlement Blueprints (`recipe_<weapon_id>`) distributed across **20 story settlements** from `Leningrad` to `Irkutsk`, complete with Workbench lock badges and **"View on Map"** navigation.
2. **Easier-Than-Vanilla Crafting & Upgrade Curve**:
   - Modded weapons unlock between **Workbench Level 5 and 17** (avoiding the Level 90–100 / Workbench 19–21 grind wall), with region-appropriate crafting recipes (zero `steel` or `titan` required before the Urals).
   - Blueprints only require **Reputation Level 1 or 2** (`0` or `50` rep) and cost ~35–50% less settlement currency than equivalent vanilla blueprints.
   - Reduces vanilla **Workbench (Lvl 1–21)** and **Chemistry Lab (Lvl 1–7)** upgrade material quantities, real-time upgrade timers, and instant-upgrade Caps costs by **35%**.
3. **Caps Shop & World Drop Scaling**:
   - Scales modded weapon Caps Shop prices to progression-matched wasteland tiers (`1,800` – `14,500 Caps`), ammo packs (`55` – `160 Caps`), and Combat Stimulators (`180` – `340 Caps`).
   - Moderates world building and crate drop chances for modded calibers to prevent early-town ammo bloat.
4. **Combat & Encounter Balance**:
   - Aligns outlier 1-AP rifles, semi-auto shotguns, and endgame weapons with vanilla combat tiers while preserving 1-tap dual-ammo mode switching (`nato_us_arsenal` & `ru_civilian_arsenal`), `.50 BMG` bipod mechanics, and `realistic_calibers_hardcore` multi-tier EFT ballistics.
   - Tiers `combat_stims` across mid/late regional medical & science hubs (`Bryansk` -> `Irkutsk`) and Chemistry Lab Levels `4–6`.
   - Removes `factory_tagilla_raid` from random early-game Factory/Zavod scavenging ambushes and gates the dedicated **"Raid Tagilla's Workshop"** choice to **Level 45+**.

## Settlement Blueprint Map (All 45 Modded Firearms)

| Region | Settlement (`Trader`) | Firearm Blueprints Sold | Workbench Lvl |
| :--- | :--- | :--- | :---: |
| **Starter** | Fishing Village (`trader_olonec`) | *None (clean survival start)* | — |
| **North** | Tourist Camp (`trader_leningrad`) | `VPO-215 Gornostay`, `Colt M1911A1` | 5 |
| **North** | Tver (`trader_tver`) | `Beretta M9`, `Saiga-9` | 6 |
| **Central** | Ryazan (`trader_ryazan`) | `Molot VPO-209`, `H&K MP5A3` | 7 |
| **Central** | Tula (`trader_tula`) | `Baikal MP-155`, `KBP 9A-91` | 7–8 |
| **Central** | Bryansk (`trader_briansk`) | `Mossberg 590A1`, `H&K UMP-45` | 8 |
| **Central** | Kiev (`trader_kiev`) | `STM-9 Gen.2`, `ADAR 2-15` | 8–9 |
| **Central** | Voronezh (`trader_voronej`) | `Colt Python`, `FN Five-seveN` | 9 |
| **Central** | Rostov-on-Don (`trader_rostov`) | `Colt M4A1`, `KRISS Vector` | 10 |
| **Volga** | Arzamas (`trader_arzamas`) | `FN P90`, `Colt M16A4`, `KBP VSK-94` | 10–11 |
| **Volga** | Izhevsk (`trader_izhevsk`) | `SAG AK-545`, `RD-704 Custom`, `SR-3M Vikhr` | 11–12 |
| **Urals** | Magnitogorsk (`trader_magnitogorsk`) | `Steyr AUG A3`, `Benelli M4`, `RSh-12` | 12 |
| **Urals** | Chelyabinsk (`trader_chelyabinsk`) | `H&K HK416D`, `CGNL NL545 (DI)`, `AS Val` | 13 |
| **Urals** | Sverdlovsk (`trader_sverdlovsk`) | `VSS Vintorez (9x39)`, `Remington M24 SWS`, `M79 Thumper` | 13 |
| **Urals** | Kurgan (`trader_kurgan`) | `CGNL NL545 (GP)`, `FN SCAR-H` | 13–14 |
| **Urals** | Tyumen (`trader_tymen`) | `CMMG Mk47 Mutant`, `ASh-12` | 14 |
| **Urals** | Surgut (`trader_surgut`) | `CGNL NL47`, `FN M249 SAW` | 14 |
| **Siberia** | Omsk (`trader_omsk`) | `Mk 14 EBR`, `ORSIS T-5000M`, `Milkor M32 MGL` | 15–16 |
| **Siberia** | Novosibirsk (`trader_novosibirsk`) | `AS VAL MOD.4`, `Lobaev DVL-10 M2` | 15–16 |
| **Siberia** | Krasnoyarsk (`trader_krasnoyarsk`) | `FN M240B`, `AK-50` | 16–17 |
| **Siberia** | Irkutsk (`trader_irkutsk`) | `Barrett M82A1` | 17 |
