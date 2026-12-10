-- Gunsmith Bench (gunsmith_bench v0.4.0)
-- Attachment custom UI only: 3 plain parts (gsp_pbs1, gsp_okp7, gsp_pso1) -> 5 exact AKM combos (3! = 6 states).
-- Crafting of firearms, parts, and ammo lives in the separate firearms_workbenches vanilla-UI mod. Lua 5.1.
local ModAPI, modMeta = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

if _G.__gunsmith_bench_loaded then
    return _G.GunsmithBench
end

local MOD_ID = (type(modMeta) == "table" and type(modMeta.id) == "string" and modMeta.id ~= "" and modMeta.id)
    or "gunsmith_bench"

local function loadModSibling(relFile, ctx)
    if ModAPI and type(ModAPI.compileLuaFile) == "function" then
        local okC, cachedFn = pcall(ModAPI.compileLuaFile, "mods/" .. MOD_ID .. "/" .. relFile)
        if okC and type(cachedFn) == "function" then
            return cachedFn(ctx)
        end
    end
    local tried = {}
    if debug and type(debug.getinfo) == "function" then
        local info = debug.getinfo(1, "S")
        local src = info and info.source
        if type(src) == "string" and string.sub(src, 1, 1) == "@" then
            local dir = string.match(string.gsub(string.sub(src, 2), "\\", "/"), "^(.*)/[^/]+$")
            if dir then tried[#tried + 1] = dir .. "/" .. relFile end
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
            if code and string.sub(code, 1, 3) == "\239\187\191" then code = string.sub(code, 4) end
            local fn, err = loadstring(code, "@" .. tried[i])
            if not fn then error("compile error in " .. relFile .. ": " .. tostring(err)) end
            return fn(ctx)
        end
    end
    error("could not locate sibling module: " .. tostring(relFile))
end

local ctx = { ModAPI = ModAPI }
ctx.data = loadModSibling("gs_data.lua", ctx)
ctx.data.registerAssets(ModAPI)

local function classTable(id)
    local cls = ModAPI and ModAPI.getClass and ModAPI.getClass(id)
    return (type(cls) == "table" and type(cls.table) == "table") and cls.table or nil
end

local booted = false

local function boot()
    if booted then return true end
    local itemTable = classTable("item")
    local bwTable = classTable("battle_weapon")
    if not itemTable or not bwTable then return false end
    booted = true

    local env = {
        itemTable = itemTable,
        bwTable = bwTable,
        getItem = function(id) return rawget(itemTable, id) end,
        getBattle = function(id) return rawget(bwTable, id) end,
        addStrings = function(map) ModAPI.addStrings("en", map) end,
        nameOf = function(id)
            local obj = rawget(itemTable, id)
            if type(obj) == "table" and type(obj.name) == "string" and obj.name ~= "" then return obj.name end
            return tostring(id)
        end,
        worthOf = function(id)
            local w = type(main) == "table" and main.itemWorth or nil
            local v = w and type(w.table) == "table" and w.table[id] or nil
            return type(v) == "number" and v or 0
        end,
        setWorth = function(id, value)
            local w = type(main) == "table" and main.itemWorth or nil
            if w and type(w.table) == "table" then w.table[id] = value end
        end,
    }
    ctx.env = env
    local partCount, buildCount = ctx.data.registerAll(env)
    ctx.bench = loadModSibling("gs_bench.lua", ctx)
    ctx.ui = loadModSibling("gs_ui.lua", ctx)
    ctx.ui.installEntry()
    ModAPI.log("[gunsmith_bench] booted (parts=" .. partCount .. ", combos=" .. buildCount .. ")")
    return true
end

if not boot() then
    if ModAPI and type(ModAPI.onGameBoot) == "function" then ModAPI.onGameBoot(boot) end
    if ModAPI and type(ModAPI.onClass) == "function" then
        for _, classId in ipairs({ "item", "battle_weapon" }) do
            ModAPI.onClass(classId, boot)
        end
    end
end

local API = {
    version = "0.4.0",
    data = ctx.data,
    ctx = ctx,
    open = function() if booted then ctx.ui.open() end end,
    close = function() if booted then ctx.ui.close() end end,
}

_G.__gunsmith_bench_loaded = true
_G.GunsmithBench = API
ModAPI.log("[gunsmith_bench] loaded")
return API
