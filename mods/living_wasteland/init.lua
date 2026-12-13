-- Living Wasteland for Geiger ModLoader v4.0 and Lua 5.1
local api = ...
local id = "living_wasteland"
local function sibling(name)
    local fn, err
    if api.compileLuaFile then
        fn, err = api.compileLuaFile("mods/" .. id .. "/" .. name .. ".lua")
    else
        -- The offline simulator runs the entry from its original source path.
        local dir = debug.getinfo(1, "S").source:match("^@(.+[/\\])")
        fn, err = loadfile(assert(dir, "unknown mod directory") .. name .. ".lua")
    end
    return assert(fn, err)()
end

local origin, regions = sibling("origin"), sibling("regions")
local difficulty, encounters = sibling("difficulty"), sibling("encounters")
local warnings = {}
local function logOnce(message)
    if not warnings[message] then
        warnings[message] = true
        api.log(id .. ": " .. message)
    end
end

-- Keep the table reference until all onModule callbacks (including Asia)
-- have run. The first world query then builds the compact spatial index.
local pending
api.onModule("lib.location.obj_list.city_list", function(cities)
    pending = cities
    return cities
end)

local overrides = {}
local function profileAt(pos, params)
    if pending then
        regions.index(pending)
        pending = nil
    end
    local profile = regions.resolve(pos)
    for _, provider in ipairs(overrides) do
        local ok, result = pcall(provider, {x=pos.x, y=pos.y}, profile.site, params and params.biome)
        if ok and result == false then return nil, "map excluded" end
        if ok and result ~= nil and difficulty.score(result, 300) then return result end
        if not ok or result ~= nil then logOnce("Invalid region override ignored") end
    end
    return profile
end

local function resolveDanger(params)
    local km, reason, pos = origin.resolve(api)
    if not km then return nil, reason end
    local profile, why = profileAt(pos, params)
    if not profile then return nil, why end
    return difficulty.score(profile, km), nil, profile, km
end

assert(origin.install(api), "cannot track campaign start")
assert(encounters.install(api, resolveDanger, logOnce), "cannot wrap encounter list")
-- Map authors can call ModAPI.getFramework("living_wasteland", "1.0.0")
-- after boot. registerRegion(fn) accepts fn(position, siteId, biome).
-- Return {contamination, destruction, stability, ecology, adjustment, source}
-- with named keys, nil for no match, or false to preserve the map's rules.
local function registerRegion(fn)
    assert(type(fn) == "function", "expected a region provider")
    for _, f in ipairs(overrides) do if f == fn then return end end
    overrides[#overrides + 1] = fn
end

api.provide(id, "1.0.1", {
    registerStart=origin.registerStart, registerRegion=registerRegion,
    profileAt=profileAt, current=resolveDanger,
    score=difficulty.score, metrics=encounters.metrics, indexedCities=regions.count
})
api.log(id .. ": regional encounters and hunts enabled")
