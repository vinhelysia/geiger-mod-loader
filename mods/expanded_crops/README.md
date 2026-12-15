# Expanded Crops & Orchards v1.0.0

Adds **12 growable greenhouse crops** to **Day R Survival `1.920.1.2+`** on **ModLoader v4.0** (Windows PC & Android Offline).

## Installation

- **Catalog**: Install or update `expanded_crops` directly from **Geiger Launcher** (PC) or **Geiger Mod Manager** (Android).
- **Local ZIP**: Import `mod_packages/expanded_crops.zip`, enable the mod, and launch (`Sync & Launch` on Android).

## Crops Included (12)

| Crop ID | English | Vietnamese | Russian | Eat Stats | Greenhouse Yield |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `banana` | Banana | Chuối | Банан | +14 Food, +10 Energy, +2 Water | 50–75 |
| `papaya` | Papaya | Đu đủ | Папайя | +20 Food, +12 Water, +3 HP | 25–45 |
| `mint` | Mint | Bạc hà | Мята | +3 Food, +5 Water, +8 Energy, -2 Rad | 75–110 |
| `carrot` | Carrot | Cà rốt | Морковь | +12 Food, +4 Water, +2 HP | 70–105 |
| `onion` | Onion | Hành tây | Репчатый лук | +9 Food, +3 Water, +2 HP, -1 Rad | 70–100 |
| `shallot` | Shallot | Hành tím | Лук-шалот | +8 Food, +3 Water, +3 HP, -2 Rad | 65–95 |
| `grape` | Grapes | Nho | Виноград | +10 Food, +8 Water, +6 Energy | 50–80 |
| `pear` | Pear | Lê | Груша | +8 Food, +6 Water, +4 Energy | 65–90 |
| `plum` | Plum | Mận | Слива | +8 Food, +6 Water, +4 Energy, -1 Rad | 65–95 |
| `guava` | Guava | Ổi | Гуава | +12 Food, +8 Water, +4 HP, +3 Energy | 45–70 |
| `date_fruit` | Dates | Chà là | Финики | +22 Food, +15 Energy, +2 HP | 35–55 |
| `watermelon` | Watermelon | Dưa hấu | Арбуз | +25 Food, +45 Water, +8 Energy, +3 HP | 12–28 |

## Gameplay Integration

- **Full Greenhouse Lifecycle**: Extract seeds (`seed_<id>`) from produce, plant in any Greenhouse (84 in-game days, supports `growfast` fertilizer speedup and reset), and harvest with full **Farmer** perk (`vegetable_tag`) bonus support.
- **Cooking & Kitchen Compatibility**: All 12 crops are registered as cooking bases (`cooking_tag`, `vegetable_tag`, plus `fruit_tag` / `herb_tag` and spice flags where appropriate).
- **Settlement Traders & Economy**: Added to `item_worth_list`, `product_buy_list`, `product_sell_list`, and 11 settlement traders (Kiev, Rostov, Arzamas, Tver, Izhevsk, Magnitogorsk, Chelyabinsk, Kurgan, Omsk, Novosibirsk, Krasnoyarsk).
- **World Loot & Foraging**: Added crop drops to EMBA contaminated greenhouses (`emba_greenhouse`, `emba_greenhouse_lock`) and wild `mint` foraging in Forest, Coast, and Wasteland biomes.
- **Caps Shop Starter Crates**: Adds `crop_pack_garden` (Carrot, Onion, Shallot, Mint, Banana, Papaya — 10 seeds each) and `crop_pack_orchard` (Grape, Pear, Plum, Guava, Dates, Watermelon — 10 seeds each) for 120 Caps under Survival.
- **Localization**: Full English, Vietnamese, and Russian strings (`_G.strings` + `lib.localization.*`, compatible with `vietnamese_translation`).
