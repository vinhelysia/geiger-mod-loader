-- Run with Lua 5.1 + lfs in a disposable directory with the packaged helper
-- (helper.lua, including request header) and extracted catalog *.lu modules.
-- Follows the Android boot order: helper, main.lu, onGameBoot, then the loading steps
-- that create main.config and require the catalogs. Config must stay nil until then.
local lfs = require("lfs")
assert(lfs.mkdir("docs"))
assert(lfs.mkdir("cache"))
local clock = 0
system = {CachesDirectory="cache", DocumentsDirectory="docs",
    getTimer=function() clock = clock + 1; return clock end,
    pathForFile=function(name, dir) return dir .. "/" .. name end}
local tasks, calls = {}, 0
timer = {performWithDelay=function(_, fn) tasks[#tasks+1] = fn end}
local function drain()
    for i=1,5000 do
        if #tasks == 0 then return end
        table.remove(tasks, 1)()
    end
    error("unbounded retries")
end
local function dummy()
    return {setFillColor=function() end, toFront=function() end, addEventListener=function() end}
end
native = {}
display = {actualContentWidth=700, newGroup=dummy, newText=dummy, newRoundedRect=dummy,
    contentCenterX=350, remove=dummy}
local base = "https://example.invalid/resources/"
local modules, names = {}, {}
for file in lfs.dir(".") do
    if file:match("%.lu$") then
        local module = file:sub(1,-4)
        modules[#modules+1] = module
        package.preload[module] = assert(loadfile(file))
    end
end
assert(#modules == 6, "expected the six catalogs")

local hooks = {}
local plainRequire = require
function require(name)
    if package.loaded[name] ~= nil then return package.loaded[name] end
    local result = plainRequire(name)
    for _, hook in ipairs(hooks[name] or {}) do assert(pcall(hook, result, name)) end
    return result
end

local corrupt = false
local function boot()
    hooks, tasks, main = {}, {}, {loading={}}
    for _, module in ipairs(modules) do package.loaded[module] = nil end
    network = {download=function(url, method, cb, opt, name, dir)
        calls = calls + 1
        local h = assert(io.open(dir .. "/" .. name, "wb"))
        local header = ({mp3="ID3", jpg="\255\216\255", png="\137PNG\r\n\26\n"})[url:sub(-3)]
        h:write((corrupt and "<html>" or header) .. string.rep("a",22))
        h:close()
        tasks[#tasks+1] = function() cb({status=200, phase="ended"}) end
        return 1
    end}
    local onBoot = {}
    local api = {onModule=function(k,f) hooks[k] = hooks[k] or {}; table.insert(hooks[k], f) end,
        onGameBoot=function(f) onBoot[#onBoot+1] = f end}
    assert(loadfile("helper.lua"))(api)
    for _, fn in ipairs(onBoot) do pcall(fn) end

    main.config = {game={get=function() return {"ru", "en"} end}}
    main.server = {config={getLink=function() return base end}}
    for _, module in ipairs(modules) do
        local list = require(module)
        assert(type(list) == "table", module .. " was poisoned before the game loaded it")
        for _, obj in ipairs(list) do
            if obj.serverFile then names[obj.pathFile or obj.serverFile] = obj.serverFile end
        end
    end
end
local function finish()
    main.loading.isFinish = true
    drain()
end

boot()
finish()
local total = 0
for name in pairs(names) do
    total = total + 1
    assert(lfs.attributes("cache/" .. name), name)
    assert(os.remove("cache/" .. name))
end
assert(total > 600)
local before = calls
boot()
for name in pairs(names) do
    assert(not lfs.attributes("cache/" .. name), "restored inside a catalog require: " .. name)
end
-- The game can ask for a file before the background restore reaches it.
local early, got = "sound/auto.mp3", nil
network.download(base .. names[early], "GET", function(e) got = e end, early, "cache")
assert(lfs.attributes("cache/" .. early))
finish()
assert(got and not got.isError)
assert(calls == before)
for name in pairs(names) do assert(lfs.attributes("cache/" .. name), name) end
print("Restored", total, "files without network requests")
local name = "sound/auto.mp3"
assert(os.remove("cache/" .. name))
assert(os.remove("docs/geiger_offline/" .. names[name]))
corrupt = true
local errors = 0
for i=1,3 do
    network.download(base .. names[name], "GET", function(e)
        assert(e.isError)
        errors = errors + 1
    end, name, "cache")
    drain()
end
assert(errors == 3 and calls == before+1 and not lfs.attributes("cache/" .. name))
print("Rejected invalid response and suppressed repeats")
