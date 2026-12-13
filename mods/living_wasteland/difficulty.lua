-- Pure regional encounter difficulty scoring. Lua 5.1.
local M = {}

local CEILINGS = {
    { 0, 5 },
    { 50, 10 },
    { 100, 15 },
    { 150, 25 },
    { 200, 40 },
    { 250, 65 },
    { 300, 100 },
}

local function clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

local function number(value)
    local n = tonumber(value)
    if n == nil or n ~= n or n == math.huge or n == -math.huge then
        return nil
    end
    return n
end

function M.ceiling(distanceKm)
    local km = number(distanceKm) or 0
    km = math.max(0, km)
    for i = 1, #CEILINGS - 1 do
        local a, b = CEILINGS[i], CEILINGS[i + 1]
        if km <= b[1] then
            local t = (km - a[1]) / (b[1] - a[1])
            return math.floor(a[2] + (b[2] - a[2]) * t + 0.5)
        end
    end
    return 100
end

function M.score(profile, distanceKm)
    if type(profile) ~= "table" then return nil end
    local contamination = number(profile.contamination)
    local destruction = number(profile.destruction)
    local stability = number(profile.stability)
    local ecology = number(profile.ecology)
    if contamination == nil or destruction == nil or stability == nil or ecology == nil then
        return nil
    end
    contamination = clamp(contamination, 0, 100)
    destruction = clamp(destruction, 0, 100)
    stability = clamp(stability, 0, 100)
    ecology = clamp(ecology, 0, 100)
    local adjustment = number(profile.adjustment) or 0
    local regional = 0.30 * contamination + 0.20 * destruction
        + 0.35 * (100 - stability) + 0.15 * ecology
    local localDanger = clamp(regional + adjustment, 1, 100)
    local km = number(distanceKm)
    if km == nil then km = number(profile.distanceKm) or 0 end
    local danger = math.min(localDanger, M.ceiling(km))
    return math.floor(danger + 0.5)
end

return M
