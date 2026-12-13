-- The ordinary battle and biome search paths both request an alarm list.
-- Scripted groups use generateObj directly and stay outside this wrapper.
local M = {}
local installed, applied, skipped = false, 0, 0
local last = {}

local function adapt(resolveDanger, log)
    return function(orig, self, params, ...)
        if type(params) ~= "table" or type(params.level) ~= "number"
            or not params.biome or params.configId ~= nil or params.id ~= nil then
            skipped = skipped + 1
            return orig(self, params, ...)
        end
        local ok, danger, reason = pcall(resolveDanger, params)
        if not ok or type(danger) ~= "number" or danger ~= danger or danger < 1 or danger > 100 then
            skipped = skipped + 1
            log("Original encounter rules retained (" .. tostring(ok and reason or danger) .. ")")
            return orig(self, params, ...)
        end
        -- CAR chooses max(level, enemyZoneLevel[zoneLevel], 1). Zone zero
        -- supplies the floor of one only for this copy, including ordinary hunts.
        local request = {}
        for k, v in pairs(params) do request[k] = v end
        request.level, request.zoneLevel = danger, 0
        applied = applied + 1
        last.danger, last.hunt = danger, not not params.isHunt
        return orig(self, request, ...)
    end
end

function M.metrics()
    return {installed=installed, applied=applied, skipped=skipped,
        danger=last.danger, hunt=last.hunt}
end

function M.install(api, resolveDanger, log)
    local wrap = adapt(resolveDanger, log)
    local bound
    local function bind()
        local battle = _G.main and _G.main.battle
        local enemy = battle and battle.enemy
        if not enemy or bound == enemy or type(enemy.getAlarmObjList) ~= "function" then return end
        -- The CAR defines this method *after* class creation. Registering at
        -- creation can succeed yet leave the final implementation untouched.
        if not bound and api.getClass("enemy") == enemy then
            installed = api.wrapClassMethod("enemy", "getAlarmObjList", wrap)
        else
            local previous = enemy.getAlarmObjList
            enemy.getAlarmObjList = function(...) return wrap(previous, ...) end
            installed = true
        end
        if installed then bound = enemy end
    end
    api.onModule("lib.battle.enemy_logic", function(result)
        bind()
        return result
    end)
    api.events.on("game:start:post", bind)
    bind()
    return true
end

return M
