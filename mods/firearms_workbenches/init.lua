-- Firearms & Ammunition Workbenches (firearms_workbenches v1.6.2)
-- Separate pure vanilla-UI camp benches mod (uiId = "player_camp_workbench"):
--   1. Firearms Workbench ("firearms_bench"): all vanilla + modded firearms + AKM attachments (gsp_*).
--   2. Ammunition Workbench ("ammo_bench"): all vanilla + modded firearm ammunition, reloads, casings, primers, gunpowder.
-- Moves firearms and firearm ammo exclusively onto the two dedicated benches (and leaves non-firearm/crossbow items on vanilla workbench). Lua 5.1.
local ModAPI, modMeta = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

if _G.__firearms_workbenches_loaded then
    return _G.FirearmsWorkbenches
end

local MOD_ID = (type(modMeta) == "table" and type(modMeta.id) == "string" and modMeta.id ~= "" and modMeta.id)
    or "firearms_workbenches"

local FIREARM_BENCH_ID = "firearms_bench"
local AMMO_BENCH_ID = "ammo_bench"
local FIREARM_SKIN_ID = "fw_firearms_skin"
local AMMO_SKIN_ID = "fw_ammo_skin"
local FIREARM_SKIN_1 = "fw_firearms_skin_1"
local FIREARM_SKIN_2 = "fw_firearms_skin_2"
local FIREARM_SKIN_3 = "fw_firearms_skin_3"
local FIREARM_SKIN_4 = "fw_firearms_skin_4"
local AMMO_SKIN_1 = "fw_ammo_skin_1"
local AMMO_SKIN_2 = "fw_ammo_skin_2"
local AMMO_SKIN_3 = "fw_ammo_skin_3"
local AMMO_SKIN_4 = "fw_ammo_skin_4"

local FIREARM_IDS = {
    pm = true, tt = true, pb = true, aps = true, nagant = true,
    pps = true, ppsh = true, aks74u = true, ak74_single = true, akms = true, akm = true, abakan = true,
    mosin = true, mosin_sniper = true, svt = true, svd = true, svu = true,
    izh = true, toz = true, toz87 = true, mc255 = true, saiga = true,
    dp = true, rp46 = true, rpk74 = true, pk = true,
    homemade_gun = true, homemade_rifle = true,
    custom_pistol = true, custom_revolver = true, custom_pp = true,
    custom_rifle = true, custom_ar = true, custom_mg = true,
    armorpiercer = true, scorpion_pistol = true, pepperbox = true, berdan = true, musket = true, pugach = true, mt = true,
    rpg7 = true, rocket_launcher = true,
    gsp_pbs1 = true, gsp_okp7 = true, gsp_pso1 = true,
}

local AMMO_IDS = {
    homemade_gun_ammo = true,
    tt_ammo = true,
    ak74_ammo = true,
    shotgun_ammo = true,
    mosin_ammo = true,
    rpg7_ammo = true,
    capsule = true,
    gunpowder = true,
    old_gunpowder = true,
}

local ATTACHMENT_RECIPES = {
    {
        id = "gsp_okp7",
        tagList = { "component", "workbench_tag" },
        craft = {
            exp = 80,
            sound = "craft",
            spendTime = 20,
            give = { { "gsp_okp7", 1, 0 } },
            need = {
                { "electronic_part", 1, true },
                { "weapons_parts", 1, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "gsp_pbs1",
        tagList = { "component", "workbench_tag" },
        craft = {
            exp = 140,
            sound = "carbuild",
            spendTime = 35,
            give = { { "gsp_pbs1", 1, 0 } },
            need = {
                { "weapons_parts", 2, true },
                { "steel", 2, true },
                { "rubber", 1, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "gsp_pso1",
        tagList = { "component", "workbench_tag" },
        craft = {
            exp = 180,
            sound = "craft",
            spendTime = 45,
            give = { { "gsp_pso1", 1, 0 } },
            need = {
                { "electronic_part", 2, true },
                { "weapons_parts", 2, true },
                { "tools_tag", 1 },
            },
        },
    },
}

local function copyTable(v, seen)
    if type(v) ~= "table" then
        return v
    end
    seen = seen or {}
    if seen[v] then
        return seen[v]
    end
    local out = {}
    seen[v] = out
    for k, val in pairs(v) do
        out[k] = copyTable(val, seen)
    end
    return out
end

local function upsertBenchRecipes(destList, incomingList)
    if type(destList) ~= "table" or type(incomingList) ~= "table" then
        return 0
    end
    local byId = {}
    for _, item in ipairs(destList) do
        if type(item) == "table" and item.id then
            byId[item.id] = item
        end
    end
    local added = 0
    for _, entry in ipairs(incomingList) do
        if type(entry) == "table" and entry.id then
            local existing = byId[entry.id]
            if not existing then
                local cloned = copyTable(entry)
                destList[#destList + 1] = cloned
                byId[entry.id] = cloned
                added = added + 1
            else
                local incAuth = not entry._fwFallback
                local exFallback = existing._fwFallback == true
                local incLvl = tonumber(entry.benchLevel) or 1
                local exLvl = tonumber(existing.benchLevel) or 1
                if (incAuth and exFallback) or (incLvl > exLvl) then
                    existing.benchLevel = incLvl
                end
                if entry.isNeedUnlock ~= nil then
                    existing.isNeedUnlock = entry.isNeedUnlock
                end
                if entry.isBuyBaseNpc ~= nil then
                    existing.isBuyBaseNpc = entry.isBuyBaseNpc
                end
                if entry.duration ~= nil and existing.duration == nil then
                    existing.duration = entry.duration
                end
                if entry.isShowDuration ~= nil and existing.isShowDuration == nil then
                    existing.isShowDuration = entry.isShowDuration
                end
                if entry.isBlock ~= nil and existing.isBlock == nil then
                    existing.isBlock = entry.isBlock
                end
                if incAuth then
                    existing._fwFallback = nil
                end
            end
        end
    end
    return added
end

local function appendUniqueById(list, entries)
    if type(list) ~= "table" then
        return 0
    end
    local seen = {}
    for _, item in ipairs(list) do
        if type(item) == "table" and item.id then
            seen[item.id] = true
        end
    end
    local added = 0
    for _, entry in ipairs(entries) do
        if type(entry) == "table" and entry.id and not seen[entry.id] then
            seen[entry.id] = true
            list[#list + 1] = copyTable(entry)
            added = added + 1
        end
    end
    return added
end

local function hasTag(tags, target)
    if type(tags) ~= "table" then return false end
    for _, t in ipairs(tags) do
        if t == target then return true end
    end
    return false
end

-- Bow family: the only weapons and ammunition that stay on the vanilla workbench. This is the name
-- fallback; live battle_weapon tags and bow ammo ids are checked first.
local function isNonFirearmAmmoId(s)
    if type(s) ~= "string" then return false end
    local lo = "_" .. string.lower(s) .. "_"
    for _, part in ipairs({ "crossbow", "arrow", "slingshot", "blowgun", "harpoon", "spear" }) do
        if string.find(lo, part, 1, true) then return true end
    end
    return string.find(lo, "_bolts?%d*_") ~= nil
        or string.find(lo, "_slings?%d*_") ~= nil
        or string.find(lo, "_bow%d*_") ~= nil
end

local BOW_TAGS = { crossbow_tag = true, bow_tag = true, hf_bow_tag = true }
local GUN_TAGS = { firearm_tag = true, launcher_tag = true }
local AMMO_TAGS = { ammo = true, ammo_tag = true, shell_tag = true }
local MELEE_TAGS = { melee_tag = true }
local RANGE_TAGS = { range_tag = true }
local GRENADE_TAGS = { grenade_tag = true }

local function anyTag(tags, set)
    if type(tags) ~= "table" then return false end
    for _, t in ipairs(tags) do
        if set[t] then return true end
    end
    return false
end

-- Item "ammo" is { ammoId, count } (lib.items.obj_list.weapon, 1.922.3.5); a list of pairs is accepted too.
local function ammoIdsOf(it)
    local a = type(it) == "table" and it.ammo
    if type(a) ~= "table" then return nil end
    if type(a[1]) == "string" then return { a[1] } end
    local out = {}
    for _, e in ipairs(a) do
        if type(e) == "table" and type(e[1]) == "string" then out[#out + 1] = e[1] end
    end
    return out
end

local function battleWeapon(bwTable, it, id)
    if type(bwTable) ~= "table" then return nil end
    local bw = rawget(bwTable, (type(it) == "table" and it.weaponId) or id)
    if type(bw) == "table" then return bw end
    return nil
end

local ammoSetCache = setmetatable({}, { __mode = "k" })

-- A building part that some gun also shoots ("nail", fired by ny26_ar and jack26_shotgun) stays a part.
local function isGeneralPart(it)
    if type(it) ~= "table" then return false end
    local part = { category_component = true }
    return anyTag(it.tagList, part) and not anyTag(it.tagList, AMMO_TAGS) and not anyTag(it.addTags, AMMO_TAGS)
end

-- Every ammo id any loaded gun fires, vanilla or modded, read from the live item table.
-- Thrown weapons list themselves as ammo and are skipped.
local function getAmmoSets(itemTable, bwTable)
    if type(itemTable) ~= "table" then return nil end
    local sets = ammoSetCache[itemTable]
    if sets then return sets end
    sets = { firearm = {}, bow = {} }
    for id, it in pairs(itemTable) do
        local ids = ammoIdsOf(it)
        if ids then
            local bw = battleWeapon(bwTable, it, id)
            local tags = bw and bw.tagList
            local isBow = anyTag(tags, BOW_TAGS)
            local shoots = tags == nil or anyTag(tags, RANGE_TAGS)
            for _, ammoId in ipairs(ids) do
                if isBow or isNonFirearmAmmoId(ammoId) then
                    sets.bow[ammoId] = true
                elseif ammoId ~= id and shoots and not isGeneralPart(rawget(itemTable, ammoId)) then
                    sets.firearm[ammoId] = true
                end
            end
        end
    end
    ammoSetCache[itemTable] = sets
    return sets
end

local function looksLikeAmmoName(s)
    if type(s) ~= "string" then return false end
    local lo = string.lower(s)
    if string.sub(lo, 1, 5) == "ammo_" or string.sub(lo, 1, 6) == "shell_" then return true end
    for _, part in ipairs({ "_ammo", "_reload", "_shell", "primer", "casing" }) do
        if string.find(lo, part, 1, true) then return true end
    end
    if string.find(lo, "cartridge", 1, true) and not string.find(lo, "filter", 1, true) then return true end
    if lo == "gunpowder" or lo == "capsule" then return true end
    return string.find(lo, "_gunpowder$") ~= nil
        or string.find(lo, "_capsule$") ~= nil
        or string.find("_" .. lo .. "_", "_bullets?_") ~= nil
end

local OPEN_EVENTS = { open = true, unpack = true, craft = true, use = true }

-- A pouch or box: opening it hands out gun ammo and nothing else.
local function opensIntoFirearmAmmo(it, sets)
    if type(it) ~= "table" or type(it.events) ~= "table" or not sets then return false end
    for name, ev in pairs(it.events) do
        local give = OPEN_EVENTS[name] and type(ev) == "table" and ev.give
        if type(give) == "table" and #give > 0 then
            local onlyAmmo = true
            for _, g in ipairs(give) do
                if not (type(g) == "table" and sets.firearm[g[1]]) then onlyAmmo = false end
            end
            if onlyAmmo then return true end
        end
    end
    return false
end

-- Classify a recipe id as "firearm", "ammo", or nil (stays on the vanilla workbench).
local function classifyRecipe(recipeId, itemTable, bwTable, recipeObj)
    if type(recipeId) ~= "string" or recipeId == "" then
        return nil
    end
    local giveId = recipeId
    if type(recipeObj) == "table" and type(recipeObj.craft) == "table" and type(recipeObj.craft.give) == "table" then
        local first = recipeObj.craft.give[1]
        if type(first) == "table" and type(first[1]) == "string" then
            giveId = first[1]
        end
    end
    local item = type(itemTable) == "table" and rawget(itemTable, giveId) or nil
    if type(item) ~= "table" then item = nil end
    local bw = battleWeapon(bwTable, item, giveId)
    local tags = bw and bw.tagList
    local sets = getAmmoSets(itemTable, bwTable)

    if anyTag(tags, BOW_TAGS) or (sets and sets.bow[giveId]) then
        return nil
    end
    if anyTag(tags, GUN_TAGS) and not anyTag(tags, MELEE_TAGS) then
        return "firearm"
    end
    if isNonFirearmAmmoId(recipeId) or isNonFirearmAmmoId(giveId) then
        return nil
    end
    if FIREARM_IDS[recipeId] then
        return "firearm"
    end
    if AMMO_IDS[recipeId] then
        return "ammo"
    end
    if sets and sets.firearm[giveId] then
        return "ammo"
    end
    if item and (anyTag(item.tagList, AMMO_TAGS) or anyTag(item.addTags, AMMO_TAGS)
        or item.template == "shell" or item.template == "ammo") then
        return "ammo"
    end
    -- Thrown weapons are neither guns nor ammunition.
    local ids = ammoIdsOf(item)
    if anyTag(tags, GRENADE_TAGS) or (ids and ids[1] == giveId) then
        return nil
    end
    if looksLikeAmmoName(recipeId) or looksLikeAmmoName(giveId) then
        return "ammo"
    end
    if opensIntoFirearmAmmo(item, sets) then
        return "ammo"
    end
    if ids and (item.weaponId or bw) and not anyTag(tags, MELEE_TAGS) then
        return "firearm"
    end
    if anyTag(tags, RANGE_TAGS) and not anyTag(tags, MELEE_TAGS) then
        return "firearm"
    end
    return nil
end

local function scaleBenchLevel(origLvl)
    local n = tonumber(origLvl) or 1
    return math.max(1, math.min(10, math.ceil(n / 2)))
end

local ATTACHMENT_BENCH_LEVEL = {
    gsp_okp7 = 4, -- scales to Firearms Workbench Lv 2
    gsp_pbs1 = 8, -- scales to Firearms Workbench Lv 4
    gsp_pso1 = 12, -- scales to Firearms Workbench Lv 6
}

local function sortRecipesByLevel(list)
    if type(list) ~= "table" or #list <= 1 then return end
    table.sort(list, function(a, b)
        local la = tonumber(type(a) == "table" and a.benchLevel) or 1
        local lb = tonumber(type(b) == "table" and b.benchLevel) or 1
        if la ~= lb then
            return la < lb
        end
        return tostring(type(a) == "table" and a.id or "") < tostring(type(b) == "table" and b.id or "")
    end)
end

local function stripFirearmsAndAmmoFromWorkbench(wb, recipeList, itemTable, bwTable)
    if type(wb) ~= "table" or type(wb.recipeList) ~= "table" then return 0 end
    local byId = {}
    if type(recipeList) == "table" then
        for _, r in ipairs(recipeList) do
            if type(r) == "table" and r.id then byId[r.id] = r end
        end
    end
    local kept = {}
    local removed = 0
    for _, entry in ipairs(wb.recipeList) do
        local kind = type(entry) == "table" and entry.id and classifyRecipe(entry.id, itemTable, bwTable, byId[entry.id]) or nil
        if kind == "firearm" or kind == "ammo" then
            removed = removed + 1
        else
            kept[#kept + 1] = entry
        end
    end
    wb.recipeList = kept
    return removed
end

local function inferFallbackRawLevel(id, kind, itemTable, bwTable, recipeObj)
    local lo = string.lower(tostring(id or ""))
    if kind == "ammo" then
        if lo == "homemade_gun_ammo" or lo == "capsule" or lo == "gunpowder" or lo == "old_gunpowder" then
            return 6
        elseif string.find(lo, "50_bmg", 1, true) or string.find(lo, "127x108", 1, true) then
            return 17
        elseif string.find(lo, "40x46", 1, true) or string.find(lo, "rpg7", 1, true) then
            return 15
        elseif string.find(lo, "762x51", 1, true) or string.find(lo, "127x55", 1, true) then
            return 14
        elseif string.find(lo, "545", 1, true) or string.find(lo, "556", 1, true)
            or string.find(lo, "58x42", 1, true) or string.find(lo, "762x39", 1, true)
            or string.find(lo, "9x39", 1, true) then
            return 10
        elseif string.find(lo, "12g", 1, true) or string.find(lo, "shotgun", 1, true) then
            return 9
        elseif string.find(lo, "9x19", 1, true) or string.find(lo, "45_acp", 1, true)
            or string.find(lo, "tt_ammo", 1, true) or string.find(lo, "366", 1, true)
            or string.find(lo, "357", 1, true) or string.find(lo, "57x28", 1, true) then
            return 8
        end
        return 10
    end

    if lo == "homemade_gun" or lo == "pugach" or lo == "musket" then
        return 6
    elseif lo == "berdan" or lo == "homemade_rifle" then
        return 11
    end

    local giveId = id
    if type(recipeObj) == "table" and type(recipeObj.craft) == "table" and type(recipeObj.craft.give) == "table" then
        local first = recipeObj.craft.give[1]
        if type(first) == "table" and type(first[1]) == "string" then
            giveId = first[1]
        end
    end

    local item = type(itemTable) == "table" and rawget(itemTable, giveId) or nil
    local weaponId = (type(item) == "table" and item.weaponId) or giveId
    local bw = type(bwTable) == "table" and rawget(bwTable, weaponId) or nil

    local wLvl = 0
    if type(item) == "table" and type(item.level) == "table" then
        wLvl = tonumber(item.level[2]) or 0
    end
    local maxDmg = 0
    if type(bw) == "table" and type(bw.damage) == "table" then
        maxDmg = math.max(tonumber(bw.damage[1]) or 0, tonumber(bw.damage[2]) or 0)
    end

    if maxDmg >= 900 or wLvl >= 90 then
        return 19
    elseif maxDmg >= 650 or wLvl >= 78 then
        return 16
    elseif maxDmg >= 450 or wLvl >= 60 then
        return 13
    elseif maxDmg >= 250 or wLvl >= 40 then
        return 10
    end
    return 8
end

local function collectBenchRecipes(wb, recipeList, itemTable, bwTable)
    local firearms, ammos = {}, {}
    local seenF, seenA = {}, {}
    local byId = {}
    if type(recipeList) == "table" then
        for _, r in ipairs(recipeList) do
            if type(r) == "table" and r.id then byId[r.id] = r end
        end
    end

    local function consider(id, rawLvl, srcEntry, isFallback)
        local kind = classifyRecipe(id, itemTable, bwTable, byId[id])
        if kind ~= "firearm" and kind ~= "ammo" then
            return
        end
        local built = type(srcEntry) == "table" and copyTable(srcEntry) or { id = id }
        built.id = id
        built.benchLevel = scaleBenchLevel(rawLvl)
        if isFallback then
            built._fwFallback = true
        else
            built._fwFallback = nil
        end
        if kind == "firearm" and not seenF[id] then
            seenF[id] = true
            firearms[#firearms + 1] = built
        elseif kind == "ammo" and not seenA[id] then
            seenA[id] = true
            ammos[#ammos + 1] = built
        end
    end

    if type(wb) == "table" and type(wb.recipeList) == "table" then
        for _, entry in ipairs(wb.recipeList) do
            if type(entry) == "table" and entry.id then
                consider(entry.id, entry.benchLevel, entry, false)
            end
        end
    end
    -- Guarantee attachment parts + core firearms/ammo appear even if vanilla workbench recipeList was filtered.
    for _, r in ipairs(ATTACHMENT_RECIPES) do
        consider(r.id, ATTACHMENT_BENCH_LEVEL[r.id] or 8, nil, false)
    end
    if type(recipeList) == "table" then
        for _, r in ipairs(recipeList) do
            if type(r) == "table" and r.id then
                local kind = classifyRecipe(r.id, itemTable, bwTable, r)
                if kind == "firearm" or kind == "ammo" then
                    consider(r.id, inferFallbackRawLevel(r.id, kind, itemTable, bwTable, r), nil, true)
                end
            end
        end
    end
    sortRecipesByLevel(firearms)
    sortRecipesByLevel(ammos)
    return firearms, ammos
end

local function makeLevelList(tierSkins, upgrades)
    local levels = {}
    -- Row 1 is the build itself. Camp init auto-builds any level that has no eventForUpgrade.
    for _, u in ipairs(upgrades) do
        local entry = {
            duration = u.duration,
            eventForUpgrade = {
                need = u.need,
                needLevel = { u.needLevel },
            },
            skinId = tierSkins[u.skinTier],
        }
        if u.free then
            entry.isEventRealtimeFree = true
        end
        -- Vanilla's caps upgrade: player level still applies, materials and the timer are skipped.
        entry.eventForInstantUpgrade = { needEventCurrency = { { "caps", u.caps } } }
        levels[#levels + 1] = entry
    end
    return levels
end

local FIREARMS_UPGRADES = {
    { duration = 300,   needLevel = 1, caps = 10,  skinTier = 1, free = true, need = { { "scrap_metal", 8, true }, { "stick", 6, true }, { "trapie", 4, true } } },
    { duration = 300,   needLevel = 5, caps = 10,  skinTier = 1, free = true, need = { { "scrap_metal", 10, true }, { "screw", 6, true }, { "nail", 8, true }, { "tools_tag", 1 } } },
    { duration = 600,   needLevel = 10, caps = 100, skinTier = 2, free = true, need = { { "weapons_parts", 3, true }, { "simple_part", 2, true }, { "plank", 6, true }, { "screw", 10, true }, { "tools_tag", 1 } } },
    { duration = 1800,  needLevel = 16, caps = 500, skinTier = 2, need = { { "weapons_parts", 5, true }, { "iron", 15, true }, { "simple_part", 4, true }, { "metal_plate", 4, true }, { "tools_tag", 1 } } },
    { duration = 3600,  needLevel = 22, caps = 900, skinTier = 2, need = { { "weapons_parts", 8, true }, { "steel", 10, true }, { "metal_plate", 6, true }, { "coil", 2, true }, { "tools_tag", 1 } } },
    { duration = 7200,  needLevel = 30, caps = 1500, skinTier = 3, need = { { "drill_mill", 1, true }, { "weapons_parts", 10, true }, { "steel", 15, true }, { "complex_part", 4, true }, { "tools_tag", 1 } } },
    { duration = 14400, needLevel = 40, caps = 1500, skinTier = 3, need = { { "assault_rifle_parts", 4, true }, { "steel", 25, true }, { "aluminium", 15, true }, { "complex_part", 8, true }, { "electricity", 5, true }, { "tools_tag", 1 } } },
    { duration = 21600, needLevel = 52, caps = 2000, skinTier = 3, need = { { "metal_lathe", 1, true }, { "assault_rifle_parts", 6, true }, { "steel", 35, true }, { "electro_motor", 1, true }, { "electricity", 10, true }, { "tools_tag", 1 } } },
    { duration = 28800, needLevel = 65, caps = 2500, skinTier = 4, need = { { "machine_gun_parts", 4, true }, { "advanced_part", 8, true }, { "steel", 50, true }, { "cable", 10, true }, { "electricity", 15, true }, { "tools_tag", 1 } } },
    { duration = 43200, needLevel = 80, caps = 3000, skinTier = 4, need = { { "machine_gun_parts", 8, true }, { "advanced_part", 15, true }, { "steel", 80, true }, { "electro_motor_big", 1, true }, { "electricity", 20, true }, { "tools_tag", 1 } } },
}

local AMMO_UPGRADES = {
    { duration = 300,   needLevel = 1, caps = 10,  skinTier = 1, free = true, need = { { "scrap_metal", 8, true }, { "x_can", 2, true }, { "stick", 4, true } } },
    { duration = 300,   needLevel = 5, caps = 10,  skinTier = 1, free = true, need = { { "scrap_metal", 10, true }, { "gunpowder", 30, true }, { "nail", 8, true }, { "tools_tag", 1 } } },
    { duration = 600,   needLevel = 10, caps = 100, skinTier = 2, free = true, need = { { "copper", 6, true }, { "lead", 20, true }, { "gunpowder", 50, true }, { "simple_part", 2, true }, { "tools_tag", 1 } } },
    { duration = 1800,  needLevel = 16, caps = 500, skinTier = 2, need = { { "copper", 12, true }, { "lead", 40, true }, { "sulfur", 20, true }, { "metal_plate", 4, true }, { "tools_tag", 1 } } },
    { duration = 3600,  needLevel = 22, caps = 900, skinTier = 2, need = { { "steel", 10, true }, { "copper", 16, true }, { "saltpeter", 30, true }, { "simple_part", 6, true }, { "tools_tag", 1 } } },
    { duration = 7200,  needLevel = 30, caps = 1500, skinTier = 3, need = { { "metal_lathe", 1, true }, { "steel", 15, true }, { "lead", 60, true }, { "complex_part", 4, true }, { "tools_tag", 1 } } },
    { duration = 14400, needLevel = 40, caps = 1500, skinTier = 3, need = { { "copper", 25, true }, { "steel", 25, true }, { "gunpowder", 120, true }, { "complex_part", 8, true }, { "electricity", 5, true }, { "tools_tag", 1 } } },
    { duration = 21600, needLevel = 52, caps = 2000, skinTier = 3, need = { { "drill_mill", 1, true }, { "copper", 35, true }, { "lead", 100, true }, { "electro_motor", 1, true }, { "electricity", 10, true }, { "tools_tag", 1 } } },
    { duration = 28800, needLevel = 65, caps = 2500, skinTier = 4, need = { { "advanced_part", 8, true }, { "steel", 45, true }, { "copper", 45, true }, { "cable", 10, true }, { "electricity", 15, true }, { "tools_tag", 1 } } },
    { duration = 43200, needLevel = 80, caps = 3000, skinTier = 4, need = { { "advanced_part", 15, true }, { "steel", 70, true }, { "copper", 60, true }, { "electro_motor_big", 1, true }, { "electricity", 20, true }, { "tools_tag", 1 } } },
}

local STR_EN = {
    ["firearms_bench.name"] = "Firearms Workbench",
    ["ammo_bench.name"] = "Ammunition Workbench",
    ["gsp_pbs1.name"] = "PBS-1 Suppressor",
    ["gsp_pbs1.description"] = "Steel AK baffle suppressor. Mount at the Gunsmith.",
    ["gsp_okp7.name"] = "OKP-7 Reflex Sight",
    ["gsp_okp7.description"] = "Open reflex collimator. Mount at the Gunsmith.",
    ["gsp_pso1.name"] = "PSO-1M2 4x24 Scope",
    ["gsp_pso1.description"] = "Soviet 4x24 optic. Mount at the Gunsmith.",
}
local STR_RU = {
    ["firearms_bench.name"] = "Оружейный верстак",
    ["ammo_bench.name"] = "Станок для патронов",
}

local function isRussianLocale()
    local st = type(_G.main) == "table" and _G.main.setting or nil
    local lang = type(st) == "table" and (st.language or st.lang or st.locale) or nil
    if type(lang) ~= "string" and type(system) == "table" and type(system.getPreference) == "function" then
        local ok, pref = pcall(system.getPreference, "locale", "language")
        if ok and type(pref) == "string" then lang = pref end
    end
    return type(lang) == "string" and string.sub(string.lower(lang), 1, 2) == "ru"
end

local function benchDisplayName(id)
    if id == FIREARM_BENCH_ID then
        return isRussianLocale() and "Оружейный верстак" or "Firearms Workbench"
    end
    return isRussianLocale() and "Станок для патронов" or "Ammunition Workbench"
end

local function injectBenchStringTable(target)
    if type(target) ~= "table" then return end
    local fName = benchDisplayName(FIREARM_BENCH_ID)
    local aName = benchDisplayName(AMMO_BENCH_ID)
    if type(target.firearms_bench) ~= "table" then
        target.firearms_bench = { name = fName }
    elseif target.firearms_bench.name == nil then
        target.firearms_bench.name = fName
    end
    if type(target.ammo_bench) ~= "table" then
        target.ammo_bench = { name = aName }
    elseif target.ammo_bench.name == nil then
        target.ammo_bench.name = aName
    end
end

local function cloneBench(wb, id, tierSkins, upgrades, categories, recipes)
    local bench = copyTable(wb)
    bench.id = id
    bench.name = benchDisplayName(id)
    bench.uiId = "player_camp_workbench"
    bench.nameHintUI = { x = 0, y = 0.55 }
    bench.notifyUI = { x = 0.85, y = -1.25 }
    bench.skinList = nil
    bench.levelList = makeLevelList(tierSkins, upgrades)
    bench.recipeCategoryUIList = categories
    bench.recipeList = recipes
    return bench
end

local function injectCampBenches(list, recipeList, itemTable, bwTable)
    if type(list) ~= "table" then
        return false
    end
    local wb = nil
    local hasF, hasA = false, false
    for _, b in ipairs(list) do
        if type(b) == "table" then
            if b.id == "workbench" then wb = b
            elseif b.id == FIREARM_BENCH_ID then hasF = true
            elseif b.id == AMMO_BENCH_ID then hasA = true
            end
        end
    end
    if not wb then
        return false
    end
    local firearms, ammos = collectBenchRecipes(wb, recipeList, itemTable, bwTable)
    if not hasF then
        list[#list + 1] = cloneBench(
            wb,
            FIREARM_BENCH_ID,
            { FIREARM_SKIN_1, FIREARM_SKIN_2, FIREARM_SKIN_3, FIREARM_SKIN_4 },
            FIREARMS_UPGRADES,
            {
                { id = "all", iconFile = "recipe_all2" },
                { id = "weapon", groupNameId = { "category", "weapon_related" }, iconFile = "recipe_weapon2", notGroup = true },
                { id = "component", groupNameId = { "category", "component" }, iconFile = "recipe_misc", notGroup = true },
            },
            firearms
        )
    end
    if not hasA then
        list[#list + 1] = cloneBench(
            wb,
            AMMO_BENCH_ID,
            { AMMO_SKIN_1, AMMO_SKIN_2, AMMO_SKIN_3, AMMO_SKIN_4 },
            AMMO_UPGRADES,
            {
                { id = "all", iconFile = "recipe_all2" },
                { id = "weapon", groupNameId = { "category", "weapon_related" }, iconFile = "recipe_weapon2", notGroup = true },
                { id = "component", groupNameId = { "category", "component" }, iconFile = "recipe_misc", notGroup = true },
            },
            ammos
        )
    end
    stripFirearmsAndAmmoFromWorkbench(wb, recipeList, itemTable, bwTable)
    return true
end

local function makeBenchSkinEntry(id, imageStem, benchKey, worldWidth)
    return {
        id = id,
        imageFile = imageStem,
        nameId = { benchKey, "name" },
        textId = { "skin_default", "text" },
        obj = {
            {
                alpha = 0,
                height = 2.0,
                id = "tap",
                rectRadius = 1.0,
                width = 2.2,
                x = 0,
                y = -0.35,
            },
            {
                imageFile = imageStem,
                objTemplate = "bench",
                width = worldWidth or 2.90,
            },
        },
    }
end

local function injectCampBenchSkins(skinList)
    if type(skinList) ~= "table" then
        return false
    end
    local seen = {}
    for _, s in ipairs(skinList) do
        if type(s) == "table" and s.id then
            seen[s.id] = true
        end
    end
    local defs = {
        { FIREARM_SKIN_1, "fw_firearms_bench_1", "firearms_bench", 2.55 },
        { FIREARM_SKIN_2, "fw_firearms_bench", "firearms_bench", 2.85 },
        { FIREARM_SKIN_3, "fw_firearms_bench_3", "firearms_bench", 3.25 },
        { FIREARM_SKIN_4, "fw_firearms_bench_4", "firearms_bench", 3.65 },
        { FIREARM_SKIN_ID, "fw_firearms_bench", "firearms_bench", 2.85 },
        { AMMO_SKIN_1, "fw_ammo_bench_1", "ammo_bench", 2.55 },
        { AMMO_SKIN_2, "fw_ammo_bench", "ammo_bench", 2.85 },
        { AMMO_SKIN_3, "fw_ammo_bench_3", "ammo_bench", 3.25 },
        { AMMO_SKIN_4, "fw_ammo_bench_4", "ammo_bench", 3.65 },
        { AMMO_SKIN_ID, "fw_ammo_bench", "ammo_bench", 2.85 },
    }
    for _, d in ipairs(defs) do
        if not seen[d[1]] then
            seen[d[1]] = true
            skinList[#skinList + 1] = makeBenchSkinEntry(d[1], d[2], d[3], d[4])
        end
    end
    return true
end

local function injectCampPlacements(campList)
    if type(campList) ~= "table" or type(campList[1]) ~= "table" or type(campList[1].benchList) ~= "table" then
        return false
    end
    local bl = campList[1].benchList
    local hasF, hasA = false, false
    local maxId = 10
    for _, b in ipairs(bl) do
        if type(b) == "table" then
            if b.benchId == FIREARM_BENCH_ID then hasF = true end
            if b.benchId == AMMO_BENCH_ID then hasA = true end
            if type(b.id) == "number" and b.id > maxId then maxId = b.id end
        end
    end
    if not hasF then
        maxId = maxId + 1
        bl[#bl + 1] = { benchId = FIREARM_BENCH_ID, id = maxId, x = -5.0, y = -4.3, eventForAccess = { needLevel = { 1 } } }
    end
    if not hasA then
        maxId = maxId + 1
        bl[#bl + 1] = { benchId = AMMO_BENCH_ID, id = maxId, x = -10.2, y = -2.4, eventForAccess = { needLevel = { 1 } } }
    end
    return true
end

local cachedRecipes = nil
local cachedCampBenches = nil
local registeredInFramework = false

local function registerWithCampFramework()
    if registeredInFramework then return true end
    local cf = _G.GeigerCampFramework
        or (ModAPI and type(ModAPI.getFramework) == "function" and ModAPI.getFramework("geiger_camp_framework", "2.0.0"))
    if type(cf) == "table" and type(cf.registerBench) == "function" then
        cf.registerBench({
            id = FIREARM_BENCH_ID,
            name = benchDisplayName(FIREARM_BENCH_ID),
            preferredPlot = "I1",
            preferredZone = "west",
            defaultX = -5.0,
            defaultY = -4.3,
        })
        cf.registerBench({
            id = AMMO_BENCH_ID,
            name = benchDisplayName(AMMO_BENCH_ID),
            preferredPlot = "I2",
            preferredZone = "west",
            defaultX = -10.2,
            defaultY = -2.4,
        })
        registeredInFramework = true
        return true
    end
    return false
end

local syncSignature = nil

local function gameTables()
    local clsItem = ModAPI and ModAPI.getClass and ModAPI.getClass("item")
    local clsBw = ModAPI and ModAPI.getClass and ModAPI.getClass("battle_weapon")
    return clsItem and clsItem.table or nil, clsBw and clsBw.table or nil
end

local function liveBench(id)
    local camp = type(_G.main) == "table" and _G.main.camp or nil
    local mgr = type(camp) == "table" and camp.bench or nil
    if type(mgr) ~= "table" or type(mgr.get) ~= "function" then return nil end
    local ok, bench = pcall(mgr.get, mgr, id)
    if ok and type(bench) == "table" then return bench end
    return nil
end

-- Changes whenever a late mod appends to the workbench or to recipe_list.
local function benchSignature()
    local wb = liveBench("workbench")
    if not wb and type(cachedCampBenches) == "table" then
        for _, b in ipairs(cachedCampBenches) do
            if type(b) == "table" and b.id == "workbench" then wb = b end
        end
    end
    local benchCount = wb and type(wb.recipeList) == "table" and #wb.recipeList or 0
    local recipeCount = type(cachedRecipes) == "table" and #cachedRecipes or 0
    return benchCount .. ":" .. recipeCount
end

local function syncBenches(wb, fBench, aBench, itemTable, bwTable)
    if fBench then fBench.name = benchDisplayName(FIREARM_BENCH_ID) end
    if aBench then aBench.name = benchDisplayName(AMMO_BENCH_ID) end
    if not (wb and fBench and aBench) then return end
    if type(fBench.recipeList) ~= "table" or type(aBench.recipeList) ~= "table" then return end
    local firearms, ammos = collectBenchRecipes(wb, cachedRecipes, itemTable, bwTable)
    upsertBenchRecipes(fBench.recipeList, firearms)
    upsertBenchRecipes(aBench.recipeList, ammos)
    sortRecipesByLevel(fBench.recipeList)
    sortRecipesByLevel(aBench.recipeList)
    stripFirearmsAndAmmoFromWorkbench(wb, cachedRecipes, itemTable, bwTable)
end

local function syncAll()
    registerWithCampFramework()
    ammoSetCache = setmetatable({}, { __mode = "k" })
    local itemTable, bwTable = gameTables()

    -- Fallback item stubs if firearms_workbenches is loaded standalone without gunsmith_bench.
    if type(itemTable) == "table" then
        local defs = {
            { id = "gsp_pbs1", icon = "steel", name = "PBS-1 Suppressor", desc = "Steel AK baffle suppressor." },
            { id = "gsp_okp7", icon = "electronic_part", name = "OKP-7 Reflex Sight", desc = "Open reflex sight." },
            { id = "gsp_pso1", icon = "electronic_part", name = "PSO-1M2 4x24 Scope", desc = "Soviet 4x24 optic." },
        }
        for _, d in ipairs(defs) do
            if rawget(itemTable, d.id) == nil then
                local donor = rawget(itemTable, d.icon) or rawget(itemTable, "weapons_parts")
                if type(donor) == "table" then
                    local clone = copyTable(donor)
                    clone.id = d.id
                    clone.name = d.name
                    clone.description = d.desc
                    rawset(itemTable, d.id, clone)
                end
            end
        end
    end

    if type(cachedCampBenches) == "table" then
        local found = {}
        for _, b in ipairs(cachedCampBenches) do
            if type(b) == "table" and b.id then found[b.id] = b end
        end
        syncBenches(found.workbench, found[FIREARM_BENCH_ID], found[AMMO_BENCH_ID], itemTable, bwTable)
    end
    -- Built bench objects can hold their own recipe tables; late mods patch those directly.
    syncBenches(liveBench("workbench"), liveBench(FIREARM_BENCH_ID), liveBench(AMMO_BENCH_ID), itemTable, bwTable)
    local rc = _G.RealisticCalibers
    if type(rc) == "table" and type(rc.refresh) == "function" and not rc._fwRefreshWrapped then
        rc._fwRefreshWrapped = true
        local origRcRefresh = rc.refresh
        rc.refresh = function(...)
            local r = origRcRefresh(...)
            syncAll()
            return r
        end
    end
    local hc = _G.RealisticCalibersHardcore
    if type(hc) == "table" and type(hc.refresh) == "function" and not hc._fwRefreshWrapped then
        hc._fwRefreshWrapped = true
        local origHcRefresh = hc.refresh
        hc.refresh = function(...)
            local r = origHcRefresh(...)
            syncAll()
            return r
        end
    end
    injectBenchStringTable(_G.strings)
    syncSignature = benchSignature()
end

local function syncIfChanged()
    if benchSignature() ~= syncSignature then syncAll() end
end

-- Drop gun and ammo rows from a workbench recipe-data list, whichever mod or skin added them.
local function filterWorkbenchList(res)
    if type(res) ~= "table" then return res end
    local itemTable, bwTable = gameTables()
    local out = {}
    for k, v in pairs(res) do
        if type(k) ~= "number" then out[k] = v end
    end
    for i = 1, #res do
        local e = res[i]
        local obj = type(e) == "table" and e.recipeObj or nil
        local data = type(e) == "table" and e.benchRecipeData or nil
        local id = (type(obj) == "table" and obj.id) or (type(data) == "table" and data.id)
            or (type(e) == "table" and e.id) or nil
        local kind = id and classifyRecipe(id, itemTable, bwTable, obj) or nil
        if kind ~= "firearm" and kind ~= "ammo" then out[#out + 1] = e end
    end
    return out
end

-- getRecipeDataList feeds the camp_bench UI: the last point before a recipe is shown.
local function hookBenchMethods(methods)
    if type(methods) ~= "table" or methods.__fwRecipeGuard or type(methods.getRecipeDataList) ~= "function" then
        return methods
    end
    methods.__fwRecipeGuard = true
    local orig = methods.getRecipeDataList
    methods.getRecipeDataList = function(bench, params, ...)
        local id = type(bench) == "table" and bench.id or nil
        if id ~= "workbench" and id ~= FIREARM_BENCH_ID and id ~= AMMO_BENCH_ID then
            return orig(bench, params, ...)
        end
        local ok, err = pcall(syncIfChanged)
        if not ok then print("[" .. MOD_ID .. "] bench sync failed: " .. tostring(err)) end
        local res = orig(bench, params, ...)
        if id == "workbench" then return filterWorkbenchList(res) end
        return res
    end
    return methods
end

if ModAPI and type(ModAPI.addLocalization) == "function" then
    ModAPI.addLocalization({ en = STR_EN, ru_v2 = STR_RU })
elseif ModAPI and type(ModAPI.addStrings) == "function" then
    ModAPI.addStrings("en", STR_EN)
    ModAPI.addStrings("ru_v2", STR_RU)
end

if ModAPI and type(ModAPI.registerAssets) == "function" then
    local spriteMap = {}
    for _, stem in ipairs({
        "fw_firearms_bench_1",
        "fw_firearms_bench",
        "fw_firearms_bench_3",
        "fw_firearms_bench_4",
        "fw_ammo_bench_1",
        "fw_ammo_bench",
        "fw_ammo_bench_3",
        "fw_ammo_bench_4",
    }) do
        local rel = "sprites/" .. stem .. ".png"
        spriteMap["bench_512/" .. stem .. ".png"] = rel
        spriteMap["image/camp/bench_256/" .. stem .. ".png"] = rel
        spriteMap["image/items/skins/" .. stem .. ".png"] = rel
    end
    ModAPI.registerAssets(MOD_ID, spriteMap)
end

if ModAPI and type(ModAPI.onModule) == "function" then
    ModAPI.onModule("lib.recipe.obj_list.recipe_list", function(list)
        cachedRecipes = list
        local n = appendUniqueById(list, ATTACHMENT_RECIPES)
        syncAll()
        if ModAPI.log then ModAPI.log("[" .. MOD_ID .. "] added " .. n .. " attachment recipe(s)") end
        return list
    end)

    ModAPI.onModule("lib.camp.obj_list.camp_bench_skin_list", function(list)
        injectCampBenchSkins(list)
        return list
    end)

    ModAPI.onModule("lib.camp.obj_list.camp_bench_list", function(list)
        cachedCampBenches = list
        injectCampBenches(list, cachedRecipes, nil, nil)
        syncAll()
        if ModAPI.log then ModAPI.log("[" .. MOD_ID .. "] registered firearms_bench + ammo_bench") end
        return list
    end)

    ModAPI.onModule("lib.camp.obj_list.camp_list", function(list)
        if not registerWithCampFramework() then
            injectCampPlacements(list)
        else
            local cf = _G.GeigerCampFramework
            if type(cf) == "table" and type(cf.assignBenchCoords) == "function" then
                cf.assignBenchCoords(list)
            else
                injectCampPlacements(list)
            end
        end
        return list
    end)

    ModAPI.onModule("lib.camp.method.camp_bench_method", hookBenchMethods)
    if type(package) == "table" and type(package.loaded) == "table" then
        hookBenchMethods(package.loaded["lib.camp.method.camp_bench_method"])
    end

    ModAPI.onModule("lib.language_strings.language_strings", function(tbl)
        injectBenchStringTable(tbl)
        return tbl
    end)
end

if ModAPI and type(ModAPI.wrapMethod) == "function" then
    ModAPI.wrapMethod("lib.language_strings.language_master", "load", function(origLoad, selfObj, ...)
        local res = { origLoad(selfObj, ...) }
        syncAll()
        return unpack(res)
    end)
end

if ModAPI and type(ModAPI.onGameBoot) == "function" then
    ModAPI.onGameBoot(syncAll)
end

registerWithCampFramework()

local API = {
    version = "1.6.2",
    isNonFirearmAmmoId = isNonFirearmAmmoId,
    filterWorkbenchList = filterWorkbenchList,
    hookBenchMethods = hookBenchMethods,
    syncAll = syncAll,
    scaleBenchLevel = scaleBenchLevel,
    classifyRecipe = classifyRecipe,
    inferFallbackRawLevel = inferFallbackRawLevel,
    upsertBenchRecipes = upsertBenchRecipes,
    collectBenchRecipes = collectBenchRecipes,
    injectCampBenchSkins = injectCampBenchSkins,
    injectCampBenches = injectCampBenches,
    injectCampPlacements = injectCampPlacements,
    registerWithCampFramework = registerWithCampFramework,
    ATTACHMENT_RECIPES = ATTACHMENT_RECIPES,
}

_G.__firearms_workbenches_loaded = true
_G.FirearmsWorkbenches = API
if ModAPI and ModAPI.log then ModAPI.log("[" .. MOD_ID .. "] loaded") end
return API
