local api = ...
api = api or _G.ModAPI
if _G.CompanionOverhaul then return _G.CompanionOverhaul end
local C = {version="1.3.0", base="mods/companion_overhaul/", api=api}

local function include(name)
    local files={}
    if debug and debug.getinfo then
        local src=debug.getinfo(1,"S").source:gsub("\\","/")
        local dir=src:match("^@(.*/)")
        if dir then files[1]=dir..name end
    end
    if system and system.pathForFile then
        for _,base in pairs({system.DocumentsDirectory,system.ResourceDirectory}) do
            local path=system.pathForFile(C.base..name,base)
            if path then files[#files+1]=path end
        end
    end
    for _,path in ipairs(files) do
        local f=io.open(path,"rb")
        if f then
            local text=f:read("*a")
            f:close()
            local fn,err=loadstring(text,"@"..path)
            assert(fn,err)
            return fn(C)
        end
    end
    if api.compileLuaFile then return assert(api.compileLuaFile(C.base..name))(C) end
    error("Missing companion module "..name)
end

local hooks=setmetatable({},{__mode="k"})
function C.wrap(obj,key,build)
    if not obj or type(obj[key])~="function" then return end
    local installed=hooks[obj] or {}
    if installed[key]~=obj[key] then
        installed[key]=build(obj[key])
        obj[key]=installed[key]
        hooks[obj]=installed
    end
end

include("camp.lua")
include("training.lua")
include("guard.lua")
include("menu.lua")

-- Only root navigation goes to the roster. Parameterized pet screens
-- (training, returning from commands, etc.) keep their native callbacks.
local function route(previous)
    return function(self,request,...)
        local t=type(request)=="table" and request or nil
        if (request=="ally" or (t and t.id=="ally" and not t.allyObj and not t.notScrollTop))
            and not C.native and C.canOpen() then
            if C.open() then return true end
        end
        return previous(self,request,...)
    end
end

function C.animal(obj,action)
    C.close()
    C.native=true
    local ok,err=pcall(function()
        main.interface:open{id="ally",allyObj=obj,notScrollTop=true}
        if action=="assign" then
            if main.ally:checkCommandComplete{id=obj.id} then
                main.ally.command:complete{id=obj.id}
            else
                local allowed,why=main.ally:checkAccess{id=obj.id,isCommand=true}
                if allowed then main.interface:open{id="ally_command",allyObj=obj}
                else main.animation:run{id="warning",text=why} end
            end
        elseif action=="feed" and main.ally:checkNeedFeed{obj=obj} then
            main.interface:open{id="ally_feed",allyObj=obj}
        elseif action=="heal" and main.ally:checkNeedHealing{id=obj.id} then
            main.interface:open{id="disease_craft",allyId=obj.id,event=obj:getHealingEvent(obj:getObjInfo())}
        end
    end)
    C.native=false
    if not ok then
        print("[companion_overhaul] "..tostring(err))
        C.open()
    end
end

local function attach()
    if not _G.main then return end
    if main.interface then
        C.wrap(main.interface.category,"open",route)
        C.wrap(main.interface,"open",route)
    end
    if main.battle then C.hookBattle(main.battle) end
    if main.ally then C.hookAnimals(main.ally) end
    C.listen()
end

local function onWorld()
    C.close(true)
    C.fight=nil
    attach()
end
_G.CompanionOverhaul=C
api.onGameBoot(attach)
api.events.on("game:load:post",onWorld,{id="companion_overhaul_load"})
api.events.on("game:start:post",onWorld,{id="companion_overhaul_start"})
if api.provide then api.provide("companion_overhaul",C.version,C) end
return C
