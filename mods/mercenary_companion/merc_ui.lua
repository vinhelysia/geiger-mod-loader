-- Mercenary Squad Dossier Window & Draggable Safe-Area HUD Pill
-- Day R Survival 1.920.1.2+ | ModLoader v4.0 ("Forge Core") | Solar2D Lua 5.1

local UI = {}

local floor = math.floor
local ceil = math.ceil
local max = math.max
local min = math.min
local abs = math.abs
local sformat = string.format

-- Module-level UI state & scroll registries (single module-scope wheel listener)
local state = {
    Roster = nil,
    Orders = nil,
    Battle = nil,
    getSave = nil,
    saveNow = nil,
    isOpen = false,
    activeTab = "loadout",
    invFilter = "all",
    rootGroup = nil,
    hudGroup = nil,
    viewportOverride = nil,
    scrollOffsets = {},
    verticalScrollControls = {},
    horizontalScrollControls = {},
    activeCategoryScrollCtrl = nil,
    statusBanner = "",
}

local function clampNum(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function loadVanillaFont(ttfFile, fallback)
    if native and type(native.newFont) == "function" then
        local ok, f = pcall(native.newFont, ttfFile)
        if ok and f then return f end
    end
    return fallback
end

local FONT_TITLE_EN = loadVanillaFont("russo_one.ttf", native and native.systemFontBold or nil)
local FONT_MONO     = loadVanillaFont("freemono_bold.ttf", native and native.systemFontBold or nil)
local FONT_BODY     = loadVanillaFont("freemono.ttf", native and native.systemFont or nil)

local function fontTitle()
    if state.Roster and type(state.Roster.isVietnamese) == "function" and state.Roster.isVietnamese() then
        return FONT_MONO
    end
    return FONT_TITLE_EN
end

-- Single module-scope mousewheel & hotkey listeners (registered once at load, never inside draw/render)
if type(Runtime) == "table" and type(Runtime.addEventListener) == "function" then
    Runtime:addEventListener("mouse", function(ev)
        if not state.isOpen or type(ev) ~= "table" then return false end
        local sy = tonumber(ev.scrollY) or 0
        if abs(sy) <= 0.01 then return false end
        local m = UI.getScreenMetrics()
        local step = (sy > 0 and 1 or -1) * max(40 * m.U, abs(sy) * 0.85)
        local mx, my = tonumber(ev.x), tonumber(ev.y)
        for i = 1, #state.verticalScrollControls do
            local vc = state.verticalScrollControls[i]
            local b = vc and vc.container and vc.container.contentBounds
            if type(b) == "table" and mx and my and mx >= b.xMin and mx <= b.xMax and my >= b.yMin and my <= b.yMax then
                if vc.maxScroll > 0 then
                    vc.scrollBy(step)
                    return true
                end
            end
        end
        return false
    end)

    Runtime:addEventListener("key", function(ev)
        if type(ev) ~= "table" or ev.phase ~= "down" then return false end
        local k = tostring(ev.keyName or "")
        if k == "escape" and state.isOpen then
            UI.closeDossier()
            return true
        elseif k == "y" and state.Roster and state.Roster.isInGameWorld() then
            local mainTbl = _G.main
            local isBattle = mainTbl and mainTbl.cache and mainTbl.cache.get and select(2, pcall(mainTbl.cache.get, mainTbl.cache, "isBattle"))
            if not isBattle then
                UI.toggleDossier()
                return true
            end
        end
        return false
    end)

    Runtime:addEventListener("resize", function()
        if state.isOpen then
            pcall(UI.renderDossier)
        else
            state._lastHudPillSig = nil
            pcall(UI.refreshHudPill, true)
        end
    end)
end

function UI.getScreenMetrics()
    local realSw = max(320, tonumber(display and display.actualContentWidth) or tonumber(display and display.contentWidth) or 1280)
    local realSh = max(240, tonumber(display and display.actualContentHeight) or tonumber(display and display.contentHeight) or 720)
    local sw, sh = realSw, realSh
    local viewLeft = tonumber(display and display.screenOriginX) or 0
    local viewTop = tonumber(display and display.screenOriginY) or 0

    local topIn, leftIn, botIn, rightIn = 0, 0, 0, 0
    if display and type(display.getSafeAreaInsets) == "function" then
        local ok, t, l, b, r = pcall(display.getSafeAreaInsets)
        if ok then
            topIn, leftIn = tonumber(t) or 0, tonumber(l) or 0
            botIn, rightIn = tonumber(b) or 0, tonumber(r) or 0
        end
    end

    local notch = 0
    if type(state.viewportOverride) == "table" then
        sw = min(realSw, max(320, tonumber(state.viewportOverride.sw) or realSw))
        sh = min(realSh, max(240, tonumber(state.viewportOverride.sh) or realSh))
        viewLeft = viewLeft + (realSw - sw) * 0.5
        viewTop = viewTop + (realSh - sh) * 0.5
        notch = tonumber(state.viewportOverride.notch) or 0
        leftIn, rightIn, topIn, botIn = 0, 0, 0, 0
    end

    local safeLeft = viewLeft + max(leftIn, notch)
    local safeRight = viewLeft + sw - max(rightIn, notch)
    local safeTop = viewTop + topIn
    local safeBottom = viewTop + sh - botIn
    local safeW = max(300, safeRight - safeLeft)
    local safeH = max(220, safeBottom - safeTop)
    local U = clampNum(min(safeW, safeH) / 1080.0, 0.48, 1.25)
    local aspect = safeW / max(1, safeH)
    local isShort = (safeH < 460)
    local isNarrow = (safeW < 880)

    return {
        SW = sw, SH = sh, viewLeft = viewLeft, viewTop = viewTop,
        safeLeft = safeLeft, safeRight = safeRight, safeTop = safeTop, safeBottom = safeBottom,
        safeW = safeW, safeH = safeH,
        safeCx = (safeLeft + safeRight) * 0.5, safeCy = (safeTop + safeBottom) * 0.5,
        U = U, aspect = aspect,
        isShort = isShort,
        isNarrow = isNarrow,
        isCompact = (safeW < 1120 * U) or (aspect < 1.38) or isShort,
    }
end

local function newVanillaImage(parent, relPath, cx, cy, iw, ih)
    if type(display) ~= "table" or type(display.newImageRect) ~= "function" then return nil end
    local im = nil
    if system and system.ResourceDirectory then
        local ok, obj = pcall(display.newImageRect, parent, relPath, system.ResourceDirectory, iw, ih)
        if ok and obj then im = obj end
    end
    if not im then
        local ok2, obj2 = pcall(display.newImageRect, parent, relPath, iw, ih)
        if ok2 and obj2 then im = obj2 end
    end
    if im then im.x, im.y = cx, cy end
    return im
end

local assetDirCache = {}

local function newAssetOrFallback(parent, relPath, cx, cy, iw, ih)
    if type(display) ~= "table" then return nil end
    if type(display.newImageRect) == "function" then
        local cached = assetDirCache[relPath]
        if cached == "default" then
            local ok, obj = pcall(display.newImageRect, parent, relPath, iw, ih)
            if ok and obj then obj.x, obj.y = cx, cy; return obj end
        elseif cached == "res" and system and system.ResourceDirectory then
            local okR, objR = pcall(display.newImageRect, parent, relPath, system.ResourceDirectory, iw, ih)
            if okR and objR then objR.x, objR.y = cx, cy; return objR end
        elseif cached == "doc" and system and system.DocumentsDirectory then
            local okD, objD = pcall(display.newImageRect, parent, relPath, system.DocumentsDirectory, iw, ih)
            if okD and objD then objD.x, objD.y = cx, cy; return objD end
        end
        local mapped = type(_G.ModAPI) == "table" and type(_G.ModAPI._assetMap) == "table" and _G.ModAPI._assetMap[relPath] or nil
        if mapped then
            local okM, objM = pcall(display.newImageRect, parent, relPath, iw, ih)
            if okM and objM then assetDirCache[relPath] = "default"; objM.x, objM.y = cx, cy; return objM end
        end
        if system and system.ResourceDirectory then
            local okR, objR = pcall(display.newImageRect, parent, relPath, system.ResourceDirectory, iw, ih)
            if okR and objR then assetDirCache[relPath] = "res"; objR.x, objR.y = cx, cy; return objR end
        end
        if system and system.DocumentsDirectory then
            local okD, objD = pcall(display.newImageRect, parent, relPath, system.DocumentsDirectory, iw, ih)
            if okD and objD then assetDirCache[relPath] = "doc"; objD.x, objD.y = cx, cy; return objD end
        end
        local ok, obj = pcall(display.newImageRect, parent, relPath, iw, ih)
        if ok and obj then assetDirCache[relPath] = "default"; obj.x, obj.y = cx, cy; return obj end
    end
    if type(display.newRect) == "function" then
        local chip = display.newRect(parent, cx, cy, max(8, iw - 6), max(8, ih - 6))
        chip:setFillColor(0.28, 0.22, 0.14, 0.85)
        return chip
    end
    return nil
end

-- Authentic vanilla Day R circular battle puck medallion (unit_bg + vanilla unit_icon + unit_glass)
local function drawVanillaUnitPuck(parent, cx, cy, sz, portraitPath)
    local puck = newVanillaImage(parent, "image/battle/unit_bg/unit_bg.png", cx, cy, sz, sz)
    if not puck and type(display.newCircle) == "function" then
        puck = display.newCircle(parent, cx, cy, sz * 0.48)
        puck:setFillColor(0.14, 0.12, 0.10, 0.96)
    end
    local face = newAssetOrFallback(parent, portraitPath, cx, cy - sz * 0.01, sz * 0.78, sz * 0.78)
    local glass = newVanillaImage(parent, "image/battle/unit_bg/unit_glass.png", cx, cy, sz * 0.92, sz * 0.92)
    if glass then glass.alpha = 0.22 end
    return puck, face
end

local function drawVanillaLeatherSheet(parent, cx, cy, sw, sh, U)
    local paper = newVanillaImage(parent, "image/texture/bg_paper.jpg", cx, cy, sw, sh)
    if paper then
        paper:setFillColor(1.0, 0.9, 0.8, 1)
    else
        paper = display.newRect(parent, cx, cy, sw, sh)
        paper:setFillColor(0.76, 0.63, 0.47, 1)
    end
    paper:addEventListener("touch", function() return true end)

    local edgeT = clampNum(12 * U, 8, 15)
    local topE = newVanillaImage(parent, "image/texture/edge_leather.png", cx, cy - sh * 0.5 + edgeT * 0.5, sw, edgeT)
    if topE then topE.yScale = -1 end
    newVanillaImage(parent, "image/texture/edge_leather.png", cx, cy + sh * 0.5 - edgeT * 0.5, sw, edgeT)
    local leftE = newVanillaImage(parent, "image/texture/edge_leather.png", cx - sw * 0.5 + edgeT * 0.5, cy, sh, edgeT)
    if leftE then leftE.rotation = 90 end
    local rightE = newVanillaImage(parent, "image/texture/edge_leather.png", cx + sw * 0.5 - edgeT * 0.5, cy, sh, edgeT)
    if rightE then rightE.rotation = -90 end

    local cSz = clampNum(38 * U, 24, 46)
    local corners = { { -1, -1, 0 }, { 1, -1, 90 }, { 1, 1, 180 }, { -1, 1, -90 } }
    for i = 1, 4 do
        local c = corners[i]
        local ci = newVanillaImage(parent, "image/interface/leather_corner.png",
            cx + c[1] * (sw * 0.5 - cSz * 0.42), cy + c[2] * (sh * 0.5 - cSz * 0.42), cSz, cSz)
        if ci then ci.rotation = c[3] end
    end
    return paper
end

local BUTTON_STYLES = {
    green       = { path = "image/interface/buttons/button_gray2.png", tint = { 0.745, 0.749, 0.341, 1 }, ink = { 0.10, 0.08, 0.04 } },
    beige       = { path = "image/interface/buttons/button_gray2.png", tint = { 1.000, 0.820, 0.557, 1 }, ink = { 0.11, 0.08, 0.04 } },
    dark        = { path = "image/interface/buttons/button_gray2.png", tint = { 0.300, 0.240, 0.180, 1 }, ink = { 0.96, 0.90, 0.76 } },
    crimson     = { path = "image/interface/buttons/button_gray2.png", tint = { 0.720, 0.280, 0.240, 1 }, ink = { 1.00, 0.94, 0.86 } },
    actionGreen = { path = "image/interface/buttons/button1_green.png", tint = { 1, 1, 1, 1 },            ink = { 0.96, 0.94, 0.82 } },
}

local function addVanillaButton(parent, bx, by, bw, bh, lbl, styleKey, fn, fsize, scrollCtrl, U)
    local st = BUTTON_STYLES[styleKey] or BUTTON_STYLES.beige
    local baseTint = st.tint
    local btnImg = newVanillaImage(parent, st.path, bx, by, bw, bh)
    if not btnImg then
        btnImg = display.newRoundedRect(parent, bx, by, bw, bh, max(4, floor(6 * U)))
    end
    btnImg:setFillColor(baseTint[1], baseTint[2], baseTint[3], baseTint[4])

    local labelStr = tostring(lbl or "")
    local adjSize = fsize or clampNum(floor(bh * 0.38), 10, 17)
    if #labelStr * adjSize * 0.56 > (bw - 12 * U) then
        adjSize = max(8.5, floor((bw - 12 * U) / max(1, #labelStr * 0.56)))
    end
    local txt = display.newText({
        parent = parent,
        text = labelStr,
        x = bx,
        y = by,
        font = fontTitle(),
        fontSize = adjSize,
    })
    txt:setFillColor(st.ink[1], st.ink[2], st.ink[3])

    local dragThresh = 9 * U
    local pressing = false
    btnImg:addEventListener("touch", function(ev)
        local phase = ev.phase
        if phase == "began" then
            pressing = true
            btnImg:setFillColor(baseTint[1] * 0.78, baseTint[2] * 0.76, baseTint[3] * 0.70, 1)
            local stg = display.getCurrentStage()
            if stg and stg.setFocus then stg:setFocus(btnImg, ev.id) end
            return true
        elseif pressing then
            if phase == "moved" then
                local moveDelta = (scrollCtrl and scrollCtrl.axis == "x")
                    and abs((ev.x or 0) - (ev.xStart or ev.x or 0))
                    or abs((ev.y or 0) - (ev.yStart or ev.y or 0))
                if scrollCtrl and moveDelta > dragThresh then
                    pressing = false
                    btnImg:setFillColor(baseTint[1], baseTint[2], baseTint[3], baseTint[4])
                    local stg = display.getCurrentStage()
                    if stg and stg.setFocus then stg:setFocus(nil, ev.id) end
                    if type(scrollCtrl.handOffTouch) == "function" then
                        scrollCtrl.handOffTouch(ev)
                    end
                    return true
                end
            elseif phase == "ended" or phase == "cancelled" then
                pressing = false
                btnImg:setFillColor(baseTint[1], baseTint[2], baseTint[3], baseTint[4])
                local stg = display.getCurrentStage()
                if stg and stg.setFocus then stg:setFocus(nil, ev.id) end
                if phase == "ended" and type(fn) == "function" then
                    local okB = true
                    local bnd = btnImg.contentBounds
                    if type(bnd) == "table" and ev.x and ev.y then
                        okB = (ev.x >= bnd.xMin - 6 and ev.x <= bnd.xMax + 6 and ev.y >= bnd.yMin - 6 and ev.y <= bnd.yMax + 6)
                    end
                    if okB then fn() end
                end
                return true
            end
        end
        return true
    end)
    return btnImg, txt
end

-- Creates a clipped vertical scroll container with drag + draggable gold scrollbar
local function createVerticalScrollBox(parent, key, cx, cy, w, h, contentH, U)
    local okC, cont = pcall(display.newContainer, parent, w, h)
    if not okC or not cont then
        cont = display.newGroup()
        parent:insert(cont)
    end
    cont.x, cont.y = cx, cy

    local hitBg = display.newRect(cont, 0, 0, w, h)
    hitBg:setFillColor(0, 0, 0, 0.01)

    local inner = display.newGroup()
    cont:insert(inner)

    local maxScroll = max(0, contentH - h)
    local curOff = clampNum(tonumber(state.scrollOffsets[key]) or 0, 0, maxScroll)
    state.scrollOffsets[key] = curOff
    inner.y = -h * 0.5 - curOff

    local barW = max(6, floor(8 * U))
    local barX = w * 0.5 - barW * 0.5 - 2
    local trackH = h - 8 * U
    local trackBg = display.newRoundedRect(cont, barX, 0, barW, trackH, barW * 0.5)
    trackBg:setFillColor(0.14, 0.10, 0.06, maxScroll > 0 and 0.65 or 0.18)

    local thumbH = maxScroll > 0 and clampNum(floor(trackH * (h / max(1, contentH))), 24 * U, trackH) or trackH
    local thumbRect = display.newRoundedRect(cont, barX, 0, barW, thumbH, barW * 0.5)
    thumbRect:setFillColor(0.86, 0.68, 0.28, maxScroll > 0 and 0.92 or 0.22)

    local function syncThumb()
        if maxScroll <= 0 then
            thumbRect.y = 0
        else
            local ratio = curOff / maxScroll
            thumbRect.y = -trackH * 0.5 + thumbH * 0.5 + ratio * (trackH - thumbH)
        end
    end
    syncThumb()

    local ctrl = {
        axis = "y",
        container = cont,
        group = inner,
        width = w,
        height = h,
        maxScroll = maxScroll,
    }

    function ctrl.setScroll(newVal)
        curOff = clampNum(newVal, 0, maxScroll)
        state.scrollOffsets[key] = curOff
        inner.y = -h * 0.5 - curOff
        syncThumb()
    end

    function ctrl.scrollBy(delta)
        ctrl.setScroll(curOff - delta)
    end

    local dragStartOff = 0
    local dragStartY = 0
    local dragging = false

    local function onDragTouch(ev)
        if maxScroll <= 0 then return true end
        if ev.phase == "began" then
            dragging = true
            dragStartY = ev.y or 0
            dragStartOff = curOff
            local stg = display.getCurrentStage()
            if stg and stg.setFocus then stg:setFocus(hitBg, ev.id) end
            return true
        elseif dragging then
            if ev.phase == "moved" then
                ctrl.setScroll(dragStartOff - ((ev.y or dragStartY) - dragStartY))
                return true
            elseif ev.phase == "ended" or ev.phase == "cancelled" then
                dragging = false
                local stg = display.getCurrentStage()
                if stg and stg.setFocus then stg:setFocus(nil, ev.id) end
                return true
            end
        end
        return true
    end

    hitBg:addEventListener("touch", onDragTouch)
    function ctrl.handOffTouch(ev)
        dragging = true
        dragStartY = ev.y or 0
        dragStartOff = curOff
        local stg = display.getCurrentStage()
        if stg and stg.setFocus then stg:setFocus(hitBg, ev.id) end
    end

    function ctrl.bringScrollbarToFront()
        if trackBg.toFront then trackBg:toFront() end
        if thumbRect.toFront then thumbRect:toFront() end
    end

    state.verticalScrollControls[#state.verticalScrollControls + 1] = ctrl
    return ctrl
end

-- High-impact Day R item slot card (74-84% icon fill + top ribbon + bottom contrast strip)
local function drawItemSlotCard(parent, sx, sy, cellW, cellH, spec, scrollCtrl, U)
    local rank = clampNum(floor(tonumber(spec.rank) or 1), 1, 5)
    local rarPath = "image/interface/item_rarity/slot_bg_ragged_r" .. tostring(rank) .. ".png"
    local bg = newVanillaImage(parent, rarPath, sx, sy, cellW, cellH)
    if not bg then
        bg = newVanillaImage(parent, "image/interface/bg/slot_bg_ragged.png", sx, sy, cellW, cellH)
    end
    if not bg then
        bg = display.newRoundedRect(parent, sx, sy, cellW, cellH, 6 * U)
        bg:setFillColor(0.22, 0.17, 0.12, 0.94)
    end

    if spec.iconPath then
        local icSz = floor(min(cellW * 0.80, cellH * 0.70))
        newAssetOrFallback(parent, spec.iconPath, sx, sy - cellH * 0.02, icSz, icSz)
    end

    if spec.topTag and spec.topTag ~= "" then
        local ppW = cellW * 0.92
        local plateH = max(16, floor(cellH * 0.175))
        local py = sy - cellH * 0.5 + plateH * 0.54
        local plate = newVanillaImage(parent, "image/interface/price_plate.png", sx, py, ppW, plateH)
        if not plate then
            plate = display.newRect(parent, sx, py, ppW, plateH)
        end
        local tc = spec.topTint or { 1.0, 0.902, 0.706, 0.96 }
        plate:setFillColor(tc[1], tc[2], tc[3], tc[4] or 0.96)
        local ink = spec.topInk or { 0.095, 0.13, 0.057 }
        local tagTxt = display.newText({
            parent = parent,
            text = tostring(spec.topTag),
            x = sx,
            y = py,
            font = FONT_MONO,
            fontSize = clampNum(floor(plateH * 0.58), 8.5, 13),
        })
        tagTxt:setFillColor(ink[1], ink[2], ink[3])
    end

    local fStripH = max(20, floor(cellH * 0.22))
    local fy = sy + cellH * 0.5 - fStripH * 0.5
    local strip = display.newRect(parent, sx, fy, cellW - 4, fStripH)
    strip:setFillColor(0.09, 0.06, 0.03, 0.86)

    local nameMaxW = spec.badgeText and (cellW * 0.58) or (cellW * 0.90)
    local nmStr = tostring(spec.title or "")
    local nmFontSz = clampNum(floor(cellH * 0.082), 9, 14)
    if #nmStr * nmFontSz * 0.56 > nameMaxW then
        nmStr = string.sub(nmStr, 1, max(5, floor(nameMaxW / (nmFontSz * 0.56)))) .. ".."
    end
    local nmTxt = display.newText({
        parent = parent,
        text = nmStr,
        x = spec.badgeText and (sx - cellW * 0.17) or sx,
        y = fy,
        font = fontTitle(),
        fontSize = nmFontSz,
    })
    nmTxt:setFillColor(0.96, 0.92, 0.82)

    if spec.badgeText then
        local qW = max(28, floor(cellW * 0.34))
        local qx = sx + cellW * 0.5 - qW * 0.5 - 4
        local pill = display.newRoundedRect(parent, qx, fy, qW, fStripH - 4, 4)
        pill:setFillColor(0.86, 0.64, 0.24, 0.96)
        local qt = display.newText({
            parent = parent,
            text = tostring(spec.badgeText),
            x = qx,
            y = fy,
            font = FONT_MONO,
            fontSize = clampNum(floor(fStripH * 0.54), 8.5, 12.5),
        })
        qt:setFillColor(0.10, 0.07, 0.03)
    end

    if type(spec.onTap) == "function" then
        local pressing = false
        local dragThresh = 9 * U
        bg:addEventListener("touch", function(ev)
            if ev.phase == "began" then
                pressing = true
                bg.alpha = 0.78
                local stg = display.getCurrentStage()
                if stg and stg.setFocus then stg:setFocus(bg, ev.id) end
                return true
            elseif pressing then
                if ev.phase == "moved" and scrollCtrl then
                    local dy = abs((ev.y or 0) - (ev.yStart or ev.y or 0))
                    if dy > dragThresh then
                        pressing = false
                        bg.alpha = 1.0
                        local stg = display.getCurrentStage()
                        if stg and stg.setFocus then stg:setFocus(nil, ev.id) end
                        if scrollCtrl.handOffTouch then scrollCtrl.handOffTouch(ev) end
                        return true
                    end
                elseif ev.phase == "ended" or ev.phase == "cancelled" then
                    pressing = false
                    bg.alpha = 1.0
                    local stg = display.getCurrentStage()
                    if stg and stg.setFocus then stg:setFocus(nil, ev.id) end
                    if ev.phase == "ended" then spec.onTap() end
                    return true
                end
            end
            return true
        end)
    end
end

local function setBanner(msg)
    state.statusBanner = tostring(msg or "")
    local saveTbl = state.getSave and state.getSave() or nil
    if type(saveTbl) == "table" and state.statusBanner ~= "" then
        saveTbl.lastToast = state.statusBanner
    end
    if state.saveNow then pcall(state.saveNow) end
    if state.isOpen then
        UI.renderDossier()
    end
    UI.refreshHudPill()
end

-- ============================================================================
-- Tab 1: Loadout, Paperdoll, Pouches & Hero Inventory Transfer Grid
-- ============================================================================

local function drawLoadoutTab(bodyGrp, bx, by, bw, bh, m, op, saveTbl)
    local Roster = state.Roster
    local Orders = state.Orders
    local U = m.U

    if not op then
        if Roster.hasUnpaidCompanyFine(saveTbl) then
            local cf = saveTbl.companyFine
            local settlement = Roster.detectCurrentSettlement(saveTbl)
            local fineCur, fineAmt, fineCaps = Roster.getPayableFineQuote(saveTbl, settlement)
            local boxW = min(bw * 0.94, max(380, 760 * U))
            local boxH = min(bh - 8 * U, max(168, 290 * U))
            local cBox = display.newRoundedRect(bodyGrp, bx, by, boxW, boxH, 10 * U)
            cBox:setFillColor(0.22, 0.08, 0.07, 0.94)
            cBox.strokeWidth = 2
            cBox:setStrokeColor(0.92, 0.32, 0.26, 0.95)

            local hdr = display.newText({
                parent = bodyGrp,
                text = Roster.tr("PMC COMPANY BLACKLIST — OPERATOR KILLED IN ACTION", "ĐÌNH CHỈ HỢP ĐỒNG PMC — ĐỒNG ĐỘI ĐÃ TỬ TRẬN"),
                x = bx, y = by - boxH * 0.35, width = boxW - 24 * U, align = "center",
                font = fontTitle(), fontSize = clampNum(floor(boxH * 0.075), 10.5, 19),
            })
            hdr:setFillColor(1.0, 0.46, 0.40)

            local kiaLine = display.newText({
                parent = bodyGrp,
                text = sformat(
                    Roster.tr("Fallen Contractor: %s (Lv.%d)  •  %d equipped gear stack(s) permanently lost on the battlefield (cannot be looted).",
                              "PMC tử trận: %s (Cấp %d)  •  Mất vĩnh viễn %d trang bị mang theo trên chiến trường (không thể nhặt lại)."),
                    tostring(cf.lastKiaCallsign ~= "" and cf.lastKiaCallsign or "PMC"),
                    tonumber(cf.lastKiaLevel) or 1,
                    tonumber(cf.lostStacks) or 0),
                x = bx, y = by - boxH * 0.11, width = boxW - 28 * U, align = "center",
                font = FONT_BODY, fontSize = clampNum(floor(boxH * 0.056), 8.5, 14),
            })
            kiaLine:setFillColor(0.96, 0.90, 0.80)

            local finePrompt = settlement
                and sformat(Roster.tr("Mandatory Company Casualty Fine due at %s: %d %s  (or %d Caps)",
                                      "Tiền Phạt Tử Trận bắt buộc nộp tại %s: %d %s  (hoặc %d Nắp Chai)"),
                    Roster.tr(settlement.nameEn, settlement.nameVi), fineAmt, Roster.resolveItemName(fineCur), fineCaps)
                or sformat(Roster.tr("Mandatory Company Casualty Fine: %d %s (or %d Caps) — Enter any Settlement or enable Field Radio to pay!",
                                     "Tiền Phạt Tử Trận: %d %s (hoặc %d Nắp Chai) — Hãy vào Khu Định Cư hoặc bật Bộ Đàm để nộp phạt!"),
                    fineAmt, Roster.resolveItemName(fineCur), fineCaps)
            local fineTxt = display.newText({
                parent = bodyGrp,
                text = finePrompt,
                x = bx, y = by + boxH * 0.12, width = boxW - 28 * U, align = "center",
                font = FONT_MONO, fontSize = clampNum(floor(boxH * 0.052), 8, 13.5),
            })
            fineTxt:setFillColor(1.0, 0.84, 0.44)

            local bW = min(floor((boxW - 34 * U) * 0.46), clampNum(floor(196 * U), 124, 224))
            local bH = clampNum(floor(boxH * 0.165), 26, 44)
            local bY = by + boxH * 0.34
            if settlement then
                addVanillaButton(bodyGrp, bx - bW * 0.54, bY, bW, bH,
                    sformat(Roster.tr("PAY %d %s", "NỘP %d %s"), fineAmt, Roster.resolveItemName(fineCur)),
                    "crimson", function()
                        local okP, msgP = Roster.payCompanyFine(saveTbl, false)
                        if okP then state.activeTab = "roster" end
                        setBanner(msgP)
                    end, clampNum(floor(bH * 0.34), 8.5, 13.5), nil, U)

                addVanillaButton(bodyGrp, bx + bW * 0.54, bY, bW, bH,
                    sformat(Roster.tr("PAY %d CAPS", "NỘP %d NẮP CHAI"), fineCaps),
                    "beige", function()
                        local okP, msgP = Roster.payCompanyFine(saveTbl, true)
                        if okP then state.activeTab = "roster" end
                        setBanner(msgP)
                    end, clampNum(floor(bH * 0.34), 8.5, 13.5), nil, U)
            else
                addVanillaButton(bodyGrp, bx, bY, min(boxW - 28 * U, bW * 1.45), bH,
                    Roster.tr("OPEN SYNDICATE ROSTER / FINE", "XEM HỒ SƠ NỢ PHẠT CÔNG TY"),
                    "crimson", function()
                        state.activeTab = "roster"
                        UI.renderDossier()
                    end, clampNum(floor(bH * 0.34), 9, 14), nil, U)
            end
            return
        end

        local msg = display.newText({
            parent = bodyGrp,
            text = Roster.tr("No active PMC contracted yet. Open the ROSTER / HIRE tab to hire your first company operator!", "Chưa ký hợp đồng với PMC nào. Hãy mở mục CHIÊU MỘ để thuê chiến binh đầu tiên từ Công Ty!"),
            x = bx, y = by - 20 * U, width = bw * 0.78, align = "center",
            font = fontTitle(), fontSize = clampNum(floor(18 * U), 11, 20),
        })
        msg:setFillColor(0.20, 0.14, 0.08)
        local goBtnH = clampNum(floor(46 * U), 32, 48)
        addVanillaButton(bodyGrp, bx, by + 34 * U, min(bw * 0.65, 240 * U), goBtnH,
            Roster.tr("GO TO ROSTER & HIRE", "MỞ CHIÊU MỘ PMC"), "green", function()
                state.activeTab = "roster"
                UI.renderDossier()
            end, clampNum(floor(14.5 * U), 10, 16), nil, U)
        return
    end

    local leftX = bx - bw * 0.5
    local topY = by - bh * 0.5
    local col1W = floor(bw * (m.isCompact and 0.31 or 0.27))
    local col2W = floor(bw * (m.isCompact and 0.33 or 0.33))
    local col3W = bw - col1W - col2W - floor(16 * U)

    -- Column 1: Operator Identity, Stats & Quick Actions (Scrollable on compact/short mobile screens!)
    local c1Cx = leftX + col1W * 0.5
    local card1 = display.newRoundedRect(bodyGrp, c1Cx, by, col1W, bh, 8 * U)
    card1:setFillColor(0.16, 0.12, 0.08, 0.88)

    local roleSpec = Roster.ROLES[op.role] or Roster.ROLES.breacher
    local stats = Roster.computeCombatStats(op)
    local portSz = clampNum(floor(min(col1W * 0.42, bh * 0.20)), 44, 106)
    local btnH = clampNum(floor(28 * U), 21, 33)
    local lineStep = clampNum(floor(13.8 * U), 10, 15.5)
    local minCol1H = portSz + 18 * U + lineStep * 8.4 + btnH * 4.45 + 12 * U
    local c1ContentH = max(bh, ceil(minCol1H))
    local c1Scroll = createVerticalScrollBox(bodyGrp, "merc_col1_scroll", c1Cx, by, col1W, bh, c1ContentH, U)
    local c1Grp = c1Scroll.group

    local portY = portSz * 0.5 + 8 * U
    local portPath = Roster.resolveOperatorPortrait(op)
    local pBack = display.newRect(c1Grp, 0, portY, portSz, portSz)
    pBack:setFillColor(0.08, 0.06, 0.04, 0.95)
    drawVanillaUnitPuck(c1Grp, 0, portY, portSz - 4, portPath)
    local pBorder = newVanillaImage(c1Grp, "image/interface/npc_border.png", 0, portY, portSz + 8 * U, portSz + 8 * U)
    local tapTarget = pBorder or pBack
    if tapTarget and tapTarget.addEventListener then
        tapTarget:addEventListener("touch", function(ev)
            if ev.phase == "ended" then
                local lbl = Roster.cycleOperatorIconVariant(op)
                setBanner(lbl)
            end
            return true
        end)
    end

    local c1TextW = col1W - 14 * U
    local curY = portY + portSz * 0.5 + 11 * U
    local nmTxt = display.newText({
        parent = c1Grp,
        text = sformat("%s • Lv.%d", op.callsign, op.level),
        x = 0, y = curY, width = c1TextW, align = "center",
        font = fontTitle(), fontSize = clampNum(floor(15 * U), 10, 17.5),
    })
    nmTxt:setFillColor(1.0, 0.92, 0.74)

    curY = curY + lineStep * 1.12
    local rlTxt = display.newText({
        parent = c1Grp,
        text = Roster.tr(roleSpec.titleEn, roleSpec.titleVi),
        x = 0, y = curY, width = c1TextW, align = "center",
        font = FONT_MONO, fontSize = clampNum(floor(10.8 * U), 8, 12.5),
    })
    rlTxt:setFillColor(0.76, 0.90, 0.55)

    curY = curY + lineStep * 1.08
    local statusLine = op.isWounded and Roster.tr("STATUS: CRITICALLY WOUNDED", "TRẠNG THÁI: TRỌNG THƯƠNG")
        or (Orders.isDispatchedAway(op) and sformat("%s (%s)", Roster.tr("DISPATCHED", "ĐANG ĐI NHIỆM VỤ"), Orders.formatDuration(Orders.getOrderRemainingSec(Roster, op)))
        or Roster.tr("STATUS: COMBAT READY", "TRẠNG THÁI: SẴN SÀNG"))
    local stTxt = display.newText({
        parent = c1Grp, text = statusLine, x = 0, y = curY, width = c1TextW, align = "center",
        font = FONT_MONO, fontSize = clampNum(floor(9.8 * U), 7.5, 11.5),
    })
    if op.isWounded then stTxt:setFillColor(1.0, 0.38, 0.34) else stTxt:setFillColor(0.92, 0.84, 0.65) end

    local _, estFineAmt, _, estFineCaps = Roster.computeKiaCompanyFine(op)
    local statLines = {
        sformat("HP: %d/%d  |  ARM: %d/%d", stats.hp, stats.hpMax, stats.armor, stats.armorMax),
        sformat("AP: %d (+%d, max %d) | SPD: %d", stats.apStart, stats.apRegen, stats.apMax, stats.speed),
        sformat("%s: +%dkg | %s: %d%%", Roster.tr("LOAD", "TẢI"), floor(stats.workloadGrams / 1000), Roster.tr("FOOD", "NO"), op.ration),
        sformat("XP: %d/%d | KILLS: %d", op.xp, Roster.xpRequiredForNext(op.level), op.kills),
        sformat(Roster.tr("KIA FINE: %d (%d Caps)", "PHẠT KIA: %d (%d Caps)"), estFineAmt, estFineCaps),
    }
    for i = 1, #statLines do
        curY = curY + lineStep
        local sl = display.newText({
            parent = c1Grp, text = statLines[i], x = 0, y = curY, width = c1TextW, align = "center",
            font = FONT_MONO, fontSize = clampNum(floor(9.5 * U), 7.5, 11),
        })
        if i == #statLines then
            sl:setFillColor(1.0, 0.56, 0.44)
        else
            sl:setFillColor(0.90, 0.86, 0.78)
        end
    end

    -- Quick Action Buttons anchored cleanly at bottom of Col 1 (never overlapping stats!)
    local halfW = floor((col1W - 18 * U) * 0.5)
    local bStartTop = max(curY + lineStep * 0.75 + btnH * 0.5, c1ContentH - btnH * 3.80)
    local bGap = btnH * 1.08
    local bRow0Y = bStartTop
    local bRow1Y = bStartTop + bGap
    local bRow2Y = bStartTop + bGap * 2
    local bRow3Y = bStartTop + bGap * 3

    addVanillaButton(c1Grp, 0, bRow0Y, col1W - 14 * U, btnH,
        Roster.getOperatorIconModeLabel(op), (tonumber(op.iconMode) or 0) == 0 and "beige" or "green", function()
            local lbl = Roster.cycleOperatorIconVariant(op)
            setBanner(lbl)
        end, clampNum(floor(10 * U), 8, 12), c1Scroll, U)

    local modeLbl = (op.controlMode == "ai")
        and Roster.tr("MODE: TACTICAL AI", "CHẾ ĐỘ: AI TỰ ĐÁNH")
        or Roster.tr("MODE: PLAYER CMD", "CHẾ ĐỘ: TỰ ĐIỀU KHIỂN")
    addVanillaButton(c1Grp, 0, bRow1Y, col1W - 14 * U, btnH, modeLbl,
        (op.controlMode == "ai") and "beige" or "green", function()
            op.controlMode = (op.controlMode == "ai") and "direct" or "ai"
            setBanner(op.controlMode == "ai"
                and Roster.tr("Switched to Autonomous Tactical AI", "Đã chuyển sang AI Chiến Thuật Tự Động")
                or Roster.tr("Switched to Direct Player Turn Control", "Đã chuyển sang Người Chơi Trực Tiếp Điều Khiển"))
        end, clampNum(floor(11 * U), 8.5, 13), c1Scroll, U)

    addVanillaButton(c1Grp, -halfW * 0.5 - 2 * U, bRow2Y, halfW, btnH,
        Roster.tr("HEAL", "CHỮA THƯƠNG"), "green", function()
            local _, m2 = Roster.healOperator(op)
            setBanner(m2)
        end, clampNum(floor(10.5 * U), 8, 13), c1Scroll, U)

    addVanillaButton(c1Grp, halfW * 0.5 + 2 * U, bRow2Y, halfW, btnH,
        Roster.tr("FEED", "CHO ĂN"), "beige", function()
            local _, m2 = Roster.feedOperator(op)
            setBanner(m2)
        end, clampNum(floor(10.5 * U), 8, 13), c1Scroll, U)

    addVanillaButton(c1Grp, -halfW * 0.5 - 2 * U, bRow3Y, halfW, btnH,
        Roster.tr("+AMMO", "NẠP ĐẠN"), "green", function()
            local _, m2 = Roster.topUpMatchedAmmo(op, 60)
            setBanner(m2)
        end, clampNum(floor(10.5 * U), 8, 13), c1Scroll, U)

    addVanillaButton(c1Grp, halfW * 0.5 + 2 * U, bRow3Y, halfW, btnH,
        Roster.tr("UNLOAD ALL", "THU HỒI ĐỒ"), "crimson", function()
            local cnt = Roster.recallAllOperatorGear(op)
            setBanner(sformat(Roster.tr("Returned %d equipped stacks to Hero", "Đã trả %d nhóm trang bị về Túi"), cnt))
        end, clampNum(floor(10 * U), 8, 12.5), c1Scroll, U)
    c1Scroll.bringScrollbarToFront()

    -- Column 2: Equipped Armor, Weapon Belt & Ammo/Med Pouches (Scrollable)
    local c2Cx = leftX + col1W + 8 * U + col2W * 0.5
    local eqCards = {}

    if type(op.armorSlot) == "table" and type(op.armorSlot.id) == "string" then
        local cond = max(0, floor(100 - (tonumber(op.armorSlot.dep) or 0)))
        eqCards[#eqCards + 1] = {
            title = Roster.resolveItemName(op.armorSlot.id),
            iconPath = Roster.resolveItemImagePath(op.armorSlot.id),
            rank = (Roster.resolveItemObj(op.armorSlot.id) or {}).rank or 3,
            topTag = Roster.tr("ARMOR • TAP UNEQUIP", "GIÁP • CHẠM ĐỂ THÁO"),
            topTint = { 0.631, 0.867, 0.380, 0.96 },
            badgeText = sformat("%d%%", cond),
            onTap = function()
                Roster.unequipArmorToHero(op)
                setBanner(Roster.tr("Unequipped armor to Hero", "Đã tháo giáp trả về Túi"))
            end,
        }
    else
        eqCards[#eqCards + 1] = {
            title = Roster.tr("Empty Armor Slot", "Ô Giáp Trống"),
            iconPath = "image/interface/icon/icon_armor.png",
            rank = 1,
            topTag = Roster.tr("BODY ARMOR", "ÁO GIÁP"),
            badgeText = "--",
        }
    end

    local maxW = Roster.maxWeaponSlots()
    for s = 1, maxW do
        local ws = op.weaponSlots[s]
        if type(ws) == "table" and type(ws.id) == "string" then
            local cond = max(0, floor(100 - (tonumber(ws.dep) or 0)))
            local wObj = Roster.resolveItemObj(ws.id)
            local ammoId = type(wObj) == "table" and type(wObj.ammo) == "table" and wObj.ammo[1] or nil
            local rounds = ammoId and Roster.getAmmoCountInPouch(op, ammoId) or nil
            eqCards[#eqCards + 1] = {
                title = Roster.resolveItemName(ws.id),
                iconPath = Roster.resolveItemImagePath(ws.id),
                rank = (wObj and tonumber(wObj.rank)) or 3,
                topTag = rounds and sformat("W%d • %d RDS", s, rounds) or sformat("W%d • MELEE/AUX", s),
                topTint = (rounds == 0) and { 0.58, 0, 0, 0.96 } or { 0.631, 0.867, 0.380, 0.96 },
                topInk = (rounds == 0) and { 1.0, 0.90, 0.78 } or nil,
                badgeText = sformat("%d%%", cond),
                onTap = function()
                    Roster.unequipWeaponToHero(op, s)
                    setBanner(sformat(Roster.tr("Unequipped Weapon Slot %d", "Đã tháo Vũ khí Ô %d"), s))
                end,
            }
        else
            eqCards[#eqCards + 1] = {
                title = sformat(Roster.tr("Weapon Slot %d", "Ô Vũ Khí %d"), s),
                iconPath = "image/interface/icon/icon_fight.png",
                rank = 1,
                topTag = Roster.tr("EMPTY BELT", "TRỐNG"),
                badgeText = "--",
            }
        end
    end

    for i = 1, #op.ammoPouch do
        local row = op.ammoPouch[i]
        local idxCapture = i
        eqCards[#eqCards + 1] = {
            title = Roster.resolveItemName(row.id),
            iconPath = Roster.resolveItemImagePath(row.id),
            rank = (Roster.resolveItemObj(row.id) or {}).rank or 2,
            topTag = Roster.tr("AMMO POUCH", "TÚI ĐẠN"),
            badgeText = "x" .. tostring(row.qty),
            onTap = function()
                Roster.unloadPouchToHero(op, "ammo", idxCapture, row.qty)
                setBanner(Roster.tr("Returned ammo stack to Hero", "Đã trả đạn về Túi"))
            end,
        }
    end

    for i = 1, #op.medPouch do
        local row = op.medPouch[i]
        local idxCapture = i
        eqCards[#eqCards + 1] = {
            title = Roster.resolveItemName(row.id),
            iconPath = Roster.resolveItemImagePath(row.id),
            rank = (Roster.resolveItemObj(row.id) or {}).rank or 2,
            topTag = Roster.tr("MED / RATION", "THUỐC / LƯƠNG"),
            badgeText = "x" .. tostring(row.qty),
            onTap = function()
                Roster.unloadPouchToHero(op, "med", idxCapture, row.qty)
                setBanner(Roster.tr("Returned pouch stack to Hero", "Đã trả vật phẩm về Túi"))
            end,
        }
    end

    local eqCols = (col2W < 155) and 1 or 2
    local eqGap = floor(6 * U)
    local eqCellW = floor((col2W - eqGap * (eqCols + 1) - 10 * U) / eqCols)
    local eqCellH = floor(eqCellW * 0.96)
    local eqRows = ceil(#eqCards / eqCols)
    local eqContentH = max(bh, eqRows * (eqCellH + eqGap) + 12 * U)
    local eqScroll = createVerticalScrollBox(bodyGrp, "merc_eq_grid", c2Cx, by, col2W, bh, eqContentH, U)
    for i = 1, #eqCards do
        local c = (i - 1) % eqCols
        local r = floor((i - 1) / eqCols)
        local sx = -col2W * 0.5 + eqGap + eqCellW * 0.5 + c * (eqCellW + eqGap)
        local sy = eqGap + eqCellH * 0.5 + r * (eqCellH + eqGap)
        drawItemSlotCard(eqScroll.group, sx, sy, eqCellW, eqCellH, eqCards[i], eqScroll, U)
    end
    eqScroll.bringScrollbarToFront()

    -- Column 3: Hero Inventory Filter Bar + Transfer Grid
    local c3Cx = leftX + col1W + col2W + 16 * U + col3W * 0.5
    local fBarH = clampNum(floor(30 * U), 22, 34)
    local filters = {
        { id = "all",    en = "ALL",    vi = "TẤT CẢ" },
        { id = "weapon", en = "GUNS",   vi = "SÚNG" },
        { id = "armor",  en = "ARMOR",  vi = "GIÁP" },
        { id = "ammo",   en = "AMMO",   vi = "ĐẠN" },
        { id = "med",    en = "MED/FD", vi = "Y/ĂN" },
    }
    local fBtnW = floor((col3W - 16 * U) / #filters)
    for i = 1, #filters do
        local f = filters[i]
        local fx = (c3Cx - col3W * 0.5) + fBtnW * 0.5 + (i - 1) * (fBtnW + 3 * U)
        addVanillaButton(bodyGrp, fx, topY + fBarH * 0.5, fBtnW, fBarH,
            Roster.tr(f.en, f.vi), (state.invFilter == f.id) and "green" or "beige", function()
                state.invFilter = f.id
                state.scrollOffsets["merc_inv_grid"] = 0
                UI.renderDossier()
            end, clampNum(floor(10 * U), 8, 12), nil, U)
    end

    local allHero = Roster.snapshotHeroInventory()
    local shown = {}
    for i = 1, #allHero do
        local it = allHero[i]
        local cat = Roster.classifyItem(it.id)
        if cat ~= "other" and (state.invFilter == "all" or state.invFilter == cat) then
            it._cat = cat
            shown[#shown + 1] = it
        end
    end

    local gridH = bh - fBarH - 6 * U
    local gridCy = topY + fBarH + 6 * U + gridH * 0.5
    local invCols = (col3W >= 520 * U) and 4 or ((col3W >= 315 * U) and 3 or 2)
    local invGap = floor(6 * U)
    local invCellW = floor((col3W - invGap * (invCols + 1) - 10 * U) / invCols)
    local invCellH = floor(invCellW * 0.96)
    local invRows = max(1, ceil(#shown / invCols))
    local invContentH = max(gridH, invRows * (invCellH + invGap) + 12 * U)
    local invScroll = createVerticalScrollBox(bodyGrp, "merc_inv_grid", c3Cx, gridCy, col3W, gridH, invContentH, U)

    for i = 1, #shown do
        local it = shown[i]
        local c = (i - 1) % invCols
        local r = floor((i - 1) / invCols)
        local sx = -col3W * 0.5 + invGap + invCellW * 0.5 + c * (invCellW + invGap)
        local sy = invGap + invCellH * 0.5 + r * (invCellH + invGap)
        local wornBlock = it.equippedOnHero and it.qty <= 1
        drawItemSlotCard(invScroll.group, sx, sy, invCellW, invCellH, {
            title = it.name,
            iconPath = Roster.resolveItemImagePath(it.id),
            rank = it.rank,
            topTag = wornBlock and Roster.tr("HERO WORN", "ĐANG MẶC")
                or ((it._cat == "weapon" or it._cat == "armor") and Roster.tr("TAP EQUIP", "TRANG BỊ") or Roster.tr("+ POUCH", "+ NẠP TÚI")),
            topTint = wornBlock and { 0.58, 0, 0, 0.96 } or { 1.0, 0.902, 0.706, 0.96 },
            topInk = wornBlock and { 1.0, 0.90, 0.78 } or nil,
            badgeText = "x" .. tostring(it.qty),
            onTap = function()
                local okOp, msgOp = false, ""
                if it._cat == "armor" then
                    okOp, msgOp = Roster.equipArmorFromHero(op, it.id)
                elseif it._cat == "weapon" then
                    okOp, msgOp = Roster.equipWeaponFromHero(op, it.id, nil)
                elseif it._cat == "ammo" then
                    okOp, msgOp = Roster.loadPouchFromHero(op, "ammo", it.id, min(it.qty, 50))
                else
                    okOp, msgOp = Roster.loadPouchFromHero(op, "med", it.id, min(it.qty, 5))
                end
                setBanner(msgOp)
            end,
        }, invScroll, U)
    end
    invScroll.bringScrollbarToFront()
end

-- ============================================================================
-- Tab 2: Overworld Dispatch & Camp Orders
-- ============================================================================

local function drawOrdersTab(bodyGrp, bx, by, bw, bh, m, op)
    local Roster = state.Roster
    local Orders = state.Orders
    local U = m.U

    if not op then
        local t = display.newText({
            parent = bodyGrp, text = Roster.tr("Recruit an operator first to issue dispatch orders.", "Hãy chiêu mộ đồng đội trước khi giao nhiệm vụ."),
            x = bx, y = by, font = fontTitle(), fontSize = clampNum(floor(16 * U), 12, 18),
        })
        t:setFillColor(0.20, 0.14, 0.08)
        return
    end

    local rowH = clampNum(floor(86 * U), 68, 96)
    local gap = floor(8 * U)
    local contentH = max(bh, #Orders.ORDER_LIST * (rowH + gap) + 12 * U)
    local sc = createVerticalScrollBox(bodyGrp, "merc_orders_list", bx, by, bw, bh, contentH, U)
    local curKind = (type(op.order) == "table" and op.order.kind) or "escort"

    for i = 1, #Orders.ORDER_LIST do
        local oid = Orders.ORDER_LIST[i]
        local spec = Orders.ORDER_SPECS[oid]
        local ry = gap + rowH * 0.5 + (i - 1) * (rowH + gap)
        local isActive = (curKind == oid)
        local cardW = bw - 22 * U

        local rowBg = display.newRoundedRect(sc.group, -4 * U, ry, cardW, rowH, 7 * U)
        if isActive then
            rowBg:setFillColor(0.20, 0.28, 0.14, 0.92)
        else
            rowBg:setFillColor(0.18, 0.13, 0.09, 0.88)
        end

        local title = display.newText({
            parent = sc.group,
            text = Roster.tr(spec.titleEn, spec.titleVi),
            x = -cardW * 0.5 + 16 * U, y = ry - rowH * 0.24,
            font = fontTitle(), fontSize = clampNum(floor(15 * U), 11, 17),
        })
        title.anchorX = 0
        title:setFillColor(1.0, 0.92, 0.74)

        local desc = display.newText({
            parent = sc.group,
            text = Roster.tr(spec.descEn, spec.descVi),
            x = -cardW * 0.5 + 16 * U, y = ry + rowH * 0.16,
            width = cardW * 0.68,
            font = FONT_BODY, fontSize = clampNum(floor(11.5 * U), 9, 13),
        })
        desc.anchorX = 0
        desc:setFillColor(0.88, 0.84, 0.76)

        local btnW = clampNum(floor(156 * U), 110, 180)
        local btnX = cardW * 0.5 - btnW * 0.5 - 14 * U
        local btnLbl = isActive
            and (Orders.isDispatchedAway(op)
                and Orders.formatDuration(Orders.getOrderRemainingSec(Roster, op))
                or Roster.tr("ACTIVE", "ĐANG CHỌN"))
            or Roster.tr("ASSIGN ORDER", "GIAO VIỆC")

        addVanillaButton(sc.group, btnX, ry, btnW, clampNum(floor(40 * U), 30, 44),
            btnLbl, isActive and "green" or "beige", function()
                local _, msg = Orders.startOrder(Roster, op, oid)
                setBanner(msg)
            end, clampNum(floor(12 * U), 9.5, 14), sc, U)
    end
    sc.bringScrollbarToFront()
end

-- ============================================================================
-- Tab 3: Settlement Recruitment & Squad Roster Management
-- ============================================================================

local function drawRecruitTab(bodyGrp, bx, by, bw, bh, m, saveTbl)
    local Roster = state.Roster
    local U = m.U

    local settlement = Roster.detectCurrentSettlement(saveTbl)
    local hdrH = m.isShort and 28 or clampNum(floor(42 * U), 32, 48)
    local topY = by - bh * 0.5
    local hdrBg = display.newRoundedRect(bodyGrp, bx, topY + hdrH * 0.5, bw, hdrH, 6 * U)
    hdrBg:setFillColor(0.15, 0.11, 0.07, 0.90)

    local locText = settlement
        and sformat("%s: %s  |  %s: %d  |  Caps: %d",
            Roster.tr("RECRUITMENT POST", "TRẠM CHIÊU MỘ"),
            Roster.tr(settlement.nameEn, settlement.nameVi),
            Roster.resolveItemName(settlement.currency),
            Roster.getInventoryCount(settlement.currency),
            Roster.getHeroCaps())
        or Roster.tr("Enter any Survivor Settlement (Olonets, Leningrad, Tver, Chelyabinsk...) or enable Field Radio in Settings to recruit!", "Hãy vào bất kỳ Khu Định Cư nào (Olonets, Leningrad, Tver...) hoặc bật Bộ Đàm Dã Chiến trong Cài Đặt để chiêu mộ!")

    local hdrTxt = display.newText({
        parent = bodyGrp, text = locText, x = bx, y = topY + hdrH * 0.5,
        width = bw - 18 * U, align = "center",
        font = FONT_MONO, fontSize = clampNum(floor(11 * U), 8, 13.5),
    })
    hdrTxt:setFillColor(settlement and 0.78 or 1.0, settlement and 0.95 or 0.76, settlement and 0.56 or 0.48)

    local listH = bh - hdrH - 6 * U
    local listCy = topY + hdrH + 6 * U + listH * 0.5
    local recruits = settlement and Roster.getSettlementRecruits(settlement, saveTbl) or {}
    local hasFine = Roster.hasUnpaidCompanyFine(saveTbl)
    local rowH = m.isShort and 68 or clampNum(floor(92 * U), 74, 104)
    local stackFineBtns = (m.isShort or bw < 740)
    local fineCardH = hasFine and (m.isShort and 84 or clampNum(floor(112 * U), 92, 126)) or 0
    local gap = floor(7 * U)
    local totalRows = #recruits + #saveTbl.roster
    local contentH = max(listH, totalRows * (rowH + gap) + (hasFine and (fineCardH + gap) or 0) + 18 * U)
    local sc = createVerticalScrollBox(bodyGrp, "merc_recruit_list", bx, listCy, bw, listH, contentH, U)

    local curY = gap
    local cardW = bw - 20 * U

    -- Top Syndicate Blacklist & Casualty Fine Payment Panel (blocks hiring until paid in full)
    if hasFine then
        local cf = saveTbl.companyFine
        local fineCur, fineAmt, fineCaps = Roster.getPayableFineQuote(saveTbl, settlement)
        local fCy = curY + fineCardH * 0.5
        local fBg = display.newRoundedRect(sc.group, -4 * U, fCy, cardW, fineCardH, 8 * U)
        fBg:setFillColor(0.24, 0.08, 0.07, 0.95)
        fBg.strokeWidth = 2
        fBg:setStrokeColor(0.94, 0.34, 0.28, 0.96)

        local pbW = clampNum(floor(144 * U), 108, 164)
        local rightReservedW = settlement and (stackFineBtns and (pbW + 18 * U) or (pbW * 2 + 24 * U)) or (12 * U)
        local fTextW = max(160, cardW - rightReservedW - 22 * U)
        local fTx = -cardW * 0.5 + 14 * U

        local fTitle = display.newText({
            parent = sc.group,
            text = Roster.tr("COMPANY BLACKLIST — CASUALTY INDEMNITY FINE DUE", "ĐÌNH CHỈ HỢP ĐỒNG — PHẢI NỘP PHẠT TỬ TRẬN CHO CÔNG TY"),
            x = fTx, y = fCy - fineCardH * 0.30, width = fTextW,
            font = fontTitle(), fontSize = clampNum(floor(13 * U), 9.5, 15.5),
        })
        fTitle.anchorX = 0
        fTitle:setFillColor(1.0, 0.48, 0.40)

        local fSub1 = display.newText({
            parent = sc.group,
            text = sformat(
                Roster.tr("KIA: %s (Lv.%d) • %d carried gear stack(s) permanently lost. Recruitment locked until fine is settled!",
                          "Tử trận: %s (Cấp %d) • Đã mất vĩnh viễn %d trang bị mang theo. Cấm thuê PMC mới cho tới khi nộp đủ phạt!"),
                tostring(cf.lastKiaCallsign ~= "" and cf.lastKiaCallsign or "PMC"),
                tonumber(cf.lastKiaLevel) or 1,
                tonumber(cf.lostStacks) or 0),
            x = fTx, y = fCy + fineCardH * 0.02, width = fTextW,
            font = FONT_BODY, fontSize = clampNum(floor(10.8 * U), 8, 12.5),
        })
        fSub1.anchorX = 0
        fSub1:setFillColor(0.96, 0.90, 0.80)

        local fSub2 = display.newText({
            parent = sc.group,
            text = settlement
                and sformat(Roster.tr("Amount Owed: %d %s  (or %d Caps)", "Số tiền phạt: %d %s  (hoặc %d Nắp Chai)"),
                    fineAmt, Roster.resolveItemName(fineCur), fineCaps)
                or sformat(Roster.tr("Owed: %d %s (%d Caps) — Visit any Settlement or enable Field Radio in Settings to pay!",
                                     "Nợ phạt: %d %s (%d Nắp Chai) — Hãy tới Khu Định Cư hoặc bật Bộ Đàm trong Cài Đặt để nộp!"),
                    fineAmt, Roster.resolveItemName(fineCur), fineCaps),
            x = fTx, y = fCy + fineCardH * 0.32, width = fTextW,
            font = FONT_MONO, fontSize = clampNum(floor(10 * U), 8, 12),
        })
        fSub2.anchorX = 0
        fSub2:setFillColor(1.0, 0.84, 0.42)

        if settlement then
            if stackFineBtns then
                local pbH = clampNum(floor(fineCardH * 0.38), 26, 36)
                local btnCx = cardW * 0.5 - pbW * 0.5 - 12 * U
                addVanillaButton(sc.group, btnCx, fCy - pbH * 0.58, pbW, pbH,
                    sformat(Roster.tr("PAY %d %s", "NỘP %d %s"), fineAmt, Roster.resolveItemName(fineCur)),
                    "crimson", function()
                        local _, m2 = Roster.payCompanyFine(saveTbl, false)
                        setBanner(m2)
                    end, clampNum(floor(10 * U), 8, 11.5), sc, U)

                addVanillaButton(sc.group, btnCx, fCy + pbH * 0.58, pbW, pbH,
                    sformat(Roster.tr("PAY %d CAPS", "NỘP %d CAPS"), fineCaps),
                    "beige", function()
                        local _, m2 = Roster.payCompanyFine(saveTbl, true)
                        setBanner(m2)
                    end, clampNum(floor(10 * U), 8, 11.5), sc, U)
            else
                local pbH = clampNum(floor(40 * U), 30, 44)
                addVanillaButton(sc.group, cardW * 0.5 - pbW * 1.5 - 16 * U, fCy, pbW, pbH,
                    sformat(Roster.tr("PAY %d %s", "NỘP %d %s"), fineAmt, Roster.resolveItemName(fineCur)),
                    "crimson", function()
                        local _, m2 = Roster.payCompanyFine(saveTbl, false)
                        setBanner(m2)
                    end, clampNum(floor(10.5 * U), 8.5, 12), sc, U)

                addVanillaButton(sc.group, cardW * 0.5 - pbW * 0.5 - 10 * U, fCy, pbW, pbH,
                    sformat(Roster.tr("PAY %d CAPS", "NỘP %d CAPS"), fineCaps),
                    "beige", function()
                        local _, m2 = Roster.payCompanyFine(saveTbl, true)
                        setBanner(m2)
                    end, clampNum(floor(10.5 * U), 8.5, 12), sc, U)
            end
        end

        curY = curY + fineCardH + gap
    end

    curY = curY + rowH * 0.5

    for i = 1, #recruits do
        local c = recruits[i]
        local role = Roster.ROLES[c.role]
        local rBg = display.newRoundedRect(sc.group, -4 * U, curY, cardW, rowH, 7 * U)
        if hasFine then
            rBg:setFillColor(0.14, 0.10, 0.08, 0.76)
        else
            rBg:setFillColor(0.18, 0.14, 0.09, 0.90)
        end

        local pSz = rowH - 10 * U
        local px = -cardW * 0.5 + pSz * 0.5 + 10 * U
        drawVanillaUnitPuck(sc.group, px, curY, pSz, c.portraitPath or role.portraitAsset)

        local bW = clampNum(floor(128 * U), 88, 150)
        local rightBtnsW = (hasFine or c.isStarterFree) and (bW * 1.48 + 18 * U) or (bW * 2 + 24 * U)
        local tx = px + pSz * 0.5 + 10 * U
        local rowTextW = max(130, (cardW * 0.5 - rightBtnsW) - tx)

        local varLabel = Roster.tr(c.variantNameEn or "", c.variantNameVi or "")
        local hdrStr = (varLabel ~= "")
            and sformat("%s  •  %s (Lv.%d)  [%s]", c.callsign, Roster.tr(role.titleEn, role.titleVi), c.level, varLabel)
            or sformat("%s  •  %s (Lv.%d)", c.callsign, Roster.tr(role.titleEn, role.titleVi), c.level)
        local t1 = display.newText({
            parent = sc.group,
            text = hdrStr,
            x = tx, y = curY - rowH * 0.22, width = rowTextW,
            font = fontTitle(), fontSize = clampNum(floor(13.5 * U), 9.5, 16),
        })
        t1.anchorX = 0
        if hasFine then t1:setFillColor(0.72, 0.66, 0.58) else t1:setFillColor(1.0, 0.92, 0.74) end

        local t2 = display.newText({
            parent = sc.group,
            text = Roster.tr(role.summaryEn, role.summaryVi),
            x = tx, y = curY + rowH * 0.19, width = rowTextW,
            font = FONT_BODY, fontSize = clampNum(floor(10.8 * U), 8, 12.5),
        })
        t2.anchorX = 0
        if hasFine then t2:setFillColor(0.64, 0.60, 0.54) else t2:setFillColor(0.84, 0.88, 0.76) end

        local rBtnH = clampNum(floor(rowH * 0.44), 26, 42)
        if hasFine then
            addVanillaButton(sc.group, cardW * 0.5 - bW * 0.72 - 12 * U, curY, bW * 1.44, rBtnH,
                Roster.tr("LOCKED — PAY FINE", "KHÓA — NỘP PHẠT TRƯỚC"), "dark", function()
                    local _, m2 = Roster.hireCandidate(saveTbl, c, false)
                    sc.setScroll(0)
                    setBanner(m2)
                end, clampNum(floor(10 * U), 8, 12.5), sc, U)
        elseif c.isStarterFree then
            addVanillaButton(sc.group, cardW * 0.5 - bW * 0.70 - 12 * U, curY, bW * 1.40, rBtnH,
                Roster.tr("1ST CONTRACT (FREE)", "HỢP ĐỒNG ĐẦU (MIỄN PHÍ)"), "green", function()
                    local _, m2 = Roster.hireCandidate(saveTbl, c, false)
                    setBanner(m2)
                end, clampNum(floor(10.5 * U), 8, 13), sc, U)
        else
            addVanillaButton(sc.group, cardW * 0.5 - bW * 1.5 - 16 * U, curY, bW, rBtnH,
                sformat("%d %s", c.cost, Roster.resolveItemName(c.currency)), "green", function()
                    local _, m2 = Roster.hireCandidate(saveTbl, c, false)
                    setBanner(m2)
                end, clampNum(floor(10 * U), 8, 12.5), sc, U)

            addVanillaButton(sc.group, cardW * 0.5 - bW * 0.5 - 10 * U, curY, bW, rBtnH,
                sformat("%d CAPS", c.caps), "beige", function()
                    local _, m2 = Roster.hireCandidate(saveTbl, c, true)
                    setBanner(m2)
                end, clampNum(floor(10 * U), 8, 12.5), sc, U)
        end
        curY = curY + rowH + gap
    end

    -- Active Roster Management Cards
    for idx = 1, #saveTbl.roster do
        local op = saveTbl.roster[idx]
        local role = Roster.ROLES[op.role] or Roster.ROLES.breacher
        local rBg = display.newRoundedRect(sc.group, -4 * U, curY, cardW, rowH, 7 * U)
        rBg:setFillColor(0.14, 0.19, 0.12, 0.92)

        local pSz = rowH - 10 * U
        local px = -cardW * 0.5 + pSz * 0.5 + 10 * U
        drawVanillaUnitPuck(sc.group, px, curY, pSz, Roster.resolveOperatorPortrait(op))

        local bW = clampNum(floor(120 * U), 84, 140)
        local tx = px + pSz * 0.5 + 10 * U
        local rowTextW = max(130, (cardW * 0.5 - (bW * 2 + 24 * U)) - tx)

        local t1 = display.newText({
            parent = sc.group,
            text = sformat("[%s] %s • Lv.%d (%s)",
                op.activeDeploy and Roster.tr("DEPLOYED", "RA TRẬN") or Roster.tr("RESERVE", "DỰ BỊ"),
                op.callsign, op.level, Roster.tr(role.shortEn, role.shortVi)),
            x = tx, y = curY - rowH * 0.20, width = rowTextW,
            font = fontTitle(), fontSize = clampNum(floor(13.5 * U), 9.5, 16),
        })
        t1.anchorX = 0
        t1:setFillColor(0.84, 0.98, 0.66)

        local t2 = display.newText({
            parent = sc.group,
            text = sformat("HP %d/%d  |  Kills: %d  |  Battles: %d", op.hp, op.hpMax, op.kills, op.battles),
            x = tx, y = curY + rowH * 0.20, width = rowTextW,
            font = FONT_MONO, fontSize = clampNum(floor(10.8 * U), 8, 12.5),
        })
        t2.anchorX = 0
        t2:setFillColor(0.90, 0.86, 0.76)

        local rBtnH = clampNum(floor(rowH * 0.44), 26, 42)
        local idxCapture = idx
        addVanillaButton(sc.group, cardW * 0.5 - bW * 1.5 - 16 * U, curY, bW, rBtnH,
            op.activeDeploy and Roster.tr("SET RESERVE", "CHO DỰ BỊ") or Roster.tr("DEPLOY", "CHO RA TRẬN"),
            op.activeDeploy and "beige" or "green", function()
                op.activeDeploy = not op.activeDeploy
                Roster.enforceActiveDeployCap(saveTbl)
                setBanner(op.activeDeploy
                    and sformat(Roster.tr("%s deployed to active squad", "%s đã vào đội hình ra trận"), op.callsign)
                    or sformat(Roster.tr("%s moved to camp reserve", "%s đã chuyển sang dự bị"), op.callsign))
            end, clampNum(floor(10 * U), 8, 12), sc, U)

        addVanillaButton(sc.group, cardW * 0.5 - bW * 0.5 - 10 * U, curY, bW, rBtnH,
            Roster.tr("DISMISS", "SA THẢI"), "crimson", function()
                local _, m2 = Roster.dismissOperator(saveTbl, idxCapture)
                setBanner(m2)
            end, clampNum(floor(10 * U), 8, 12), sc, U)

        curY = curY + rowH + gap
    end
    sc.bringScrollbarToFront()
end

-- ============================================================================
-- Tab 4: Veteran Perks & Mod Settings
-- ============================================================================

local function drawSettingsTab(bodyGrp, bx, by, bw, bh, m, op, saveTbl)
    local Roster = state.Roster
    local U = m.U
    local leftW = floor(bw * 0.46)
    local rightW = bw - leftW - 12 * U
    local leftCx = bx - bw * 0.5 + leftW * 0.5
    local rightCx = bx + bw * 0.5 - rightW * 0.5
    local topY = by - bh * 0.5

    -- Left Panel: Operator Milestone Perks (Scrollable on compact/short mobile screens)
    local pBox = display.newRoundedRect(bodyGrp, leftCx, by, leftW, bh, 8 * U)
    pBox:setFillColor(0.16, 0.12, 0.08, 0.88)

    local pkRowH = clampNum(floor(40 * U), 30, 44)
    local pkStep = pkRowH + floor(7 * U)
    local pkContentH = max(bh, 48 * U + 5 * pkStep + 12 * U)
    local pkScroll = createVerticalScrollBox(bodyGrp, "merc_perks_scroll", leftCx, by, leftW, bh, pkContentH, U)

    local pTitle = display.newText({
        parent = pkScroll.group,
        text = op and sformat("%s — %s", op.callsign, Roster.tr("MILESTONE PERKS", "KỸ NĂNG CẤP ĐỘ"))
            or Roster.tr("OPERATOR MILESTONE PERKS", "KỸ NĂNG ĐỒNG ĐỘI"),
        x = 0, y = 20 * U, width = leftW - 22 * U, align = "center",
        font = fontTitle(), fontSize = clampNum(floor(14 * U), 10, 16),
    })
    pTitle:setFillColor(1.0, 0.90, 0.68)

    if op then
        local role = Roster.ROLES[op.role] or Roster.ROLES.breacher
        for i = 1, #role.perks do
            local pk = role.perks[i]
            local unlocked = (op.level >= pk.lvl)
            local py = 46 * U + pkRowH * 0.5 + (i - 1) * pkStep
            local row = display.newRoundedRect(pkScroll.group, -2 * U, py, leftW - 22 * U, pkRowH, 5 * U)
            row:setFillColor(unlocked and 0.22 or 0.12, unlocked and 0.30 or 0.10, unlocked and 0.14 or 0.08, 0.92)
            local pt = display.newText({
                parent = pkScroll.group,
                text = sformat("[Lv.%d] %s", pk.lvl, Roster.tr(pk.en, pk.vi)),
                x = -2 * U, y = py, width = leftW - 34 * U,
                font = FONT_MONO, fontSize = clampNum(floor(10.5 * U), 8.5, 12),
            })
            if unlocked then pt:setFillColor(0.80, 0.98, 0.58) else pt:setFillColor(0.62, 0.58, 0.52) end
        end
    else
        local emptyPk = display.newText({
            parent = pkScroll.group,
            text = Roster.tr("Hire a PMC contractor to inspect their Lv.5–50 combat milestone perks.", "Hãy thuê PMC để xem các kỹ năng cột mốc Cấp 5–50."),
            x = 0, y = pkContentH * 0.48, width = leftW - 34 * U, align = "center",
            font = FONT_BODY, fontSize = clampNum(floor(11.5 * U), 9, 13.5),
        })
        emptyPk:setFillColor(0.76, 0.72, 0.64)
    end
    pkScroll.bringScrollbarToFront()

    -- Right Panel: Settings Toggles + Syndicate Contract Clause (Scrollable on compact/short screens)
    local cfg = saveTbl.settings
    local toggles = {
        {
            label = sformat("%s: %d", Roster.tr("Max Active Mercs in Battle", "Số Đồng Đội Ra Trận Tối Đa"), cfg.maxActiveInBattle),
            active = (cfg.maxActiveInBattle == 2),
            fn = function()
                cfg.maxActiveInBattle = (cfg.maxActiveInBattle == 2) and 1 or 2
                Roster.enforceActiveDeployCap(saveTbl)
                setBanner(sformat(Roster.tr("Max active squadmates in battle: %d", "Số đồng đội ra trận tối đa: %d"), cfg.maxActiveInBattle))
            end,
        },
        {
            label = sformat("%s: %s", Roster.tr("Share Hero Reserve Ammo", "Dùng Chung Đạn Dự Phòng Của Hero"), cfg.shareHeroAmmoFallback and "ON" or "OFF"),
            active = cfg.shareHeroAmmoFallback,
            fn = function()
                cfg.shareHeroAmmoFallback = not cfg.shareHeroAmmoFallback
                setBanner(Roster.tr("Updated Hero ammo fallback setting", "Đã cập nhật cài đặt dùng chung đạn"))
            end,
        },
        {
            label = sformat("%s: %s", Roster.tr("Field Radio Recruitment Anywhere", "Tuyển Quân Qua Bộ Đàm Mọi Nơi"), cfg.allowFieldRadioHire and "ON" or "OFF"),
            active = cfg.allowFieldRadioHire,
            fn = function()
                cfg.allowFieldRadioHire = not cfg.allowFieldRadioHire
                setBanner(Roster.tr("Updated Field Radio recruitment setting", "Đã cập nhật tuyển quân qua bộ đàm"))
            end,
        },
        {
            label = sformat("%s: %s", Roster.tr("Combat Voice Callout Bubbles", "Thoại Chiến Đấu Trên Trận"), cfg.calloutBubbles and "ON" or "OFF"),
            active = cfg.calloutBubbles,
            fn = function()
                cfg.calloutBubbles = not cfg.calloutBubbles
                setBanner(Roster.tr("Updated combat callouts", "Đã cập nhật thoại chiến đấu"))
            end,
        },
        {
            label = sformat("%s: %s", Roster.tr("Overworld Squad HUD Pill", "Thanh Trạng Thái Đội Trên Bản Đồ"), cfg.hudVisible and "ON" or "OFF"),
            active = cfg.hudVisible,
            fn = function()
                cfg.hudVisible = not cfg.hudVisible
                setBanner(Roster.tr("Updated Squad HUD visibility", "Đã cập nhật hiển thị HUD Đội"))
            end,
        },
    }

    local btnH = clampNum(floor(38 * U), 28, 44)
    local btnGap = floor(7 * U)
    local minLedgerH = clampNum(floor(175 * U), 132, 220)
    local togglesSpan = 8 * U + #toggles * (btnH + btnGap)
    local rightContentH = max(bh, togglesSpan + minLedgerH + 10 * U)
    local cfgScroll = createVerticalScrollBox(bodyGrp, "merc_cfg_scroll", rightCx, by, rightW, bh, rightContentH, U)

    for i = 1, #toggles do
        local tg = toggles[i]
        local ty = 6 * U + btnH * 0.5 + (i - 1) * (btnH + btnGap)
        addVanillaButton(cfgScroll.group, -3 * U, ty, rightW - 16 * U, btnH,
            tg.label, tg.active and "green" or "beige", tg.fn,
            clampNum(floor(11.5 * U), 8.5, 13.5), cfgScroll, U)
    end

    -- Binding Corporate PMC Contract Clause & Casualty Ledger Box
    local ledgerTop = togglesSpan + 2 * U
    local ledgerH = max(minLedgerH, rightContentH - ledgerTop - 6 * U)
    local ledgerCy = ledgerTop + ledgerH * 0.5
    local hasFine = Roster.hasUnpaidCompanyFine(saveTbl)
    local lBox = display.newRoundedRect(cfgScroll.group, -3 * U, ledgerCy, rightW - 16 * U, ledgerH, 7 * U)
    if hasFine then
        lBox:setFillColor(0.24, 0.08, 0.07, 0.94)
        lBox.strokeWidth = 2
        lBox:setStrokeColor(0.92, 0.32, 0.26, 0.95)
    else
        lBox:setFillColor(0.16, 0.12, 0.08, 0.90)
    end

    local lHdr = display.newText({
        parent = cfgScroll.group,
        text = Roster.tr("PMC SYNDICATE CONTRACT CLAUSE", "ĐIỀU KHOẢN HỢP ĐỒNG CÔNG TY PMC"),
        x = -3 * U, y = ledgerTop + 16 * U, width = rightW - 28 * U, align = "center",
        font = fontTitle(), fontSize = clampNum(floor(13 * U), 9.5, 15.5),
    })
    lHdr:setFillColor(hasFine and 1.0 or 1.0, hasFine and 0.48 or 0.88, hasFine and 0.40 or 0.62)

    local fineCur, fineAmt, fineCaps = Roster.getPayableFineQuote(saveTbl, Roster.detectCurrentSettlement(saveTbl))
    local standingStr = hasFine
        and sformat(Roster.tr("BLACKLISTED — Owed: %d %s (%d Caps)  |  Total KIA: %d",
                              "ĐÌNH CHỈ — Nợ phạt: %d %s (%d Caps)  |  Tổng KIA: %d"),
            fineAmt, Roster.resolveItemName(fineCur), fineCaps, tonumber(saveTbl.totalKiaCount) or 0)
        or sformat(Roster.tr("STANDING: CLEAR (Hiring Open)  |  Total KIA Recorded: %d",
                             "TRẠNG THÁI: HỢP LỆ (Được phép thuê)  |  Tổng PMC tử trận: %d"),
            tonumber(saveTbl.totalKiaCount) or 0)

    local memLines = {}
    if type(saveTbl.kiaHistory) == "table" and #saveTbl.kiaHistory > 0 then
        local maxShow = min(3, #saveTbl.kiaHistory)
        for ki = 1, maxShow do
            local rec = saveTbl.kiaHistory[ki]
            if type(rec) == "table" then
                memLines[#memLines + 1] = sformat(
                    Roster.tr("• KIA: %s (Lv.%d) — %d gear stack(s) lost, Fine: %d %s",
                              "• Tử trận: %s (Cấp %d) — Mất %d món đồ, Phạt: %d %s"),
                    tostring(rec.callsign or "PMC"),
                    tonumber(rec.level) or 1,
                    tonumber(rec.lostStacks) or 0,
                    tonumber(rec.fineAmount) or 0,
                    Roster.resolveItemName(rec.currency or "black_ruble"))
            end
        end
    end
    local memStr = (#memLines > 0) and ("\n" .. table.concat(memLines, "\n")) or ""

    local lSub = display.newText({
        parent = cfgScroll.group,
        text = Roster.tr(
            "Fallen PMCs die permanently, all carried weapons, armor, and pouches are lost on the battlefield (unlootable), and a large Company Casualty Fine must be paid before hiring a replacement.\n",
            "PMC tử trận sẽ chết vĩnh viễn, mất toàn bộ vũ khí, giáp và túi đồ mang theo (không thể nhặt lại), và bắt buộc nộp Tiền Phạt Tử Trận lớn cho Công Ty mới được thuê người mới.\n")
            .. standingStr .. memStr,
        x = -3 * U, y = ledgerCy + 10 * U, width = rightW - 30 * U, align = "center",
        font = FONT_BODY, fontSize = clampNum(floor(11.5 * U), 8.5, 13.5),
    })
    lSub:setFillColor(0.94, 0.90, 0.80)
    cfgScroll.bringScrollbarToFront()
end

-- ============================================================================
-- Main Fullscreen Dossier Shell (95% Safe-Area Leather Sheet + Carousel)
-- ============================================================================

function UI.renderDossier()
    if type(display) ~= "table" or type(display.newGroup) ~= "function" then return end
    local Roster = state.Roster
    local saveTbl = state.getSave and state.getSave() or nil
    if not Roster or type(saveTbl) ~= "table" then return end

    state.verticalScrollControls = {}
    state.horizontalScrollControls = {}
    state.activeCategoryScrollCtrl = nil

    if state.rootGroup and state.rootGroup.removeSelf then
        pcall(state.rootGroup.removeSelf, state.rootGroup)
    end
    local overlayParent = (_G.ModAPI and type(_G.ModAPI.getOverlayLayer) == "function" and _G.ModAPI.getOverlayLayer())
        or display.getCurrentStage()
    local root = display.newGroup()
    if overlayParent and overlayParent.insert then overlayParent:insert(root) end
    state.rootGroup = root

    local m = UI.getScreenMetrics()
    local U = m.U

    -- Fullscreen dim backdrop blocking clicks to map underneath
    local dim = newVanillaImage(root, "image/texture/bg_net.jpg", m.safeCx, m.safeCy, m.SW + 40, m.SH + 40)
    if dim then
        dim:setFillColor(0.12, 0.10, 0.08, 0.88)
    else
        dim = display.newRect(root, m.safeCx, m.safeCy, m.SW + 40, m.SH + 40)
        dim:setFillColor(0, 0, 0, 0.80)
    end
    dim:addEventListener("touch", function() return true end)

    local winW = m.safeW - 18 * U
    local winH = m.safeH - 18 * U
    drawVanillaLeatherSheet(root, m.safeCx, m.safeCy, winW, winH, U)

    local winLeft = m.safeCx - winW * 0.5
    local winTop = m.safeCy - winH * 0.5
    local hdrH = m.isShort and 32 or clampNum(floor(52 * U), 38, 58)
    local ftrH = m.isShort and 42 or clampNum(floor(74 * U), 54, 86)

    -- Header Ribbon, Collision-Proof Toast & Close Button
    local closeSz = m.isShort and 28 or clampNum(floor(42 * U), 30, 48)
    local hdrCy = winTop + hdrH * 0.5 + (m.isShort and 3 or (6 * U))
    local ribbon = newVanillaImage(root, "image/interface/bg/name_bg.png", m.safeCx - closeSz * 0.6, hdrCy, winW - closeSz * 2.1, hdrH - 4 * U)
    if ribbon then ribbon:setFillColor(0.24, 0.16, 0.08, 0.92) end

    local titleLabel = m.isNarrow
        and Roster.tr("PMC DOSSIER [Y]", "HỒ SƠ PMC [Y]")
        or Roster.tr("PMC CONTRACT DOSSIER  [Y]", "HỒ SƠ CÔNG TY ĐÁNH THUÊ PMC  [Y]")
    local titleTxt = display.newText({
        parent = root,
        text = titleLabel,
        x = winLeft + 18 * U, y = hdrCy,
        font = fontTitle(), fontSize = m.isShort and 11 or clampNum(floor(18 * U), 12, 22),
    })
    titleTxt.anchorX = 0
    titleTxt:setFillColor(1.0, 0.92, 0.74)

    local closeX = winLeft + winW - closeSz * 0.5 - 10 * U
    local bannerStr = (state.statusBanner ~= "" and state.statusBanner) or saveTbl.lastToast or ""
    if bannerStr ~= "" then
        local titleW = tonumber(titleTxt.width) or (#titleLabel * 9)
        local leftBound = winLeft + 18 * U + titleW + 14 * U
        local rightBound = closeX - closeSz * 0.5 - 12 * U
        local availBannerW = rightBound - leftBound
        if availBannerW >= 110 then
            local bFontSz = m.isShort and 8 or clampNum(floor(11.5 * U), 8.5, 13.5)
            local maxChars = max(18, floor(availBannerW / max(4.2, bFontSz * 0.58)))
            local shownBanner = bannerStr
            if #shownBanner > maxChars then
                shownBanner = string.sub(shownBanner, 1, maxChars - 2) .. ".."
            end
            local bTxt = display.newText({
                parent = root, text = shownBanner,
                x = (leftBound + rightBound) * 0.5, y = hdrCy,
                font = FONT_MONO, fontSize = bFontSz,
            })
            bTxt:setFillColor(0.80, 0.98, 0.58)
        end
    end

    local closeBtn = newVanillaImage(root, "image/interface/buttons/shop_button2.png",
        closeX, hdrCy, closeSz, closeSz)
    if not closeBtn then
        closeBtn = display.newRoundedRect(root, closeX, hdrCy, closeSz, closeSz, 6)
        closeBtn:setFillColor(0.65, 0.18, 0.14)
    end
    closeBtn:addEventListener("touch", function(ev)
        if ev.phase == "ended" then UI.closeDossier() end
        return true
    end)

    -- Left Navigation Tab Rail
    local railW = m.isShort and 82 or clampNum(floor(winW * 0.135), 94 * U, 168 * U)
    local vPad = m.isShort and 12 or (22 * U)
    local bodyH = winH - hdrH - ftrH - vPad
    local bodyCy = winTop + hdrH + vPad * 0.45 + bodyH * 0.5
    local railCx = winLeft + 12 * U + railW * 0.5

    local tabs = {
        { id = "loadout",  en = "LOADOUT",  vi = "TRANG BỊ" },
        { id = "orders",   en = "DISPATCH", vi = "NHIỆM VỤ" },
        { id = "roster",   en = "ROSTER",   vi = "CHIÊU MỘ" },
        { id = "settings", en = "PERKS/CFG",vi = "KỸ NĂNG" },
    }
    local tabGap = m.isShort and 4 or floor(6 * U)
    local tabBtnH = clampNum(floor((bodyH - tabGap * (#tabs - 1)) / #tabs), 28, 64)
    for i = 1, #tabs do
        local tb = tabs[i]
        local ty = (bodyCy - bodyH * 0.5) + tabBtnH * 0.5 + (i - 1) * (tabBtnH + tabGap)
        addVanillaButton(root, railCx, ty, railW, tabBtnH,
            Roster.tr(tb.en, tb.vi), (state.activeTab == tb.id) and "green" or "beige", function()
                state.activeTab = tb.id
                UI.renderDossier()
            end, clampNum(floor(12.5 * U), 8.5, 15), nil, U)
    end

    -- Active Tab Body
    local contentW = winW - railW - 30 * U
    local contentCx = winLeft + railW + 20 * U + contentW * 0.5
    local selectedOp = saveTbl.roster[saveTbl.selectedIdx] or saveTbl.roster[1]

    if state.activeTab == "loadout" then
        drawLoadoutTab(root, contentCx, bodyCy, contentW, bodyH, m, selectedOp, saveTbl)
    elseif state.activeTab == "orders" then
        drawOrdersTab(root, contentCx, bodyCy, contentW, bodyH, m, selectedOp)
    elseif state.activeTab == "roster" then
        drawRecruitTab(root, contentCx, bodyCy, contentW, bodyH, m, saveTbl)
    else
        drawSettingsTab(root, contentCx, bodyCy, contentW, bodyH, m, selectedOp, saveTbl)
    end

    -- Bottom Squadmate Selector Bar (1..4 Slots)
    local ftrCy = winTop + winH - ftrH * 0.5 - (m.isShort and 5 or (10 * U))
    local ftrBg = newVanillaImage(root, "image/interface/bg/currency_bg3.png", m.safeCx, ftrCy, winW - 24 * U, ftrH - 4 * U)
    if ftrBg then
        ftrBg:setFillColor(0.14, 0.10, 0.06, 0.92)
    else
        ftrBg = display.newRoundedRect(root, m.safeCx, ftrCy, winW - 24 * U, ftrH - 4 * U, 6 * U)
        ftrBg:setFillColor(0.14, 0.10, 0.06, 0.92)
    end

    local slotBtnH = max(24, ftrH - (m.isShort and 10 or floor(16 * U)))
    local cardSlotW = floor((winW - 44 * U) / Roster.MAX_ROSTER)
    for slotIdx = 1, Roster.MAX_ROSTER do
        local sx = (m.safeCx - (winW - 44 * U) * 0.5) + cardSlotW * 0.5 + (slotIdx - 1) * cardSlotW
        local op = saveTbl.roster[slotIdx]
        if op then
            local isSel = (saveTbl.selectedIdx == slotIdx)
            local lbl = sformat("%s%s Lv.%d (%d/%d)",
                op.activeDeploy and "* " or "",
                op.callsign, op.level, op.hp, op.hpMax)
            addVanillaButton(root, sx, ftrCy, cardSlotW - 6 * U, slotBtnH,
                lbl, isSel and "green" or "beige", function()
                    saveTbl.selectedIdx = slotIdx
                    UI.renderDossier()
                end, clampNum(floor(11.5 * U), 8, 13.5), nil, U)
        else
            addVanillaButton(root, sx, ftrCy, cardSlotW - 6 * U, slotBtnH,
                Roster.tr("+ HIRE SLOT", "+ Ô TRỐNG"), "dark", function()
                    state.activeTab = "roster"
                    UI.renderDossier()
                end, clampNum(floor(11 * U), 8, 13), nil, U)
        end
    end
end

-- ============================================================================
-- Compact Draggable Overworld Squad HUD Pill
-- ============================================================================

function UI.refreshHudPill(force)
    if type(display) ~= "table" or type(display.newGroup) ~= "function" then return end
    local Roster = state.Roster
    local Orders = state.Orders
    local saveTbl = state.getSave and state.getSave() or nil

    local shouldHide = (not Roster or type(saveTbl) ~= "table")
        or (saveTbl.settings and saveTbl.settings.hudVisible == false)
        or state.isOpen
        or (not Roster.isInGameWorld())
    if not shouldHide then
        local mainTbl = _G.main
        local isBattle = mainTbl and mainTbl.cache and mainTbl.cache.get and select(2, pcall(mainTbl.cache.get, mainTbl.cache, "isBattle"))
        if isBattle then shouldHide = true end
    end
    if shouldHide then
        if state.hudGroup and state.hudGroup.removeSelf then
            pcall(state.hudGroup.removeSelf, state.hudGroup)
        end
        state.hudGroup = nil
        state._lastHudPillSig = nil
        return
    end
    if state._hudDragging then
        return
    end

    local m = UI.getScreenMetrics()
    local U = m.U
    local pillW = clampNum(floor(196 * U), 146, 228)
    local pillH = clampNum(floor(46 * U), 36, 54)
    local nx = clampNum(tonumber(saveTbl.settings.hudNormX) or 0.18, 0.06, 0.94)
    local ny = clampNum(tonumber(saveTbl.settings.hudNormY) or 0.08, 0.06, 0.92)
    local px = m.safeLeft + pillW * 0.5 + nx * max(1, m.safeW - pillW)
    local py = m.safeTop + pillH * 0.5 + ny * max(1, m.safeH - pillH)

    local hasFine = Roster.hasUnpaidCompanyFine(saveTbl)
    local op = saveTbl.roster[saveTbl.selectedIdx] or saveTbl.roster[1]
    local portraitPath = op and Roster.resolveOperatorPortrait(op) or "image/battle/unit_icon/bandit/a5.png"

    local line1 = op and sformat("%s [%s]", op.callsign, op.controlMode == "ai" and "AI" or "CMD")
        or (hasFine and Roster.tr("PMC FINE DUE!", "NỢ PHẠT PMC!") or Roster.tr("PMC [HIRE]", "PMC [CHIÊU MỘ]"))
    local line2 = Roster.tr("Tap / [Y] Open", "Chạm / [Y] Mở")
    if not op and hasFine then
        local _, fineAmt = Roster.getPayableFineQuote(saveTbl, Roster.detectCurrentSettlement(saveTbl))
        line2 = sformat(Roster.tr("Fine: %d [Y]", "Phạt: %d [Y]"), fineAmt)
    elseif op then
        if op.isWounded then
            line2 = Roster.tr("WOUNDED!", "TRỌNG THƯƠNG!")
        elseif hasFine then
            line2 = sformat("HP %d/%d [FINE]", op.hp, op.hpMax)
        elseif Orders.isDispatchedAway(op) then
            line2 = Orders.formatDuration(Orders.getOrderRemainingSec(Roster, op))
        else
            line2 = sformat("HP %d/%d", op.hp, op.hpMax)
        end
    end

    local sig = sformat("%.1f|%.1f|%d|%d|%s|%s|%s|%s",
        px, py, pillW, pillH, tostring(hasFine), tostring(portraitPath), tostring(line1), tostring(line2))
    if not force and state.hudGroup and state.hudGroup.removeSelf and state._lastHudPillSig == sig then
        return
    end
    state._lastHudPillSig = sig

    if state.hudGroup and state.hudGroup.removeSelf then
        pcall(state.hudGroup.removeSelf, state.hudGroup)
        state.hudGroup = nil
    end

    local overlayParent = (_G.ModAPI and type(_G.ModAPI.getOverlayLayer) == "function" and _G.ModAPI.getOverlayLayer())
        or display.getCurrentStage()
    local grp = display.newGroup()
    if overlayParent and overlayParent.insert then overlayParent:insert(grp) end
    state.hudGroup = grp

    local bg = display.newRoundedRect(grp, px, py, pillW, pillH, 8 * U)
    if hasFine then
        bg:setFillColor(0.22, 0.08, 0.07, 0.93)
        bg.strokeWidth = 2
        bg:setStrokeColor(0.94, 0.34, 0.28, 0.95)
    else
        bg:setFillColor(0.13, 0.10, 0.07, 0.90)
        bg.strokeWidth = 2
        bg:setStrokeColor(0.76, 0.62, 0.32, 0.90)
    end

    local puckSz = pillH - 6 * U
    local puckOffX = -pillW * 0.5 + puckSz * 0.5 + 4 * U
    local textOffX = puckSz * 0.45
    local puckGrp = display.newGroup()
    grp:insert(puckGrp)
    puckGrp.x, puckGrp.y = px + puckOffX, py
    drawVanillaUnitPuck(puckGrp, 0, 0, puckSz, portraitPath)

    local t1 = display.newText({
        parent = grp, text = line1, x = px + textOffX, y = py - pillH * 0.20,
        font = fontTitle(), fontSize = clampNum(floor(11.5 * U), 9, 13.5),
    })
    if hasFine and not op then
        t1:setFillColor(1.0, 0.52, 0.44)
    else
        t1:setFillColor(1.0, 0.92, 0.72)
    end

    local t2 = display.newText({
        parent = grp, text = line2, x = px + textOffX, y = py + pillH * 0.22,
        font = FONT_MONO, fontSize = clampNum(floor(10 * U), 8, 11.5),
    })
    if (op and op.isWounded) or hasFine then
        t2:setFillColor(1.0, 0.44, 0.36)
    else
        t2:setFillColor(0.76, 0.94, 0.58)
    end

    local dragging, moved = false, false
    local startX, startY = px, py
    bg:addEventListener("touch", function(ev)
        if ev.phase == "began" then
            dragging = true
            state._hudDragging = true
            moved = false
            startX, startY = px, py
            local stg = display.getCurrentStage()
            if stg and stg.setFocus then stg:setFocus(bg, ev.id) end
            return true
        elseif dragging then
            if ev.phase == "moved" then
                local dx = (ev.x or startX) - (ev.xStart or startX)
                local dy = (ev.y or startY) - (ev.yStart or startY)
                if abs(dx) > 8 * U or abs(dy) > 8 * U then
                    moved = true
                    local newX = clampNum(startX + dx, m.safeLeft + pillW * 0.5, m.safeRight - pillW * 0.5)
                    local newY = clampNum(startY + dy, m.safeTop + pillH * 0.5, m.safeBottom - pillH * 0.5)
                    saveTbl.settings.hudNormX = (newX - m.safeLeft - pillW * 0.5) / max(1, m.safeW - pillW)
                    saveTbl.settings.hudNormY = (newY - m.safeTop - pillH * 0.5) / max(1, m.safeH - pillH)
                    bg.x, bg.y = newX, newY
                    puckGrp.x, puckGrp.y = newX + puckOffX, newY
                    t1.x, t1.y = newX + textOffX, newY - pillH * 0.20
                    t2.x, t2.y = newX + textOffX, newY + pillH * 0.22
                end
                return true
            elseif ev.phase == "ended" or ev.phase == "cancelled" then
                dragging = false
                state._hudDragging = false
                local stg = display.getCurrentStage()
                if stg and stg.setFocus then stg:setFocus(nil, ev.id) end
                if ev.phase == "ended" and not moved then
                    UI.openDossier((hasFine and not op) and "roster" or "loadout")
                elseif moved then
                    state._lastHudPillSig = nil
                    if state.saveNow then pcall(state.saveNow) end
                end
                return true
            end
        end
        return true
    end)
end

-- ============================================================================
-- Public Lifecycle & Single Module-Scope Listeners
-- ============================================================================

function UI.openDossier(tabId)
    if tabId then state.activeTab = tabId end
    state.isOpen = true
    if state.hudGroup and state.hudGroup.removeSelf then
        pcall(state.hudGroup.removeSelf, state.hudGroup)
        state.hudGroup = nil
    end
    UI.renderDossier()
end

function UI.closeDossier()
    state.isOpen = false
    state.verticalScrollControls = {}
    state.horizontalScrollControls = {}
    state.activeCategoryScrollCtrl = nil
    if state.rootGroup and state.rootGroup.removeSelf then
        pcall(state.rootGroup.removeSelf, state.rootGroup)
        state.rootGroup = nil
    end
    UI.refreshHudPill()
end

function UI.toggleDossier()
    if state.isOpen then UI.closeDossier() else UI.openDossier() end
end

function UI.isOpen()
    return state.isOpen == true
end

function UI.setSimulatedViewport(sw, sh, notch)
    if not sw or not sh then
        state.viewportOverride = nil
    else
        state.viewportOverride = { sw = sw, sh = sh, notch = notch or 0 }
    end
    if state.isOpen then UI.renderDossier() else UI.refreshHudPill() end
end

function UI.notifyToast(msg)
    setBanner(msg)
end

function UI.init(ModAPI, Roster, Orders, Battle, getSaveFn, saveNowFn)
    state.Roster = Roster
    state.Orders = Orders
    state.Battle = Battle
    state.getSave = getSaveFn
    state.saveNow = saveNowFn

    if type(ModAPI) == "table" and type(ModAPI.registerWindow) == "function" then
        ModAPI.registerWindow("mercenary_dossier", function(param)
            UI.openDossier(type(param) == "string" and param or nil)
        end)
    end
end

return UI
