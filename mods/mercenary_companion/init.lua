-- Wasteland PMC Contractors (mercenary_companion v1.1.2)
-- Contract specialized human PMC & Stalker companions from the Syndicate at Survivor Settlements,
-- equip them with real vanilla or modded firearms, ammo, armor, and medical gear,
-- issue timed overworld orders, and command them directly or via Tactical AI in combat.
-- Corporate PMC KIA Clause: Fallen PMCs die permanently, all carried gear is lost (unlootable),
-- and a large Company Casualty Fine must be paid before contracting a replacement PMC.
-- 100% Save-Safe (zero custom item or ally IDs written into main.character).

local ModAPI, modMeta = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

if _G.__mercenary_companion_loaded then
    return _G.MercenaryCompanion
end
_G.__mercenary_companion_loaded = true

local MOD_ID = (type(modMeta) == "table" and type(modMeta.id) == "string" and modMeta.id ~= "" and modMeta.id)
    or "mercenary_companion"

local function loadModSibling(relFile)
    if ModAPI and type(ModAPI.compileLuaFile) == "function" then
        local cachedFn = ModAPI.compileLuaFile("mods/" .. MOD_ID .. "/" .. relFile)
        if type(cachedFn) == "function" then
            return cachedFn()
        end
    end
    local tried = {}
    if debug and type(debug.getinfo) == "function" then
        local info = debug.getinfo(1, "S")
        local src = info and info.source
        if type(src) == "string" and string.sub(src, 1, 1) == "@" then
            local selfPath = string.gsub(string.sub(src, 2), "\\", "/")
            local dir = string.match(selfPath, "^(.*)/[^/]+$")
            if dir then
                tried[#tried + 1] = dir .. "/" .. relFile
            end
        end
    end
    if type(system) == "table" and type(system.pathForFile) == "function" then
        if system.DocumentsDirectory ~= nil then
            local p1 = system.pathForFile("mods/" .. MOD_ID .. "/" .. relFile, system.DocumentsDirectory)
            if type(p1) == "string" and p1 ~= "" then tried[#tried + 1] = p1 end
        end
        if system.ResourceDirectory ~= nil then
            local p2 = system.pathForFile("mods/" .. MOD_ID .. "/" .. relFile, system.ResourceDirectory)
            if type(p2) == "string" and p2 ~= "" then tried[#tried + 1] = p2 end
        end
    end

    for i = 1, #tried do
        local f = io.open(tried[i], "rb")
        if f then
            local code = f:read("*a")
            f:close()
            if code and string.sub(code, 1, 3) == "\239\187\191" then
                code = string.sub(code, 4)
            end
            local fn, err = loadstring(code, "@" .. tried[i])
            if not fn then
                error("compile error in " .. relFile .. ": " .. tostring(err))
            end
            return fn()
        end
    end
    error("could not locate sibling module: " .. tostring(relFile))
end

local Roster = loadModSibling("merc_roster.lua")
local Orders = loadModSibling("merc_orders.lua")
local Battle = loadModSibling("merc_battle.lua")
local UI     = loadModSibling("merc_ui.lua")

-- Localization strings for unit templates & mod labels (English CAR hook + dynamic EN/VI boot fallback)
if ModAPI and type(ModAPI.addLocalization) == "function" then
    ModAPI.addLocalization({
        en = {
            ["merc_companion_unit.name"] = "Mercenary Companion",
            ["merc_companion_ai_unit.name"] = "Mercenary Companion",
        },
    })
end

-- Per-save sandbox-isolated state (moddata_mercenary_companion.json)
local liveSaveData = Roster.defaultSaveTable()

local function getSaveData()
    if ModAPI and type(ModAPI.getSaveData) == "function" then
        local sd = ModAPI.getSaveData(MOD_ID)
        if type(sd) == "table" then
            liveSaveData = sd
            return liveSaveData
        end
    end
    return liveSaveData
end

local function flushSaveData()
    local sd = getSaveData()
    Roster.sanitizeSaveTable(sd)
    if ModAPI and type(ModAPI.saveData) == "function" and not (ModAPI.isSandboxMode and ModAPI.isSandboxMode()) then
        pcall(ModAPI.saveData, MOD_ID, sd)
    end
end

if ModAPI and type(ModAPI.registerSaveData) == "function" then
    ModAPI.registerSaveData(MOD_ID, {
        default = Roster.defaultSaveTable(),
        onLoad = function(loaded)
            liveSaveData = Roster.sanitizeSaveTable(loaded)
            UI.refreshHudPill()
            return liveSaveData
        end,
        onSave = function(current)
            return Roster.sanitizeSaveTable(current or liveSaveData)
        end,
    })
elseif ModAPI and type(ModAPI.loadData) == "function" then
    liveSaveData = Roster.sanitizeSaveTable(ModAPI.loadData(MOD_ID, Roster.defaultSaveTable()))
end

-- Wire subsystems
Orders.installFormulaHooks(ModAPI, Roster, getSaveData)
Battle.installHooks(ModAPI, Roster, Orders, getSaveData, flushSaveData)
UI.init(ModAPI, Roster, Orders, Battle, getSaveData, flushSaveData)

if ModAPI and type(ModAPI.events) == "table" and type(ModAPI.events.on) == "function" then
    ModAPI.events.on("game:tick100", function()
        Orders.tickWorld(Roster, getSaveData(), function(msg)
            UI.notifyToast(msg)
        end)
        UI.refreshHudPill()
    end, { id = "merc_companion_tick100" })

    ModAPI.events.on("game:load:post", function()
        Roster.sanitizeSaveTable(getSaveData())
        UI.refreshHudPill()
    end, { id = "merc_companion_load_post" })
end

if ModAPI and type(ModAPI.onGameBoot) == "function" then
    ModAPI.onGameBoot(function()
        Roster.sanitizeSaveTable(getSaveData())
        UI.refreshHudPill()
    end)
end

local hudFrameCounter = 0
if type(Runtime) == "table" and type(Runtime.addEventListener) == "function" then
    Runtime:addEventListener("enterFrame", function()
        hudFrameCounter = hudFrameCounter + 1
        if hudFrameCounter % 45 == 0 then
            pcall(UI.refreshHudPill)
        end
    end)
end

local api = {
    version = "1.1.2",
    Roster = Roster,
    Orders = Orders,
    Battle = Battle,
    UI = UI,
    getSaveData = getSaveData,
    saveNow = flushSaveData,
    openDossier = function(tabId) UI.openDossier(tabId) end,
    closeDossier = function() UI.closeDossier() end,
    toggleDossier = function() UI.toggleDossier() end,
    setSimulatedViewport = function(sw, sh, notch) UI.setSimulatedViewport(sw, sh, notch) end,
    onLanguageChanged = function()
        if UI.isOpen() then UI.renderDossier() else UI.refreshHudPill() end
    end,
}

_G.MercenaryCompanion = api
if ModAPI and type(ModAPI.provide) == "function" then
    ModAPI.provide(MOD_ID, "1.1.2", api)
end
if ModAPI and type(ModAPI.log) == "function" then
    ModAPI.log("[mercenary_companion] initialized v1.1.2")
end

return api
