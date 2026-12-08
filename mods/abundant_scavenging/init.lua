-- Abundant Building & Landmark Loot (abundant_scavenging v1.1.0)
-- Target Build: Day R Survival 1.920.1.2+ (Solar2D / Lua 5.1, ModLoader v3.2+ / v4.0)
-- Designed for Geiger Loot UI Framework / Day R Loot UI Framework.

local ModAPI = (...) or _G.ModAPI
if type(ModAPI) ~= "table" then
    return
end

local unpack = table.unpack or unpack
local floor, ceil, max, min, abs = math.floor, math.ceil, math.max, math.min, math.abs

local MOD_ID = "abundant_scavenging"
local MOD_VERSION = "1.1.0"

-- ============================================================================
-- Build-Verified Configuration (Measured from dayr_patched.car 1.920.1.2)
-- ============================================================================
local CONFIG = {
    gameBuild = "1.920.1.2",
    minilocModule = "lib.loot.obj_list.miniloc_loot_list",
    locationModule = "lib.loot.obj_list.location_loot_list",
    lootLogicModule = "lib.loot.loot_logic",
    animListModule = "lib.animation.obj_list.animation_list",

    -- Vanilla 1.920.1.2 buildings carry 7-8 slots in 163/195 tables (worth = 130).
    -- Expanding to 13-16 slots produces 11-16 rolled preview cards per building.
    defaultMinilocWorth = 40,       -- Verified in lib.config.miniloc_config.locationWorth
    worthBufferPerSlot = 24,        -- Initial pre-boot buffer before exact itemWorth pass
    splitChanceScale = 0.85,        -- Preserves expected drop economy when unpacking pools
    maxModdedSlotsPerBuilding = 3,  -- Keeps modded-heavy loadouts readable (<= 3 extra slots)
    maxModdedRowsPerLandmark = 1,   -- Modded rows swap into a landmark's rolled bonus seats

    -- v1.1.0 card-count balance.
    -- Vanilla loot_logic.getMinilocLoot only offers the ad-TV bonus card when a building
    -- rolls < 8 cards, so 8 is the native ceiling. Every chanced slot becomes a visible
    -- card (rare defaults to 1 in loot_item_default), so v1.0.0 showed 12-16 cards on
    -- every search. Slots past the vanilla base are now a variety pool: each building
    -- instance rolls which of them appear, inside vanilla's cell-seeded RNG window
    -- (getAreaLootList -> math.randomseed(x, y, cellNum, lock)), so a building's loot is
    -- stable on re-entry exactly like vanilla.
    softCardCap = 8,                -- Native ceiling; bonus seats below it use fillChance
    fillChance = 0.70,              -- Per bonus seat while a building is under 8 cards
    overflowChainChance = 0.40,     -- Each further card after the first overflow card
    maxOverflowCards = 3,           -- Hard ceiling: max(8, vanilla base) + 3
    defaultOverflowChance = 0.22,   -- Chance a search shows more than 8 cards
    bigBaseOverflowScale = 0.5,     -- Vanilla tables already above 8 slots (civic/industrial/science)
    bigBaseMaxOverflowCards = 1,

    overflowChanceByArchetype = {
        road_vehicle = 0.10,
        ruins_wreck = 0.15,
        mutant_lair = 0.18,
        residential = 0.20,
        residential_locked = 0.30,
        food_service = 0.22,
        medical = 0.28,
        automotive = 0.22,
        industrial = 0.25,
        science_edu = 0.22,
        civic_office = 0.25,
        atelier = 0.18,
        electronics = 0.20,
        commercial = 0.20,
        hunting_police = 0.30,
        military_bunker = 0.38,
        bandit_camp = 0.30,
    },

    landmarkOverflowChanceByArchetype = {
        bunker = 0.30,
        bandit_base = 0.30,
        checkpoint = 0.22,
        medical = 0.25,
        garage = 0.20,
        school = 0.18,
        hunter = 0.22,
        atelier = 0.15,
        mutant_hive = 0.18,
        house = 0.15,
    },

    targetSlotsByArchetype = {
        road_vehicle = 6,
        ruins_wreck = 12,
        mutant_lair = 12,
        residential = 14,
        residential_locked = 15,
        food_service = 14,
        medical = 15,
        automotive = 14,
        industrial = 15,
        science_edu = 15,
        civic_office = 15,
        atelier = 13,
        electronics = 14,
        commercial = 14,
        hunting_police = 15,
        military_bunker = 16,
        bandit_camp = 14,
    },

    landmarkTargetByArchetype = {
        bunker = 13,
        bandit_base = 13,
        checkpoint = 11,
        medical = 13,
        garage = 11,
        school = 12,
        hunter = 11,
        atelier = 10,
        mutant_hive = 11,
        house = 11,
    },

    -- Single-item water/ice craters and scripted 1-2 item story triggers left untouched.
    skipMinilocIds = {
        crater_polluted = true,
        crater_winter = true,
        crater_toxic = true,
    },
    skipLandmarkIds = {
        chernobil_aes = true,
        ["redsquare-5"] = true,
        ["redsquare-8"] = true,
        mur_bunker_1 = true,
        nik_crater_dry = true,
        ["push_clinic-1_B"] = true,
        ["beehive-1"] = true,
        ["beehive-2"] = true,
        ["beehive-3"] = true,
        ["beehive-4"] = true,
        ["beehive-6"] = true,
        ["beehive-7"] = true,
        ["beehive-8"] = true,
        ["beehive-9"] = true,
    },
}

-- Pure variant pools that should remain grouped rather than unpacked into separate slots.
local VARIANT_POOL_PREFIXES = {
    "skeleton",
    "trash_pile",
    "safe",
    "hw26_demand",
    "crvn26_demand",
    "exp_book",
}

-- Verified 752 vanilla scavengeable item IDs from dayr_patched.car (1.920.1.2)
-- across ammo, weapon, armor, medicine, food, drink, component, instrument, equipment, chest.
local VANILLA_SCAVENGE_BLOB = table.concat({
    "abakan accumulator accumulator_broken acid_gland activated_carbon advanced_part ak47_gold ",
    "ak47_gold_broken ak74_ammo ak74_blank ak74_broken ak74_shell ak74_single akm akms aks74u ",
    "aks74u_broken alcohol aluminium amanita animal_skin antidote antirad apple apple_brandy ",
    "apple_wine apple_wine_I apple_wine_II apple_wine_III apple_wine_V apple_wine_X apple_wine_XL aps ",
    "aps_broken aps_dual aquavit armchair armorpiercer armorpiercer_dual armortile ",
    "assault_rifle_parts auto_part axe axe_rust bag0 bag1 bag2 bag3 barrel bathtub batteryaaa bayan ",
    "bee_queen_head beef_can bellows belomor berdan berdish berdish_broken bicycle_part bint blini ",
    "blood_mold blowtorch blowtorch_off boiled_buckwheat boiled_corn boiled_pasta boiled_rice ",
    "boiled_skin bone bone_glue bottled_water bread breakage bresent brick buckwheat burned_pile ",
    "cable cake_napoleon candy_apple canned_candle capacitor capsule car_engine_diesel car_engine_gas ",
    "cards cards_rare carpet cartridge_d4 caviar cement ceramic_vest ch_chest_exchange_1 ",
    "ch_chest_exchange_2 ch_chest_exchange_3 ch_chest_exchange_4 chainsaw cheese chem_reactor ",
    "chicken_kiev chitin chitin_armor chitin_spear chitin_torch chopmeat cigar closed_crate coal ",
    "cocktail_molotov coffee coffee_cold coffee_hot coil combined_armor complex_part condensed_milk ",
    "condensed_milk2 cooking_recipe copper copper_coin corn cranberry crossbow crossbow2 crossbow2_p ",
    "crossbow3 crossbow3_p crossbow_ammo crossbow_p crowbar_rust crumbs custom_ar custom_mg ",
    "custom_pistol custom_pistol_dual custom_pp custom_pp_dual custom_revolver custom_revolver_dual ",
    "custom_rifle custom_spear custom_vest cutlet_meat cutlet_rat cutlet_rice daily_crate1 ",
    "daily_crate2 daily_crate3 daily_crate4 daily_crate5 dandelion dandelion_tea desert_eagle ",
    "desert_eagle_dual desert_eagle_gold desert_eagle_gold_broken desert_eagle_gold_dual dice ",
    "dice_rare diesel dp dp_broken drill_mill dryFish dryMeat dumbbell dusty_book easter_egg1 ",
    "easter_egg2 egg egg_boil electricity electro_engine electro_motor electro_motor_big electrodes ",
    "electronic_part energy_drink engine_diesel engine_gas eo_grenade eo_infusion_bitter ",
    "eo_kissel_dry eo_kissel_wet eo_launcher eo_lemonade eo_pea_soup_dry eo_pea_soup_wet eo_pistol ",
    "eo_turret exp_book1 exp_book2 exp_book3 exp_book4 exp_book5 explosive_big explosive_pack f_1 ",
    "falcon_item fat fat_meat finest_hide finest_leather fire fire_matches firebrick fish_pie ",
    "fishing_rod fishing_rod2 flamethrower flamethrower_discharged flash_grenade flashlight ",
    "flashlight1 flashlight1_discharged flashlight2 flashlight2_discharged flashlight3 ",
    "flashlight3_discharged flashlight4 flashlight4_discharged flashlight5 flashlight5_discharged ",
    "flashlight6 flashlight6_discharged flashlight7 flashlight7_discharged flashlight_gold flatbread ",
    "fleawort flint flint_axe flint_knife flour freezer freezer_bag fresh_fish fresh_meat friedPotato ",
    "fried_chopmeat fried_egg fried_fat_meat fried_fish fried_infected_meat fried_mushroom6 ",
    "fried_mutant_meat fried_rat_meat fried_snake_meat fried_tough_meat fryed_meat furniture garden ",
    "gas gas_mask gasmask1 gasmask1_broken gasmask1_discharged gasmask2 gasmask2_broken ",
    "gasmask2_discharged gasmask3 gasmask3_broken gasmask3_discharged gasmask4 gasmask4_broken ",
    "gasmask4_discharged gasmask_filter gasmask_iron gasmask_iron_discharged gasmask_mm ",
    "gasmask_mm_broken gasmask_mm_discharged gasmask_oil gasmask_oil_discharged gasmask_sova ",
    "gasmask_sova_discharged generator generator_fuel gift2020 gift_ammo gift_component ",
    "gift_consumable gift_instrument gift_trade_ny2021 gold growfast gshg gshg_broken guitar ",
    "gunpowder gunpowder_grenade hacksaw hacksaw_rust hammer hand_mill handmade_axe handmade_clothes ",
    "handmade_knife handmade_respirator handmade_shovel handmade_tools handmade_vest harpoon ",
    "haversack headphones hearty_soup homemade_gun homemade_gun_ammo homemade_gun_dual ",
    "homemade_lighter homemade_needle homemade_primus homemade_primus2 homemade_rifle ",
    "homemade_rifle_ammo homemade_smoke_bomb honey hook_cat ice infected_meat instruments_kit ",
    "instruments_kit2 instruments_kit3 instruments_kit_rust iron iron_anvil iron_armor iron_pot ",
    "iron_spear irp izh izh_broken izh_short jam jewelry katana kitchen_knife knife knife2 ",
    "knife2_broken kompot ks23 kvas lead leather_armor leshyi lighter lighter2 lighter2_fuel log ",
    "lymph machine_gun_parts magazine mandarin marinated_vegetable mashed_potatoes mattress mauser ",
    "mauser_broken mauser_dual may_1_buffer may_1_buffer_broken mc255 mc255_short meat_roll medicine1 ",
    "medicine1000 medicine3 medicine4 medicine6 medicine7 medicine8 medicine9 medicine999 metal_lathe ",
    "metal_plate mi24_parts military_armor military_armor2 military_clothes military_clothes2 ",
    "military_vest milk minepass miner_armor miniboss_chest_1 miniboss_chest_2 miniboss_chest_3 ",
    "miniboss_chest_4 miniboss_chest_5 miniboss_chest_6 mirror mixed_alcohol mlp modern_vest ",
    "moonshine mosin mosin_ammo mosin_broken mosin_shell mosin_short mosin_sniper moss moto_part ",
    "motorway_armor mp40 mt muha mushroom mushroom1 mushroom10 mushroom2 mushroom3 mushroom4 ",
    "mushroom5 mushroom6 mushroom7 mushroom8 mushroom9 music_record musket mutant_meat nagant ",
    "nagant_ammo nagant_award nagant_award_dual nagant_broken nagant_dual nagant_parts nagant_shell ",
    "nail nail_club needle_rust nettle nightshade nuclear_battery oil ordinary_clothes ozk pan ",
    "pan_rust pancakes paper pasta pasta_monster pasta_mushroom pasta_nautically pb pb_dual pelmeni ",
    "penicillin pepperbox pepsicola piano pie pilaf pistol_parts pizza pk pk_broken plank ",
    "plastic_explosives pm pm_ammo pm_award pm_award_dual pm_broken pm_bronze pm_bronze_broken ",
    "pm_dual pm_shell poison polluted_water porridge_can post_package potato potion_energy ",
    "potion_radiation pps pps_broken ppsh ppsh_broken prem2_armor prem2_armor_broken ",
    "prem2_armor_superpower prem_armor_5 prem_armor_5_broken premium_chest1 premium_chest10 ",
    "premium_chest11 premium_chest12 premium_chest13 premium_chest14 premium_chest15 premium_chest16 ",
    "premium_chest17 premium_chest18 premium_chest19 premium_chest2 premium_chest20 premium_chest21 ",
    "premium_chest3 premium_chest4 premium_chest6 premium_chest7 premium_chest8 premium_chest9 ",
    "premium_chest_extra1 premium_chest_extra10 premium_chest_extra11 premium_chest_extra12 ",
    "premium_chest_extra13 premium_chest_extra14 premium_chest_extra15 premium_chest_extra16 ",
    "premium_chest_extra17 premium_chest_extra18 premium_chest_extra19 premium_chest_extra2 ",
    "premium_chest_extra20 premium_chest_extra21 premium_chest_extra3 premium_chest_extra4 ",
    "premium_chest_extra6 premium_chest_extra7 premium_chest_extra8 premium_chest_extra9 ",
    "premium_extra_starter_set premium_letter premium_starter_set prepared_skin primus primus2 ",
    "provoloka pryanik pugach pumpkin pumpkin_soup racer_armor racer_bag racer_bat rad_crumbs ",
    "rad_dryFish rags2 rare_vinyl rat_meat raven_cage repair_kit_transport repair_kit_weapon ",
    "respirator rgd rice rich_soup rifle_parts road_bag rock_coal rocket_launcher ",
    "rocket_launcher_ammo rope rotten_vegetable route_meat routed_dish routed_fish rp46 rpg7 ",
    "rpg7_ammo rpk74 rpk74_broken rubber rubber_part safe1 safe2 safe3 safe_ar safe_mg safe_pistol ",
    "safe_rifle safe_shotgun saiga salo salt salted_fish salted_meat saltpeter samovar sandpaper ",
    "sandwich_caviar sausage scales schoolbook science_armor scorpion_pistol scorpion_pistol_dual ",
    "scrap_aluminium scrap_copper scrap_metal screw seed_apple seed_corn seed_easter_fruit ",
    "seed_mandarin seed_potato seed_pumpkin seed_strawberry seed_vegetable seed_wheat shashka ",
    "shashlik shawarma shchi shmel shock_mace shotgun_ammo shotgun_shell shovel shovel_rust sigaretes ",
    "simple_part simple_soup singer small_engine smeltery smeltery_off smoke_grenade smoked_salo ",
    "snake_meat snake_snack snowman_gift soap sofa soil_saltpeter soil_sulfur soup_mushroom ",
    "spark_plug speakers spice stake start_armor start_armor_broken steel steel_anvil steel_armor ",
    "steel_axe steel_crowbar steel_knife steel_needle steel_pot steel_shovel steel_spear steel_tools ",
    "stewed_meat stick stimulant stove strawberry strawberry_cake string stuffed_cabbage sugar sulfur ",
    "sulfuric_acid surgery_kit sushi svd svd_broken svk svt svt_broken svu tank_armor ",
    "tank_armor_broken tanning_solution tape tattered_clothes tea tea_cold tea_hot teethgrass ",
    "thick_hide thick_leather tinder_box tire titan titan_axe titan_crowbar titan_hacksaw titan_knife ",
    "titan_ore titan_pot titan_shovel titan_tools tn_primus torch tough_meat toxic_lamp toxic_water ",
    "toz toz87 toz87_short toz_broken toz_short trapie trash_pile1 trash_pile2 trash_pile3 ",
    "trash_pile3_new tt tt_ammo tt_blank tt_broken tt_dual tt_shell turntable tv typewriter vacuum ",
    "vegetable vodka vss washer washing_powder watch watch_rare water_filter water_filter2 water_pipe ",
    "wax weapon_crate weapons_parts welder welder_broken welder_discharged wheat whiskey whiskey_I ",
    "whiskey_II whiskey_III whiskey_V whiskey_X whiskey_XL winding_bandage wine wo26_armor ",
    "wo26_armor_binoculars wo26_armor_broken wo26_bag wood x_can yha z_human_meat "
})

local VANILLA_ITEM_IDS = {}
for token in VANILLA_SCAVENGE_BLOB:gmatch("%S+") do
    VANILLA_ITEM_IDS[token] = true
end

local EXCLUDED_MOD_ITEMS = {
    tagilla_sledgehammer = true,
}

local EXCLUDED_MOD_PREFIXES = {
    "efdr_",       -- Escape from Day R sandbox-exclusive currency/containers/keycards
    "admin_",
    "debug_",
    "test_",
}

local STATS = {
    frameworkDetected = false,
    frameworkId = nil,
    minilocPatched = 0,
    slotsUnpacked = 0,
    vanillaSlotsAdded = 0,
    landmarksPatched = 0,
    landmarkRowsAdded = 0,
    moddedSlotsUnpacked = 0,
    moddedItemsDiscovered = 0,
    moddedSlotsAdded = 0,
    moddedLandmarkRowsAdded = 0,
    worthCompensated = 0,
    buildingRolls = 0,
    buildingBonusCards = 0,
    buildingOverflowRolls = 0,
    landmarkBonusRows = 0,
    landmarkOverflowSites = 0,
}

local BASE_MINILOC_WORTH = {}
local BASE_SLOT_COUNTS = {}
local SLOT_EXTRA_WORTH = {}      -- [minilocId][slotIdx] = expected chance * worth of a bonus slot
local LANDMARK_BASE_ROWS = {}    -- [locationId] = vanilla row count (rows past it are bonus rows)

local function resolveLootFramework()
    if type(ModAPI.getFramework) ~= "function" then
        return nil, nil
    end
    local fw, ver = ModAPI.getFramework("geiger_loot_ui_framework", "1.0.0")
    if fw then
        return fw, "geiger_loot_ui_framework@" .. tostring(ver or fw.version or "1.0+")
    end
    fw, ver = ModAPI.getFramework("dayr_loot_ui_framework", "1.0.0")
    if fw then
        return fw, "dayr_loot_ui_framework@" .. tostring(ver or fw.version or "1.0+")
    end
    return nil, nil
end

do
    local fw, label = resolveLootFramework()
    if fw then
        STATS.frameworkDetected = true
        STATS.frameworkId = label
    end
end

-- ============================================================================
-- Curated Archetype Vanilla Bonus Pools (100% Verified 1.920.1.2 Item IDs)
-- Each entry is a slot: an array of 1-3 { id, chance, quantity? } drop specs.
-- ============================================================================
local function d(id, chance, lo, hi)
    if lo and hi then
        return { id = id, chance = chance, quantity = { lo, hi } }
    end
    return { id = id, chance = chance }
end

local ARCHETYPE_POOLS = {
    residential = {
        { d("bottled_water", 0.62, 1, 3) },
        { d("porridge_can", 0.46, 1, 2), d("condensed_milk", 0.38, 1, 1) },
        { d("bint", 0.52, 1, 3), d("activated_carbon", 0.45, 2, 5) },
        { d("lighter", 0.42, 1, 1), d("canned_candle", 0.40, 1, 2) },
        { d("watch", 0.32, 1, 1), d("cards", 0.34, 1, 1), d("dice", 0.30, 1, 1) },
        { d("ordinary_clothes", 0.36, 1, 1), d("bag0", 0.28, 1, 1), d("bag1", 0.22, 1, 1) },
        { d("needle_rust", 0.30, 1, 2), d("bone_glue", 0.34, 1, 2) },
        { d("seed_potato", 0.24, 1, 3), d("seed_vegetable", 0.24, 1, 3) },
    },
    residential_locked = {
        { d("bottled_water", 0.72, 2, 4) },
        { d("beef_can", 0.52, 1, 2), d("stewed_meat", 0.42, 1, 2), d("jam", 0.40, 1, 1) },
        { d("vodka", 0.54, 1, 2), d("wine", 0.46, 1, 1) },
        { d("medicine3", 0.50, 1, 3), d("medicine1", 0.42, 1, 2), d("bint", 0.58, 2, 4) },
        { d("watch", 0.40, 1, 1), d("watch_rare", 0.14, 1, 1), d("jewelry", 0.16, 1, 1) },
        { d("flashlight1_discharged", 0.34, 1, 1), d("batteryaaa", 0.36, 1, 3) },
        { d("haversack", 0.26, 1, 1), d("bag1", 0.34, 1, 1) },
        { d("izh_broken", 0.14, 1, 1), d("tt_broken", 0.12, 1, 1), d("shotgun_ammo", 0.22, 2, 5) },
    },
    food_service = {
        { d("bottled_water", 0.68, 2, 4) },
        { d("kvas", 0.48, 1, 2), d("kompot", 0.45, 1, 2), d("milk", 0.36, 1, 2) },
        { d("stewed_meat", 0.46, 1, 2), d("sausage", 0.38, 1, 2), d("pryanik", 0.44, 1, 3) },
        { d("potato", 0.54, 2, 5), d("vegetable", 0.50, 2, 4), d("apple", 0.44, 2, 4) },
        { d("honey", 0.28, 1, 2), d("cheese", 0.32, 1, 2) },
        { d("fire_matches", 0.52, 1, 2), d("lighter", 0.36, 1, 1) },
        { d("x_can", 0.55, 1, 3), d("soap", 0.40, 1, 2) },
        { d("cooking_recipe", 0.12, 1, 1) },
    },
    medical = {
        { d("activated_carbon", 0.68, 3, 7) },
        { d("medicine6", 0.46, 1, 2), d("medicine7", 0.46, 1, 2) },
        { d("medicine8", 0.38, 1, 2), d("medicine9", 0.34, 1, 2) },
        { d("antirad", 0.32, 1, 2), d("potion_radiation", 0.28, 1, 2) },
        { d("stimulant", 0.22, 1, 1), d("energy_drink", 0.30, 1, 2) },
        { d("surgery_kit", 0.26, 1, 1), d("penicillin", 0.28, 1, 2) },
        { d("respirator", 0.34, 1, 1), d("gasmask_filter", 0.30, 1, 1) },
        { d("bottled_water", 0.55, 1, 3), d("alcohol", 0.48, 1, 2) },
    },
    automotive = {
        { d("oil", 0.64, 40, 120) },
        { d("spark_plug", 0.48, 1, 3), d("provoloka", 0.56, 2, 5) },
        { d("screw", 0.62, 3, 8), d("scrap_metal", 0.66, 3, 8) },
        { d("gas", 0.52, 800, 2500) },
        { d("cable", 0.38, 1, 3), d("accumulator_broken", 0.34, 1, 1) },
        { d("metal_plate", 0.36, 1, 3), d("lead", 0.34, 15, 40) },
        { d("repair_kit_transport", 0.12, 1, 1), d("hacksaw_rust", 0.14, 1, 1) },
        { d("welder_discharged", 0.05, 1, 1), d("blowtorch_off", 0.06, 1, 1) },
    },
    industrial = {
        { d("scrap_metal", 0.70, 4, 10), d("iron", 0.48, 2, 6) },
        { d("screw", 0.64, 3, 8), d("provoloka", 0.58, 2, 6) },
        { d("scrap_copper", 0.44, 2, 5), d("scrap_aluminium", 0.44, 2, 5) },
        { d("electrodes", 0.34, 2, 5), d("coil", 0.38, 1, 3), d("capacitor", 0.34, 1, 2) },
        { d("rubber", 0.48, 1, 3), d("bresent", 0.38, 1, 2) },
        { d("gasmask1_discharged", 0.24, 1, 1), d("gasmask_filter", 0.34, 1, 1) },
        { d("steel", 0.24, 1, 3), d("sulfuric_acid", 0.28, 1, 2) },
        { d("instruments_kit", 0.06, 1, 1), d("hacksaw", 0.08, 1, 1) },
    },
    science_edu = {
        { d("paper", 0.66, 3, 8), d("schoolbook", 0.52, 1, 2) },
        { d("dusty_book", 0.34, 1, 1), d("magazine", 0.38, 1, 2) },
        { d("electronic_part", 0.36, 1, 2), d("capacitor", 0.38, 1, 3) },
        { d("batteryaaa", 0.42, 1, 3), d("cable", 0.40, 1, 2) },
        { d("alcohol", 0.44, 1, 2), d("sulfuric_acid", 0.30, 1, 2) },
        { d("sulfur", 0.42, 25, 60), d("saltpeter", 0.42, 25, 60) },
        { d("respirator", 0.32, 1, 1), d("gasmask2_discharged", 0.16, 1, 1) },
        { d("seed_vegetable", 0.30, 1, 3), d("growfast", 0.16, 1, 1), d("instruments_kit2", 0.06, 1, 1) },
    },
    civic_office = {
        { d("paper", 0.68, 3, 8), d("magazine", 0.42, 1, 2) },
        { d("dusty_book", 0.32, 1, 1), d("post_package", 0.26, 1, 1) },
        { d("watch", 0.38, 1, 1), d("watch_rare", 0.14, 1, 1) },
        { d("jewelry", 0.18, 1, 2), d("gold", 0.08, 1, 1) },
        { d("lighter", 0.44, 1, 1), d("cigar", 0.24, 1, 2) },
        { d("whiskey", 0.24, 1, 1), d("vodka", 0.42, 1, 1) },
        { d("batteryaaa", 0.36, 1, 3), d("flashlight2_discharged", 0.22, 1, 1) },
        { d("pm_ammo", 0.24, 3, 7), d("tt_ammo", 0.22, 3, 6) },
    },
    atelier = {
        { d("needle_rust", 0.56, 1, 3), d("steel_needle", 0.20, 1, 1) },
        { d("prepared_skin", 0.40, 1, 3), d("thick_leather", 0.22, 1, 2) },
        { d("handmade_clothes", 0.38, 1, 1), d("tattered_clothes", 0.44, 1, 2) },
        { d("haversack", 0.28, 1, 1), d("road_bag", 0.20, 1, 1) },
        { d("soap", 0.48, 1, 2), d("bone_glue", 0.40, 1, 2) },
        { d("kitchen_knife", 0.14, 1, 1), d("knife", 0.10, 1, 1), d("cards", 0.28, 1, 1) },
    },
    electronics = {
        { d("capacitor", 0.52, 1, 3), d("coil", 0.52, 1, 3) },
        { d("provoloka", 0.60, 2, 6), d("scrap_copper", 0.50, 2, 5) },
        { d("batteryaaa", 0.48, 1, 4) },
        { d("flashlight1_discharged", 0.34, 1, 1), d("flashlight2_discharged", 0.24, 1, 1) },
        { d("electro_motor", 0.18, 1, 1), d("accumulator_broken", 0.28, 1, 1) },
        { d("instruments_kit2", 0.08, 1, 1), d("rare_vinyl", 0.14, 1, 1) },
    },
    commercial = {
        { d("bottled_water", 0.60, 1, 3) },
        { d("fire_matches", 0.54, 1, 3), d("lighter", 0.38, 1, 1) },
        { d("canned_candle", 0.44, 1, 2), d("torch", 0.36, 1, 1) },
        { d("screw", 0.52, 2, 6), d("provoloka", 0.48, 2, 5) },
        { d("bag1", 0.30, 1, 1), d("haversack", 0.22, 1, 1) },
        { d("knife", 0.14, 1, 1), d("fishing_rod", 0.18, 1, 1) },
        { d("soap", 0.48, 1, 2), d("batteryaaa", 0.32, 1, 2) },
    },
    hunting_police = {
        { d("pm_ammo", 0.48, 4, 10), d("nagant_ammo", 0.42, 4, 9) },
        { d("shotgun_ammo", 0.46, 3, 8), d("mosin_ammo", 0.38, 3, 7) },
        { d("pistol_parts", 0.30, 1, 2), d("rifle_parts", 0.26, 1, 2), d("weapons_parts", 0.32, 1, 2) },
        { d("lead", 0.46, 20, 50), d("shotgun_shell", 0.44, 4, 10), d("mosin_shell", 0.40, 4, 10) },
        { d("flashlight2_discharged", 0.30, 1, 1), d("respirator", 0.32, 1, 1) },
        { d("custom_vest", 0.12, 1, 1), d("military_clothes", 0.16, 1, 1) },
        { d("knife", 0.18, 1, 1), d("steel_knife", 0.06, 1, 1), d("repair_kit_weapon", 0.10, 1, 1) },
        { d("irp", 0.18, 1, 1), d("beef_can", 0.42, 1, 2) },
    },
    military_bunker = {
        { d("ak74_ammo", 0.56, 6, 14), d("mosin_ammo", 0.46, 4, 10) },
        { d("tt_ammo", 0.52, 5, 12), d("pm_ammo", 0.48, 5, 12) },
        { d("irp", 0.34, 1, 1), d("beef_can", 0.52, 1, 3), d("stewed_meat", 0.44, 1, 2) },
        { d("antirad", 0.40, 1, 2), d("medicine4", 0.42, 1, 2), d("bint", 0.58, 2, 4) },
        { d("gasmask_filter", 0.46, 1, 2), d("gasmask2_discharged", 0.24, 1, 1), d("ozk", 0.06, 1, 1) },
        { d("rgd", 0.22, 1, 2), d("f_1", 0.16, 1, 2), d("gunpowder_grenade", 0.26, 1, 2) },
        { d("weapons_parts", 0.38, 1, 3), d("assault_rifle_parts", 0.28, 1, 2), d("rifle_parts", 0.26, 1, 2) },
        { d("repair_kit_weapon", 0.14, 1, 1), d("plastic_explosives", 0.12, 1, 2), d("steel", 0.28, 2, 4) },
        { d("weapon_crate", 0.08, 1, 1), d("military_clothes", 0.20, 1, 1) },
    },
    bandit_camp = {
        { d("vodka", 0.58, 1, 2), d("moonshine", 0.46, 1, 2) },
        { d("sigaretes", 0.56, 1, 3), d("belomor", 0.60, 1, 3) },
        { d("tt_ammo", 0.42, 3, 8), d("shotgun_ammo", 0.40, 2, 6), d("pm_ammo", 0.42, 4, 8) },
        { d("cocktail_molotov", 0.34, 1, 2), d("gunpowder_grenade", 0.26, 1, 2) },
        { d("beef_can", 0.46, 1, 2), d("dryMeat", 0.42, 1, 3), d("salo", 0.38, 1, 2) },
        { d("weapons_parts", 0.26, 1, 2), d("knife", 0.18, 1, 1) },
        { d("copper_coin", 0.56, 4, 12), d("watch", 0.30, 1, 1), d("jewelry", 0.14, 1, 1) },
        { d("bint", 0.48, 1, 3), d("alcohol", 0.40, 1, 2) },
    },
    mutant_lair = {
        { d("bone", 0.72, 2, 6), d("chitin", 0.44, 1, 3) },
        { d("wax", 0.42, 1, 3), d("honey", 0.32, 1, 2), d("acid_gland", 0.34, 1, 2) },
        { d("trapie", 0.62, 2, 6), d("rags2", 0.54, 1, 3) },
        { d("scrap_metal", 0.52, 2, 6), d("copper_coin", 0.38, 2, 6) },
        { d("shotgun_ammo", 0.26, 2, 5), d("tt_ammo", 0.26, 3, 6) },
        { d("bag1", 0.22, 1, 1), d("flashlight1_discharged", 0.22, 1, 1) },
    },
    ruins_wreck = {
        { d("coal", 0.58, 2, 5), d("wood", 0.64, 2, 5) },
        { d("nail", 0.56, 2, 5), d("screw", 0.48, 2, 5), d("provoloka", 0.50, 2, 4) },
        { d("trapie", 0.62, 2, 6), d("rags2", 0.54, 1, 3) },
        { d("copper_coin", 0.42, 2, 6), d("polluted_water", 0.48, 1, 3) },
        { d("rope", 0.30, 1, 2), d("tape", 0.36, 1, 2) },
        { d("crowbar_rust", 0.08, 1, 1), d("shovel_rust", 0.08, 1, 1) },
    },
    road_vehicle = {
        { d("gas", 0.62, 400, 1800), d("diesel", 0.28, 600, 2200) },
        { d("oil", 0.52, 25, 80), d("rubber_part", 0.48, 1, 2) },
        { d("spark_plug", 0.42, 1, 2), d("auto_part", 0.34, 1, 1), d("moto_part", 0.38, 1, 1) },
        { d("tire", 0.26, 1, 1), d("accumulator_broken", 0.24, 1, 1) },
        { d("bottled_water", 0.40, 1, 2), d("bint", 0.38, 1, 2), d("sigaretes", 0.36, 1, 2) },
        { d("crowbar_rust", 0.06, 1, 1), d("instruments_kit_rust", 0.05, 1, 1) },
    },
}

-- Curated World Landmark Bonus Rows ({ itemId, { lo, hi }, chance })
local function lr(id, lo, hi, chance)
    return { id, { lo, hi }, chance }
end

local LANDMARK_POOLS = {
    bunker = {
        lr("irp", 1, 2, 0.80),
        lr("ak74_ammo", 8, 16, 0.75),
        lr("gasmask_filter", 1, 2, 0.70),
        lr("medicine4", 1, 2, 0.65),
        lr("weapons_parts", 1, 3, 0.55),
        lr("batteryaaa", 2, 4, 0.50),
        lr("repair_kit_weapon", 1, 1, 0.25),
    },
    bandit_base = {
        lr("ak74_ammo", 10, 25, 0.85),
        lr("shotgun_ammo", 6, 15, 0.80),
        lr("vodka", 2, 5, 0.75),
        lr("beef_can", 2, 5, 0.70),
        lr("weapons_parts", 2, 4, 0.60),
        lr("medicine3", 2, 4, 0.55),
        lr("rgd", 1, 3, 0.40),
    },
    checkpoint = {
        lr("tt_ammo", 5, 12, 0.80),
        lr("ak74_ammo", 5, 10, 0.65),
        lr("gasmask_filter", 1, 2, 0.65),
        lr("sigaretes", 1, 3, 0.70),
        lr("antirad", 1, 2, 0.55),
        lr("flashlight1_discharged", 1, 1, 0.45),
        lr("weapons_parts", 1, 2, 0.35),
    },
    medical = {
        lr("medicine1", 1, 2, 0.80),
        lr("medicine6", 1, 2, 0.70),
        lr("antirad", 1, 2, 0.65),
        lr("surgery_kit", 1, 1, 0.50),
        lr("stimulant", 1, 1, 0.35),
        lr("respirator", 1, 1, 0.55),
        lr("bottled_water", 2, 4, 0.75),
    },
    garage = {
        lr("oil", 40, 100, 0.85),
        lr("rubber_part", 1, 3, 0.75),
        lr("spark_plug", 1, 2, 0.65),
        lr("auto_part", 1, 2, 0.60),
        lr("scrap_metal", 4, 10, 0.80),
        lr("provoloka", 2, 5, 0.70),
        lr("crowbar_rust", 1, 1, 0.30),
        lr("accumulator_broken", 1, 1, 0.40),
    },
    school = {
        lr("schoolbook", 1, 2, 0.85),
        lr("paper", 3, 8, 0.80),
        lr("dusty_book", 1, 1, 0.55),
        lr("porridge_can", 1, 2, 0.65),
        lr("bint", 1, 3, 0.65),
        lr("batteryaaa", 1, 3, 0.50),
        lr("watch", 1, 1, 0.40),
        lr("bag1", 1, 1, 0.35),
    },
    hunter = {
        lr("gunpowder", 30, 70, 0.80),
        lr("capsule", 8, 16, 0.75),
        lr("mosin_ammo", 4, 8, 0.65),
        lr("shotgun_shell", 5, 12, 0.70),
        lr("prepared_skin", 1, 3, 0.60),
        lr("knife", 1, 1, 0.40),
        lr("rope", 1, 2, 0.65),
        lr("fire_matches", 1, 3, 0.75),
    },
    atelier = {
        lr("needle_rust", 1, 3, 0.80),
        lr("ordinary_clothes", 1, 2, 0.75),
        lr("bresent", 1, 2, 0.65),
        lr("rubber", 1, 2, 0.60),
        lr("soap", 1, 2, 0.70),
        lr("haversack", 1, 1, 0.45),
        lr("copper_coin", 4, 10, 0.65),
    },
    mutant_hive = {
        lr("wax", 3, 8, 0.85),
        lr("chitin", 2, 5, 0.80),
        lr("acid_gland", 2, 4, 0.70),
        lr("bone", 4, 10, 0.75),
    },
    house = {
        lr("fire_matches", 1, 2, 0.75),
        lr("porridge_can", 1, 2, 0.65),
        lr("bint", 1, 3, 0.65),
        lr("salt", 2, 4, 0.60),
        lr("soap", 1, 2, 0.55),
        lr("ordinary_clothes", 1, 1, 0.45),
        lr("watch", 1, 1, 0.35),
        lr("kitchen_knife", 1, 1, 0.22),
    },
}

-- ============================================================================
-- Archetype Classifiers (Measured against all 195 miniloc & 86 location IDs)
-- ============================================================================
local function hasSub(str, sub)
    return string.find(str, sub, 1, true) ~= nil
end

local function classifyMiniloc(id)
    if type(id) ~= "string" or id == "" or CONFIG.skipMinilocIds[id] then
        return nil
    end
    if id == "road_auto" then
        return "road_vehicle"
    end
    if hasSub(id, "militarybase") or hasSub(id, "bunker") or hasSub(id, "bomb_shelter")
       or id == "ch_bootcamp" or id == "ch_cache" or hasSub(id, "emba2_city_fight") then
        return "military_bunker"
    end
    if hasSub(id, "hunter_shop") or hasSub(id, "militia") then
        return "hunting_police"
    end
    if hasSub(id, "pharmacy") or hasSub(id, "clinic") or hasSub(id, "hospital") then
        return "medical"
    end
    if hasSub(id, "cafe") or hasSub(id, "cantina") or hasSub(id, "restaurant") or hasSub(id, "gastronome") then
        return "food_service"
    end
    if hasSub(id, "garage") or hasSub(id, "auto_workshop") or hasSub(id, "azs") or hasSub(id, "fire_station") then
        return "automotive"
    end
    if hasSub(id, "construction") or hasSub(id, "workplace") or hasSub(id, "factory") or hasSub(id, "zavod") then
        return "industrial"
    end
    if hasSub(id, "school") or hasSub(id, "technikum") or hasSub(id, "library")
       or hasSub(id, "printer") or hasSub(id, "institute") or hasSub(id, "biolab")
       or hasSub(id, "greenhouse") then
        return "science_edu"
    end
    if hasSub(id, "administration") or hasSub(id, "post_office") or hasSub(id, "bank") or id == "emba_square" then
        return "civic_office"
    end
    if hasSub(id, "atelier") then
        return "atelier"
    end
    if hasSub(id, "radio") then
        return "electronics"
    end
    if hasSub(id, "goods_shop") or hasSub(id, "goodshop") or id == "shop" or id == "stock" then
        return "commercial"
    end
    if id == "base_insect" or id == "base_bee" or id == "base_ant" then
        return "mutant_lair"
    end
    if hasSub(id, "bandit") or hasSub(id, "marauder") or hasSub(id, "mad_man")
       or id == "city_camp" or hasSub(id, "_miniloc_") then
        return "bandit_camp"
    end
    if hasSub(id, "ruin") or hasSub(id, "burned") or id == "crater" then
        return "ruins_wreck"
    end
    if hasSub(id, "house") then
        if hasSub(id, "lock") then
            return "residential_locked"
        end
        return "residential"
    end
    return "commercial"
end

local function classifyLandmark(id)
    if type(id) ~= "string" or id == "" or CONFIG.skipLandmarkIds[id] then
        return nil
    end
    if string.sub(id, 1, 6) == "biome_" then
        return nil
    end
    if hasSub(id, "bunker") then
        return "bunker"
    end
    if hasSub(id, "bandit") then
        return "bandit_base"
    end
    if hasSub(id, "checkpoint") then
        return "checkpoint"
    end
    if hasSub(id, "hospital") or hasSub(id, "clinic") or hasSub(id, "institute") or id == "zap_3" then
        return "medical"
    end
    if hasSub(id, "garage") or id == "Olenegorsk24" or id == "kan_photocentr" then
        return "garage"
    end
    if hasSub(id, "school") then
        return "school"
    end
    if hasSub(id, "hunt") then
        return "hunter"
    end
    if hasSub(id, "atelier") then
        return "atelier"
    end
    if hasSub(id, "beemother") or hasSub(id, "beehive") then
        return "mutant_hive"
    end
    return "house"
end

-- ============================================================================
-- Slot Inspection, Deduplication & Smart Multi-Item Pool Unpacking
-- ============================================================================
local function getDropId(drop)
    if type(drop) == "string" then
        return drop
    elseif type(drop) == "table" then
        local id = drop.id or drop[1]
        if type(id) == "string" and id ~= "" then
            return id
        end
    end
    return nil
end

local function cloneDrop(drop, chanceMult)
    if type(drop) == "string" then
        return { id = drop }
    end
    if type(drop) ~= "table" then
        return nil
    end
    local copy = {}
    for k, v in pairs(drop) do
        if k == "quantity" and type(v) == "table" then
            copy.quantity = { v[1], v[2] }
        else
            copy[k] = v
        end
    end
    if chanceMult and type(copy.chance) == "number" then
        local scaled = floor(copy.chance * chanceMult * 1000 + 0.5) / 1000
        copy.chance = max(0.005, min(0.98, scaled))
    end
    return copy
end

local function collectSeenIdsInMiniloc(itemList)
    local seen = {}
    for _, slot in ipairs(itemList) do
        if type(slot) == "table" then
            for _, drop in ipairs(slot) do
                local id = getDropId(drop)
                if id then
                    seen[id] = true
                end
            end
        end
    end
    return seen
end

local function isVariantOnlySlot(slot)
    if type(slot) ~= "table" or #slot == 0 then
        return true
    end
    for _, drop in ipairs(slot) do
        local id = getDropId(drop)
        if not id then
            return true
        end
        local matchedPrefix = false
        for _, pref in ipairs(VARIANT_POOL_PREFIXES) do
            if string.sub(id, 1, #pref) == pref then
                matchedPrefix = true
                break
            end
        end
        if not matchedPrefix then
            return false
        end
    end
    return true
end

-- A slot holding any drop without `chance` is a vanilla rare-find slot (guitar, samovar,
-- bayan, skeleton...). Those resolve through the worth budget; splitting them would double
-- the building's rare-find rolls, so they stay whole.
local function slotHasUnchancedDrop(slot)
    if type(slot) ~= "table" then
        return false
    end
    for _, drop in ipairs(slot) do
        if type(drop) == "string" then
            return true
        end
        if type(drop) == "table" and type(drop.chance) ~= "number" then
            return true
        end
    end
    return false
end

-- Deterministic 0..1 roll for patch-time decisions (unique world landmarks).
local function hashString(s)
    local h = 0
    for i = 1, #s do
        h = (h * 31 + string.byte(s, i)) % 1000003
    end
    return h
end

local function hashRoll(key)
    local h = hashString(key)
    h = (h * 7919 + 104729) % 1000003
    return (h % 10000) / 10000
end

local function isItemValidIfBooted(itemId)
    if type(itemId) ~= "string" or itemId == "" then
        return false
    end
    local m = _G.main
    if type(m) == "table" and type(m.itemlist) == "table"
       and type(m.itemlist.table) == "table" and next(m.itemlist.table) ~= nil
       and type(m.itemlist.get) == "function" then
        local ok, obj = pcall(m.itemlist.get, m.itemlist, itemId)
        return ok and obj ~= nil
    end
    return true
end

local function unpackCrampedVanillaSlots(entry, targetCap)
    local itemList = entry.itemList
    local origCount = #itemList
    if origCount <= 1 then
        return 0
    end
    local added = 0
    -- Iterate only original slot indices 1..origCount and keep sub-slot 1 in place
    -- so seasonal replaceItemListSlot[k].pos indices never shift.
    for sIdx = 1, origCount do
        if #itemList >= targetCap - 2 then
            break
        end
        local slot = itemList[sIdx]
        if type(slot) == "table" and #slot >= 3 and not isVariantOnlySlot(slot)
           and not slotHasUnchancedDrop(slot) then
            local splitAt = ceil(#slot * 0.5)
            if splitAt >= 1 and splitAt < #slot then
                local keep, extra = {}, {}
                for j = 1, #slot do
                    if j <= splitAt then
                        keep[#keep + 1] = cloneDrop(slot[j], CONFIG.splitChanceScale)
                    else
                        extra[#extra + 1] = cloneDrop(slot[j], CONFIG.splitChanceScale)
                    end
                end
                if #keep > 0 and #extra > 0 then
                    itemList[sIdx] = keep
                    itemList[#itemList + 1] = extra
                    added = added + 1
                end
            end
        end
    end
    return added
end

local function appendCuratedVanillaSlots(entry, archetype, targetSlots)
    local pool = ARCHETYPE_POOLS[archetype]
    if type(pool) ~= "table" then
        return 0
    end
    local itemList = entry.itemList
    local seen = collectSeenIdsInMiniloc(itemList)
    local added = 0
    for _, slotSpec in ipairs(pool) do
        if #itemList >= targetSlots then
            break
        end
        local filtered = {}
        for _, drop in ipairs(slotSpec) do
            if type(drop) == "table" and drop.id and not seen[drop.id] and isItemValidIfBooted(drop.id) then
                local c = cloneDrop(drop, nil)
                if c then
                    filtered[#filtered + 1] = c
                    seen[drop.id] = true
                end
            end
        end
        if #filtered > 0 then
            itemList[#itemList + 1] = filtered
            added = added + 1
        end
    end
    return added
end

-- ============================================================================
-- Card-Count Rolls (v1.1.0)
-- ============================================================================
-- Cards past the soft cap: first card at overflowChance, each further one at
-- overflowChainChance, never more than maxOverflowCards. rng() returns 0 <= x < 1.
local function rollOverflowCount(overflowChance, rng, maxCards)
    maxCards = maxCards or CONFIG.maxOverflowCards
    if maxCards <= 0 or rng() >= overflowChance then
        return 0
    end
    local n = 1
    while n < maxCards and rng() < CONFIG.overflowChainChance do
        n = n + 1
    end
    return n
end

-- World landmarks are unique sites, so a deterministic per-id roll at patch time is
-- indistinguishable from a live roll and needs no runtime hook.
local function rollLandmarkRowCap(id, arch, origRows, target)
    local salt = 0
    local function rng()
        salt = salt + 1
        return hashRoll(id .. "#" .. salt)
    end
    local cap = origRows
    local soft = max(CONFIG.softCardCap, origRows)
    for _ = origRows + 1, soft do
        if rng() < CONFIG.fillChance then
            cap = cap + 1
        end
    end
    local oc = CONFIG.landmarkOverflowChanceByArchetype[arch] or CONFIG.defaultOverflowChance
    cap = cap + rollOverflowCount(oc, rng)
    return min(cap, max(target, origRows))
end

-- The engine's math.random is a CRT LCG: after math.randomseed(s) the k-th draw moves
-- almost linearly with s (measured in-engine: draw 11 = 204,205,206,208,209,210 for
-- s = 1001..1006), and getAreaLootList seeds neighbouring buildings with neighbouring
-- values. Three draws from the seeded stream keep the result stable per building; hashing
-- them with the id into a Park-Miller stream breaks the cross-building correlation.
local PM_MOD = 2147483647

local function newBuildingRng(id)
    local d1, d2, d3 = math.random(32767), math.random(32767), math.random(32767)
    local state = hashString(id .. ":" .. d1 .. ":" .. d2 .. ":" .. d3) + 1
    local function nextUnit()
        state = (state * 48271) % PM_MOD
        return (state - 1) / (PM_MOD - 1)
    end
    for _ = 1, 4 do
        nextUnit()
    end
    return nextUnit
end

-- Returns the slot indices past the vanilla base that this building instance shows.
local function rollBuildingBonusSlots(id, baseSlots, totalSlots)
    local rng = newBuildingRng(id)
    local bonus = {}
    for i = baseSlots + 1, totalSlots do
        bonus[#bonus + 1] = i
    end
    for i = #bonus, 2, -1 do
        local j = min(i, floor(rng() * i) + 1)
        bonus[i], bonus[j] = bonus[j], bonus[i]
    end

    local keep = {}
    local cursor = 1
    local fillSeats = max(0, CONFIG.softCardCap - baseSlots)
    for _ = 1, fillSeats do
        if cursor > #bonus then
            break
        end
        if rng() < CONFIG.fillChance then
            keep[bonus[cursor]] = true
        end
        cursor = cursor + 1
    end

    local arch = classifyMiniloc(id)
    local oc = (arch and CONFIG.overflowChanceByArchetype[arch]) or CONFIG.defaultOverflowChance
    local maxCards = CONFIG.maxOverflowCards
    if baseSlots > CONFIG.softCardCap then
        -- Vanilla already ships this building past 8 cards; add little on top.
        oc = oc * CONFIG.bigBaseOverflowScale
        maxCards = CONFIG.bigBaseMaxOverflowCards
    end
    local overflow = 0
    if cursor <= #bonus then
        overflow = rollOverflowCount(oc, rng, maxCards)
    end
    for _ = 1, overflow do
        if cursor > #bonus then
            break
        end
        keep[bonus[cursor]] = true
        cursor = cursor + 1
    end
    return keep, overflow
end

-- ============================================================================
-- Pillar 1 & 2: Vanilla Building & Landmark Loot Hooks
-- ============================================================================
local function patchMinilocLootList(list)
    if type(list) ~= "table" or rawget(list, "__abundant_scavenging_applied") then
        return list
    end
    list.__abundant_scavenging_applied = true

    for _, entry in ipairs(list) do
        if type(entry) == "table" and type(entry.id) == "string" and type(entry.itemList) == "table" then
            local arch = classifyMiniloc(entry.id)
            if arch then
                local origSlots = #entry.itemList
                BASE_SLOT_COUNTS[entry.id] = origSlots
                if type(entry.worth) == "number" then
                    BASE_MINILOC_WORTH[entry.id] = entry.worth
                end

                local target = CONFIG.targetSlotsByArchetype[arch] or 14
                if hasSub(entry.id, "lock") and target < 15 then
                    target = target + 1
                end
                if origSlots >= target then
                    target = origSlots + 3
                end

                local unpacked = unpackCrampedVanillaSlots(entry, target)
                local curated = appendCuratedVanillaSlots(entry, arch, target)
                local deltaSlots = unpacked + curated
                if deltaSlots > 0 then
                    STATS.minilocPatched = STATS.minilocPatched + 1
                    STATS.slotsUnpacked = STATS.slotsUnpacked + unpacked
                    STATS.vanillaSlotsAdded = STATS.vanillaSlotsAdded + curated
                    if type(entry.worth) == "number" then
                        entry.worth = entry.worth + deltaSlots * CONFIG.worthBufferPerSlot
                    end
                end
            end
        end
    end

    ModAPI.log(string.format(
        "%s: expanded %d building tables (+%d unpacked slots, +%d archetype slots)",
        MOD_ID, STATS.minilocPatched, STATS.slotsUnpacked, STATS.vanillaSlotsAdded
    ))
    return list
end

local function patchLocationLootList(list)
    if type(list) ~= "table" or rawget(list, "__abundant_scavenging_applied") then
        return list
    end
    list.__abundant_scavenging_applied = true

    for _, entry in ipairs(list) do
        if type(entry) == "table" and type(entry.id) == "string" and type(entry.itemList) == "table" then
            local arch = classifyLandmark(entry.id)
            local pool = arch and LANDMARK_POOLS[arch]
            if pool and #entry.itemList >= 2 then
                local origRows = #entry.itemList
                LANDMARK_BASE_ROWS[entry.id] = origRows
                local target = CONFIG.landmarkTargetByArchetype[arch] or 11
                local cap = rollLandmarkRowCap(entry.id, arch, origRows, target)
                local seen = {}
                for _, row in ipairs(entry.itemList) do
                    local id = getDropId(row)
                    if id then
                        seen[id] = true
                    end
                end
                -- Rotate the curated pool per landmark so capped sites still differ.
                local offset = hashString(entry.id .. ":pool") % #pool
                local addedHere = 0
                for k = 1, #pool do
                    if #entry.itemList >= cap then
                        break
                    end
                    local rowSpec = pool[((offset + k - 1) % #pool) + 1]
                    local rId = rowSpec[1]
                    if rId and not seen[rId] and isItemValidIfBooted(rId) then
                        local q = rowSpec[2]
                        local qtyCopy = type(q) == "table" and { q[1], q[2] } or q
                        entry.itemList[#entry.itemList + 1] = { rId, qtyCopy, rowSpec[3] or 0.65 }
                        seen[rId] = true
                        addedHere = addedHere + 1
                    end
                end
                if addedHere > 0 then
                    STATS.landmarksPatched = STATS.landmarksPatched + 1
                    STATS.landmarkRowsAdded = STATS.landmarkRowsAdded + addedHere
                    STATS.landmarkBonusRows = STATS.landmarkBonusRows + addedHere
                end
                if #entry.itemList > max(CONFIG.softCardCap, origRows) then
                    STATS.landmarkOverflowSites = STATS.landmarkOverflowSites + 1
                end
            end
        end
    end

    ModAPI.log(string.format(
        "%s: expanded %d world landmarks (+%d scavenging rows)",
        MOD_ID, STATS.landmarksPatched, STATS.landmarkRowsAdded
    ))
    return list
end

ModAPI.onModule(CONFIG.minilocModule, patchMinilocLootList)
if package.loaded[CONFIG.minilocModule] then
    patchMinilocLootList(package.loaded[CONFIG.minilocModule])
end

ModAPI.onModule(CONFIG.locationModule, patchLocationLootList)
if package.loaded[CONFIG.locationModule] then
    patchLocationLootList(package.loaded[CONFIG.locationModule])
end

-- ============================================================================
-- Pillar 3: Dynamic Cross-Mod Item Discovery, Distribution & Worth Compensation
-- ============================================================================
local SCAVENGE_ITEM_MODULES = {
    { kind = "ammo",       mod = "lib.items.obj_list.ammo" },
    { kind = "weapon",     mod = "lib.items.obj_list.weapon" },
    { kind = "medicine",   mod = "lib.items.obj_list.medicine" },
    { kind = "food",       mod = "lib.items.obj_list.food" },
    { kind = "drink",      mod = "lib.items.obj_list.drink" },
    { kind = "armor",      mod = "lib.items.obj_list.armor" },
    { kind = "equipment",  mod = "lib.items.obj_list.equipment" },
    { kind = "instrument", mod = "lib.items.obj_list.instrument" },
    { kind = "component",  mod = "lib.items.obj_list.component" },
}

local function collectCollectionIds()
    local set = {}
    local coll = package.loaded["lib.camp.obj_list.camp_collection_list"]
    if type(coll) == "table" then
        for _, c in ipairs(coll) do
            if type(c) == "table" and type(c.id) == "string" then
                set[c.id] = true
            end
        end
    end
    return set
end

local function isExcludedModItem(id, def, collectionSet)
    if type(id) ~= "string" or id == "" or VANILLA_ITEM_IDS[id] or EXCLUDED_MOD_ITEMS[id] then
        return true
    end
    if collectionSet[id] then
        return true
    end
    for _, pref in ipairs(EXCLUDED_MOD_PREFIXES) do
        if string.sub(id, 1, #pref) == pref then
            return true
        end
    end
    if string.sub(id, -7) == "_broken" or string.sub(id, -5) == "_dual" or string.sub(id, -11) == "_discharged" then
        return true
    end
    if type(def) == "table" then
        if def.notDrop == true or def.isHideUI == true or def.isCaps == true or def.template == "service" or def.template == "quest" then
            return true
        end
        if type(def.tagTable) == "table" and (def.tagTable.category_quest or def.tagTable.not_drop) then
            return true
        end
    end
    local liveObj = _G.main and _G.main.itemlist and type(_G.main.itemlist.get) == "function" and _G.main.itemlist:get(id) or nil
    if type(liveObj) == "table" and (liveObj.isHideUI == true or liveObj.notDrop == true) then
        return true
    end
    if type(_G.RealisticCalibers) == "table" and type(_G.RealisticCalibers.isCaliberHidden) == "function" and _G.RealisticCalibers.isCaliberHidden(id) then
        return true
    end
    if type(_G.RealisticCalibersHardcore) == "table" and type(_G.RealisticCalibersHardcore.isAmmoHidden) == "function" and _G.RealisticCalibersHardcore.isAmmoHidden(id) then
        return true
    end
    if not isItemValidIfBooted(id) then
        return true
    end
    return false
end

local function hasTag(def, tag)
    if type(def) ~= "table" then
        return false
    end
    if type(def.tagTable) == "table" and def.tagTable[tag] then
        return true
    end
    if type(def.addTags) == "table" then
        for _, t in ipairs(def.addTags) do
            if t == tag then
                return true
            end
        end
    end
    return false
end

local function discoverModdedItems()
    local collectionSet = collectCollectionIds()
    local buckets = {
        ammo_civ = {},
        ammo_mil = {},
        shell = {},
        weapon_civ = {},
        weapon_mil = {},
        medicine = {},
        food_drink = {},
        armor_civ = {},
        armor_mil = {},
        industrial_part = {},
    }
    local seen = {}
    local total = 0

    for _, spec in ipairs(SCAVENGE_ITEM_MODULES) do
        local tbl = package.loaded[spec.mod]
        if type(tbl) == "table" then
            for _, raw in ipairs(tbl) do
                local id = type(raw) == "table" and raw.id or nil
                if id and not seen[id] and not isExcludedModItem(id, raw, collectionSet) then
                    seen[id] = true
                    total = total + 1
                    local liveObj = (_G.main and _G.main.itemlist and type(_G.main.itemlist.get) == "function"
                        and _G.main.itemlist:get(id)) or raw
                    local rank = tonumber(raw.rank or (liveObj and liveObj.rank)) or 2

                    if spec.kind == "ammo" then
                        if rank >= 4 then
                            buckets.ammo_mil[#buckets.ammo_mil + 1] = d(id, 0.22, 4, 12)
                        else
                            buckets.ammo_civ[#buckets.ammo_civ + 1] = d(id, 0.28, 5, 14)
                        end
                    elseif spec.kind == "weapon" then
                        local ch = rank >= 5 and 0.025 or (rank >= 4 and 0.038 or 0.05)
                        if hasTag(raw, "shotgun_tag") or hasTag(raw, "pistol_tag") or rank <= 3 then
                            buckets.weapon_civ[#buckets.weapon_civ + 1] = d(id, ch, 1, 1)
                        else
                            buckets.weapon_mil[#buckets.weapon_mil + 1] = d(id, ch, 1, 1)
                        end
                    elseif spec.kind == "medicine" then
                        local ch = rank >= 4 and 0.14 or 0.22
                        buckets.medicine[#buckets.medicine + 1] = d(id, ch, 1, 1)
                    elseif spec.kind == "food" or spec.kind == "drink" then
                        buckets.food_drink[#buckets.food_drink + 1] = d(id, 0.24, 1, 2)
                    elseif spec.kind == "armor" or spec.kind == "equipment" then
                        local ch = rank >= 4 and 0.035 or 0.06
                        if rank >= 4 then
                            buckets.armor_mil[#buckets.armor_mil + 1] = d(id, ch, 1, 1)
                        else
                            buckets.armor_civ[#buckets.armor_civ + 1] = d(id, ch, 1, 1)
                        end
                    elseif spec.kind == "component" and raw.template == "shell" then
                        buckets.shell[#buckets.shell + 1] = d(id, 0.26, 3, 10)
                    else
                        buckets.industrial_part[#buckets.industrial_part + 1] = d(id, 0.16, 1, 2)
                    end
                end
            end
        end
    end

    STATS.moddedItemsDiscovered = total
    return buckets, total
end

local function buildRotatedModSlots(pool, entryId, seen, maxSlots, groupSize)
    local avail = {}
    for _, drop in ipairs(pool) do
        if not seen[drop.id] then
            avail[#avail + 1] = drop
        end
    end
    if #avail == 0 or maxSlots <= 0 then
        return {}
    end
    local offset = hashString(entryId) % #avail
    local out = {}
    local idx = 1
    for _ = 1, maxSlots do
        if idx > #avail then
            break
        end
        local slot = {}
        for _ = 1, groupSize do
            if idx > #avail then
                break
            end
            local pick = avail[((offset + idx - 1) % #avail) + 1]
            if not seen[pick.id] then
                slot[#slot + 1] = cloneDrop(pick, nil)
                seen[pick.id] = true
            end
            idx = idx + 1
        end
        if #slot > 0 then
            out[#out + 1] = slot
        end
    end
    return out
end

local function unpackModdedMultiSlots(itemList)
    local origLen = #itemList
    local splitCount = 0
    for i = 1, origLen do
        local slot = itemList[i]
        if type(slot) == "table" and #slot >= 3 then
            local allModded = true
            for _, drop in ipairs(slot) do
                local id = getDropId(drop)
                if not id or VANILLA_ITEM_IDS[id] then
                    allModded = false
                    break
                end
            end
            if allModded then
                local mid = ceil(#slot * 0.5)
                local left, right = {}, {}
                for j = 1, #slot do
                    if j <= mid then
                        left[#left + 1] = cloneDrop(slot[j], nil)
                    else
                        right[#right + 1] = cloneDrop(slot[j], nil)
                    end
                end
                if #left > 0 and #right > 0 then
                    itemList[i] = left
                    itemList[#itemList + 1] = right
                    splitCount = splitCount + 1
                end
            end
        end
    end
    return splitCount
end

local ARCHETYPE_MOD_BUCKETS = {
    military_bunker = { { "weapon_mil", 2, 3 }, { "ammo_mil", 1, 2 }, { "armor_mil", 1, 2 }, { "medicine", 1, 2 } },
    hunting_police  = { { "weapon_civ", 2, 3 }, { "ammo_civ", 1, 2 }, { "shell", 1, 3 } },
    bandit_camp     = { { "weapon_civ", 1, 3 }, { "ammo_civ", 1, 2 }, { "food_drink", 1, 2 } },
    medical         = { { "medicine", 2, 2 } },
    science_edu     = { { "medicine", 1, 2 }, { "industrial_part", 1, 2 } },
    food_service    = { { "food_drink", 2, 2 } },
    residential_locked = { { "food_drink", 1, 2 }, { "weapon_civ", 1, 3 }, { "medicine", 1, 2 } },
    automotive      = { { "industrial_part", 1, 2 }, { "shell", 1, 3 } },
    industrial      = { { "industrial_part", 2, 2 } },
    atelier         = { { "armor_civ", 1, 2 } },
    commercial      = { { "food_drink", 1, 2 }, { "armor_civ", 1, 2 } },
}

local LANDMARK_MOD_BUCKETS = {
    bunker      = { "weapon_mil", "ammo_mil", "medicine" },
    bandit_base = { "weapon_civ", "ammo_civ", "ammo_mil" },
    checkpoint  = { "ammo_mil", "medicine" },
    medical     = { "medicine" },
    hunter      = { "weapon_civ", "ammo_civ", "shell" },
    garage      = { "industrial_part" },
    house       = { "food_drink" },
}

local moddedIntegrationApplied = false

local function integrateModdedItemsIntoTables(minilocIter, locationIter)
    if moddedIntegrationApplied then
        return
    end
    local buckets, totalFound = discoverModdedItems()
    if totalFound == 0 then
        return
    end
    moddedIntegrationApplied = true

    for _, entry in ipairs(minilocIter) do
        if type(entry) == "table" and type(entry.id) == "string" and type(entry.itemList) == "table" then
            STATS.moddedSlotsUnpacked = STATS.moddedSlotsUnpacked + unpackModdedMultiSlots(entry.itemList)
            local arch = classifyMiniloc(entry.id)
            local rules = arch and ARCHETYPE_MOD_BUCKETS[arch]
            if rules then
                local seen = collectSeenIdsInMiniloc(entry.itemList)
                local budget = CONFIG.maxModdedSlotsPerBuilding
                for _, rule in ipairs(rules) do
                    if budget <= 0 then
                        break
                    end
                    local bPool = buckets[rule[1]]
                    if bPool and #bPool > 0 then
                        local want = min(budget, rule[2])
                        local newSlots = buildRotatedModSlots(bPool, entry.id, seen, want, rule[3])
                        for _, s in ipairs(newSlots) do
                            entry.itemList[#entry.itemList + 1] = s
                            budget = budget - 1
                            STATS.moddedSlotsAdded = STATS.moddedSlotsAdded + 1
                        end
                    end
                end
            end
        end
    end

    for _, entry in ipairs(locationIter) do
        if type(entry) == "table" and type(entry.id) == "string" and type(entry.itemList) == "table" and #entry.itemList >= 2 then
            local arch = classifyLandmark(entry.id)
            local bNames = arch and LANDMARK_MOD_BUCKETS[arch]
            local baseRows = LANDMARK_BASE_ROWS[entry.id]
            -- Modded rows take over rolled bonus seats (never add seats), so the site's
            -- card count stays what rollLandmarkRowCap decided.
            if bNames and baseRows and #entry.itemList > baseRows then
                local seen = {}
                for _, row in ipairs(entry.itemList) do
                    local id = getDropId(row)
                    if id then
                        seen[id] = true
                    end
                end
                local swapped = 0
                local seat = #entry.itemList
                for _, bName in ipairs(bNames) do
                    if swapped >= CONFIG.maxModdedRowsPerLandmark or seat <= baseRows then
                        break
                    end
                    local pool = buckets[bName]
                    if pool and #pool > 0 and hashRoll(entry.id .. ":mod:" .. bName) < 0.5 then
                        local pick = pool[(hashString(entry.id .. bName) % #pool) + 1]
                        if pick and not seen[pick.id] then
                            local qty = pick.quantity and { pick.quantity[1], pick.quantity[2] } or { 1, 1 }
                            local ch = max(0.06, min(0.65, (pick.chance or 0.15) * 1.35))
                            entry.itemList[seat] = { pick.id, qty, ch }
                            seen[pick.id] = true
                            seat = seat - 1
                            swapped = swapped + 1
                            STATS.moddedLandmarkRowsAdded = STATS.moddedLandmarkRowsAdded + 1
                        end
                    end
                end
            end
        end
    end

    ModAPI.log(string.format(
        "%s: integrated %d modded item(s) (+%d building slots, +%d unpacked mod slots, +%d landmark rows)",
        MOD_ID, totalFound, STATS.moddedSlotsAdded, STATS.moddedSlotsUnpacked, STATS.moddedLandmarkRowsAdded
    ))
end

local worthCompensationDone = false

local function compensateAllMinilocWorth()
    if worthCompensationDone then
        return
    end
    local m = _G.main
    if not (type(m) == "table" and type(m.loot) == "table" and type(m.loot.miniloc) == "table"
            and type(m.loot.miniloc.table) == "table" and next(m.loot.miniloc.table) ~= nil
            and type(m.itemlist) == "table" and type(m.itemlist.table) == "table"
            and next(m.itemlist.table) ~= nil) then
        return
    end
    worthCompensationDone = true
    local configWorth = CONFIG.defaultMinilocWorth
    if type(m.miniloc) == "table" and type(m.miniloc.config) == "table" and type(m.miniloc.config.get) == "function" then
        local okCfg, cfgW = pcall(m.miniloc.config.get, m.miniloc.config, "locationWorth")
        if okCfg and type(cfgW) == "number" and cfgW > 0 then
            configWorth = cfgW
        end
    end
    local adjusted = 0
    for id, lootObj in pairs(m.loot.miniloc.table) do
        if type(lootObj) == "table" and type(lootObj.itemList) == "table"
           and type(lootObj.getItemWorth) == "function" and not CONFIG.skipMinilocIds[id] then
            local baseSlots = BASE_SLOT_COUNTS[id]
            local baseWorth = BASE_MINILOC_WORTH[id]
            if baseSlots and type(baseWorth) ~= "number" then
                baseWorth = configWorth   -- vanilla getWorth falls back to config.locationWorth
                BASE_MINILOC_WORTH[id] = baseWorth
            end
            if baseSlots and type(baseWorth) == "number" and #lootObj.itemList > baseSlots then
                local extraExpectedWorth = 0
                local perSlot = {}
                SLOT_EXTRA_WORTH[id] = perSlot
                for sIdx = baseSlots + 1, #lootObj.itemList do
                    local slot = lootObj.itemList[sIdx]
                    if type(slot) == "table" and #slot > 0 then
                        local slotAvg = 0
                        local chancedCount = 0
                        for _, drop in ipairs(slot) do
                            local dId = getDropId(drop)
                            local ch = type(drop) == "table" and tonumber(drop.chance) or nil
                            if dId and ch and ch > 0 then
                                local okW, w = pcall(lootObj.getItemWorth, lootObj, { itemId = dId, itemInfo = drop })
                                if okW and type(w) == "number" and w > 0 then
                                    slotAvg = slotAvg + ch * w
                                    chancedCount = chancedCount + 1
                                end
                            end
                        end
                        if chancedCount > 0 then
                            perSlot[sIdx] = slotAvg / chancedCount
                            extraExpectedWorth = extraExpectedWorth + perSlot[sIdx]
                        end
                    end
                end
                local targetWorth = ceil(baseWorth + extraExpectedWorth)
                if targetWorth > baseWorth then
                    lootObj.worth = targetWorth
                    adjusted = adjusted + 1
                end
            end
        end
    end
    STATS.worthCompensated = adjusted
end

local function collectClassObjects(classHolder)
    local out = {}
    if type(classHolder) == "table" and type(classHolder.table) == "table" then
        for _, obj in pairs(classHolder.table) do
            if type(obj) == "table" then
                out[#out + 1] = obj
            end
        end
    end
    return out
end

local function packResults(...)
    return { n = select("#", ...), ... }
end

-- Swap a loot object's itemList (and worth) for this instance's rolled subset while
-- vanilla getLootList runs. Base slots 1..N keep their indices so seasonal
-- replaceItemListSlot[k].pos overrides still land on the right slot.
local function rollObjectSlotView(obj, swaps)
    local id = obj.id
    local baseSlots = type(id) == "string" and BASE_SLOT_COUNTS[id] or nil
    local list = rawget(obj, "itemList")
    if not baseSlots or type(list) ~= "table" or #list <= baseSlots then
        return
    end
    local keep, overflow = rollBuildingBonusSlots(id, baseSlots, #list)
    local view = {}
    for i = 1, baseSlots do
        view[#view + 1] = list[i]
    end
    local shownBonus = 0
    for i = baseSlots + 1, #list do
        if keep[i] then
            view[#view + 1] = list[i]
            shownBonus = shownBonus + 1
        end
    end

    local swap = { obj = obj, itemList = list, worth = rawget(obj, "worth") }
    swaps[#swaps + 1] = swap
    rawset(obj, "itemList", view)

    local perSlot = SLOT_EXTRA_WORTH[id]
    local baseWorth = BASE_MINILOC_WORTH[id]
    if perSlot and type(baseWorth) == "number" then
        local w = baseWorth
        for i in pairs(keep) do
            w = w + (perSlot[i] or 0)
        end
        rawset(obj, "worth", ceil(w))
    end

    STATS.buildingRolls = STATS.buildingRolls + 1
    STATS.buildingBonusCards = STATS.buildingBonusCards + shownBonus
    if overflow > 0 then
        STATS.buildingOverflowRolls = STATS.buildingOverflowRolls + 1
    end
end

local function applyRolledSlotView(selfObj, area)
    if type(selfObj) ~= "table" or type(area) ~= "table" or type(area.getMinilocLootId) ~= "function" then
        return nil
    end
    local holder = selfObj.miniloc
    if type(holder) ~= "table" or type(holder.get) ~= "function" then
        return nil
    end
    local okId, lootId = pcall(area.getMinilocLootId, area)
    if not okId or lootId == nil then
        return nil
    end
    local swaps = {}
    local visited = {}
    local obj = holder:get(lootId)
    -- getSlotList follows copyFrom into the source building's slots; roll those too.
    for _ = 1, 4 do
        if type(obj) ~= "table" or visited[obj] then
            break
        end
        visited[obj] = true
        rollObjectSlotView(obj, swaps)
        local src = obj.copyFrom
        if src == nil then
            break
        end
        obj = holder:get(src)
    end
    return swaps
end

local function restoreSlotView(swaps)
    if type(swaps) ~= "table" then
        return
    end
    for i = #swaps, 1, -1 do
        local s = swaps[i]
        rawset(s.obj, "itemList", s.itemList)
        rawset(s.obj, "worth", s.worth)
    end
end

if type(ModAPI.wrapMethod) == "function" then
    ModAPI.wrapMethod(CONFIG.lootLogicModule, "initAll", function(orig, selfObj, ...)
        local res = { orig(selfObj, ...) }
        if type(selfObj) == "table" then
            local mList = collectClassObjects(selfObj.miniloc)
            local lList = collectClassObjects(selfObj.location)
            if #mList > 0 or #lList > 0 then
                pcall(integrateModdedItemsIntoTables, mList, lList)
            end
        end
        return unpack(res)
    end)

    ModAPI.wrapMethod(CONFIG.lootLogicModule, "getMinilocLoot", function(orig, selfObj, area, ...)
        if not worthCompensationDone then
            pcall(compensateAllMinilocWorth)
        end
        local okView, swaps = pcall(applyRolledSlotView, selfObj, area)
        if not okView then
            swaps = nil
        end
        local res = packResults(pcall(orig, selfObj, area, ...))
        restoreSlotView(swaps)
        if not res[1] then
            error(res[2], 0)
        end
        return unpack(res, 2, res.n)
    end)
end

ModAPI.onGameBoot(function()
    local fw, label = resolveLootFramework()
    if fw then
        STATS.frameworkDetected = true
        STATS.frameworkId = label
    else
        ModAPI.log(MOD_ID .. ": WARNING geiger_loot_ui_framework / dayr_loot_ui_framework not detected; enable Loot UI Framework for scrollable >8-card grids")
    end

    local m = _G.main
    if type(m) == "table" and type(m.loot) == "table" then
        local mList = collectClassObjects(m.loot.miniloc)
        local lList = collectClassObjects(m.loot.location)
        if #mList > 0 or #lList > 0 then
            pcall(integrateModdedItemsIntoTables, mList, lList)
        end
    else
        local rawMiniloc = package.loaded[CONFIG.minilocModule]
        local rawLocation = package.loaded[CONFIG.locationModule]
        if type(rawMiniloc) == "table" or type(rawLocation) == "table" then
            pcall(integrateModdedItemsIntoTables, rawMiniloc or {}, rawLocation or {})
        end
    end

    pcall(compensateAllMinilocWorth)
end)

-- ============================================================================
-- Pillar 4: Search-Step Auto-Scroll & VFX Container Sync for >8 Cards
-- ============================================================================
local function scrollLootSurfaceToCard(screen, stepId)
    if type(screen) ~= "table" or type(stepId) ~= "number" then
        return
    end
    local s = screen._dayrLootScroll
    if not (type(s) == "table" and s.active == true and type(s.maxScroll) == "number" and s.maxScroll > 0
            and type(s.metrics) == "table" and s.contentGroup and s.contentGroup.removeSelf) then
        return
    end
    local card = type(screen.minilocItemTable) == "table" and screen.minilocItemTable[stepId] or nil
    if not (type(card) == "table" and card.parent == s.contentGroup and type(card.y) == "number") then
        return
    end

    local cardH = tonumber(s.metrics.cardH) or 80
    local viewH = tonumber(s.viewH) or 300
    local pad = (tonumber(s.shk) or 1000) * 0.014
    local curScroll = tonumber(s.scrollY) or 0
    local visTop = -curScroll
    local visBottom = visTop + viewH
    local cardTop = card.y - cardH * 0.5
    local cardBottom = card.y + cardH * 0.5

    local nextScroll = curScroll
    if cardTop < visTop + pad then
        nextScroll = -(cardTop - pad)
    elseif cardBottom > visBottom - pad then
        nextScroll = -(cardBottom - viewH + pad)
    else
        return
    end

    nextScroll = max(-s.maxScroll, min(0, nextScroll))
    if abs(nextScroll - curScroll) < 0.5 then
        return
    end

    s.scrollY = nextScroll
    s.contentGroup.y = -viewH * 0.5 + nextScroll

    local fw = resolveLootFramework()
    if fw and type(fw.computeThumbGeometry) == "function" and s.thumb and s.thumb.removeSelf then
        local geom = fw.computeThumbGeometry(nextScroll, viewH, s.metrics.contentH, s.trackH or viewH, s.shk or 1000)
        if geom then
            s.thumb.height = geom.thumbH
            s.thumb.y = geom.thumbCenterY
        end
    end
    if s.cueGroup and s.cueGroup.removeSelf then
        s.cueGroup.isVisible = s.maxScroll > 0 and nextScroll > (-s.maxScroll + 1)
    end
end

local function wrapStepVfxParent(helpers)
    if type(helpers) ~= "table" or rawget(helpers, "__abundant_scavenging_vfx") then
        return
    end
    helpers.__abundant_scavenging_vfx = true
    for _, key in ipairs({ "searchStepArm", "searchStepFlashLight" }) do
        local origFn = helpers[key]
        if type(origFn) == "function" then
            helpers[key] = function(areaScreen, card, itemResult, ...)
                local host = areaScreen
                if type(areaScreen) == "table" and type(card) == "table" then
                    local s = areaScreen._dayrLootScroll
                    if type(s) == "table" and s.active == true and s.contentGroup and card.parent == s.contentGroup then
                        host = s.contentGroup
                    end
                end
                return origFn(host, card, itemResult, ...)
            end
        end
    end
end

local function patchAnimationList(list)
    if type(list) ~= "table" or rawget(list, "__abundant_scavenging_anim") then
        return list
    end
    list.__abundant_scavenging_anim = true

    for _, entry in ipairs(list) do
        if type(entry) == "table" and entry.id == "search_step" and type(entry.action) == "function" then
            local origAction = entry.action
            if type(debug) == "table" and type(debug.getupvalue) == "function" then
                pcall(function()
                    for u = 1, 4 do
                        local _, val = debug.getupvalue(origAction, u)
                        if type(val) == "table" and type(val.searchStepArm) == "function" then
                            wrapStepVfxParent(val)
                            break
                        end
                    end
                end)
            end
            entry.action = function(params, ...)
                pcall(function()
                    local m = _G.main
                    local screen = m and m.interface and type(m.interface.getObj) == "function" and m.interface:getObj("area")
                    local stepId = type(params) == "table" and type(params.searchInfo) == "table" and params.searchInfo.stepId
                    if screen and stepId then
                        scrollLootSurfaceToCard(screen, stepId)
                    end
                end)
                return origAction(params, ...)
            end
            break
        end
    end
    return list
end

ModAPI.onModule(CONFIG.animListModule, patchAnimationList)
if package.loaded[CONFIG.animListModule] then
    patchAnimationList(package.loaded[CONFIG.animListModule])
end

-- ============================================================================
-- Public Extension API
-- ============================================================================
local API = {
    id = MOD_ID,
    version = MOD_VERSION,
    getStats = function()
        if not worthCompensationDone then
            pcall(compensateAllMinilocWorth)
        end
        local copy = {}
        for k, v in pairs(STATS) do
            copy[k] = v
        end
        return copy
    end,
    classifyBuilding = classifyMiniloc,
    classifyLandmark = classifyLandmark,
    -- Vanilla base slot count (always shown) and bonus-pool size for one building id.
    inspectBuilding = function(id)
        local base = BASE_SLOT_COUNTS[id]
        if not base then
            return nil
        end
        local pool = base
        local m = _G.main
        local obj = m and m.loot and m.loot.miniloc and type(m.loot.miniloc.get) == "function" and m.loot.miniloc:get(id)
        if type(obj) == "table" and type(rawget(obj, "itemList")) == "table" then
            pool = #rawget(obj, "itemList")
        end
        return {
            baseSlots = base,
            poolSlots = pool,
            archetype = classifyMiniloc(id),
            baseWorth = BASE_MINILOC_WORTH[id],
        }
    end,
    excludeModItem = function(itemId)
        if type(itemId) == "string" and itemId ~= "" then
            EXCLUDED_MOD_ITEMS[itemId] = true
            return true
        end
        return false
    end,
    registerArchetypePool = function(archetype, extraSlots)
        if type(archetype) ~= "string" or type(extraSlots) ~= "table" then
            return 0
        end
        local dst = ARCHETYPE_POOLS[archetype]
        if not dst then
            dst = {}
            ARCHETYPE_POOLS[archetype] = dst
        end
        local n = 0
        for _, slot in ipairs(extraSlots) do
            if type(slot) == "table" and #slot > 0 then
                dst[#dst + 1] = slot
                n = n + 1
            end
        end
        return n
    end,
}

if type(ModAPI.provide) == "function" then
    pcall(ModAPI.provide, MOD_ID, MOD_VERSION, API)
end
_G.AbundantScavenging = API
