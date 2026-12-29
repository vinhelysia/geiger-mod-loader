-- BelAZ-A75 "Burevestnik" Nuclear Skyship v1.0.0
-- Clean-room flying nuclear BelAZ mod with try-hard questline + cheat/sandbox access (Shop, Spawner, F9 Menu).
-- Compatible with Day R Survival 1.920.1.2+ / 1.922.3.5 (ModLoader v4.0 "Forge Core", Lua 5.1, PC + Android).

local ModAPI = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

local unpack = table.unpack or unpack
local MOD_ID = "belaz_nuclear_skyship"

local function loadPart(file, ctx)
    if ModAPI and type(ModAPI.compileLuaFile) == "function" then
        local okC, fn = pcall(ModAPI.compileLuaFile, "mods/" .. MOD_ID .. "/" .. file)
        if okC and type(fn) == "function" then
            return fn(ctx)
        end
    end
    local tried = {}
    local info = debug and debug.getinfo and debug.getinfo(1, "S")
    local src = info and info.source
    if type(src) == "string" and src:sub(1, 1) == "@" then
        local dir = src:sub(2):gsub("\\", "/"):match("^(.*)/[^/]+$")
        if dir then tried[#tried + 1] = dir .. "/" .. file end
    end
    if type(system) == "table" and type(system.pathForFile) == "function" then
        for _, base in ipairs({ "DocumentsDirectory", "ResourceDirectory" }) do
            if system[base] ~= nil then
                local okP, p = pcall(system.pathForFile, "mods/" .. MOD_ID .. "/" .. file, system[base])
                if okP and type(p) == "string" and p ~= "" then
                    tried[#tried + 1] = p
                end
            end
        end
    end
    for _, path in ipairs(tried) do
        local f = io.open(path, "rb")
        if f then
            local code = f:read("*a")
            f:close()
            local fn, err = loadstring(code, "@" .. path)
            if not fn then
                error(MOD_ID .. ": syntax error in " .. file .. ": " .. tostring(err))
            end
            return fn(ctx)
        end
    end
    error(MOD_ID .. ": cannot locate module file " .. file)
end

local ctx = { ModAPI = ModAPI }
local D = loadPart("skyship_data.lua", ctx)
ctx.data = D
local Menu = loadPart("skyship_menu.lua", ctx)
ctx.menu = Menu

-- 1. Cross-platform custom asset registration (PC ResourceDirectory + Android DocumentsDirectory)
if ModAPI and type(ModAPI.registerAssets) == "function" then
    ModAPI.registerAssets(MOD_ID, D.ASSETS)
else
    -- Fallback overlay for older ModLoader builds (covers image/texture/imageSheet/pathForFile)
    local function installFallbackOverlay()
        if _G.__belaz_skyship_overlay_installed then return end
        if type(system) ~= "table" or type(system.pathForFile) ~= "function" then return end
        _G.__belaz_skyship_overlay_installed = true
        local origPathForFile = system.pathForFile
        local function resolve(vp)
            if type(vp) ~= "string" then return nil, nil, nil end
            local norm = (vp:gsub("\\", "/"):gsub("^/+", ""))
            local rel = D.ASSETS[norm]
            if not rel then return nil, nil, nil end
            for _, dir in ipairs({ system.DocumentsDirectory, system.ResourceDirectory }) do
                if dir ~= nil then
                    local okP, full = pcall(origPathForFile, rel, dir)
                    if okP and type(full) == "string" and full ~= "" then
                        local fh = io.open(full, "rb")
                        if fh then fh:close() return rel, dir, full end
                    end
                end
            end
            return nil, nil, nil
        end
        local function isDirToken(v)
            return v ~= nil and (v == system.ResourceDirectory or v == system.DocumentsDirectory or type(v) == "userdata")
        end
        local function wrapDisplay(origFn, ...)
            local n = select("#", ...)
            local args = { ... }
            local idx = type(args[1]) == "string" and 1 or (n >= 2 and type(args[2]) == "string" and 2 or nil)
            if idx then
                local rel, dir = resolve(args[idx])
                if rel then
                    args[idx] = rel
                    if isDirToken(args[idx + 1]) then
                        args[idx + 1] = dir
                    else
                        for i = n, idx + 1, -1 do args[i + 1] = args[i] end
                        args[idx + 1] = dir
                        n = n + 1
                    end
                end
            end
            return origFn(unpack(args, 1, n))
        end
        system.pathForFile = function(filename, baseDir)
            local _, _, full = resolve(filename)
            if full then return full end
            return origPathForFile(filename, baseDir)
        end
        if type(display) == "table" then
            if type(display.newImage) == "function" then
                local o = display.newImage
                display.newImage = function(...) return wrapDisplay(o, ...) end
            end
            if type(display.newImageRect) == "function" then
                local o = display.newImageRect
                display.newImageRect = function(...) return wrapDisplay(o, ...) end
            end
        end
        if type(graphics) == "table" and type(graphics.newImageSheet) == "function" then
            local o = graphics.newImageSheet
            graphics.newImageSheet = function(filename, ...)
                local rel, dir = resolve(filename)
                if rel then return o(rel, dir, ...) end
                return o(filename, ...)
            end
        end
    end
    installFallbackOverlay()
end

-- 2. Helpers
local function appendUniqueById(list, entries)
    if type(list) ~= "table" then return list, 0 end
    local seen = {}
    for _, item in ipairs(list) do
        if type(item) == "table" and item.id ~= nil then
            seen[item.id] = true
        end
    end
    local added = 0
    for _, entry in ipairs(entries) do
        if not seen[entry.id] then
            list[#list + 1] = entry
            seen[entry.id] = true
            added = added + 1
        end
    end
    return list, added
end

local function appendUniqueString(list, value)
    if type(list) ~= "table" then return false end
    for i = 1, #list do
        if list[i] == value then return false end
    end
    list[#list + 1] = value
    return true
end

local function setDotPath(root, path, val)
    local segs = {}
    for part in string.gmatch(path, "[^%.]+") do
        segs[#segs + 1] = part
    end
    if #segs == 0 then return end
    local cur = root
    for i = 1, #segs - 1 do
        local k = segs[i]
        if type(cur[k]) ~= "table" then
            cur[k] = {}
        end
        cur = cur[k]
    end
    cur[segs[#segs]] = val
end

local function detectLang()
    local m = _G.main
    if type(m) == "table" and tostring(m) ~= "<main>" then
        if type(m.setting) == "table" and type(m.setting.get) == "function" then
            local okS, sLang = pcall(m.setting.get, m.setting, "language")
            if okS and type(sLang) == "string" and sLang ~= "" then
                local sl = string.lower(sLang)
                if string.sub(sl, 1, 2) == "vi" or sl == "vn" then return "vi" end
                if string.sub(sl, 1, 2) == "ru" then return "ru" end
            end
        end
        if type(m.language) == "table" then
            local okL, raw = pcall(function() return m.language.lang or m.language.currentLang or m.language.id end)
            if okL and type(raw) == "string" then
                local l = string.lower(raw)
                if string.sub(l, 1, 2) == "vi" or l == "vn" then return "vi" end
                if string.sub(l, 1, 2) == "ru" then return "ru" end
            end
        end
    end
    return "en"
end

local function applyLocalizationPairs(tbl, pairsList)
    if type(tbl) ~= "table" then return tbl end
    if #tbl > 0 or type(tbl[1]) == "table" then
        local idxByKey = {}
        for i = 1, #tbl do
            local row = tbl[i]
            if type(row) == "table" and type(row[1]) == "string" then
                idxByKey[row[1]] = i
            end
        end
        for _, pair in ipairs(pairsList) do
            local pos = idxByKey[pair[1]]
            if pos then
                tbl[pos][2] = pair[2]
            else
                tbl[#tbl + 1] = { pair[1], pair[2] }
                idxByKey[pair[1]] = #tbl
            end
        end
        return tbl
    end
    for _, pair in ipairs(pairsList) do
        setDotPath(tbl, pair[1], pair[2])
    end
    return tbl
end

-- 3. Vehicle, Components, Sprites & Map Player Animation Sheet
ModAPI.onModule("lib.items.obj_list.transport", function(list)
    local out, n = appendUniqueById(list, D.TRANSPORT_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " flying transport(s)")
    return out
end)

ModAPI.onModule("lib.items.obj_list.component", function(list)
    local out, n = appendUniqueById(list, D.QUEST_COMPONENT_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " skyship subsystem/blueprint item(s)")
    return out
end)

ModAPI.onModule("lib.interface.image_list", function(list)
    return (appendUniqueById(list, D.IMAGE_LIST_ENTRIES))
end)

ModAPI.onModule("lib.interface.image_sheet_list", function(list)
    return (appendUniqueById(list, D.IMAGE_SHEET_ENTRIES))
end)

ModAPI.onModule("lib.config.map_player_config", function(cfg)
    if type(cfg) == "table" and type(cfg.charTable) == "table" then
        cfg.charTable["belaz_skyship"] = D.MAP_PLAYER_CONFIG
        ModAPI.log(MOD_ID .. ": registered map_player_config.charTable.belaz_skyship")
    end
    return cfg
end)

-- 4. Workbench Recipe (Lv.5)
ModAPI.onModule("lib.recipe.obj_list.recipe_list", function(list)
    local out, n = appendUniqueById(list, D.RECIPE_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " skyship recipe(s)")
    return out
end)

ModAPI.onModule("lib.camp.obj_list.camp_bench_list", function(list)
    if type(list) ~= "table" then return list end
    for _, bench in ipairs(list) do
        if type(bench) == "table" and bench.id == "workbench" and type(bench.recipeList) == "table" then
            local _, n = appendUniqueById(bench.recipeList, D.WORKBENCH_UNLOCKS)
            ModAPI.log(MOD_ID .. ": unlocked " .. n .. " skyship recipe(s) on workbench Lv.5")
            break
        end
    end
    return list
end)

-- 5. Try-Hard Questline (Korolev NPC, 3 World Sites, Guardians, Loot, Quest Journal)
ModAPI.onModule("lib.npc.obj_list.npc_list", function(list)
    return (appendUniqueById(list, D.NPC_ENTRIES))
end)

ModAPI.onModule("lib.location.obj_list.location_list", function(list)
    local out, n = appendUniqueById(list, D.LOCATION_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " skyship quest landmark(s)")
    return out
end)

ModAPI.onModule("lib.loot.obj_list.location_loot_list", function(list)
    return (appendUniqueById(list, D.LOCATION_LOOT_ENTRIES))
end)

ModAPI.onModule("lib.random_event.obj_list.random_event_list", function(list)
    local out, n = appendUniqueById(list, D.RANDOM_EVENT_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " skyship event(s)")
    return out
end)

ModAPI.onModule("lib.base_npc.obj_list.base_npc_list", function(list)
    if type(list) ~= "table" then return list end
    for _, base in ipairs(list) do
        if type(base) == "table" and base.id == "base_irkutsk" then
            if type(base.npcEventList) ~= "table" then
                base.npcEventList = {}
            end
            if appendUniqueString(base.npcEventList, "belaz_skyship_npc") then
                ModAPI.log(MOD_ID .. ": attached Chief Designer Korolev to base_irkutsk")
            end
            break
        end
    end
    return list
end)

ModAPI.onModule("lib.quest.obj_list.quest_list", function(list)
    local out, n = appendUniqueById(list, D.QUEST_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " skyship questline(s)")
    return out
end)

ModAPI.onModule("lib.config.quest_category_config", function(cfg)
    if type(cfg) ~= "table" then return cfg end
    if type(cfg.questCategoryIdByQuestId) == "table" then
        cfg.questCategoryIdByQuestId["belaz_skyship_quest"] = "other"
    end
    if type(cfg.questCategoryList) == "table" then
        for _, cat in ipairs(cfg.questCategoryList) do
            if type(cat) == "table" and cat.id == "other" and type(cat.questList) == "table" then
                appendUniqueString(cat.questList, "belaz_skyship_quest")
                break
            end
        end
    end
    return cfg
end)

-- 6. Caps Shop (Cheat / Shortcut Access — no level or quest gate)
ModAPI.onModule("lib.shop.obj_list.shop_list", function(list)
    local out, n = appendUniqueById(list, D.SHOP_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " Caps Shop offer(s)")
    return out
end)

ModAPI.onModule("lib.config.shop_config", function(cfg)
    if type(cfg) ~= "table" then return cfg end
    if type(cfg.cardTemplatesForObject) == "table" then
        cfg.cardTemplatesForObject["belaz_skyship"] = {
            cardId = "ui_shop_transport_card",
            bgImage = "shop_transport_belaz_skyship",
        }
        cfg.cardTemplatesForObject["belaz_skyship_quest_kit"] = {
            cardId = "ui_shop_medium_card",
        }
    end
    if type(cfg.shopObjectWeight) == "table" then
        for id, wt in pairs(D.SHOP_WEIGHTS) do
            cfg.shopObjectWeight[id] = wt
        end
    end
    if type(cfg.categoryTable) == "table" then
        for _, catName in ipairs({ "survival", "survival2" }) do
            local catTbl = cfg.categoryTable[catName]
            if type(catTbl) == "table" then
                local existing = {}
                local maxKey = 0
                for k, slot in pairs(catTbl) do
                    if type(k) == "number" and k > maxKey then maxKey = k end
                    if type(slot) == "table" then
                        for _, id in ipairs(slot) do existing[id] = true end
                    end
                end
                for _, id in ipairs({ "belaz_skyship", "belaz_skyship_quest_kit" }) do
                    if not existing[id] then
                        maxKey = maxKey + 1
                        catTbl[maxKey] = { id }
                        existing[id] = true
                    end
                end
            end
        end
    end
    return cfg
end)

-- 7. Localization (all languages fall back to EN; VI and RU native)
local EN_FALLBACK_LANGS = {
    "en", "en_v2", "br", "br_v2", "ch", "ch_v2", "ch_tr", "ch_tr_v2",
    "de", "de_v2", "es", "es_v2", "fr", "fr_v2", "id", "id_v2",
    "it", "it_v2", "ja", "ja_v2", "ko", "ko_v2",
}
for _, code in ipairs(EN_FALLBACK_LANGS) do
    ModAPI.onModule("lib.localization." .. code, function(tbl)
        local pairsList = (detectLang() == "vi") and D.STR_VI or D.STR_EN
        return applyLocalizationPairs(tbl, pairsList)
    end)
end
ModAPI.onModule("lib.localization.ru_v2", function(tbl)
    return applyLocalizationPairs(tbl, D.STR_RU)
end)

-- 8. Boot: sync _G.strings nested dot paths, install F9/mobile Mod Menu, verify quest unlock
ModAPI.onGameBoot(function()
    local function syncStringsForLang()
        if type(_G.strings) ~= "table" or tostring(_G.strings) == "<main>" then
            return
        end
        local lang = detectLang()
        local pairsList = (lang == "vi" and D.STR_VI) or (lang == "ru" and D.STR_RU) or D.STR_EN
        for _, pair in ipairs(pairsList) do
            setDotPath(_G.strings, pair[1], pair[2])
        end
    end
    syncStringsForLang()
    _G.__belaz_skyship_sync_lang = syncStringsForLang

    if Menu and type(Menu.installHooks) == "function" then
        Menu.installHooks()
    end

    -- Auto-check questline start on saves that already completed vanilla BelAZ quest
    local m = _G.main
    if type(m) == "table" and type(m.quest) == "table" and type(m.quest.verifyAll) == "function" then
        if type(m.character) == "table" and type(m.character.get) == "function" then
            local okT, npcTbl = pcall(m.character.get, m.character, "npcKeyTable")
            if okT and type(npcTbl) == "table" and (tonumber(npcTbl.belaz) or 0) >= 3 then
                pcall(m.quest.verifyAll, m.quest)
            end
        end
    end

    ModAPI.log(MOD_ID .. ": boot complete (v" .. D.MOD_VERSION .. ", F9 mod menu ready)")
end)

ModAPI.log(MOD_ID .. ": initialized BelAZ-A75 Nuclear Skyship mod v" .. D.MOD_VERSION)
