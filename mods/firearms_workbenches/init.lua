-- Firearms & Ammunition Workbenches (firearms_workbenches v1.6.1)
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

local function isNonFirearmAmmoId(s)
    if type(s) ~= "string" then return false end
    local lo = string.lower(s)
    return string.find(lo, "crossbow", 1, true) ~= nil
        or string.find(lo, "arrow", 1, true) ~= nil
        or string.find(lo, "bolt", 1, true) ~= nil
        or string.find(lo, "sling", 1, true) ~= nil
        or string.find(lo, "blowgun", 1, true) ~= nil
        or string.find(lo, "harpoon", 1, true) ~= nil
        or string.find(lo, "spear", 1, true) ~= nil
end

-- Classify a recipe id as "firearm", "ammo", or nil. Optional itemTable/bwTable let us catch any custom mod gun/ammo.
local function classifyRecipe(recipeId, itemTable, bwTable, recipeObj)
    if type(recipeId) ~= "string" or recipeId == "" then
        return nil
    end
    if isNonFirearmAmmoId(recipeId) then
        return nil
    end
    local giveId = recipeId
    if type(recipeObj) == "table" and type(recipeObj.craft) == "table" and type(recipeObj.craft.give) == "table" then
        local first = recipeObj.craft.give[1]
        if type(first) == "table" and type(first[1]) == "string" then
            giveId = first[1]
        end
    end
    if isNonFirearmAmmoId(giveId) then
        return nil
    end
    if FIREARM_IDS[recipeId] then
        return "firearm"
    end
    if AMMO_IDS[recipeId] then
        return "ammo"
    end
    if string.sub(recipeId, 1, 5) == "ammo_" or string.find(recipeId, "_ammo", 1, true)
        or string.find(recipeId, "_reload", 1, true) or string.sub(recipeId, 1, 6) == "shell_" then
        return "ammo"
    end
    if string.sub(giveId, 1, 5) == "ammo_" or string.find(giveId, "_ammo", 1, true) or string.sub(giveId, 1, 6) == "shell_" then
        return "ammo"
    end
    if type(itemTable) == "table" then
        local it = rawget(itemTable, giveId)
        if type(it) == "table" then
            if type(it.ammo) == "table" and (it.weaponId or (type(bwTable) == "table" and rawget(bwTable, it.weaponId or giveId))) then
                return "firearm"
            end
            if type(bwTable) == "table" then
                local bw = rawget(bwTable, it.weaponId or giveId)
                if type(bw) == "table" and (hasTag(bw.tagList, "firearm_tag") or hasTag(bw.tagList, "range_tag"))
                    and not hasTag(bw.tagList, "melee_tag") and not hasTag(bw.tagList, "crossbow_tag") then
                    return "firearm"
                end
            end
        end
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
    local levels = {
        { skinId = tierSkins[1] },
    }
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
        levels[#levels + 1] = entry
    end
    return levels
end

local FIREARMS_UPGRADES = {
    { duration = 300,   needLevel = 5,  skinTier = 1, free = true, need = { { "scrap_metal", 10, true }, { "screw", 6, true }, { "nail", 8, true }, { "tools_tag", 1 } } },
    { duration = 600,   needLevel = 10, skinTier = 2, free = true, need = { { "weapons_parts", 3, true }, { "simple_part", 2, true }, { "plank", 6, true }, { "screw", 10, true }, { "tools_tag", 1 } } },
    { duration = 1800,  needLevel = 16, skinTier = 2, need = { { "weapons_parts", 5, true }, { "iron", 15, true }, { "simple_part", 4, true }, { "metal_plate", 4, true }, { "tools_tag", 1 } } },
    { duration = 3600,  needLevel = 22, skinTier = 2, need = { { "weapons_parts", 8, true }, { "steel", 10, true }, { "metal_plate", 6, true }, { "coil", 2, true }, { "tools_tag", 1 } } },
    { duration = 7200,  needLevel = 30, skinTier = 3, need = { { "drill_mill", 1, true }, { "weapons_parts", 10, true }, { "steel", 15, true }, { "complex_part", 4, true }, { "tools_tag", 1 } } },
    { duration = 14400, needLevel = 40, skinTier = 3, need = { { "assault_rifle_parts", 4, true }, { "steel", 25, true }, { "aluminium", 15, true }, { "complex_part", 8, true }, { "electricity", 5, true }, { "tools_tag", 1 } } },
    { duration = 21600, needLevel = 52, skinTier = 3, need = { { "metal_lathe", 1, true }, { "assault_rifle_parts", 6, true }, { "steel", 35, true }, { "electro_motor", 1, true }, { "electricity", 10, true }, { "tools_tag", 1 } } },
    { duration = 28800, needLevel = 65, skinTier = 4, need = { { "machine_gun_parts", 4, true }, { "advanced_part", 8, true }, { "steel", 50, true }, { "cable", 10, true }, { "electricity", 15, true }, { "tools_tag", 1 } } },
    { duration = 43200, needLevel = 80, skinTier = 4, need = { { "machine_gun_parts", 8, true }, { "advanced_part", 15, true }, { "steel", 80, true }, { "electro_motor_big", 1, true }, { "electricity", 20, true }, { "tools_tag", 1 } } },
}

local AMMO_UPGRADES = {
    { duration = 300,   needLevel = 5,  skinTier = 1, free = true, need = { { "scrap_metal", 10, true }, { "gunpowder", 30, true }, { "nail", 8, true }, { "tools_tag", 1 } } },
    { duration = 600,   needLevel = 10, skinTier = 2, free = true, need = { { "copper", 6, true }, { "lead", 20, true }, { "gunpowder", 50, true }, { "simple_part", 2, true }, { "tools_tag", 1 } } },
    { duration = 1800,  needLevel = 16, skinTier = 2, need = { { "copper", 12, true }, { "lead", 40, true }, { "sulfur", 20, true }, { "metal_plate", 4, true }, { "tools_tag", 1 } } },
    { duration = 3600,  needLevel = 22, skinTier = 2, need = { { "steel", 10, true }, { "copper", 16, true }, { "saltpeter", 30, true }, { "simple_part", 6, true }, { "tools_tag", 1 } } },
    { duration = 7200,  needLevel = 30, skinTier = 3, need = { { "metal_lathe", 1, true }, { "steel", 15, true }, { "lead", 60, true }, { "complex_part", 4, true }, { "tools_tag", 1 } } },
    { duration = 14400, needLevel = 40, skinTier = 3, need = { { "copper", 25, true }, { "steel", 25, true }, { "gunpowder", 120, true }, { "complex_part", 8, true }, { "electricity", 5, true }, { "tools_tag", 1 } } },
    { duration = 21600, needLevel = 52, skinTier = 3, need = { { "drill_mill", 1, true }, { "copper", 35, true }, { "lead", 100, true }, { "electro_motor", 1, true }, { "electricity", 10, true }, { "tools_tag", 1 } } },
    { duration = 28800, needLevel = 65, skinTier = 4, need = { { "advanced_part", 8, true }, { "steel", 45, true }, { "copper", 45, true }, { "cable", 10, true }, { "electricity", 15, true }, { "tools_tag", 1 } } },
    { duration = 43200, needLevel = 80, skinTier = 4, need = { { "advanced_part", 15, true }, { "steel", 70, true }, { "copper", 60, true }, { "electro_motor_big", 1, true }, { "electricity", 20, true }, { "tools_tag", 1 } } },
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

local function syncAll()
    registerWithCampFramework()
    local clsItem = ModAPI and ModAPI.getClass and ModAPI.getClass("item")
    local clsBw = ModAPI and ModAPI.getClass and ModAPI.getClass("battle_weapon")
    local itemTable = clsItem and clsItem.table or nil
    local bwTable = clsBw and clsBw.table or nil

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
        local wb = nil
        local fBench, aBench = nil, nil
        for _, b in ipairs(cachedCampBenches) do
            if type(b) == "table" then
                if b.id == "workbench" then wb = b
                elseif b.id == FIREARM_BENCH_ID then fBench = b
                elseif b.id == AMMO_BENCH_ID then aBench = b
                end
            end
        end
        if fBench then fBench.name = benchDisplayName(FIREARM_BENCH_ID) end
        if aBench then aBench.name = benchDisplayName(AMMO_BENCH_ID) end
        if wb and fBench and aBench then
            local firearms, ammos = collectBenchRecipes(wb, cachedRecipes, itemTable, bwTable)
            upsertBenchRecipes(fBench.recipeList, firearms)
            upsertBenchRecipes(aBench.recipeList, ammos)
            sortRecipesByLevel(fBench.recipeList)
            sortRecipesByLevel(aBench.recipeList)
            stripFirearmsAndAmmoFromWorkbench(wb, cachedRecipes, itemTable, bwTable)
        end
    end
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
    version = "1.6.0",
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
