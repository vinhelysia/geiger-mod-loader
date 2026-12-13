-- Store only an origin per campaign slot, outside the game's character data.
-- registerSaveData clears every registered value when *any* slot starts anew.
local M = {}
local key = "living_wasteland_origins"
local active, records, provider

local function finite(n)
    return type(n) == "number" and n == n and math.abs(n) < math.huge
end

local function point(p)
    if type(p) == "table" and finite(p.x) and finite(p.y) then
        return {x=p.x, y=p.y}
    end
end

local function readSlot()
    local c = _G.main and main.character and main.character.table
    if not c or not finite(c.slotId) or c.slotId < 1 or c.slotId ~= math.floor(c.slotId) then return end
    return tostring(c.slotId), c
end

local function legacyStart(c)
    -- The tutorial counter is present only on tutorial campaigns. Its value
    -- counts prior starts and may exceed one. Use the game's configured events.
    local cfg = main.config and main.config.game
    if not cfg or not c.version_start then return end
    local tutorial = tonumber(c.countNewGameTutorial) or 0
    local event = cfg:get(tutorial > 0 and "newGameEvent" or "newGameSkipTutorialEvent")
    for _, pair in ipairs(event and event.setState or {}) do
        if pair[1] == "position" then return point(pair[2]) end
    end
end

local function disabled(api)
    return api.isSandboxMode and api.isSandboxMode()
end

-- Optional map integration. Return an explicit start, nil for normal discovery,
-- or false for a campaign with its own progression. Install before world start.
function M.registerStart(fn)
    assert(type(fn) == "function", "expected a campaign start provider")
    provider = fn
end

local function activate(api, isNew)
    active = nil
    if disabled(api) then return end
    local slot, c = readSlot()
    if not slot then return end
    local saved = api.loadData(key, {})
    records = type(saved) == "table" and saved or {}
    local prior = records[slot]
    local pos
    if provider then
        local ok, supplied = pcall(provider, c.slotId, isNew)
        if not ok or supplied == false then return end
        pos = point(supplied)
    end
    if not pos and isNew then
        pos = point(c.position)
    elseif not pos then
        if type(prior) == "table" and prior.tutorial == c.countNewGameTutorial
            and prior.version == c.version_start then
            pos = point(prior)
        end
        pos = pos or legacyStart(c)
    end
    if not pos then return end
    active = {slot=slot, origin=pos}
    if isNew or provider then
        -- Replacing a slot must leave every other campaign untouched.
        records[slot] = {x=pos.x, y=pos.y, tutorial=c.countNewGameTutorial, version=c.version_start}
        local ok, reason = api.saveData(key, records)
        if not ok then api.log("living_wasteland: origin save failed " .. tostring(reason), true) end
    end
end

function M.install(api)
    -- loadPlayerFile also runs during menu previews, before assigning the
    -- character. Only activate after the game has finished starting a world.
    api.events.on("game:start:post", function(ctx)
        activate(api, ctx.opts and ctx.opts.isNew == true or false)
    end, {priority=-1000})
    return true
end

function M.resolve(api)
    if disabled(api) then return nil, "sandbox" end
    local slot, c = readSlot()
    if not slot or not active or active.slot ~= slot then return nil, "unverified campaign start" end
    local pos = point(c.position)
    local scale = main.config.map:get("tileSizeKm")
    if not pos or not finite(scale) or scale <= 0 then return nil, "unknown map coordinates" end
    local dx, dy = pos.x - active.origin.x, pos.y - active.origin.y
    return math.sqrt(dx*dx + dy*dy) * scale, nil, pos
end

return M
