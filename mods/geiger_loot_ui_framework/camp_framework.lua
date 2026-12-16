-- camp_framework.lua: Progressive Camp Base Expansion & Modded Workbench Plot Framework (Lua 5.1)
-- Part of Geiger UI Framework (id: geiger_loot_ui_framework). Pure Lua 5.1 (no //, no goto).
local ctx = ...
ctx = ctx or {}

local ModAPI = ctx.ModAPI
local abs, floor, max, min, sqrt = math.abs, math.floor, math.max, math.min, math.sqrt

local CF = {}

CF.TIERS = {
    [0] = { id = 0, name = "Standard Camp",     sizeLabel = "36 x 18", halfW = 18, halfH = 9,    unlockedPlots = 4 },
    [1] = {
        id = 1,
        name = "Expanded Compound",
        sizeLabel = "46 x 23",
        halfW = 23,
        halfH = 11.5,
        unlockedPlots = 16,
        cost = { { "plank", 15 }, { "nail", 30 }, { "scrap_metal", 40 } },
    },
    [2] = {
        id = 2,
        name = "Fortified Base",
        sizeLabel = "56 x 28",
        halfW = 28,
        halfH = 14,
        unlockedPlots = 28,
        cost = { { "metal_plate", 12 }, { "steel", 20 }, { "screw", 30 }, { "simple_part", 8 } },
    },
}

CF.PLOTS = {
    -- Tier 0 (36 x 18 sweet-spot perimeter ring, >= 3.37u clear of all 10 vanilla benches & survivor)
    { id = "I1",  tier = 0, zone = "west",      label = "Arms Yard NW",   x =  -5.0, y =  -4.3 },
    { id = "I2",  tier = 0, zone = "west",      label = "Ammo Yard W",    x = -10.2, y =  -2.4 },
    { id = "I3",  tier = 0, zone = "south",     label = "South Clearing", x =   2.0, y =   4.4 },
    { id = "I4",  tier = 0, zone = "east",      label = "East Clearing",  x =  10.6, y =  -0.4 },
    -- Tier 1 (Expanded Compound 46 x 23 wings, >= 4.00u plot-to-plot)
    { id = "W1",  tier = 1, zone = "west",      label = "West Wing 1",    x = -11.2, y =  -6.4 },
    { id = "W2",  tier = 1, zone = "west",      label = "West Wing 2",    x = -11.8, y =   2.6 },
    { id = "W3",  tier = 1, zone = "west",      label = "West Wing 3",    x = -16.8, y =  -4.4 },
    { id = "W4",  tier = 1, zone = "west",      label = "West Wing 4",    x = -16.8, y =   0.8 },
    { id = "E1",  tier = 1, zone = "east",      label = "East Wing 1",    x =  11.4, y =  -5.4 },
    { id = "E2",  tier = 1, zone = "east",      label = "East Wing 2",    x =  11.8, y =   4.4 },
    { id = "E3",  tier = 1, zone = "east",      label = "East Wing 3",    x =  16.8, y =  -4.4 },
    { id = "E4",  tier = 1, zone = "east",      label = "East Wing 4",    x =  16.8, y =   0.8 },
    { id = "N1",  tier = 1, zone = "north",     label = "North Wing 1",   x =   0.5, y =  -6.4 },
    { id = "N2",  tier = 1, zone = "north",     label = "North Wing 2",   x =   6.6, y =  -6.4 },
    { id = "S1",  tier = 1, zone = "south",     label = "South Wing 1",   x =  -5.4, y =   5.6 },
    { id = "S2",  tier = 1, zone = "south",     label = "South Wing 2",   x =   7.6, y =   6.0 },
    -- Tier 2 (Fortified Base 56 x 28 outer perimeter)
    { id = "FW1", tier = 2, zone = "far_west",  label = "Outer West 1",   x = -16.8, y =   6.0 },
    { id = "FW2", tier = 2, zone = "far_west",  label = "Outer West 2",   x = -22.4, y =  -4.8 },
    { id = "FW3", tier = 2, zone = "far_west",  label = "Outer West 3",   x = -22.4, y =   0.4 },
    { id = "FW4", tier = 2, zone = "far_west",  label = "Outer West 4",   x = -22.4, y =   5.8 },
    { id = "FE1", tier = 2, zone = "far_east",  label = "Outer East 1",   x =  16.8, y =   6.0 },
    { id = "FE2", tier = 2, zone = "far_east",  label = "Outer East 2",   x =  22.4, y =  -4.8 },
    { id = "FE3", tier = 2, zone = "far_east",  label = "Outer East 3",   x =  22.4, y =   0.4 },
    { id = "FE4", tier = 2, zone = "far_east",  label = "Outer East 4",   x =  22.4, y =   5.8 },
    { id = "FN1", tier = 2, zone = "far_north", label = "Outer North 1",  x = -11.2, y = -10.4 },
    { id = "FN2", tier = 2, zone = "far_north", label = "Outer North 2",  x =  11.2, y = -10.4 },
    { id = "FS1", tier = 2, zone = "far_south", label = "Outer South 1",  x = -11.2, y =  10.4 },
    { id = "FS2", tier = 2, zone = "far_south", label = "Outer South 2",  x =  11.2, y =  10.4 },
}

CF.VANILLA_BENCHES = {
    tent_bench = true, workbench = true, fireplace_bench = true,
    kitchen_bench = true, laboratory_bench = true, furnace_bench = true,
    tannery_bench = true, distillery_bench = true, generator_bench = true,
    safe_bench = true,
}

CF.EXCLUSION_POINTS = {
    { id = "camp_survivor", x = 2.5, y = -1.5, radius = 3.5 },
}

CF.ZOOM_STEPS = { 1.0, 0.72, 0.52 }

local PLOT_BY_ID = {}
for _, p in ipairs(CF.PLOTS) do
    PLOT_BY_ID[p.id] = p
end

local registeredBenches = {}
local registeredOrder = {}
local skinBaseTiles = {}
local liveCampList = nil
local liveCampGraphic = nil
local zoomIdx = 1
local mgrOverlay = nil
local campToolbar = nil
local campZoomText = nil
local campScreenActive = false

local state = {
    tier = 0,
    benchPlots = {},
}

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function normalizeTier(t)
    local n = floor(tonumber(t) or 0)
    if n < 0 then return 0 end
    if n > 2 then return 2 end
    return n
end

local function saveState()
    if ModAPI and type(ModAPI.getSaveData) == "function" then
        local okG, sd = pcall(ModAPI.getSaveData, "geiger_camp_expansion")
        if okG and type(sd) == "table" then
            sd.tier = state.tier
            sd.benchPlots = state.benchPlots
        end
    end
    if ModAPI and type(ModAPI.saveData) == "function" then
        pcall(ModAPI.saveData, "geiger_camp_expansion", {
            tier = state.tier,
            benchPlots = state.benchPlots,
        })
    end
end

-- Pure helper: compute mirrored perimeter ground tiles from a skin's 4 base 14x7 tiles.
-- Tier 0 -> 0 extra tiles; Tier 1 -> 8 N/S/E/W wing tiles; Tier 2 -> 12 tiles (full 4x4 grid).
function CF.computeMirroredTiles(baseTiles, tier)
    tier = normalizeTier(tier)
    if tier <= 0 or type(baseTiles) ~= "table" then
        return {}
    end
    local tl, tr, bl, br = baseTiles.tl, baseTiles.tr, baseTiles.bl, baseTiles.br
    if not (tl and tr and bl and br) then
        return {}
    end
    local slots = {
        -- West & East wings
        { gx = -21, gy = -3.5, img = tl, xs = -1, ys =  1, minTier = 1 },
        { gx = -21, gy =  3.5, img = bl, xs = -1, ys =  1, minTier = 1 },
        { gx =  21, gy = -3.5, img = tr, xs = -1, ys =  1, minTier = 1 },
        { gx =  21, gy =  3.5, img = br, xs = -1, ys =  1, minTier = 1 },
        -- North & South wings
        { gx =  -7, gy = -10.5, img = tl, xs =  1, ys = -1, minTier = 1 },
        { gx =   7, gy = -10.5, img = tr, xs =  1, ys = -1, minTier = 1 },
        { gx =  -7, gy =  10.5, img = bl, xs =  1, ys = -1, minTier = 1 },
        { gx =   7, gy =  10.5, img = br, xs =  1, ys = -1, minTier = 1 },
        -- Tier 2 corners
        { gx = -21, gy = -10.5, img = tl, xs = -1, ys = -1, minTier = 2 },
        { gx =  21, gy = -10.5, img = tr, xs = -1, ys = -1, minTier = 2 },
        { gx = -21, gy =  10.5, img = bl, xs = -1, ys = -1, minTier = 2 },
        { gx =  21, gy =  10.5, img = br, xs = -1, ys = -1, minTier = 2 },
    }
    local out = {}
    for _, s in ipairs(slots) do
        if tier >= s.minTier then
            out[#out + 1] = {
                image = s.img,
                x = s.gx,
                y = s.gy,
                width = 14,
                height = 7,
                xScale = s.xs,
                yScale = s.ys,
            }
        end
    end
    return out
end

-- Pure helper: clamp campGroup (x, y) to the active tier footprint and zoom scale.
function CF.clampCampXY(x, y, viewW, viewH, cellW, zoom, tier, insetX, bottomBarH)
    local tdef = CF.TIERS[normalizeTier(tier)]
    local cw = max(1, tonumber(cellW) or 40)
    local z = max(0.2, tonumber(zoom) or 1.0)
    local worldPxW = cw * (tdef.halfW * 2) * z
    local worldPxH = cw * (tdef.halfH * 2) * z
    local vw = max(1, tonumber(viewW) or worldPxW)
    local vh = max(1, tonumber(viewH) or worldPxH)
    local ins = max(0, tonumber(insetX) or 0)
    local bbar = max(0, tonumber(bottomBarH) or 0)

    local maxX = max(0, worldPxW * 0.5 - vw * 0.5 - ins)
    local minX = -maxX
    local maxY = max(0, worldPxH * 0.5 - vh * 0.5)
    local minY = min(maxY, -(max(0, worldPxH * 0.5 - vh * 0.5)) - bbar * 0.5)
    if worldPxH * 0.5 <= vh * 0.5 - bbar then
        minY, maxY = -bbar * 0.25, 0
    end
    return clamp(tonumber(x) or 0, minX, maxX), clamp(tonumber(y) or 0, minY, maxY)
end

local function extractSkinBaseTiles(skin)
    if type(skin) ~= "table" or type(skin.obj) ~= "table" then return nil end
    local res = {}
    for _, item in ipairs(skin.obj) do
        if type(item) == "table" and item.layerId == "ground" and type(item.image) == "string" then
            local ix, iy = tonumber(item.x) or 0, tonumber(item.y) or 0
            if ix < 0 and iy < 0 then res.tl = item.image
            elseif ix > 0 and iy < 0 then res.tr = item.image
            elseif ix < 0 and iy > 0 then res.bl = item.image
            elseif ix > 0 and iy > 0 then res.br = item.image
            end
        end
    end
    if res.tl and res.tr and res.bl and res.br then
        return res
    end
    return nil
end

local function recordSkinList(skinList)
    if type(skinList) ~= "table" then return skinList end
    for _, skin in ipairs(skinList) do
        if type(skin) == "table" and skin.id and not skinBaseTiles[skin.id] then
            local tiles = extractSkinBaseTiles(skin)
            if tiles then skinBaseTiles[skin.id] = tiles end
        end
    end
    return skinList
end

local function resolveGroundGroup(campObj)
    if type(campObj) ~= "table" then return nil end
    if type(campObj.getLayerObj) == "function" then
        local ok1, g1 = pcall(campObj.getLayerObj, campObj, "ground")
        if ok1 and type(g1) == "table" then return g1 end
    end
    if type(campObj.getImageLayerObj) == "function" then
        local ok2, g2 = pcall(campObj.getImageLayerObj, campObj, "ground")
        if ok2 and type(g2) == "table" then return g2 end
    end
    if type(campObj.layerTable) == "table" and type(campObj.layerTable.ground) == "table" then
        return campObj.layerTable.ground
    end
    return nil
end

local function findExpandedBgAsset()
    local candidates = {
        "mods/geiger_loot_ui_framework/bg/camp_bg_expanded.jpg",
        "mods/geiger_loot_ui_framework/assets/camp_bg_expanded.jpg",
    }
    if type(system) == "table" and type(system.pathForFile) == "function" then
        for _, rel in ipairs(candidates) do
            if system.DocumentsDirectory ~= nil then
                local p1 = system.pathForFile(rel, system.DocumentsDirectory)
                if type(p1) == "string" and p1 ~= "" then
                    local f = io.open(p1, "rb")
                    if f then f:close(); return rel, system.DocumentsDirectory end
                end
            end
            if system.ResourceDirectory ~= nil then
                local p2 = system.pathForFile(rel, system.ResourceDirectory)
                if type(p2) == "string" and p2 ~= "" then
                    local f = io.open(p2, "rb")
                    if f then f:close(); return rel, system.ResourceDirectory end
                end
            end
        end
    end
    return nil, nil
end

local function refreshExpandedGround(campObj)
    if type(campObj) ~= "table" then return end
    liveCampGraphic = campObj
    local prev = campObj.__geigerExpandGrp
    if prev and type(prev.removeSelf) == "function" then
        pcall(prev.removeSelf, prev)
    end
    campObj.__geigerExpandGrp = nil

    if type(display) ~= "table" or type(display.newGroup) ~= "function" then
        return
    end
    local groundGrp = resolveGroundGroup(campObj)
    if type(groundGrp) ~= "table" or type(groundGrp.insert) ~= "function" then
        return
    end

    local cellW = (type(campObj.getCellWidth) == "function" and campObj:getCellWidth())
        or campObj.cellWidth or ((tonumber(_G.SHK) or 720) * 0.1)
    local tdef = CF.TIERS[state.tier]
    local fullW, fullH = tdef.halfW * 2 * cellW, tdef.halfH * 2 * cellW

    local holder
    if type(display.newContainer) == "function" and state.tier < 2 then
        holder = display.newContainer(fullW, fullH)
    else
        holder = display.newGroup()
    end
    groundGrp:insert(holder)
    if type(holder.toBack) == "function" then
        holder:toBack()
    end

    -- Solid Day R dirt hit-surface covers 100% of expanded bounds so there is no black void and drag/tap works everywhere.
    if type(display.newRect) == "function" then
        local hitSurface = display.newRect(holder, 0, 0, fullW, fullH)
        if hitSurface then
            hitSurface.isVisible = true
            hitSurface.isHitTestable = true
            if type(hitSurface.setFillColor) == "function" then
                hitSurface:setFillColor(0.365, 0.325, 0.267, 1)
            end
        end
    end

    local skinId = campObj.skinId or "camp_skin1"
    local placedCustom = false
    if skinId == "camp_skin1" and type(display.newImageRect) == "function" then
        local vpath = "image/camp/camp_bg/geiger_camp_expanded.jpg"
        local customImg = nil
        if system and system.ResourceDirectory then
            local okV, imgV = pcall(display.newImageRect, holder, vpath, system.ResourceDirectory, 56 * cellW, 28 * cellW)
            if okV and imgV then customImg = imgV end
        end
        if not customImg then
            local customRel, customDir = findExpandedBgAsset()
            if customRel then
                local okC, imgC = pcall(display.newImageRect, holder, customRel, customDir, 56 * cellW, 28 * cellW)
                if okC and imgC then customImg = imgC end
            end
        end
        if customImg then
            customImg.x = 0
            customImg.y = 0
            placedCustom = true
        end
    end

    if not placedCustom then
        local base = skinBaseTiles[skinId] or skinBaseTiles.camp_skin1
        if base then
            local tiles = CF.computeMirroredTiles(base, max(1, state.tier))
            for _, t in ipairs(tiles) do
                local tw, th = t.width * cellW, t.height * cellW
                local img = nil
                if system and system.ResourceDirectory and type(display.newImageRect) == "function" then
                    local ok, r = pcall(display.newImageRect, holder, t.image, system.ResourceDirectory, tw, th)
                    if ok and r then img = r end
                end
                if not img and type(display.newImageRect) == "function" then
                    local ok2, r2 = pcall(display.newImageRect, holder, t.image, tw, th)
                    if ok2 and r2 then img = r2 end
                end
                if img then
                    img.x = t.x * cellW
                    img.y = t.y * cellW
                    img.xScale = t.xScale
                    img.yScale = t.yScale
                end
            end
        end
    end
    campObj.__geigerExpandGrp = holder
end

local function isPlotUnlocked(plot)
    return plot and plot.tier <= state.tier
end

local function dist2d(ax, ay, bx, by)
    local dx, dy = (ax - bx), (ay - by)
    return sqrt(dx * dx + dy * dy)
end

local function occupiedSet(campEntries, excludeBenchId)
    local occ = {}
    for _, ex in ipairs(CF.EXCLUSION_POINTS) do
        local rad = tonumber(ex.radius) or 3.5
        for _, p in ipairs(CF.PLOTS) do
            if dist2d(ex.x, ex.y, p.x, p.y) < rad then
                occ[p.id] = true
            end
        end
    end
    if type(campEntries) ~= "table" then return occ end
    for _, entry in ipairs(campEntries) do
        if type(entry) == "table" and entry.benchId ~= excludeBenchId then
            local ex, ey = tonumber(entry.x) or 0, tonumber(entry.y) or 0
            local pid = state.benchPlots[entry.benchId]
            if pid and PLOT_BY_ID[pid] and dist2d(ex, ey, PLOT_BY_ID[pid].x, PLOT_BY_ID[pid].y) < 0.8 then
                occ[pid] = true
            end
            for _, p in ipairs(CF.PLOTS) do
                if dist2d(ex, ey, p.x, p.y) < 2.5 then
                    occ[p.id] = true
                end
            end
        end
    end
    return occ
end

local function choosePlotForBench(spec, occ)
    local savedId = state.benchPlots[spec.id]
    if savedId and PLOT_BY_ID[savedId] and isPlotUnlocked(PLOT_BY_ID[savedId]) and not occ[savedId] then
        return PLOT_BY_ID[savedId]
    end
    if spec.preferredPlot and PLOT_BY_ID[spec.preferredPlot] and isPlotUnlocked(PLOT_BY_ID[spec.preferredPlot]) and not occ[spec.preferredPlot] then
        return PLOT_BY_ID[spec.preferredPlot]
    end
    if spec.preferredZone then
        for _, p in ipairs(CF.PLOTS) do
            if isPlotUnlocked(p) and not occ[p.id] and p.zone == spec.preferredZone then
                return p
            end
        end
    end
    for _, p in ipairs(CF.PLOTS) do
        if isPlotUnlocked(p) and not occ[p.id] then
            return p
        end
    end
    return nil
end

function CF.registerBench(spec)
    if type(spec) ~= "table" or type(spec.id) ~= "string" or spec.id == "" then
        return false
    end
    if not registeredBenches[spec.id] then
        registeredOrder[#registeredOrder + 1] = spec.id
    end
    registeredBenches[spec.id] = {
        id = spec.id,
        name = spec.name or spec.id,
        preferredPlot = spec.preferredPlot,
        preferredZone = spec.preferredZone,
        defaultX = tonumber(spec.defaultX),
        defaultY = tonumber(spec.defaultY),
    }
    if liveCampList then
        CF.assignBenchCoords(liveCampList)
    end
    return true
end

function CF.assignBenchCoords(campList)
    if type(campList) ~= "table" or type(campList[1]) ~= "table" or type(campList[1].benchList) ~= "table" then
        return false
    end
    liveCampList = campList
    local bl = campList[1].benchList
    local byId = {}
    local maxNumId = 10
    for _, entry in ipairs(bl) do
        if type(entry) == "table" and entry.benchId then
            byId[entry.benchId] = entry
            if type(entry.id) == "number" and entry.id > maxNumId then
                maxNumId = entry.id
            end
        end
    end

    for _, bid in ipairs(registeredOrder) do
        local spec = registeredBenches[bid]
        local entry = byId[bid]
        local occ = occupiedSet(bl, bid)
        local plot = choosePlotForBench(spec, occ)
        local nx = (plot and plot.x) or spec.defaultX
        local ny = (plot and plot.y) or spec.defaultY
        if entry then
            if nx and ny then
                entry.x, entry.y = nx, ny
            end
            if plot then
                state.benchPlots[bid] = plot.id
            end
        elseif nx and ny then
            maxNumId = maxNumId + 1
            local newEntry = {
                benchId = bid,
                id = maxNumId,
                x = nx,
                y = ny,
                eventForAccess = { needLevel = { 1 } },
            }
            bl[#bl + 1] = newEntry
            byId[bid] = newEntry
            if plot then
                state.benchPlots[bid] = plot.id
            end
        end
    end
    return true
end

function CF.getTier()
    return state.tier
end

function CF.getTierInfo(tier)
    return CF.TIERS[normalizeTier(tier ~= nil and tier or state.tier)]
end

function CF.getUnlockedPlots()
    local list = {}
    for _, p in ipairs(CF.PLOTS) do
        if isPlotUnlocked(p) then
            list[#list + 1] = p
        end
    end
    return list
end

function CF.listModdedBenches()
    local out = {}
    local seen = {}
    local occ = liveCampList and type(liveCampList[1]) == "table" and liveCampList[1].benchList or {}
    local liveById = {}
    for _, e in ipairs(occ) do
        if type(e) == "table" and e.benchId then
            liveById[e.benchId] = e
        end
    end
    for _, bid in ipairs(registeredOrder) do
        local spec = registeredBenches[bid]
        local e = liveById[bid]
        seen[bid] = true
        out[#out + 1] = {
            id = bid,
            name = spec.name or bid,
            plotId = state.benchPlots[bid],
            x = (e and e.x) or spec.defaultX or 0,
            y = (e and e.y) or spec.defaultY or 0,
        }
    end
    for _, e in ipairs(occ) do
        if type(e) == "table" and e.benchId and not CF.VANILLA_BENCHES[e.benchId] and not seen[e.benchId] then
            seen[e.benchId] = true
            out[#out + 1] = {
                id = e.benchId,
                name = e.benchId,
                plotId = state.benchPlots[e.benchId],
                x = tonumber(e.x) or 0,
                y = tonumber(e.y) or 0,
            }
        end
    end
    return out
end

local function moveLiveDisplayBench(benchId, wx, wy)
    if type(liveCampGraphic) ~= "table" then return end
    local cellW = (type(liveCampGraphic.getCellWidth) == "function" and liveCampGraphic:getCellWidth())
        or liveCampGraphic.cellWidth or ((tonumber(_G.SHK) or 720) * 0.1)
    if type(liveCampGraphic.benchTable) == "table" then
        for _, obj in pairs(liveCampGraphic.benchTable) do
            if type(obj) == "table" and type(obj.benchData) == "table" and obj.benchData.id == benchId then
                obj.x = wx * cellW
                obj.y = wy * cellW
            end
        end
    end
end

function CF.moveBench(benchId, plotId)
    local plot = PLOT_BY_ID[plotId]
    if not plot or not isPlotUnlocked(plot) then
        return false, "Plot locked or invalid"
    end
    if not liveCampList or type(liveCampList[1]) ~= "table" or type(liveCampList[1].benchList) ~= "table" then
        state.benchPlots[benchId] = plotId
        saveState()
        return true
    end
    local bl = liveCampList[1].benchList
    local occ = occupiedSet(bl, benchId)
    if occ[plotId] then
        return false, "Plot already occupied"
    end
    local moved = false
    for _, e in ipairs(bl) do
        if type(e) == "table" and e.benchId == benchId then
            e.x = plot.x
            e.y = plot.y
            moved = true
        end
    end
    if not moved then
        return false, "Bench not found in camp"
    end
    state.benchPlots[benchId] = plotId
    saveState()
    moveLiveDisplayBench(benchId, plot.x, plot.y)
    if liveCampGraphic and type(liveCampGraphic.updateAll) == "function" then
        pcall(liveCampGraphic.updateAll, liveCampGraphic)
    end
    return true
end

function CF.cycleNextPlot(benchId)
    local bl = liveCampList and type(liveCampList[1]) == "table" and liveCampList[1].benchList or {}
    local occ = occupiedSet(bl, benchId)
    local cur = state.benchPlots[benchId]
    local startIdx = 0
    for i, p in ipairs(CF.PLOTS) do
        if p.id == cur then
            startIdx = i
            break
        end
    end
    for offset = 1, #CF.PLOTS do
        local idx = ((startIdx + offset - 1) % #CF.PLOTS) + 1
        local cand = CF.PLOTS[idx]
        if isPlotUnlocked(cand) and not occ[cand.id] then
            return CF.moveBench(benchId, cand.id)
        end
    end
    return false, "No open unlocked plots (expand base first)"
end

function CF.setTier(newTier)
    newTier = normalizeTier(newTier)
    state.tier = newTier
    saveState()
    if liveCampGraphic then
        refreshExpandedGround(liveCampGraphic)
    end
    return state.tier
end

function CF.expandFree()
    if state.tier >= 2 then
        return false, "Already at max tier (Fortified Base)"
    end
    CF.setTier(state.tier + 1)
    return true, CF.TIERS[state.tier]
end

local function getItemCount(itemId)
    local inv = type(_G.main) == "table" and _G.main.inventory or nil
    if type(inv) ~= "table" or type(inv.getItemCount) ~= "function" then
        return 0
    end
    local ok1, q1 = pcall(inv.getItemCount, inv, itemId)
    if ok1 and type(q1) == "number" then return q1 end
    local ok2, q2 = pcall(inv.getItemCount, itemId)
    if ok2 and type(q2) == "number" then return q2 end
    return 0
end

local function spendItems(costList)
    local inv = type(_G.main) == "table" and _G.main.inventory or nil
    if type(inv) ~= "table" then return false, "Inventory unavailable" end
    for _, req in ipairs(costList) do
        if getItemCount(req[1]) < req[2] then
            return false, "Need " .. req[2] .. " " .. req[1]
        end
    end
    for _, req in ipairs(costList) do
        local itemId, qty = req[1], req[2]
        local before = getItemCount(itemId)
        if type(inv.spendItemInfo) == "function" then
            pcall(inv.spendItemInfo, inv, { info = { itemId, qty } })
        end
        if getItemCount(itemId) == before then
            local rem = before - qty
            if rem <= 0 and type(inv.removeItem) == "function" then
                pcall(inv.removeItem, inv, itemId)
            elseif rem > 0 and type(inv.setItemQuantity) == "function" then
                pcall(inv.setItemQuantity, inv, itemId, rem)
            end
        end
    end
    if type(inv.afterAction) == "function" then pcall(inv.afterAction) end
    return true
end

function CF.expandWithCost()
    local nextTier = state.tier + 1
    local tdef = CF.TIERS[nextTier]
    if not tdef or not tdef.cost then
        return false, "Already at max tier"
    end
    local ok, err = spendItems(tdef.cost)
    if not ok then
        return false, err
    end
    CF.setTier(nextTier)
    return true, tdef
end

function CF.getActiveZoom()
    return CF.ZOOM_STEPS[zoomIdx] or 1.0
end

local function updateZoomButtonLabel()
    if campZoomText and campZoomText.text ~= nil then
        campZoomText.text = string.format("ZOOM %.1fx", CF.getActiveZoom())
    end
end

function CF.cycleZoom()
    zoomIdx = (zoomIdx % #CF.ZOOM_STEPS) + 1
    local z = CF.getActiveZoom()
    if liveCampGraphic then
        liveCampGraphic.xScale = z
        liveCampGraphic.yScale = z
        local cx, cy = CF.clampCampXY(
            liveCampGraphic.x or 0,
            liveCampGraphic.y or 0,
            _G.SW, _G.SH,
            (liveCampGraphic.getCellWidth and liveCampGraphic:getCellWidth()) or (_G.SHK and _G.SHK * 0.1),
            z, state.tier, 0, (_G.SHK or 720) * 0.12
        )
        if type(liveCampGraphic.setPosition) == "function" then
            pcall(liveCampGraphic.setPosition, liveCampGraphic, { x = cx, y = cy })
        else
            liveCampGraphic.x = cx
            liveCampGraphic.y = cy
        end
    end
    updateZoomButtonLabel()
    return z
end

function CF.focusBench(benchId)
    if not liveCampGraphic then return false end
    local tx, ty = nil, nil
    for _, b in ipairs(CF.listModdedBenches()) do
        if b.id == benchId then
            tx, ty = b.x, b.y
            break
        end
    end
    if not tx then return false end
    local cellW = (type(liveCampGraphic.getCellWidth) == "function" and liveCampGraphic:getCellWidth())
        or liveCampGraphic.cellWidth or ((tonumber(_G.SHK) or 720) * 0.1)
    local z = CF.getActiveZoom()
    local cx, cy = CF.clampCampXY(-tx * cellW * z, -ty * cellW * z, _G.SW, _G.SH, cellW, z, state.tier, 0, (_G.SHK or 720) * 0.12)
    if type(liveCampGraphic.setPosition) == "function" then
        pcall(liveCampGraphic.setPosition, liveCampGraphic, { x = cx, y = cy })
        return true
    end
    return false
end

-- ---- Vanilla Day R parchment Camp Expansion modal ----
local INK = { 0.11, 0.08, 0.04 }
local CREAM = { 1.0, 0.92, 0.74 }
local MUTE = { 0.38, 0.28, 0.16 }
local GOOD = { 0.16, 0.42, 0.08 }

local function safeFont(ttf, fallback)
    if type(native) == "table" and type(native.newFont) == "function" then
        local ok, f = pcall(native.newFont, ttf)
        if ok and f then return f end
    end
    return fallback
end

local function closeManager()
    if mgrOverlay and type(mgrOverlay.removeSelf) == "function" then
        pcall(mgrOverlay.removeSelf, mgrOverlay)
    end
    mgrOverlay = nil
end

local function drawRect(parent, x, y, w, h, fill, stroke)
    local r = display.newRect(parent, x + w * 0.5, y + h * 0.5, w, h)
    if fill then r:setFillColor(fill[1], fill[2], fill[3], fill[4] or 1) end
    if stroke then
        r.strokeWidth = 1.5
        r:setStrokeColor(stroke[1], stroke[2], stroke[3], stroke[4] or 1)
    end
    return r
end

local function drawImg(parent, path, cx, cy, w, h)
    local o
    if system and system.ResourceDirectory then
        local ok, r = pcall(display.newImageRect, parent, path, system.ResourceDirectory, w, h)
        if ok and r then o = r end
    end
    if not o then
        local ok2, r2 = pcall(display.newImageRect, parent, path, w, h)
        if ok2 and r2 then o = r2 end
    end
    if o then o.x, o.y = cx, cy end
    return o
end

local function drawBtn(parent, cx, cy, w, h, label, color, onTap, enabled, fTitle, fSize)
    local hit = drawImg(parent, "image/interface/buttons/button_gray2.png", cx, cy, w, h)
        or display.newRect(parent, cx, cy, w, h)
    local c = enabled == false and { 0.55, 0.53, 0.50, 0.85 } or color
    hit:setFillColor(c[1], c[2], c[3], c[4] or 1)
    local t = display.newText({ parent = parent, text = label, x = cx, y = cy, font = fTitle, fontSize = fSize })
    t:setFillColor(INK[1], INK[2], INK[3])
    if enabled ~= false then
        hit:addEventListener("touch", function(ev)
            if ev.phase == "began" then
                display.getCurrentStage():setFocus(hit)
                hit:setFillColor(c[1] * 0.78, c[2] * 0.78, c[3] * 0.78, 1)
            elseif ev.phase == "ended" or ev.phase == "cancelled" then
                display.getCurrentStage():setFocus(nil)
                hit:setFillColor(c[1], c[2], c[3], 1)
                if ev.phase == "ended" then onTap() end
            end
            return true
        end)
    end
end

local mgrStatusMsg = ""
local mgrPage = 0

function CF.openManager()
    if type(display) ~= "table" or not ModAPI or type(ModAPI.getOverlayLayer) ~= "function" then
        return false
    end
    closeManager()
    local layer = ModAPI.getOverlayLayer()
    if not layer then return false end

    local sw = max(320, tonumber(display.actualContentWidth) or tonumber(display.contentWidth) or 1280)
    local sh = max(240, tonumber(display.actualContentHeight) or tonumber(display.contentHeight) or 720)
    local cx, cy = (tonumber(display.screenOriginX) or 0) + sw * 0.5, (tonumber(display.screenOriginY) or 0) + sh * 0.5
    local u = clamp(min(sw, sh) / 720, 0.55, 1.35)
    local fTitle = safeFont("russo_one.ttf", native and native.systemFontBold)
    local fMono = safeFont("freemono_bold.ttf", native and native.systemFontBold)

    local g = display.newGroup()
    layer:insert(g)
    mgrOverlay = g

    local dim = display.newRect(g, cx, cy, sw, sh)
    dim:setFillColor(0, 0, 0, 0.72)
    dim:addEventListener("touch", function() return true end)

    local mw, mh = min(sw - 36 * u, 920 * u), min(sh - 36 * u, 540 * u)
    local mx, my = cx - mw * 0.5, cy - mh * 0.5
    local paper = drawImg(g, "image/texture/bg_paper.jpg", cx, cy, mw, mh)
        or drawRect(g, mx, my, mw, mh, { 0.85, 0.78, 0.65 })
    if paper then
        paper:setFillColor(0.95, 0.90, 0.80)
        paper.strokeWidth = 3 * u
        paper:setStrokeColor(0.24, 0.16, 0.08)
    end

    local hdrH = 44 * u
    local rib = drawImg(g, "image/interface/bg/name_bg.png", cx, my + hdrH * 0.5, mw - 8 * u, hdrH)
    if rib then rib:setFillColor(0.22, 0.15, 0.08) end
    local curInfo = CF.getTierInfo()
    local hdrTxt = display.newText({
        parent = g,
        text = "CAMP EXPANSION  [" .. curInfo.name .. " - " .. curInfo.sizeLabel .. "]",
        x = cx - 18 * u,
        y = my + hdrH * 0.5,
        font = fTitle,
        fontSize = 18 * u,
    })
    hdrTxt:setFillColor(CREAM[1], CREAM[2], CREAM[3])

    local xBtn = drawImg(g, "image/interface/buttons/shop_button2.png", mx + mw - 26 * u, my + hdrH * 0.5, 34 * u, 34 * u)
        or display.newRect(g, mx + mw - 26 * u, my + hdrH * 0.5, 32 * u, 32 * u)
    xBtn:addEventListener("touch", function(ev)
        if ev.phase == "ended" then closeManager() end
        return true
    end)

    local bodyY = my + hdrH + 10 * u
    local bodyH = mh - hdrH - 36 * u
    local lw = (mw - 30 * u) * 0.44
    local rw = (mw - 30 * u) - lw
    local lx, rx = mx + 10 * u, mx + 20 * u + lw

    drawRect(g, lx, bodyY, lw, bodyH, { 0.92, 0.86, 0.74, 0.82 }, { 0.48, 0.36, 0.22, 0.85 })
    drawRect(g, rx, bodyY, rw, bodyH, { 0.92, 0.86, 0.74, 0.82 }, { 0.48, 0.36, 0.22, 0.85 })

    local nextInfo = CF.TIERS[state.tier + 1]
    local infoLines = {
        "Active Tier: " .. state.tier .. " / 2 (" .. curInfo.name .. ")",
        "Ground Area: " .. curInfo.sizeLabel .. " world units",
        "Unlocked Mod Plots: " .. curInfo.unlockedPlots .. " / " .. #CF.PLOTS,
        "Camera Zoom: " .. string.format("%.2fx", CF.getActiveZoom()),
    }
    for i, ln in ipairs(infoLines) do
        local t = display.newText({ parent = g, text = ln, x = lx + lw * 0.5, y = bodyY + (20 + (i - 1) * 24) * u, font = fMono, fontSize = 14 * u })
        t:setFillColor(INK[1], INK[2], INK[3])
    end

    if nextInfo and nextInfo.cost then
        local nt = display.newText({ parent = g, text = "Next Upgrade -> " .. nextInfo.name .. " (" .. nextInfo.sizeLabel .. "):", x = lx + lw * 0.5, y = bodyY + 132 * u, font = fTitle, fontSize = 14 * u })
        nt:setFillColor(INK[1], INK[2], INK[3])
        local canAfford = true
        for i, req in ipairs(nextInfo.cost) do
            local have = getItemCount(req[1])
            if have < req[2] then canAfford = false end
            local rt = display.newText({
                parent = g,
                text = string.format("- %s: %d / %d", req[1], have, req[2]),
                x = lx + lw * 0.5,
                y = bodyY + (158 + (i - 1) * 22) * u,
                font = fMono,
                fontSize = 13 * u,
            })
            local col = have >= req[2] and GOOD or MUTE
            rt:setFillColor(col[1], col[2], col[3])
        end
        drawBtn(g, lx + lw * 0.5, bodyY + bodyH - 76 * u, lw - 32 * u, 38 * u, "EXPAND BASE", { 0.74, 0.75, 0.34 }, function()
            local ok, msg = CF.expandWithCost()
            mgrStatusMsg = ok and ("Expanded to " .. msg.name .. "!") or tostring(msg)
            CF.openManager()
        end, canAfford, fTitle, 15 * u)
        drawBtn(g, lx + lw * 0.5, bodyY + bodyH - 30 * u, lw - 32 * u, 34 * u, "FREE EXPAND (SANDBOX)", { 1.0, 0.82, 0.56 }, function()
            local ok, msg = CF.expandFree()
            mgrStatusMsg = ok and ("Free-expanded to " .. msg.name .. "!") or tostring(msg)
            CF.openManager()
        end, true, fTitle, 13 * u)
    else
        local mt = display.newText({ parent = g, text = "MAX CAMP SIZE UNLOCKED (56 x 28)", x = lx + lw * 0.5, y = bodyY + 170 * u, font = fTitle, fontSize = 15 * u })
        mt:setFillColor(GOOD[1], GOOD[2], GOOD[3])
    end

    -- Right panel: Modded Workbenches list with GO + NEXT PLOT buttons
    local benches = CF.listModdedBenches()
    local rhTxt = display.newText({ parent = g, text = "MODDED WORKBENCHES (" .. #benches .. ")", x = rx + rw * 0.5, y = bodyY + 18 * u, font = fTitle, fontSize = 15 * u })
    rhTxt:setFillColor(INK[1], INK[2], INK[3])
    local perPage = 5
    local maxPage = max(0, math.ceil(#benches / perPage) - 1)
    mgrPage = clamp(mgrPage, 0, maxPage)
    local startIdx = mgrPage * perPage + 1
    for i = 0, perPage - 1 do
        local b = benches[startIdx + i]
        if not b then break end
        local ry = bodyY + (44 + i * 66) * u
        drawRect(g, rx + 8 * u, ry, rw - 16 * u, 58 * u, { 0.20, 0.16, 0.11, 0.90 }, { 0.52, 0.39, 0.22, 0.85 })
        local pLabel = b.plotId and (b.plotId .. " (" .. PLOT_BY_ID[b.plotId].label .. ")") or string.format("(%.1f, %.1f)", b.x, b.y)
        local bt = display.newText({ parent = g, text = b.name .. "  [" .. pLabel .. "]", x = rx + 18 * u, y = ry + 18 * u, font = fMono, fontSize = 13 * u })
        bt.anchorX = 0
        bt:setFillColor(CREAM[1], CREAM[2], CREAM[3])
        drawBtn(g, rx + rw - 134 * u, ry + 38 * u, 68 * u, 28 * u, "GO", { 1.0, 0.82, 0.56 }, function()
            CF.focusBench(b.id)
            closeManager()
        end, true, fTitle, 12 * u)
        drawBtn(g, rx + rw - 54 * u, ry + 38 * u, 82 * u, 28 * u, "MOVE", { 0.74, 0.75, 0.34 }, function()
            local ok, err = CF.cycleNextPlot(b.id)
            mgrStatusMsg = ok and ("Moved " .. b.name .. " to plot " .. tostring(state.benchPlots[b.id])) or tostring(err)
            CF.openManager()
        end, true, fTitle, 12 * u)
    end
    if maxPage > 0 then
        drawBtn(g, rx + 70 * u, bodyY + bodyH - 26 * u, 86 * u, 28 * u, "PREV", { 1.0, 0.82, 0.56 }, function()
            mgrPage = max(0, mgrPage - 1)
            CF.openManager()
        end, mgrPage > 0, fTitle, 12 * u)
        drawBtn(g, rx + rw - 70 * u, bodyY + bodyH - 26 * u, 86 * u, 28 * u, "NEXT", { 1.0, 0.82, 0.56 }, function()
            mgrPage = min(maxPage, mgrPage + 1)
            CF.openManager()
        end, mgrPage < maxPage, fTitle, 12 * u)
    end

    if mgrStatusMsg ~= "" then
        local st = display.newText({ parent = g, text = mgrStatusMsg, x = cx, y = my + mh - 14 * u, font = fMono, fontSize = 13 * u })
        st:setFillColor(INK[1], INK[2], INK[3])
    end
    return true
end

local function getToolbarLayer()
    if ModAPI and type(ModAPI.getOverlayLayer) == "function" then
        local ok, lyr = pcall(ModAPI.getOverlayLayer)
        if ok and lyr then return lyr end
    end
    if type(display) == "table" and type(display.getCurrentStage) == "function" then
        local ok, stg = pcall(display.getCurrentStage)
        if ok and stg then return stg end
    end
    return nil
end

function CF.hideCampToolbar()
    if campToolbar and type(campToolbar.removeSelf) == "function" then
        pcall(campToolbar.removeSelf, campToolbar)
    end
    campToolbar = nil
    campZoomText = nil
    return true
end

function CF.showCampToolbar()
    if type(display) ~= "table" or type(display.newGroup) ~= "function" or type(display.newText) ~= "function" then
        return false
    end
    local layer = getToolbarLayer()
    if not layer then return false end
    CF.hideCampToolbar()

    local sw = max(320, tonumber(display.actualContentWidth) or tonumber(_G.SW) or tonumber(display.contentWidth) or 1280)
    local sh = max(240, tonumber(display.actualContentHeight) or tonumber(_G.SH) or tonumber(display.contentHeight) or 720)
    local ox = tonumber(display.screenOriginX) or 0
    local oy = tonumber(display.screenOriginY) or 0
    local shk = tonumber(_G.SHK) or min(sw, sh)
    local notch = tonumber(_G.NOTCH_WIDTH) or 0
    local leftInset = 0
    if type(display.getSafeAreaInsets) == "function" then
        local okI, _, lI = pcall(display.getSafeAreaInsets)
        if okI and type(lI) == "number" and lI > 0 then leftInset = lI end
    end

    local left = ox + max(notch, leftInset) + 0.015 * shk
    local top = oy + 0.065 * shk + 0.015 * shk
    local fTitle = safeFont("russo_one.ttf", native and native.systemFontBold)
    local g = display.newGroup()
    if type(layer.insert) == "function" then layer:insert(g) end
    campToolbar = g

    local function makeToolbarBtn(cx, cy, w, h, label, onTap)
        local bg = drawImg(g, "image/interface/buttons/button_gray2.png", cx, cy, w, h)
            or display.newRect(g, cx, cy, w, h)
        if bg and type(bg.setFillColor) == "function" then
            bg:setFillColor(0.74, 0.75, 0.34, 1)
        end
        local txt = display.newText({
            parent = g,
            text = label,
            x = cx,
            y = cy,
            font = fTitle,
            fontSize = max(12, floor(0.026 * shk)),
        })
        if txt and type(txt.setFillColor) == "function" then
            txt:setFillColor(INK[1], INK[2], INK[3])
        end
        if bg and type(bg.addEventListener) == "function" then
            bg:addEventListener("touch", function(ev)
                if ev.phase == "began" then
                    if type(display.getCurrentStage) == "function" then
                        local stg = display.getCurrentStage()
                        if stg and type(stg.setFocus) == "function" then stg:setFocus(bg) end
                    end
                    if type(bg.setFillColor) == "function" then bg:setFillColor(0.56, 0.57, 0.25, 1) end
                elseif ev.phase == "ended" or ev.phase == "cancelled" then
                    if type(display.getCurrentStage) == "function" then
                        local stg = display.getCurrentStage()
                        if stg and type(stg.setFocus) == "function" then stg:setFocus(nil) end
                    end
                    if type(bg.setFillColor) == "function" then bg:setFillColor(0.74, 0.75, 0.34, 1) end
                    if ev.phase == "ended" then onTap() end
                end
                return true
            end)
        end
        return txt
    end

    makeToolbarBtn(left + 0.405 * shk, top + 0.039 * shk, 0.135 * shk, 0.064 * shk, "BASE", function()
        CF.openManager()
    end)
    campZoomText = makeToolbarBtn(
        left + 0.555 * shk,
        top + 0.039 * shk,
        0.145 * shk,
        0.064 * shk,
        string.format("ZOOM %.1fx", CF.getActiveZoom()),
        function() CF.cycleZoom() end
    )
    return true
end

local function extractUiId(arg)
    if type(arg) == "string" then return arg end
    if type(arg) == "table" and type(arg.id) == "string" then return arg.id end
    return nil
end

local CAMP_UI_IDS = {
    camp_navigator = true,
    player_camp_main = true,
}

local CAMP_MODAL_IDS = {
    player_camp_workbench = true,
    player_camp_craft_bench = true,
    player_camp_kitchen = true,
    player_camp_fuel_converter = true,
    player_camp_upgrade = true,
    player_camp_tent = true,
    player_camp_skin = true,
    camp_info = true,
    player_camp_safe = true,
    player_camp_collection = true,
}

local function hookInterfaceLifecycle(iface)
    if type(iface) ~= "table" or iface.__geigerCampToolbarHooked then
        return
    end
    iface.__geigerCampToolbarHooked = true

    if type(iface.open) == "function" then
        local origOpen = iface.open
        iface.open = function(selfObj, uiParam, ...)
            local r = { origOpen(selfObj, uiParam, ...) }
            local uid = extractUiId(uiParam)
            if CAMP_UI_IDS[uid] then
                campScreenActive = true
                CF.showCampToolbar()
            elseif CAMP_MODAL_IDS[uid] then
                CF.hideCampToolbar()
            end
            return unpack(r)
        end
    end

    if type(iface.close) == "function" then
        local origClose = iface.close
        iface.close = function(selfObj, uiParam, ...)
            local r = { origClose(selfObj, uiParam, ...) }
            local uid = extractUiId(uiParam)
            if CAMP_UI_IDS[uid] then
                campScreenActive = false
                CF.hideCampToolbar()
                closeManager()
            elseif CAMP_MODAL_IDS[uid] and campScreenActive then
                CF.showCampToolbar()
            end
            return unpack(r)
        end
    end

    if type(iface.closeAll) == "function" then
        local origCloseAll = iface.closeAll
        iface.closeAll = function(selfObj, ...)
            campScreenActive = false
            CF.hideCampToolbar()
            closeManager()
            return origCloseAll(selfObj, ...)
        end
    end
end

-- A save can retain benches from disabled mods. The game's resource count
-- skips unresolved benches, but the debit loop dereferences them, freezing
-- crafts such as Greenhouse before it reaches the generator.
local function hookCampResourceSpend(methods)
    if type(methods) ~= "table" or methods.__geigerResourceGuard then return methods end
    local spend = methods.spendResourceInfo
    if type(spend) ~= "function" then return methods end
    methods.__geigerResourceGuard = true

    methods.spendResourceInfo = function(camp, params, ...)
        if type(params) ~= "table" or not params.resourceInfo then
            return spend(camp, params, ...)
        end
        local info = params.info or camp:getObjInfo()
        local benches = info and info.benchList
        if type(benches) ~= "table" then return spend(camp, params, ...) end

        -- Allocate only on a missing definition. Never prune the saved list or
        -- retry a partially completed debit; keep every live slot by reference.
        local active
        for i = 1, #benches do
            local entry = benches[i]
            if not (entry and camp:getBenchObj(entry.objId)) then
                if not active then
                    active = {}
                    for j = 1, i - 1 do active[j] = benches[j] end
                end
            elseif active then
                active[#active + 1] = entry
            end
        end
        if not active then return spend(camp, params, ...) end

        local view = setmetatable({ benchList = active }, { __index = info })
        local request = setmetatable({ info = view }, { __index = params })
        return spend(camp, request, ...)
    end
    return methods
end

local function installCampHooks()
    if CF._hooksInstalled or not ModAPI or type(ModAPI.onModule) ~= "function" then
        return
    end
    CF._hooksInstalled = true

    if type(ModAPI.registerAssets) == "function" then
        pcall(ModAPI.registerAssets, "geiger_loot_ui_framework", {
            ["image/camp/camp_bg/geiger_camp_expanded.jpg"] = "bg/camp_bg_expanded.jpg",
        })
    end

    if type(ModAPI.registerSaveData) == "function" then
        pcall(ModAPI.registerSaveData, "geiger_camp_expansion", {
            default = { tier = 0, benchPlots = {} },
            onSave = function()
                return { tier = state.tier, benchPlots = state.benchPlots }
            end,
            onLoad = function(loaded)
                if type(loaded) == "table" then
                    state.tier = normalizeTier(loaded.tier)
                    if type(loaded.benchPlots) == "table" then
                        state.benchPlots = loaded.benchPlots
                    else
                        state.benchPlots = {}
                    end
                end
                if liveCampList then CF.assignBenchCoords(liveCampList) end
                if liveCampGraphic then refreshExpandedGround(liveCampGraphic) end
            end,
        })
    end

    ModAPI.onModule("lib.camp.method.camp_method", hookCampResourceSpend)
    ModAPI.onModule("lib.camp.obj_list.camp_skin_list", recordSkinList)

    ModAPI.onModule("lib.camp.obj_list.camp_list", function(list)
        CF.assignBenchCoords(list)
        return list
    end)

    ModAPI.onModule("lib.camp.graphic.graphic_camp_method", function(tbl)
        if type(tbl) ~= "table" or tbl.__geigerHooked then return tbl end
        tbl.__geigerHooked = true
        local origSkin = tbl.updateSkinObj
        if type(origSkin) == "function" then
            tbl.updateSkinObj = function(selfObj, ...)
                local r = { origSkin(selfObj, ...) }
                refreshExpandedGround(selfObj)
                return unpack(r)
            end
        end
        local origAll = tbl.updateAll
        if type(origAll) == "function" then
            tbl.updateAll = function(selfObj, ...)
                local r = { origAll(selfObj, ...) }
                if not selfObj.__geigerExpandGrp then
                    refreshExpandedGround(selfObj)
                else
                    liveCampGraphic = selfObj
                end
                return unpack(r)
            end
        end
        return tbl
    end)

    ModAPI.onModule("lib.camp.graphic.graphic_camp_touch", function(tbl)
        if type(tbl) ~= "table" or tbl.__geigerHooked then return tbl end
        tbl.__geigerHooked = true
        local origVerify = tbl.verifyXY
        if type(origVerify) == "function" then
            tbl.verifyXY = function(params)
                if type(params) ~= "table" or type(params.target) ~= "table" then
                    return origVerify(params)
                end
                local target = params.target
                liveCampGraphic = target
                local z = tonumber(target.xScale) or CF.getActiveZoom()
                local cellW = (type(target.getCellWidth) == "function" and target:getCellWidth()) or ((tonumber(_G.SHK) or 720) * 0.1)
                local ins = 0
                if type(display) == "table" and type(display.getSafeAreaInsets) == "function" then
                    local okI, t, l, b, r = pcall(display.getSafeAreaInsets)
                    if okI then ins = max(tonumber(t) or 0, tonumber(l) or 0, tonumber(b) or 0, tonumber(r) or 0) end
                end
                return CF.clampCampXY(params.x, params.y, _G.SW, _G.SH, cellW, z, state.tier, ins, (tonumber(_G.SHK) or 720) * 0.12)
            end
        end
        return tbl
    end)

    ModAPI.onModule("lib.interface.ui_function", function(iface)
        hookInterfaceLifecycle(iface)
        if type(_G.main) == "table" and type(_G.main.interface) == "table" then
            hookInterfaceLifecycle(_G.main.interface)
        end
        return iface
    end)

    -- Ensure interface open/close/closeAll hooks are attached even if ui_function loaded before us.
    ModAPI.onGameBoot(function()
        if type(_G.main) == "table" and type(_G.main.interface) == "table" then
            hookInterfaceLifecycle(_G.main.interface)
        end
        if type(package) == "table" and type(package.loaded) == "table" and type(package.loaded["lib.interface.ui_function"]) == "table" then
            hookInterfaceLifecycle(package.loaded["lib.interface.ui_function"])
        end
    end)

    -- Process already-loaded modules if any
    if type(package) == "table" and type(package.loaded) == "table" then
        hookCampResourceSpend(package.loaded["lib.camp.method.camp_method"])
        if package.loaded["lib.camp.obj_list.camp_skin_list"] then
            recordSkinList(package.loaded["lib.camp.obj_list.camp_skin_list"])
        end
        if package.loaded["lib.camp.obj_list.camp_list"] then
            CF.assignBenchCoords(package.loaded["lib.camp.obj_list.camp_list"])
        end
        if package.loaded["lib.interface.ui_function"] then
            hookInterfaceLifecycle(package.loaded["lib.interface.ui_function"])
        end
    end
    if type(_G.main) == "table" and type(_G.main.interface) == "table" then
        hookInterfaceLifecycle(_G.main.interface)
    end
end

installCampHooks()
return CF
