# Firearms & Ammunition Workbenches (`firearms_workbenches` v1.6.2)

Adds two dedicated vanilla-UI camp stations for Day R Survival `1.920.1.2+` (PC & Android via ModLoader v4.0), with optional **Geiger UI Framework (`v2.0.1`)** integration so players can move both benches across unlocked camp expansion plots:

- **Firearms Workbench** (`firearms_bench`, placed at camp coords `x = -4.2, y = -2.95`): crafts all firearms and weapon parts (`gsp_okp7` at Lv 2, `gsp_pbs1` at Lv 4, `gsp_pso1` at Lv 6), sorted Lv 1 → Lv 10.
- **Ammunition Workbench** (`ammo_bench`, placed at camp coords `x = 3.4, y = -0.80`): crafts firearm ammunition, gunpowder, and reloadable brass/shell recipes only (excludes crossbow/arrow ammo), sorted Lv 1 → Lv 10.
- **Exclusive Split:** Firearms and firearm ammunition are automatically removed from the regular vanilla `workbench` while keeping melee, bows/crossbows, tools, and vehicles untouched.

## Progression & Custom Visual Tiers
Both benches feature a **10-level upgrade path** (`Lv 1..10`) with **4 distinct `256x256` RGBA isometric diorama tiers** per bench:
- **Tier 1 (Lv 1–2):** Improvised field wooden table (`fw_firearms_bench_1.png`, `fw_ammo_bench_1.png`)
- **Tier 2 (Lv 3–5):** Reinforced camp workbench (`fw_firearms_bench.png`, `fw_ammo_bench.png`)
- **Tier 3 (Lv 6–8):** Heavy industrial lathe / progressive turret press (`fw_firearms_bench_3.png`, `fw_ammo_bench_3.png`)
- **Tier 4 (Lv 9–10):** Master CNC armory / automated munitions station (`fw_firearms_bench_4.png`, `fw_ammo_bench_4.png`)

## 1.6.2: nothing gun-related slips back onto the vanilla workbench

- The firearm ammo set is read from the live item table (every gun's `ammo` ids), so rounds from any vanilla or modded gun are routed without a name list. Casings, rounds, reloads, powder, capsules, primers and ammo pouches/boxes go to the Ammunition Workbench.
- Only the bow family stays: bows, crossbows, slingshots, arrows, bolts and their ammo. Thrown grenades also stay (1.6.1 moved `gunpowder_grenade` to the Firearms Workbench).
- The benches are re-synced and the vanilla list filtered when the recipe list is built, so mods that load later cannot leave recipes behind.
- **Upgrade with caps.** Both benches offer the same instant upgrade as vanilla benches: pay caps to skip the materials and the timer. The player level requirement still applies. Levels 2 to 10 cost `10, 100, 500, 900, 1500, 1500, 2000, 2500, 3000`.
- **Build them first.** Both benches now start unbuilt, like the vanilla Laboratory. Building takes 5 minutes plus materials, or `10` caps. A save that already has a bench keeps it.

Automatically classifies firearms/ammo from both vanilla Day R and third-party weapon/ammo mods (`onGameBoot` inspection) and includes fallback stubs for the `gunsmith_bench` attachments if run standalone.
