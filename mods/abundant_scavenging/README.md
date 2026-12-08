# Abundant Building & Landmark Loot (`abundant_scavenging` v1.1.0)

Expands scavenging variety across all Day R Survival `1.920.1.2+` city buildings (`miniloc_loot_list`), road vehicles (`road_auto`), and searchable world landmarks (`location_loot_list`), and occasionally pushes a search past the vanilla 8-card limit. Built to pair with **Geiger Loot UI Framework / Day R Loot UI Framework**.

## v1.1.0 Card-Count Rebalance

v1.0.0 showed every bonus slot on every search, so buildings always rolled `12–16` cards (`>8` cards on ~99% of searches). In vanilla, every slot whose picked item has a `chance` becomes a visible card, and `getMinilocLoot` only offers the ad-TV card below 8 cards, so 8 is the game's own ceiling.

From v1.1.0 the extra slots are a **variety pool**. Each building instance rolls which bonus slots it actually shows:

- Vanilla slots always show, exactly as before.
- Buildings with fewer than 8 vanilla slots top up toward 8 (`70%` per seat).
- Going **past 8 cards is a lucky roll**: the first extra card uses the archetype chance below, each further card `40%`, max `+3` (11 cards on a vanilla 8-slot building).
- Buildings whose vanilla table already has more than 8 slots get half the chance and at most `+1`.
- The roll happens inside vanilla's per-cell seeded loot window, so a building keeps the same loot when you re-enter it. It is hashed with the building id, so neighbouring buildings don't all roll the same.

| Building type | Chance of > 8 cards |
|---|---|
| Military base / bunker | 38% |
| Locked house, hunter shop / police, bandit camp | 30% |
| Pharmacy / clinic / hospital | 28% |
| Factory / construction, office / bank / post | 25% |
| Cafe / restaurant, garage / fuel station, school / library | 22% |
| House, shop, radio store | 20% |
| Atelier, mutant lair | 18% |
| Ruins | 15% |
| Road vehicle | 10% |

World landmarks use the same rule, decided once per site (they are unique), with `15–30%` overflow chances.

Measured across all 192 building tables (Monte Carlo against the `1.920.1.2` tables): average cards `8.79` (vanilla `8.40`, v1.0.0 `14.55`); searches beyond the vanilla ceiling `24%` (v1.0.0 `99.5%`); found items above 8 on `3.7%` of searches (vanilla `3.2%`, v1.0.0 `29.3%`).

All values live in the `CONFIG` block at the top of `init.lua` (`fillChance`, `overflowChainChance`, `maxOverflowCards`, `overflowChanceByArchetype`, `landmarkOverflowChanceByArchetype`).

## Key Features

1. **Unpacks Cramped Vanilla Multi-Item Pools (`miniloc_loot_list`)**
   - In vanilla `1.920.1.2`, `162/195` building tables have at most `8` slots even when a single building defines `20–31` candidate items (because `getSelectMassList` picks at most one item per slot).
   - Splits overcrowded everyday resource, pantry, hardware, medical, and armory pools into independent bonus sub-slots while keeping original slot indices `1..N` intact so seasonal `replaceItemListSlot` overrides never shift.
   - Rare-find slots (any slot holding un-chanced drops such as `guitar`, `samovar`, `bayan`) are never split, so each building keeps exactly one vanilla rare-find roll.

2. **15 Building Archetypes & Searchable World Landmarks**
   - Curated, lore-accurate vanilla bonus pools (`12–16` slots per building type) across residential houses, locked homes, cafes/restaurants/gastronomes, pharmacies/clinics/hospitals, garages/workshops/fuel stations, factories/construction sites, schools/libraries/institutes, offices/post offices/banks, shops/ateliers/radio stores, hunter shops/police stations, military bases/bunkers/bomb shelters, bandit camps, ruins, and abandoned road vehicles.
   - Searchable multi-item world landmarks (`bandit_shelter_1`, `checkpoint*`, `base_bandits*`, `mur_bunker_2`, `bel_bunker_2`, `vn_hospital-2`, `nn_hospital-2`, `len_institute-5`, `vlad_house`, `kan_hunt`, etc.) get rotated bonus rows; wilderness `biome_*` tiles and single-item quest triggers stay untouched.

3. **Per-Roll `worth` Budget Compensation**
   - Compensates the building's `worth` budget only for the bonus slots that actually rolled in, so vanilla un-chanced rare finds (`guitar`, `samovar`, `turntable`, `sofa`, `washer`, `skeleton*`) keep their native search probability.

4. **Dynamic Cross-Mod Item Integration**
   - Detects custom items from any installed weapon, ammo, casing, medical stimulator, food/drink, armor, equipment, or tool mod (loaded before or after `abundant_scavenging`) and adds them to the thematic bonus pools. They roll in like any other bonus slot, and on landmarks they take over a rolled bonus seat instead of adding one. Site-specific `camp_collection_list` relics and sandbox-only items are never scattered.

5. **Search-Step Scroll & VFX Alignment**
   - Scrolls the active `Day R Loot UI Framework` viewport row-by-row as `search_step` progresses past the 8th card and aligns hand/flashlight search animations inside the scrolled card container.

## Save Safety

Adds zero custom item IDs of its own, so enabling or disabling `abundant_scavenging` on an existing save never triggers `MISSING MOD DETECTED`.
