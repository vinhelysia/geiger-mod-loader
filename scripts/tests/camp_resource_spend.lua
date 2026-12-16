-- Run from the repository root with Lua 5.1: lua scripts/tests/camp_resource_spend.lua
-- No game data or player save required.
local name = "lib.camp.method.camp_method"
local hooks = {}
local api = {
    onModule = function(key, fn) hooks[key] = fn end,
    onGameBoot = function() end,
}
local definitions = { a = true, b = true }
local missing = { objId = "disabled", power = 7 }
local a, b = { objId = "a", power = 3 }, { objId = "b", power = 7 }
local saved = { benchList = { missing, a, missing, b }, region = "camp" }
local calls, lastRequest = 0
local methods = {}
function methods:getObjInfo() return saved end
function methods:getBenchObj(id) return definitions[id] end

-- Stand-in for the stock routine: a missing definition is fatal, even
-- after an earlier provider has already been charged.
function methods:spendResourceInfo(request, marker)
    calls, lastRequest = calls + 1, request
    local info = request.info or self:getObjInfo()
    local remaining = request.resourceInfo[2]
    assert(info.region == "camp")
    for _, slot in ipairs(info.benchList) do
        assert(self:getBenchObj(slot.objId), "unresolved workbench")
        local amount = math.min(slot.power, remaining)
        slot.power = slot.power - amount
        request.response.paid = request.response.paid + amount
        remaining = remaining - amount
        if remaining == 0 then break end
    end
    return remaining, marker
end

package.loaded[name] = methods
local original = methods.spendResourceInfo
assert(loadfile("mods/geiger_loot_ui_framework/camp_framework.lua"))({ ModAPI = api })
local guarded = methods.spendResourceInfo
assert(guarded ~= original, "already-loaded module was not guarded")
assert(hooks[name](methods) == methods and methods.spendResourceInfo == guarded, "hook must be idempotent")

local function charge(request, expected)
    local before = calls
    local cost = request.resourceInfo[2]
    local remaining, marker = methods:spendResourceInfo(request, "test")
    assert(calls == before + 1 and marker == "test" and remaining == expected)
    assert(request.response.paid == cost - expected)
end

local req = { resourceInfo = { "electricity", 10 }, response = { paid = 0 } }
charge(req, 0)
assert(a.power == 0 and b.power == 0 and missing.power == 7)
assert(req.info == nil and #saved.benchList == 4 and saved.benchList[1] == missing and saved.benchList[3] == missing)

-- Explicit camp, unavailable providers only: no fabricated power.
local other = { benchList = { missing }, region = "camp" }
local explicit = { info = other, resourceInfo = { "electricity", 4 }, response = { paid = 0 } }
charge(explicit, 4)
assert(explicit.info == other and other.benchList[1] == missing and missing.power == 7)

-- Re-enabling a provider must work immediately, without a cached exclusion.
definitions.disabled = true
charge(explicit, 0)
assert(lastRequest == explicit and missing.power == 3)
local fresh = { spendResourceInfo = original }
assert(hooks[name](fresh) == fresh and fresh.spendResourceInfo ~= original, "late-loaded module was not guarded")
print("PASS: missing, interleaved and restored benches; one debit; saved list and return values preserved")
