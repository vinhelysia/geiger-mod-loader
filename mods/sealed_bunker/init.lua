-- Sealed Bunker. Loads its parts, registers rooms, enemies and the entrances on the map.
local ModAPI = ...
local MOD_ID = "sealed_bunker"

local function loadPart(file, ctx)
    if type(ModAPI.compileLuaFile) == "function" then
        local ok, fn = pcall(ModAPI.compileLuaFile, "mods/" .. MOD_ID .. "/" .. file)
        if ok and type(fn) == "function" then return fn(ctx) end
    end
    local tried = {}
    local info = debug and debug.getinfo and debug.getinfo(1, "S")
    local src = info and info.source
    if type(src) == "string" and src:sub(1, 1) == "@" then
        local dir = src:sub(2):gsub("\\", "/"):match("^(.*)/[^/]+$")
        if dir then tried[#tried + 1] = dir .. "/" .. file end
    end
    if system and system.pathForFile then
        for _, base in ipairs({ "DocumentsDirectory", "ResourceDirectory" }) do
            if system[base] ~= nil then
                local p = system.pathForFile("mods/" .. MOD_ID .. "/" .. file, system[base])
                if type(p) == "string" and p ~= "" then tried[#tried + 1] = p end
            end
        end
    end
    for _, path in ipairs(tried) do
        local f = io.open(path, "rb")
        if f then
            local code = f:read("*a")
            f:close()
            local fn, err = loadstring(code, "@" .. path)
            if not fn then error(MOD_ID .. ": " .. file .. ": " .. tostring(err)) end
            return fn(ctx)
        end
    end
    error(MOD_ID .. ": cannot find " .. file)
end

local ctx = { ModAPI = ModAPI }
local D = loadPart("sb_data.lua", ctx)
ctx.data = D
ctx.run = loadPart("sb_run.lua", ctx)
ctx.battle = loadPart("sb_battle.lua", ctx)
ctx.voice = loadPart("sb_voice.lua", ctx)
ctx.gas = loadPart("sb_gas.lua", ctx)
ctx.loot = loadPart("sb_loot.lua", ctx)
ctx.board = loadPart("sb_board.lua", ctx)
ctx.ui = loadPart("sb_ui.lua", ctx)
local B, UI = ctx.battle, ctx.ui

ModAPI.registerAssets(MOD_ID, D.assets())
ModAPI.registerSaveData(MOD_ID, { default = { best = 0 } })
ModAPI.registerSound(D.newSounds())
ModAPI.appendUniqueById("lib.battle.obj_list.terrain_list", D.newTerrain(1))
ModAPI.appendUniqueById("lib.battle.obj_list.effect_list", D.newEffects())
ModAPI.appendUniqueById("lib.battle.obj_list.weapon_human_list", D.newGuns())
ModAPI.appendUniqueById("lib.battle.obj_list.unit_gen_human_list", D.newUnits())
ctx.loot.register(MOD_ID)

local blank = {}
for x = 1, D.COLS do
    blank[x] = {}
    for y = 1, D.ROWS do blank[x][y] = 1 end
end
ModAPI.appendUniqueById("lib.battle.obj_list.battle_map_list", {
    id = "sb_room", cell = blank, isFixedPosition = true,
    listPosForUnit = { hero = { { 8, 12 } }, ally = { { 9, 12 } }, quest_ally = {}, other = { { 8, 2 } } },
})
ModAPI.appendUniqueById("lib.battle.obj_list.enemy_quest_list", {
    id = "sb_room", mapId = "sb_room", isFixedPosition = true, isInstantBattle = true, notUseAutobattle = true, iconFile = "bandit/a5",
    list = { D.unitId("raider", 1) }, loot = {},
})

local names = {}
for _, s in ipairs(D.SITES) do names["sb_place." .. s.id] = s.en end
for id, name in pairs(D.unitNames) do names["sb_units." .. id] = name end
ModAPI.addStrings("en", names) -- the loader also uses these for every language that has no entry of its own

-- The room template is only for this mod: never let the game pick it for an ordinary fight.
ModAPI.onModule("lib.battle.battle_map.map_logic", function()
    local map = main and main.battle and main.battle.map
    local check = map and map.checkObjList
    if type(check) ~= "function" then return end
    function map:checkObjList(args)
        if args and args.obj and args.obj.id == "sb_room" then return false end
        return check(self, args)
    end
end)

-- The entrances on the map -------------------------------------------------------------------------------------------
local sites = {}
for i, s in ipairs(D.SITES) do
    sites[i] = {
        id = s.id, areaType = 3, imageFile = "sb_entrance", isAlwaysMapDraw = true, isMapTitle = true, isTitleTop = true,
        isGlobalMap = true, imageGlobal = "image/location/sb_map_badge.png", notSearch = true, isRespawn = true,
        nameId = { "sb_place", s.id }, randomEventId = "sb_gate", size = 0.0045, x = s.x, y = s.y,
    }
end
ModAPI.appendUniqueById("lib.location.obj_list.location_list", sites)
ModAPI.registerEvent({
    { id = "sb_gate", choiceTable = { { isEventPause = true, textId = { "buttons", "quit" } } }, episodeTable = { { choiceList = { 1 }, textId = { "sb_place", D.site.id } } } },
})

local function pickLanguage()
    local ok, lang = pcall(function() return main.setting:get("language") end)
    D.lang = ok and lang == "vi" and "vi" or "en"
end
function ctx.enter()
    if B.run or B.busy then return end
    pickLanguage()
    local pos = main.character:get("position")
    if type(pos) == "table" and pos.x and pos.y then D.site = D.siteAt(pos.x, pos.y) end
    B.after(60, "prep window", UI.openPrep)
end

ModAPI.onModule("lib.random_event.random_event_logic", function(module)
    local events = type(module) == "table" and module or main and main.randomEvent
    local run = events and events.run
    if type(run) ~= "function" then return end
    function events:run(args, ...)
        if type(args) == "table" and args.id == "sb_gate" then
            ctx.enter()
            return
        end
        return run(self, args, ...)
    end
end)

if type(ModAPI.provide) == "function" then ModAPI.provide(MOD_ID, "0.7.0", ctx) end
