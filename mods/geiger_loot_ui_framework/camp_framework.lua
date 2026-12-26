-- camp_framework.lua: Geiger Camp Ground, Auto-Tier, Modded Workbench Plot Placement and Pinch/Wheel Camera (v2.1.1)
-- Part of Geiger UI Framework (id: geiger_loot_ui_framework). Pure Lua 5.1.
local ctx = ...
ctx = ctx or {}

local ModAPI = ctx.ModAPI
local FW = ctx.FW
local abs, floor, ceil, max, min, sqrt = math.abs, math.floor, math.ceil, math.max, math.min, math.sqrt

local CF = {}

-- ---- Config block: values verified against Day R 1.922.3.5 (camp_skin_list / camp_list) or derived from it ----
CF.VERSION = "2.1.1"
-- A contact with no event for this long is dead unless it anchors a running pinch.
CF.TOUCH_STALE_MS = 600
-- Crack and read: vanilla safe_bench has 1 slot (camp_bench_list, 1.922.3.5). 6 fills one row of the queue grid.
CF.SAFE_QUEUE_SLOTS = 6
CF.MIN_BENCH_SPACING = 3.4
CF.KEEP_BENCH_SPACING = 3.2
CF.SURVIVOR_RADIUS = 3.5
-- Four 28x14 tiles cut from one 56x28 painting: virtual asset -> file shipped in the mod.
CF.CAMP_GROUND_ASSETS = {
    ["image/camp/camp_bg/geiger_camp_ground_tl.jpg"] = "mods/geiger_loot_ui_framework/bg/camp_ground_tl.jpg",
    ["image/camp/camp_bg/geiger_camp_ground_tr.jpg"] = "mods/geiger_loot_ui_framework/bg/camp_ground_tr.jpg",
    ["image/camp/camp_bg/geiger_camp_ground_bl.jpg"] = "mods/geiger_loot_ui_framework/bg/camp_ground_bl.jpg",
    ["image/camp/camp_bg/geiger_camp_ground_br.jpg"] = "mods/geiger_loot_ui_framework/bg/camp_ground_br.jpg",
}
CF.CAMP_GROUND_TILES = {
    { asset = "image/camp/camp_bg/geiger_camp_ground_tl.jpg", sx = -1, sy = -1 },
    { asset = "image/camp/camp_bg/geiger_camp_ground_tr.jpg", sx = 1, sy = -1 },
    { asset = "image/camp/camp_bg/geiger_camp_ground_bl.jpg", sx = -1, sy = 1 },
    { asset = "image/camp/camp_bg/geiger_camp_ground_br.jpg", sx = 1, sy = 1 },
}
CF.WORLD_FULL_W = 56
CF.WORLD_FULL_H = 28
CF.WORLD_VANILLA_W = 28
CF.WORLD_VANILLA_H = 14

CF.TIERS = {
    [0] = { id = 0, name = "Standard Camp", nameVi = "Trại Tiêu Chuẩn", sizeLabel = "36 x 18", halfW = 18, halfH = 9, unlockedPlots = 4 },
    [1] = {
        id = 1,
        name = "Expanded Compound",
        nameVi = "Khu Mở Rộng",
        sizeLabel = "46 x 23",
        halfW = 23,
        halfH = 11.5,
        unlockedPlots = 16,
        cost = { { "plank", 15 }, { "nail", 30 }, { "scrap_metal", 40 } },
    },
    [2] = {
        id = 2,
        name = "Fortified Base",
        nameVi = "Căn Cứ Kiên Cố",
        sizeLabel = "56 x 28",
        halfW = 28,
        halfH = 14,
        unlockedPlots = 28,
        cost = { { "metal_plate", 12 }, { "steel", 20 }, { "screw", 30 }, { "simple_part", 8 } },
    },
}

-- Plots keep >= 3.4u clearance from all ten vanilla benches, the survivor exclusion (2.5,-1.5,r=3.5) and each other.
-- I1 moved from (-5.0,-4.3) to (-4.6,-4.6): the legacy coordinate was 3.37u from tannery_bench (-6.8,-1.45).
CF.PLOTS = {
    { id = "I1",  tier = 0, zone = "west",      label = "Arms Yard NW",      x =  -4.6, y =  -4.6 },
    { id = "I2",  tier = 0, zone = "west",      label = "Ammo Yard W",       x = -10.2, y =  -2.4 },
    { id = "I3",  tier = 0, zone = "south",     label = "South Clearing",    x =   2.0, y =   4.4 },
    { id = "I4",  tier = 0, zone = "east",      label = "East Clearing",     x =  10.6, y =  -0.4 },
    { id = "W1",  tier = 1, zone = "west",      label = "West Wing 1",       x = -11.2, y =  -6.4 },
    { id = "W2",  tier = 1, zone = "west",      label = "West Wing 2",       x = -11.8, y =   2.6 },
    { id = "W3",  tier = 1, zone = "west",      label = "West Wing 3",       x = -16.8, y =  -4.4 },
    { id = "W4",  tier = 1, zone = "west",      label = "West Wing 4",       x = -16.8, y =   0.8 },
    { id = "E1",  tier = 1, zone = "east",      label = "East Wing 1",       x =  11.4, y =  -5.4 },
    { id = "E2",  tier = 1, zone = "east",      label = "East Wing 2",       x =  11.8, y =   4.4 },
    { id = "E3",  tier = 1, zone = "east",      label = "East Wing 3",       x =  16.8, y =  -4.4 },
    { id = "E4",  tier = 1, zone = "east",      label = "East Wing 4",       x =  16.8, y =   0.8 },
    { id = "N1",  tier = 1, zone = "north",     label = "North Wing 1",      x =   0.5, y =  -6.4 },
    { id = "N2",  tier = 1, zone = "north",     label = "North Wing 2",      x =   6.6, y =  -6.4 },
    { id = "S1",  tier = 1, zone = "south",     label = "South Wing 1",      x =  -5.4, y =   5.6 },
    { id = "S2",  tier = 1, zone = "south",     label = "South Wing 2",      x =   7.6, y =   6.0 },
    { id = "FW1", tier = 2, zone = "far_west",  label = "Outer West 1",      x = -16.8, y =   6.0 },
    { id = "FW2", tier = 2, zone = "far_west",  label = "Outer West 2",      x = -22.4, y =  -4.8 },
    { id = "FW3", tier = 2, zone = "far_west",  label = "Outer West 3",      x = -22.4, y =   0.4 },
    { id = "FW4", tier = 2, zone = "far_west",  label = "Outer West 4",      x = -22.4, y =   5.8 },
    { id = "FE1", tier = 2, zone = "far_east",  label = "Outer East 1",      x =  16.8, y =   6.0 },
    { id = "FE2", tier = 2, zone = "far_east",  label = "Outer East 2",      x =  22.4, y =  -4.8 },
    { id = "FE3", tier = 2, zone = "far_east",  label = "Outer East 3",      x =  22.4, y =   0.4 },
    { id = "FE4", tier = 2, zone = "far_east",  label = "Outer East 4",      x =  22.4, y =   5.8 },
    { id = "FN1", tier = 2, zone = "far_north", label = "Outer North 1",     x = -11.2, y = -10.4 },
    { id = "FN2", tier = 2, zone = "far_north", label = "Outer North 2",     x =  11.2, y = -10.4 },
    { id = "FS1", tier = 2, zone = "far_south", label = "Outer South 1",     x = -11.2, y =  10.4 },
    { id = "FS2", tier = 2, zone = "far_south", label = "Outer South 2",     x =  11.2, y =  10.4 },
}

CF.VANILLA_BENCHES = {
    tent_bench = true, workbench = true, fireplace_bench = true,
    kitchen_bench = true, laboratory_bench = true, furnace_bench = true,
    tannery_bench = true, distillery_bench = true, generator_bench = true,
    safe_bench = true,
}

-- Immutable vanilla fallback positions measured from camp_list (used only when live list is unavailable).
CF.VANILLA_POSITIONS = {
    { id = "tent_bench", x = 6.85, y = -2.15 },
    { id = "workbench", x = -1.6, y = -1.5 },
    { id = "fireplace_bench", x = 0.9, y = 0.14 },
    { id = "kitchen_bench", x = 4.5, y = 1.52 },
    { id = "laboratory_bench", x = -1.5, y = 2.7 },
    { id = "furnace_bench", x = -4.0, y = 0.31 },
    { id = "tannery_bench", x = -6.8, y = -1.45 },
    { id = "distillery_bench", x = 7.9, y = 2.0 },
    { id = "generator_bench", x = -7.9, y = 1.3 },
    { id = "safe_bench", x = 1.3, y = -2.5 },
}

CF.EXCLUSION_POINTS = {
    { id = "camp_survivor", x = 2.5, y = -1.5, radius = 3.5 },
}

local PLOT_BY_ID = {}
for _, p in ipairs(CF.PLOTS) do
    PLOT_BY_ID[p.id] = p
end

local registeredBenches = {}
local registeredOrder = {}
local skinBaseTiles = {}
local liveCampList = nil
local liveCampGraphic = nil
local mgrOverlay = nil
local closeManager
local campScreenActive = false
local campModalCount = 0
local tapGuardUntil = 0
local pinchGuardUntil = 0
local mgrStatusMsg = ""
local mgrStatusIsError = false
local mgrSelectedBench = nil
local mgrPage = 0
local touchStates = setmetatable({}, { __mode = "k" })

local state = {
    tier = 0,
    manualTier = 0,
    autoTier = 0,
    moddedCount = 0,
    expandedMode = false,
    vanillaMode = true,
    benchPlots = {},
    manualPlots = {},
    zoom = nil,
    worldW = 28,
    worldH = 14,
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

local function isFiniteNumber(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function nowMs()
    if type(system) == "table" and type(system.getTimer) == "function" then
        local ok, t = pcall(system.getTimer)
        if ok and isFiniteNumber(t) then return t end
    end
    return os.clock() * 1000
end

local function dist2d(ax, ay, bx, by)
    local dx, dy = (ax or 0) - (bx or 0), (ay or 0) - (by or 0)
    return sqrt(dx * dx + dy * dy)
end

local function lower(v)
    return string.lower(tostring(v or ""))
end

local function humanizeId(id)
    local s = tostring(id or "Bench")
    s = s:gsub("_", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    s = s:gsub("(%a)([%w']*)", function(a, b) return string.upper(a) .. string.lower(b) end)
    if s == "" then return "Bench" end
    return s
end

local function stripMarkup(s)
    if type(s) ~= "string" then return s end
    return (s:gsub("%<[^%>]+%>", ""))
end

function CF.getTier()
    return state.tier
end

function CF.getManualTier()
    return state.manualTier
end

function CF.getAutoTier()
    return state.autoTier
end

function CF.isVanillaMode()
    return state.vanillaMode == true
end

function CF.getModdedBenchCount()
    return state.moddedCount or 0
end

function CF.getTierInfo(tier)
    local t = tier
    if t == nil then t = state.tier end
    return CF.TIERS[normalizeTier(t)]
end

local function isPlotUnlocked(plot)
    return plot ~= nil and plot.tier <= state.tier
end

-- ---- Viewport and camera math ----

local function readSafeInsets(viewW, viewH)
    local left, top, right, bottom = 0, 0, 0, 0
    if type(display) == "table" and type(display.getSafeAreaInsets) == "function" then
        local ok, t, l, b, r = pcall(display.getSafeAreaInsets)
        if ok then
            top = math.max(0, tonumber(t) or 0)
            left = math.max(0, tonumber(l) or 0)
            bottom = math.max(0, tonumber(b) or 0)
            right = math.max(0, tonumber(r) or 0)
        end
    end
    local sx, sy = tonumber(display and display.safeScreenOriginX), tonumber(display and display.safeScreenOriginY)
    local sw, sh = tonumber(display and display.safeActualContentWidth), tonumber(display and display.safeActualContentHeight)
    if sx and sy and sw and sh and sw > 0 and sh > 0 then
        local ox = tonumber(display.screenOriginX) or 0
        local oy = tonumber(display.screenOriginY) or 0
        left = math.max(0, sx - ox)
        top = math.max(0, sy - oy)
        right = math.max(0, ox + viewW - (sx + sw))
        bottom = math.max(0, oy + viewH - (sy + sh))
    end
    return left, top, right, bottom
end

local function mobileScale(w, h)
    if type(system) ~= "table" or type(system.getInfo) ~= "function" then return false, 1 end
    local ok, platform = pcall(system.getInfo, "platform")
    if not ok or lower(platform) ~= "android" then return false, 1 end
    local got, dpi = pcall(system.getInfo, "androidDisplayApproximateDpi")
    local px = min(tonumber(display.pixelWidth) or 0, tonumber(display.pixelHeight) or 0)
    dpi = tonumber(dpi)
    if got and dpi and dpi > 0 and px > 0 then return true, (dpi / 160) * min(w, h) / px end
    return true, min(w, h) / 400
end

local function getViewportMetrics()
    local viewW = max(1, tonumber(display and display.actualContentWidth) or tonumber(_G.SW) or tonumber(display and display.contentWidth) or 1280)
    local viewH = max(1, tonumber(display and display.actualContentHeight) or tonumber(_G.SH) or tonumber(display and display.contentHeight) or 720)
    local originX = tonumber(display and display.screenOriginX) or 0
    local originY = tonumber(display and display.screenOriginY) or 0
    local left, top, right, bottom = readSafeInsets(viewW, viewH)
    local safeW = max(1, viewW - left - right)
    local safeH = max(1, viewH - top - bottom)
    local mobile, dp = mobileScale(viewW, viewH)
    local pxScaleX = tonumber(display and display.contentScaleX)
    local pxScaleY = tonumber(display and display.contentScaleY)
    local pixelX = (pxScaleX and pxScaleX > 0) and (1 / pxScaleX) or 1
    local pixelY = (pxScaleY and pxScaleY > 0) and (1 / pxScaleY) or 1
    local texture = 2048
    if type(system) == "table" and type(system.getInfo) == "function" then
        local ok, limit = pcall(system.getInfo, "maxTextureSize")
        limit = tonumber(limit)
        if ok and limit and limit > 0 and limit < math.huge then texture = limit end
    end
    local uiOversample = 1.25
    if mobile then
        uiOversample = max(min(dp, 3.5), clamp(dp * 1.25, 1.25, 2.75))
    end
    local u = clamp(min(safeW, safeH) / 1080, 0.48, 1.25)
    return {
        viewW = viewW, viewH = viewH, viewLeft = originX, viewTop = originY,
        originX = originX, originY = originY,
        centerX = originX + viewW * 0.5, centerY = originY + viewH * 0.5,
        safeLeft = originX + left, safeRight = originX + viewW - right,
        safeTop = originY + top, safeBottom = originY + viewH - bottom,
        safeW = safeW, safeH = safeH,
        safeCx = originX + left + safeW * 0.5, safeCy = originY + top + safeH * 0.5,
        insetLeft = left, insetTop = top, insetRight = right, insetBottom = bottom,
        U = u, aspect = safeW / safeH,
        isShort = safeH < 460, isCompact = safeW < 1040 * u or safeW / safeH < 1.38 or safeH < 460,
        pixelX = pixelX, pixelY = pixelY, maxTextureSize = texture,
        uiOversample = uiOversample,
        textLimit = max(1, min(1536, floor(texture / max(1, pixelX, pixelY)))),
        mobile = mobile, dp = max(0.01, dp),
    }
end

local function getCellWidth(campObj)
    if type(campObj) == "table" and type(campObj.getCellWidth) == "function" then
        local ok, cw = pcall(campObj.getCellWidth, campObj)
        if ok and isFiniteNumber(cw) and cw > 0 then return cw end
    end
    if type(campObj) == "table" and isFiniteNumber(campObj.cellWidth) and campObj.cellWidth > 0 then
        return campObj.cellWidth
    end
    local shk = tonumber(_G.SHK) or 720
    return shk * 0.1
end

local function getWorldUnits()
    if state.vanillaMode then return CF.WORLD_VANILLA_W, CF.WORLD_VANILLA_H end
    return CF.WORLD_FULL_W, CF.WORLD_FULL_H
end

function CF.computeZoomBounds(viewW, viewH, cellW, worldW, worldH)
    local vw = max(1, tonumber(viewW) or 1280)
    local vh = max(1, tonumber(viewH) or 720)
    local cw = max(1, tonumber(cellW) or 72)
    local wu = max(1, tonumber(worldW) or CF.WORLD_FULL_W)
    local hu = max(1, tonumber(worldH) or CF.WORLD_FULL_H)
    local fullW = cw * wu
    local fullH = cw * hu
    local minZoom = max(vw / fullW, vh / fullH)
    local maxZoom = clamp(max(1.35, minZoom * 1.5), 1.35, 1.5)
    if maxZoom < minZoom then maxZoom = minZoom end
    return minZoom, maxZoom
end

function CF.getZoomBounds(campObj)
    local m = getViewportMetrics()
    local cw = getCellWidth(campObj or liveCampGraphic)
    local wu, hu = getWorldUnits()
    local minZ, maxZ = CF.computeZoomBounds(m.viewW, m.viewH, cw, wu, hu)
    return minZ, maxZ, cw, wu, hu
end

-- Pure focal zoom helper: focalDx/focalDy are content coords relative to viewport centre.
function CF.computeFocalZoomOffset(campX, campY, focalDx, focalDy, oldZoom, newZoom)
    local z0 = max(0.0001, tonumber(oldZoom) or 1)
    local z1 = max(0.0001, tonumber(newZoom) or 1)
    local wx = ((tonumber(focalDx) or 0) - (tonumber(campX) or 0)) / z0
    local wy = ((tonumber(focalDy) or 0) - (tonumber(campY) or 0)) / z0
    local nx = (tonumber(focalDx) or 0) - wx * z1
    local ny = (tonumber(focalDy) or 0) - wy * z1
    return nx, ny
end

-- Pure clamp for camp origin offsets relative to the viewport centre.
-- slack is the full-viewport coverage allowance (worldPx - viewPx)/2; the horizontal safe inset
-- and the opaque bottom bar only consume that allowance, so the world can never expose a gap.
function CF.clampCampXY(x, y, viewW, viewH, cellW, zoom, tier, insetX, bottomBarH, opts)
    opts = opts or {}
    local cw = max(1, tonumber(cellW) or 72)
    local z = max(0.0001, tonumber(zoom) or 1)
    local wu = tonumber(opts.worldW)
    local hu = tonumber(opts.worldH)
    if not wu or not hu then
        wu, hu = getWorldUnits()
    end
    local worldPxW = cw * wu * z
    local worldPxH = cw * hu * z
    local vw = max(1, tonumber(viewW) or tonumber(_G.SW) or 1280)
    local vh = max(1, tonumber(viewH) or tonumber(_G.SH) or 720)
    local inset = max(0, tonumber(insetX) or 0)
    local bottomBar = max(0, tonumber(bottomBarH) or 0)
    local slackX = max(0, (worldPxW - vw) * 0.5)
    local slackY = max(0, (worldPxH - vh) * 0.5)
    local limX = max(0, slackX - inset)
    local limY = max(0, slackY - bottomBar * 0.5)
    local nx = clamp(tonumber(x) or 0, -limX, limX)
    local ny = clamp(tonumber(y) or 0, -limY, limY)
    return nx, ny
end

-- Convert a content-space point to camp-local pixels at the current zoom.
function CF.contentToCampLocal(contentX, contentY, campX, campY, zoom, m)
    local mm = m or getViewportMetrics()
    local z = max(0.0001, tonumber(zoom) or 1)
    local lx = ((tonumber(contentX) or 0) - mm.centerX - (tonumber(campX) or 0)) / z
    local ly = ((tonumber(contentY) or 0) - mm.centerY - (tonumber(campY) or 0)) / z
    return lx, ly
end

-- ---- Save state, auto-tier and ground backdrop ----

local installBenchTapGuards
local syncCampZoom

local function saveState()
    local data = {
        tier = state.manualTier,
        manualTier = state.manualTier,
        benchPlots = state.benchPlots,
        manualPlots = state.manualPlots,
    }
    if ModAPI and type(ModAPI.getSaveData) == "function" then
        local okG, sd = pcall(ModAPI.getSaveData, "geiger_camp_expansion")
        if okG and type(sd) == "table" then
            sd.tier = state.manualTier
            sd.benchPlots = state.benchPlots
            sd.manualPlots = state.manualPlots
        end
    end
    if ModAPI and type(ModAPI.saveData) == "function" then
        pcall(ModAPI.saveData, "geiger_camp_expansion", data)
    end
end

local function tierForModdedCount(count)
    if count <= 0 then return 0 end
    if count <= 4 then return 0 end
    if count <= 16 then return 1 end
    return 2
end

local function recomputeEffectiveTier()
    state.autoTier = tierForModdedCount(state.moddedCount or 0)
    state.expandedMode = ((state.moddedCount or 0) > 0) or (state.manualTier > 0)
    state.vanillaMode = not state.expandedMode
    local eff = max(state.manualTier, state.autoTier)
    if not state.expandedMode then eff = 0 end
    state.tier = normalizeTier(eff)
    local wu, hu = getWorldUnits()
    state.worldW, state.worldH = wu, hu
    if state.zoom and state.expandedMode then
        local m = getViewportMetrics()
        local cw = getCellWidth(liveCampGraphic)
        local minZ, maxZ = CF.computeZoomBounds(m.viewW, m.viewH, cw, wu, hu)
        state.zoom = clamp(state.zoom, minZ, maxZ)
    end
end

local function extractSkinBaseTiles(skin)
    if type(skin) ~= "table" or type(skin.obj) ~= "table" then return nil end
    local res = {}
    for _, item in ipairs(skin.obj) do
        if type(item) == "table" and item.layerId == "ground" and type(item.image) == "string" then
            local ix, iy = tonumber(item.x) or 0, tonumber(item.y) or 0
            if ix < 0 and iy < 0 then res.tl = item.image
            else
                if ix > 0 and iy < 0 then res.tr = item.image
                else
                    if ix < 0 and iy > 0 then res.bl = item.image
                    else
                        if ix > 0 and iy > 0 then res.br = item.image end
                    end
                end
            end
        end
    end
    if res.tl and res.tr and res.bl and res.br then return res end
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

local function readObjectPath(o)
    if type(o) ~= "table" and type(o) ~= "userdata" then return "" end
    local keys = { "path", "filename", "imageFile", "image", "name", "id" }
    for _, k in ipairs(keys) do
        local ok, v = pcall(function() return o[k] end)
        if ok and type(v) == "string" and v ~= "" then return v end
    end
    return ""
end

local function looksLikeGroundAsset(path)
    local p = lower(path)
    if p == "" then return false end
    return p:find("camp_land", 1, true) ~= nil
        or p:find("prem_camp", 1, true) ~= nil
        or p:find("hw_camp_land", 1, true) ~= nil
        or p:find("camp_bg/", 1, true) ~= nil
        or p:find("/camp_", 1, true) ~= nil
end

local function looksLikeBorderProp(path)
    local p = lower(path)
    return p:find("border", 1, true) ~= nil
        or p:find("vignette", 1, true) ~= nil
        or p:find("frame", 1, true) ~= nil
end

local function withChildren(o, fn, depth)
    if depth > 5 then return end
    local ok, n = pcall(function() return o.numChildren end)
    if ok and type(n) == "number" and n > 0 then
        for i = 1, n do
            local okc, c = pcall(function() return o[i] end)
            if okc and c ~= nil then
                fn(c)
                withChildren(c, fn, depth + 1)
            end
        end
    end
    local okg, grp = pcall(function() return o.group end)
    if okg and grp ~= nil and grp ~= o then
        fn(grp)
        withChildren(grp, fn, depth + 1)
    end
end

local function hideTracked(campObj, o)
    if o == nil then return end
    local map = campObj.__geigerHiddenMap
    if type(map) ~= "table" then
        map = {}
        campObj.__geigerHiddenMap = map
    end
    if map[o] then return end
    local vis, alpha = true, 1
    pcall(function() vis = o.isVisible end)
    pcall(function() alpha = o.alpha end)
    if vis == nil then vis = true end
    if alpha == nil then alpha = 1 end
    map[o] = { visible = vis, alpha = alpha }
    pcall(function() o.isVisible = false end)
    pcall(function() o.alpha = 0 end)
end

local function restoreHiddenGround(campObj)
    local map = campObj and campObj.__geigerHiddenMap
    if type(map) ~= "table" then return end
    for o, rec in pairs(map) do
        pcall(function() o.isVisible = rec.visible ~= false end)
        pcall(function() o.alpha = rec.alpha or 1 end)
        map[o] = nil
    end
    campObj.__geigerHiddenMap = nil
end

local function hasGroundChild(o, depth)
    if depth > 4 then return false end
    if looksLikeGroundAsset(readObjectPath(o)) then return true end
    local found = false
    local ok, n = pcall(function() return o.numChildren end)
    if ok and type(n) == "number" then
        for i = 1, n do
            local okc, c = pcall(function() return o[i] end)
            if okc and c ~= nil and hasGroundChild(c, depth + 1) then found = true; break end
        end
    end
    return found
end

local function suppressOriginalGround(campObj, groundGrp, holder, cellW)
    local list = campObj.skinObjList
    if type(list) == "table" then
        for _, wrap in ipairs(list) do
            if type(wrap) == "table" or type(wrap) == "userdata" then
                local path = readObjectPath(wrap)
                local isGround = (wrap.layerId == groundGrp) or hasGroundChild(wrap, 0)
                if isGround then
                    hideTracked(campObj, wrap)
                else
                    if looksLikeBorderProp(path) then
                        hideTracked(campObj, wrap)
                    else
                        local nearEdge = false
                        local ox, oy = tonumber(wrap.x), tonumber(wrap.y)
                        if ox and oy then
                            if abs(ox) >= 12 * cellW and abs(oy) >= 5.5 * cellW and (abs(ox) <= 15 * cellW or abs(oy) <= 8 * cellW) then nearEdge = true end
                        end
                        if nearEdge then hideTracked(campObj, wrap) end
                    end
                end
            end
        end
    end
    local okN, n = pcall(function() return groundGrp.numChildren end)
    if okN and type(n) == "number" then
        for i = n, 1, -1 do
            local okc, child = pcall(function() return groundGrp[i] end)
            if okc and child ~= nil and child ~= holder and not child.__geigerGround then
                if child.__geigerGround ~= true then hideTracked(campObj, child) end
            end
        end
    end
end

local function findGroundAsset(modRel)
    local candidates = { modRel }
    if type(system) == "table" and type(system.pathForFile) == "function" then
        for _, rel in ipairs(candidates) do
            if system.DocumentsDirectory ~= nil then
                local okP, p1 = pcall(system.pathForFile, rel, system.DocumentsDirectory)
                if okP and type(p1) == "string" and p1 ~= "" then
                    local f = io.open(p1, "rb")
                    if f then f:close(); return rel, system.DocumentsDirectory end
                end
            end
            if system.ResourceDirectory ~= nil then
                local okP2, p2 = pcall(system.pathForFile, rel, system.ResourceDirectory)
                if okP2 and type(p2) == "string" and p2 ~= "" then
                    local f = io.open(p2, "rb")
                    if f then f:close(); return rel, system.ResourceDirectory end
                end
            end
        end
    end
    return nil, nil
end

local function newImageSafe(parent, path, dir, w, h)
    if type(display) ~= "table" or type(display.newImageRect) ~= "function" then return nil end
    if dir ~= nil then
        local ok1, o1 = pcall(display.newImageRect, parent, path, dir, w, h)
        if ok1 and o1 then return o1 end
    end
    local ok2, o2 = pcall(display.newImageRect, parent, path, w, h)
    if ok2 and o2 then return o2 end
    return nil
end

local function loadCustomGroundImage(holder, asset, w, h)
    local dir = system and system.ResourceDirectory or nil
    local img = newImageSafe(holder, asset, dir, w, h)
    if not img and system and system.DocumentsDirectory then
        img = newImageSafe(holder, asset, system.DocumentsDirectory, w, h)
    end
    if not img then
        local rel, fdir = findGroundAsset(CF.CAMP_GROUND_ASSETS[asset])
        if rel then img = newImageSafe(holder, rel, fdir, w, h) end
    end
    return img
end

-- One painting split in four keeps vanilla texel density with no mirrored or repeated art.
-- Each tile is 1px oversize about its own centre, so neighbours overlap 1px and no hairline shows.
local function createCustomGroundBg(holder, fullPxW, fullPxH)
    local tileW, tileH = fullPxW * 0.5, fullPxH * 0.5
    local placed = {}
    for _, tile in ipairs(CF.CAMP_GROUND_TILES) do
        local img = loadCustomGroundImage(holder, tile.asset, tileW + 1, tileH + 1)
        if not img then
            for _, o in ipairs(placed) do pcall(o.removeSelf, o) end
            return false
        end
        img.x, img.y = tile.sx * tileW * 0.5, tile.sy * tileH * 0.5
        img.__geigerGround = true
        placed[#placed + 1] = img
    end
    return true
end

local function createTileExtension(holder, skinId, cellW, fullPxW, fullPxH)
    local base = skinBaseTiles[skinId] or skinBaseTiles.camp_skin1
    if not base then return false end
    local rdir = system and system.ResourceDirectory or nil
    local placed = 0
    for row = 1, 4 do
        for col = 1, 4 do
            local leftSide = col <= 2
            local topSide = row <= 2
            local src
            if topSide then
                if leftSide then src = base.tl else src = base.tr end
            else
                if leftSide then src = base.bl else src = base.br end
            end
            local img = newImageSafe(holder, src, rdir, 14 * cellW, 7 * cellW)
            if img then
                img.x = col * 14 * cellW - 35 * cellW
                img.y = row * 7 * cellW - 17.5 * cellW
                local xs, ys = 1, 1
                if col == 2 or col == 3 then xs = -1 end
                if row == 2 or row == 3 then ys = -1 end
                img.xScale, img.yScale = xs, ys
                img.__geigerGround = true
                placed = placed + 1
            end
        end
    end
    if placed > 0 then
        -- Soften the single central mirrored seam with a warm dirt veil (earthy, never black).
        local seamV = display.newRect(holder, 0, 0, 2.2 * cellW, fullPxH)
        if seamV then
            seamV:setFillColor(0.48, 0.37, 0.25, 0.62)
            seamV.__geigerGround = true
        end
        local seamH = display.newRect(holder, 0, 0, fullPxW, 2.2 * cellW)
        if seamH then
            seamH:setFillColor(0.48, 0.37, 0.25, 0.62)
            seamH.__geigerGround = true
        end
    end
    return placed > 0
end

local function removeGroundHolder(campObj)
    local prev = campObj.__geigerExpandGrp or campObj.__geigerGroundHolder
    if prev and type(prev.removeSelf) == "function" then
        pcall(prev.removeSelf, prev)
    end
    campObj.__geigerExpandGrp = nil
    campObj.__geigerGroundHolder = nil
end

local function refreshExpandedGround(campObj)
    if type(campObj) ~= "table" then return end
    liveCampGraphic = campObj
    installBenchTapGuards(campObj)
    removeGroundHolder(campObj)

    if state.vanillaMode then
        restoreHiddenGround(campObj)
        syncCampZoom(campObj, false)
        return
    end
    if type(display) ~= "table" or type(display.newGroup) ~= "function" then return end
    local groundGrp = resolveGroundGroup(campObj)
    if type(groundGrp) ~= "table" or type(groundGrp.insert) ~= "function" then return end

    local cellW = getCellWidth(campObj)
    local fullPxW, fullPxH = CF.WORLD_FULL_W * cellW, CF.WORLD_FULL_H * cellW
    local holder = display.newGroup()
    holder.__geigerGround = true
    groundGrp:insert(holder)
    if type(holder.toBack) == "function" then holder:toBack() end

    local base = display.newRect(holder, 0, 0, fullPxW, fullPxH)
    if base then
        base:setFillColor(0.43, 0.34, 0.23, 1)
        base.isHitTestable = true
        base.__geigerGround = true
    end

    suppressOriginalGround(campObj, groundGrp, holder, cellW)

    local skinId = campObj.skinId or "camp_skin1"
    local customPlaced = false
    if skinId == "camp_skin1" then
        customPlaced = createCustomGroundBg(holder, fullPxW, fullPxH)
    end
    if not customPlaced then
        createTileExtension(holder, skinId, cellW, fullPxW, fullPxH)
    end

    campObj.__geigerExpandGrp = holder
    campObj.__geigerGroundHolder = holder
    syncCampZoom(campObj, false)
end

-- ---- Dynamic zoom, camera clamp, wheel and pinch gestures ----

local function bottomBarHeight()
    return (tonumber(_G.SHK) or tonumber(_G.SH) or 720) * 0.12
end

local function maxSideInset(m)
    return max(tonumber(m.insetLeft) or 0, tonumber(m.insetRight) or 0)
end

local function applyCampTransform(campObj, x, y, z)
    if type(campObj) ~= "table" then return end
    pcall(function() campObj.xScale = z; campObj.yScale = z end)
    if type(campObj.setPosition) == "function" then
        pcall(campObj.setPosition, campObj, { x = x, y = y })
    else
        pcall(function() campObj.x = x; campObj.y = y end)
    end
end

syncCampZoom = function(campObj, reset)
    if type(campObj) ~= "table" then return end
    local m = getViewportMetrics()
    local cw = getCellWidth(campObj)
    if state.vanillaMode then
        state.zoom = 1
        local cx, cy = CF.clampCampXY(tonumber(campObj.x) or 0, tonumber(campObj.y) or 0,
            m.viewW, m.viewH, cw, 1, 0, maxSideInset(m), bottomBarHeight(),
            { worldW = CF.WORLD_VANILLA_W, worldH = CF.WORLD_VANILLA_H })
        applyCampTransform(campObj, cx, cy, 1)
        return
    end
    local wu, hu = getWorldUnits()
    local minZ, maxZ = CF.computeZoomBounds(m.viewW, m.viewH, cw, wu, hu)
    local px, py = tonumber(campObj.x) or 0, tonumber(campObj.y) or 0
    if reset or campObj.__geigerZoomInit ~= true or not isFiniteNumber(state.zoom) then
        -- Open at vanilla bench size on the camp core; minZ/maxZ still win on extreme screens.
        state.zoom = clamp(1.0, minZ, maxZ)
        px, py = 0, 0
        campObj.__geigerZoomInit = true
    end
    state.zoom = clamp(state.zoom, minZ, maxZ)
    local cx, cy = CF.clampCampXY(px, py,
        m.viewW, m.viewH, cw, state.zoom, state.tier, maxSideInset(m), bottomBarHeight(),
        { worldW = wu, worldH = hu })
    applyCampTransform(campObj, cx, cy, state.zoom)
end

local function getZoomStops(campObj)
    local minZ, maxZ = CF.getZoomBounds(campObj or liveCampGraphic)
    local stops = { minZ }
    local mid = clamp(1.0, minZ, maxZ)
    if mid > minZ + 0.01 then stops[#stops + 1] = mid end
    if maxZ > stops[#stops] + 0.01 then stops[#stops + 1] = maxZ end
    if #stops == 1 then stops[2] = minZ end
    return stops
end

function CF.getActiveZoom()
    if state.vanillaMode then return 1.0 end
    if isFiniteNumber(state.zoom) then return state.zoom end
    local minZ = CF.getZoomBounds()
    return minZ
end

local function setZoomAround(campObj, newZoom, focalRelX, focalRelY, clampNow)
    if type(campObj) ~= "table" then return CF.getActiveZoom() end
    local m = getViewportMetrics()
    local cw = getCellWidth(campObj)
    local wu, hu = getWorldUnits()
    local minZ, maxZ = CF.computeZoomBounds(m.viewW, m.viewH, cw, wu, hu)
    local oldZ = tonumber(state.zoom) or minZ
    local z = clamp(tonumber(newZoom) or oldZ, minZ, maxZ)
    local nx, ny = CF.computeFocalZoomOffset(tonumber(campObj.x) or 0, tonumber(campObj.y) or 0,
        focalRelX or 0, focalRelY or 0, oldZ, z)
    if clampNow then
        nx, ny = CF.clampCampXY(nx, ny, m.viewW, m.viewH, cw, z, state.tier,
            maxSideInset(m), bottomBarHeight(), { worldW = wu, worldH = hu })
    end
    state.zoom = z
    campObj.__geigerZoomInit = true
    applyCampTransform(campObj, nx, ny, z)
    return z
end

function CF.cycleZoom()
    if state.vanillaMode then return 1.0 end
    if not isFiniteNumber(state.zoom) then syncCampZoom(liveCampGraphic, true) end
    local stops = getZoomStops(liveCampGraphic)
    local cur = tonumber(state.zoom) or stops[1]
    local best, bestDist = 1, math.huge
    for i, s in ipairs(stops) do
        local d = abs(s - cur)
        if d < bestDist then best, bestDist = i, d end
    end
    local nxt = stops[(best % #stops) + 1]
    if abs(nxt - cur) < 0.002 then
        nxt = stops[(best % #stops) + 1]
        if abs(nxt - cur) < 0.002 then nxt = stops[#stops] end
    end
    return setZoomAround(liveCampGraphic, nxt, 0, 0, true)
end

function CF.focusBench(benchId)
    if state.vanillaMode or not liveCampGraphic then return false end
    local tx, ty = nil, nil
    for _, b in ipairs(CF.listModdedBenches()) do
        if b.id == benchId then tx, ty = b.x, b.y; break end
    end
    if not tx or not ty then return false end
    local m = getViewportMetrics()
    local cw = getCellWidth(liveCampGraphic)
    local wu, hu = getWorldUnits()
    local minZ, maxZ = CF.computeZoomBounds(m.viewW, m.viewH, cw, wu, hu)
    local z = clamp(max((tonumber(state.zoom) or minZ), min(maxZ, max(minZ * 1.45, 0.85))), minZ, maxZ)
    local nx, ny = -tx * cw * z, -ty * cw * z
    nx, ny = CF.clampCampXY(nx, ny, m.viewW, m.viewH, cw, z, state.tier,
        maxSideInset(m), bottomBarHeight(), { worldW = wu, worldH = hu })
    state.zoom = z
    liveCampGraphic.__geigerZoomInit = true
    applyCampTransform(liveCampGraphic, nx, ny, z)
    return true
end

function FW._campWheelAccept(event)
    if type(event) ~= "table" or event.type ~= "scroll" then return false end
    if type(event.scrollY) ~= "number" or event.scrollY == 0 then return false end
    if not campScreenActive or campModalCount > 0 or mgrOverlay ~= nil then return false end
    if type(liveCampGraphic) ~= "table" or state.vanillaMode then return false end
    local m = getViewportMetrics()
    local ex, ey = tonumber(event.x), tonumber(event.y)
    if not ex or not ey then return false end
    if ex < m.viewLeft or ex > m.viewLeft + m.viewW then return false end
    if ey < m.viewTop or ey > m.viewTop + m.viewH then return false end
    return true
end

function FW._campWheelHandler(event)
    if type(FW._campWheelAccept) == "function" and not FW._campWheelAccept(event) then return false end
    if type(event) ~= "table" or not liveCampGraphic then return false end
    local m = getViewportMetrics()
    local cur = CF.getActiveZoom()
    local factor = event.scrollY > 0 and 1.14 or (1 / 1.14)
    local fx = (tonumber(event.x) or m.centerX) - m.centerX
    local fy = (tonumber(event.y) or m.centerY) - m.centerY
    setZoomAround(liveCampGraphic, cur * factor, fx, fy, true)
    return true
end

-- ---- Touch controller: one owner for 1-finger pan and 2-finger pinch ----
-- Vanilla graphic_camp_touch.campMove never takes focus, so a finger lifted over the HUD never reports
-- "ended" to the camp. Each contact here gets an off-screen proxy holding that touch id's focus.

local pinchActiveCount = 0

local function currentStage()
    if type(display) ~= "table" or type(display.getCurrentStage) ~= "function" then return nil end
    local ok, st = pcall(display.getCurrentStage)
    if ok then return st end
    return nil
end

local function touchStateFor(campObj)
    local ts = touchStates[campObj]
    if not ts then
        ts = { contacts = {}, order = {}, pruned = {}, pinch = nil }
        touchStates[campObj] = ts
    end
    return ts
end

local function releaseProxy(c)
    local proxy = c.proxy
    if not proxy then return end
    c.proxy = nil
    local st = currentStage()
    if st and type(st.setFocus) == "function" then pcall(st.setFocus, st, proxy, nil) end
    if type(proxy.removeSelf) == "function" then pcall(proxy.removeSelf, proxy) end
end

local function attachProxy(campObj, c)
    if c.id == nil then return end
    local st = currentStage()
    if not st or type(st.setFocus) ~= "function" or type(display.newRect) ~= "function" then return end
    local ok, proxy = pcall(display.newRect, -20000, -20000, 2, 2)
    if not ok or not proxy or type(proxy.addEventListener) ~= "function" then return end
    pcall(function()
        proxy.alpha = 0
        proxy.isHitTestable = true
    end)
    proxy:addEventListener("touch", function(ev)
        if c.proxy ~= proxy then return false end
        return CF.handleCampTouch(campObj, ev)
    end)
    c.proxy = proxy
    if not pcall(st.setFocus, st, proxy, c.id) then releaseProxy(c) end
end

local function isPinchMember(ts, key)
    return ts.pinch ~= nil and (ts.pinch.a == key or ts.pinch.b == key)
end

local function endPinch(ts, markGuard)
    if not ts.pinch then return end
    ts.pinch = nil
    pinchActiveCount = max(0, pinchActiveCount - 1)
    if markGuard then pinchGuardUntil = max(pinchGuardUntil, nowMs() + 360) end
end

local function dropContact(ts, key)
    if isPinchMember(ts, key) then endPinch(ts, true) end
    local c = ts.contacts[key]
    if not c then return end
    ts.contacts[key] = nil
    for i = #ts.order, 1, -1 do
        if ts.order[i] == key then table.remove(ts.order, i) end
    end
    releaseProxy(c)
end

local function addContact(campObj, ts, key, id, x, y, now)
    local c = { id = id, x = x, y = y, lastEventMs = now }
    ts.contacts[key] = c
    ts.order[#ts.order + 1] = key
    attachProxy(campObj, c)
end

-- Pinch members are exempt on "moved": a finger held still as the anchor sends no events.
-- A new "began" prunes them too, so a lost "ended" cannot outlive the next touch.
local function pruneStale(ts, now, keepKey, onBegan)
    local stale = {}
    for key, c in pairs(ts.contacts) do
        if key ~= keepKey and now - c.lastEventMs > CF.TOUCH_STALE_MS and (onBegan or not isPinchMember(ts, key)) then
            stale[#stale + 1] = key
        end
    end
    for _, key in ipairs(stale) do
        dropContact(ts, key)
        ts.pruned[key] = true
    end
end

local function cameraMetrics(campObj)
    local m = getViewportMetrics()
    local cw = getCellWidth(campObj)
    local wu, hu = getWorldUnits()
    local minZ, maxZ = CF.computeZoomBounds(m.viewW, m.viewH, cw, wu, hu)
    return m, cw, wu, hu, minZ, maxZ
end

-- One finger moves the camera and nothing else: zoom is read, never written.
local function panBy(campObj, dx, dy)
    if dx == 0 and dy == 0 then return end
    local m, cw, wu, hu = cameraMetrics(campObj)
    local z = tonumber(campObj.xScale) or CF.getActiveZoom()
    local nx, ny = CF.clampCampXY((tonumber(campObj.x) or 0) + dx, (tonumber(campObj.y) or 0) + dy,
        m.viewW, m.viewH, cw, z, state.tier, maxSideInset(m), bottomBarHeight(), { worldW = wu, worldH = hu })
    pcall(function()
        campObj.x = nx
        campObj.y = ny
    end)
end

local function startPinch(campObj, ts)
    if ts.pinch then return true end
    local a, b = ts.order[1], ts.order[2]
    if a == nil or b == nil then return false end
    local c1, c2 = ts.contacts[a], ts.contacts[b]
    if not c1 or not c2 then return false end
    local m, _, _, _, minZ, maxZ = cameraMetrics(campObj)
    local dx, dy = c2.x - c1.x, c2.y - c1.y
    local z = clamp(tonumber(state.zoom) or tonumber(campObj.xScale) or 1, minZ, maxZ)
    ts.pinch = {
        a = a,
        b = b,
        startDist = max(1, sqrt(dx * dx + dy * dy)),
        startZoom = z,
        startCampX = tonumber(campObj.x) or 0,
        startCampY = tonumber(campObj.y) or 0,
        startMidRelX = (c1.x + c2.x) * 0.5 - m.centerX,
        startMidRelY = (c1.y + c2.y) * 0.5 - m.centerY,
    }
    state.zoom = z
    pinchActiveCount = pinchActiveCount + 1
    return true
end

local function applyPinch(campObj, ts)
    local p = ts.pinch
    local c1, c2 = ts.contacts[p.a], ts.contacts[p.b]
    if not c1 or not c2 then return end
    local m, cw, wu, hu, minZ, maxZ = cameraMetrics(campObj)
    local dx, dy = c2.x - c1.x, c2.y - c1.y
    local z = clamp(p.startZoom * (max(1, sqrt(dx * dx + dy * dy)) / p.startDist), minZ, maxZ)
    local worldX = (p.startMidRelX - p.startCampX) / p.startZoom
    local worldY = (p.startMidRelY - p.startCampY) / p.startZoom
    local nx = (c1.x + c2.x) * 0.5 - m.centerX - worldX * z
    local ny = (c1.y + c2.y) * 0.5 - m.centerY - worldY * z
    nx, ny = CF.clampCampXY(nx, ny, m.viewW, m.viewH, cw, z, state.tier,
        maxSideInset(m), bottomBarHeight(), { worldW = wu, worldH = hu })
    state.zoom = z
    campObj.__geigerZoomInit = true
    applyCampTransform(campObj, nx, ny, z)
end

function CF.handleCampTouch(campObj, ev)
    if type(campObj) ~= "table" or type(ev) ~= "table" then return false end
    local phase = ev.phase
    local key = ev.id
    if key == nil then key = "single" end
    local ts = touchStateFor(campObj)

    if phase == "ended" or phase == "cancelled" then
        ts.pruned[key] = nil
        local wasMember = isPinchMember(ts, key)
        dropContact(ts, key)
        if wasMember then startPinch(campObj, ts) end
        return wasMember
    end

    local x, y = tonumber(ev.x), tonumber(ev.y)
    if not x or not y then return false end
    local now = nowMs()

    if phase == "began" then
        liveCampGraphic = campObj
        dropContact(ts, key)
        ts.pruned[key] = nil
        if key ~= "single" then dropContact(ts, "single") end
        pruneStale(ts, now, key, true)
        addContact(campObj, ts, key, ev.id, x, y, now)
        return startPinch(campObj, ts)
    end

    if phase ~= "moved" then return false end
    pruneStale(ts, now, key, false)
    local c = ts.contacts[key]
    if not c then
        -- Only a finger we pruned for idling comes back; unknown moves are ignored.
        if not ts.pruned[key] then return false end
        ts.pruned[key] = nil
        addContact(campObj, ts, key, ev.id, x, y, now)
        return startPinch(campObj, ts)
    end
    local dx, dy = x - c.x, y - c.y
    c.x, c.y, c.lastEventMs = x, y, now
    if ts.pinch then
        if isPinchMember(ts, key) then applyPinch(campObj, ts) end
        return true
    end
    if startPinch(campObj, ts) then return true end
    panBy(campObj, dx, dy)
    return false
end

function CF.releaseTouches()
    for _, ts in pairs(touchStates) do
        endPinch(ts, false)
        local keys = {}
        for key in pairs(ts.contacts) do keys[#keys + 1] = key end
        for _, key in ipairs(keys) do dropContact(ts, key) end
        ts.pruned = {}
    end
end

function CF.getTouchState(campObj)
    local ts = touchStates[campObj or liveCampGraphic or false]
    if not ts then return { contacts = 0, active = false } end
    local n = 0
    for _ in pairs(ts.contacts) do n = n + 1 end
    return { contacts = n, active = ts.pinch ~= nil }
end

-- Bench taps are Solar2D "tap" events bound to each bench display object's actionTap.
local function isBenchTapBlocked(campObj)
    if pinchActiveCount > 0 then return true end
    if nowMs() < pinchGuardUntil or nowMs() < tapGuardUntil then return true end
    if campModalCount > 0 or mgrOverlay ~= nil then return true end
    local ts = campObj and touchStates[campObj]
    if ts and ts.pinch then return true end
    return false
end

installBenchTapGuards = function(campObj)
    if type(campObj) ~= "table" then return end
    if type(campObj.benchTable) ~= "table" then return end
    for _, obj in pairs(campObj.benchTable) do
        if (type(obj) == "table" or type(obj) == "userdata") and not obj.__geigerTapGuarded then
            local ok, action = pcall(function() return obj.actionTap end)
            if ok and type(action) == "function" then
                obj.__geigerTapGuarded = true
                local orig = action
                pcall(function()
                    obj.actionTap = function(ev, ...)
                        if isBenchTapBlocked(campObj) then return true end
                        return orig(ev, ...)
                    end
                end)
            end
        end
    end
end

-- ---- Bench auto-tier, collision-safe plot layout and modded bench bookkeeping ----

function CF.computeMirroredTiles(baseTiles, tier)
    tier = normalizeTier(tier)
    if tier <= 0 or type(baseTiles) ~= "table" then return {} end
    local tl, tr, bl, br = baseTiles.tl, baseTiles.tr, baseTiles.bl, baseTiles.br
    if not (tl and tr and bl and br) then return {} end
    local slots = {
        { gx = -21, gy = -3.5, img = tl, xs = -1, ys = 1, minTier = 1 },
        { gx = -21, gy = 3.5, img = bl, xs = -1, ys = 1, minTier = 1 },
        { gx = 21, gy = -3.5, img = tr, xs = -1, ys = 1, minTier = 1 },
        { gx = 21, gy = 3.5, img = br, xs = -1, ys = 1, minTier = 1 },
        { gx = -7, gy = -10.5, img = tl, xs = 1, ys = -1, minTier = 1 },
        { gx = 7, gy = -10.5, img = tr, xs = 1, ys = -1, minTier = 1 },
        { gx = -7, gy = 10.5, img = bl, xs = 1, ys = -1, minTier = 1 },
        { gx = 7, gy = 10.5, img = br, xs = 1, ys = -1, minTier = 1 },
        { gx = -21, gy = -10.5, img = tl, xs = -1, ys = -1, minTier = 2 },
        { gx = 21, gy = -10.5, img = tr, xs = -1, ys = -1, minTier = 2 },
        { gx = -21, gy = 10.5, img = bl, xs = -1, ys = -1, minTier = 2 },
        { gx = 21, gy = 10.5, img = br, xs = -1, ys = -1, minTier = 2 },
    }
    local out = {}
    for _, s in ipairs(slots) do
        if tier >= s.minTier then
            out[#out + 1] = { image = s.img, x = s.gx, y = s.gy, width = 14, height = 7, xScale = s.xs, yScale = s.ys }
        end
    end
    return out
end

local function buildableBounds()
    local t = CF.TIERS[state.tier] or CF.TIERS[0]
    return t.halfW - 3.5, t.halfH - 2.5
end

local function withinBuildable(x, y, maxX, maxY)
    if not isFiniteNumber(x) or not isFiniteNumber(y) then return false end
    return abs(x) <= maxX + 1e-6 and abs(y) <= maxY + 1e-6
end

local function clearOfPoints(x, y, fixed, placed, minSpacing)
    if type(fixed) == "table" then
        for _, f in ipairs(fixed) do
            local md = tonumber(f.minDist) or minSpacing
            if dist2d(x, y, f.x, f.y) < md - 1e-6 then return false end
        end
    end
    if type(placed) == "table" then
        for _, p in ipairs(placed) do
            if dist2d(x, y, p.x, p.y) < minSpacing - 1e-6 then return false end
        end
    end
    return true
end

local function benchCategory(spec)
    local raw = lower((spec.id or "") .. " " .. (spec.name or ""))
    local text = " " .. raw:gsub("[^%w]+", " ") .. " "
    local kws = { "firearm", "gunsmith", "ammo", "gun", "weapon", "rifle", "ballistic", "ordnance",
        "bullet", "armory", "armoury", "armament", "munitions" }
    for _, kw in ipairs(kws) do
        if text:find(kw, 1, true) then return "arms" end
    end
    if text:find(" arms ", 1, true) then return "arms" end
    return "craft"
end

local function zoneGroup(zone)
    local z = lower(zone or "")
    if z == "west" or z == "far_west" or z:find("west", 1, true) then return "west" end
    if z == "east" or z == "far_east" or z:find("east", 1, true) then return "east" end
    if z == "north" or z == "far_north" or z:find("north", 1, true) then return "north" end
    if z == "south" or z == "far_south" or z:find("south", 1, true) then return "south" end
    return "other"
end

local function bumpZoneLoad(zone, zoneLoad)
    local g = zoneGroup(zone)
    if g ~= "other" then zoneLoad[g] = (zoneLoad[g] or 0) + 1 end
end

local function orderedCraftGroups(zoneLoad)
    local groups = { { "east", 0 }, { "south", 1 }, { "north", 2 } }
    table.sort(groups, function(a, b)
        local la, lb = zoneLoad[a[1]] or 0, zoneLoad[b[1]] or 0
        if la ~= lb then return la < lb end
        return a[2] < b[2]
    end)
    return groups
end

local function collectFixedPoints(benchList)
    local fixed = {}
    local seenVanilla = {}
    for _, e in ipairs(benchList or {}) do
        if type(e) == "table" and e.benchId and CF.VANILLA_BENCHES[e.benchId] then
            seenVanilla[e.benchId] = true
            local x, y = tonumber(e.x), tonumber(e.y)
            if isFiniteNumber(x) and isFiniteNumber(y) then
                fixed[#fixed + 1] = { id = e.benchId, x = x, y = y, minDist = CF.MIN_BENCH_SPACING }
            end
        end
    end
    for _, v in ipairs(CF.VANILLA_POSITIONS) do
        if not seenVanilla[v.id] then
            fixed[#fixed + 1] = { id = v.id, x = v.x, y = v.y, minDist = CF.MIN_BENCH_SPACING }
        end
    end
    for _, ex in ipairs(CF.EXCLUSION_POINTS) do
        fixed[#fixed + 1] = { id = ex.id, x = ex.x, y = ex.y, minDist = max(CF.SURVIVOR_RADIUS, CF.MIN_BENCH_SPACING) }
    end
    return fixed
end

local function collectModdedSpecs()
    local specs, seen, liveById = {}, {}, {}
    for _, bid in ipairs(registeredOrder) do
        local sp = registeredBenches[bid]
        seen[bid] = true
        specs[#specs + 1] = {
            id = bid, name = sp.name or bid, preferredPlot = sp.preferredPlot,
            preferredZone = sp.preferredZone, defaultX = sp.defaultX, defaultY = sp.defaultY,
            registered = true,
        }
    end
    if type(liveCampList) == "table" and type(liveCampList[1]) == "table" and type(liveCampList[1].benchList) == "table" then
        for _, e in ipairs(liveCampList[1].benchList) do
            if type(e) == "table" and type(e.benchId) == "string" and e.benchId ~= "" then
                liveById[e.benchId] = e
                if not CF.VANILLA_BENCHES[e.benchId] and not seen[e.benchId] then
                    seen[e.benchId] = true
                    specs[#specs + 1] = {
                        id = e.benchId, name = e.benchId,
                        preferredPlot = e.preferredPlot, preferredZone = e.preferredZone,
                        defaultX = tonumber(e.x), defaultY = tonumber(e.y), registered = false,
                    }
                end
            end
        end
    end
    table.sort(specs, function(a, b) return a.id < b.id end)
    return specs, liveById
end

local function plotAvailable(plot, fixed, placed, maxX, maxY)
    if not plot or plot.tier > state.tier then return false end
    if not withinBuildable(plot.x, plot.y, maxX, maxY) then return false end
    return clearOfPoints(plot.x, plot.y, fixed, placed, CF.MIN_BENCH_SPACING)
end

local function findFreePlotInZones(zones, fixed, placed, maxX, maxY)
    for _, z in ipairs(zones) do
        for _, p in ipairs(CF.PLOTS) do
            if p.zone == z and plotAvailable(p, fixed, placed, maxX, maxY) then return p end
        end
    end
    return nil
end

local function findFreeAnyPlot(fixed, placed, maxX, maxY)
    for _, p in ipairs(CF.PLOTS) do
        if plotAvailable(p, fixed, placed, maxX, maxY) then return p end
    end
    return nil
end

local function zoneInList(zone, list)
    for _, z in ipairs(list) do
        if zone == z then return true end
    end
    return false
end

-- Explicit player moves (CF.moveBench / plot tap / cycleNextPlot) stay pinned in manualPlots.
-- Auto placements stay re-evaluable so an arms bench parked in a fallback tier-0 plot
-- migrates to West/NW once the tier expands, and preferred zones are honored when free.
local function tryPreferredPlot(spec, fixed, placed, maxX, maxY)
    local savedId = state.benchPlots[spec.id]
    local saved = savedId and PLOT_BY_ID[savedId] or nil
    if saved and state.manualPlots[spec.id] then
        if plotAvailable(saved, fixed, placed, maxX, maxY) then return saved end
        return nil
    end
    local pref = spec.preferredPlot and PLOT_BY_ID[spec.preferredPlot] or nil
    if pref and plotAvailable(pref, fixed, placed, maxX, maxY) then return pref end
    local cat = benchCategory(spec)
    local desired = nil
    if cat == "arms" then
        desired = { "west", "north", "far_west", "far_north" }
    else
        if spec.preferredZone then desired = { spec.preferredZone } end
    end
    if desired then
        if saved and plotAvailable(saved, fixed, placed, maxX, maxY) and zoneInList(saved.zone, desired) then
            return saved
        end
        local p = findFreePlotInZones(desired, fixed, placed, maxX, maxY)
        if p then return p end
    end
    if saved and plotAvailable(saved, fixed, placed, maxX, maxY) then return saved end
    if spec.preferredZone then
        local p = findFreePlotInZones({ spec.preferredZone }, fixed, placed, maxX, maxY)
        if p then return p end
    end
    return nil
end

local function chooseZonePlot(spec, fixed, placed, zoneLoad, maxX, maxY)
    if spec.preferredZone then
        local direct = findFreePlotInZones({ spec.preferredZone }, fixed, placed, maxX, maxY)
        if direct then return direct end
    end
    local cat = benchCategory(spec)
    if cat == "arms" then
        local armsPlot = findFreePlotInZones({ "west", "far_west", "north", "far_north" }, fixed, placed, maxX, maxY)
        if armsPlot then return armsPlot end
        return findFreeAnyPlot(fixed, placed, maxX, maxY)
    end
    for _, g in ipairs(orderedCraftGroups(zoneLoad)) do
        local p = findFreePlotInZones({ g[1], "far_" .. g[1] }, fixed, placed, maxX, maxY)
        if p then return p end
    end
    return findFreeAnyPlot(fixed, placed, maxX, maxY)
end

local function fallbackHint(spec, zoneLoad)
    if benchCategory(spec) == "arms" then return "west" end
    local groups = orderedCraftGroups(zoneLoad)
    return groups[1] and groups[1][1] or "east"
end

local function sectorOf(x, y)
    if abs(x) >= abs(y) then
        if x >= 0 then return "east" end
        return "west"
    end
    if y >= 0 then return "south" end
    return "north"
end

local function findFallbackSpot(spec, fixed, placed, maxX, maxY, zoneLoad)
    local hint = fallbackHint(spec, zoneLoad)
    local cands = {}
    local nx, ny = floor(maxX), floor(maxY)
    local ix = -nx
    while ix <= nx do
        local iy = -ny
        while iy <= ny do
            local x, y = ix * 1.0, iy * 1.0
            if withinBuildable(x, y, maxX, maxY) then
                local sector = sectorOf(x, y)
                local score = 0
                if sector ~= hint then score = score + 10000 end
                local d = sqrt(x * x + y * y)
                cands[#cands + 1] = { x = x, y = y, score = score + d }
            end
            iy = iy + 1.0
        end
        ix = ix + 1.0
    end
    table.sort(cands, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        if a.x ~= b.x then return a.x < b.x end
        return a.y < b.y
    end)
    for _, c in ipairs(cands) do
        if clearOfPoints(c.x, c.y, fixed, placed, CF.MIN_BENCH_SPACING) then return c.x, c.y end
    end
    return nil, nil
end

local function upsertLiveBench(liveById, benchList, spec, x, y, nextId)
    local e = liveById[spec.id]
    if e then
        e.x, e.y = x, y
        return nextId
    end
    if not spec.registered then return nextId end
    nextId = nextId + 1
    e = { benchId = spec.id, id = nextId, x = x, y = y, eventForAccess = { needLevel = { 1 } } }
    benchList[#benchList + 1] = e
    liveById[spec.id] = e
    return nextId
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
    local fixed = collectFixedPoints(bl)
    local specs, liveById = collectModdedSpecs()
    state.moddedCount = #specs
    recomputeEffectiveTier()

    local nextId = 10
    for _, entry in ipairs(bl) do
        if type(entry) == "table" then
            liveById[entry.benchId] = liveById[entry.benchId] or entry
            if type(entry.id) == "number" and entry.id > nextId then nextId = entry.id end
        end
    end

    local maxX, maxY = buildableBounds()
    local placed, pending = {}, {}
    local zoneLoad = { west = 0, east = 0, south = 0, north = 0 }

    for _, spec in ipairs(specs) do
        local e = liveById[spec.id]
        local x = e and tonumber(e.x) or nil
        local y = e and tonumber(e.y) or nil
        local keep = (not spec.registered) and e ~= nil and withinBuildable(x, y, maxX, maxY)
            and clearOfPoints(x, y, fixed, placed, CF.KEEP_BENCH_SPACING)
        if keep then
            placed[#placed + 1] = { id = spec.id, x = x, y = y }
            local nearPlot = nil
            for _, p in ipairs(CF.PLOTS) do
                if dist2d(x, y, p.x, p.y) < 0.9 then nearPlot = p; break end
            end
            if nearPlot then
                state.benchPlots[spec.id] = nearPlot.id
                bumpZoneLoad(nearPlot.zone, zoneLoad)
            else
                state.benchPlots[spec.id] = nil
            end
        else
            pending[#pending + 1] = spec
        end
    end

    local deferred = {}
    for _, spec in ipairs(pending) do
        local plot = nil
        if spec.registered then plot = tryPreferredPlot(spec, fixed, placed, maxX, maxY) end
        if plot then
            placed[#placed + 1] = { id = spec.id, x = plot.x, y = plot.y }
            state.benchPlots[spec.id] = plot.id
            bumpZoneLoad(plot.zone, zoneLoad)
            nextId = upsertLiveBench(liveById, bl, spec, plot.x, plot.y, nextId)
        else
            deferred[#deferred + 1] = spec
        end
    end

    for _, spec in ipairs(deferred) do
        local plot = chooseZonePlot(spec, fixed, placed, zoneLoad, maxX, maxY)
        local x, y = nil, nil
        if plot then
            x, y = plot.x, plot.y
            state.benchPlots[spec.id] = plot.id
            bumpZoneLoad(plot.zone, zoneLoad)
        else
            x, y = findFallbackSpot(spec, fixed, placed, maxX, maxY, zoneLoad)
            state.benchPlots[spec.id] = nil
        end
        if x and y then
            placed[#placed + 1] = { id = spec.id, x = x, y = y }
            nextId = upsertLiveBench(liveById, bl, spec, x, y, nextId)
        end
    end
    if liveCampGraphic then
        refreshExpandedGround(liveCampGraphic)
    end
    return true
end

function CF.getUnlockedPlots()
    local list = {}
    for _, p in ipairs(CF.PLOTS) do
        if isPlotUnlocked(p) then list[#list + 1] = p end
    end
    return list
end

function CF.listModdedBenches()
    local specs, liveById = collectModdedSpecs()
    local out = {}
    for _, spec in ipairs(specs) do
        local e = liveById[spec.id]
        local x = e and tonumber(e.x) or spec.defaultX or 0
        local y = e and tonumber(e.y) or spec.defaultY or 0
        out[#out + 1] = {
            id = spec.id,
            name = spec.name or spec.id,
            plotId = state.benchPlots[spec.id],
            x = x, y = y,
        }
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

local function occupiedSet(campEntries, excludeBenchId)
    local occ = {}
    for _, ex in ipairs(CF.EXCLUSION_POINTS) do
        local rad = max(CF.SURVIVOR_RADIUS, tonumber(ex.radius) or CF.SURVIVOR_RADIUS)
        for _, p in ipairs(CF.PLOTS) do
            if dist2d(ex.x, ex.y, p.x, p.y) < rad then occ[p.id] = true end
        end
    end
    if type(campEntries) ~= "table" then return occ end
    for _, entry in ipairs(campEntries) do
        if type(entry) == "table" and entry.benchId ~= excludeBenchId then
            local ex, ey = tonumber(entry.x), tonumber(entry.y)
            if isFiniteNumber(ex) and isFiniteNumber(ey) then
                local mapped = state.benchPlots[entry.benchId]
                if mapped and PLOT_BY_ID[mapped] then occ[mapped] = true end
                for _, p in ipairs(CF.PLOTS) do
                    if dist2d(ex, ey, p.x, p.y) < CF.MIN_BENCH_SPACING then occ[p.id] = true end
                end
            end
        end
    end
    return occ
end

local function moveLiveDisplayBench(benchId, wx, wy)
    if type(liveCampGraphic) ~= "table" then return end
    local cellW = getCellWidth(liveCampGraphic)
    if type(liveCampGraphic.benchTable) ~= "table" then return end
    for _, obj in pairs(liveCampGraphic.benchTable) do
        if type(obj) == "table" and type(obj.benchData) == "table" then
            local bd = obj.benchData
            if bd.benchId == benchId or bd.id == benchId then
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
    local maxX, maxY = buildableBounds()
    if not withinBuildable(plot.x, plot.y, maxX, maxY) then
        return false, "Plot outside current base bounds"
    end
    if not liveCampList or type(liveCampList[1]) ~= "table" or type(liveCampList[1].benchList) ~= "table" then
        state.benchPlots[benchId] = plotId
        state.manualPlots[benchId] = true
        saveState()
        return true
    end
    local bl = liveCampList[1].benchList
    local target = nil
    for _, e in ipairs(bl) do
        if type(e) == "table" and e.benchId == benchId then target = e; break end
    end
    if not target then return false, "Bench not found in camp" end
    local occ = occupiedSet(bl, benchId)
    if occ[plotId] then return false, "Plot already occupied" end
    local fixed = collectFixedPoints(bl)
    local placed = {}
    for _, e in ipairs(bl) do
        if type(e) == "table" and e.benchId and e.benchId ~= benchId and not CF.VANILLA_BENCHES[e.benchId] then
            placed[#placed + 1] = { x = tonumber(e.x), y = tonumber(e.y) }
        end
    end
    if not clearOfPoints(plot.x, plot.y, fixed, placed, CF.MIN_BENCH_SPACING) then
        return false, "Plot blocked by nearby bench"
    end
    target.x, target.y = plot.x, plot.y
    state.benchPlots[benchId] = plotId
    state.manualPlots[benchId] = true
    saveState()
    moveLiveDisplayBench(benchId, plot.x, plot.y)
    if type(liveCampGraphic) == "table" and type(liveCampGraphic.updateAll) == "function" then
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
        if p.id == cur then startIdx = i; break end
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
    state.manualTier = normalizeTier(newTier)
    recomputeEffectiveTier()
    saveState()
    if liveCampGraphic then
        refreshExpandedGround(liveCampGraphic)
    end
    if liveCampGraphic and type(liveCampGraphic.updateAll) == "function" then
        pcall(liveCampGraphic.updateAll, liveCampGraphic)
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
    if type(inv) ~= "table" or type(inv.getItemCount) ~= "function" then return 0 end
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
            else
                if rem > 0 and type(inv.setItemQuantity) == "function" then
                    pcall(inv.setItemQuantity, inv, itemId, rem)
                end
            end
        end
    end
    if type(inv.afterAction) == "function" then pcall(inv.afterAction) end
    return true
end

function CF.expandWithCost()
    local nextTier = state.tier + 1
    local tdef = CF.TIERS[nextTier]
    if not tdef or not tdef.cost then return false, "Already at max tier" end
    local ok, err = spendItems(tdef.cost)
    if not ok then return false, err end
    CF.setTier(nextTier)
    return true, tdef
end

-- ---- Native-chrome plot manager modal (parchment, leather, 2K-crisp text, plot map) ----

local INK = { 0.12, 0.085, 0.045 }
local CREAM = { 1.0, 0.94, 0.80 }
local MUTE = { 0.36, 0.27, 0.16 }
local GOOD = { 0.18, 0.44, 0.11 }
local BAD = { 0.58, 0.17, 0.12 }
local LEATHER = { 0.23, 0.15, 0.085 }
local PANEL_BG = { 0.90, 0.83, 0.69, 0.72 }
local PLOT_COLORS = {
    free = { 0.42, 0.58, 0.27, 0.92 },
    selected = { 0.96, 0.76, 0.22, 0.98 },
    other = { 0.63, 0.30, 0.20, 0.95 },
    locked = { 0.22, 0.19, 0.16, 0.72 },
}
local ITEM_NAMES = {
    en = { plank = "Plank", nail = "Nail", scrap_metal = "Scrap Metal", metal_plate = "Metal Plate",
        steel = "Steel", screw = "Screw", simple_part = "Simple Part" },
    vi = { plank = "Tấm Ván", nail = "Đinh", scrap_metal = "Sắt Vụn", metal_plate = "Tấm Kim Loại",
        steel = "Thép", screw = "Ốc Vít", simple_part = "Linh Kiện Đơn Giản" },
}
local BENCH_NAMES = {
    en = { firearms_bench = "Firearms Workbench", ammo_bench = "Ammunition Workbench" },
    vi = { firearms_bench = "Xưởng Súng", ammo_bench = "Xưởng Đạn" },
}
local STRINGS = {
    en = {
        title = "CAMP WORKBENCH PLOTS", subtitle = "Native base plot manager",
        tier = "Tier", auto = "Auto tier", detected = "Modded benches", plots = "Plots", ground = "Ground",
        mapTitle = "BASE MAP  (56 x 28)", hint = "Tap a free plot to place the selected workbench.",
        legendFree = "Free", legendSelected = "Selected", legendOther = "Occupied", legendLocked = "Locked",
        statusTitle = "BASE STATUS", nextUpgrade = "NEXT UPGRADE", maxTier = "MAX BASE SIZE UNLOCKED",
        maxSize = "56 x 28 — Fortified Base", expand = "EXPAND BASE", freeExpand = "FREE EXPAND",
        workbenches = "WORKBENCHES", none = "No modded workbenches registered", go = "GO",
        nextPlot = "NEXT PLOT", prev = "PREV", next = "NEXT", selected = "Selected", page = "Page",
        plotLocked = "Locked — expand the base first", plotOccupied = "Occupied by %s",
        moved = "Moved %s to plot %s", moveFailed = "Move failed: %s",
        expanded = "Expanded to %s", expandFailed = "Expand failed: %s",
        selectFirst = "Select a workbench first", need = "Need", occupied = "Plot already occupied",
        invalidPlot = "Plot locked or invalid", bounds = "Plot outside current base bounds",
        blocked = "Plot blocked by nearby bench", maxReached = "Already at max tier",
        noOpen = "No open unlocked plots", noInv = "Inventory unavailable", noBench = "Bench not found in camp",
        tapBench = "Tap a workbench row to select it.", costLabel = "Upgrade cost",
    },
    vi = {
        title = "SƠ ĐỒ XƯỞNG TRẠI", subtitle = "Quản lý ô đất trại gốc",
        tier = "Cấp", auto = "Cấp tự động", detected = "Xưởng mod", plots = "Ô đất", ground = "Mặt nền",
        mapTitle = "BẢN ĐỒ CĂN CỨ  (56 x 28)", hint = "Chạm ô trống để đặt xưởng đang chọn.",
        legendFree = "Trống", legendSelected = "Đang chọn", legendOther = "Đã chiếm", legendLocked = "Khóa",
        statusTitle = "TÌNH TRẠNG CĂN CỨ", nextUpgrade = "NÂNG CẤP TIẾP", maxTier = "ĐÃ MỞ KHÓA CỠ TỐI ĐA",
        maxSize = "56 x 28 — Căn Cứ Kiên Cố", expand = "MỞ RỘNG TRẠI", freeExpand = "MỞ RỘNG MIỄN PHÍ",
        workbenches = "XƯỞNG CHẾ TẠO", none = "Chưa có xưởng mod nào", go = "TỚI",
        nextPlot = "Ô KẾ", prev = "TRƯỚC", next = "SAU", selected = "Đang chọn", page = "Trang",
        plotLocked = "Đã khóa — hãy mở rộng trại trước", plotOccupied = "Đã có %s",
        moved = "Đã chuyển %s tới ô %s", moveFailed = "Không chuyển được: %s",
        expanded = "Đã mở rộng: %s", expandFailed = "Không mở rộng được: %s",
        selectFirst = "Hãy chọn một xưởng trước", need = "Cần", occupied = "Ô đất đã có xưởng",
        invalidPlot = "Ô đất khóa hoặc không hợp lệ", bounds = "Ô đất nằm ngoài giới hạn trại",
        blocked = "Ô đất bị xưởng gần đó chắn", maxReached = "Đã ở cấp tối đa",
        noOpen = "Không còn ô trống đã mở khóa", noInv = "Không có túi đồ", noBench = "Không tìm thấy xưởng trong trại",
        tapBench = "Chạm vào dòng xưởng để chọn.", costLabel = "Chi phí nâng cấp",
    },
}

local function currentLang()
    local cand = nil
    local m = type(_G.main) == "table" and _G.main or nil
    if m and type(m.setting) == "table" then
        local s = m.setting
        cand = s.language
        if not cand and type(s.default) == "table" then cand = s.default.language end
        if not cand and type(s.values) == "table" then cand = s.values.language end
        if not cand and type(s.get) == "function" then
            local ok, v = pcall(s.get, s, "language")
            if ok and type(v) == "string" then cand = v end
        end
    end
    if not cand and type(_G.strings) == "table" then cand = _G.strings.language or _G.strings.lang end
    if not cand and type(system) == "table" and type(system.getPreference) == "function" then
        local ok, v = pcall(system.getPreference, "locale", "language")
        if ok and type(v) == "string" then cand = v end
    end
    local code = lower(cand or "en")
    if code:sub(1, 2) == "vi" or code == "vn" then return "vi" end
    return "en"
end

local function tr(lang, key)
    local a = STRINGS[lang] or STRINGS.en
    local v = a[key]
    if v == nil then v = STRINGS.en[key] end
    return v or key
end

local function translateError(err, lang)
    local s = tostring(err or "error")
    local map = {
        ["Plot already occupied"] = "occupied", ["Plot locked or invalid"] = "invalidPlot",
        ["Plot outside current base bounds"] = "bounds", ["Plot blocked by nearby bench"] = "blocked",
        ["Already at max tier"] = "maxReached", ["Already at max tier (Fortified Base)"] = "maxReached",
        ["No open unlocked plots (expand base first)"] = "noOpen", ["Inventory unavailable"] = "noInv",
        ["Bench not found in camp"] = "noBench",
    }
    local key = map[s]
    if key then return tr(lang, key) end
    if s:sub(1, 5) == "Need " then return tr(lang, "need") .. " " .. s:sub(6) end
    return s
end

local function safeFont(ttf, fallback)
    if type(native) == "table" and type(native.newFont) == "function" then
        local ok, f = pcall(native.newFont, ttf)
        if ok and f then return f end
    end
    return fallback
end

local function playSound(soundId)
    if not soundId then return end
    local m = type(_G.main) == "table" and _G.main or nil
    local snd = m and m.sound or nil
    if type(snd) == "table" and type(snd.run) == "function" then
        pcall(snd.run, snd, { id = soundId })
    end
end

local function textLocalW(o)
    return o and (o.width * abs(o.xScale or 1)) or 0
end

local function fitTextWidth(o, maxW)
    local cw = textLocalW(o)
    if maxW and maxW > 0 and cw > maxW and cw > 0 then
        o.xScale = (o.xScale or 1) * (maxW / cw)
    end
end

local function addText(parent, str, x, y, size, opts)
    opts = opts or {}
    local m = opts.m or getViewportMetrics()
    local limit = m.textLimit or 1536
    local fontLimit = min(96, limit)
    size = max(6, min(tonumber(size) or 12, fontLimit))
    local ov = tonumber(opts.oversample)
    if ov then
        ov = clamp(ov, 1, 3)
    else
        ov = m.uiOversample or 1.25
    end
    ov = min(ov, fontLimit / size)
    if opts.width and opts.width > 0 then ov = min(ov, limit / opts.width) end
    if not (ov > 1.01) then ov = 1 end
    local t = display.newText({
        parent = parent,
        text = tostring(str or ""),
        x = x, y = y,
        font = opts.font or safeFont("russo_one.ttf", native and native.systemFontBold),
        fontSize = size * ov,
    })
    if not t then return nil end
    t._geigerBaseScale = 1 / ov
    t.xScale, t.yScale = t._geigerBaseScale, t._geigerBaseScale
    t.anchorX = opts.ax or 0.5
    t.anchorY = opts.ay or 0.5
    local c = opts.color or INK
    t:setFillColor(c[1], c[2], c[3], c[4] or 1)
    if opts.maxW then fitTextWidth(t, opts.maxW) end
    return t
end

local function drawRect(parent, x, y, w, h, fill, stroke, strokeW)
    local r = display.newRect(parent, x, y, w, h)
    if fill then r:setFillColor(fill[1], fill[2], fill[3], fill[4] or 1) else r:setFillColor(0, 0, 0, 0) end
    if stroke then
        r.strokeWidth = strokeW or 1.5
        r:setStrokeColor(stroke[1], stroke[2], stroke[3], stroke[4] or 1)
    end
    return r
end

local function drawImg(parent, path, cx, cy, w, h, tint)
    local o = newImageSafe(parent, path, system and system.ResourceDirectory or nil, w, h)
    if o then
        o.x, o.y = cx, cy
        if tint then o:setFillColor(tint[1], tint[2], tint[3], tint[4] or 1) end
    end
    return o
end

-- Input ownership: one contact slot per display object, Xiaomi-safe targeted release.
local inputOwners, singleID = {}, {}
local function own(target, id)
    if inputOwners[target] then return false end
    inputOwners[target] = id or singleID
    local st = type(display) == "table" and type(display.getCurrentStage) == "function" and display.getCurrentStage() or nil
    if st and type(st.setFocus) == "function" then
        if id ~= nil then pcall(st.setFocus, st, target, id) else pcall(st.setFocus, st, target) end
    end
    return true
end

local function isOwner(target, id)
    return inputOwners[target] == (id or singleID)
end

local function drop(target)
    local id = inputOwners[target]
    if id == nil then return end
    inputOwners[target] = nil
    local st = type(display) == "table" and type(display.getCurrentStage) == "function" and display.getCurrentStage() or nil
    if st and type(st.setFocus) == "function" then
        if id == singleID then pcall(st.setFocus, st, nil) else pcall(st.setFocus, st, target, nil) end
    end
end

local function releaseControls()
    local keys = {}
    for target in pairs(inputOwners) do keys[#keys + 1] = target end
    for _, target in ipairs(keys) do drop(target) end
end

local function itemName(itemId, lang)
    local m = type(_G.main) == "table" and _G.main or nil
    local il = m and m.itemlist or nil
    if type(il) == "table" and type(il.get) == "function" then
        local ok, item = pcall(il.get, il, itemId)
        if ok and type(item) == "table" then
            local nm = item.name or item.title
            if type(nm) == "string" then
                local s = stripMarkup(nm)
                if s ~= "" and s ~= itemId and not s:find("^<strings") then return s end
            end
        end
    end
    local sroot = type(_G.strings) == "table" and _G.strings or nil
    if sroot and type(sroot.items) == "table" then
        local e = sroot.items[itemId]
        if type(e) == "string" and e ~= "" then return stripMarkup(e) end
        if type(e) == "table" and type(e.name) == "string" then return stripMarkup(e.name) end
    end
    local map = ITEM_NAMES[lang] or ITEM_NAMES.en
    return map[itemId] or ITEM_NAMES.en[itemId] or humanizeId(itemId)
end

local function benchName(b, lang)
    local id = lower(b.id or "")
    local map = BENCH_NAMES[lang] or BENCH_NAMES.en
    if map[id] then return map[id] end
    local n = b.name
    if type(n) == "string" and n ~= "" and n ~= b.id and not n:find("^<strings") then return stripMarkup(n) end
    return humanizeId(b.id or n)
end

-- ---- Modal press handling, chrome, and post-close tap shield ----

local mgrShield = nil
local mgrShieldTimer = nil
local mgrLastTouch = nil

local function removeMgrShield()
    if mgrShieldTimer and type(timer) == "table" and type(timer.cancel) == "function" then
        pcall(timer.cancel, mgrShieldTimer)
    end
    mgrShieldTimer = nil
    if mgrShield and type(mgrShield.removeSelf) == "function" then
        pcall(mgrShield.removeSelf, mgrShield)
    end
    mgrShield = nil
end

-- Tap tail: an invisible stage shield at the last close position consumes the
-- synthetic tap Solar2D fires after the modal tree is already gone, then
-- removes itself on the next real touch or after 550 ms.
local function spawnMgrShield(pos)
    removeMgrShield()
    if type(display) ~= "table" or type(display.newRect) ~= "function" then return end
    local st = type(display.getCurrentStage) == "function" and display.getCurrentStage() or nil
    if not st then return end
    local m = getViewportMetrics()
    local reach = max(14, 20 * ((m.mobile and m.dp) or 1))
    local px, py = m.centerX, m.centerY
    if pos and isFiniteNumber(pos.x) and isFiniteNumber(pos.y) then px, py = pos.x, pos.y end
    local lx, ly = px, py
    if type(st.contentToLocal) == "function" then
        local ok, a, b = pcall(st.contentToLocal, st, px, py)
        if ok and isFiniteNumber(a) and isFiniteNumber(b) then lx, ly = a, b end
    end
    local sx = max(0.001, abs(tonumber(st.xScale) or 1))
    local sy = max(0.001, abs(tonumber(st.yScale) or 1))
    local sh = display.newRect(st, lx, ly, (reach * 2.2) / sx, (reach * 2.2) / sy)
    if not sh then return end
    sh.isVisible = false
    sh.isHitTestable = true
    sh.__geigerMgrShield = true
    mgrShield = sh
    sh:addEventListener("touch", function(ev)
        if mgrShield == sh and ev and ev.phase == "began" then removeMgrShield() end
        return false
    end)
    sh:addEventListener("tap", function()
        if mgrShield ~= sh then return false end
        removeMgrShield()
        return true
    end)
    if type(timer) == "table" and type(timer.performWithDelay) == "function" then
        mgrShieldTimer = timer.performWithDelay(550, function()
            mgrShieldTimer = nil
            if mgrShield == sh then removeMgrShield() end
        end)
    end
end

local function addPressable(hitObj, m, U, onTap, opts)
    if not hitObj or type(hitObj.addEventListener) ~= "function" then return end
    opts = opts or {}
    local dragThresh = 8 * U * ((m.mobile and m.dp) or 1)
    local pressing, startX, startY = false, nil, nil
    hitObj.isHitTestable = true
    hitObj:addEventListener("touch", function(ev)
        local phase = ev.phase
        if phase == "began" then
            if not own(hitObj, ev.id) then return true end
            pressing = true
            startX, startY = ev.x, ev.y
            if type(opts.onDown) == "function" then opts.onDown() end
            return true
        end
        if pressing and isOwner(hitObj, ev.id) then
            if phase == "moved" then
                local dx = abs((ev.x or startX or 0) - (startX or ev.x or 0))
                local dy = abs((ev.y or startY or 0) - (startY or ev.y or 0))
                if dx > dragThresh or dy > dragThresh then
                    pressing = false
                    drop(hitObj)
                    if type(opts.onCancel) == "function" then opts.onCancel() end
                    return true
                end
            end
            if phase == "ended" then
                pressing = false
                drop(hitObj)
                mgrLastTouch = { x = ev.x, y = ev.y }
                if type(opts.onUp) == "function" then opts.onUp() end
                if opts.sound then playSound(opts.sound) end
                if type(onTap) == "function" then onTap(ev) end
                return true
            end
            if phase == "cancelled" then
                pressing = false
                drop(hitObj)
                if type(opts.onCancel) == "function" then opts.onCancel() end
                return true
            end
        end
        return true
    end)
    hitObj:addEventListener("tap", function() return true end)
end

local function buttonTint(style)
    if style == "green" then return { 0.72, 0.76, 0.34, 1 } end
    if style == "confirm" then return { 0.88, 0.77, 0.56, 1 } end
    if style == "red" then return { 0.74, 0.39, 0.29, 1 } end
    if style == "off" then return { 0.62, 0.59, 0.53, 1 } end
    return { 0.82, 0.74, 0.58, 1 }
end

local function addButton(parent, m, U, fTitle, cx, cy, w, h, label, style, onTap, opts)
    opts = opts or {}
    local tint = buttonTint(style)
    local btn = drawImg(parent, "image/interface/buttons/button_gray2.png", cx, cy, w, h, tint)
    if not btn then btn = drawRect(parent, cx, cy, w, h, tint, LEATHER, 1.5 * U) end
    local ink = (style == "green" or style == "red") and CREAM or INK
    addText(parent, label, cx, cy, opts.fontSize or clamp(13 * U, 9, 30), {
        font = fTitle, color = ink, maxW = w - 12 * U, m = m,
    })
    local function paint(f)
        if btn and type(btn.setFillColor) == "function" then
            btn:setFillColor(tint[1] * f, tint[2] * f, tint[3] * f, tint[4] or 1)
        end
    end
    local sound = opts.sound
    if sound == nil then sound = "button_click" end
    addPressable(btn, m, U, onTap, {
        sound = sound and (type(sound) == "string" and sound or "button_click") or nil,
        onDown = function() paint(0.78) end,
        onUp = function() paint(1) end,
        onCancel = function() paint(1) end,
    })
    return btn
end

local function drawChrome(g, m, U, mx, my, mw, mh, lang, T, fTitle, onClose)
    local cx, cy = mx + mw * 0.5, my + mh * 0.5
    local paper = drawImg(g, "image/texture/bg_paper.jpg", cx, cy, mw, mh, { 0.99, 0.94, 0.83, 1 })
    if paper then
        paper.strokeWidth = max(2, 2.5 * U)
        paper:setStrokeColor(0.20, 0.13, 0.07, 1)
    else
        drawRect(g, cx, cy, mw, mh, { 0.87, 0.80, 0.66 }, LEATHER, 2.5 * U)
    end

    local hdrH = 50 * U
    local hdrY = my + hdrH * 0.5
    drawRect(g, cx, hdrY, mw - 4 * U, hdrH, { 0.21, 0.14, 0.08, 0.96 }, { 0.10, 0.06, 0.03 }, 2 * U)
    local rib = drawImg(g, "image/interface/bg/name_bg.png", cx, hdrY, mw - 18 * U, hdrH * 0.78, { 1, 1, 1, 0.55 })
    if rib then rib.x = cx end

    addText(g, T.title, mx + 22 * U, hdrY - 5 * U, 21 * U, {
        font = fTitle, color = CREAM, ax = 0, ay = 0.5, maxW = mw - 150 * U, m = m,
    })
    addText(g, T.line or (T.subtitle .. "  •  " .. T.tier .. " " .. state.tier .. "/2"), mx + 22 * U, hdrY + 13 * U, 10.5 * U, {
        font = fTitle, color = { 0.86, 0.74, 0.52 }, ax = 0, ay = 0.5, maxW = mw - 150 * U, m = m,
    })

    local closeSize = 38 * U
    local closeX = mx + mw - 28 * U
    local closeBtn = drawImg(g, "image/interface/buttons/shop_button2.png", closeX, hdrY, closeSize, closeSize, { 1, 0.94, 0.84, 1 })
    if closeBtn then
        addPressable(closeBtn, m, U, onClose, { sound = "button_menu" })
    else
        addButton(g, m, U, fTitle, closeX, hdrY, closeSize, closeSize, "X", "red", onClose, { sound = "button_menu" })
    end

    local edgeW = max(7, 9 * U)
    local edgeTint = { 1, 0.94, 0.84, 1 }
    local strips = {
        { mx + mw * 0.5, my + 1.5 * U, mw + edgeW, edgeW, 0 },
        { mx + mw * 0.5, my + mh - 1.5 * U, mw + edgeW, edgeW, 0 },
        { mx + 1.5 * U, my + mh * 0.5, mh + edgeW, edgeW, 90 },
        { mx + mw - 1.5 * U, my + mh * 0.5, mh + edgeW, edgeW, 90 },
    }
    for _, s in ipairs(strips) do
        local e = drawImg(g, "image/texture/edge_leather.png", s[1], s[2], s[3], s[4], edgeTint)
        if e then e.rotation = s[5] end
    end
    local cornerSize = max(16, 19 * U)
    local corners = {
        { mx, my, 0 }, { mx + mw, my, 90 }, { mx + mw, my + mh, 180 }, { mx, my + mh, 270 },
    }
    for _, c in ipairs(corners) do
        local img = drawImg(g, "image/interface/leather_corner.png", c[1], c[2], cornerSize, cornerSize, edgeTint)
        if img then img.rotation = c[3] end
    end
    return hdrH
end

-- ---- Interactive 56 x 28 top-down plot map ----

local function buildPlotOwners(benches)
    local owners = {}
    for _, b in ipairs(benches) do
        local pid = b.plotId
        if not pid or not PLOT_BY_ID[pid] then
            local best, bestD = nil, 1.3
            for _, p in ipairs(CF.PLOTS) do
                local d = dist2d(b.x, b.y, p.x, p.y)
                if d < bestD then best, bestD = p, d end
            end
            if best then pid = best.id end
        end
        if pid and PLOT_BY_ID[pid] and not owners[pid] then owners[pid] = b.id end
    end
    return owners
end

local function drawTierBorders(parent, U, mapX, mapY, mapW, mapH, T)
    local cx, cy = mapX + mapW * 0.5, mapY + mapH * 0.5
    local iCol = 0
    while iCol <= 14 do
        local lx = mapX + (iCol * 4 / 56) * mapW
        drawRect(parent, lx, cy, max(1, 0.5 * U), mapH, { 0.86, 0.76, 0.58, 0.055 })
        iCol = iCol + 1
    end
    local iRow = 0
    while iRow <= 7 do
        local ly = mapY + (iRow * 4 / 28) * mapH
        drawRect(parent, cx, ly, mapW, max(1, 0.5 * U), { 0.86, 0.76, 0.58, 0.055 })
        iRow = iRow + 1
    end
    for tier = 2, 0, -1 do
        local td = CF.TIERS[tier]
        local tw = mapW * (td.halfW * 2 / CF.WORLD_FULL_W)
        local th = mapH * (td.halfH * 2 / CF.WORLD_FULL_H)
        local active = tier == state.tier
        local col = active and { 0.94, 0.74, 0.30, 0.95 } or { 0.74, 0.61, 0.42, 0.42 }
        local r = drawRect(parent, cx, cy, tw, th, nil, col, active and (2.4 * U) or (1.2 * U))
        if r then r.isHitTestable = false end
        local lbl = addText(parent, "T" .. tier .. " " .. td.sizeLabel, cx - tw * 0.5 + 5 * U, cy - th * 0.5 + 8 * U, clamp(8.2 * U, 6, 15), {
            font = safeFont("freemono_bold.ttf", native and native.systemFontBold),
            color = active and { 1.0, 0.88, 0.58, 0.95 } or { 0.85, 0.77, 0.62, 0.55 },
            ax = 0, ay = 0.5, m = getViewportMetrics(),
        })
        if lbl then pcall(function() lbl.isHitTestable = false end) end
    end
end

local function buildPlotMap(parent, m, U, fTitle, lang, T, mapX, mapY, mapW, mapH, benches, onPlotTap)
    local mapCx, mapCy = mapX + mapW * 0.5, mapY + mapH * 0.5
    local bg = drawRect(parent, mapCx, mapCy, mapW, mapH, { 0.25, 0.195, 0.135, 1 }, LEATHER, 2 * U)
    bg.isHitTestable = true
    bg:addEventListener("touch", function() return true end)
    bg:addEventListener("tap", function() return true end)
    drawTierBorders(parent, U, mapX, mapY, mapW, mapH, T)

    local owners = buildPlotOwners(benches)
    local pxU = mapW / CF.WORLD_FULL_W
    local function toMap(wx, wy)
        return mapX + ((wx + CF.WORLD_FULL_W * 0.5) / CF.WORLD_FULL_W) * mapW,
            mapY + ((wy + CF.WORLD_FULL_H * 0.5) / CF.WORLD_FULL_H) * mapH
    end

    local vmSize = max(4, pxU * 0.85)
    for _, vp in ipairs(CF.VANILLA_POSITIONS) do
        local vx, vy = toMap(vp.x, vp.y)
        local mark = drawRect(parent, vx, vy, vmSize, vmSize, { 0.68, 0.60, 0.45, 0.54 }, { 0.18, 0.13, 0.08, 0.45 }, 1)
        if mark then mark.isHitTestable = false end
    end
    local ex = CF.EXCLUSION_POINTS[1]
    if ex and type(display.newCircle) == "function" then
        local sx, sy = toMap(ex.x, ex.y)
        local okC, ring = pcall(display.newCircle, parent, sx, sy, (tonumber(ex.radius) or 3.5) * pxU)
        if okC and ring then
            ring:setFillColor(0, 0, 0, 0)
            ring:setStrokeColor(0.85, 0.72, 0.46, 0.55)
            ring.strokeWidth = max(1, 0.7 * U)
            pcall(function() ring.isHitTestable = false end)
        end
    end

    local marker = max(17 * U, min(mapW / 8.5, pxU * 2.35))
    local fMono = safeFont("freemono_bold.ttf", native and native.systemFontBold)
    for _, p in ipairs(CF.PLOTS) do
        local px, py = toMap(p.x, p.y)
        local owner = owners[p.id]
        local kind = "free"
        if p.tier > state.tier then
            kind = "locked"
        else
            if owner then
                if owner == mgrSelectedBench then kind = "selected" else kind = "other" end
            end
        end
        local col = PLOT_COLORS[kind] or PLOT_COLORS.free
        local stroke = { 0.13, 0.09, 0.05, 0.92 }
        local sw = 1.3 * U
        if kind == "selected" then
            stroke = { 1.0, 0.95, 0.72, 1 }
            sw = 2.6 * U
        end
        local hit = drawRect(parent, px, py, marker, marker, col, stroke, sw)
        local lblCol = (kind == "locked") and { 0.86, 0.80, 0.68, 0.58 } or CREAM
        local lbl = addText(parent, p.id, px, py, clamp(marker * 0.34, 7, 15 * U), {
            font = fMono, color = lblCol, m = m,
        })
        if lbl then pcall(function() lbl.isHitTestable = false end) end
        addPressable(hit, m, U, function() onPlotTap(p, kind, owner) end, { sound = false })
    end
    return owners
end

local function tierLocalName(tier, lang)
    local td = CF.TIERS[normalizeTier(tier)] or CF.TIERS[0]
    if lang == "vi" then return td.nameVi or td.name end
    return td.name
end

local function drawCard(parent, U, x, y, w, h, fill)
    return drawRect(parent, x + w * 0.5, y + h * 0.5, w, h, fill or PANEL_BG,
        { 0.39, 0.28, 0.16, 0.88 }, 1.6 * U)
end

local function addItemIcon(parent, itemId, cx, cy, size, m, fBody)
    local path = "image/items/" .. tostring(itemId) .. ".png"
    local img = drawImg(parent, path, cx, cy, size, size)
    if img then return img end
    local box = drawRect(parent, cx, cy, size, size, { 0.55, 0.44, 0.27, 1 }, LEATHER, 1.5)
    addText(parent, string.upper(tostring(itemId):sub(1, 1)), cx, cy, size * 0.46, {
        font = fBody, color = CREAM, m = m, maxW = size * 0.8,
    })
    return box
end

local function buildStatusCard(parent, m, U, fTitle, fBody, lang, T, x, y, w, h)
    drawCard(parent, U, x, y, w, h)
    addText(parent, T.statusTitle, x + 12 * U, y + 15 * U, 13.5 * U, {
        font = fTitle, color = INK, ax = 0, ay = 0.5, maxW = w - 24 * U, m = m,
    })
    local pct = #CF.getUnlockedPlots() .. "/" .. #CF.PLOTS
    local groundTxt = tostring(CF.WORLD_VANILLA_W) .. " x " .. tostring(CF.WORLD_VANILLA_H)
    if not state.vanillaMode then
        groundTxt = tostring(CF.WORLD_FULL_W) .. " x " .. tostring(CF.WORLD_FULL_H)
    end
    local lines = {
        T.tier .. ": " .. state.tier .. "/2 — " .. tierLocalName(state.tier, lang) .. " (" .. (CF.TIERS[state.tier].sizeLabel or "") .. ")",
        T.detected .. ": " .. tostring(state.moddedCount or 0) .. "   |   " .. T.auto .. ": " .. tostring(state.autoTier or 0),
        T.plots .. ": " .. pct .. "   |   " .. T.ground .. ": " .. groundTxt,
    }
    for i, ln in ipairs(lines) do
        addText(parent, ln, x + 12 * U, y + (34 + (i - 1) * 15.5) * U, clamp(10.6 * U, 7.5, 19), {
            font = fBody, color = (i == 3) and MUTE or INK, ax = 0, ay = 0.5,
            maxW = w - 24 * U, m = m,
        })
    end
end

local function buildUpgradeCard(parent, m, U, fTitle, fBody, lang, T, x, y, w, h)
    drawCard(parent, U, x, y, w, h)
    local nextTier = CF.TIERS[state.tier + 1]
    if not nextTier then
        addText(parent, T.maxTier, x + 12 * U, y + 22 * U, 14 * U, {
            font = fTitle, color = GOOD, ax = 0, ay = 0.5, maxW = w - 24 * U, m = m,
        })
        addText(parent, T.maxSize, x + 12 * U, y + 48 * U, 12 * U, {
            font = fBody, color = INK, ax = 0, ay = 0.5, maxW = w - 24 * U, m = m,
        })
        addText(parent, string.format(T.plots .. ": %d / %d", #CF.getUnlockedPlots(), #CF.PLOTS), x + 12 * U, y + 69 * U, 10.5 * U, {
            font = fBody, color = MUTE, ax = 0, ay = 0.5, maxW = w - 24 * U, m = m,
        })
        return
    end
    local title = T.nextUpgrade .. ": " .. tierLocalName(state.tier + 1, lang) .. " (" .. nextTier.sizeLabel .. ")"
    addText(parent, title, x + 12 * U, y + 15 * U, 13.2 * U, {
        font = fTitle, color = INK, ax = 0, ay = 0.5, maxW = w - 24 * U, m = m,
    })
    local cost = nextTier.cost or {}
    local n = max(1, #cost)
    local innerX, innerW = x + 12 * U, w - 24 * U
    local cellW = innerW / n
    local canAfford = true
    for i, req in ipairs(cost) do
        local itemId, need = req[1], req[2]
        local have = getItemCount(itemId)
        if have < need then canAfford = false end
        local ccx = innerX + (i - 0.5) * cellW
        local iconSize = min(31 * U, cellW * 0.42)
        addItemIcon(parent, itemId, ccx, y + 49 * U, iconSize, m, fBody)
        addText(parent, itemName(itemId, lang), ccx, y + 75 * U, clamp(9.4 * U, 7, 17), {
            font = fBody, color = INK, maxW = cellW - 6 * U, m = m,
        })
        addText(parent, tostring(have) .. "/" .. tostring(need), ccx, y + 92 * U, clamp(10.2 * U, 7.5, 19), {
            font = fBody, color = have >= need and GOOD or BAD, maxW = cellW - 6 * U, m = m,
        })
    end
    local btnH = 32 * U
    local btnW = (innerW - 10 * U) * 0.5
    local btnY = y + h - 28 * U
    local bx1, bx2 = innerX + btnW * 0.5, innerX + innerW - btnW * 0.5
    addButton(parent, m, U, fTitle, bx1, btnY, btnW, btnH, T.expand, canAfford and "green" or "off", function()
        local ok, msg = CF.expandWithCost()
        if ok then
            mgrStatusMsg = string.format(T.expanded, tierLocalName(state.tier, lang))
            mgrStatusIsError = false
            playSound(ok and "button_coin" or "button_click")
        else
            mgrStatusMsg = string.format(T.expandFailed, translateError(msg, lang))
            mgrStatusIsError = true
            playSound("button_click")
        end
        CF.openManager(true)
    end, { sound = false, fontSize = clamp(11.5 * U, 8, 26) })
    addButton(parent, m, U, fTitle, bx2, btnY, btnW, btnH, T.freeExpand, "confirm", function()
        local ok, msg = CF.expandFree()
        if ok then
            mgrStatusMsg = string.format(T.expanded, tierLocalName(state.tier, lang))
            mgrStatusIsError = false
            playSound("button_coin")
        else
            mgrStatusMsg = string.format(T.expandFailed, translateError(msg, lang))
            mgrStatusIsError = true
            playSound("button_click")
        end
        CF.openManager(true)
    end, { sound = false, fontSize = clamp(11.5 * U, 8, 26) })
end

local function buildLegend(parent, m, U, fBody, lang, T, x, legendY, w)
    local items = {
        { PLOT_COLORS.free, T.legendFree },
        { PLOT_COLORS.selected, T.legendSelected },
        { PLOT_COLORS.other, T.legendOther },
        { PLOT_COLORS.locked, T.legendLocked },
    }
    local cellW = w / #items
    local sw = max(8, 10 * U)
    for i, it in ipairs(items) do
        local x0 = x + (i - 1) * cellW
        local swatch = drawRect(parent, x0 + sw * 0.5 + 2 * U, legendY, sw, sw, it[1], { 0.15, 0.10, 0.06, 0.9 }, 1.2 * U)
        if swatch then swatch.isHitTestable = false end
        local lbl = addText(parent, it[2], x0 + sw + 8 * U, legendY, clamp(10.2 * U, 7.5, 18), {
            font = fBody, color = INK, ax = 0, ay = 0.5, maxW = cellW - sw - 14 * U, m = m,
        })
        if lbl then pcall(function() lbl.isHitTestable = false end) end
    end
end

local function findBenchDisplayName(benches, benchId, lang)
    for _, b in ipairs(benches) do
        if b.id == benchId then return benchName(b, lang) end
    end
    return humanizeId(benchId or "")
end

local function buildSelectedCard(parent, m, U, fTitle, fBody, lang, T, x, y, w, h, benches, onReload)
    drawCard(parent, U, x, y, w, h)
    local selected = nil
    for _, b in ipairs(benches) do
        if b.id == mgrSelectedBench then selected = b; break end
    end
    if not selected then
        local msg = (#benches > 0) and T.tapBench or T.none
        addText(parent, msg, x + w * 0.5, y + h * 0.5, clamp(12 * U, 8, 22), {
            font = fTitle, color = MUTE, maxW = w - 24 * U, m = m,
        })
        return
    end
    local btnW = min(146 * U, (w * 0.44 - 12 * U) * 0.5)
    local btnH = min(34 * U, h - 18 * U)
    local bx2 = x + w - 12 * U - btnW * 0.5
    local bx1 = bx2 - btnW - 8 * U
    local midY = y + h * 0.5
    local btnY = midY
    local textW = w - (btnW * 2 + 42 * U)
    local bname = benchName(selected, lang)
    addText(parent, T.selected, x + 12 * U, midY - 22 * U, clamp(9.6 * U, 7, 17), {
        font = fTitle, color = MUTE, ax = 0, ay = 0.5, maxW = textW, m = m,
    })
    addText(parent, bname, x + 12 * U, midY, clamp(16 * U, 10, 34), {
        font = fTitle, color = INK, ax = 0, ay = 0.5, maxW = textW, m = m,
    })
    local sub = string.format("%.1f, %.1f", selected.x or 0, selected.y or 0)
    if selected.plotId and PLOT_BY_ID[selected.plotId] then
        sub = T.plots .. ": " .. selected.plotId .. " — " .. PLOT_BY_ID[selected.plotId].label
    end
    addText(parent, sub, x + 12 * U, midY + 22 * U, clamp(10.2 * U, 7.5, 18), {
        font = fBody, color = MUTE, ax = 0, ay = 0.5, maxW = textW, m = m,
    })
    addButton(parent, m, U, fTitle, bx1, btnY, btnW, btnH, T.go, "confirm", function()
        CF.focusBench(selected.id)
        closeManager(true)
    end, { fontSize = clamp(12 * U, 8.5, 26) })
    addButton(parent, m, U, fTitle, bx2, btnY, btnW, btnH, T.nextPlot, "green", function()
        local ok, err = CF.cycleNextPlot(selected.id)
        if ok then
            mgrStatusMsg = string.format(T.moved, bname, tostring(state.benchPlots[selected.id] or "?"))
            mgrStatusIsError = false
            playSound("button_coin")
        else
            mgrStatusMsg = string.format(T.moveFailed, translateError(err, lang))
            mgrStatusIsError = true
            playSound("button_click")
        end
        onReload()
    end, { sound = false, fontSize = clamp(11 * U, 8, 24) })
end

-- ---- Paged modded workbench selector ----

local function buildBenchList(parent, m, U, fTitle, fBody, lang, T, x, y, w, h, benches, onSelect)
    drawCard(parent, U, x, y, w, h)
    local title = T.workbenches .. " (" .. tostring(#benches) .. ")"
    addText(parent, title, x + 12 * U, y + 14 * U, clamp(12.6 * U, 8, 22), {
        font = fTitle, color = INK, ax = 0, ay = 0.5, maxW = w - 24 * U, m = m,
    })
    if #benches == 0 then
        addText(parent, T.none, x + w * 0.5, y + h * 0.5, clamp(11 * U, 8, 19), {
            font = fBody, color = MUTE, maxW = w - 24 * U, m = m,
        })
        return 0
    end
    local listTop = y + 28 * U
    local listBottom = y + h - 38 * U
    local rowGap = 5 * U
    local rowH = 34 * U
    local maxRows = max(1, floor((listBottom - listTop + rowGap) / (rowH + rowGap)))
    local perPage = min(6, maxRows)
    local maxPage = max(0, ceil(#benches / perPage) - 1)
    mgrPage = clamp(mgrPage, 0, maxPage)
    local startIdx = mgrPage * perPage + 1
    for i = 0, perPage - 1 do
        local b = benches[startIdx + i]
        if not b then break end
        local ry = listTop + i * (rowH + rowGap)
        local isSel = b.id == mgrSelectedBench
        local fill = { 0.82, 0.74, 0.58, 0.86 }
        local stroke = { 0.42, 0.31, 0.18, 0.75 }
        local sw = 1.2 * U
        if isSel then
            fill = { 0.97, 0.83, 0.42, 0.96 }
            stroke = { 0.32, 0.20, 0.08, 1 }
            sw = 2 * U
        end
        local row = drawRect(parent, x + w * 0.5, ry + rowH * 0.5, w - 16 * U, rowH, fill, stroke, sw)
        local nm = benchName(b, lang)
        local pTxt = string.format("%.1f, %.1f", b.x or 0, b.y or 0)
        if b.plotId and PLOT_BY_ID[b.plotId] then
            pTxt = b.plotId .. " — " .. PLOT_BY_ID[b.plotId].label
        end
        addText(parent, nm, x + 16 * U, ry + 11 * U, clamp(11.2 * U, 7.5, 19), {
            font = fTitle, color = INK, ax = 0, ay = 0.5, maxW = w - 34 * U, m = m,
        })
        addText(parent, pTxt, x + 16 * U, ry + 25 * U, clamp(9.2 * U, 6.5, 15), {
            font = fBody, color = MUTE, ax = 0, ay = 0.5, maxW = w - 34 * U, m = m,
        })
        addPressable(row, m, U, function()
            onSelect(b)
        end, { sound = "button_click" })
    end
    if maxPage > 0 then
        local pageW = 62 * U
        local pagerY = y + h - 19 * U
        local lbl = T.page .. " " .. tostring(mgrPage + 1) .. "/" .. tostring(maxPage + 1)
        addText(parent, lbl, x + w * 0.5, pagerY, clamp(9.8 * U, 7, 16), {
            font = fBody, color = MUTE, maxW = w - (pageW * 2 + 40 * U), m = m,
        })
        local prevStyle = "off"
        if mgrPage > 0 then prevStyle = "confirm" end
        local nextStyle = "off"
        if mgrPage < maxPage then nextStyle = "confirm" end
        addButton(parent, m, U, fTitle, x + 12 * U + pageW * 0.5, pagerY, pageW, 24 * U, T.prev,
            prevStyle, function()
                mgrPage = max(0, mgrPage - 1)
                onSelect(nil)
            end, { fontSize = clamp(9.6 * U, 7, 17), sound = "button_click" })
        addButton(parent, m, U, fTitle, x + w - 12 * U - pageW * 0.5, pagerY, pageW, 24 * U, T.next,
            nextStyle, function()
                mgrPage = min(maxPage, mgrPage + 1)
                onSelect(nil)
            end, { fontSize = clamp(9.6 * U, 7, 17), sound = "button_click" })
    end
    return perPage
end

-- ---- Plot tap interaction ----

local function handlePlotTap(plot, kind, owner, benches, lang, T, reload)
    if kind == "locked" then
        mgrStatusMsg = T.plotLocked
        mgrStatusIsError = true
        playSound("button_click")
        reload()
        return
    end
    if kind == "selected" then return end
    if kind == "other" and owner then
        mgrSelectedBench = owner
        mgrStatusMsg = string.format(T.plotOccupied, findBenchDisplayName(benches, owner, lang))
        mgrStatusIsError = false
        playSound("button_click")
        reload()
        return
    end
    local sel = mgrSelectedBench
    if not sel and #benches > 0 then
        sel = benches[1].id
        mgrSelectedBench = sel
    end
    if not sel then
        mgrStatusMsg = T.selectFirst
        mgrStatusIsError = true
        playSound("button_click")
        reload()
        return
    end
    local ok, err = CF.moveBench(sel, plot.id)
    if ok then
        mgrStatusMsg = string.format(T.moved, findBenchDisplayName(benches, sel, lang), plot.id)
        mgrStatusIsError = false
        playSound("button_coin")
    else
        mgrStatusMsg = string.format(T.moveFailed, translateError(err, lang))
        mgrStatusIsError = true
        playSound("button_click")
    end
    reload()
end

-- ---- Manager overlay close (tap tail guard + focus release) ----

closeManager = function(shield)
    local hadOverlay = mgrOverlay ~= nil
    releaseControls()
    if mgrOverlay and type(mgrOverlay.removeSelf) == "function" then
        pcall(mgrOverlay.removeSelf, mgrOverlay)
    end
    mgrOverlay = nil
    if hadOverlay then
        tapGuardUntil = max(tapGuardUntil, nowMs() + 450)
        if shield ~= false then spawnMgrShield(mgrLastTouch) end
    end
end

-- ---- Rebuilt native-chrome plot manager modal ----

function CF.openManager(preserveStatus)
    if type(display) ~= "table" then return false end
    if not ModAPI or type(ModAPI.getOverlayLayer) ~= "function" then return false end
    if type(display.newGroup) ~= "function" or type(display.newRect) ~= "function" then return false end
    if not preserveStatus then
        mgrStatusMsg = ""
        mgrStatusIsError = false
    end
    closeManager(false)
    removeMgrShield()
    local okLayer, layer = pcall(ModAPI.getOverlayLayer)
    if not okLayer or not layer then return false end

    local m = getViewportMetrics()
    local U = clamp(min(m.safeW, m.safeH) / 720, 0.62, 1.5)
    local pad = 14 * U
    local portrait = m.safeH > m.safeW * 1.05
    local mw, mh
    if portrait then
        mw = min(m.safeW - pad * 2, 920 * U)
        mh = min(m.safeH - pad * 2, 1320 * U)
    else
        mw = min(m.safeW - pad * 2, 1200 * U)
        mh = min(m.safeH - pad * 2, 700 * U)
    end
    mw = max(240 * U, mw)
    mh = max(220 * U, mh)
    local minX = m.safeLeft + pad
    local maxX = max(minX, m.safeRight - pad - mw)
    local minY = m.safeTop + pad
    local maxY = max(minY, m.safeBottom - pad - mh)
    local mx = clamp(m.safeCx - mw * 0.5, minX, maxX)
    local my = clamp(m.safeCy - mh * 0.5, minY, maxY)
    local cx, cy = mx + mw * 0.5, my + mh * 0.5

    local lang = currentLang()
    local T = STRINGS[lang] or STRINGS.en
    local fTitle = safeFont("russo_one.ttf", native and native.systemFontBold)
    local fBody = safeFont("freemono.ttf", native and native.systemFont)
    local fMono = safeFont("freemono_bold.ttf", native and native.systemFontBold)

    local g = display.newGroup()
    layer:insert(g)
    mgrOverlay = g

    local dim = display.newRect(g, m.centerX, m.centerY, m.viewW + 4, m.viewH + 4)
    dim:setFillColor(0.05, 0.035, 0.02, 0.66)
    dim.isHitTestable = true
    dim:addEventListener("touch", function() return true end)
    dim:addEventListener("tap", function() return true end)

    local hdrH = drawChrome(g, m, U, mx, my, mw, mh, lang, T, fTitle, function()
        closeManager(true)
    end)

    local statusH = 26 * U
    local statusY = my + mh - statusH * 0.5 - 2 * U
    if mgrStatusMsg ~= "" then
        local stCol = GOOD
        if mgrStatusIsError then stCol = BAD end
        addText(g, mgrStatusMsg, cx, statusY, clamp(10.4 * U, 7.5, 19), {
            font = fMono, color = stCol, maxW = mw - 36 * U, m = m,
        })
    else
        addText(g, T.hint, cx, statusY, clamp(10.2 * U, 7.5, 18), {
            font = fBody, color = MUTE, maxW = mw - 36 * U, m = m,
        })
    end

    local bodyX = mx + 12 * U
    local bodyY = my + hdrH + 10 * U
    local bodyW = mw - 24 * U
    local bodyH = mh - hdrH - statusH - 18 * U
    local gap = 10 * U
    local benches = CF.listModdedBenches()

    local function reload()
        CF.openManager(true)
    end

    local function onPlot(plot, kind, owner)
        handlePlotTap(plot, kind, owner, benches, lang, T, reload)
    end

    local function onSelect(b)
        if b and b.id then
            mgrSelectedBench = b.id
            mgrStatusMsg = ""
            mgrStatusIsError = false
        end
        CF.openManager(true)
    end

    if not portrait then
        local leftW = floor((bodyW - gap) * 0.56)
        local rightW = bodyW - gap - leftW
        local lx, rx = bodyX, bodyX + leftW + gap
        local mapH = floor(leftW * 0.5)
        local legendH = 22 * U
        buildPlotMap(g, m, U, fTitle, lang, T, lx, bodyY, leftW, mapH, benches, onPlot)
        local legendY = bodyY + mapH + 6 * U + legendH * 0.5
        buildLegend(g, m, U, fBody, lang, T, lx, legendY, leftW)
        local selY = bodyY + mapH + 6 * U + legendH + 8 * U
        local selH = max(86 * U, bodyY + bodyH - selY)
        buildSelectedCard(g, m, U, fTitle, fBody, lang, T, lx, selY, leftW, selH, benches, reload)

        local statusCardH = 94 * U
        local upgradeCardH = min(190 * U, floor(bodyH * 0.34))
        buildStatusCard(g, m, U, fTitle, fBody, lang, T, rx, bodyY, rightW, statusCardH)
        buildUpgradeCard(g, m, U, fTitle, fBody, lang, T, rx, bodyY + statusCardH + gap, rightW, upgradeCardH)
        local listY = bodyY + statusCardH + upgradeCardH + gap * 2
        local listH = max(96 * U, bodyY + bodyH - listY)
        buildBenchList(g, m, U, fTitle, fBody, lang, T, rx, listY, rightW, listH, benches, onSelect)
        return true
    end

    -- Portrait / tall layout: map stacked above details and bench list.
    local gapP = 12 * U
    local legendH = 22 * U
    local selH = 108 * U
    local statusCardH = 96 * U
    local upgradeCardH = 190 * U
    local mapW = bodyW
    local mapH = floor(mapW * 0.5)
    local minListH = 130 * U
    local fixedH = mapH + legendH + selH + statusCardH + upgradeCardH + gapP * 5 + 12 * U
    if fixedH + minListH > bodyH then
        local cut = fixedH + minListH - bodyH
        mapH = max(110 * U, mapH - cut)
        mapW = min(bodyW, floor(mapH * 2))
        fixedH = mapH + legendH + selH + statusCardH + upgradeCardH + gapP * 5 + 12 * U
        if fixedH + minListH > bodyH then
            upgradeCardH = max(128 * U, upgradeCardH - (fixedH + minListH - bodyH))
        end
    end
    local mapX = bodyX + floor((bodyW - mapW) * 0.5)
    buildPlotMap(g, m, U, fTitle, lang, T, mapX, bodyY, mapW, mapH, benches, onPlot)
    local legendY = bodyY + mapH + 8 * U + legendH * 0.5
    buildLegend(g, m, U, fBody, lang, T, mapX, legendY, mapW)
    local curY = bodyY + mapH + 8 * U + legendH + gapP
    buildSelectedCard(g, m, U, fTitle, fBody, lang, T, bodyX, curY, bodyW, selH, benches, reload)
    curY = curY + selH + gapP
    buildStatusCard(g, m, U, fTitle, fBody, lang, T, bodyX, curY, bodyW, statusCardH)
    curY = curY + statusCardH + gapP
    buildUpgradeCard(g, m, U, fTitle, fBody, lang, T, bodyX, curY, bodyW, upgradeCardH)
    curY = curY + upgradeCardH + gapP
    local listH = max(96 * U, bodyY + bodyH - curY)
    buildBenchList(g, m, U, fTitle, fBody, lang, T, bodyX, curY, bodyW, listH, benches, onSelect)
    return true
end

-- ---- Pure native Camp HUD: no floating buttons or toolbars ----

CF.showCampToolbar = function()
    return true
end

CF.hideCampToolbar = function()
    if ModAPI and type(ModAPI.getOverlayLayer) == "function" then
        local ok, layer = pcall(ModAPI.getOverlayLayer)
        if ok and layer and type(layer.numChildren) == "number" then
            for i = layer.numChildren, 1, -1 do
                local okc, child = pcall(function() return layer[i] end)
                if okc and (type(child) == "table" or type(child) == "userdata") and child.__geigerCampToolbar then
                    pcall(function() child:removeSelf() end)
                end
            end
        end
    end
    return true
end

-- ---- Interface lifecycle: camp active flag, modal counter, post-close guard ----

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

local function bumpModalCount(delta)
    local n = (tonumber(campModalCount) or 0) + delta
    if n < 0 then n = 0 end
    campModalCount = n
end

local function onUiOpened(uid)
    if CAMP_UI_IDS[uid] then
        campScreenActive = true
        CF.showCampToolbar()
        if type(liveCampGraphic) == "table" then
            installBenchTapGuards(liveCampGraphic)
            syncCampZoom(liveCampGraphic, false)
        end
    end
    if CAMP_MODAL_IDS[uid] then
        CF.releaseTouches()
        bumpModalCount(1)
    end
end

local function onUiClosed(uid)
    if CAMP_MODAL_IDS[uid] then
        bumpModalCount(-1)
    end
    if CAMP_UI_IDS[uid] then
        campScreenActive = false
        campModalCount = 0
        CF.releaseTouches()
        CF.hideCampToolbar()
        closeManager(true)
    end
end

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
            if uid then
                onUiOpened(uid)
            end
            return unpack(r)
        end
    end
    if type(iface.close) == "function" then
        local origClose = iface.close
        iface.close = function(selfObj, uiParam, ...)
            local r = { origClose(selfObj, uiParam, ...) }
            local uid = extractUiId(uiParam)
            if uid then
                onUiClosed(uid)
            end
            return unpack(r)
        end
    end
    if type(iface.closeAll) == "function" then
        local origCloseAll = iface.closeAll
        iface.closeAll = function(selfObj, ...)
            campScreenActive = false
            campModalCount = 0
            CF.releaseTouches()
            CF.hideCampToolbar()
            closeManager(true)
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
            else
                if active then
                    active[#active + 1] = entry
                end
            end
        end
        if not active then return spend(camp, params, ...) end

        local view = setmetatable({ benchList = active }, { __index = info })
        local request = setmetatable({ info = view }, { __index = params })
        return spend(camp, request, ...)
    end
    return methods
end

-- ---- Crack and read (safe_bench): free queue slots, no paid-slot tile ----

function CF.raiseSafeQueue(bench)
    if type(bench) ~= "table" or bench.id ~= "safe_bench" then return false end
    bench.craftQueueLimitMax = max(tonumber(bench.craftQueueLimitMax) or 0, CF.SAFE_QUEUE_SLOTS)
    if type(bench.levelList) == "table" then
        for _, step in ipairs(bench.levelList) do
            if type(step) == "table" then
                step.queueCraftLimit = max(tonumber(step.queueCraftLimit) or 0, CF.SAFE_QUEUE_SLOTS)
            end
        end
    end
    return true
end

local function raiseSafeQueueInList(list)
    if type(list) == "table" then
        for _, bench in ipairs(list) do CF.raiseSafeQueue(bench) end
    end
    return list
end

local function raiseLiveSafeQueue()
    local mgr = type(_G.main) == "table" and type(_G.main.camp) == "table" and _G.main.camp.bench or nil
    if type(mgr) ~= "table" or type(mgr.get) ~= "function" then return end
    local ok, bench = pcall(mgr.get, mgr, "safe_bench")
    if ok then CF.raiseSafeQueue(bench) end
end

-- ui_camp_safe keeps its method table in a chunk-local and ships stripped (no upvalue names), so the
-- table is read from the live stack slot while the chunk is calling main.interface:init.
local function findOfferOwner()
    if type(debug) ~= "table" or type(debug.getlocal) ~= "function" then return nil end
    for level = 2, 12 do
        if not debug.getinfo(level, "l") then return nil end
        for slot = 1, 12 do
            local name, value = debug.getlocal(level, slot)
            if name == nil then break end
            if type(value) == "table" and type(rawget(value, "getCollectionOffer")) == "function" then
                return value
            end
        end
    end
    return nil
end

local function loadSafeUiWithoutOffer(loadOriginal)
    local iface = type(_G.main) == "table" and _G.main.interface or nil
    local init = type(iface) == "table" and iface.init or nil
    if type(init) ~= "function" then
        print("[Geiger Camp] safe UI: main.interface.init missing, paid-slot tile left in place")
        return loadOriginal()
    end
    local prevRaw = rawget(iface, "init")
    local owner = nil
    iface.init = function(...)
        owner = owner or findOfferOwner()
        return init(...)
    end
    local ok, res = pcall(loadOriginal)
    rawset(iface, "init", prevRaw)
    if not ok then error(res, 0) end
    if owner then
        owner.getCollectionOffer = function() return nil end
        CF.safeOfferHidden = true
    else
        print("[Geiger Camp] safe UI: offer table not found, paid-slot tile left in place")
    end
    return res
end

-- ---- Module hooks and bootstrapping ----

local function installCampHooks()
    if CF._hooksInstalled or not ModAPI or type(ModAPI.onModule) ~= "function" then
        return
    end
    CF._hooksInstalled = true

    if type(ModAPI.registerAssets) == "function" then
        pcall(ModAPI.registerAssets, "geiger_loot_ui_framework", CF.CAMP_GROUND_ASSETS)
    end

    if type(ModAPI.registerSaveData) == "function" then
        pcall(ModAPI.registerSaveData, "geiger_camp_expansion", {
            default = { tier = 0, benchPlots = {}, manualPlots = {} },
            onSave = function()
                return {
                    tier = state.manualTier,
                    benchPlots = state.benchPlots,
                    manualPlots = state.manualPlots,
                }
            end,
            onLoad = function(loaded)
                if type(loaded) == "table" then
                    local savedTier = loaded.manualTier
                    if savedTier == nil then savedTier = loaded.tier end
                    state.manualTier = normalizeTier(savedTier)
                    if type(loaded.benchPlots) == "table" then
                        state.benchPlots = loaded.benchPlots
                    end
                    if type(loaded.manualPlots) == "table" then
                        state.manualPlots = loaded.manualPlots
                    else
                        state.manualPlots = {}
                    end
                end
                recomputeEffectiveTier()
                if liveCampList then
                    CF.assignBenchCoords(liveCampList)
                end
                if liveCampGraphic then
                    refreshExpandedGround(liveCampGraphic)
                end
            end,
        })
    end

    ModAPI.onModule("lib.camp.method.camp_method", hookCampResourceSpend)
    ModAPI.onModule("lib.camp.obj_list.camp_skin_list", recordSkinList)
    ModAPI.onModule("lib.camp.obj_list.camp_bench_list", raiseSafeQueueInList)
    if type(ModAPI.overrideModule) == "function" then
        ModAPI.overrideModule("lib.interface.player_camp.ui_camp_safe", loadSafeUiWithoutOffer)
    end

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
                    installBenchTapGuards(selfObj)
                    syncCampZoom(selfObj, false)
                end
                return unpack(r)
            end
        end
        return tbl
    end)

    ModAPI.onModule("lib.camp.graphic.graphic_camp_touch", function(tbl)
        if type(tbl) ~= "table" or tbl.__geigerHooked then return tbl end
        tbl.__geigerHooked = true
        local origMove = tbl.campMove
        if type(origMove) == "function" then
            -- _graphic_logic reads campMove when it builds the camp, so this one listener owns every contact.
            tbl.campMove = function(ev)
                local target = type(ev) == "table" and ev.target or nil
                if state.vanillaMode or type(target) ~= "table" then return origMove(ev) end
                return CF.handleCampTouch(target, ev)
            end
        end
        local origVerify = tbl.verifyXY
        if type(origVerify) == "function" then
            tbl.verifyXY = function(params)
                if type(params) ~= "table" or type(params.target) ~= "table" then
                    return origVerify(params)
                end
                local target = params.target
                liveCampGraphic = target
                if state.vanillaMode then
                    return origVerify(params)
                end
                local m = getViewportMetrics()
                local cw = getCellWidth(target)
                local z = tonumber(target.xScale) or CF.getActiveZoom()
                return CF.clampCampXY(params.x, params.y, m.viewW, m.viewH, cw, z, state.tier,
                    maxSideInset(m), bottomBarHeight())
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

    if type(ModAPI.onGameBoot) == "function" then
        ModAPI.onGameBoot(function()
            raiseLiveSafeQueue()
            if type(_G.main) == "table" and type(_G.main.interface) == "table" then
                hookInterfaceLifecycle(_G.main.interface)
            end
            if type(package) == "table" and type(package.loaded) == "table"
                and type(package.loaded["lib.interface.ui_function"]) == "table" then
                hookInterfaceLifecycle(package.loaded["lib.interface.ui_function"])
            end
        end)
    end

    if type(package) == "table" and type(package.loaded) == "table" then
        hookCampResourceSpend(package.loaded["lib.camp.method.camp_method"])
        raiseSafeQueueInList(package.loaded["lib.camp.obj_list.camp_bench_list"])
        if package.loaded["lib.camp.obj_list.camp_skin_list"] then
            recordSkinList(package.loaded["lib.camp.obj_list.camp_skin_list"])
        end
        if package.loaded["lib.camp.obj_list.camp_list"] then
            CF.assignBenchCoords(package.loaded["lib.camp.obj_list.camp_list"])
        end
        if type(package.loaded["lib.interface.ui_function"]) == "table" then
            hookInterfaceLifecycle(package.loaded["lib.interface.ui_function"])
        end
    end
    if type(_G.main) == "table" and type(_G.main.interface) == "table" then
        hookInterfaceLifecycle(_G.main.interface)
    end
end

-- The building blocks of the manager window, shared with ui_kit.lua.
CF.widgets = {
    metrics = getViewportMetrics, safeFont = safeFont, playSound = playSound, addText = addText, drawRect = drawRect, drawImg = drawImg,
    addButton = addButton, drawChrome = drawChrome, own = own, drop = drop, release = releaseControls,
    shield = function() spawnMgrShield(mgrLastTouch) end,
    colors = { ink = INK, cream = CREAM, mute = MUTE, good = GOOD, bad = BAD, leather = LEATHER, panel = PANEL_BG },
}

installCampHooks()
return CF
