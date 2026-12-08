-- Geiger Online & LAN Co-op UI (geiger_lan_coop v2.3.0)
--   - One scale unit S from the safe area; phones/tablets get +30% so text stays readable
--     on a 6-inch screen, capped so a ~1240 x 700 unit layout always fits.
--   - The window height follows each page's content (only the item list uses full height).
--   - Every choice is a two-line button: what it does + one plain-language line on when to use it.
--   - Sub-pages put BACK + title in the header; settings are explained name / meaning / value cells.
--   - Drawn in ModAPI's overlay layer and kept on top so other mods' HUD pills never cover it.
--   - Zero emojis or unicode symbol icons; works across Windows, Android, macOS, and Linux.

local UI = {}

local abs, floor, max, min = math.abs, math.floor, math.max, math.min
local sbyte, sformat, sgsub, ssub, supper = string.byte, string.format, string.gsub, string.sub, string.upper

local function visualCharLen(s)
    s = tostring(s or "")
    local n = 0
    for i = 1, #s do
        local b = sbyte(s, i)
        if b < 128 or b >= 192 then
            n = n + 1
        end
    end
    return n
end

-- Cuts to at most `maxChars` visible characters without splitting a UTF-8 sequence,
-- adding "..." when something was dropped.
local function utf8Trim(s, maxChars)
    s = tostring(s or "")
    if visualCharLen(s) <= maxChars then return s end
    local keep = maxChars - 1
    local n, cut = 0, #s
    for i = 1, #s do
        local b = sbyte(s, i)
        if b < 128 or b >= 192 then
            n = n + 1
            if n > keep then
                cut = i - 1
                break
            end
        end
    end
    return ssub(s, 1, cut) .. "..."
end

local VI_UPPER_PAIRS = {
    { "á", "Á" }, { "à", "À" }, { "ả", "Ả" }, { "ã", "Ã" }, { "ạ", "Ạ" },
    { "ă", "Ă" }, { "ắ", "Ắ" }, { "ằ", "Ằ" }, { "ẳ", "Ẳ" }, { "ẵ", "Ẵ" }, { "ặ", "Ặ" },
    { "â", "Â" }, { "ấ", "Ấ" }, { "ầ", "Ầ" }, { "ẩ", "Ẩ" }, { "ẫ", "Ẫ" }, { "ậ", "Ậ" },
    { "đ", "Đ" },
    { "é", "É" }, { "è", "È" }, { "ẻ", "Ẻ" }, { "ẽ", "Ẽ" }, { "ẹ", "Ẹ" },
    { "ê", "Ê" }, { "ế", "Ế" }, { "ề", "Ề" }, { "ể", "Ể" }, { "ễ", "Ễ" }, { "ệ", "Ệ" },
    { "í", "Í" }, { "ì", "Ì" }, { "ỉ", "Ỉ" }, { "ĩ", "Ĩ" }, { "ị", "Ị" },
    { "ó", "Ó" }, { "ò", "Ò" }, { "ỏ", "Ỏ" }, { "õ", "Õ" }, { "ọ", "Ọ" },
    { "ô", "Ô" }, { "ố", "Ố" }, { "ồ", "Ồ" }, { "ổ", "Ổ" }, { "ỗ", "Ỗ" }, { "ộ", "Ộ" },
    { "ơ", "Ơ" }, { "ớ", "Ớ" }, { "ờ", "Ờ" }, { "ở", "Ở" }, { "ỡ", "Ỡ" }, { "ợ", "Ợ" },
    { "ú", "Ú" }, { "ù", "Ù" }, { "ủ", "Ủ" }, { "ũ", "Ũ" }, { "ụ", "Ụ" },
    { "ư", "Ư" }, { "ứ", "Ứ" }, { "ừ", "Ừ" }, { "ử", "Ử" }, { "ữ", "Ữ" }, { "ự", "Ự" },
    { "ý", "Ý" }, { "ỳ", "Ỳ" }, { "ỷ", "Ỷ" }, { "ỹ", "Ỹ" }, { "ỵ", "Ỵ" },
}

local function upperText(s)
    local out = supper(tostring(s or ""))
    for i = 1, #VI_UPPER_PAIRS do
        out = sgsub(out, VI_UPPER_PAIRS[i][1], VI_UPPER_PAIRS[i][2])
    end
    return out
end

local function isViLang()
    local m = _G.main
    if type(m) == "table" and type(m.setting) == "table" and type(m.setting.get) == "function" then
        local okL, lang = pcall(m.setting.get, m.setting, "language")
        if okL and lang == "vi" then
            return true
        end
    end
    local viMod = _G.DayRVietnamese
    if type(viMod) == "table" and type(viMod.isActive) == "function" then
        local okV, active = pcall(viMod.isActive)
        if okV and active == true then
            return true
        end
    end
    return false
end

local function tr(enStr, viStr)
    if isViLang() then
        return viStr
    end
    return enStr
end

local QTY_PRESETS = { 1, 5, 25, 100 }

local KEYPAD_ROWS_CODE = {
    { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" },
    { "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P" },
    { "A", "S", "D", "F", "G", "H", "J", "K", "L", "-" },
    { "Z", "X", "C", "V", "B", "N", "M", ".", ":", "/" },
}

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local fontCache = {}

local function getVanillaFont(ttfName, boldFallback)
    if fontCache[ttfName] then return fontCache[ttfName] end
    if type(native) == "table" then
        if type(native.newFont) == "function" then
            local ok, f = pcall(native.newFont, ttfName)
            if ok and f then
                fontCache[ttfName] = f
                return f
            end
        end
        return (boldFallback and native.systemFontBold) or native.systemFont or "Arial"
    end
    return "Arial"
end

local function fontTitle()
    if isViLang() then
        return getVanillaFont("freemono_bold.ttf", true)
    end
    return getVanillaFont("russo_one.ttf", true)
end
local function fontMono()  return getVanillaFont("freemono_bold.ttf", true) end
local function fontBody()  return getVanillaFont("freemono_bold.ttf", true) end

-- Single module-scope mousewheel and z-order listeners (never registered inside render/create functions)
local activeScrollTarget = nil
local activeOpenView = nil
local keepTopFrameN = 0
if type(Runtime) == "table" and type(Runtime.addEventListener) == "function" then
    Runtime:addEventListener("mouse", function(ev)
        if not activeScrollTarget or type(ev) ~= "table" then return false end
        local dy = tonumber(ev.scrollY) or 0
        if dy == 0 then return false end
        local b = activeScrollTarget.bounds
        if b and ev.x and ev.y then
            if ev.x < b.xMin or ev.x > b.xMax or ev.y < b.yMin or ev.y > b.yMax then
                return false
            end
        end
        if type(activeScrollTarget.scrollBy) == "function" then
            activeScrollTarget.scrollBy(dy > 0 and 64 or -64)
            return true
        end
        return false
    end)

    -- Other mods re-create their HUD pills in the shared overlay layer every ~45 frames;
    -- while this window is open, put it back on top so nothing covers its buttons.
    Runtime:addEventListener("enterFrame", function()
        local v = activeOpenView
        if not v or not v.isOpen then return end
        keepTopFrameN = keepTopFrameN + 1
        if keepTopFrameN % 3 ~= 0 then return end
        local root = v.rootGroup
        local parent = root and root.parent
        if parent and parent.numChildren and parent[parent.numChildren] ~= root then
            pcall(function() root:toFront() end)
        end
        local api = v.ModAPI
        if api and type(api.getOverlayLayer) == "function" and parent == api._overlayLayer then
            local stage = display.getCurrentStage and display.getCurrentStage()
            if stage and stage.numChildren and stage[stage.numChildren] ~= parent then
                pcall(function() parent:toFront() end)
            end
        end
    end)
end

local function tryClipboardCopy(text)
    local okPb, pb = pcall(require, "plugin.pasteboard")
    if okPb and type(pb) == "table" and type(pb.copy) == "function" then
        local okC = pcall(pb.copy, "string", tostring(text or ""))
        if okC then return true end
    end
    return false
end

local function newVanillaImage(parent, relPath, cx, cy, iw, ih)
    if type(display) ~= "table" or type(display.newImageRect) ~= "function" then
        return nil
    end
    local im = nil
    if type(system) == "table" and system.ResourceDirectory ~= nil then
        local ok, obj = pcall(display.newImageRect, parent, relPath, system.ResourceDirectory, iw, ih)
        if ok and obj then im = obj end
    end
    if not im then
        local ok2, obj2 = pcall(display.newImageRect, parent, relPath, iw, ih)
        if ok2 and obj2 then im = obj2 end
    end
    if im then
        im.x, im.y = cx, cy
    end
    return im
end

local function buildLeatherSheet(parent, cx, cy, sw, sh, S, paperTint, withCorners)
    local paper = newVanillaImage(parent, "image/texture/bg_paper.jpg", cx, cy, sw, sh)
    local pt = paperTint or { 0.98, 0.90, 0.79, 1 }
    if paper then
        paper:setFillColor(pt[1], pt[2], pt[3], pt[4] or 1)
    else
        paper = display.newRect(parent, cx, cy, sw, sh)
        paper:setFillColor(pt[1] * 0.76, pt[2] * 0.72, pt[3] * 0.62, pt[4] or 1)
    end
    paper:addEventListener("touch", function() return true end)
    paper:addEventListener("tap", function() return true end)

    local edgeT = clamp((withCorners == false and 7 or 12) * S, 5, 16)
    local topE = newVanillaImage(parent, "image/texture/edge_leather.png", cx, cy - sh * 0.5 + edgeT * 0.5, sw, edgeT)
    if topE then topE.yScale = -1 end
    newVanillaImage(parent, "image/texture/edge_leather.png", cx, cy + sh * 0.5 - edgeT * 0.5, sw, edgeT)
    local leftE = newVanillaImage(parent, "image/texture/edge_leather.png", cx - sw * 0.5 + edgeT * 0.5, cy, sh, edgeT)
    if leftE then leftE.rotation = 90 end
    local rightE = newVanillaImage(parent, "image/texture/edge_leather.png", cx + sw * 0.5 - edgeT * 0.5, cy, sh, edgeT)
    if rightE then rightE.rotation = -90 end

    if withCorners ~= false then
        local cSz = clamp(38 * S, 22, 48)
        local corners = { { -1, -1, 0 }, { 1, -1, 90 }, { 1, 1, 180 }, { -1, 1, -90 } }
        for i = 1, #corners do
            local c = corners[i]
            local ci = newVanillaImage(parent, "image/interface/leather_corner.png",
                cx + c[1] * (sw * 0.5 - cSz * 0.42), cy + c[2] * (sh * 0.5 - cSz * 0.42), cSz, cSz)
            if ci then ci.rotation = c[3] end
        end
    end
    return paper
end

local function drawSectionPanel(parent, cx, cy, pw, ph, fillRgba, borderRgba)
    local border = display.newRect(parent, cx, cy, pw, ph)
    local br = borderRgba or { 0.28, 0.18, 0.09, 0.55 }
    border:setFillColor(br[1], br[2], br[3], br[4] or 0.55)
    local inner = display.newRect(parent, cx, cy, max(4, pw - 4), max(4, ph - 4))
    local fl = fillRgba or { 0.96, 0.89, 0.76, 0.92 }
    inner:setFillColor(fl[1], fl[2], fl[3], fl[4] or 0.92)
    return inner
end

local function makeButton(parent, x, y, w, h, opts)
    opts = opts or {}
    local g = display.newGroup()
    parent:insert(g)
    g.x, g.y = x, y

    local sprite = opts.sprite or "image/interface/buttons/button_gray2_short.png"
    local tint = opts.tint or { 0.96, 0.83, 0.60, 1 }
    local ink = opts.ink or { 0.10, 0.07, 0.03, 1 }
    if opts.disabled then
        tint = { tint[1] * 0.62, tint[2] * 0.62, tint[3] * 0.62, 0.72 }
        ink = { 0.28, 0.24, 0.20, 0.8 }
    end

    local bg = newVanillaImage(g, sprite, 0, 0, w, h)
    if bg then
        bg:setFillColor(tint[1], tint[2], tint[3], tint[4] or 1)
    else
        bg = display.newRect(g, 0, 0, w, h)
        bg:setFillColor(tint[1] * 0.72, tint[2] * 0.70, tint[3] * 0.64, tint[4] or 1)
    end

    local textOffX = 0
    local availW = max(20, w - 18)
    if type(opts.icon) == "string" and opts.icon ~= "" then
        local icSz = floor(min(h * 0.58, w * 0.22))
        local icX = -w * 0.5 + icSz * 0.85
        local ic = newVanillaImage(g, opts.icon, icX, 0, icSz, icSz)
        if ic then
            ic:setFillColor(ink[1], ink[2], ink[3], 0.92)
        end
        textOffX = icSz * 0.42
        availW = max(20, w - icSz - 22)
    end

    local labelStr = tostring(opts.label or "")
    if labelStr ~= "" then
        local fSize = opts.fontSize or max(14, floor(h * 0.38))
        local vLen = max(1, visualCharLen(labelStr))
        if vLen * fSize * 0.59 > availW and not labelStr:find("\n", 1, true) then
            fSize = max(12, floor(availW / max(1, vLen * 0.60)))
        end
        local txt = display.newText({
            parent = g,
            text = labelStr,
            x = textOffX,
            y = 0,
            width = availW,
            align = opts.align or "center",
            font = opts.font or fontTitle(),
            fontSize = fSize,
        })
        txt:setFillColor(ink[1], ink[2], ink[3], ink[4] or 1)
    end

    local hit = display.newRect(g, 0, 0, w + 8, h + 8)
    hit.isVisible = false
    hit.isHitTestable = true

    local pressing = false
    hit:addEventListener("touch", function(e)
        if opts.disabled then return true end
        if e.phase == "began" then
            pressing = true
            bg:setFillColor(tint[1] * 0.78, tint[2] * 0.76, tint[3] * 0.70, tint[4] or 1)
            g.xScale, g.yScale = 0.97, 0.97
            local stg = display.getCurrentStage and display.getCurrentStage()
            if stg and stg.setFocus then pcall(function() stg:setFocus(hit, e.id) end) end
            return true
        elseif pressing and (e.phase == "ended" or e.phase == "cancelled") then
            pressing = false
            bg:setFillColor(tint[1], tint[2], tint[3], tint[4] or 1)
            g.xScale, g.yScale = 1.0, 1.0
            local stg = display.getCurrentStage and display.getCurrentStage()
            if stg and stg.setFocus then pcall(function() stg:setFocus(nil, e.id) end) end
            if e.phase == "ended" and type(opts.onTap) == "function" then
                -- Run the action next frame: if it closes/re-renders the window now, the
                -- follow-up "tap" event lands on the game underneath (seen on Android:
                -- X opened the clock popup). Keeping `hit` alive this frame swallows it.
                if type(timer) == "table" and type(timer.performWithDelay) == "function" then
                    timer.performWithDelay(1, function() opts.onTap() end)
                else
                    opts.onTap()
                end
            end
            return true
        end
        return true
    end)
    hit:addEventListener("tap", function() return true end)
    return g
end

local function createItemIconBox(parentGroup, itemObj, boxSize, fallbackName)
    local holder = display.newGroup()
    parentGroup:insert(holder)
    local mainTbl = _G.main
    local created = false
    if type(mainTbl) == "table" and type(mainTbl.button) == "table"
        and type(mainTbl.button.createItemIcon) == "function" and type(itemObj) == "table" then
        local ok, icon = pcall(mainTbl.button.createItemIcon, mainTbl.button, {
            parent = holder,
            id = itemObj.id,
            obj = itemObj,
            width = boxSize,
            iconWidth = boxSize * 0.90,
            notBg = true,
            notRare = true,
            notAction = true,
        })
        if ok and type(icon) == "table" then
            pcall(function()
                if icon.parent ~= holder then holder:insert(icon) end
                icon.x, icon.y = 0, 0
            end)
            created = true
        end
    end
    if not created then
        local card = newVanillaImage(holder, "image/interface/bg/slot_bg_ragged.png", 0, 0, boxSize * 0.82, boxSize * 0.82)
        if not card then
            local r = display.newRect(holder, 0, 0, boxSize * 0.78, boxSize * 0.78)
            r:setFillColor(0.32, 0.24, 0.15, 0.90)
        end
        local tag = supper(ssub(tostring(fallbackName or "?"), 1, 3))
        local lbl = display.newText(holder, tag, 0, 0, fontTitle(), max(14, floor(boxSize * 0.28)))
        lbl:setFillColor(0.16, 0.10, 0.04)
    end
    return holder
end

local function makeVerticalScroller(parent, cx, cy, sw, sh, contentH)
    local cont = display.newContainer(parent, sw, sh)
    cont.x, cont.y = cx, cy
    local inner = display.newGroup()
    cont:insert(inner)
    local scrollY = 0
    local maxScroll = max(0, contentH - sh)

    local function applyScroll(ny)
        scrollY = clamp(ny, -maxScroll, 0)
        inner.y = scrollY
    end

    if maxScroll > 4 then
        local trackX = sw * 0.5 - 7
        local track = display.newRect(cont, trackX, 0, 8, sh - 10)
        track:setFillColor(0.20, 0.14, 0.08, 0.35)
        local thumbH = max(34, floor((sh / max(sh, contentH)) * (sh - 10)))
        local thumb = display.newRect(cont, trackX, 0, 10, thumbH)
        thumb:setFillColor(0.68, 0.46, 0.18, 0.92)
        local origApply = applyScroll
        applyScroll = function(ny)
            origApply(ny)
            local ratio = (maxScroll > 0) and (-scrollY / maxScroll) or 0
            local topY = -(sh - 10) * 0.5 + thumbH * 0.5
            local span = (sh - 10) - thumbH
            thumb.y = topY + ratio * span
        end
        applyScroll(0)
        activeScrollTarget = {
            bounds = cont.contentBounds,
            scrollBy = function(delta)
                applyScroll(scrollY + delta)
            end,
        }
    end

    local dragBg = display.newRect(inner, 0, contentH * 0.5 - sh * 0.5, sw, max(sh, contentH))
    dragBg.isVisible = false
    dragBg.isHitTestable = true
    local startY, startScroll = 0, 0
    dragBg:addEventListener("touch", function(e)
        if maxScroll <= 0 then return false end
        if e.phase == "began" then
            startY = e.y
            startScroll = scrollY
            local stg = display.getCurrentStage and display.getCurrentStage()
            if stg and stg.setFocus then pcall(function() stg:setFocus(dragBg, e.id) end) end
            return true
        elseif e.phase == "moved" then
            applyScroll(startScroll + (e.y - startY))
            return true
        elseif e.phase == "ended" or e.phase == "cancelled" then
            local stg = display.getCurrentStage and display.getCurrentStage()
            if stg and stg.setFocus then pcall(function() stg:setFocus(nil, e.id) end) end
            return true
        end
        return false
    end)

    return cont, inner, sh
end

-- Computes layout metrics matched to Day R's stage coordinate system on 16:9, 20:9, and 4:3 screens.
-- Day R sets stage.x = (contentWidth - actualContentWidth) * 0.5 (which equals screenOriginX),
-- so stage-local screen origin is (screenOriginX - stage.x) == 0 instead of double-applying screenOriginX!
local function computeViewport(view)
    local stage = (type(display) == "table" and type(display.getCurrentStage) == "function") and display.getCurrentStage() or nil
    local stageX = (stage and tonumber(stage.x)) or 0
    local stageY = (stage and tonumber(stage.y)) or 0
    local rawOx = (type(display) == "table" and tonumber(display.screenOriginX)) or 0
    local rawOy = (type(display) == "table" and tonumber(display.screenOriginY)) or 0
    local ox = rawOx - stageX
    local oy = rawOy - stageY
    local aw = (type(display) == "table" and tonumber(display.actualContentWidth)) or tonumber(_G.SW) or 1920
    local ah = (type(display) == "table" and tonumber(display.actualContentHeight)) or tonumber(_G.SH) or 1080

    local topIn, leftIn, botIn, rightIn = 0, 0, 0, 0
    if type(display) == "table" and type(display.getSafeAreaInsets) == "function" then
        local okI, ti, li, bi, ri = pcall(display.getSafeAreaInsets)
        if okI then
            topIn = max(0, tonumber(ti) or 0)
            leftIn = max(0, tonumber(li) or 0)
            botIn = max(0, tonumber(bi) or 0)
            rightIn = max(0, tonumber(ri) or 0)
        end
    end
    local nw = tonumber(_G.NOTCH_WIDTH) or 0
    if leftIn == 0 and rightIn == 0 and nw > 0 then
        leftIn = nw
        rightIn = nw
    end

    local safeX = ox + leftIn
    local safeY = oy + topIn
    local safeW = aw - leftIn - rightIn
    local safeH = ah - topIn - botIn

    if view.simW and view.simH then
        local notch = max(0, tonumber(view.simNotch) or 0)
        local sw = min(aw, max(320, view.simW))
        local sh = min(ah, max(220, view.simH))
        local fullW = aw
        local fullH = ah
        aw, ah = sw, sh
        safeW = max(280, sw - notch * 2)
        safeH = sh
        safeX = ox + (fullW - sw) * 0.5 + notch
        safeY = oy + (fullH - sh) * 0.5
    end

    local baseS = clamp(min(safeW / 1720.0, safeH / 1000.0), 0.36, 1.22)
    -- A 6-inch phone shows the 1080-unit canvas at ~2.7 inches tall, so the same
    -- unit size reads far smaller than on a monitor: scale touch UI up 30%, but never
    -- past what keeps a ~1240 x 700 unit layout on screen.
    local plat = (type(system) == "table" and type(system.getInfo) == "function" and tostring(system.getInfo("platform") or "")) or ""
    local isMobile = (plat == "android" or plat == "ios") or (view.simW ~= nil and view.simH ~= nil)
    local S = baseS
    if isMobile then
        S = min(baseS * 1.30, safeW / 1240.0, safeH / 700.0)
        S = max(S, baseS)
    end
    return {
        ox = ox, oy = oy, aw = aw, ah = ah,
        stageX = stageX, stageY = stageY,
        safeX = safeX, safeY = safeY, safeW = safeW, safeH = safeH,
        cx = safeX + safeW * 0.5,
        cy = safeY + safeH * 0.5,
        S = S,
        hudS = baseS,
        isMobile = isMobile,
    }
end

-- ============================================================================
-- Shared compact layout helpers
-- ============================================================================

local PAPER = { 0.96, 0.89, 0.77, 1 }
local INK = { 0.14, 0.09, 0.04, 1 }
local INK_MUTED = { 0.34, 0.23, 0.11, 1 }
local INK_GOOD = { 0.10, 0.30, 0.05, 1 }
local TINT_GO = { 0.52, 0.88, 0.36, 1 }
local TINT_NEUTRAL = { 0.93, 0.84, 0.65, 1 }
local TINT_SOFT = { 0.88, 0.81, 0.66, 1 }
local TINT_WARN = { 0.92, 0.52, 0.44, 1 }
local TINT_GOLD = { 0.97, 0.83, 0.48, 1 }
local BTN_LONG = "image/interface/buttons/button_gray2.png"

-- Shrinks a single-line label until it fits the given width (freemono ~0.6em per glyph).
local function fitFont(str, fs, w, minFs)
    local n = max(1, visualCharLen(str))
    if n * fs * 0.60 > w then
        fs = max(minFs or 11, floor(w / (n * 0.60)))
    end
    return fs
end

-- Left-aligned (default) text whose box starts at `left` and spans `w`.
local function addText(parent, str, left, y, w, fs, opts)
    opts = opts or {}
    local t = display.newText({
        parent = parent,
        text = tostring(str or ""),
        x = left + w * 0.5,
        y = y,
        width = w,
        align = opts.align or "left",
        font = opts.font or fontBody(),
        fontSize = fs,
    })
    local c = opts.color or INK
    t:setFillColor(c[1], c[2], c[3], c[4] or 1)
    return t
end

local function adapterLabel(ad)
    if not ad then return tr("Wi-Fi / LAN", "Wi-Fi / Mạng LAN") end
    return isViLang() and ad.labelVi or ad.labelEn
end

-- Button with a bold action line and a short plain-language explanation under it.
local function makeTwoLineButton(parent, x, y, w, h, S, opts)
    local g = makeButton(parent, x, y, w, h, {
        sprite = opts.sprite,
        tint = opts.tint,
        disabled = opts.disabled,
        label = "",
        onTap = opts.onTap,
    })
    local ink = opts.disabled and { 0.28, 0.24, 0.20, 0.8 } or (opts.ink or INK)
    local tw = w - floor(30 * S)
    local titleFs = fitFont(opts.title, opts.titleSize or max(14, floor(25 * S)), tw, 12)
    local subFs = fitFont(opts.sub, opts.subSize or max(11, floor(18 * S)), tw, 10)
    local t1 = display.newText({
        parent = g, text = opts.title, x = 0, y = -floor(h * 0.16),
        width = tw, align = "center", font = fontTitle(), fontSize = titleFs,
    })
    t1:setFillColor(ink[1], ink[2], ink[3], ink[4] or 1)
    local t2 = display.newText({
        parent = g, text = opts.sub, x = 0, y = floor(h * 0.22),
        width = tw, align = "center", font = fontBody(), fontSize = subFs,
    })
    t2:setFillColor(ink[1], ink[2], ink[3], 0.78)
    return g
end

-- Numbered step header used on the start screen: (1) TITLE / one-line hint.
local function stepHeader(parent, left, top, w, S, num, title, hint)
    local bSz = floor(42 * S)
    local badge = display.newCircle(parent, left + bSz * 0.5, top + bSz * 0.5, bSz * 0.5)
    badge:setFillColor(0.30, 0.20, 0.10, 0.92)
    local n = display.newText({
        parent = parent, text = tostring(num), x = badge.x, y = badge.y,
        font = fontTitle(), fontSize = max(14, floor(25 * S)),
    })
    n:setFillColor(0.98, 0.92, 0.78)
    local tx = left + bSz + floor(14 * S)
    local tw = w - bSz - floor(14 * S)
    addText(parent, title, tx, top + floor(10 * S), tw, fitFont(title, max(15, floor(27 * S)), tw, 13), { font = fontTitle() })
    addText(parent, hint, tx, top + floor(37 * S), tw, fitFont(hint, max(11, floor(18 * S)), tw, 10), { color = INK_MUTED })
    return top + floor(64 * S)
end

local function sectionLabel(parent, left, y, w, S, str)
    return addText(parent, str, left, y, w, fitFont(str, max(13, floor(21 * S)), w, 11), { font = fontTitle(), color = INK })
end

-- ============================================================================
-- Sub-Views (Split into separate top-level functions for Lua 5.1 local headroom)
-- ============================================================================

local function drawHostColumn(view, g, cx, colW, colH, S)
    local ctrl = view.ctrl
    local Core = view.Core
    buildLeatherSheet(g, cx, 0, colW, colH, S, PAPER, false)

    local pad = floor(20 * S)
    local left = cx - colW * 0.5 + pad
    local w = colW - pad * 2
    local y = stepHeader(g, left, -colH * 0.5 + pad, w, S, 1,
        tr("HOST A ROOM", "TẠO PHÒNG"),
        tr("Pick how your friends will connect to you", "Chọn cách bạn bè kết nối tới bạn"))

    local onH = floor(112 * S)
    makeTwoLineButton(g, cx, y + onH * 0.5, w, onH, S, {
        sprite = BTN_LONG,
        tint = TINT_GO,
        title = tr("ONLINE ROOM (4G / INTERNET)", "PHÒNG ONLINE (4G / INTERNET)"),
        sub = tr("Recommended - any network, no extra app, 7-letter code",
            "Nên dùng - mọi mạng, không cần cài app, mã 7 ký tự"),
        onTap = function()
            view.pendingHostKind = "online"
            view.activeTab = "host_save_choice"
            view.render()
        end,
    })
    y = y + onH + floor(14 * S)

    local lanH = floor(96 * S)
    local helpW = floor(156 * S)
    local gap = floor(10 * S)
    local lanW = w - helpW - gap
    makeTwoLineButton(g, left + lanW * 0.5, y + lanH * 0.5, lanW, lanH, S, {
        sprite = BTN_LONG,
        tint = TINT_NEUTRAL,
        title = tr("WI-FI / P2P ROOM", "PHÒNG WI-FI / P2P"),
        sub = tr("Same Wi-Fi or Tailscale - 9-letter code",
            "Cùng Wi-Fi hoặc Tailscale - mã 9 ký tự"),
        onTap = function()
            view.pendingHostKind = "lan"
            view.activeTab = "host_save_choice"
            view.render()
        end,
    })
    makeTwoLineButton(g, left + w - helpW * 0.5, y + lanH * 0.5, helpW, lanH, S, {
        tint = TINT_SOFT,
        title = tr("HOW?", "CÁCH?"),
        sub = tr("setup guide", "hướng dẫn"),
        onTap = function()
            view.activeTab = "p2p_guide"
            view.render()
        end,
    })
    y = y + lanH + floor(14 * S)

    if Core.hasActiveOfflineParked(view.ModAPI) or Core.hasClientSoloBackup(view.ModAPI) then
        local rH = floor(54 * S)
        makeButton(g, cx, y + rH * 0.5, w, rH, {
            tint = TINT_SOFT,
            label = tr("RESTORE MY OFFLINE SAVE", "KHÔI PHỤC SAVE OFFLINE CHƠI ĐƠN"),
            fontSize = max(12, floor(20 * S)),
            onTap = function()
                local okR, errR = Core.restoreOfflineParkedSave(view.ModAPI, ctrl)
                if okR then
                    ctrl.setStatus(tr("Restored your personal Offline single-player save.", "Đã khôi phục bản lưu Offline chơi đơn của bạn."), false)
                else
                    ctrl.setStatus(tr("Restore error: ", "Lỗi khôi phục: ") .. tostring(errR), true)
                end
                view.render()
            end,
        })
    end

    local ad = (type(ctrl.getActiveAdapter) == "function" and ctrl.getActiveAdapter()) or nil
    local netStr = sformat(tr("Your network: %s (%s)", "Mạng của bạn: %s (%s)"),
        adapterLabel(ad), tostring((ad and ad.ip) or ctrl.localIp))
    addText(g, netStr, left, colH * 0.5 - pad - floor(8 * S), w,
        fitFont(netStr, max(11, floor(17 * S)), w, 10), { color = INK_MUTED })
end

local function drawJoinColumn(view, g, cx, colW, colH, S, promptInput)
    local ctrl = view.ctrl
    local Core = view.Core
    buildLeatherSheet(g, cx, 0, colW, colH, S, PAPER, false)

    local pad = floor(20 * S)
    local left = cx - colW * 0.5 + pad
    local w = colW - pad * 2
    local y = stepHeader(g, left, -colH * 0.5 + pad, w, S, 2,
        tr("JOIN A FRIEND", "VÀO PHÒNG BẠN BÈ"),
        tr("Type or paste the code your friend sent you", "Nhập hoặc dán mã bạn bè gửi cho bạn"))

    local function openCodeModal()
        promptInput(
            tr("FRIEND'S ROOM CODE", "MÃ PHÒNG CỦA BẠN BÈ"),
            ctrl.connectInput,
            tr("7-letter Online code, 9-letter Wi-Fi/P2P code, or an invite link",
                "Mã Online 7 ký tự, mã Wi-Fi/P2P 9 ký tự, hoặc link mời"),
            function(val)
                ctrl.connectInput = val
                ctrl.persistConfig()
                if val ~= "" then
                    ctrl.connectToHost(val)
                end
                view.render()
            end
        )
    end

    local rawTyped = tostring(ctrl.connectInput or "")
    local hasCode = (rawTyped ~= "")
    local parsed = hasCode and Core.parseSmartInvite and Core.parseSmartInvite(rawTyped) or nil
    local shown = rawTyped
    if parsed and parsed.kind == "relay_invite" then
        shown = parsed.roomCode .. tr(" (own server)", " (máy chủ riêng)")
    elseif #shown > 16 then
        shown = ssub(shown, 1, 16) .. "..."
    else
        shown = supper(shown)
    end

    local rowH = floor(70 * S)
    local joinW = floor(w * 0.34)
    local boxW = w - joinW - floor(10 * S)
    local boxLabel = hasCode and shown or tr("TAP TO ENTER CODE", "CHẠM ĐỂ NHẬP MÃ")
    makeButton(g, left + boxW * 0.5, y + rowH * 0.5, boxW, rowH, {
        sprite = BTN_LONG,
        tint = { 0.18, 0.13, 0.08, 0.96 },
        ink = hasCode and { 0.98, 0.88, 0.42, 1 } or { 0.92, 0.84, 0.68, 1 },
        label = boxLabel,
        font = fontMono(),
        fontSize = fitFont(boxLabel, max(15, floor((hasCode and 30 or 23) * S)), boxW - floor(24 * S), 12),
        onTap = openCodeModal,
    })
    makeButton(g, left + w - joinW * 0.5, y + rowH * 0.5, joinW, rowH, {
        sprite = BTN_LONG,
        tint = hasCode and TINT_GO or TINT_SOFT,
        label = tr("JOIN", "VÀO PHÒNG"),
        fontSize = max(15, floor(27 * S)),
        onTap = function()
            if not hasCode then
                openCodeModal()
            else
                ctrl.connectToHost(ctrl.connectInput)
                view.render()
            end
        end,
    })
    y = y + rowH + floor(24 * S)

    local scanW = floor(170 * S)
    local scanH = floor(48 * S)
    sectionLabel(g, left, y + scanH * 0.5, w - scanW - floor(12 * S), S, tr("ROOMS ON YOUR WI-FI", "PHÒNG TRÊN WI-FI CỦA BẠN"))
    makeButton(g, left + w - scanW * 0.5, y + scanH * 0.5, scanW, scanH, {
        tint = TINT_SOFT,
        label = tr("SCAN", "QUÉT LẠI"),
        fontSize = max(12, floor(20 * S)),
        onTap = function()
            ctrl.scanLanRooms()
            ctrl.setStatus(tr("Looking for rooms on your Wi-Fi...", "Đang tìm phòng trên Wi-Fi..."), false)
        end,
    })
    y = y + scanH + floor(10 * S)

    local man = view._manifest or Core.getCachedModManifest(view.ModAPI)
    local modCount = tonumber(man.gameplayModCount) or #(man.entries or {})
    local noteH = floor(34 * S)
    local listBot = colH * 0.5 - pad - noteH
    local listH = max(floor(64 * S), listBot - y)
    local listCy = y + listH * 0.5

    local rooms = {}
    for _, rm in pairs(ctrl.discoveredRooms or {}) do
        rooms[#rooms + 1] = rm
    end
    table.sort(rooms, function(a, b) return tostring(a.roomName) < tostring(b.roomName) end)

    if #rooms == 0 then
        drawSectionPanel(g, cx, listCy, w, listH, { 0.94, 0.87, 0.74, 0.70 }, { 0.34, 0.22, 0.10, 0.30 })
        addText(g, tr("No rooms found yet.\nOn 4G or a different Wi-Fi? Use a code above.",
            "Chưa thấy phòng nào.\nDùng 4G hoặc khác Wi-Fi? Hãy nhập mã ở trên."),
            left + floor(16 * S), listCy, w - floor(32 * S), max(11, floor(18 * S)),
            { align = "center", color = INK_MUTED })
    else
        local localHash = tostring(man.hash or "")
        local rH = floor(60 * S)
        local rGap = floor(8 * S)
        local _, inner = makeVerticalScroller(g, cx, listCy, w, listH, #rooms * (rH + rGap))
        for i = 1, #rooms do
            local rm = rooms[i]
            local ry = -listH * 0.5 + (i - 0.5) * (rH + rGap)
            local rmHash = tostring(rm.modHash or "")
            local worldOk = (rm.worldId == nil or rm.worldId == "" or rm.worldId == man.worldId)
            local modsOk = (rmHash ~= "" and ssub(localHash, 1, #rmHash) == rmHash and worldOk)
            local label = sformat("%s  (%d/%d)  %s",
                utf8Trim(rm.hostName or rm.roomName, 16),
                rm.players or 1, rm.maxPlayers or 16,
                modsOk and tr("- mods match", "- mod khớp") or tr("- different mods", "- khác mod"))
            makeButton(inner, 0, ry, w - floor(20 * S), rH, {
                sprite = BTN_LONG,
                tint = modsOk and TINT_GO or { 0.94, 0.66, 0.46, 1 },
                label = label,
                fontSize = max(12, floor(21 * S)),
                onTap = function()
                    ctrl.connectToHost(rm.ip .. ":" .. tostring(rm.tcpPort))
                    view.render()
                end,
            })
        end
    end

    local note = sformat(tr("Everyone needs the same %d mods to play together.", "Mọi người cần cùng %d mod để chơi chung."), modCount)
    addText(g, note, left, colH * 0.5 - pad - floor(8 * S), w, fitFont(note, max(11, floor(17 * S)), w, 10), { color = INK_MUTED })
end

local function drawOfflineView(view, bodyGrp, bodyW, bodyH, S, promptInput)
    local gap = floor(16 * S)
    local colW = floor((bodyW - gap) * 0.5)
    drawHostColumn(view, bodyGrp, -bodyW * 0.5 + colW * 0.5, colW, bodyH, S)
    drawJoinColumn(view, bodyGrp, bodyW * 0.5 - colW * 0.5, colW, bodyH, S, promptInput)
end

-- 1a) Host Save Mode Choice: separate Online save vs importing current Offline save
local function drawHostSaveChoiceView(view, bodyGrp, bodyW, bodyH, S)
    local ctrl = view.ctrl
    local Core = view.Core
    buildLeatherSheet(bodyGrp, 0, 0, bodyW, bodyH, S, PAPER, false)

    local pad = floor(24 * S)
    local left = -bodyW * 0.5 + pad
    local w = bodyW - pad * 2
    local y = -bodyH * 0.5 + pad

    local isOnlineKind = (view.pendingHostKind ~= "lan")
    local kindTag = isOnlineKind
        and tr("OPENING: ONLINE ROOM (4G / INTERNET)", "ĐANG MỞ: PHÒNG ONLINE (4G / INTERNET)")
        or tr("OPENING: WI-FI / P2P ROOM", "ĐANG MỞ: PHÒNG WI-FI / P2P")
    addText(bodyGrp, kindTag, left, y + floor(12 * S), w, fitFont(kindTag, max(14, floor(24 * S)), w, 12),
        { font = fontTitle(), color = INK_GOOD })
    y = y + floor(34 * S)

    local infoH = floor(68 * S)
    drawSectionPanel(bodyGrp, 0, y + infoH * 0.5, w, infoH, { 0.94, 0.88, 0.74, 0.92 }, { 0.34, 0.22, 0.10, 0.36 })
    local infoTxt = tr(
        "Online mode uses a separate save so your Offline single-player save is never overwritten.\nWhen you leave the room, your Offline save returns automatically.",
        "Chế độ Online dùng bản lưu riêng để không bao giờ ghi đè Save Offline chơi đơn.\nKhi bạn rời phòng, Save Offline chơi đơn sẽ tự động khôi phục."
    )
    addText(bodyGrp, infoTxt, left + floor(16 * S), y + infoH * 0.5, w - floor(32 * S), max(11, floor(18 * S)), { color = INK_MUTED })
    y = y + infoH + floor(16 * S)

    local hasCoop, coopMeta = Core.hasCoopHostSave(view.ModAPI)
    local offSum = Core.getCurrentOrParkedOfflineSummary(view.ModAPI)
    local offLv = tonumber(offSum and offSum.level) or 1
    local offItems = tonumber(offSum and offSum.itemStacks) or 0

    local function launchChosenMode(saveMode)
        view.activeTab = "room"
        if isOnlineKind then
            ctrl.startOnlineHost(nil, saveMode)
        else
            ctrl.startHost(nil, saveMode)
        end
        view.render()
    end

    local btnH = floor(hasCoop and 90 * S or 106 * S)
    local gap = floor(14 * S)

    local sepTitle = hasCoop
        and sformat(tr("CONTINUE SEPARATE ONLINE SAVE (LV.%d)", "TIẾP TỤC SAVE ONLINE RIÊNG (LV.%d)"), tonumber(coopMeta and coopMeta.level) or 1)
        or tr("START NEW SEPARATE ONLINE SAVE (LV.1)", "TẠO SAVE ONLINE RIÊNG MỚI (LV.1)")
    local sepSub = hasCoop
        and tr("Play your dedicated Online character - Offline save stays untouched", "Dùng nhân vật Online riêng của bạn - giữ nguyên Save Offline")
        or tr("Start fresh in Online mode at Lv.1 - Offline save stays untouched", "Bắt đầu nhân vật Online riêng từ Lv.1 - giữ nguyên Save Offline")
    makeTwoLineButton(bodyGrp, 0, y + btnH * 0.5, w, btnH, S, {
        sprite = BTN_LONG,
        tint = TINT_GO,
        title = sepTitle,
        sub = sepSub,
        onTap = function()
            launchChosenMode("coop_separate")
        end,
    })
    y = y + btnH + gap

    local impTitle = sformat(
        tr("IMPORT CURRENT OFFLINE SAVE INTO ONLINE (LV.%d)", "NHẬP SAVE OFFLINE HIỆN TẠI VÀO ONLINE (LV.%d)"),
        offLv
    )
    local impSub = sformat(
        tr("Copy your Offline survivor (%d item types) into Online mode as Host", "Sao chép nhân vật Offline (%d loại đồ) sang chế độ Online làm Chủ phòng"),
        offItems
    )
    makeTwoLineButton(bodyGrp, 0, y + btnH * 0.5, w, btnH, S, {
        sprite = BTN_LONG,
        tint = TINT_GOLD,
        title = impTitle,
        sub = impSub,
        onTap = function()
            launchChosenMode("import_offline")
        end,
    })
    y = y + btnH + gap

    if hasCoop then
        local rstH = floor(74 * S)
        makeTwoLineButton(bodyGrp, 0, y + rstH * 0.5, w, rstH, S, {
            sprite = BTN_LONG,
            tint = TINT_SOFT,
            title = tr("RESET & START FRESH ONLINE SAVE (LV.1)", "TẠO LẠI NHÂN VẬT ONLINE MỚI (LV.1)"),
            sub = tr("Replace previous Online save with a new Lv.1 character (Offline save stays safe)", "Thay Save Online cũ bằng nhân vật Online Lv.1 mới (Save Offline vẫn an toàn)"),
            onTap = function()
                launchChosenMode("coop_new")
            end,
        })
    end
end

-- 1b) Connection help: built-in 4G relay vs. Tailscale / Radmin virtual LAN
local function drawP2pGuideView(view, bodyGrp, bodyW, bodyH, S)
    local ctrl = view.ctrl
    local ftrH = floor(64 * S)
    local gap = floor(16 * S)
    local cardH = bodyH - ftrH - gap
    local cardCy = -bodyH * 0.5 + cardH * 0.5
    local halfW = floor((bodyW - gap) * 0.5)
    local pad = floor(22 * S)

    local ad = (type(ctrl.getActiveAdapter) == "function" and ctrl.getActiveAdapter()) or nil
    local netLine = sformat("%s (%s)", adapterLabel(ad), tostring((ad and ad.ip) or ctrl.localIp or "127.0.0.1"))

    local cards = {
        {
            x = -bodyW * 0.5 + halfW * 0.5,
            paper = { 0.88, 0.95, 0.78, 1 },
            titleColor = INK_GOOD,
            title = tr("A. ONLINE ROOM - EASIEST", "A. PHÒNG ONLINE - DỄ NHẤT"),
            sub = tr("Works on 4G/5G and any Wi-Fi. No app to install.", "Chạy trên 4G/5G và mọi Wi-Fi. Không cần cài app."),
            body = tr(
                "1. Host taps ONLINE ROOM.\n2. Send friends the 7-letter code (e.g. HJR-WP3R).\n3. Friends tap JOIN A FRIEND and enter it.\n\nIf it says the server is busy, use method B.",
                "1. Chủ phòng bấm PHÒNG ONLINE.\n2. Gửi mã 7 ký tự cho bạn bè (vd. HJR-WP3R).\n3. Bạn bè bấm VÀO PHÒNG BẠN BÈ rồi nhập mã.\n\nNếu báo máy chủ bận, hãy dùng cách B."
            ),
        },
        {
            x = bodyW * 0.5 - halfW * 0.5,
            paper = PAPER,
            titleColor = INK,
            title = tr("B. TAILSCALE / RADMIN - BACKUP", "B. TAILSCALE / RADMIN - DỰ PHÒNG"),
            sub = tr("A free app makes a private network between you.", "App miễn phí tạo mạng riêng giữa các bạn."),
            body = tr(
                "1. Install Tailscale (or Radmin VPN) on every device, same account/group.\n2. Host taps WI-FI / P2P ROOM and shares the 9-letter code.\n3. Wrong network shown? Tap SWITCH NETWORK in the room.\n\nThis device now: " .. netLine,
                "1. Cài Tailscale (hoặc Radmin VPN) trên mọi máy, cùng tài khoản/nhóm.\n2. Chủ phòng bấm PHÒNG WI-FI / P2P và gửi mã 9 ký tự.\n3. Sai mạng? Bấm ĐỔI MẠNG trong phòng.\n\nMáy này đang dùng: " .. netLine
            ),
        },
    }

    for i = 1, #cards do
        local c = cards[i]
        buildLeatherSheet(bodyGrp, c.x, cardCy, halfW, cardH, S, c.paper, false)
        local left = c.x - halfW * 0.5 + pad
        local w = halfW - pad * 2
        local top = cardCy - cardH * 0.5 + pad
        addText(bodyGrp, c.title, left, top + floor(14 * S), w, fitFont(c.title, max(14, floor(26 * S)), w, 12),
            { font = fontTitle(), color = c.titleColor })
        addText(bodyGrp, c.sub, left, top + floor(46 * S), w, fitFont(c.sub, max(11, floor(18 * S)), w, 10), { color = INK_MUTED })
        local div = display.newRect(bodyGrp, c.x, top + floor(70 * S), w, max(2, floor(2.5 * S)))
        div:setFillColor(0.30, 0.20, 0.10, 0.35)
        local bodyTxt = addText(bodyGrp, c.body, left, top + floor(84 * S), w, max(12, floor(21 * S)))
        pcall(function() bodyTxt.anchorY = 0 end)
    end

    local ftrY = bodyH * 0.5 - ftrH * 0.5
    local bGap = floor(12 * S)
    local bW = floor((bodyW - bGap * 2) / 3)
    local x0 = -bodyW * 0.5 + bW * 0.5
    makeButton(bodyGrp, x0, ftrY, bW, ftrH, {
        sprite = BTN_LONG,
        tint = TINT_GO,
        label = tr("GET TAILSCALE", "TẢI TAILSCALE"),
        fontSize = max(13, floor(23 * S)),
        onTap = function()
            if type(system) == "table" and type(system.openURL) == "function" then
                pcall(system.openURL, "https://tailscale.com/download")
            end
            ctrl.setStatus("https://tailscale.com/download", false)
        end,
    })
    makeButton(bodyGrp, x0 + bW + bGap, ftrY, bW, ftrH, {
        sprite = BTN_LONG,
        tint = TINT_NEUTRAL,
        label = tr("RE-CHECK NETWORK", "KIỂM TRA LẠI MẠNG"),
        fontSize = max(13, floor(23 * S)),
        onTap = function()
            local nad = ctrl.refreshAdapters(true)
            ctrl.setStatus(tr("Network: ", "Mạng: ") .. adapterLabel(nad) .. " (" .. tostring(nad and nad.ip or ctrl.localIp) .. ")", false)
            view.render()
        end,
    })
    makeButton(bodyGrp, x0 + (bW + bGap) * 2, ftrY, bW, ftrH, {
        sprite = BTN_LONG,
        tint = TINT_NEUTRAL,
        label = tr("OPEN WI-FI / P2P ROOM", "MỞ PHÒNG WI-FI / P2P"),
        fontSize = max(13, floor(23 * S)),
        onTap = function()
            view.pendingHostKind = "lan"
            view.activeTab = "host_save_choice"
            view.render()
        end,
    })
end

local function drawRoomCodeStrip(view, bodyGrp, bodyW, stripY, stripH, S, promptInput)
    local ctrl = view.ctrl
    local Core = view.Core
    buildLeatherSheet(bodyGrp, 0, stripY, bodyW, stripH, S, { 0.90, 0.86, 0.71, 1 }, false)

    local netName = tr("Wi-Fi / LAN", "Wi-Fi / LAN")
    if ctrl.isRelaySession then
        netName = tr("Online (4G / Internet)", "Online (4G / Internet)")
    elseif type(ctrl.getActiveAdapter) == "function" then
        netName = adapterLabel(ctrl.getActiveAdapter())
    end
    local roster = ctrl.squadRoster or {}
    local pending = (ctrl.roomCode == "" or ctrl.roomCode == "..." or ctrl.clientConnecting)
    local codeValue = pending and tr("CONNECTING...", "ĐANG KẾT NỐI...") or ctrl.roomCode

    local canSwitchNet = (ctrl.mode == "host" and not ctrl.isRelaySession and type(ctrl.adapters) == "table" and #ctrl.adapters > 1)
    local btnH = floor(62 * S)
    local bGap = floor(10 * S)
    local leaveW = floor(170 * S)
    local copyW = floor(200 * S)
    local swW = canSwitchNet and floor(210 * S) or 0
    local btnsW = leaveW + copyW + swW + bGap * (canSwitchNet and 2 or 1)
    local pad = floor(22 * S)
    local left = -bodyW * 0.5 + pad
    local infoW = max(floor(240 * S), bodyW - btnsW - pad * 3)

    local sub = sformat("%s  |  %s  |  %d/%d %s",
        tr("ROOM CODE", "MÃ PHÒNG"), netName, max(1, #roster), Core.MAX_PEERS or 16, tr("players", "người chơi"))
    addText(bodyGrp, sub, left, stripY - floor(24 * S), infoW, fitFont(sub, max(11, floor(18 * S)), infoW, 10), { color = INK_MUTED })
    addText(bodyGrp, codeValue, left, stripY + floor(14 * S), infoW,
        fitFont(codeValue, max(18, floor(42 * S)), infoW, 16), { font = fontMono(), color = INK_GOOD })

    local x = bodyW * 0.5 - pad - leaveW * 0.5
    makeButton(bodyGrp, x, stripY, leaveW, btnH, {
        tint = TINT_WARN,
        label = tr("LEAVE", "RỜI PHÒNG"),
        fontSize = max(13, floor(23 * S)),
        onTap = function()
            if ctrl.autoSyncSaves and Core.isInOfflineGame() then
                pcall(ctrl.pushSaveToHost, true)
            end
            ctrl.stopAll(tr("Left the co-op room.", "Đã rời phòng chơi chung."), false)
            view.render()
        end,
    })
    x = x - leaveW * 0.5 - bGap - copyW * 0.5
    makeButton(bodyGrp, x, stripY, copyW, btnH, {
        tint = TINT_GOLD,
        disabled = pending,
        label = tr("COPY CODE", "SAO CHÉP MÃ"),
        fontSize = max(13, floor(23 * S)),
        onTap = function()
            local shareStr, isCustomInvite = ctrl.roomCode, false
            if type(ctrl.buildShareableInvite) == "function" then
                shareStr, isCustomInvite = ctrl.buildShareableInvite()
            end
            if tryClipboardCopy(shareStr) then
                local msg = isCustomInvite
                    and (tr("Copied invite link + code: ", "Đã sao chép link mời + mã: ") .. ctrl.roomCode)
                    or (tr("Copied room code: ", "Đã sao chép mã phòng: ") .. ctrl.roomCode)
                ctrl.pushToast(msg, 3.2)
                ctrl.setStatus(msg, false)
            else
                promptInput(
                    tr("SHARE THIS WITH FRIENDS", "GỬI MÃ NÀY CHO BẠN BÈ"),
                    shareStr,
                    isCustomInvite
                        and tr("Send this whole line (your own server + room code):", "Gửi nguyên dòng này (máy chủ riêng + mã phòng):")
                        or tr("Read or copy this code to your friends:", "Đọc hoặc sao chép mã này gửi bạn bè:"),
                    function() end
                )
            end
        end,
    })
    if canSwitchNet then
        x = x - copyW * 0.5 - bGap - swW * 0.5
        makeButton(bodyGrp, x, stripY, swW, btnH, {
            tint = TINT_SOFT,
            label = tr("SWITCH NETWORK", "ĐỔI MẠNG"),
            fontSize = max(12, floor(21 * S)),
            onTap = function()
                local nextAd = ctrl.cycleAdapterCode()
                if nextAd then
                    ctrl.setStatus(tr("Room code now uses ", "Mã phòng giờ dùng ") .. adapterLabel(nextAd) .. ": " .. tostring(nextAd.roomCode), false)
                end
                view.render()
            end,
        })
    end
end

local function drawPlayerRow(view, inner, m, ry, rowW, rowH, S, myX, myY)
    local ctrl = view.ctrl
    local Core = view.Core
    local Bridge = view.Bridge
    local mainTbl = _G.main
    local isMe = (m.id == ctrl.playerId)

    local rowBg = display.newRect(inner, 0, ry, rowW, rowH)
    if isMe then
        rowBg:setFillColor(0.30, 0.50, 0.20, 0.22)
    else
        rowBg:setFillColor(0.24, 0.16, 0.08, 0.13)
    end

    local avSz = floor(rowH * 0.78)
    local avX = -rowW * 0.5 + avSz * 0.5 + floor(12 * S)
    newVanillaImage(inner, "image/character/bg.png", avX, ry, avSz, avSz)
    newVanillaImage(inner, Core.resolveArmorVisuals(m.armorId, m.armorIconId, m), avX, ry, avSz * 0.82, avSz * 0.82)

    local isHostAdmin = (ctrl.mode == "host" and not isMe)
    local actions = {}
    if not isMe then
        actions[#actions + 1] = {
            label = tr("MAP", "BẢN ĐỒ"), tint = TINT_SOFT,
            onTap = function()
                UI.closeWindow(view)
                if mainTbl and mainTbl.map and type(mainTbl.map.move) == "function" and tonumber(m.x) and tonumber(m.y) then
                    pcall(mainTbl.map.move, mainTbl.map, { x = tonumber(m.x), y = tonumber(m.y), time = 350 })
                end
            end,
        }
        actions[#actions + 1] = {
            label = "CHAT", tint = { 0.68, 0.88, 0.52, 1 },
            onTap = function()
                UI.closeWindow(view)
                if Bridge then Bridge.openNativeChat(m.name) end
            end,
        }
        actions[#actions + 1] = {
            label = tr("GIFT", "TẶNG ĐỒ"), tint = TINT_GOLD,
            onTap = function()
                view.selectedPeerId = m.id
                view.activeTab = "trade"
                view.render()
            end,
        }
        if isHostAdmin then
            actions[#actions + 1] = {
                label = tr("KICK", "ĐUỔI"), tint = TINT_WARN,
                onTap = function()
                    ctrl.kickPeer(m.id)
                    view.render()
                end,
            }
        end
    end

    local actW = floor(132 * S)
    local actGap = floor(8 * S)
    local actH = floor(rowH * 0.66)
    local x = rowW * 0.5 - floor(12 * S) - actW * 0.5
    for i = #actions, 1, -1 do
        local a = actions[i]
        makeButton(inner, x, ry, actW, actH, {
            tint = a.tint,
            label = a.label,
            fontSize = fitFont(a.label, max(12, floor(20 * S)), actW - floor(18 * S), 10),
            onTap = a.onTap,
        })
        x = x - actW - actGap
    end

    local textLeft = avX + avSz * 0.5 + floor(16 * S)
    local textRight = (#actions > 0) and (x + actW * 0.5 - floor(8 * S)) or (rowW * 0.5 - floor(16 * S))
    local textW = max(floor(160 * S), textRight - textLeft)

    local nameStr = sformat("%s  Lv.%d", tostring(m.name or m.id), tonumber(m.level) or 1)
    addText(inner, nameStr, textLeft, ry - floor(14 * S), textW, fitFont(nameStr, max(13, floor(24 * S)), textW, 11), { font = fontTitle() })

    local trsp = tostring(m.transport or "On Foot")
    if trsp == "On Foot" then trsp = tr("On foot", "Đi bộ") end
    local whereStr = isMe
        and (tr("You", "Bạn") .. (m.role == "HOST" and tr(" - host", " - chủ phòng") or "") .. "  |  " .. trsp)
        or sformat(tr("%.1f km away  |  %s", "Cách %.1f km  |  %s"),
            Core.distanceKm(myX, myY, tonumber(m.x) or 0, tonumber(m.y) or 0), trsp)
    addText(inner, whereStr, textLeft, ry + floor(17 * S), textW, fitFont(whereStr, max(11, floor(18 * S)), textW, 10), { color = INK_MUTED })
end

-- Highlighted Host approval card for a friend asking to bring their Offline Save into the room
local function drawImportRequestCard(view, inner, req, ry, rowW, cardH, S)
    local ctrl = view.ctrl
    drawSectionPanel(inner, 0, ry, rowW, cardH, { 0.99, 0.91, 0.66, 0.97 }, { 0.72, 0.44, 0.08, 0.85 })

    local btnH = floor(cardH * 0.66)
    local btnW = floor(164 * S)
    local gap = floor(10 * S)
    local rejX = rowW * 0.5 - floor(12 * S) - btnW * 0.5
    local accX = rejX - btnW - gap

    makeButton(inner, rejX, ry, btnW, btnH, {
        tint = TINT_WARN,
        label = tr("REJECT", "TỪ CHỐI"),
        fontSize = fitFont(tr("REJECT", "TỪ CHỐI"), max(12, floor(21 * S)), btnW - floor(16 * S), 10),
        onTap = function()
            ctrl.respondOfflineSaveImport(req.playerId, false)
            view.render()
        end,
    })
    makeButton(inner, accX, ry, btnW, btnH, {
        tint = TINT_GO,
        label = tr("ACCEPT", "CHẤP NHẬN"),
        fontSize = fitFont(tr("ACCEPT", "CHẤP NHẬN"), max(12, floor(21 * S)), btnW - floor(16 * S), 10),
        onTap = function()
            ctrl.respondOfflineSaveImport(req.playerId, true)
            view.render()
        end,
    })

    local textLeft = -rowW * 0.5 + floor(18 * S)
    local textRight = accX - btnW * 0.5 - floor(14 * S)
    local textW = max(floor(180 * S), textRight - textLeft)

    local l1 = sformat(
        tr("SAVE REQUEST: %s wants to import their Offline Save", "YÊU CẦU SAVE: %s muốn đưa Save Offline vào phòng"),
        tostring(req.playerName or req.playerId)
    )
    local trsp = tostring(req.transport or "On Foot")
    if trsp == "On Foot" then trsp = tr("On foot", "Đi bộ") end
    local l2 = sformat(
        tr("Level %d  |  %d item types  |  %s", "Cấp %d  |  %d loại đồ  |  %s"),
        tonumber(req.level) or 1, tonumber(req.itemStacks) or 0, trsp
    )
    addText(inner, l1, textLeft, ry - floor(15 * S), textW, fitFont(l1, max(13, floor(22 * S)), textW, 11), { font = fontTitle(), color = INK })
    addText(inner, l2, textLeft, ry + floor(17 * S), textW, fitFont(l2, max(11, floor(18 * S)), textW, 10), { color = INK_MUTED })
end

-- Compact Client bar allowing a joined player to ask Host permission to import their Offline Save
local function drawClientImportBar(view, inner, ry, rowW, barH, S)
    local ctrl = view.ctrl
    local Core = view.Core
    drawSectionPanel(inner, 0, ry, rowW, barH, { 0.96, 0.91, 0.77, 0.94 }, { 0.42, 0.28, 0.12, 0.50 })

    local offSum = Core.getCurrentOrParkedOfflineSummary(view.ModAPI)
    local offLv = tonumber(offSum and offSum.level) or 1
    local state = tostring(ctrl.importReqState or "idle")

    local btnW = floor(260 * S)
    local btnH = floor(barH * 0.68)
    local btnX = rowW * 0.5 - floor(12 * S) - btnW * 0.5
    local textLeft = -rowW * 0.5 + floor(18 * S)
    local textW = max(floor(180 * S), (btnX - btnW * 0.5 - floor(14 * S)) - textLeft)

    local msg, btnLbl, btnTint, btnDisabled
    if state == "accepted" then
        msg = tr("Your Offline Save was accepted & synced into this room.", "Save Offline của bạn đã được Chủ phòng đồng ý và đồng bộ.")
        btnLbl = tr("SYNCED", "ĐÃ ĐỒNG BỘ")
        btnTint = TINT_GO
        btnDisabled = true
    elseif state == "pending" then
        msg = tr("Waiting for Host to accept or reject your Offline Save...", "Đang chờ Chủ phòng chấp nhận hoặc từ chối Save Offline...")
        btnLbl = tr("WAITING...", "ĐANG CHỜ...")
        btnTint = TINT_SOFT
        btnDisabled = true
    elseif state == "rejected" then
        msg = tr("Host declined your Offline Save. Playing with room Online save.", "Chủ phòng đã từ chối Save Offline. Đang chơi Save Online của phòng.")
        btnLbl = tr("ASK AGAIN", "XIN LẠI")
        btnTint = TINT_GOLD
        btnDisabled = false
    else
        msg = sformat(
            tr("Using separate Online save. Ask Host to bring Offline Save (Lv.%d)?", "Đang dùng Save Online riêng. Xin Chủ phòng đưa Save Offline (Lv.%d) vào?"),
            offLv
        )
        btnLbl = tr("REQUEST IMPORT", "XIN ĐƯA SAVE VÀO")
        btnTint = TINT_GOLD
        btnDisabled = false
    end

    addText(inner, msg, textLeft, ry, textW, fitFont(msg, max(11, floor(19 * S)), textW, 10), { color = INK })
    makeButton(inner, btnX, ry, btnW, btnH, {
        tint = btnTint,
        disabled = btnDisabled,
        label = btnLbl,
        fontSize = fitFont(btnLbl, max(12, floor(20 * S)), btnW - floor(20 * S), 10),
        onTap = function()
            ctrl.requestImportOfflineSave()
            view.render()
        end,
    })
end

-- 2) Connected room: code strip, Host approval cards / player list / Client import bar, shortcut bar
local function drawConnectedView(view, bodyGrp, bodyW, bodyH, S, promptInput)
    local ctrl = view.ctrl
    local Core = view.Core
    local Bridge = view.Bridge

    local stripH = floor(108 * S)
    drawRoomCodeStrip(view, bodyGrp, bodyW, -bodyH * 0.5 + stripH * 0.5, stripH, S, promptInput)

    local ftrH = floor(64 * S)
    local gap = floor(10 * S)
    local listTop = -bodyH * 0.5 + stripH + gap
    local listBot = bodyH * 0.5 - ftrH - gap
    local listH = max(floor(140 * S), listBot - listTop)
    local listCy = (listTop + listBot) * 0.5
    buildLeatherSheet(bodyGrp, 0, listCy, bodyW, listH, S, PAPER, false)

    local roster = ctrl.squadRoster or {}
    local pendingReqs = (ctrl.mode == "host" and type(ctrl.pendingImportRequests) == "table") and ctrl.pendingImportRequests or {}
    local showClientImport = (ctrl.mode == "client" and Core.hasActiveOfflineParked(view.ModAPI))
    local mainTbl = _G.main
    local myPos = mainTbl and mainTbl.character and mainTbl.character.table and mainTbl.character.table.position
    local myX = (type(myPos) == "table" and tonumber(myPos.x)) or 0
    local myY = (type(myPos) == "table" and tonumber(myPos.y)) or 0

    local tipStr = nil
    if #roster <= 1 and ctrl.mode == "host" then
        tipStr = tr(
            "Waiting for friends. Send them the room code above.\nYou can close this window and keep playing - you will see a message when someone joins.",
            "Đang chờ bạn bè. Hãy gửi mã phòng ở trên cho họ.\nBạn có thể đóng cửa sổ này và chơi tiếp - sẽ có thông báo khi có người vào."
        )
    elseif #roster >= 2 and #roster <= 4 then
        tipStr = tr(
            "Tips: close this window to see friends move on the map.  GIFT sends items.\nStand next to a friend before a battle to fight together.",
            "Mẹo: đóng cửa sổ để thấy bạn bè di chuyển trên bản đồ.  TẶNG ĐỒ để gửi đồ.\nĐứng cạnh bạn bè trước khi vào trận để đánh cùng nhau."
        )
    end

    local reqH = floor(86 * S)
    local rowH = floor(80 * S)
    local rowGap = floor(8 * S)
    local impBarH = showClientImport and floor(76 * S) or 0
    local tipH = tipStr and floor(96 * S) or 0
    local innerPad = floor(10 * S)
    local contentH = innerPad
        + #pendingReqs * (reqH + rowGap)
        + max(1, #roster) * (rowH + rowGap)
        + (showClientImport and (impBarH + rowGap) or 0)
        + tipH
    local scrollerH = listH - floor(16 * S)
    local scrollW = bodyW - floor(20 * S)
    local _, inner = makeVerticalScroller(bodyGrp, 0, listCy, scrollW, scrollerH, contentH)
    local rowW = scrollW - floor(24 * S)

    local cursorY = -scrollerH * 0.5 + innerPad
    for i = 1, #pendingReqs do
        drawImportRequestCard(view, inner, pendingReqs[i], cursorY + reqH * 0.5, rowW, reqH, S)
        cursorY = cursorY + reqH + rowGap
    end

    for i = 1, #roster do
        drawPlayerRow(view, inner, roster[i], cursorY + rowH * 0.5, rowW, rowH, S, myX, myY)
        cursorY = cursorY + rowH + rowGap
    end

    if showClientImport then
        drawClientImportBar(view, inner, cursorY + impBarH * 0.5, rowW, impBarH, S)
        cursorY = cursorY + impBarH + rowGap
    end

    if tipStr then
        local ty = cursorY + tipH * 0.5
        drawSectionPanel(inner, 0, ty, rowW, tipH - floor(8 * S), { 0.93, 0.87, 0.73, 0.85 }, { 0.36, 0.24, 0.12, 0.35 })
        addText(inner, tipStr, -rowW * 0.5 + floor(18 * S), ty, rowW - floor(36 * S), max(11, floor(19 * S)), { color = INK_MUTED })
    end

    local ftrY = bodyH * 0.5 - ftrH * 0.5
    local inboxCnt = #(ctrl.inboxParcels or {})
    local bGap = floor(12 * S)
    local bW = floor((bodyW - bGap * 3) / 4)
    local x0 = -bodyW * 0.5 + bW * 0.5
    local footer = {
        {
            label = tr("OPEN CHAT", "MỞ CHAT"), tint = TINT_GO,
            onTap = function()
                UI.closeWindow(view)
                if Bridge then Bridge.openNativeChat() end
            end,
        },
        {
            label = (inboxCnt > 0) and sformat(tr("PARCELS (%d NEW)", "BƯU KIỆN (%d MỚI)"), inboxCnt) or tr("PARCELS", "BƯU KIỆN"),
            tint = (inboxCnt > 0) and TINT_GOLD or TINT_NEUTRAL,
            onTap = function()
                UI.closeWindow(view)
                if Bridge then Bridge.openNativeGifts() end
            end,
        },
        {
            label = tr("SEND ITEMS", "GỬI ĐỒ"), tint = TINT_NEUTRAL,
            onTap = function()
                view.activeTab = "trade"
                view.render()
            end,
        },
        {
            label = tr("SAVE NOW", "LƯU NGAY"), tint = { 0.82, 0.88, 0.70, 1 },
            onTap = function()
                ctrl.pushSaveToHost(false)
            end,
        },
    }
    for i = 1, #footer do
        local f = footer[i]
        makeButton(bodyGrp, x0 + (i - 1) * (bW + bGap), ftrY, bW, ftrH, {
            sprite = BTN_LONG,
            tint = f.tint,
            label = f.label,
            fontSize = fitFont(f.label, max(13, floor(23 * S)), bW - floor(24 * S), 11),
            onTap = f.onTap,
        })
    end
end

-- 3) Send items: recipient + amount row, then the backpack list
local function drawQuickTradeView(view, bodyGrp, bodyW, bodyH, S)
    local ctrl = view.ctrl
    local Core = view.Core
    local Bridge = view.Bridge

    local peers = {}
    for i = 1, #(ctrl.squadRoster or {}) do
        local m = ctrl.squadRoster[i]
        if m.id ~= ctrl.playerId then peers[#peers + 1] = m end
    end
    local selOk = false
    for i = 1, #peers do
        if peers[i].id == view.selectedPeerId then selOk = true break end
    end
    if not selOk then
        view.selectedPeerId = peers[1] and peers[1].id or nil
    end
    local toName = tr("nobody yet", "chưa có ai")
    for i = 1, #peers do
        if peers[i].id == view.selectedPeerId then
            toName = tostring(peers[i].name)
            break
        end
    end

    local barH = floor(62 * S)
    local barY = -bodyH * 0.5 + barH * 0.5
    local gap = floor(10 * S)
    local inboxCnt = #(ctrl.inboxParcels or {})
    local inboxW = floor(220 * S)
    local qtyLblW = floor(120 * S)
    local qBtnW = floor(92 * S)
    local qtyW = qtyLblW + #QTY_PRESETS * (qBtnW + gap)
    local recipW = max(floor(260 * S), bodyW - inboxW - qtyW - gap * 2)

    local toLabel = tr("TO: ", "GỬI CHO: ") .. toName .. ((#peers > 1) and tr("  (tap to change)", "  (chạm để đổi)") or "")
    makeButton(bodyGrp, -bodyW * 0.5 + recipW * 0.5, barY, recipW, barH, {
        tint = TINT_NEUTRAL,
        label = toLabel,
        fontSize = fitFont(toLabel, max(13, floor(23 * S)), recipW - floor(24 * S), 11),
        onTap = function()
            if #peers > 1 then
                local idx = 1
                for i = 1, #peers do
                    if peers[i].id == view.selectedPeerId then idx = i break end
                end
                view.selectedPeerId = peers[(idx % #peers) + 1].id
                view.render()
            end
        end,
    })

    local qx = -bodyW * 0.5 + recipW + gap
    addText(bodyGrp, tr("AMOUNT", "SỐ LƯỢNG"), qx, barY, qtyLblW, fitFont(tr("AMOUNT", "SỐ LƯỢNG"), max(12, floor(20 * S)), qtyLblW, 10),
        { font = fontTitle(), align = "center" })
    qx = qx + qtyLblW + gap
    for qi = 1, #QTY_PRESETS do
        local qv = QTY_PRESETS[qi]
        makeButton(bodyGrp, qx + qBtnW * 0.5, barY, qBtnW, barH, {
            tint = (view.sendQty == qv) and TINT_GO or TINT_SOFT,
            label = "x" .. tostring(qv),
            fontSize = max(13, floor(23 * S)),
            onTap = function()
                view.sendQty = qv
                view.render()
            end,
        })
        qx = qx + qBtnW + gap
    end

    local inLabel = (inboxCnt > 0) and sformat(tr("INBOX (%d)", "HÒM ĐỒ (%d)"), inboxCnt) or tr("MY INBOX", "HÒM ĐỒ")
    makeButton(bodyGrp, bodyW * 0.5 - inboxW * 0.5, barY, inboxW, barH, {
        tint = (inboxCnt > 0) and TINT_GOLD or TINT_SOFT,
        label = inLabel,
        fontSize = fitFont(inLabel, max(13, floor(22 * S)), inboxW - floor(20 * S), 11),
        onTap = function()
            UI.closeWindow(view)
            if Bridge then Bridge.openNativeGifts() end
        end,
    })

    local tipY = barY + barH * 0.5 + floor(20 * S)
    local tip = tr("Tip: you can also drop any item on the ground and tap the parcel button to send it.",
        "Mẹo: bạn cũng có thể vứt đồ xuống đất rồi bấm nút gói hàng để gửi.")
    addText(bodyGrp, tip, -bodyW * 0.5 + floor(6 * S), tipY, bodyW - floor(12 * S),
        fitFont(tip, max(11, floor(18 * S)), bodyW - floor(12 * S), 10), { color = INK_MUTED })

    local listTop = tipY + floor(20 * S)
    local listH = max(floor(120 * S), bodyH * 0.5 - listTop)
    local listCy = listTop + listH * 0.5
    buildLeatherSheet(bodyGrp, 0, listCy, bodyW, listH, S, PAPER, false)

    local items = Core.listTradableInventory()
    if #items == 0 then
        addText(bodyGrp, tr("Your backpack has no spare items. Unequipped items you carry show up here.",
            "Balo chưa có đồ dư. Đồ bạn mang theo mà chưa trang bị sẽ hiện ở đây."),
            -bodyW * 0.5 + floor(40 * S), listCy, bodyW - floor(80 * S), max(13, floor(22 * S)), { align = "center", color = INK_MUTED })
        return
    end

    local rowH = floor(76 * S)
    local rowGap = floor(8 * S)
    local shown = min(#items, 80)
    local scrollerH = listH - floor(16 * S)
    local scrollW = bodyW - floor(20 * S)
    local _, inner = makeVerticalScroller(bodyGrp, 0, listCy, scrollW, scrollerH, shown * (rowH + rowGap) + floor(12 * S))
    local rowW = scrollW - floor(24 * S)
    local canSend = (#peers > 0)

    for i = 1, shown do
        local it = items[i]
        local ry = -scrollerH * 0.5 + floor(8 * S) + (i - 0.5) * (rowH + rowGap)
        local rBg = display.newRect(inner, 0, ry, rowW, rowH)
        rBg:setFillColor(0.24, 0.16, 0.08, 0.13)

        local icSz = floor(rowH * 0.84)
        local ic = createItemIconBox(inner, it.obj, icSz, it.name)
        ic.x, ic.y = -rowW * 0.5 + icSz * 0.5 + floor(12 * S), ry

        local sendCount = min(it.count, view.sendQty or 1)
        local sendW = floor(190 * S)
        local lblLeft = ic.x + icSz * 0.5 + floor(16 * S)
        local lblW = max(floor(160 * S), rowW * 0.5 - sendW - floor(28 * S) - lblLeft)
        local nameStr = sformat(tr("%s   (have %d)", "%s   (có %d)"), it.name, it.count)
        addText(inner, nameStr, lblLeft, ry, lblW, fitFont(nameStr, max(13, floor(23 * S)), lblW, 11), { font = fontTitle() })

        makeButton(inner, rowW * 0.5 - sendW * 0.5 - floor(12 * S), ry, sendW, floor(rowH * 0.74), {
            tint = canSend and TINT_GO or { 0.75, 0.72, 0.66, 0.7 },
            disabled = not canSend,
            label = sformat(tr("SEND x%d", "GỬI x%d"), sendCount),
            fontSize = max(13, floor(22 * S)),
            onTap = function()
                if view.selectedPeerId then
                    ctrl.sendParcel(view.selectedPeerId, it.id, sendCount)
                    view.render()
                end
            end,
        })
    end
end

-- One explained setting: name + one-line meaning on the left, current value button on the right.
local function drawSettingCell(g, cx, cy, w, h, S, cell)
    drawSectionPanel(g, cx, cy, w, h, { 0.98, 0.92, 0.80, 0.95 }, { 0.34, 0.22, 0.10, 0.40 })
    local pad = floor(16 * S)
    local btnW = floor(min(w * 0.40, 230 * S))
    local btnH = floor(min(h - 18 * S, 56 * S))
    local left = cx - w * 0.5 + pad
    local tw = w - btnW - pad * 3
    addText(g, cell.title, left, cy - floor(14 * S), tw, fitFont(cell.title, max(13, floor(22 * S)), tw, 11), { font = fontTitle() })
    addText(g, cell.desc, left, cy + floor(16 * S), tw, fitFont(cell.desc, max(11, floor(17 * S)), tw, 10), { color = INK_MUTED })
    makeButton(g, cx + w * 0.5 - pad - btnW * 0.5, cy, btnW, btnH, {
        tint = cell.tint or TINT_NEUTRAL,
        label = cell.value,
        font = cell.mono and fontMono() or nil,
        fontSize = fitFont(cell.value, max(12, floor(21 * S)), btnW - floor(20 * S), 10),
        onTap = cell.onTap,
    })
end

-- 4) Settings: explained 2-column grid, then the characters saved on the host
local function drawSettingsVaultView(view, bodyGrp, bodyW, bodyH, S, promptInput)
    local ctrl = view.ctrl
    local Core = view.Core

    local hasPw = (tostring(ctrl.roomPassword or "") ~= "")
    local isCustomRelay = (Core.normalizeRelayUrl(ctrl.relayUrl) ~= Core.DEFAULT_RELAY_URL)

    local cells = {
        {
            title = tr("Room password", "Mật khẩu phòng"),
            desc = tr("Friends must type it to join your room", "Bạn bè phải nhập mới vào được phòng bạn"),
            value = hasPw and tr("ON - CHANGE", "BẬT - ĐỔI") or tr("OFF - SET", "TẮT - ĐẶT"),
            tint = hasPw and { 0.66, 0.88, 0.48, 1 } or TINT_NEUTRAL,
            onTap = function()
                promptInput(
                    tr("ROOM PASSWORD (OPTIONAL)", "MẬT KHẨU PHÒNG (TÙY CHỌN)"),
                    ctrl.roomPassword,
                    tr("Leave empty for an open room. Joining a locked room? Type its password here.",
                        "Để trống nếu không khóa. Vào phòng có khóa? Nhập mật khẩu của phòng đó tại đây."),
                    function(val)
                        local clean = sgsub(sgsub(tostring(val or ""), "^%s+", ""), "%s+$", "")
                        ctrl.roomPassword = ssub(clean, 1, 24)
                        ctrl.persistConfig()
                        view.render()
                    end
                )
            end,
        },
        {
            title = tr("Online server", "Máy chủ Online"),
            desc = tr("Keep Default unless you run your own", "Giữ Mặc định trừ khi bạn tự chạy máy chủ"),
            value = isCustomRelay and tr("CUSTOM", "RIÊNG") or tr("DEFAULT", "MẶC ĐỊNH"),
            tint = isCustomRelay and { 0.78, 0.86, 0.96, 1 } or TINT_NEUTRAL,
            onTap = function()
                promptInput(
                    tr("ONLINE SERVER ADDRESS", "ĐỊA CHỈ MÁY CHỦ ONLINE"),
                    isCustomRelay and ctrl.relayUrl or "",
                    tr("Paste your https://... address. Clear it and confirm to go back to Default.",
                        "Dán địa chỉ https://... Xóa trống rồi ĐỒNG Ý để về Mặc định."),
                    function(val)
                        ctrl.relayUrl = Core.normalizeRelayUrl(val)
                        ctrl.persistConfig()
                        view.render()
                    end
                )
            end,
        },
        {
            title = tr("Save PIN", "Mã PIN lưu"),
            desc = tr("Protects your character stored on a host", "Bảo vệ nhân vật bạn lưu trên máy chủ phòng"),
            value = tr("CHANGE ****", "ĐỔI ****"),
            onTap = function()
                promptInput(tr("SAVE PIN", "MÃ PIN LƯU"), ctrl.pin,
                    tr("Only you can load your saved character with this PIN", "Chỉ bạn tải được nhân vật đã lưu bằng mã PIN này"),
                    function(val)
                        local clean = sgsub(tostring(val or ""), "%s+", "")
                        if clean ~= "" then
                            ctrl.pin = ssub(clean, 1, 12)
                            ctrl.persistConfig()
                        end
                        view.render()
                    end)
            end,
        },
        {
            title = tr("Player ID", "Mã người chơi"),
            desc = tr("How hosts recognise your saved character", "Để máy chủ phòng nhận ra nhân vật của bạn"),
            value = ssub(tostring(ctrl.playerId), 1, 14),
            mono = true,
            onTap = function()
                promptInput(tr("PLAYER ID", "MÃ NGƯỜI CHƠI"), ctrl.playerId,
                    tr("Change only to reuse a character saved under another ID", "Chỉ đổi khi muốn dùng nhân vật đã lưu bằng mã khác"),
                    function(val)
                        ctrl.playerId = Core.sanitizeId(val, ctrl.playerId)
                        ctrl.persistConfig()
                        view.render()
                    end)
            end,
        },
        {
            title = tr("Wi-Fi port", "Cổng Wi-Fi"),
            desc = tr("Change only if another app uses it", "Chỉ đổi khi app khác đang dùng cổng này"),
            value = tostring(ctrl.tcpPort),
            mono = true,
            onTap = function()
                promptInput(tr("WI-FI / LAN PORT", "CỔNG WI-FI / LAN"), tostring(ctrl.tcpPort),
                    tr("Default 47895. Use a number from 1024 to 65534.", "Mặc định 47895. Dùng số từ 1024 đến 65534."),
                    function(val)
                        local p = tonumber(val)
                        if p and p >= 1024 and p <= 65534 then
                            ctrl.tcpPort = floor(p)
                            if not ctrl.isRelaySession then
                                ctrl.roomCode = Core.encodeRoomCode(ctrl.localIp, ctrl.tcpPort) or ""
                            end
                            ctrl.persistConfig()
                        end
                        view.render()
                    end)
            end,
        },
        {
            title = tr("Connection help", "Trợ giúp kết nối"),
            desc = tr("4G, Tailscale and Radmin step by step", "4G, Tailscale và Radmin từng bước"),
            value = tr("OPEN", "MỞ"),
            tint = TINT_SOFT,
            onTap = function()
                ctrl.refreshAdapters(true)
                view.activeTab = "p2p_guide"
                view.render()
            end,
        },
    }

    local gap = floor(12 * S)
    local cellW = floor((bodyW - gap) * 0.5)
    local cellH = floor(84 * S)
    local rows = math.ceil(#cells / 2)
    for i = 1, #cells do
        local col = (i - 1) % 2
        local row = floor((i - 1) / 2)
        local cx = -bodyW * 0.5 + cellW * 0.5 + col * (cellW + gap)
        local cy = -bodyH * 0.5 + cellH * 0.5 + row * (cellH + gap)
        drawSettingCell(bodyGrp, cx, cy, cellW, cellH, S, cells[i])
    end

    local secTop = -bodyH * 0.5 + rows * (cellH + gap) + floor(8 * S)
    sectionLabel(bodyGrp, -bodyW * 0.5 + floor(6 * S), secTop + floor(14 * S), bodyW * 0.5, S,
        tr("CHARACTERS SAVED ON THE HOST", "NHÂN VẬT ĐÃ LƯU TRÊN MÁY CHỦ PHÒNG"))
    local secHint = tr("Progress is backed up here automatically while you play together.",
        "Tiến trình được tự động sao lưu tại đây khi chơi chung.")
    addText(bodyGrp, secHint, -bodyW * 0.5 + floor(6 * S), secTop + floor(42 * S), bodyW - floor(12 * S),
        fitFont(secHint, max(11, floor(17 * S)), bodyW - floor(12 * S), 10), { color = INK_MUTED })

    local listTop = secTop + floor(62 * S)
    local listH = max(floor(100 * S), bodyH * 0.5 - listTop)
    local listCy = listTop + listH * 0.5
    buildLeatherSheet(bodyGrp, 0, listCy, bodyW, listH, S, PAPER, false)

    local profiles = (ctrl.mode == "client" and ctrl.clientHostInfo and ctrl.clientHostInfo.vaultProfiles)
        or Core.listHostVaultProfiles(view.ModAPI)

    if #profiles == 0 then
        addText(bodyGrp, tr("Nothing saved yet. When friends join your room, their characters appear here (about 30 KB each).",
            "Chưa có gì. Khi bạn bè vào phòng của bạn, nhân vật của họ sẽ hiện ở đây (khoảng 30 KB mỗi người)."),
            -bodyW * 0.5 + floor(40 * S), listCy, bodyW - floor(80 * S), max(12, floor(20 * S)), { align = "center", color = INK_MUTED })
        return
    end

    local rowH = floor(62 * S)
    local rowGap = floor(6 * S)
    local scrollerH = listH - floor(16 * S)
    local scrollW = bodyW - floor(20 * S)
    local _, inner = makeVerticalScroller(bodyGrp, 0, listCy, scrollW, scrollerH, #profiles * (rowH + rowGap) + floor(12 * S))
    local rowW = scrollW - floor(24 * S)

    for i = 1, #profiles do
        local pf = profiles[i]
        local ry = -scrollerH * 0.5 + floor(8 * S) + (i - 0.5) * (rowH + rowGap)
        local rBg = display.newRect(inner, 0, ry, rowW, rowH)
        rBg:setFillColor(0.24, 0.16, 0.08, 0.13)

        local isMine = (pf.playerId == ctrl.playerId)
        local canLoad = isMine and ctrl.mode ~= "idle"
        local btnW = canLoad and floor(210 * S) or 0
        local tw = rowW - btnW - floor(48 * S)
        local kb = (tonumber(pf.totalBytes) or 0) / 1024.0
        local line = sformat("%s%s  |  Lv.%d  |  %.0f KB",
            tostring(pf.playerName or pf.playerId), isMine and tr(" (you)", " (bạn)") or "", tonumber(pf.level) or 1, kb)
        addText(inner, line, -rowW * 0.5 + floor(18 * S), ry, tw, fitFont(line, max(12, floor(21 * S)), tw, 10))

        if canLoad then
            makeButton(inner, rowW * 0.5 - btnW * 0.5 - floor(12 * S), ry, btnW, floor(rowH * 0.76), {
                tint = TINT_NEUTRAL,
                label = tr("LOAD MY SAVE", "TẢI BẢN LƯU"),
                fontSize = max(12, floor(20 * S)),
                onTap = function()
                    ctrl.pullSaveFromHost(ctrl.playerId)
                end,
            })
        end
    end
end

-- Content height each page actually needs (nil = use the full window, e.g. long item list).
-- Mirrors the fixed sizes used by the draw functions above.
local function preferredBodyH(view, tab, inSettings, S)
    local ctrl = view.ctrl
    local Core = view.Core
    if tab == "trade" then
        return nil
    elseif tab == "p2p_guide" then
        return floor(430 * S)
    elseif tab == "host_save_choice" then
        return floor(450 * S)
    elseif inSettings then
        local profiles = (ctrl.mode == "client" and ctrl.clientHostInfo and ctrl.clientHostInfo.vaultProfiles)
            or (Core.listHostVaultProfilesCached and Core.listHostVaultProfilesCached(view.ModAPI, 5.0))
            or Core.listHostVaultProfiles(view.ModAPI)
        local rowsShown = clamp(#profiles, 1, 5)
        return floor((3 * 96 + 70 + 28 + rowsShown * 68) * S)
    elseif ctrl.mode == "idle" then
        local hasSolo = Core.hasActiveOfflineParked(view.ModAPI) or Core.hasClientSoloBackup(view.ModAPI)
        return floor((hasSolo and 500 or 470) * S)
    end
    local n = clamp(#(ctrl.squadRoster or {}), 1, 6)
    local reqN = (ctrl.mode == "host" and type(ctrl.pendingImportRequests) == "table") and min(3, #ctrl.pendingImportRequests) or 0
    local hasImpBar = (ctrl.mode == "client" and Core.hasActiveOfflineParked(view.ModAPI))
    local hasTip = (n <= 1 and ctrl.mode == "host") or (n >= 2 and n <= 4)
    return floor((108 + 10 + 26 + reqN * 94 + n * 88 + (hasImpBar and 84 or 0) + (hasTip and 96 or 0) + 10 + 64) * S)
end

-- 5) Oversized Mobile-Friendly Native + Touch Keypad Input Modal
local function drawInputModal(view, root, vp)
    local modal = view.inputModal
    if not modal then return end
    local S = vp.S
    local mw = min(vp.safeW - floor(36 * S), max(420, floor(1240 * S)))
    local mh = min(vp.safeH - floor(28 * S), max(320, floor(760 * S)))

    local dim = display.newRect(root, vp.ox + vp.aw * 0.5, vp.oy + vp.ah * 0.5, vp.aw + 160, vp.ah + 160)
    dim:setFillColor(0, 0, 0, 0.72)
    dim:addEventListener("touch", function() return true end)
    dim:addEventListener("tap", function() return true end)

    local mGrp = display.newGroup()
    root:insert(mGrp)
    mGrp.x, mGrp.y = vp.cx, vp.cy
    buildLeatherSheet(mGrp, 0, 0, mw, mh, S, { 0.98, 0.91, 0.80, 1 }, true)

    local ttl = display.newText({
        parent = mGrp,
        text = tostring(modal.title or "INPUT"),
        x = 0,
        y = -mh * 0.5 + floor(44 * S),
        width = mw - floor(60 * S),
        align = "center",
        font = fontTitle(),
        fontSize = max(17, floor(32 * S)),
    })
    ttl:setFillColor(0.14, 0.09, 0.04)

    local hint = display.newText({
        parent = mGrp,
        text = tostring(modal.hint or ""),
        x = 0,
        y = -mh * 0.5 + floor(92 * S),
        width = mw - floor(60 * S),
        align = "center",
        font = fontBody(),
        fontSize = max(12, floor(21 * S)),
    })
    hint:setFillColor(0.26, 0.17, 0.08)

    local valBoxH = floor(76 * S)
    local valBoxY = -mh * 0.5 + floor(162 * S)
    local valBg = display.newRect(mGrp, 0, valBoxY, mw - floor(72 * S), valBoxH)
    valBg:setFillColor(0.15, 0.10, 0.05, 0.92)

    local valLbl = display.newText({
        parent = mGrp,
        text = tostring(modal.buffer or ""),
        x = 0,
        y = valBoxY,
        width = mw - floor(96 * S),
        align = "center",
        font = fontMono(),
        fontSize = max(18, floor(34 * S)),
    })
    valLbl:setFillColor(0.99, 0.91, 0.52)

    local function syncBuf(newStr)
        modal.buffer = ssub(tostring(newStr or ""), 1, 192)
        valLbl.text = modal.buffer
        if view.nativeField then
            pcall(function() view.nativeField.text = modal.buffer end)
        end
    end

    if type(native) == "table" and type(native.newTextField) == "function" then
        -- Solar2D places native.newTextField in stage-local coordinates (inheriting stage.x), matching vp.cx/vp.cy directly.
        local okNf, nf = pcall(native.newTextField, vp.cx, vp.cy + valBoxY, mw - floor(80 * S), valBoxH - floor(6 * S))
        if okNf and nf then
            view.nativeField = nf
            -- The native field draws its own text; showing the Lua label too left a
            -- ghosted duplicate behind it on Android.
            valLbl.isVisible = false
            pcall(function()
                nf.text = modal.buffer
                nf.size = max(16, floor(26 * S))
                nf:addEventListener("userInput", function(ev)
                    if ev.phase == "editing" and ev.target then
                        modal.buffer = ssub(tostring(ev.target.text or ""), 1, 192)
                        valLbl.text = modal.buffer
                    elseif ev.phase == "submitted" then
                        local doneFn = modal.onConfirm
                        local res = modal.buffer
                        view.destroyNativeField()
                        view.inputModal = nil
                        if type(doneFn) == "function" then doneFn(res) end
                        view.render()
                    end
                end)
                if native.setKeyboardFocus then
                    native.setKeyboardFocus(nf)
                end
            end)
        end
    end

    -- Big thumb-sized keypad keys filling the modal body cleanly
    local padTop = valBoxY + valBoxH * 0.5 + floor(18 * S)
    local btnH = floor(78 * S)
    local btnY = mh * 0.5 - btnH * 0.5 - floor(22 * S)
    local padBot = btnY - btnH * 0.5 - floor(16 * S)
    local padAvailH = max(floor(140 * S), padBot - padTop)
    local keyGapY = floor(8 * S)
    local keyH = floor((padAvailH - keyGapY * (#KEYPAD_ROWS_CODE - 1)) / #KEYPAD_ROWS_CODE)
    local padW = mw - floor(72 * S)
    local keyStepX = floor(padW / 10)

    for r = 1, #KEYPAD_ROWS_CODE do
        local row = KEYPAD_ROWS_CODE[r]
        local ry = padTop + keyH * 0.5 + (r - 1) * (keyH + keyGapY)
        for c = 1, #row do
            local ch = row[c]
            local kx = -padW * 0.5 + (c - 0.5) * keyStepX
            makeButton(mGrp, kx, ry, keyStepX - floor(6 * S), keyH, {
                tint = { 0.93, 0.84, 0.65, 1 },
                label = ch,
                font = fontMono(),
                fontSize = max(15, floor(28 * S)),
                onTap = function()
                    syncBuf(modal.buffer .. ch)
                end,
            })
        end
    end

    local actGap = floor(12 * S)
    local actW = floor((padW - actGap * 3) / 4)
    local ax0 = -padW * 0.5 + actW * 0.5
    makeButton(mGrp, ax0, btnY, actW, btnH, {
        tint = { 0.90, 0.72, 0.56, 1 },
        label = tr("DEL 1", "XÓA 1"),
        fontSize = max(13, floor(23 * S)),
        onTap = function()
            if #modal.buffer > 0 then
                syncBuf(ssub(modal.buffer, 1, #modal.buffer - 1))
            end
        end,
    })
    makeButton(mGrp, ax0 + (actW + actGap), btnY, actW, btnH, {
        tint = { 0.92, 0.60, 0.48, 1 },
        label = tr("CLEAR ALL", "XÓA HẾT"),
        fontSize = max(13, floor(23 * S)),
        onTap = function()
            syncBuf("")
        end,
    })
    makeButton(mGrp, ax0 + (actW + actGap) * 2, btnY, actW, btnH, {
        tint = { 0.86, 0.80, 0.68, 1 },
        label = tr("CANCEL", "HỦY BỎ"),
        fontSize = max(13, floor(23 * S)),
        onTap = function()
            view.destroyNativeField()
            view.inputModal = nil
            view.render()
        end,
    })
    makeButton(mGrp, ax0 + (actW + actGap) * 3, btnY, actW, btnH, {
        tint = { 0.52, 0.88, 0.36, 1 },
        label = tr("CONFIRM", "ĐỒNG Ý"),
        fontSize = max(14, floor(25 * S)),
        onTap = function()
            local doneFn = modal.onConfirm
            local res = modal.buffer
            view.destroyNativeField()
            view.inputModal = nil
            if type(doneFn) == "function" then doneFn(res) end
            view.render()
        end,
    })
end

-- ============================================================================
-- Main UI Constructor & Public Methods
-- ============================================================================
function UI.create(ModAPI, Core, ctrl, Bridge)
    local view = {
        ModAPI = ModAPI,
        Core = Core,
        ctrl = ctrl,
        Bridge = Bridge,
        isOpen = false,
        activeTab = "room",
        pendingHostKind = "online",
        sendQty = 5,
        selectedPeerId = nil,
        inputModal = nil,
        mapPlayerCard = nil,
        nativeField = nil,
        rootGroup = nil,
        hudGroup = nil,
        _lastHudSig = nil,
        simW = nil,
        simH = nil,
        simNotch = 0,
    }

    function view.destroyNativeField()
        if view.nativeField then
            pcall(function()
                if native and native.setKeyboardFocus then native.setKeyboardFocus(nil) end
                view.nativeField:removeSelf()
            end)
            view.nativeField = nil
        end
    end

    function view.promptInput(title, initialVal, hintText, onConfirm)
        view.destroyNativeField()
        view.inputModal = {
            title = title,
            buffer = tostring(initialVal or ""),
            hint = hintText or "",
            onConfirm = onConfirm,
        }
        if not view.isOpen then
            UI.openWindow(view, "room")
        else
            view.render()
        end
    end

    function view.render()
        view.destroyNativeField()
        activeScrollTarget = nil
        if view.rootGroup then
            pcall(function() view.rootGroup:removeSelf() end)
            view.rootGroup = nil
        end
        if not view.isOpen then return end
        activeOpenView = view

        local vp = computeViewport(view)
        local S = vp.S
        local root = display.newGroup()
        view.rootGroup = root
        -- Live in the mod loader's shared overlay layer (kept above the game HUD) so other
        -- mods' HUD pills drawn there cannot cover this window; keepOnTop re-asserts order.
        local overlay = (ModAPI and type(ModAPI.getOverlayLayer) == "function" and ModAPI.getOverlayLayer()) or nil
        if overlay and type(overlay.insert) == "function" then
            pcall(overlay.insert, overlay, root)
        end
        pcall(function() root:toFront() end)

        local backdrop = display.newRect(root, vp.ox + vp.aw * 0.5, vp.oy + vp.ah * 0.5, vp.aw + 160, vp.ah + 160)
        backdrop:setFillColor(0, 0, 0, 0.64)
        backdrop:addEventListener("touch", function() return true end)
        backdrop:addEventListener("tap", function()
            if not view.inputModal then
                UI.closeWindow(view)
            end
            return true
        end)

        local margin = vp.isMobile and floor(22 * S) or floor(24 * S)
        local winW = min(vp.safeW - margin, floor(1820 * S))
        local edge = floor(24 * S)
        local hdrH = floor(64 * S)
        local tab = view.activeTab
        local inSettings = (tab == "settings" or tab == "vault")

        -- Status line
        local statusRaw = tostring(ctrl.statusText or "")
        if ctrl.mode == "idle" and not ctrl.statusIsError and (
            statusRaw == ""
            or statusRaw == "Ready to host or join friends on Wi-Fi / LAN."
            or statusRaw == "Sẵn sàng tạo phòng hoặc vào phòng bạn bè qua Wi-Fi / LAN."
            or statusRaw == "Ready to host or join friends on Wi-Fi, 4G Online, or P2P."
            or statusRaw == "Sẵn sàng tạo phòng hoặc vào phòng qua Wi-Fi, 4G Online, hoặc P2P."
            or statusRaw == "Ready to play on 4G / Internet, Wi-Fi, or Tailscale P2P."
            or statusRaw == "Sẵn sàng tạo phòng hoặc vào phòng bạn bè qua 4G Online, Wi-Fi, hoặc P2P."
        ) then
            statusRaw = (tab == "room" or tab == nil)
                and tr("Not in a room. Host one on the left or join a friend on the right.",
                    "Chưa vào phòng. Tạo phòng bên trái hoặc vào phòng bạn bè bên phải.")
                or tr("Not in a room yet.", "Chưa vào phòng.")
        end
        local stW = winW - edge * 2
        local isLongErr = (ctrl.statusIsError and visualCharLen(statusRaw) * floor(19 * S) * 0.6 > stW)
        local statusH = floor((isLongErr and 56 or 36) * S)


        -- Size the window to the page so short pages are not mostly empty parchment.
        local maxWinH = min(vp.safeH - margin, floor(976 * S))
        local chromeH = edge + hdrH + floor(20 * S) + statusH
        local prefBodyH = preferredBodyH(view, tab, inSettings, S)
        local winH = maxWinH
        if prefBodyH then
            winH = min(maxWinH, chromeH + prefBodyH)
        end

        local winGrp = display.newGroup()
        root:insert(winGrp)
        winGrp.x, winGrp.y = vp.cx, vp.cy
        buildLeatherSheet(winGrp, 0, 0, winW, winH, S, { 0.98, 0.90, 0.79, 1 }, true)

        local man = Core.getCachedModManifest(view.ModAPI)
        view._manifest = man

        local isSubPage = inSettings or tab == "trade" or tab == "p2p_guide" or tab == "host_save_choice"
        local pageTitle = tr("PLAY WITH FRIENDS", "CHƠI CÙNG BẠN BÈ")
        if inSettings then
            pageTitle = tr("SETTINGS", "CÀI ĐẶT")
        elseif tab == "trade" then
            pageTitle = tr("SEND ITEMS", "GỬI ĐỒ")
        elseif tab == "p2p_guide" then
            pageTitle = tr("HOW TO CONNECT", "CÁCH KẾT NỐI")
        elseif tab == "host_save_choice" then
            pageTitle = tr("CHOOSE ONLINE SAVE", "CHỌN BẢN LƯU ONLINE")
        end

        -- Header: [BACK] title ............ [NAME] [SETTINGS] [X]
        local hdrY = -winH * 0.5 + edge * 0.5 + hdrH * 0.5
        local btnH = floor(54 * S)
        local gap = floor(10 * S)
        local closeW = floor(64 * S)
        local setW = floor(178 * S)
        local nameW = floor(300 * S)
        local right = winW * 0.5 - edge

        makeButton(winGrp, right - closeW * 0.5, hdrY, closeW, btnH, {
            tint = TINT_WARN,
            label = "X",
            fontSize = max(15, floor(27 * S)),
            onTap = function()
                UI.closeWindow(view)
            end,
        })
        right = right - closeW - gap
        if not inSettings then
            makeButton(winGrp, right - setW * 0.5, hdrY, setW, btnH, {
                tint = TINT_SOFT,
                label = tr("SETTINGS", "CÀI ĐẶT"),
                fontSize = max(13, floor(21 * S)),
                onTap = function()
                    view.activeTab = "settings"
                    view.render()
                end,
            })
            right = right - setW - gap
        end
        local nameLbl = tr("NAME: ", "TÊN: ") .. utf8Trim(ctrl.playerName, 16)
        makeButton(winGrp, right - nameW * 0.5, hdrY, nameW, btnH, {
            tint = TINT_NEUTRAL,
            label = nameLbl,
            fontSize = fitFont(nameLbl, max(13, floor(21 * S)), nameW - floor(22 * S), 11),
            onTap = function()
                view.promptInput(
                    tr("YOUR NAME", "TÊN CỦA BẠN"),
                    ctrl.playerName,
                    tr("Shown to friends on the map and in chat", "Hiện cho bạn bè trên bản đồ và trong chat"),
                    function(val)
                        ctrl.setPlayerName(val)
                        view.render()
                    end
                )
            end,
        })
        right = right - nameW - gap

        local left = -winW * 0.5 + edge
        if isSubPage then
            local backW = floor(150 * S)
            makeButton(winGrp, left + backW * 0.5, hdrY, backW, btnH, {
                tint = TINT_SOFT,
                label = tr("< BACK", "< QUAY LẠI"),
                fontSize = fitFont(tr("< BACK", "< QUAY LẠI"), max(13, floor(21 * S)), backW - floor(18 * S), 11),
                onTap = function()
                    view.activeTab = "room"
                    view.render()
                end,
            })
            left = left + backW + floor(16 * S)
        end
        local titleW = max(floor(120 * S), right - left - floor(8 * S))
        addText(winGrp, pageTitle, left, hdrY, titleW, fitFont(pageTitle, max(16, floor(31 * S)), titleW, 13), { font = fontTitle() })

        local div = display.newRect(winGrp, 0, hdrY + hdrH * 0.5 + floor(2 * S), winW - edge * 2, max(2, floor(3 * S)))
        div:setFillColor(0.24, 0.15, 0.07, 0.50)

        local bodyTop = hdrY + hdrH * 0.5 + floor(12 * S)
        local bodyBot = winH * 0.5 - edge * 0.5 - statusH - floor(8 * S)
        local bodyH = max(floor(240 * S), bodyBot - bodyTop)
        local bodyW = winW - edge * 2
        local bodyGrp = display.newGroup()
        winGrp:insert(bodyGrp)
        bodyGrp.x, bodyGrp.y = 0, (bodyTop + bodyBot) * 0.5

        if tab == "trade" then
            drawQuickTradeView(view, bodyGrp, bodyW, bodyH, S)
        elseif tab == "p2p_guide" then
            drawP2pGuideView(view, bodyGrp, bodyW, bodyH, S)
        elseif tab == "host_save_choice" and ctrl.mode == "idle" then
            drawHostSaveChoiceView(view, bodyGrp, bodyW, bodyH, S)
        elseif inSettings then
            drawSettingsVaultView(view, bodyGrp, bodyW, bodyH, S, view.promptInput)
        elseif ctrl.mode == "idle" then
            drawOfflineView(view, bodyGrp, bodyW, bodyH, S, view.promptInput)
        else
            drawConnectedView(view, bodyGrp, bodyW, bodyH, S, view.promptInput)
        end

        local stY = winH * 0.5 - edge * 0.5 - statusH * 0.5 - floor(4 * S)
        addText(winGrp, statusRaw, -stW * 0.5, stY, stW,
            isLongErr and max(11, floor(17 * S)) or fitFont(statusRaw, max(12, floor(19 * S)), stW, 11),
            { align = "center", color = ctrl.statusIsError and { 0.72, 0.10, 0.06, 1 } or { 0.20, 0.13, 0.06, 1 } })

        if view.inputModal then
            drawInputModal(view, root, vp)
        end
        pcall(function() root:toFront() end)
    end

    ctrl.onChange = function(kind)
        if view.isOpen and not view.inputModal and kind ~= "telemetry" then
            view.render()
        end
        UI.updateHudAndMapOverlay(view)
    end

    return view
end

function UI.setBridge(view, bridge)
    view.Bridge = bridge
end

function UI.openWindow(view, tabId)
    if tabId == "squad" then tabId = "room" end
    if _G.MercenaryCompanion and type(_G.MercenaryCompanion.closeDossier) == "function" then
        pcall(_G.MercenaryCompanion.closeDossier)
    end
    view.activeTab = tabId or view.activeTab or "room"
    view.isOpen = true
    activeOpenView = view
    view.ctrl.autoScanEnabled = true
    if view.ctrl.mode == "idle" then
        view.ctrl.scanLanRooms()
    end
    UI.updateHudAndMapOverlay(view)
    view.render()
end

function UI.closeWindow(view)
    view.destroyNativeField()
    view.inputModal = nil
    view.isOpen = false
    if activeOpenView == view then activeOpenView = nil end
    view.ctrl.autoScanEnabled = false
    activeScrollTarget = nil
    if view.rootGroup then
        pcall(function() view.rootGroup:removeSelf() end)
        view.rootGroup = nil
    end
    UI.updateHudAndMapOverlay(view)
end

function UI.openMapPlayerCard(view, playerEntry)
    if type(playerEntry) ~= "table" then return end
    view.selectedPeerId = playerEntry.id
    UI.openWindow(view, "room")
end

function UI.setSimulatedViewport(view, w, h, notch)
    view.simW = tonumber(w)
    view.simH = tonumber(h)
    view.simNotch = tonumber(notch) or 0
    view._lastHudSig = nil
    if view.isOpen then
        view.render()
    else
        UI.updateHudAndMapOverlay(view)
    end
end

-- Big Readable Top-Right HUD Pill & Toast Banner
function UI.updateHudAndMapOverlay(view)
    if view.Bridge and type(view.Bridge.maintainHudState) == "function" then
        view.Bridge.maintainHudState()
    end

    local function clearHud()
        if view.hudGroup then
            pcall(function() view.hudGroup:removeSelf() end)
            view.hudGroup = nil
        end
        view._lastHudSig = nil
    end

    local ctrl = view.ctrl
    local Core = view.Core
    if not Core.isInOfflineGame() or view.isOpen then
        clearHud()
        return
    end
    local mainTbl = _G.main
    local isBattle = mainTbl and mainTbl.cache and mainTbl.cache.get and mainTbl.cache:get("isBattle")
    if isBattle then
        clearHud()
        return
    end
    if view.Bridge and type(view.Bridge.hasBlockingModalOpen) == "function" and view.Bridge.hasBlockingModalOpen() then
        clearHud()
        return
    end

    local inboxCnt = #(ctrl.inboxParcels or {})
    local reqCnt = (ctrl.mode == "host" and type(ctrl.pendingImportRequests) == "table") and #ctrl.pendingImportRequests or 0
    local squadCnt = max(1, #(ctrl.squadRoster or {}))
    local toastStr = (type(ctrl.toastText) == "string" and ctrl.toastText) or ""
    if ctrl.mode == "idle" and inboxCnt == 0 and reqCnt == 0 and toastStr == "" then
        clearHud()
        return
    end

    local vp = computeViewport(view)
    local hudSig = sformat("%s|%d|%d|%d|%s|%s|%d|%d",
        tostring(ctrl.mode), inboxCnt, reqCnt, squadCnt, toastStr, tostring(isViLang()), floor(vp.safeW), floor(vp.safeH))
    if view.hudGroup and view._lastHudSig == hudSig then
        return
    end
    if view.hudGroup then
        pcall(function() view.hudGroup:removeSelf() end)
        view.hudGroup = nil
    end
    view._lastHudSig = hudSig

    local S = vp.hudS
    local hg = display.newGroup()
    view.hudGroup = hg

    if ctrl.mode ~= "idle" or inboxCnt > 0 or reqCnt > 0 then
        local plat = (type(system) == "table" and type(system.getInfo) == "function" and tostring(system.getInfo("platform") or "")) or ""
        local isMobileHud = (plat == "android" or plat == "ios")
        local pillW = floor(228 * S)
        local pillH = floor(54 * S)
        local px = vp.safeX + vp.safeW - pillW * 0.5 - floor(18 * S)
        local py = vp.safeY + floor((isMobileHud and 338 or 174) * S)
        local label
        local tint
        if reqCnt > 0 then
            label = sformat(tr("SAVE REQ (%d)", "DUYỆT SAVE (%d)"), reqCnt)
            tint = { 0.99, 0.80, 0.28, 0.98 }
        elseif inboxCnt > 0 then
            label = sformat(tr("PARCEL (%d)", "BƯU KIỆN (%d)"), inboxCnt)
            tint = { 0.98, 0.82, 0.34, 0.97 }
        else
            label = sformat(tr("ONLINE: %d", "TRỰC TUYẾN: %d"), squadCnt)
            tint = { 0.52, 0.88, 0.38, 0.95 }
        end
        makeButton(hg, px, py, pillW, pillH, {
            tint = tint,
            label = label,
            fontSize = max(14, floor(22 * S)),
            onTap = function()
                if reqCnt > 0 then
                    UI.openWindow(view, "room")
                elseif inboxCnt > 0 and view.Bridge then
                    view.Bridge.openNativeGifts()
                    UI.updateHudAndMapOverlay(view)
                else
                    UI.openWindow(view, "room")
                end
            end,
        })
    end

    if toastStr ~= "" then
        local tw = min(vp.safeW - floor(60 * S), floor(780 * S))
        local th = floor(62 * S)
        local ty = vp.safeY + floor(82 * S)
        local tBg = display.newRect(hg, vp.cx, ty, tw, th)
        tBg:setFillColor(0.12, 0.09, 0.05, 0.92)
        local tLbl = display.newText({
            parent = hg,
            text = toastStr,
            x = vp.cx,
            y = ty,
            width = tw - floor(32 * S),
            align = "center",
            font = fontTitle(),
            fontSize = max(14, floor(23 * S)),
        })
        tLbl:setFillColor(0.98, 0.90, 0.54)
    end
end

function UI.handleKeyEvent(view, ev)
    if type(ev) ~= "table" or ev.phase ~= "down" then return false end
    local kn = tostring(ev.keyName or "")
    if kn == "f7" then
        if view.isOpen then
            UI.closeWindow(view)
        else
            UI.openWindow(view, "room")
        end
        return true
    elseif kn == "escape" or kn == "back" then
        if view.isOpen then
            if view.inputModal then
                view.destroyNativeField()
                view.inputModal = nil
                view.render()
            else
                UI.closeWindow(view)
            end
            return true
        end
    end
    return false
end

return UI
