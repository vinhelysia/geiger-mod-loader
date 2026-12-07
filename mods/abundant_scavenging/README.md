# Abundant Building & Landmark Loot (`abundant_scavenging` v1.0.0)

Expands scavenging variety across all Day R Survival `1.920.1.2+` city buildings (`miniloc_loot_list`), road vehicles (`road_auto`), and searchable world landmarks (`location_loot_list`) beyond the vanilla 8-card limit, built specifically to pair with **Geiger Loot UI Framework / Day R Loot UI Framework**.

## Key Features

1. **Unpacks Cramped Vanilla Multi-Item Pools (`miniloc_loot_list`)**
   - In vanilla `1.920.1.2`, `162/195` building tables have at most `8` slots even when a single building defines `20–31` candidate items (because `getSelectMassList` picks at most one item per slot).
   - Splits overcrowded everyday resource, pantry, hardware, medical, and armory pools into independent sub-slots while keeping original slot indices `1..N` intact so seasonal `replaceItemListSlot` overrides never shift.

2. **15 Building Archetypes & Searchable World Landmarks (`12–16+` Building Slots / `9–14+` Landmark Slots)**
   - Adds curated, lore-accurate vanilla scavenging slots across residential houses, locked homes, cafes/restaurants/gastronomes, pharmacies/clinics/hospitals, garages/workshops/fuel stations, factories/construction sites, schools/libraries/institutes, offices/post offices/banks, shops/ateliers/radio stores, hunter shops/police stations, military bases/bunkers/bomb shelters, bandit camps, ruins, and abandoned road vehicles.
   - Expands `58` searchable multi-item world landmarks (`bandit_shelter_1`, `checkpoint*`, `base_bandits*`, `mur_bunker_2`, `bel_bunker_2`, `vn_hospital-2`, `nn_hospital-2`, `len_institute-5`, `vlad_house`, `kan_hunt`, etc.) while leaving wilderness `biome_*` tiles and single-item quest triggers untouched.

3. **Exact `worth` Budget Compensation**
   - Compensates `entry.worth` in `lib.loot.loot_logic.miniloc` for every added chanced slot so vanilla un-chanced rare finds (`guitar`, `samovar`, `turntable`, `sofa`, `washer`, `skeleton*`) retain their full native search probability instead of clamping down to `1`.

4. **Dynamic Cross-Mod Item Integration**
   - Automatically detects custom items added by any installed weapon, ammo, casing, medical stimulator, food/drink, armor, equipment, or tool mod (whether loaded before or after `abundant_scavenging`), unpacks shared modded multi-item slots, and distributes modded items into thematic buildings and landmarks without duplicating existing drops or scattering site-specific `camp_collection_list` relics or sandbox-only items.

5. **Search-Step Scroll & VFX Alignment**
   - Automatically scrolls the active `Day R Loot UI Framework` viewport row-by-row as `search_step` progresses past the 8th card and aligns hand/flashlight search animations inside the scrolled card container.

## Save Safety

Adds zero custom item IDs of its own, so enabling or disabling `abundant_scavenging` on an existing save never triggers `MISSING MOD DETECTED`.
