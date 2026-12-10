# Firearms & Ammunition Workbenches (`firearms_workbenches` v1.5.0)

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

Automatically classifies firearms/ammo from both vanilla Day R and third-party weapon/ammo mods (`onGameBoot` inspection) and includes fallback stubs for the `gunsmith_bench` attachments if run standalone.
