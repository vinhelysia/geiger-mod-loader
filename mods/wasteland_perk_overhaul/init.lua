-- Wasteland Specializations & Perk Overhaul (wasteland_perk_overhaul v1.0.1)
-- Pure 4-Branch Specialization Skill Tree for Day R Survival 1.922.3.5 (ModLoader v4.0 / Lua 5.1)

local ModAPI, modMeta = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

if _G.__wpo_loaded then
    return _G.WastelandPerkOverhaul
end
_G.__wpo_loaded = true

local MOD_ID = (type(modMeta) == "table" and type(modMeta.id) == "string" and modMeta.id ~= "" and modMeta.id)
    or "wasteland_perk_overhaul"

local function loadModSibling(relFile)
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

    if ModAPI and type(ModAPI.compileLuaFile) == "function" then
        local okC, cachedFn = pcall(ModAPI.compileLuaFile, "mods/" .. MOD_ID .. "/" .. relFile)
        if okC and type(cachedFn) == "function" then
            return cachedFn()
        end
    end
    error("could not locate sibling module: " .. tostring(relFile))
end

local Data  = loadModSibling("wpo_data.lua")
local Logic = loadModSibling("wpo_logic.lua")
local UI    = loadModSibling("wpo_ui.lua")

local function defaultSaveTable()
    return {
        earlyPointsGranted = 0,
        loadouts = {
            { nameEn = "Loadout A", nameVi = "Bộ Kỹ Năng A", perks = {}, count = 0, points = 0 },
            { nameEn = "Loadout B", nameVi = "Bộ Kỹ Năng B", perks = {}, count = 0, points = 0 },
            { nameEn = "Loadout C", nameVi = "Bộ Kỹ Năng C", perks = {}, count = 0, points = 0 },
        },
    }
end

local liveSaveData = defaultSaveTable()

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
    if ModAPI and type(ModAPI.saveData) == "function" and not (ModAPI.isSandboxMode and ModAPI.isSandboxMode()) then
        pcall(ModAPI.saveData, MOD_ID, sd)
    end
end

if ModAPI and type(ModAPI.registerSaveData) == "function" then
    ModAPI.registerSaveData(MOD_ID, {
        default = defaultSaveTable(),
        onLoad = function(loaded)
            if type(loaded) == "table" then liveSaveData = loaded end
            return liveSaveData
        end,
        onSave = function(current)
            return current or liveSaveData
        end,
    })
elseif ModAPI and type(ModAPI.loadData) == "function" then
    liveSaveData = ModAPI.loadData(MOD_ID, defaultSaveTable()) or liveSaveData
end

Data.registerAll(ModAPI)
Logic.init(ModAPI, Data, getSaveData, flushSaveData)
UI.init(ModAPI, Data, Logic)

if ModAPI and type(ModAPI.events) == "table" and type(ModAPI.events.on) == "function" then
    ModAPI.events.on("game:load:post", function()
        Logic.onBoot()
        UI.onBoot()
    end, { id = "wpo_load_post" })

    ModAPI.events.on("game:start:post", function()
        Logic.onBoot()
        UI.onBoot()
    end, { id = "wpo_start_post" })
end

if ModAPI and type(ModAPI.onGameBoot) == "function" then
    ModAPI.onGameBoot(function()
        Logic.onBoot()
        UI.onBoot()
    end)
end

local api = {
    version = Data.VERSION,
    Data = Data,
    Logic = Logic,
    UI = UI,
    open = function(treeId) UI.open(treeId) end,
    close = function() UI.close() end,
    toggle = function() UI.toggle() end,
    setSimulatedViewport = function(sw, sh, notch) UI.setSimulatedViewport(sw, sh, notch) end,
}

_G.WastelandPerkOverhaul = api
if ModAPI and type(ModAPI.provide) == "function" then
    ModAPI.provide(MOD_ID, Data.VERSION, api)
end
if ModAPI and type(ModAPI.log) == "function" then
    ModAPI.log("[wasteland_perk_overhaul] initialized v" .. Data.VERSION .. " (nodes=" .. #Data.NODES .. ")")
end

return api
