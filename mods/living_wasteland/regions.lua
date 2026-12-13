-- Fictional ratings in order of contamination, destruction, stability, ecology.
-- Coordinates are world tile units. Grid cells are one quarter of a tile.
local M = {}
local profiles = {
    neutral = {30, 30, 70, 30},
    north = {33, 42, 57, 45},
    west = {52, 49, 46, 34},
    central = {76, 79, 27, 42},
    urals = {63, 68, 33, 46},
    siberia = {38, 44, 42, 72},
    east = {42, 45, 49, 59},
    mng = {18, 26, 55, 57},
    chn_north = {60, 68, 37, 42},
    chn_south = {35, 45, 56, 55},
    vnm_north = {30, 38, 70, 57},
    vnm_central = {16, 24, 81, 49},
    vnm_south = {19, 32, 67, 78},
    tha = {24, 35, 74, 59},
    lao = {12, 19, 65, 67},
    khm = {22, 41, 46, 68}
}

local function territory(code, y)
    if code == "chn" then return y < 12 and "chn_north" or "chn_south" end
    if code == "vnm" then
        if y < 15 then return "vnm_north" end
        if y < 16.25 then return "vnm_central" end
        return "vnm_south"
    end
    return profiles[code] and code
end

local function hinterland(x, y)
    if x < 0 or x >= 16 or y < 0 or y >= 9 then return "neutral" end
    if x >= 12 then return "east" end
    if x >= 7 then return "siberia" end
    if x >= 4.8 then return "urals" end
    if y < 2.9 then return "north" end
    if x < 1.4 or y >= 5.4 then return "west" end
    return "central"
end

local function site(city)
    if city.id == "moscow" or city.id == "Chernobil" then return 25 end
    if city.isNearBaseNpc then return -10 end
    local size, rad = tonumber(city.miniCount) or 0, tonumber(city.radiation) or 0
    if size >= 20 or rad >= 3 then return 10 end
    if size <= 6 and rad <= 1 then return -5 end
    return 0
end

local grid, count = {}, 0
local lastX, lastY, lastCity, lastDistance
-- Index the final registry lazily, after other mods have populated it. Do not
-- retain the registry or scan every settlement on movement or per frame.
function M.index(cities)
    local nextGrid, seen = {}, 0
    for _, c in ipairs(cities) do
        if type(c.id) == "string" and type(c.x) == "number" and type(c.y) == "number" then
            local i, j = math.floor(c.x * 4), math.floor(c.y * 4)
            local col = nextGrid[i] or {}
            nextGrid[i] = col
            local cell = col[j] or {}
            col[j] = cell
            local code = c.id:match("^sea_(%a%a%a)_")
            if c.id == "cityyt88a" then code = "mng" end
            local region = territory(code, c.y) or hinterland(c.x, c.y)
            local radius = math.min(0.035, 0.009 + (tonumber(c.miniCount) or 0) * 0.0008)
            cell[#cell + 1] = {x=c.x, y=c.y, id=c.id, region=region,
                radius2=radius*radius, adjustment=site(c)}
            seen = seen + 1
        end
    end
    grid, count = nextGrid, seen
    lastX, lastY, lastCity, lastDistance = nil, nil, nil, nil
    return count
end

function M.count() return count end

local function nearest(x, y)
    -- Hunt previews often query one position repeatedly. Cache only the
    -- spatial lookup so map providers and campaign protection still run.
    if x == lastX and y == lastY then return lastCity, lastDistance end
    local i, j = math.floor(x * 4), math.floor(y * 4)
    local best, d2 = nil, 0.25 * 0.25
    for ix = i - 1, i + 1 do
        local col = grid[ix]
        if col then
            for iy = j - 1, j + 1 do
                local cell = col[iy]
                if cell then
                    for k = 1, #cell do
                        local c = cell[k]
                        local dx, dy = x - c.x, y - c.y
                        local d = dx * dx + dy * dy
                        if d < d2 or (d == d2 and best and c.id < best.id) then
                            best, d2 = c, d
                        end
                    end
                end
            end
        end
    end
    lastX, lastY, lastCity, lastDistance = x, y, best, d2
    return best, d2
end

function M.resolve(pos)
    local x, y = pos.x, pos.y
    local city, d2 = nearest(x, y)
    local region = city and city.region or hinterland(x, y)
    local r = profiles[region]
    local atSite = city and d2 <= city.radius2
    return {contamination=r[1], destruction=r[2], stability=r[3], ecology=r[4],
        adjustment=atSite and city.adjustment or 0,
        source=region, site=atSite and city.id or nil}
end

return M
