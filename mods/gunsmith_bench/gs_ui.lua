-- gs_ui.lua: single-screen attachment custom UI (no PARTS crafting tab, no SERVICE tab).
-- Vanilla Day R parchment, leather frame, ragged slot cards, gray2 buttons, and system fonts loaded at runtime.
-- Entry points: UI.open(), UI.close(), UI.toggle(), UI.installEntry() (HUD button "GUNSMITH" and G key). Lua 5.1.
local ctx = ...
ctx = ctx or {}

local ModAPI = ctx.ModAPI
local D = ctx.data
local H = ctx.bench
local env = ctx.env

local UI = {}

local INK = { 0.11, 0.08, 0.04 }
local CREAM = { 1.0, 0.92, 0.74 }
local MUTE = { 0.38, 0.28, 0.16 }
local GOOD = { 0.16, 0.42, 0.08 }
local BAD = { 0.62, 0.10, 0.06 }

local BTN_STYLE = {
    green = { 0.745, 0.749, 0.341, 1 },
    beige = { 1.0, 0.820, 0.557, 1 },
    off = { 0.55, 0.53, 0.50, 0.85 },
}

local SPR = {
    paper = "image/texture/bg_paper.jpg",
    net = "image/texture/bg_net.jpg",
    edge = "image/texture/edge_leather.png",
    corner = "image/interface/leather_corner.png",
    dots = "image/texture/dotted_line.png",
    ribbon = "image/interface/bg/name_bg.png",
    plate = "image/interface/price_plate.png",
    ragged = "image/interface/item_rarity/slot_bg_ragged_r%d.png",
    glow = "image/interface/bg/frame_bright.png",
    btn = "image/interface/buttons/button_gray2.png",
    close = "image/interface/buttons/shop_button2.png",
    pill = "image/interface/buttons/button_gray2_square.png",
    arrow = "image/interface/arrow/back.png",
    iconTarget = "image/interface/icon/icon_target.png",
    iconFight = "image/interface/icon/icon_fight.png",
}

local FONT_TITLE, FONT_MONO, FONT_BODY

local function loadFont(ttf, fallback)
    if native and type(native.newFont) == "function" then
        local ok, f = pcall(native.newFont, ttf)
        if ok and f then return f end
    end
    return fallback
end

local function fonts()
    if not FONT_TITLE then
        local sb = native and native.systemFontBold or nil
        local sf = native and native.systemFont or nil
        FONT_TITLE = loadFont("russo_one.ttf", sb)
        FONT_MONO = loadFont("freemono_bold.ttf", sb)
        FONT_BODY = loadFont("freemono.ttf", sf)
    end
end

local S = {
    root = nil,
    weapons = {},
    sel = 1,
    draftMuzzle = nil,
    draftOptic = nil,
    page = 0,
    msg = "",
    msgBad = false,
    m = nil,
}

local function clamp(x, lo, hi)
    if x < lo then return lo end
    if x > hi then return hi end
    return x
end

local function metrics()
    local sw = math.max(320, tonumber(display.actualContentWidth) or tonumber(display.contentWidth) or 1280)
    local sh = math.max(240, tonumber(display.actualContentHeight) or tonumber(display.contentHeight) or 720)
    local left = tonumber(display.screenOriginX) or 0
    local top = tonumber(display.screenOriginY) or 0
    local notch = 0
    if type(display.getSafeAreaInsets) == "function" then
        local ok, t, l, b, r = pcall(display.getSafeAreaInsets)
        if ok then
            notch = math.max(tonumber(l) or 0, tonumber(r) or 0)
            top = top + (tonumber(t) or 0)
            sh = sh - (tonumber(t) or 0) - (tonumber(b) or 0)
        end
    end
    local safeW = math.max(300, sw - 2 * notch)
    local safeH = math.max(220, sh)
    return { left = left, top = top, sw = safeW, sh = safeH, cx = left + sw * 0.5, cy = top + sh * 0.5, u = clamp(math.min(safeW, safeH) / 1080, 0.52, 1.25) }
end

local function fs(n)
    return math.max(9.5, n * S.m.u)
end

local function image(parent, path, cx, cy, w, h)
    local obj
    if system and system.ResourceDirectory then
        local ok, o = pcall(display.newImageRect, parent, path, system.ResourceDirectory, w, h)
        if ok and o then obj = o end
    end
    if not obj then
        local ok2, o2 = pcall(display.newImageRect, parent, path, w, h)
        if ok2 and o2 then obj = o2 end
    end
    if obj then obj.x, obj.y = cx, cy end
    return obj
end

local function tint(obj, c, a)
    if obj then obj:setFillColor(c[1], c[2], c[3], a or c[4] or 1) end
end

local function rect(parent, x, y, w, h, c, stroke)
    local r = display.newRect(parent, x + w / 2, y + h / 2, w, h)
    tint(r, c)
    if stroke then
        r.strokeWidth = 1.5
        r:setStrokeColor(stroke[1], stroke[2], stroke[3], stroke[4] or 1)
    end
    return r
end

local function fitSize(str, size, maxW, factor)
    local need = #str * size * (factor or 0.58)
    return (need > maxW) and math.max(8, size * maxW / need) or size
end

local function text(parent, str, x, y, size, o)
    o = o or {}
    local opts = { parent = parent, text = tostring(str), x = x, y = y, font = o.font or FONT_BODY, fontSize = size }
    if o.width then opts.width, opts.align = o.width, o.align or "left" end
    local t = display.newText(opts)
    t.anchorX = o.ax or 0
    t.anchorY = o.ay or 0
    tint(t, o.color or INK)
    return t
end

local function textC(parent, str, cx, cy, size, o)
    o = o or {}
    o.ax, o.ay = 0.5, 0.5
    return text(parent, str, cx, cy, size, o)
end

local function panel(parent, x, y, w, h)
    return rect(parent, x, y, w, h, { 0.36, 0.24, 0.10, 0.13 }, { 0.36, 0.24, 0.10, 0.55 })
end

local function divider(parent, x, y, w)
    local d = image(parent, SPR.dots, x + w / 2, y, w, math.max(3, 4 * S.m.u))
    if d then tint(d, { 0, 0, 0 }, 0.55) else rect(parent, x, y, w, 1, { 0.24, 0.16, 0.08, 0.45 }) end
end

local function ribbon(parent, label, x, y, w, h)
    rect(parent, x, y, w, h, { 0.20, 0.13, 0.07, 0.94 })
    local r = image(parent, SPR.ribbon, x + w / 2, y + h / 2, w, h)
    if r then tint(r, { 0.30, 0.20, 0.10 }, 0.55) end
    text(parent, label, x + 12 * S.m.u, y + h / 2, fitSize(label, fs(30), w - 24 * S.m.u, 0.6), { font = FONT_TITLE, color = CREAM, ay = 0.5 })
end

local function itemImagePath(itemId)
    local o = itemId and rawget(env.itemTable, itemId) or nil
    if type(o) == "table" and type(o.image) == "string" and o.image ~= "" then
        return o.image
    end
    return nil
end

local function slotCard(parent, cx, cy, size, rarity, itemId, glow, imgOverride)
    local card = image(parent, string.format(SPR.ragged, rarity or 1), cx, cy, size, size)
    if not card then
        local r = display.newRect(parent, cx, cy, size, size)
        tint(r, { 0.78, 0.64, 0.46, 1 })
    end
    local path = imgOverride or itemImagePath(itemId)
    if path then
        image(parent, path, cx, cy, size * 0.78, size * 0.78)
    else
        local mark = image(parent, SPR.iconTarget, cx, cy, size * 0.42, size * 0.42)
        tint(mark, { 0.30, 0.20, 0.10 }, 0.28)
    end
    if glow then
        local g = image(parent, SPR.glow, cx, cy, size * 1.02, size * 1.02)
        tint(g, { 0.76, 1.0, 0.45 }, 0.96)
    end
    return card
end

local function bindTouch(hit, base, fn)
    local pressing = false
    hit:addEventListener("touch", function(ev)
        local stage = display.getCurrentStage()
        if ev.phase == "began" then
            pressing = true
            hit:setFillColor(base[1] * 0.78, base[2] * 0.76, base[3] * 0.70, base[4] or 1)
            if stage and stage.setFocus then stage:setFocus(hit, ev.id) end
            return true
        elseif pressing and (ev.phase == "ended" or ev.phase == "cancelled") then
            pressing = false
            tint(hit, base)
            if stage and stage.setFocus then stage:setFocus(nil, ev.id) end
            if ev.phase == "ended" then
                local b = hit.contentBounds
                if type(b) ~= "table" or not ev.x or (ev.x >= b.xMin - 6 and ev.x <= b.xMax + 6 and ev.y >= b.yMin - 6 and ev.y <= b.yMax + 6) then
                    local ok, err = pcall(fn)
                    if not ok then S.msg, S.msgBad = "Error: " .. tostring(err), true UI.render() end
                end
            end
            return true
        end
        return true
    end)
end

local function button(parent, cx, cy, w, h, label, style, fn, enabled)
    local on = enabled ~= false
    local base = on and (BTN_STYLE[style] or BTN_STYLE.beige) or BTN_STYLE.off
    local hit = image(parent, SPR.btn, cx, cy, w, h) or display.newRect(parent, cx, cy, w, h)
    tint(hit, base)
    textC(parent, label, cx, cy - 1, fitSize(label, fs(26), w - 22 * S.m.u, 0.6), { font = FONT_TITLE, color = on and INK or MUTE })
    if on then bindTouch(hit, base, fn) else hit:addEventListener("touch", function() return true end) end
    return hit
end

local function arrowPill(parent, cx, cy, size, dir, fn, enabled)
    local on = enabled ~= false
    local base = on and { 0.26, 0.18, 0.10, 0.96 } or { 0.26, 0.18, 0.10, 0.45 }
    local hit = image(parent, SPR.pill, cx, cy, size, size) or display.newRect(parent, cx, cy, size, size)
    tint(hit, base)
    local a = image(parent, SPR.arrow, cx, cy, size * 0.5, size * 0.5)
    if a then
        tint(a, { 1.0, 0.88, 0.50 }, on and 1 or 0.4)
        a.rotation = (dir == "right") and 0 or 180
    else
        textC(parent, dir == "right" and ">" or "<", cx, cy, size * 0.5, { font = FONT_TITLE, color = CREAM })
    end
    if on then bindTouch(hit, base, fn) else hit:addEventListener("touch", function() return true end) end
    return hit
end

local function meter(parent, x, y, w, h, frac, color)
    rect(parent, x, y, w, h, { 0.161, 0.098, 0.055, 0.96 })
    local f = clamp(frac, 0, 1)
    if f > 0 then rect(parent, x + 1, y + 1, math.max(1, (w - 2) * f), h - 2, color) end
end

local function selected()
    return S.weapons[S.sel]
end

local function resetDraft()
    local e = selected()
    S.draftMuzzle = e and e.muzzle or nil
    S.draftOptic = e and e.optic or nil
end

local function loadWeapons()
    S.weapons = H.weapons()
    if S.sel > #S.weapons then S.sel = #S.weapons end
    if S.sel < 1 then S.sel = 1 end
    resetDraft()
end

local function dirty(e)
    return S.draftMuzzle ~= e.muzzle or S.draftOptic ~= e.optic
end

local function optionsFor(e, slot)
    local opts = { false }
    local current = (slot == "muzzle") and e.muzzle or e.optic
    local draft = (slot == "muzzle") and S.draftMuzzle or S.draftOptic
    for _, code in ipairs(D.WEAPONS[e.baseId][slot] or {}) do
        local p = D.PARTS[code]
        if p and (H.count(p.itemId) >= 1 or current == code or draft == code) then
            opts[#opts + 1] = code
        end
    end
    return opts
end

local function readyCount(e, slot)
    local n = 0
    for _, code in ipairs(D.WEAPONS[e.baseId][slot] or {}) do
        n = n + H.count(D.PARTS[code].itemId)
    end
    return n
end

local function cycle(slot, dir)
    local e = selected()
    if not e then return end
    local opts = optionsFor(e, slot)
    local cur = (slot == "muzzle") and S.draftMuzzle or S.draftOptic
    local idx = 1
    for i, o in ipairs(opts) do
        if (o == false and cur == nil) or o == cur then idx = i end
    end
    idx = ((idx - 1 + dir) % #opts) + 1
    local val = opts[idx] or nil
    if slot == "muzzle" then S.draftMuzzle = val else S.draftOptic = val end
    S.msg = ""
    UI.render()
end

local function drawSheet(g, m)
    local U1 = m.u
    local back = image(g, SPR.net, m.cx, m.cy, m.sw, m.sh)
    if back then tint(back, { 0.8, 0.8, 0.8 }, 0.92) end
    local dim = display.newRect(g, m.cx, m.cy, m.sw, m.sh)
    tint(dim, { 0, 0, 0 }, back and 0.55 or 0.78)
    dim:addEventListener("touch", function() return true end)
    dim:addEventListener("tap", function() return true end)

    local sw, sh = m.sw * 0.94, m.sh * 0.90
    local paper = image(g, SPR.paper, m.cx, m.cy, sw, sh)
    if paper then tint(paper, { 1.0, 0.9, 0.8 }) else paper = display.newRect(g, m.cx, m.cy, sw, sh) tint(paper, { 0.76, 0.63, 0.47 }) end
    paper:addEventListener("touch", function() return true end)
    paper:addEventListener("tap", function() return true end)

    local et = clamp(12 * U1, 8, 15)
    local topE = image(g, SPR.edge, m.cx, m.cy - sh / 2 + et / 2, sw, et)
    if topE then topE.yScale = -1 end
    image(g, SPR.edge, m.cx, m.cy + sh / 2 - et / 2, sw, et)
    local leftE = image(g, SPR.edge, m.cx - sw / 2 + et / 2, m.cy, sh, et)
    if leftE then leftE.rotation = 90 end
    local rightE = image(g, SPR.edge, m.cx + sw / 2 - et / 2, m.cy, sh, et)
    if rightE then rightE.rotation = -90 end
    local cs = clamp(38 * U1, 24, 46)
    for _, c in ipairs({ { -1, -1, 0 }, { 1, -1, 90 }, { 1, 1, 180 }, { -1, 1, -90 } }) do
        local ci = image(g, SPR.corner, m.cx + c[1] * (sw / 2 - cs * 0.42), m.cy + c[2] * (sh / 2 - cs * 0.42), cs, cs)
        if ci then ci.rotation = c[3] end
    end

    local pad = 24 * U1
    local L = { x = m.cx - sw / 2 + pad, y = m.cy - sh / 2 + pad, w = sw - 2 * pad, h = sh - 2 * pad, gap = 12 * U1 }
    local headH = 48 * U1
    ribbon(g, "AK ATTACHMENTS", L.x, L.y, L.w, headH)
    local cl = 38 * U1
    local closeImg = image(g, SPR.close, L.x + L.w - cl * 0.6, L.y + headH / 2, cl, cl)
    if closeImg then bindTouch(closeImg, { 1, 1, 1, 1 }, UI.close) else button(g, L.x + L.w - cl * 0.6, L.y + headH / 2, cl, cl, "X", "beige", UI.close) end

    local msgH = 26 * U1
    L.cy = L.y + headH + 12 * U1
    L.ch = (L.y + L.h) - msgH - 6 * U1 - L.cy
    text(g, S.msg, L.x + 4 * U1, L.y + L.h - msgH / 2, fs(24), { font = FONT_MONO, color = S.msgBad and BAD or GOOD, ay = 0.5, width = L.w - 8 * U1 })
    return L
end

local function drawWeaponList(g, x, y, w, h)
    local U1 = S.m.u
    panel(g, x, y, w, h)
    ribbon(g, "BACKPACK", x + 4 * U1, y + 4 * U1, w - 8 * U1, 32 * U1)
    local top, pagerH, rowH, gap = y + 44 * U1, 40 * U1, 78 * U1, 6 * U1
    local per = math.max(1, math.floor((h - 44 * U1 - pagerH) / (rowH + gap)))
    local pages = math.max(1, math.ceil(#S.weapons / per))
    if S.page >= pages then S.page = pages - 1 end
    if #S.weapons == 0 then
        text(g, "Put an AKM or AK-74 in your\nbackpack to attach\nPBS-1, OKP-7, or PSO-1M2.", x + 10 * U1, top + 6 * U1, fs(21), { font = FONT_BODY, color = MUTE, width = w - 20 * U1 })
    end
    for i = 1, per do
        local idx = S.page * per + i
        local e = S.weapons[idx]
        if not e then break end
        local ry = top + (i - 1) * (rowH + gap)
        local isSel = idx == S.sel
        local row = rect(g, x + 6 * U1, ry, w - 12 * U1, rowH,
            isSel and { 0.62, 0.45, 0.20, 0.38 } or { 0.36, 0.24, 0.10, 0.10 },
            isSel and { 0.76, 1.0, 0.45, 0.95 } or { 0.36, 0.24, 0.10, 0.5 })
        row:addEventListener("touch", function(ev)
            if ev.phase == "ended" then S.sel = idx resetDraft() S.msg = "" UI.render() end
            return true
        end)
        slotCard(g, x + 6 * U1 + rowH * 0.5, ry + rowH / 2, rowH - 6 * U1, 1, e.id, false)
        local tx, tw = x + 6 * U1 + rowH + 6 * U1, w - 12 * U1 - rowH - 12 * U1
        local name = env.nameOf(e.baseId)
        text(g, name, tx, ry + 8 * U1, fitSize(name, fs(25), tw, 0.6), { font = FONT_TITLE, color = INK })
        local sub = (e.muzzle or e.optic) and ((e.muzzle and D.PARTS[e.muzzle].shortName or "") .. ((e.muzzle and e.optic) and " + " or "") .. (e.optic and D.PARTS[e.optic].shortName or "")) or "stock"
        text(g, sub, tx, ry + 8 * U1 + fs(28), fs(19), { font = FONT_MONO, color = MUTE })
        meter(g, tx, ry + rowH - 16 * U1, tw, 8 * U1, e.durPct, e.durPct > 0.5 and { 0.62, 0.78, 0.30, 1 } or { 0.80, 0.34, 0.14, 1 })
    end
    local py = y + h - pagerH / 2 - 2 * U1
    arrowPill(g, x + 26 * U1, py, 32 * U1, "left", function() S.page = (S.page - 1) % pages UI.render() end, pages > 1)
    textC(g, (S.page + 1) .. " / " .. pages, x + w / 2, py, fs(24), { font = FONT_MONO, color = INK })
    arrowPill(g, x + w - 26 * U1, py, 32 * U1, "right", function() S.page = (S.page + 1) % pages UI.render() end, pages > 1)
end

local function drawOneSlot(g, e, slot, cx, y, size, pill)
    local U1 = S.m.u
    local cy = y + size / 2
    local cur = (slot == "muzzle") and S.draftMuzzle or S.draftOptic
    local equipped = (slot == "muzzle") and e.muzzle or e.optic
    local part = cur and D.PARTS[cur] or nil
    slotCard(g, cx, cy, size, part and part.tier + 1 or 1, part and part.itemId or nil, part and (cur ~= equipped))

    local pw, ph = size * 0.93, math.max(18, math.floor(size * 0.16))
    local plate = image(g, SPR.plate, cx, y + ph / 2 + 4 * U1, pw, ph)
    if plate then tint(plate, { 1.0, 0.902, 0.706 }, 0.96) end
    local title = (slot == "muzzle") and "MUZZLE" or "OPTIC"
    textC(g, title, cx, y + ph / 2 + 4 * U1, fitSize(title, fs(20), pw - 6, 0.6), { font = FONT_TITLE, color = { 0.095, 0.130, 0.057 } })

    local sh = math.max(22, math.floor(size * 0.22))
    rect(g, cx - size * 0.45, y + size - sh - 4 * U1, size * 0.9, sh, { 0.09, 0.06, 0.03, 0.88 })
    local label = part and part.shortName or "Empty"
    textC(g, label, cx, y + size - sh / 2 - 4 * U1, fitSize(label, fs(20), size * 0.86, 0.58), { font = FONT_TITLE, color = CREAM })

    local fy = y + size + 6 * U1 + pill / 2
    arrowPill(g, cx - pill * 0.85, fy, pill, "left", function() cycle(slot, -1) end)
    arrowPill(g, cx + pill * 0.85, fy, pill, "right", function() cycle(slot, 1) end)
    if not part then
        local avail = readyCount(e, slot)
        local hint = (avail > 0) and (avail .. " ready") or "craft at Firearms Bench"
        textC(g, hint, cx, y + size * 0.68, fitSize(hint, fs(15), size * 0.88, 0.58), { font = FONT_MONO, color = (avail > 0) and GOOD or MUTE })
    end
end

local function drawStatsPanel(g, e, x, y, w, h)
    local U1 = S.m.u
    panel(g, x, y, w, h)
    ribbon(g, "STATS", x + 4 * U1, y + 4 * U1, w - 8 * U1, 32 * U1)
    text(g, "current", x + 10 * U1 + w * 0.38, y + 42 * U1, fs(19), { font = FONT_MONO, color = MUTE })
    text(g, "new", x + 10 * U1 + w * 0.67, y + 42 * U1, fs(19), { font = FONT_MONO, color = MUTE })
    local rows = H.statRows(e, S.draftMuzzle, S.draftOptic)
    local rh = math.min(44 * U1, (h - 70 * U1) / math.max(1, #rows))
    for i, r in ipairs(rows) do
        local ry = y + 66 * U1 + (i - 1) * rh
        if i > 1 then divider(g, x + 8 * U1, ry - 2 * U1, w - 16 * U1) end
        text(g, r.label, x + 10 * U1, ry + rh / 2, fitSize(r.label, fs(22), w * 0.34, 0.6), { font = FONT_MONO, color = INK, ay = 0.5 })
        text(g, r.before, x + 10 * U1 + w * 0.38, ry + rh / 2, fitSize(r.before, fs(22), w * 0.27, 0.6), { font = FONT_MONO, color = INK, ay = 0.5 })
        local c = (r.better > 0 and GOOD) or (r.better < 0 and BAD) or INK
        text(g, r.after, x + 10 * U1 + w * 0.67, ry + rh / 2, fitSize(r.after, fs(22), w * 0.30, 0.6), { font = FONT_MONO, color = c, ay = 0.5 })
    end
end

local function applyDraft(e)
    local ok, res = H.assemble(e, S.draftMuzzle, S.draftOptic)
    if ok then
        S.msg, S.msgBad = "Updated: " .. env.nameOf(e.baseId), false
        loadWeapons()
        for i, w in ipairs(S.weapons) do
            if w.id == res then S.sel = i end
        end
        resetDraft()
    else
        S.msg, S.msgBad = tostring(res), true
    end
    UI.render()
end

function UI.render()
    if S.root then display.remove(S.root) S.root = nil end
    fonts()
    S.m = metrics()
    local U1 = S.m.u
    local layer = ModAPI.getOverlayLayer()
    local g = display.newGroup()
    layer:insert(g)
    S.root = g
    local L = drawSheet(g, S.m)

    local lw, rw = L.w * 0.26, L.w * 0.30
    local mw = L.w - lw - rw - 2 * L.gap
    drawWeaponList(g, L.x, L.cy, lw, L.ch)

    local mx, rx = L.x + lw + L.gap, L.x + lw + L.gap + mw + L.gap
    local e = selected()
    panel(g, mx, L.cy, mw, L.ch)
    if not e then
        text(g, "No AKM or AK-74 found in backpack.", mx + 16 * U1, L.cy + 16 * U1, fs(24), { font = FONT_MONO, color = MUTE })
        return
    end

    ribbon(g, env.nameOf(e.baseId), mx + 4 * U1, L.cy + 4 * U1, mw - 8 * U1, 34 * U1)
    local btnH = 46 * U1
    local innerY = L.cy + 44 * U1
    local innerH = L.ch - 44 * U1 - btnH - 14 * U1
    local previewH = innerH * 0.44
    local pv = math.min(previewH * 0.90, mw * 0.46)

    rect(g, mx + 12 * U1, innerY, mw - 24 * U1, previewH - 4 * U1, { 0.14, 0.11, 0.08, 0.88 }, { 0.44, 0.33, 0.18, 0.85 })
    local buildPath, buildKey = D.resolveBuildIcon(e.baseId, S.draftMuzzle, S.draftOptic)
    local showPath = buildPath or itemImagePath(e.baseId) or SPR.iconFight
    local wi = image(g, showPath, mx + mw / 2, innerY + (previewH - 4 * U1) / 2, pv * (170 / 167), pv)
    if not wi then
        textC(g, env.nameOf(e.baseId), mx + mw / 2, innerY + (previewH - 4 * U1) / 2, fs(28), { font = FONT_TITLE, color = CREAM })
    end
    if buildKey then
        local bwBadge, bhBadge = 110 * U1, 20 * U1
        rect(g, mx + mw - 12 * U1 - bwBadge - 6 * U1, innerY + 6 * U1, bwBadge, bhBadge, { 0.18, 0.34, 0.10, 0.92 }, { 0.62, 0.82, 0.30, 0.9 })
        textC(g, "COMBO ART", mx + mw - 12 * U1 - bwBadge / 2 - 6 * U1, innerY + 6 * U1 + bhBadge / 2, fs(14), { font = FONT_TITLE, color = CREAM })
    end

    local slotsTop, slotsH = innerY + previewH, innerH - previewH
    local gap, pill = 26 * U1, 30 * U1
    local size = math.floor(math.min((mw - 32 * U1 - gap) / 2, slotsH - pill - 18 * U1, 175 * U1))
    local totalW = 2 * size + gap
    local x0, cardY = mx + (mw - totalW) / 2, slotsTop + 10 * U1
    local stemTopY, busY = innerY + previewH - 4 * U1, innerY + previewH + 3 * U1
    local lineCol = { 0.52, 0.39, 0.20, 0.85 }
    local c1, c2 = x0 + size / 2, x0 + size + gap + size / 2
    rect(g, mx + mw / 2 - 1, stemTopY, 2, busY - stemTopY, lineCol)
    rect(g, c1, busY - 1, c2 - c1, 2, lineCol)
    rect(g, c1 - 1, busY, 2, cardY - busY, lineCol)
    rect(g, c2 - 1, busY, 2, cardY - busY, lineCol)
    drawOneSlot(g, e, "muzzle", c1, cardY, size, pill)
    drawOneSlot(g, e, "optic", c2, cardY, size, pill)

    local by = L.cy + L.ch - btnH / 2 - 6 * U1
    local bw = math.min(185 * U1, (mw - 30 * U1) / 2)
    local d = dirty(e)
    button(g, mx + mw / 2 - bw / 2 - 6 * U1, by, bw, btnH, "APPLY", "green", function() applyDraft(e) end, d)
    button(g, mx + mw / 2 + bw / 2 + 6 * U1, by, bw, btnH, "RESET", "beige", function() resetDraft() S.msg = "" UI.render() end, d)

    drawStatsPanel(g, e, rx, L.cy, rw, L.ch)
end

function UI.isOpen()
    return S.root ~= nil
end

function UI.close()
    if S.root then display.remove(S.root) S.root = nil end
end

function UI.open()
    if UI.isOpen() or type(display) ~= "table" or type(ModAPI.getOverlayLayer) ~= "function" then return end
    S.page, S.msg = 0, ""
    loadWeapons()
    UI.render()
end

function UI.toggle()
    if UI.isOpen() then UI.close() else UI.open() end
end

function UI.installEntry()
    if type(ModAPI.registerHudWidget) == "function" then
        ModAPI.registerHudWidget("gunsmith_bench_button", {
            hideInMenu = true,
            build = function(grp)
                fonts()
                local m = metrics()
                local right = m.cx + m.sw * 0.5
                local bw, bh = 128 * m.u, 40 * m.u
                local bx = right - 74 * m.u
                local by = m.top + 115 * m.u
                local hit = image(grp, SPR.btn, bx, by, bw, bh) or display.newRect(grp, bx, by, bw, bh)
                local base = BTN_STYLE.beige
                tint(hit, base)
                local t = display.newText({ parent = grp, text = "GUNSMITH", x = bx, y = by - 1 * m.u, font = FONT_TITLE, fontSize = math.max(10, 16 * m.u) })
                tint(t, INK)
                bindTouch(hit, base, UI.toggle)
            end,
        })
    end
    if type(ModAPI.addKeybind) == "function" then
        ModAPI.addKeybind("g", function() UI.toggle() end)
        ModAPI.addKeybind("escape", function() if UI.isOpen() then UI.close() end end)
    end
end

return UI
