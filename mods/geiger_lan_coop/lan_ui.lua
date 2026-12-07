-- Geiger LAN Co-op Compact Vanilla UI (geiger_lan_coop v2.0.0)
-- Designed for non-technical players: compact Day R parchment popup, zero network jargon,
-- automatic Wi-Fi room discovery, 1-click Room Code copy/paste, friend map card,
-- and seamless shortcuts into Day R's native Online Chat and Parcels windows.
-- Zero emojis or unicode symbol icons; works across Windows, Android, macOS, and Linux.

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

local function isViLang()
    local m = _G.main
    if type(m) == "table" and type(m.setting) == "table" and type(m.setting.get) == "function" then
        local okL, lang = pcall(m.setting.get, m.setting, "language")
        if okL and lang == "vi" then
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
    { "2", "3", "4", "5", "6", "7", "8", "9", "0", "1" },
    { "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P" },
    { "A", "S", "D", "F", "G", "H", "J", "K", "L", "-" },
    { "Z", "X", "C", "V", "B", "N", "M", ".", ":", "_" },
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
local function fontBody()  return getVanillaFont("freemono.ttf", false) end

-- Single module-scope mousewheel listener (never registered inside render functions)
local activeScrollTarget = nil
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
            activeScrollTarget.scrollBy(dy > 0 and 46 or -46)
            return true
        end
        return false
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

local function buildLeatherSheet(parent, cx, cy, sw, sh, U, paperTint, withCorners)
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

    local edgeT = clamp((withCorners == false and 6 or 10) * U, 5, 13)
    local topE = newVanillaImage(parent, "image/texture/edge_leather.png", cx, cy - sh * 0.5 + edgeT * 0.5, sw, edgeT)
    if topE then topE.yScale = -1 end
    newVanillaImage(parent, "image/texture/edge_leather.png", cx, cy + sh * 0.5 - edgeT * 0.5, sw, edgeT)
    local leftE = newVanillaImage(parent, "image/texture/edge_leather.png", cx - sw * 0.5 + edgeT * 0.5, cy, sh, edgeT)
    if leftE then leftE.rotation = 90 end
    local rightE = newVanillaImage(parent, "image/texture/edge_leather.png", cx + sw * 0.5 - edgeT * 0.5, cy, sh, edgeT)
    if rightE then rightE.rotation = -90 end

    if withCorners ~= false then
        local cSz = clamp(32 * U, 20, 40)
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

local function makeButton(parent, x, y, w, h, opts)
    opts = opts or {}
    local g = display.newGroup()
    parent:insert(g)
    g.x, g.y = x, y

    local sprite = opts.sprite or "image/interface/buttons/button_gray2_short.png"
    local tint = opts.tint or { 0.96, 0.83, 0.60, 1 }
    local ink = opts.ink or { 0.11, 0.08, 0.04, 1 }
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
    local availW = max(14, w - 12)
    if type(opts.icon) == "string" and opts.icon ~= "" then
        local icSz = floor(min(h * 0.54, w * 0.22))
        local icX = -w * 0.5 + icSz * 0.85
        local ic = newVanillaImage(g, opts.icon, icX, 0, icSz, icSz)
        if ic then
            ic:setFillColor(ink[1], ink[2], ink[3], 0.92)
        end
        textOffX = icSz * 0.42
        availW = max(14, w - icSz - 16)
    end

    local labelStr = tostring(opts.label or "")
    if labelStr ~= "" then
        local fSize = opts.fontSize or max(10, floor(h * 0.34))
        local vLen = max(1, visualCharLen(labelStr))
        if vLen * fSize * 0.56 > availW and not labelStr:find("\n", 1, true) then
            fSize = max(9, floor(availW / max(1, vLen * 0.58)))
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

    local hit = display.newRect(g, 0, 0, w + 4, h + 4)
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
                opts.onTap()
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
        local card = newVanillaImage(holder, "image/interface/bg/slot_bg_ragged.png", 0, 0, boxSize * 0.78, boxSize * 0.78)
        if not card then
            local r = display.newRect(holder, 0, 0, boxSize * 0.74, boxSize * 0.74)
            r:setFillColor(0.32, 0.24, 0.15, 0.90)
        end
        local tag = supper(ssub(tostring(fallbackName or "?"), 1, 3))
        local lbl = display.newText(holder, tag, 0, 0, fontTitle(), max(10, floor(boxSize * 0.24)))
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
        local trackX = sw * 0.5 - 5
        local track = display.newRect(cont, trackX, 0, 4, sh - 8)
        track:setFillColor(0.20, 0.14, 0.08, 0.35)
        local thumbH = max(24, floor((sh / max(sh, contentH)) * (sh - 8)))
        local thumb = display.newRect(cont, trackX, 0, 5, thumbH)
        thumb:setFillColor(0.62, 0.42, 0.18, 0.85)
        local origApply = applyScroll
        applyScroll = function(ny)
            origApply(ny)
            local ratio = (maxScroll > 0) and (-scrollY / maxScroll) or 0
            local topY = -(sh - 8) * 0.5 + thumbH * 0.5
            local span = (sh - 8) - thumbH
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

local function computeViewport(view)
    local ox = (type(display) == "table" and tonumber(display.screenOriginX)) or 0
    local oy = (type(display) == "table" and tonumber(display.screenOriginY)) or 0
    local aw = (type(display) == "table" and tonumber(display.actualContentWidth)) or tonumber(_G.SW) or 1280
    local ah = (type(display) == "table" and tonumber(display.actualContentHeight)) or tonumber(_G.SH) or 720

    local topIn, leftIn, botIn, rightIn = 0, 0, 0, 0
    if type(display) == "table" and type(display.getSafeAreaInsets) == "function" then
        local okI, ti, li, bi, ri = pcall(display.getSafeAreaInsets)
        if okI then
            topIn = tonumber(ti) or 0
            leftIn = tonumber(li) or 0
            botIn = tonumber(bi) or 0
            rightIn = tonumber(ri) or 0
        end
    end

    local safeX = ox + leftIn
    local safeY = oy + topIn
    local safeW = aw - leftIn - rightIn
    local safeH = ah - topIn - botIn

    if view.simW and view.simH then
        local notch = max(0, tonumber(view.simNotch) or 0)
        local sw = min(aw, max(320, view.simW))
        local sh = min(ah, max(220, view.simH))
        aw, ah = sw, sh
        safeW = max(280, sw - notch * 2)
        safeH = sh
        safeX = ox + ( ( (type(display) == "table" and tonumber(display.actualContentWidth)) or sw ) - sw ) * 0.5 + notch
        safeY = oy + ( ( (type(display) == "table" and tonumber(display.actualContentHeight)) or sh ) - sh ) * 0.5
    end

    local isShort = (safeH < 460)
    local U = clamp(min(safeW, safeH) / 720.0, 0.48, 1.32)
    local isMobile = (safeH < 540) or ((safeW / max(1, safeH)) > 1.92)
    local isCompact = isMobile or (safeW < 820) or ((safeW / max(1, safeH)) < 1.38)
    return {
        ox = ox, oy = oy, aw = aw, ah = ah,
        safeX = safeX, safeY = safeY, safeW = safeW, safeH = safeH,
        cx = safeX + safeW * 0.5,
        cy = safeY + safeH * 0.5,
        U = U,
        isShort = isShort,
        isCompact = isCompact,
        isMobile = isMobile,
    }
end

-- ============================================================================
-- Sub-Views (Split into separate top-level functions for Lua 5.1 local headroom)
-- ============================================================================

-- 1) Offline View: Simple 2-Card Layout ("Create Room" vs "Join Friend")
local function drawOfflineView(view, bodyGrp, bodyW, bodyH, U, promptInput)
    local ctrl = view.ctrl
    local Core = view.Core
    local gap = floor(12 * U)
    local cardW = floor((bodyW - gap) * 0.5)
    local cardH = bodyH
    local leftX = -bodyW * 0.5 + cardW * 0.5
    local rightX = bodyW * 0.5 - cardW * 0.5

    -- LEFT CARD: CREATE A ROOM (HOST)
    buildLeatherSheet(bodyGrp, leftX, 0, cardW, cardH, U, { 0.95, 0.87, 0.74, 1 }, false)
    local hostHdr = display.newText({
        parent = bodyGrp,
        text = tr("CREATE A ROOM", "TẠO PHÒNG MỚI"),
        x = leftX,
        y = -cardH * 0.5 + 24 * U,
        width = cardW - 22 * U,
        align = "center",
        font = fontTitle(),
        fontSize = max(13, floor(18 * U)),
    })
    hostHdr:setFillColor(0.16, 0.10, 0.04)

    local localMan = Core.buildModManifest(view.ModAPI)
    local modCount = tonumber(localMan.gameplayModCount) or #(localMan.entries or {})
    local shortSig = supper(ssub(tostring(localMan.hash or ""), 1, 8))

    local hasSoloBackup = Core.hasClientSoloBackup(view.ModAPI)
    local descTop = -cardH * 0.5 + 40 * U
    local descBot = hasSoloBackup and (cardH * 0.5 - 104 * U) or (cardH * 0.5 - 64 * U)
    local hostDesc = display.newText({
        parent = bodyGrp,
        text = tr(
            sformat("Play together on Wi-Fi, Phone Hotspot, or Virtual LAN.\n\n- Friends on Wi-Fi see your room automatically\n- Every player has separate building loot\n- Mod Parity Guard active (%d mod%s, ID %s)",
                modCount, modCount == 1 and "" or "s", shortSig),
            sformat("Chơi chung qua Wi-Fi, Điểm phát sóng điện thoại, hoặc LAN ảo.\n\n- Bạn bè chung Wi-Fi tự thấy phòng ngay\n- Vật phẩm lục soát ở thành phố hoàn toàn riêng\n- Bảo vệ đồng bộ Mod bật (%d mod, mã %s)",
                modCount, shortSig)
        ),
        x = leftX,
        y = (descTop + descBot) * 0.5,
        width = cardW - 26 * U,
        align = "left",
        font = fontBody(),
        fontSize = max(8.5, floor(12.5 * U)),
    })
    hostDesc:setFillColor(0.20, 0.13, 0.06)

    makeButton(bodyGrp, leftX, cardH * 0.5 - 38 * U, cardW - 28 * U, floor(46 * U), {
        sprite = "image/interface/buttons/button_gray2.png",
        tint = { 0.58, 0.88, 0.40, 1 },
        label = tr("START ROOM (HOST)", "MỞ PHÒNG (CHỦ PHÒNG)"),
        fontSize = max(12, floor(16 * U)),
        onTap = function()
            ctrl.startHost()
            view.render()
        end,
    })

    -- RIGHT CARD: JOIN A FRIEND
    buildLeatherSheet(bodyGrp, rightX, 0, cardW, cardH, U, { 0.95, 0.87, 0.74, 1 }, false)
    local joinHdr = display.newText({
        parent = bodyGrp,
        text = tr("JOIN A FRIEND", "VÀO PHÒNG BẠN BÈ"),
        x = rightX,
        y = -cardH * 0.5 + 24 * U,
        width = cardW - 22 * U,
        align = "center",
        font = fontTitle(),
        fontSize = max(13, floor(18 * U)),
    })
    joinHdr:setFillColor(0.16, 0.10, 0.04)

    -- Nearby Wi-Fi Rooms auto-list
    local rooms = {}
    for _, rm in pairs(ctrl.discoveredRooms or {}) do
        rooms[#rooms + 1] = rm
    end
    table.sort(rooms, function(a, b) return tostring(a.roomName) < tostring(b.roomName) end)

    local listTop = -cardH * 0.5 + 46 * U
    local codeSectionH = floor(104 * U)
    local listH = max(floor(56 * U), cardH - 52 * U - codeSectionH)
    local listCy = listTop + listH * 0.5

    local listBg = display.newRect(bodyGrp, rightX, listCy, cardW - 24 * U, listH)
    listBg:setFillColor(0.24, 0.16, 0.09, 0.14)

    if #rooms == 0 then
        local emptyLbl = display.newText({
            parent = bodyGrp,
            text = tr(
                "Searching Wi-Fi for nearby rooms...\n(Or enter your friend's Room Code below)",
                "Đang dò phòng trên mạng Wi-Fi...\n(Hoặc nhập Mã Phòng của bạn bè ở bên dưới)"
            ),
            x = rightX,
            y = listCy - 8 * U,
            width = cardW - 36 * U,
            align = "center",
            font = fontBody(),
            fontSize = max(10, floor(12 * U)),
        })
        emptyLbl:setFillColor(0.28, 0.19, 0.10)

        makeButton(bodyGrp, rightX, listCy + listH * 0.5 - 18 * U, floor(128 * U), floor(26 * U), {
            tint = { 0.90, 0.78, 0.56, 1 },
            label = tr("SEARCH AGAIN", "QUÉT LẠI"),
            fontSize = max(9, floor(11 * U)),
            onTap = function()
                ctrl.scanLanRooms()
                ctrl.setStatus(tr("Scanning Wi-Fi for rooms...", "Đang quét tìm phòng trên Wi-Fi..."), false)
            end,
        })
    else
        local rowH = floor(38 * U)
        local contentH = #rooms * (rowH + 6)
        local _, inner = makeVerticalScroller(bodyGrp, rightX, listCy, cardW - 26 * U, listH - 6, contentH)
        local localHash = tostring(localMan.hash or "")
        for i = 1, #rooms do
            local rm = rooms[i]
            local ry = -listH * 0.5 + 6 + (i - 0.5) * (rowH + 6)
            local rmHash = tostring(rm.modHash or "")
            local worldMatch = (rm.worldId == nil or rm.worldId == "" or rm.worldId == localMan.worldId)
            local modsMatch = (rmHash ~= "" and ssub(localHash, 1, #rmHash) == rmHash and worldMatch)
            local parityTag = modsMatch and tr("[MODS OK]", "[MOD KHỚP]") or tr("[DIFF MODS]", "[KHÁC MOD]")
            local label = sformat("%s %s (%d/%d) %s",
                tr("JOIN", "VÀO"),
                ssub(tostring(rm.hostName or rm.roomName), 1, 12),
                rm.players or 1,
                rm.maxPlayers or 16,
                parityTag)
            makeButton(inner, 0, ry, cardW - 40 * U, rowH, {
                sprite = "image/interface/buttons/button_gray2.png",
                tint = modsMatch and { 0.62, 0.88, 0.44, 1 } or { 0.94, 0.66, 0.46, 1 },
                label = label,
                fontSize = max(9, floor(12 * U)),
                onTap = function()
                    ctrl.connectToHost(rm.ip .. ":" .. tostring(rm.tcpPort))
                    view.render()
                end,
            })
        end
    end

    -- Room Code input & Join button at bottom of Right Card
    local codeInputVal = (ctrl.connectInput ~= "" and ctrl.connectInput) or tr("TAP TO ENTER CODE", "CHẠM ĐỂ NHẬP MÃ")
    local codeBoxY = cardH * 0.5 - 74 * U
    makeButton(bodyGrp, rightX, codeBoxY, cardW - 28 * U, floor(34 * U), {
        sprite = "image/interface/buttons/button_gray2.png",
        tint = { 0.99, 0.95, 0.84, 1 },
        label = tr("CODE: ", "MÃ: ") .. tostring(codeInputVal),
        font = fontMono(),
        fontSize = max(10, floor(13 * U)),
        onTap = function()
            promptInput(
                tr("ENTER ROOM CODE OR IP", "NHẬP MÃ PHÒNG HOẶC IP"),
                ctrl.connectInput,
                tr("Paste 9-letter Room Code (e.g. S4N2-5DS76) or Host IP", "Dán Mã Phòng 9 ký tự (VD: S4N2-5DS76) hoặc IP Chủ phòng"),
                function(val)
                    ctrl.connectInput = val
                    ctrl.persistConfig()
                    ctrl.connectToHost(val)
                    view.render()
                end
            )
        end,
    })

    makeButton(bodyGrp, rightX, cardH * 0.5 - 30 * U, cardW - 28 * U, floor(40 * U), {
        sprite = "image/interface/buttons/button_gray2.png",
        tint = { 0.66, 0.86, 0.46, 1 },
        label = tr("JOIN WITH CODE", "VÀO BẰNG MÃ PHÒNG"),
        fontSize = max(11, floor(15 * U)),
        onTap = function()
            if ctrl.connectInput == "" then
                promptInput(
                    tr("ENTER ROOM CODE OR IP", "NHẬP MÃ PHÒNG HOẶC IP"),
                    "",
                    tr("Paste 9-letter Room Code (e.g. S4N2-5DS76) or Host IP", "Dán Mã Phòng 9 ký tự (VD: S4N2-5DS76) hoặc IP Chủ phòng"),
                    function(val)
                        ctrl.connectInput = val
                        ctrl.persistConfig()
                        ctrl.connectToHost(val)
                        view.render()
                    end
                )
            else
                ctrl.connectToHost(ctrl.connectInput)
                view.render()
            end
        end,
    })

    if Core.hasClientSoloBackup(view.ModAPI) then
        makeButton(bodyGrp, leftX, cardH * 0.5 - 88 * U, cardW - 60 * U, floor(28 * U), {
            tint = { 0.90, 0.78, 0.56, 1 },
            label = tr("SWITCH BACK TO SOLO SAVE", "KHÔI PHỤC BẢN LƯU CHƠI ĐƠN"),
            fontSize = max(9, floor(11 * U)),
            onTap = function()
                local okR, errR = Core.restoreClientSoloBackup(view.ModAPI, ctrl)
                if okR then
                    ctrl.setStatus(tr("Restored your personal solo save.", "Đã khôi phục bản lưu chơi đơn của bạn."), false)
                else
                    ctrl.setStatus(tr("Restore error: ", "Lỗi khôi phục: ") .. tostring(errR), true)
                end
            end,
        })
    end
end

-- 2) Connected Room View: Room Code + Connected Friends + Native Day R Online Window Shortcuts
local function drawConnectedView(view, bodyGrp, bodyW, bodyH, U, promptInput)
    local ctrl = view.ctrl
    local Core = view.Core
    local Bridge = view.Bridge

    -- Top Active Room Banner
    local bannerH = floor(52 * U)
    local bannerY = -bodyH * 0.5 + bannerH * 0.5
    buildLeatherSheet(bodyGrp, 0, bannerY, bodyW, bannerH, U, { 0.92, 0.86, 0.72, 1 }, false)

    local roleText = (ctrl.mode == "host")
        and (tr("HOSTING: ", "PHÒNG: ") .. ssub(ctrl.roomName, 1, 20))
        or (tr("JOINED: ", "ĐÃ VÀO: ") .. ssub(tostring((ctrl.clientHostInfo and ctrl.clientHostInfo.roomName) or tr("Friend's Room", "Phòng Bạn Bè")), 1, 20))
    local codeDisplay = (ctrl.mode == "host" and ctrl.roomCode ~= "") and (tr("CODE: ", "MÃ: ") .. ctrl.roomCode) or tr("SYNCED", "ĐÃ ĐỒNG BỘ")

    local rmInfo = display.newText({
        parent = bodyGrp,
        text = roleText .. "   |   " .. codeDisplay,
        x = -bodyW * 0.18,
        y = bannerY,
        width = bodyW * 0.60,
        align = "left",
        font = fontTitle(),
        fontSize = max(11, floor(15 * U)),
    })
    rmInfo:setFillColor(0.14, 0.24, 0.08)

    if ctrl.mode == "host" and ctrl.roomCode ~= "" then
        makeButton(bodyGrp, bodyW * 0.5 - 196 * U, bannerY, floor(112 * U), floor(34 * U), {
            tint = { 0.95, 0.84, 0.56, 1 },
            label = tr("COPY CODE", "SAO CHÉP MÃ"),
            fontSize = max(10, floor(12 * U)),
            onTap = function()
                if tryClipboardCopy(ctrl.roomCode) then
                    ctrl.pushToast(tr("Room Code ", "Đã sao chép Mã Phòng ") .. ctrl.roomCode .. tr(" copied!", "!"), 3.0)
                    ctrl.setStatus(tr("Copied Room Code: ", "Đã sao chép Mã Phòng: ") .. ctrl.roomCode, false)
                else
                    promptInput(tr("SHARE THIS ROOM CODE", "CHIA SẺ MÃ PHÒNG NÀY"), ctrl.roomCode, tr("Select and press Ctrl+C (or tell your friend this code):", "Chọn và nhấn Ctrl+C (hoặc đọc mã này cho bạn bè):"), function() end)
                end
            end,
        })
    end

    makeButton(bodyGrp, bodyW * 0.5 - 68 * U, bannerY, floor(118 * U), floor(34 * U), {
        tint = { 0.92, 0.52, 0.44, 1 },
        label = tr("LEAVE ROOM", "RỜI PHÒNG"),
        fontSize = max(10, floor(12 * U)),
        onTap = function()
            if ctrl.autoSyncSaves and Core.isInOfflineGame() then
                pcall(ctrl.pushSaveToHost, true)
            end
            ctrl.stopAll(tr("Left the LAN room.", "Đã rời phòng LAN."), false)
            view.render()
        end,
    })

    -- Middle Survivors Roster List
    local ftrH = floor(48 * U)
    local listTop = bannerY + bannerH * 0.5 + 8 * U
    local listBot = bodyH * 0.5 - ftrH - 8 * U
    local listH = max(floor(80 * U), listBot - listTop)
    local listCy = (listTop + listBot) * 0.5

    buildLeatherSheet(bodyGrp, 0, listCy, bodyW, listH, U, { 0.96, 0.89, 0.77, 1 }, false)

    local roster = ctrl.squadRoster or {}
    local mainTbl = _G.main
    local myPos = mainTbl and mainTbl.character and mainTbl.character.table and mainTbl.character.table.position
    local myX = (type(myPos) == "table" and tonumber(myPos.x)) or 0
    local myY = (type(myPos) == "table" and tonumber(myPos.y)) or 0

    local rowH = floor(46 * U)
    local contentH = max(1, #roster) * (rowH + 6) + 8
    local _, inner = makeVerticalScroller(bodyGrp, 0, listCy, bodyW - 14 * U, listH - 10 * U, contentH)

    for i = 1, #roster do
        local m = roster[i]
        local ry = -(listH - 10 * U) * 0.5 + 6 + (i - 0.5) * (rowH + 6)
        local isMe = (m.id == ctrl.playerId)
        local rowBg = display.newRect(inner, 0, ry, bodyW - 24 * U, rowH)
        if isMe then
            rowBg:setFillColor(0.32, 0.48, 0.22, 0.20)
        else
            rowBg:setFillColor(0.24, 0.16, 0.08, 0.12)
        end

        local armorIcon = Core.resolveArmorVisuals(m.armorId, m.armorIconId, m)
        local avSz = floor(rowH * 0.78)
        newVanillaImage(inner, "image/character/bg.png", -bodyW * 0.5 + 34 * U, ry, avSz, avSz)
        newVanillaImage(inner, armorIcon, -bodyW * 0.5 + 34 * U, ry, avSz * 0.82, avSz * 0.82)

        local distStr = isMe and tr("You", "Bạn") or sformat(tr("%.1f km away", "cách %.1f km"), Core.distanceKm(myX, myY, tonumber(m.x) or 0, tonumber(m.y) or 0))
        local trsp = tostring(m.transport or tr("On Foot", "Đi bộ"))
        if trsp == "On Foot" then trsp = tr("On Foot", "Đi bộ") end
        local subInfo = sformat("%s  |  Lv.%d  |  %s  |  %s",
            tostring(m.name or m.id), tonumber(m.level) or 1, distStr, trsp)

        local nameTxt = display.newText({
            parent = inner,
            text = subInfo,
            x = -bodyW * 0.08,
            y = ry,
            width = bodyW * 0.58,
            align = "left",
            font = isMe and fontTitle() or fontBody(),
            fontSize = max(10, floor(12.5 * U)),
        })
        nameTxt:setFillColor(0.14, 0.09, 0.04)

        if not isMe then
            local btnW = floor(76 * U)
            local btnH = floor(rowH * 0.72)
            makeButton(inner, bodyW * 0.5 - 208 * U, ry, btnW, btnH, {
                tint = { 0.88, 0.82, 0.62, 1 },
                label = tr("LOCATE", "VỊ TRÍ"),
                fontSize = max(9, floor(11 * U)),
                onTap = function()
                    UI.closeWindow(view)
                    if mainTbl and mainTbl.map and type(mainTbl.map.move) == "function" and tonumber(m.x) and tonumber(m.y) then
                        pcall(mainTbl.map.move, mainTbl.map, { x = tonumber(m.x), y = tonumber(m.y), time = 350 })
                    end
                end,
            })
            makeButton(inner, bodyW * 0.5 - 126 * U, ry, btnW, btnH, {
                tint = { 0.74, 0.88, 0.62, 1 },
                label = "CHAT",
                fontSize = max(9, floor(11 * U)),
                onTap = function()
                    UI.closeWindow(view)
                    if Bridge then Bridge.openNativeChat(m.name) end
                end,
            })
            makeButton(inner, bodyW * 0.5 - 44 * U, ry, btnW, btnH, {
                tint = { 0.96, 0.82, 0.48, 1 },
                label = tr("GIFT", "TẶNG"),
                fontSize = max(9, floor(11 * U)),
                onTap = function()
                    view.selectedPeerId = m.id
                    view.activeTab = "trade"
                    view.render()
                end,
            })
        end
    end

    -- Bottom Native Day R Shortcuts Bar
    local ftrY = bodyH * 0.5 - ftrH * 0.5
    local inboxCnt = #(ctrl.inboxParcels or {})
    local bGap = floor(8 * U)
    local bW = floor((bodyW - bGap * 3) / 4)
    local bX0 = -bodyW * 0.5 + bW * 0.5

    makeButton(bodyGrp, bX0, ftrY, bW, ftrH - 4 * U, {
        sprite = "image/interface/buttons/button_gray2.png",
        tint = { 0.64, 0.88, 0.46, 1 },
        label = tr("OPEN CHAT", "MỞ CHAT"),
        fontSize = max(10, floor(13 * U)),
        onTap = function()
            UI.closeWindow(view)
            if Bridge then Bridge.openNativeChat() end
        end,
    })

    local pclLabel = inboxCnt > 0
        and sformat(tr("PARCELS (%d NEW)", "BƯU KIỆN (%d MỚI)"), inboxCnt)
        or tr("OPEN PARCELS", "MỞ BƯU KIỆN")
    makeButton(bodyGrp, bX0 + (bW + bGap), ftrY, bW, ftrH - 4 * U, {
        sprite = "image/interface/buttons/button_gray2.png",
        tint = inboxCnt > 0 and { 0.98, 0.82, 0.36, 1 } or { 0.92, 0.82, 0.62, 1 },
        label = pclLabel,
        fontSize = max(10, floor(13 * U)),
        onTap = function()
            UI.closeWindow(view)
            if Bridge then Bridge.openNativeGifts() end
        end,
    })

    makeButton(bodyGrp, bX0 + (bW + bGap) * 2, ftrY, bW, ftrH - 4 * U, {
        sprite = "image/interface/buttons/button_gray2.png",
        tint = { 0.92, 0.82, 0.62, 1 },
        label = tr("SEND ITEM", "GỬI VẬT PHẨM"),
        fontSize = max(10, floor(13 * U)),
        onTap = function()
            view.activeTab = "trade"
            view.render()
        end,
    })

    makeButton(bodyGrp, bX0 + (bW + bGap) * 3, ftrY, bW, ftrH - 4 * U, {
        sprite = "image/interface/buttons/button_gray2.png",
        tint = { 0.84, 0.86, 0.72, 1 },
        label = tr("SAVE NOW", "LƯU NGAY"),
        fontSize = max(10, floor(13 * U)),
        onTap = function()
            ctrl.pushSaveToHost(false)
        end,
    })
end

-- 3) Quick Item Send & Inbox Sub-View (accessible via GIFT / SEND ITEM button or tab="trade")
local function drawQuickTradeView(view, bodyGrp, bodyW, bodyH, U)
    local ctrl = view.ctrl
    local Core = view.Core
    local Bridge = view.Bridge

    local topBarY = -bodyH * 0.5 + 20 * U
    makeButton(bodyGrp, -bodyW * 0.5 + 58 * U, topBarY, floor(108 * U), floor(32 * U), {
        tint = { 0.90, 0.80, 0.60, 1 },
        label = tr("BACK TO ROOM", "QUAY LẠI"),
        fontSize = max(10, floor(12 * U)),
        onTap = function()
            view.activeTab = "room"
            view.render()
        end,
    })

    local tipTxt = display.newText({
        parent = bodyGrp,
        text = tr(
            "Tip: You can also drop ANY items on the ground in-game and tap the Gift icon!",
            "Mẹo: Bạn cũng có thể thả BẤT KỲ món đồ nào xuống đất rồi bấm nút Gói hàng!"
        ),
        x = 24 * U,
        y = topBarY,
        width = bodyW - 240 * U,
        align = "center",
        font = fontBody(),
        fontSize = max(9, floor(11.5 * U)),
    })
    tipTxt:setFillColor(0.22, 0.14, 0.06)

    local inboxCnt = #(ctrl.inboxParcels or {})
    makeButton(bodyGrp, bodyW * 0.5 - 78 * U, topBarY, floor(148 * U), floor(32 * U), {
        tint = inboxCnt > 0 and { 0.98, 0.82, 0.36, 1 } or { 0.88, 0.78, 0.58, 1 },
        label = inboxCnt > 0 and sformat(tr("INBOX (%d)", "BƯU KIỆN (%d)"), inboxCnt) or tr("NATIVE INBOX", "MỞ BƯU KIỆN"),
        fontSize = max(10, floor(12 * U)),
        onTap = function()
            UI.closeWindow(view)
            if Bridge then Bridge.openNativeGifts() end
        end,
    })

    -- Recipient selector + Quantity presets
    local peers = {}
    for i = 1, #(ctrl.squadRoster or {}) do
        local m = ctrl.squadRoster[i]
        if m.id ~= ctrl.playerId then peers[#peers + 1] = m end
    end
    if not view.selectedPeerId and peers[1] then
        view.selectedPeerId = peers[1].id
    end

    local selBarY = topBarY + 34 * U
    local toName = tr("No friend connected yet", "Chưa có bạn bè trong phòng")
    for i = 1, #peers do
        if peers[i].id == view.selectedPeerId then
            toName = peers[i].name
            break
        end
    end

    makeButton(bodyGrp, -bodyW * 0.24, selBarY, bodyW * 0.48, floor(30 * U), {
        tint = { 0.94, 0.86, 0.68, 1 },
        label = tr("TO: ", "GỬI: ") .. tostring(toName) .. (#peers > 1 and tr(" (TAP TO SWITCH)", " (CHẠM ĐỔI)") or ""),
        fontSize = max(10, floor(12 * U)),
        onTap = function()
            if #peers > 1 then
                local idx = 1
                for i = 1, #peers do
                    if peers[i].id == view.selectedPeerId then idx = i; break end
                end
                view.selectedPeerId = peers[(idx % #peers) + 1].id
                view.render()
            end
        end,
    })

    for qi = 1, #QTY_PRESETS do
        local qv = QTY_PRESETS[qi]
        local qx = bodyW * 0.08 + (qi - 1) * floor(58 * U)
        local active = (view.sendQty == qv)
        makeButton(bodyGrp, qx, selBarY, floor(52 * U), floor(30 * U), {
            tint = active and { 0.62, 0.88, 0.42, 1 } or { 0.90, 0.80, 0.62, 1 },
            label = "x" .. tostring(qv),
            fontSize = max(10, floor(12 * U)),
            onTap = function()
                view.sendQty = qv
                view.render()
            end,
        })
    end

    -- Inventory item list (all unequipped items, zero restrictions!)
    local listTop = selBarY + 22 * U
    local listH = max(floor(80 * U), bodyH * 0.5 - listTop)
    local listCy = listTop + listH * 0.5
    buildLeatherSheet(bodyGrp, 0, listCy, bodyW, listH, U, { 0.96, 0.89, 0.77, 1 }, false)

    local items = Core.listTradableInventory()
    if #items == 0 then
        local empty = display.newText({
            parent = bodyGrp,
            text = tr(
                "Open your save game and carry unequipped items in your bag to send them here.",
                "Hãy vào màn chơi và để các món đồ chưa trang bị trong túi để gửi nhanh tại đây."
            ),
            x = 0,
            y = listCy,
            width = bodyW - 40 * U,
            align = "center",
            font = fontBody(),
            fontSize = max(10, floor(12.5 * U)),
        })
        empty:setFillColor(0.26, 0.17, 0.08)
        return
    end

    local rowH = floor(42 * U)
    local contentH = #items * (rowH + 5) + 8
    local _, inner = makeVerticalScroller(bodyGrp, 0, listCy, bodyW - 14 * U, listH - 10 * U, contentH)
    for i = 1, min(#items, 80) do
        local it = items[i]
        local ry = -(listH - 10 * U) * 0.5 + 6 + (i - 0.5) * (rowH + 5)
        local rBg = display.newRect(inner, 0, ry, bodyW - 24 * U, rowH)
        rBg:setFillColor(0.24, 0.16, 0.08, 0.11)

        local ic = createItemIconBox(inner, it.obj, floor(rowH * 0.84), it.name)
        ic.x, ic.y = -bodyW * 0.5 + 34 * U, ry

        local sendCount = min(it.count, view.sendQty or 1)
        local lbl = display.newText({
            parent = inner,
            text = sformat(tr("%s   (Have: %d)", "%s   (Có: %d)"), it.name, it.count),
            x = -bodyW * 0.06,
            y = ry,
            width = bodyW * 0.60,
            align = "left",
            font = fontBody(),
            fontSize = max(10, floor(12.5 * U)),
        })
        lbl:setFillColor(0.14, 0.09, 0.04)

        makeButton(inner, bodyW * 0.5 - 68 * U, ry, floor(108 * U), floor(rowH * 0.76), {
            tint = (#peers > 0) and { 0.62, 0.88, 0.42, 1 } or { 0.75, 0.72, 0.66, 0.7 },
            disabled = (#peers == 0),
            label = sformat(tr("SEND x%d", "GỬI x%d"), sendCount),
            fontSize = max(10, floor(12 * U)),
            onTap = function()
                if view.selectedPeerId then
                    ctrl.sendParcel(view.selectedPeerId, it.id, sendCount)
                    view.render()
                end
            end,
        })
    end
end

-- 4) Settings & Stored Profiles View (only when user taps SETTINGS or tab="vault")
local function drawSettingsVaultView(view, bodyGrp, bodyW, bodyH, U, promptInput)
    local ctrl = view.ctrl
    local Core = view.Core

    local topY = -bodyH * 0.5 + 20 * U
    makeButton(bodyGrp, -bodyW * 0.5 + 58 * U, topY, floor(108 * U), floor(32 * U), {
        tint = { 0.90, 0.80, 0.60, 1 },
        label = tr("BACK TO ROOM", "QUAY LẠI"),
        fontSize = max(10, floor(12 * U)),
        onTap = function()
            view.activeTab = "room"
            view.render()
        end,
    })

    local hdr = display.newText({
        parent = bodyGrp,
        text = tr("ADVANCED SETTINGS & SAVED PROFILES", "CÀI ĐẶT NÂNG CAO & HỒ SƠ ĐÃ LƯU"),
        x = 30 * U,
        y = topY,
        width = bodyW - 140 * U,
        align = "center",
        font = fontTitle(),
        fontSize = max(12, floor(15 * U)),
    })
    hdr:setFillColor(0.16, 0.10, 0.04)

    local rowY1 = topY + 42 * U
    local bW = floor((bodyW - 16 * U) / 3)
    makeButton(bodyGrp, -bodyW * 0.5 + bW * 0.5, rowY1, bW, floor(36 * U), {
        tint = { 0.94, 0.85, 0.66, 1 },
        label = tr("ROOM PORT: ", "CỔNG MẠNG: ") .. tostring(ctrl.tcpPort),
        fontSize = max(10, floor(12 * U)),
        onTap = function()
            promptInput(tr("CUSTOM LAN PORT", "CỔNG MẠNG LAN"), tostring(ctrl.tcpPort), tr("Default is 47895 (only change if port is busy)", "Mặc định 47895 (chỉ đổi khi cổng bị trùng)"), function(val)
                local p = tonumber(val)
                if p and p >= 1024 and p <= 65534 then
                    ctrl.tcpPort = floor(p)
                    ctrl.roomCode = Core.encodeRoomCode(ctrl.localIp, ctrl.tcpPort) or ""
                    ctrl.persistConfig()
                end
                view.render()
            end)
        end,
    })

    makeButton(bodyGrp, 0, rowY1, bW, floor(36 * U), {
        tint = { 0.94, 0.85, 0.66, 1 },
        label = tr("DEVICE ID: ", "MÃ MÁY: ") .. tostring(ctrl.playerId),
        fontSize = max(10, floor(12 * U)),
        onTap = function()
            promptInput(tr("SURVIVOR ACCOUNT ID", "MÃ ĐỊNH DANH NHÂN VẬT"), ctrl.playerId, tr("Used to recognize your saved character on a Host", "Dùng để nhận diện nhân vật đã lưu trên Chủ phòng"), function(val)
                ctrl.playerId = Core.sanitizeId(val, ctrl.playerId)
                ctrl.persistConfig()
                view.render()
            end)
        end,
    })

    makeButton(bodyGrp, bodyW * 0.5 - bW * 0.5, rowY1, bW, floor(36 * U), {
        tint = { 0.94, 0.85, 0.66, 1 },
        label = tr("SECRET PIN: ****", "MÃ PIN BẢO VỆ: ****"),
        fontSize = max(10, floor(12 * U)),
        onTap = function()
            promptInput(tr("SURVIVOR 4-DIGIT PIN", "MÃ PIN BẢO VỆ (4 SỐ)"), ctrl.pin, tr("Protects your saved character on the Host", "Bảo vệ nhân vật đã lưu của bạn trên Chủ phòng"), function(val)
                local clean = sgsub(tostring(val or ""), "%s+", "")
                if clean ~= "" then
                    ctrl.pin = ssub(clean, 1, 12)
                    ctrl.persistConfig()
                end
                view.render()
            end)
        end,
    })

    -- Stored Host Profiles list
    local listTop = rowY1 + 28 * U
    local listH = max(floor(76 * U), bodyH * 0.5 - listTop)
    local listCy = listTop + listH * 0.5
    buildLeatherSheet(bodyGrp, 0, listCy, bodyW, listH, U, { 0.96, 0.89, 0.77, 1 }, false)

    local profiles = (ctrl.mode == "client" and ctrl.clientHostInfo and ctrl.clientHostInfo.vaultProfiles)
        or Core.listHostVaultProfiles(view.ModAPI)

    if #profiles == 0 then
        local info = display.newText({
            parent = bodyGrp,
            text = tr(
                "Saved survivor profiles on the Host appear here automatically (~30 KB per player).",
                "Hồ sơ nhân vật lưu trên máy Chủ phòng sẽ tự động hiện tại đây (~30 KB mỗi người)."
            ),
            x = 0,
            y = listCy,
            width = bodyW - 40 * U,
            align = "center",
            font = fontBody(),
            fontSize = max(10, floor(12 * U)),
        })
        info:setFillColor(0.26, 0.17, 0.08)
        return
    end

    local rowH = floor(38 * U)
    local contentH = #profiles * (rowH + 5) + 8
    local _, inner = makeVerticalScroller(bodyGrp, 0, listCy, bodyW - 14 * U, listH - 10 * U, contentH)
    for i = 1, #profiles do
        local pf = profiles[i]
        local ry = -(listH - 10 * U) * 0.5 + 6 + (i - 0.5) * (rowH + 5)
        local rBg = display.newRect(inner, 0, ry, bodyW - 24 * U, rowH)
        rBg:setFillColor(0.24, 0.16, 0.08, 0.12)

        local kb = (tonumber(pf.totalBytes) or 0) / 1024.0
        local txt = display.newText({
            parent = inner,
            text = sformat("%s (%s)  |  Lv.%d  |  %.1f KB", tostring(pf.playerName or pf.playerId), tostring(pf.playerId), tonumber(pf.level) or 1, kb),
            x = -bodyW * 0.08,
            y = ry,
            width = bodyW * 0.66,
            align = "left",
            font = fontBody(),
            fontSize = max(10, floor(12 * U)),
        })
        txt:setFillColor(0.14, 0.09, 0.04)

        if pf.playerId == ctrl.playerId and ctrl.mode ~= "idle" then
            makeButton(inner, bodyW * 0.5 - 64 * U, ry, floor(98 * U), floor(rowH * 0.76), {
                tint = { 0.88, 0.80, 0.58, 1 },
                label = tr("LOAD SAVE", "TẢI LƯU"),
                fontSize = max(9, floor(11 * U)),
                onTap = function()
                    ctrl.pullSaveFromHost(ctrl.playerId)
                end,
            })
        end
    end
end

-- 5) Cross-Platform Native + Touch Keypad Input Modal
local function drawInputModal(view, root, vp)
    local modal = view.inputModal
    if not modal then return end
    local U = vp.U
    local mw = min(vp.safeW - 20 * U, max(320, floor(520 * U)))
    local mh = min(vp.safeH - 12, max(210, floor(320 * U)))

    local dim = display.newRect(root, vp.cx, vp.cy, vp.aw + 40, vp.ah + 40)
    dim:setFillColor(0, 0, 0, 0.65)
    dim:addEventListener("touch", function() return true end)
    dim:addEventListener("tap", function() return true end)

    local mGrp = display.newGroup()
    root:insert(mGrp)
    mGrp.x, mGrp.y = vp.cx, vp.cy
    buildLeatherSheet(mGrp, 0, 0, mw, mh, U, { 0.98, 0.91, 0.80, 1 }, true)

    local ttl = display.newText({
        parent = mGrp,
        text = tostring(modal.title or "INPUT"),
        x = 0,
        y = -mh * 0.5 + 24 * U,
        width = mw - 36 * U,
        align = "center",
        font = fontTitle(),
        fontSize = max(13, floor(17 * U)),
    })
    ttl:setFillColor(0.14, 0.09, 0.04)

    local hint = display.newText({
        parent = mGrp,
        text = tostring(modal.hint or ""),
        x = 0,
        y = -mh * 0.5 + 48 * U,
        width = mw - 36 * U,
        align = "center",
        font = fontBody(),
        fontSize = max(9, floor(11.5 * U)),
    })
    hint:setFillColor(0.28, 0.19, 0.10)

    local valBoxY = -mh * 0.5 + 82 * U
    local valBg = display.newRect(mGrp, 0, valBoxY, mw - 44 * U, floor(34 * U))
    valBg:setFillColor(0.16, 0.11, 0.06, 0.88)

    local valLbl = display.newText({
        parent = mGrp,
        text = tostring(modal.buffer or ""),
        x = 0,
        y = valBoxY,
        width = mw - 56 * U,
        align = "center",
        font = fontMono(),
        fontSize = max(12, floor(15 * U)),
    })
    valLbl:setFillColor(0.98, 0.92, 0.72)

    local function syncBuf(newStr)
        modal.buffer = ssub(tostring(newStr or ""), 1, 48)
        valLbl.text = modal.buffer
        if view.nativeField then
            pcall(function() view.nativeField.text = modal.buffer end)
        end
    end

    if type(native) == "table" and type(native.newTextField) == "function" then
        local okNf, nf = pcall(native.newTextField, vp.cx, vp.cy + valBoxY, mw - 48 * U, floor(32 * U))
        if okNf and nf then
            view.nativeField = nf
            pcall(function()
                nf.text = modal.buffer
                nf.size = max(12, floor(14 * U))
                nf:addEventListener("userInput", function(ev)
                    if ev.phase == "editing" and ev.target then
                        modal.buffer = ssub(tostring(ev.target.text or ""), 1, 48)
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

    -- Compact touch keypad fallback (great on Steam Deck / Gamepad / Android fullscreen)
    local keyW = floor((mw - 52 * U) / 10)
    local keyH = floor(26 * U)
    local padStartY = valBoxY + 34 * U
    for r = 1, #KEYPAD_ROWS_CODE do
        local row = KEYPAD_ROWS_CODE[r]
        local ry = padStartY + (r - 1) * (keyH + 4 * U)
        for c = 1, #row do
            local ch = row[c]
            local kx = -(mw - 52 * U) * 0.5 + (c - 0.5) * keyW
            makeButton(mGrp, kx, ry, keyW - 3, keyH, {
                tint = { 0.92, 0.83, 0.65, 1 },
                label = ch,
                font = fontMono(),
                fontSize = max(9, floor(12 * U)),
                onTap = function()
                    syncBuf(modal.buffer .. ch)
                end,
            })
        end
    end

    local btnY = mh * 0.5 - 28 * U
    local actW = floor((mw - 56 * U) / 3)
    makeButton(mGrp, -actW - 6 * U, btnY, actW, floor(34 * U), {
        tint = { 0.90, 0.72, 0.58, 1 },
        label = tr("BACKSPACE", "XÓA KÝ TỰ"),
        fontSize = max(10, floor(12 * U)),
        onTap = function()
            if #modal.buffer > 0 then
                syncBuf(ssub(modal.buffer, 1, #modal.buffer - 1))
            end
        end,
    })
    makeButton(mGrp, 0, btnY, actW, floor(34 * U), {
        tint = { 0.86, 0.80, 0.68, 1 },
        label = tr("CANCEL", "HỦY"),
        fontSize = max(10, floor(12 * U)),
        onTap = function()
            view.destroyNativeField()
            view.inputModal = nil
            view.render()
        end,
    })
    makeButton(mGrp, actW + 6 * U, btnY, actW, floor(34 * U), {
        tint = { 0.60, 0.88, 0.42, 1 },
        label = tr("CONFIRM", "ĐỒNG Ý"),
        fontSize = max(10, floor(12 * U)),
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
        sendQty = 5,
        selectedPeerId = nil,
        inputModal = nil,
        mapPlayerCard = nil,
        nativeField = nil,
        rootGroup = nil,
        hudGroup = nil,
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

        local vp = computeViewport(view)
        local U = vp.U
        local root = display.newGroup()
        view.rootGroup = root

        local backdrop = display.newRect(root, vp.cx, vp.cy, vp.aw + 60, vp.ah + 60)
        backdrop:setFillColor(0, 0, 0, 0.56)
        backdrop:addEventListener("touch", function() return true end)
        backdrop:addEventListener("tap", function()
            if not view.inputModal then
                UI.closeWindow(view)
            end
            return true
        end)

        -- Compact centered popup sizing (wider ratio on 20:9 mobile & 4:3 compact tablets so header/cards never cramp)
        local winW = vp.isCompact and floor(vp.safeW * 0.92) or clamp(floor(vp.safeW * 0.68), floor(680 * U), floor(960 * U))
        local winH = vp.isCompact and floor(vp.safeH * 0.90) or clamp(floor(vp.safeH * 0.68), floor(420 * U), floor(580 * U))
        winW = min(winW, vp.safeW - 14)
        winH = min(winH, vp.safeH - 14)

        local winGrp = display.newGroup()
        root:insert(winGrp)
        winGrp.x, winGrp.y = vp.cx, vp.cy

        buildLeatherSheet(winGrp, 0, 0, winW, winH, U, { 0.98, 0.90, 0.79, 1 }, true)

        -- Top Title Bar (collision-proof dynamic title width left of NAME / SETTINGS / X buttons)
        local hdrH = max(28, floor(44 * U))
        local hdrY = -winH * 0.5 + hdrH * 0.5 + 7 * U
        local topBtnH = max(24, floor(32 * U))
        local closeW = max(26, floor(34 * U))
        local closeX = winW * 0.5 - 14 * U - closeW * 0.5
        local setW = max(72, floor(94 * U))
        local setX = closeX - closeW * 0.5 - 6 * U - setW * 0.5
        local nameW = max(116, floor(166 * U))
        local nameX = setX - setW * 0.5 - 6 * U - nameW * 0.5

        local titleLeft = -winW * 0.5 + 18 * U
        local titleMaxW = max(110, (nameX - nameW * 0.5 - 10 * U) - titleLeft)
        local titleTxt = display.newText({
            parent = winGrp,
            text = (titleMaxW < 185)
                and tr("LAN CO-OP", "CHƠI LAN")
                or tr("PLAY WITH FRIENDS (LAN)", "CHƠI CÙNG BẠN BÈ (LAN)"),
            x = titleLeft,
            y = hdrY,
            width = titleMaxW,
            align = "left",
            font = fontTitle(),
            fontSize = clamp(floor(18.5 * U), 11, 20),
        })
        pcall(function() titleTxt.anchorX = 0 end)
        titleTxt:setFillColor(0.15, 0.09, 0.04)

        makeButton(winGrp, nameX, hdrY, nameW, topBtnH, {
            tint = { 0.94, 0.85, 0.66, 1 },
            label = tr("NAME: ", "TÊN: ") .. ssub(ctrl.playerName, 1, 12),
            fontSize = max(9, floor(11.5 * U)),
            onTap = function()
                view.promptInput(
                    tr("YOUR SURVIVOR NAME", "TÊN NHÂN VẬT CỦA BẠN"),
                    ctrl.playerName,
                    tr("Shown above your character on friends' maps and in chat", "Hiển thị trên đầu nhân vật ở bản đồ và trong khung chat"),
                    function(val)
                        ctrl.setPlayerName(val)
                        view.render()
                    end
                )
            end,
        })

        local inSettings = (view.activeTab == "settings" or view.activeTab == "vault")
        makeButton(winGrp, setX, hdrY, setW, topBtnH, {
            tint = inSettings and { 0.66, 0.86, 0.48, 1 } or { 0.88, 0.79, 0.62, 1 },
            label = tr("SETTINGS", "CÀI ĐẶT"),
            fontSize = max(9, floor(11.5 * U)),
            onTap = function()
                view.activeTab = inSettings and "room" or "settings"
                view.render()
            end,
        })

        makeButton(winGrp, closeX, hdrY, closeW, topBtnH, {
            tint = { 0.90, 0.54, 0.46, 1 },
            label = "X",
            fontSize = max(10, floor(14 * U)),
            onTap = function()
                UI.closeWindow(view)
            end,
        })

        local div = display.newRect(winGrp, 0, hdrY + hdrH * 0.5, winW - 36 * U, max(2, floor(2.5 * U)))
        div:setFillColor(0.24, 0.15, 0.07, 0.55)

        -- Content Body Area
        local statusRaw = tostring(ctrl.statusText or "")
        if ctrl.mode == "idle" and not ctrl.statusIsError and (
            statusRaw == ""
            or statusRaw == "Ready to host or join friends on Wi-Fi / LAN."
            or statusRaw == "Sẵn sàng tạo phòng hoặc vào phòng bạn bè qua Wi-Fi / LAN."
        ) then
            statusRaw = tr(
                "Ready to host or join friends on Wi-Fi / LAN.",
                "Sẵn sàng tạo phòng hoặc vào phòng bạn bè qua Wi-Fi / LAN."
            )
            ctrl.statusText = statusRaw
        end
        local isLongErr = (ctrl.statusIsError and visualCharLen(statusRaw) > 74)
        local statusH = floor((isLongErr and 40 or 28) * U)
        local bodyTop = hdrY + hdrH * 0.5 + 8 * U
        local bodyBot = winH * 0.5 - statusH - 10 * U
        local bodyH = max(floor(160 * U), bodyBot - bodyTop)
        local bodyW = winW - 32 * U
        local bodyGrp = display.newGroup()
        winGrp:insert(bodyGrp)
        bodyGrp.x, bodyGrp.y = 0, (bodyTop + bodyBot) * 0.5

        if view.activeTab == "trade" then
            drawQuickTradeView(view, bodyGrp, bodyW, bodyH, U)
        elseif inSettings then
            drawSettingsVaultView(view, bodyGrp, bodyW, bodyH, U, view.promptInput)
        elseif ctrl.mode == "idle" then
            drawOfflineView(view, bodyGrp, bodyW, bodyH, U, view.promptInput)
        else
            drawConnectedView(view, bodyGrp, bodyW, bodyH, U, view.promptInput)
        end

        -- Clean Bottom Status Strip (auto-expands to 2 lines for detailed Mod Parity Guard breakdowns)
        local stY = winH * 0.5 - statusH * 0.5 - 8 * U
        local stTxt = display.newText({
            parent = winGrp,
            text = statusRaw,
            x = 0,
            y = stY,
            width = winW - 44 * U,
            align = "center",
            font = fontBody(),
            fontSize = max(9, floor((isLongErr and 10.8 or 12) * U)),
        })
        if ctrl.statusIsError then
            stTxt:setFillColor(0.68, 0.12, 0.08)
        else
            stTxt:setFillColor(0.22, 0.15, 0.08)
        end

        if view.inputModal then
            drawInputModal(view, root, vp)
        end
    end

    ctrl.onChange = function()
        if view.isOpen and not view.inputModal then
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
    view.activeTab = tabId or view.activeTab or "room"
    view.isOpen = true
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
    if view.isOpen then
        view.render()
    else
        UI.updateHudAndMapOverlay(view)
    end
end

-- Lightweight HUD Toast + Subtle LAN Pill (native map chips & bottom HUD buttons are driven by lan_online_bridge.lua!)
function UI.updateHudAndMapOverlay(view)
    if view.Bridge and type(view.Bridge.maintainHudState) == "function" then
        view.Bridge.maintainHudState()
    end

    if view.hudGroup then
        pcall(function() view.hudGroup:removeSelf() end)
        view.hudGroup = nil
    end

    local ctrl = view.ctrl
    local Core = view.Core
    if not Core.isInOfflineGame() or view.isOpen then
        return
    end
    local mainTbl = _G.main
    local isBattle = mainTbl and mainTbl.cache and mainTbl.cache.get and mainTbl.cache:get("isBattle")
    if isBattle then return end
    if view.Bridge and type(view.Bridge.hasBlockingModalOpen) == "function" and view.Bridge.hasBlockingModalOpen() then
        return
    end

    local vp = computeViewport(view)
    local U = vp.U
    local hg = display.newGroup()
    view.hudGroup = hg

    -- Compact top-right status pill ONLY when connected or holding unclaimed parcels (zero clutter when playing solo!)
    local inboxCnt = #(ctrl.inboxParcels or {})
    if ctrl.mode ~= "idle" or inboxCnt > 0 then
        local pillW = floor(136 * U)
        local pillH = floor(30 * U)
        local px = vp.safeX + vp.safeW - pillW * 0.5 - 12 * U
        local py = vp.safeY + 148 * U
        local label = (inboxCnt > 0)
            and sformat(tr("PARCEL (%d)", "BƯU KIỆN (%d)"), inboxCnt)
            or sformat(tr("ONLINE: %d", "TRỰC TUYẾN: %d"), max(1, #(ctrl.squadRoster or {})))
        local tint = (inboxCnt > 0) and { 0.98, 0.82, 0.34, 0.96 } or { 0.56, 0.88, 0.42, 0.94 }
        makeButton(hg, px, py, pillW, pillH, {
            tint = tint,
            label = label,
            fontSize = max(9, floor(11.5 * U)),
            onTap = function()
                if inboxCnt > 0 and view.Bridge then
                    view.Bridge.openNativeGifts()
                else
                    UI.openWindow(view, "room")
                end
            end,
        })
    end

    -- Non-blocking top-center Toast notification when a friend joins or sends a parcel
    if type(ctrl.toastText) == "string" and ctrl.toastText ~= "" then
        local tw = min(vp.safeW - 40 * U, floor(440 * U))
        local th = floor(34 * U)
        local ty = vp.safeY + 56 * U
        local tBg = display.newRect(hg, vp.cx, ty, tw, th)
        tBg:setFillColor(0.12, 0.09, 0.05, 0.88)
        local tLbl = display.newText({
            parent = hg,
            text = ctrl.toastText,
            x = vp.cx,
            y = ty,
            width = tw - 20 * U,
            align = "center",
            font = fontTitle(),
            fontSize = max(10, floor(12.5 * U)),
        })
        tLbl:setFillColor(0.96, 0.88, 0.56)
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
