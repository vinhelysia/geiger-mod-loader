-- Run with Lua 5.1 + lfs in a disposable directory with the packaged helper
-- (helper.lua, including request header) and extracted catalog *.lu modules.
local lfs = require("lfs")
assert(lfs.mkdir("docs"))
assert(lfs.mkdir("cache"))
system = {CachesDirectory="cache", DocumentsDirectory="docs",
    pathForFile=function(name, dir) return dir .. "/" .. name end}
local tasks, calls = {}, 0
timer = {performWithDelay=function(_, fn) tasks[#tasks+1] = fn end}
local function drain()
    for i=1,3000 do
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
main = {config={game={get=function() return {} end}},
    server={config={getLink=function() return base end}}}
local names = {}
for file in lfs.dir(".") do
    if file:match("%.lu$") then
        local module = file:sub(1,-4)
        package.preload[module] = assert(loadfile(file))
        for _,obj in ipairs(require(module)) do
            if obj.serverFile then names[obj.pathFile or obj.serverFile] = obj.serverFile end
        end
    end
end
local corrupt = false
local function boot()
    network = {download=function(url, method, cb, opt, name, dir)
        calls = calls + 1
        local h = assert(io.open(dir .. "/" .. name, "wb"))
        local header = ({mp3="ID3", jpg="\255\216\255", png="\137PNG\r\n\26\n"})[url:sub(-3)]
        h:write((corrupt and "<html>" or header) .. string.rep("a",22))
        h:close()
        tasks[#tasks+1] = function() cb({status=200, phase="ended"}) end
        return 1
    end}
    local start
    local api = {onModule=function(k,f) if package.loaded[k] then f(package.loaded[k]) end end,
        onGameBoot=function(f) start=f end}
    assert(loadfile("helper.lua"))(api)
    start()
    drain()
end
boot()
local total = 0
for name in pairs(names) do
    total = total + 1
    assert(lfs.attributes("cache/" .. name), name)
    assert(os.remove("cache/" .. name))
end
assert(total > 600)
local before = calls
boot()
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
