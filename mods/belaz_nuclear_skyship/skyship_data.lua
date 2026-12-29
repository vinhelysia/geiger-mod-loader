-- BelAZ-A75 "Burevestnik" Nuclear Skyship — verified data registries & localization (EN / VI / RU)
-- Compatible with Day R Survival 1.920.1.2+ / 1.922.3.5 (ModLoader v4.0, Lua 5.1)

local D = {}

D.MOD_ID = "belaz_nuclear_skyship"
D.MOD_VERSION = "1.0.0"

D.IRKUTSK_POS = { x = 9.38922, y = 7.81255 }

D.ASSETS = {
    ["image/items/belaz_skyship.png"] = "mods/belaz_nuclear_skyship/assets/belaz_skyship.png",
    ["image/items/skyship_reactor_core.png"] = "mods/belaz_nuclear_skyship/assets/skyship_reactor_core.png",
    ["image/items/skyship_grav_thrusters.png"] = "mods/belaz_nuclear_skyship/assets/skyship_grav_thrusters.png",
    ["image/items/skyship_gyro_keel.png"] = "mods/belaz_nuclear_skyship/assets/skyship_gyro_keel.png",
    ["image/items/skyship_blueprint.png"] = "mods/belaz_nuclear_skyship/assets/skyship_blueprint.png",
    ["image/shop2/transport/transport_belaz_skyship.png"] = "mods/belaz_nuclear_skyship/assets/transport_belaz_skyship.png",
    ["image/npc/npc_skyship_engineer.png"] = "mods/belaz_nuclear_skyship/assets/npc_skyship_engineer.png",
    ["image/character/belaz_skyship.png"] = "mods/belaz_nuclear_skyship/assets/belaz_skyship_sheet.png",
}

D.TRANSPORT_ENTRIES = {
    {
        id = "belaz_skyship",
        template = "vehicle",
        imageFile = "belaz_skyship",
        rank = 5,
        level = { "transport", 100 },
        playerConfigId = "belaz_skyship",
        soundMove = "mi24_move",
        weight = 120000000,
        isFlyingTransport = true,
        addTags = { "important_tag", "wheel_transport_no_fuel_tag" },
        removeTags = { "repairable_transport" },
        biomeTerrain = {
            coast = 0,
            forest_tag = 0,
            mountain = 0,
            swamp_tag = 0,
            wasteland_tag = 0,
            water = 0,
        },
        events = {
            speedTransport = { value = 180 },
            workloadTransport = { value = 500000000 },
            graphicLight = { value = 3 },
            radiationResist = { needWear = true, notDrop = true, value = 10 },
            craft = false,
            repair = false,
            oneKmTransport = false,
        },
    },
}

D.QUEST_COMPONENT_ENTRIES = {
    {
        id = "skyship_reactor_core",
        template = "component",
        imageFile = "skyship_reactor_core",
        rank = 5,
        weight = 15000000,
        addTags = { "important_tag" },
    },
    {
        id = "skyship_grav_thrusters",
        template = "component",
        imageFile = "skyship_grav_thrusters",
        rank = 5,
        weight = 20000000,
        addTags = { "important_tag" },
    },
    {
        id = "skyship_gyro_keel",
        template = "component",
        imageFile = "skyship_gyro_keel",
        rank = 5,
        weight = 25000000,
        addTags = { "important_tag" },
    },
    {
        id = "skyship_blueprint",
        template = "component",
        imageFile = "skyship_blueprint",
        rank = 5,
        weight = 500,
        addTags = { "important_tag" },
    },
}

D.IMAGE_LIST_ENTRIES = {
    {
        id = "shop_transport_belaz_skyship",
        pathFile = "image/shop2/transport/transport_belaz_skyship.png",
        width = 368,
        height = 672,
    },
    {
        id = "npc_skyship_engineer",
        pathFile = "image/npc/npc_skyship_engineer.png",
        width = 256,
        height = 256,
    },
}

D.IMAGE_SHEET_ENTRIES = {
    {
        id = "belaz_skyship",
        pathFile = "image/character/belaz_skyship.png",
        width = 204,
        height = 204,
        numFrames = 96,
        sheetContentWidth = 2040,
        sheetContentHeight = 2040,
        isAfterLoadUpdateMapPlayer = true,
    },
}

D.MAP_PLAYER_CONFIG = {
    move = "belaz_skyship",
    biomeTable = {
        default = {
            character = { width = 1.45, y = -0.55 },
            circle = { y = 0.175 },
            shadow = { alpha = 0.55, width = 1.05, y = 0.175 },
        },
        forest = {
            character = {},
            circle = {},
            shadow = { isVisible = false },
        },
        miniloc = {
            character = {},
            circle = {},
            shadow = {},
        },
        water = {
            character = {},
            circle = {},
            shadow = {},
        },
        waterWinter = {},
    },
    moveSequence = {
        { name = "up",        start = 1,  count = 16, loopCount = 0, loopDirection = "forward" },
        { name = "left_up",   start = 17, count = 16, loopCount = 0, loopDirection = "forward" },
        { name = "left",      start = 33, count = 16, loopCount = 0, loopDirection = "forward" },
        { name = "left_down", start = 49, count = 16, loopCount = 0, loopDirection = "forward" },
        { name = "down",      start = 65, count = 16, loopCount = 0, loopDirection = "forward" },
        { name = "idle",      start = 81, count = 16, loopCount = 0, loopDirection = "forward" },
    },
}

-- Shared conversion recipe ingredients (no vanilla reactor_part to avoid soft-lock after BelAZ quest)
D.CRAFT_NEEDS = {
    { "belaz", 1, true },
    { "skyship_blueprint", 1, true },
    { "skyship_reactor_core", 1, true },
    { "skyship_grav_thrusters", 1, true },
    { "skyship_gyro_keel", 1, true },
    { "nuclear_battery", 10, true },
    { "electro_motor_big", 12, true },
    { "titan", 300, true },
    { "armortile", 600, true },
    { "capacitor", 250, true },
    { "electronic_part", 150, true },
    { "steel", 500, true },
    { "lead", 100000, true },
    { "oil", 15000, true },
    { "electricity", 50, true },
    { "tools_tag", 1 },
}

D.CRAFT_MATERIALS_CHEAT_KIT = {
    { "nuclear_battery", 10 },
    { "electro_motor_big", 12 },
    { "titan", 300 },
    { "armortile", 600 },
    { "capacitor", 250 },
    { "electronic_part", 150 },
    { "steel", 500 },
    { "lead", 100000 },
    { "oil", 15000 },
}

local function copyNeeds(src)
    local out = {}
    for i = 1, #src do
        local row = src[i]
        out[i] = { row[1], row[2], row[3] }
    end
    return out
end

D.RECIPE_ENTRIES = {
    {
        id = "belaz_skyship",
        tagList = { "armor", "workbench_tag" },
        craft = {
            name = "<strings.events.assemble>",
            exp = 10000,
            spendTime = 180,
            sound = "carbuild",
            give = {
                { "belaz_skyship", 1, 0 },
            },
            need = copyNeeds(D.CRAFT_NEEDS),
        },
    },
}

D.WORKBENCH_UNLOCKS = {
    { id = "belaz_skyship", benchLevel = 5 },
}

D.NPC_ENTRIES = {
    {
        id = "skyship_engineer",
        imageId = "npc_skyship_engineer",
        name = "<strings.npc.skyship_engineer.name>",
    },
}

D.LOCATION_ENTRIES = {
    {
        id = "skyship_site_krasnoyarsk",
        areaType = 3,
        imageFile = "cnpp",
        isAlwaysMapDraw = true,
        isMapTitle = true,
        isGlobalMap = true,
        nameId = { "city", "skyship_site_krasnoyarsk" },
        randomEventId = "skyship_guard_krasnoyarsk",
        lootId = "skyship_loot_krasnoyarsk",
        size = 0.005,
        x = 7.62,
        y = 7.95,
    },
    {
        id = "skyship_site_baikonur",
        areaType = 3,
        imageFile = "voronka_bunker",
        isAlwaysMapDraw = true,
        isMapTitle = true,
        isGlobalMap = true,
        nameId = { "city", "skyship_site_baikonur" },
        randomEventId = "skyship_guard_baikonur",
        lootId = "skyship_loot_baikonur",
        size = 0.005,
        x = 3.60,
        y = 7.80,
    },
    {
        id = "skyship_site_severodvinsk",
        areaType = 3,
        imageFile = "ledokol",
        isAlwaysMapDraw = true,
        isMapTitle = true,
        isGlobalMap = true,
        nameId = { "city", "skyship_site_severodvinsk" },
        randomEventId = "skyship_guard_severodvinsk",
        lootId = "skyship_loot_severodvinsk",
        size = 0.005,
        x = 3.95,
        y = 2.83,
    },
}

D.LOCATION_LOOT_ENTRIES = {
    {
        id = "skyship_loot_krasnoyarsk",
        itemList = {
            { "skyship_reactor_core", 1 },
            { "nuclear_battery", 2 },
            { "titan", 25 },
        },
    },
    {
        id = "skyship_loot_baikonur",
        itemList = {
            { "skyship_grav_thrusters", 1 },
            { "electronic_part", 30 },
            { "capacitor", 40 },
        },
    },
    {
        id = "skyship_loot_severodvinsk",
        itemList = {
            { "skyship_gyro_keel", 1 },
            { "armortile", 60 },
            { "steel", 80 },
        },
    },
}

D.RANDOM_EVENT_ENTRIES = {
    {
        id = "skyship_guard_krasnoyarsk",
        isRemoveOnPause = true,
        episodeTable = {
            {
                choiceList = { 1, 2 },
                textId = { "belaz_skyship_ev", "guard_krasnoyarsk" },
            },
        },
        choiceTable = {
            {
                enemyList = { { "reactor_rad_bears", 1 } },
                recommendLevel = 95,
                onAfterLose = { isEscapeFromArea = true, isEventPause = true },
                textId = { "belaz_skyship_ev", "ch_attack" },
            },
            {
                isEscapeFromArea = true,
                isEventPause = true,
                textId = { "npc", "default", "choice", 1005 },
            },
        },
    },
    {
        id = "skyship_guard_baikonur",
        isRemoveOnPause = true,
        episodeTable = {
            {
                choiceList = { 1, 2 },
                textId = { "belaz_skyship_ev", "guard_baikonur" },
            },
        },
        choiceTable = {
            {
                enemyList = { { "bandit_hell", 1 } },
                recommendLevel = 100,
                onAfterLose = { isEscapeFromArea = true, isEventPause = true },
                textId = { "belaz_skyship_ev", "ch_attack" },
            },
            {
                isEscapeFromArea = true,
                isEventPause = true,
                textId = { "npc", "default", "choice", 1005 },
            },
        },
    },
    {
        id = "skyship_guard_severodvinsk",
        isRemoveOnPause = true,
        episodeTable = {
            {
                choiceList = { 1, 2 },
                textId = { "belaz_skyship_ev", "guard_severodvinsk" },
            },
        },
        choiceTable = {
            {
                enemyList = { { "base_bandit_10", 1 } },
                recommendLevel = 100,
                onAfterLose = { isEscapeFromArea = true, isEventPause = true },
                textId = { "belaz_skyship_ev", "ch_attack" },
            },
            {
                isEscapeFromArea = true,
                isEventPause = true,
                textId = { "npc", "default", "choice", 1005 },
            },
        },
    },
    {
        id = "belaz_skyship_npc",
        npcId = "skyship_engineer",
        questId = "belaz_skyship_quest",
        isEpisodeOrderFromEnd = true,
        isQuestIcon = true,
        eventForRun = {
            needState = {
                { { "npcKeyTable", "belaz" }, 3, ">=" },
            },
        },
        episodeStart = { 1, 3, 6, 8 },
        episodeTable = {
            -- 1: Initial intro (Korolev offers Project Burevestnik)
            {
                choiceList = { 1, 2 },
                textId = { "belaz_skyship_ev", "ep1" },
            },
            -- 2: Accepted mission briefing
            {
                choiceList = { 3 },
                textId = { "belaz_skyship_ev", "ep2" },
            },
            -- 3: Active hunt (questKeyTable.belaz_skyship == 2)
            {
                choiceList = { 4, 5 },
                needState = {
                    { { "questKeyTable", "belaz_skyship" }, 2, "==" },
                },
                textId = { "belaz_skyship_ev", "ep3" },
            },
            -- 4: Subsystems verified -> blueprint unlocked via quest step 6
            {
                choiceList = { 3 },
                textId = { "belaz_skyship_ev", "ep4" },
            },
            -- 5: Still hunting reminder
            {
                choiceList = { 3 },
                textId = { "belaz_skyship_ev", "ep5" },
            },
            -- 6: Irkutsk Skyship Drydock (questKeyTable.belaz_skyship == 3)
            {
                choiceList = { 6, 7 },
                needState = {
                    { { "questKeyTable", "belaz_skyship" }, 3, "==" },
                },
                textId = { "belaz_skyship_ev", "ep6" },
            },
            -- 7: Skyship assembled at Drydock!
            {
                choiceList = { 8 },
                textId = { "belaz_skyship_ev", "ep7" },
            },
            -- 8: Post-completion salute (questKeyTable.belaz_skyship >= 4)
            {
                choiceList = { 8 },
                needState = {
                    { { "questKeyTable", "belaz_skyship" }, 4, ">=" },
                },
                textId = { "belaz_skyship_ev", "ep8" },
            },
        },
        choiceTable = {
            -- 1: Accept Project Burevestnik
            {
                goToEpisode = 2,
                setState = {
                    { { "questKeyTable", "belaz_skyship" }, 2, "=" },
                },
                setQuestStep = {
                    { "belaz_skyship_quest", 2 },
                },
                textId = { "belaz_skyship_ev", "ch_accept" },
            },
            -- 2: Maybe later
            {
                textId = { "belaz_skyship_ev", "ch_later" },
            },
            -- 3: Quit / Understood
            {
                textId = { "buttons", "quit" },
            },
            -- 4: Deliver verification of all 3 subsystems (non-consuming!)
            {
                goToEpisode = 4,
                need = {
                    { "skyship_reactor_core", 1 },
                    { "skyship_grav_thrusters", 1 },
                    { "skyship_gyro_keel", 1 },
                },
                setState = {
                    { { "questKeyTable", "belaz_skyship" }, 3, "=" },
                },
                setQuestStep = {
                    { "belaz_skyship_quest", 6 },
                },
                textId = { "belaz_skyship_ev", "ch_turnin_parts" },
            },
            -- 5: Still hunting
            {
                goToEpisode = 5,
                textId = { "belaz_skyship_ev", "ch_still_hunting" },
            },
            -- 6: Assemble at Irkutsk Drydock (consumes full recipe needs)
            {
                goToEpisode = 7,
                need = copyNeeds(D.CRAFT_NEEDS),
                give = {
                    { "belaz_skyship", 1, 0 },
                },
                setState = {
                    { { "questKeyTable", "belaz_skyship" }, 4, "=" },
                },
                setQuestStep = {
                    { "belaz_skyship_quest", 7 },
                },
                textId = { "belaz_skyship_ev", "ch_build_drydock" },
            },
            -- 7: Craft at own Camp Workbench Lv.5
            {
                textId = { "belaz_skyship_ev", "ch_craft_camp" },
            },
            -- 8: Quit after complete
            {
                textId = { "buttons", "quit" },
            },
        },
    },
}

D.QUEST_ENTRIES = {
    {
        id = "belaz_skyship_quest",
        checkToStart = true,
        isNotice = true,
        notCancelQuest = true,
        stepList = {
            -- Step 1: auto-gate — activates only after vanilla BelAZ quest completes (npcKeyTable.belaz >= 3)
            {
                needState = {
                    { { "npcKeyTable", "belaz" }, 3, ">=" },
                },
            },
            -- Step 2: report to Chief Designer Korolev at Irkutsk Base
            {
                exp = 500,
                hint = "<strings.quests.belaz_skyship_quest.hint>",
                target = "irkutsk_base",
                targetNpcId = "skyship_engineer",
                needState = {
                    { { "questKeyTable", "belaz_skyship" }, 2, ">=" },
                },
            },
            -- Step 3: seize RBMK-M Compact Core from Krasnoyarsk-26
            {
                exp = 1500,
                target = "skyship_site_krasnoyarsk",
                need = {
                    { "skyship_reactor_core", 1 },
                },
            },
            -- Step 4: seize VTOL Ion Thrusters from Baikonur Cosmodrome
            {
                exp = 2000,
                target = "skyship_site_baikonur",
                need = {
                    { "skyship_grav_thrusters", 1 },
                },
            },
            -- Step 5: seize Gyro-Stabilizer Keel from Severodvinsk Nuclear Shipyard
            {
                exp = 2500,
                target = "skyship_site_severodvinsk",
                need = {
                    { "skyship_gyro_keel", 1 },
                },
            },
            -- Step 6: return to Korolev at Irkutsk for Project Burevestnik blueprint
            {
                exp = 5000,
                itemExplosion = true,
                target = "irkutsk_base",
                targetNpcId = "skyship_engineer",
                give = {
                    { "skyship_blueprint", 1, 0 },
                },
                needState = {
                    { { "questKeyTable", "belaz_skyship" }, 3, ">=" },
                },
            },
            -- Step 7: assemble the BelAZ-A75 Nuclear Skyship (Camp Workbench Lv.5 or Irkutsk Drydock)
            {
                exp = 10000,
                isComplete = true,
                need = {
                    { "belaz_skyship", 1 },
                },
            },
        },
    },
}

D.SHOP_ENTRIES = {
    {
        id = "belaz_skyship",
        animId = "left_down",
        itemList = {
            { "belaz_skyship", 1 },
        },
        nameId = { "belaz_skyship", "name" },
        textId = { "belaz_skyship", "text" },
        needCaps = 100000,
        onlyOne = true,
    },
    {
        id = "belaz_skyship_quest_kit",
        imageFile = "skyship_blueprint",
        itemList = {
            { "skyship_blueprint", 1 },
            { "skyship_reactor_core", 1 },
            { "skyship_grav_thrusters", 1 },
            { "skyship_gyro_keel", 1 },
        },
        nameId = { "belaz_skyship_quest_kit", "name" },
        textId = { "belaz_skyship_quest_kit", "description" },
        needCaps = 50000,
        onlyOne = false,
    },
}

D.SHOP_WEIGHTS = {
    belaz_skyship = 101,
    belaz_skyship_quest_kit = 102,
}

-- Flat dot-path localization tables (works with both array-pair modules and _G.strings)
D.STR_EN = {
    -- Vehicle
    { "belaz_skyship.name", "BelAZ-A75 Nuclear Skyship" },
    { "belaz_skyship.text", "Flying Nuclear Dreadnought • 180 km/h • 500t • Zero Fuel" },
    { "belaz_skyship.description", "Project Burevestnik: a colossal BelAZ converted into a flying nuclear skyship. Cruises at 180 km/h across oceans, mountains, forests, and swamps with zero terrain penalty, 500t cargo capacity, infinite fuel, unbreakable armor hull, and +10 radiation shielding." },
    -- Quest components
    { "skyship_reactor_core.name", "RBMK-M Compact Core" },
    { "skyship_reactor_core.description", "Experimental compact nuclear propulsion core salvaged from Krasnoyarsk-26. Powers sustained antigravity lift and ion thrusters. Weighs 15t." },
    { "skyship_grav_thrusters.name", "VTOL Ion-Turbine Thrusters" },
    { "skyship_grav_thrusters.description", "Heavy vectoring nuclear ion-turbine nacelles salvaged from Baikonur Cosmodrome. Replaces the BelAZ wheels with silent plasma lift. Weighs 20t." },
    { "skyship_gyro_keel.name", "Icebreaker Gyro-Keel" },
    { "skyship_gyro_keel.description", "Magnetic gyro-stabilizer and reinforced steel keel salvaged from Severodvinsk Nuclear Shipyard. Keeps a 120t flying dump truck rock steady in storms. Weighs 25t." },
    { "skyship_blueprint.name", "Project 'Burevestnik' Blueprint" },
    { "skyship_blueprint.description", "Chief Designer Korolev's final engineering schematics for converting a BelAZ into the flying BelAZ-A75 Nuclear Skyship at a Lv.5 Workbench or the Irkutsk Drydock." },
    -- Shop kit
    { "belaz_skyship_quest_kit.name", "Skyship Engineering Kit" },
    { "belaz_skyship_quest_kit.description", "Instant cheat/sandbox kit containing Project 'Burevestnik' Blueprint plus all 3 experimental subsystems (Core, Thrusters, Gyro-Keel)." },
    -- NPC & Locations
    { "npc.skyship_engineer.name", "Chief Designer Korolev" },
    { "city.skyship_site_krasnoyarsk", "Krasnoyarsk-26 Vault" },
    { "city.skyship_site_baikonur", "Baikonur Launch Bunker" },
    { "city.skyship_site_severodvinsk", "Severodvinsk Drydock" },
    -- Quest
    { "quests.belaz_skyship_quest.name", "Project Burevestnik" },
    { "quests.belaz_skyship_quest.hint", "Unlocked after completing Vladimir's BelAZ quest (Moving Town)." },
    { "quests.belaz_skyship_quest.1", "Complete Vladimir's BelAZ quest (Moving Town) in Irkutsk to attract Chief Designer Korolev." },
    { "quests.belaz_skyship_quest.2", "Speak with Chief Designer Korolev at Irkutsk Base about upgrading the BelAZ to fly." },
    { "quests.belaz_skyship_quest.3", "Seize the RBMK-M Compact Core from the irradiated Krasnoyarsk-26 Vault." },
    { "quests.belaz_skyship_quest.4", "Seize the VTOL Ion-Turbine Thrusters from the heavily fortified Baikonur Launch Bunker." },
    { "quests.belaz_skyship_quest.5", "Seize the Icebreaker Gyro-Keel from the bandit-held Severodvinsk Drydock." },
    { "quests.belaz_skyship_quest.6", "Return all three subsystems to Chief Designer Korolev in Irkutsk to receive the final Blueprint." },
    { "quests.belaz_skyship_quest.7", "Assemble the BelAZ-A75 Nuclear Skyship at your Camp Workbench Lv.5 or at the Irkutsk Drydock." },
    -- Random events / dialogue
    { "belaz_skyship_ev.guard_krasnoyarsk", "Mutated reactor bears prowl around the sealed Krasnoyarsk-26 vault. Inside sits the RBMK-M Compact Core radiating a faint cyan glow." },
    { "belaz_skyship_ev.guard_baikonur", "A ruthless brigade of heavily armed raiders has turned the Baikonur Launch Bunker into their fortress. They guard the VTOL Ion-Turbine Thrusters." },
    { "belaz_skyship_ev.guard_severodvinsk", "Veteran wastelanders hold the rusted Severodvinsk Nuclear Shipyard dockyard. The Icebreaker Gyro-Keel rests inside the flooded crane bay." },
    { "belaz_skyship_ev.ch_attack", "Assault the defenders" },
    { "belaz_skyship_ev.ep1", "So Vladimir finally rolled his nuclear BelAZ out of the garage! Impressive... for a dirt crawler. I'm Korolev — former chief structural engineer. Give me three experimental Soviet prototypes and I'll teach that hundred-tonne monster to fly over oceans, mountains, and fallout storms forever." },
    { "belaz_skyship_ev.ep2", "Mark these coordinates on your map: Krasnoyarsk-26 for the RBMK-M Compact Core, Baikonur for the VTOL Ion-Turbine Thrusters, and Severodvinsk for the Icebreaker Gyro-Keel. Bring heavy firepower — and your BelAZ, because those parts weigh sixty tonnes combined." },
    { "belaz_skyship_ev.ep3", "Back already? Let me see if you recovered the Core, the Thrusters, and the Gyro-Keel." },
    { "belaz_skyship_ev.ep4", "By the stars... you actually dragged all three prototypes across the wasteland in one piece! Here is the stamped Project Burevestnik Blueprint. You can convert your BelAZ at a Level 5 Camp Workbench — or bring the full haul of alloys here to my Irkutsk Drydock." },
    { "belaz_skyship_ev.ep5", "We still need all three experimental subsystems before I can clear the flight blueprint: Core (Krasnoyarsk-26), Thrusters (Baikonur), and Gyro-Keel (Severodvinsk)." },
    { "belaz_skyship_ev.ep6", "Irkutsk Skyship Drydock is hot and cranes are powered. Ready to weld your BelAZ into the flying BelAZ-A75 'Burevestnik' Nuclear Skyship?" },
    { "belaz_skyship_ev.ep7", "Thrusters online... Cherenkov output nominal... lift confirmed! The skies over the wasteland belong to you now, Captain. Fly high and safe." },
    { "belaz_skyship_ev.ep8", "Look at that beauty humming above the pines. Project Burevestnik is complete — zero fuel, zero limits, five hundred tonnes of freedom." },
    { "belaz_skyship_ev.ch_accept", "Count me in. Give me the coordinates." },
    { "belaz_skyship_ev.ch_later", "Not right now." },
    { "belaz_skyship_ev.ch_turnin_parts", "I recovered all three prototypes!" },
    { "belaz_skyship_ev.ch_still_hunting", "Still tracking them down." },
    { "belaz_skyship_ev.ch_build_drydock", "Assemble BelAZ-A75 Skyship here!" },
    { "belaz_skyship_ev.ch_craft_camp", "I'll craft it at my Workbench Lv.5." },
}

D.STR_VI = {
    { "belaz_skyship.name", "Chiến Hạm Bay BelAZ-A75 Hạt Nhân" },
    { "belaz_skyship.text", "Pháo đài bay hạt nhân • 180 km/h • 500 tấn • Không tốn nhiên liệu" },
    { "belaz_skyship.description", "Dự án Burevestnik: siêu xe tải BelAZ được cải tạo thành chiến hạm bay hạt nhân. Bay 180 km/h xuyên biển, núi, rừng, đầm lầy không giảm tốc, chở 500 tấn hàng, không tốn xăng dầu, bất tử và +10 kháng phóng xạ." },
    { "skyship_reactor_core.name", "Lõi Phản Ứng Nén RBMK-M" },
    { "skyship_reactor_core.description", "Lõi đẩy hạt nhân thử nghiệm thu giữ từ Hầm Krasnoyarsk-26. Cung cấp năng lượng nâng và động cơ ion. Nặng 15 tấn." },
    { "skyship_grav_thrusters.name", "Động Cơ Phản Lực Ion VTOL" },
    { "skyship_grav_thrusters.description", "Cụm động cơ nâng ion hạt nhân lấy từ Hầm Phóng Baikonur. Thay thế bánh xe BelAZ bằng phản lực plasma. Nặng 20 tấn." },
    { "skyship_gyro_keel.name", "Sống Tàu Con Quay Tàu Phá Băng" },
    { "skyship_gyro_keel.description", "Hệ thống cân bằng con quay từ tính và sống tàu thép từ Xưởng Đóng Tàu Severodvinsk. Giữ vững tàu bay 120 tấn trong bão. Nặng 25 tấn." },
    { "skyship_blueprint.name", "Bản Thiết Kế Dự Án 'Burevestnik'" },
    { "skyship_blueprint.description", "Bản vẽ cuối cùng của Kỹ sư trưởng Korolev để nâng cấp BelAZ thành Chiến Hạm Bay BelAZ-A75 tại Bàn Chế Tạo Cấp 5 hoặc Ụ Tàu Irkutsk." },
    { "belaz_skyship_quest_kit.name", "Bộ Phụ Tùng Tàu Bay (Cheat Kit)" },
    { "belaz_skyship_quest_kit.description", "Gói cheat/sandbox gồm Bản thiết kế Burevestnik và đủ 3 cụm nguyên mẫu (Lõi phản ứng, Động cơ Ion, Sống tàu con quay)." },
    { "npc.skyship_engineer.name", "Kỹ Sư Trưởng Korolev" },
    { "city.skyship_site_krasnoyarsk", "Hầm Krasnoyarsk-26" },
    { "city.skyship_site_baikonur", "Hầm Phóng Baikonur" },
    { "city.skyship_site_severodvinsk", "Ụ Tàu Severodvinsk" },
    { "quests.belaz_skyship_quest.name", "Dự Án Burevestnik" },
    { "quests.belaz_skyship_quest.hint", "Mở khóa sau khi hoàn thành nhiệm vụ BelAZ đầu tiên của Vladimir." },
    { "quests.belaz_skyship_quest.1", "Hoàn thành nhiệm vụ BelAZ (Moving Town) tại Irkutsk để mở khóa Kỹ sư trưởng Korolev." },
    { "quests.belaz_skyship_quest.2", "Gặp Kỹ sư trưởng Korolev tại căn cứ Irkutsk để bàn về dự án cải tạo BelAZ bay." },
    { "quests.belaz_skyship_quest.3", "Thu hồi Lõi Phản Ứng Nén RBMK-M tại Hầm Krasnoyarsk-26." },
    { "quests.belaz_skyship_quest.4", "Thu hồi Động Cơ Phản Lực Ion VTOL tại Hầm Phóng Baikonur." },
    { "quests.belaz_skyship_quest.5", "Thu hồi Sống Tàu Con Quay tại Ụ Tàu Severodvinsk." },
    { "quests.belaz_skyship_quest.6", "Quay lại gặp Korolev ở Irkutsk để nhận Bản Thiết Kế cuối cùng." },
    { "quests.belaz_skyship_quest.7", "Lắp ráp BelAZ-A75 tại Bàn Chế Tạo Cấp 5 hoặc ngay tại Ụ Tàu Irkutsk." },
    { "belaz_skyship_ev.guard_krasnoyarsk", "Gấu đột biến lò phản ứng đang canh gác quanh hầm Krasnoyarsk-26. Bên trong là Lõi RBMK-M phát sáng xanh lam." },
    { "belaz_skyship_ev.guard_baikonur", "Một băng cướp hạng nặng đang cố thủ tại hầm phóng Baikonur, canh giữ cụm động cơ Ion VTOL." },
    { "belaz_skyship_ev.guard_severodvinsk", "Toán cướp thiện chiến chiếm đóng xưởng tàu hạt nhân Severodvinsk. Sống tàu con quay nằm ở khoang cẩu ngập nước." },
    { "belaz_skyship_ev.ch_attack", "Tấn công" },
    { "belaz_skyship_ev.ep1", "Vladimir đã dựng xong chiếc BelAZ hạt nhân rồi à? Ấn tượng đấy... nhưng nó vẫn bò dưới đất thôi. Ta là Korolev. Mang về cho ta 3 nguyên mẫu thử nghiệm, ta sẽ biến con quái vật 100 tấn đó thành chiến hạm bay xuyên đại dương!" },
    { "belaz_skyship_ev.ep2", "Ghi lại tọa độ: Krasnoyarsk-26 lấy Lõi RBMK-M, Baikonur lấy Động cơ Ion VTOL, Severodvinsk lấy Sống tàu con quay. Nhớ mang hỏa lực mạnh và chiếc BelAZ — tổng khối lượng là 60 tấn đấy." },
    { "belaz_skyship_ev.ep3", "Quay lại rồi sao? Đưa ta kiểm tra xem cậu đã gom đủ 3 nguyên mẫu chưa." },
    { "belaz_skyship_ev.ep4", "Tuyệt vời! Đây là Bản Thiết Kế Burevestnik đã đóng dấu. Cậu có thể lắp tại Bàn Chế Tạo Cấp 5 hoặc ngay tại Ụ Tàu Irkutsk." },
    { "belaz_skyship_ev.ep5", "Vẫn thiếu nguyên mẫu: Lõi (Krasnoyarsk-26), Động cơ (Baikonur) và Sống tàu (Severodvinsk)." },
    { "belaz_skyship_ev.ep6", "Ụ tàu Irkutsk đã sẵn sàng. Bắt đầu lắp ráp Chiến Hạm Bay BelAZ-A75?" },
    { "belaz_skyship_ev.ep7", "Động cơ ổn định... Cherenkov đạt chuẩn... đã cất cánh! Bầu trời giờ thuộc về cậu, Thuyền trưởng." },
    { "belaz_skyship_ev.ep8", "Nghe tiếng lõi phản ứng ngân trên ngọn thông thật tuyệt. Không tốn nhiên liệu, 500 tấn tự do!" },
    { "belaz_skyship_ev.ch_accept", "Tôi tham gia. Cho tôi tọa độ." },
    { "belaz_skyship_ev.ch_later", "Để sau đi." },
    { "belaz_skyship_ev.ch_turnin_parts", "Tôi đã tìm đủ cả 3 nguyên mẫu!" },
    { "belaz_skyship_ev.ch_still_hunting", "Tôi vẫn đang tìm." },
    { "belaz_skyship_ev.ch_build_drydock", "Lắp ráp BelAZ-A75 ngay tại đây!" },
    { "belaz_skyship_ev.ch_craft_camp", "Tôi sẽ tự chế tại Bàn Chế Tạo Cấp 5." },
}

D.STR_RU = {
    { "belaz_skyship.name", "Атомный Небесный Корабль БелАЗ-А75" },
    { "belaz_skyship.text", "Летающий атомный дредноут • 180 км/ч • 500 т • Без топлива" },
    { "belaz_skyship.description", "Проект «Буревестник»: колоссальный БелАЗ, переделанный в летающий атомный корабль. 180 км/ч над океанами, горами, лесами и болотами без штрафов, 500 т груза, вечный реактор, неубиваемая броня и +10 защиты от радиации." },
    { "skyship_reactor_core.name", "Компактное ядро РБМК-М" },
    { "skyship_reactor_core.description", "Экспериментальный реактор из бункера Красноярск-26. Питает гравиподъём и ионные двигатели. Вес 15 т." },
    { "skyship_grav_thrusters.name", "Ионно-турбинные двигатели СВВП" },
    { "skyship_grav_thrusters.description", "Тяжёлые векторные гондолы с космодрома Байконур. Заменяют колёса БелАЗа плазменной тягой. Вес 20 т." },
    { "skyship_gyro_keel.name", "Гиро-киль ледокола" },
    { "skyship_gyro_keel.description", "Магнитный гиростабилизатор и стальной киль с верфи Северодвинска. Держит 120-тонный корабль в бурю. Вес 25 т." },
    { "skyship_blueprint.name", "Чертёж проекта «Буревестник»" },
    { "skyship_blueprint.description", "Финальные чертежи главного конструктора Королёва для сборки БелАЗ-А75 на верстаке 5 ур. или в сухом доке Иркутска." },
    { "belaz_skyship_quest_kit.name", "Инженерный набор «Буревестник»" },
    { "belaz_skyship_quest_kit.description", "Чит-набор с чертежом и всеми 3 прототипами (ядро, двигатели, гиро-киль)." },
    { "npc.skyship_engineer.name", "Главный конструктор Королёв" },
    { "city.skyship_site_krasnoyarsk", "Бункер Красноярск-26" },
    { "city.skyship_site_baikonur", "Стартовый бункер Байконур" },
    { "city.skyship_site_severodvinsk", "Сухой док Северодвинск" },
    { "quests.belaz_skyship_quest.name", "Проект «Буревестник»" },
    { "quests.belaz_skyship_quest.hint", "Открывается после завершения задания Владимира на БелАЗ (Подвижный город)." },
    { "quests.belaz_skyship_quest.1", "Завершите задание Владимира на БелАЗ в Иркутске, чтобы открыть Королёва." },
    { "quests.belaz_skyship_quest.2", "Поговорите с конструктором Королёвым в Иркутске о летающем БелАЗе." },
    { "quests.belaz_skyship_quest.3", "Добудьте компактное ядро РБМК-М в бункере Красноярск-26." },
    { "quests.belaz_skyship_quest.4", "Добудьте ионные двигатели СВВП в бункере Байконур." },
    { "quests.belaz_skyship_quest.5", "Добудьте гиро-киль ледокола на верфи Северодвинск." },
    { "quests.belaz_skyship_quest.6", "Вернитесь к Королёву в Иркутск за чертежом." },
    { "quests.belaz_skyship_quest.7", "Соберите БелАЗ-А75 на верстаке 5 ур. или в сухом доке Иркутска." },
    { "belaz_skyship_ev.guard_krasnoyarsk", "Радиоактивные медведи охраняют бункер Красноярск-26. Внутри светится ядро РБМК-М." },
    { "belaz_skyship_ev.guard_baikonur", "Тяжело вооружённые рейдеры захватили бункер Байконур и охраняют двигатели СВВП." },
    { "belaz_skyship_ev.guard_severodvinsk", "Ветераны-мародёры удерживают верфь Северодвинска с гиро-килем ледокола." },
    { "belaz_skyship_ev.ch_attack", "Атаковать" },
    { "belaz_skyship_ev.ep1", "Владимир всё-таки выкатил атомный БелАЗ! Неплохо для ползающей машины. Я Королёв. Принеси мне три советских прототипа — и я научу эту стотонную громадину летать." },
    { "belaz_skyship_ev.ep2", "Отметь координаты: Красноярск-26 (ядро РБМК-М), Байконур (двигатели СВВП), Северодвинск (гиро-киль). Бери БелАЗ — вместе это 60 тонн." },
    { "belaz_skyship_ev.ep3", "Уже вернулся? Покажи, удалось ли добыть все три прототипа." },
    { "belaz_skyship_ev.ep4", "Невероятно! Вот чертёж «Буревестника». Собирай на верстаке 5 ур. или прямо здесь, в сухом доке." },
    { "belaz_skyship_ev.ep5", "Нужны все три узла: ядро (Красноярск-26), двигатели (Байконур), гиро-киль (Северодвинск)." },
    { "belaz_skyship_ev.ep6", "Сухой док Иркутска готов. Собрать атомный летающий БелАЗ-А75?" },
    { "belaz_skyship_ev.ep7", "Реактор в норме... отрыв подтверждён! Небо теперь твоё, капитан." },
    { "belaz_skyship_ev.ep8", "Красавец гудит над соснами. Ноль топлива, пятьсот тонн свободы!" },
    { "belaz_skyship_ev.ch_accept", "Берусь. Дай координаты." },
    { "belaz_skyship_ev.ch_later", "Не сейчас." },
    { "belaz_skyship_ev.ch_turnin_parts", "Я собрал все три прототипа!" },
    { "belaz_skyship_ev.ch_still_hunting", "Ещё ищу." },
    { "belaz_skyship_ev.ch_build_drydock", "Собрать БелАЗ-А75 здесь!" },
    { "belaz_skyship_ev.ch_craft_camp", "Соберу на верстаке 5 ур." },
}

return D
