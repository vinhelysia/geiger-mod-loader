-- ui_kit.lua: paper windows, buttons, item cards and scrolling grids for other mods.
-- Built on the same frame, touch ownership and fonts as the camp plot manager. Positions are content pixels; font sizes are units.
local ctx = ...
local FW, W, ModAPI = ctx.FW, ctx.camp.widgets, ctx.ModAPI
local max, min, floor, ceil, abs = math.max, math.min, math.floor, math.ceil, math.abs
local C = W.colors
local Kit = { COLORS = C, scroll = {} }

local INK, CREAM, MUTE, BAD = C.ink, C.cream, C.mute, C.bad
local GOLD = { 0.98, 0.80, 0.40 }
C.gold = GOLD
local IMG = {
    slot = "image/interface/item_rarity/slot_bg_ragged_r1.png", glow = "image/interface/bg/frame_bright.png",
    plate = "image/interface/price_plate.png", dots = "image/texture/dotted_line.png",
}

local fonts = {}
function Kit.font(kind) -- "title", "mono" or "body"
    if not fonts[kind] then
        local file = kind == "title" and "russo_one.ttf" or kind == "body" and "freemono.ttf" or "freemono_bold.ttf"
        fonts[kind] = W.safeFont(file, native and (kind == "body" and native.systemFont or native.systemFontBold))
    end
    return fonts[kind]
end

local function unitOf(m) return max(0.62, min(1.5, min(m.safeW, m.safeH) / 720)) end
function Kit.metrics()
    local m = W.metrics()
    return m, unitOf(m)
end

-- Windows and layers ------------------------------------------------------------------------------------------------
local windows = {} -- open windows, the topmost last
local function swallow() return true end

local function find(id)
    for i, w in ipairs(windows) do if w.id == id then return w, i end end
end
function Kit.isOpen(id)
    if id then return find(id) ~= nil end
    return #windows > 0
end

local function dispose(win)
    if win.closed then return end
    win.closed = true
    W.release()
    for i = #windows, 1, -1 do if windows[i] == win then table.remove(windows, i) end end
    if win.group and win.group.removeSelf then win.group:removeSelf() end
end

function Kit.layer(id) -- a bare group above the game, for strips and full-screen cards; close it with Kit.close
    local m, U = Kit.metrics()
    local g = display.newGroup()
    ModAPI.getOverlayLayer():insert(g)
    return { id = id, group = g, m = m, U = U, x = m.safeLeft, y = m.safeTop, w = m.safeW, h = m.safeH, surfaces = {}, bare = true }
end

-- spec = { id, title, line, w, h (units, clamped to the screen), onClose }. Opening an id again redraws it in place.
function Kit.open(spec)
    local old = find(spec.id)
    if old then dispose(old) end
    local win = Kit.layer(spec.id)
    win.bare = nil
    local m, U, g = win.m, win.U, win.group
    local w = min(m.safeW - 24 * U, (spec.w or 4000) * U)
    local h = min(m.safeH - 24 * U, (spec.h or 4000) * U)
    local x, y = m.safeCx - w / 2, m.safeCy - h / 2
    local dim = display.newRect(g, m.centerX, m.centerY, m.viewW + 4, m.viewH + 4)
    dim:setFillColor(0.05, 0.035, 0.02, 0.72)
    dim.isHitTestable = true
    for _, e in ipairs({ "touch", "tap", "mouse" }) do dim:addEventListener(e, swallow) end
    win.x, win.y, win.w, win.h = x, y, w, h
    local head = W.drawChrome(g, m, U, x, y, w, h, nil, { title = spec.title or "", line = spec.line or "" }, Kit.font("title"), function()
        Kit.close(win)
        if spec.onClose then spec.onClose() end
    end)
    win.body = { x = x + 16 * U, y = y + head + 12 * U, w = w - 32 * U, h = h - head - 26 * U }
    windows[#windows + 1] = win
    return win
end

function Kit.close(win) -- a window, a layer or a window id
    if type(win) == "string" then win = find(win) end
    if not win or win.closed then return end
    local shield = not win.bare
    dispose(win)
    if shield then W.shield() end -- the tap that closed the window must not reach the map below
end

-- Drawing -------------------------------------------------------------------------------------------------------
function Kit.image(win, path, cx, cy, w, h, tint, parent) return W.drawImg(parent or win.group, path, cx, cy, w, h, tint) end
function Kit.box(win, x, y, w, h, fill, stroke, parent) -- x, y is the top left corner
    return W.drawRect(parent or win.group, x + w / 2, y + h / 2, w, h, fill, stroke, stroke and max(1, 1.5 * win.U))
end

local function shorten(s) -- one character less, never half of a UTF-8 letter
    repeat s = s:sub(1, -2) until #s < 2 or (s:byte(-1) or 0) < 128 or (s:byte(-1) or 0) >= 192
    if (s:byte(-1) or 0) >= 192 then s = s:sub(1, -2) end
    return s
end
-- o = { font, color, ax, ay, max (width: shrinks to 72 percent, then shortens), width (wraps), align, parent }
function Kit.text(win, str, x, y, size, o)
    o = o or {}
    local px, m, parent = max(8, size * win.U), win.m, o.parent or win.group
    str = tostring(str or "")
    if o.width then
        local ov = max(1, min(m.uiOversample or 1, (m.textLimit or 1536) / o.width))
        local t = display.newText({ parent = parent, text = str, x = x, y = y, font = o.font or Kit.font("mono"), fontSize = px * ov, width = o.width * ov, align = o.align or "left" })
        t.xScale, t.yScale = 1 / ov, 1 / ov
        t.anchorX, t.anchorY = o.ax or 0, o.ay or 0
        local c = o.color or INK
        t:setFillColor(c[1], c[2], c[3], c[4] or 1)
        return t, t.height / ov
    end
    local t = W.addText(parent, str, x, y, px, { font = o.font or Kit.font("mono"), color = o.color or INK, ax = o.ax or 0, ay = o.ay or 0.5, m = m })
    if o.max and t.width * t.xScale > o.max then
        local base, s = t.xScale, str
        while #s > 3 and t.width * base * 0.72 > o.max do
            s = shorten(s)
            t.text = s .. ".."
        end
        local k = min(1, o.max / (t.width * base))
        t.xScale, t.yScale = base * k, base * k
    end
    return t, t.height * t.yScale
end

function Kit.section(win, str, x, y, w) -- a small heading with the game's dotted line under it; y is its middle
    Kit.text(win, str, x, y, 17, { font = Kit.font("title"), color = MUTE, max = w })
    local d = Kit.image(win, IMG.dots, x + w / 2, y + 15 * win.U, w, max(2, 3 * win.U), { 0, 0, 0, 0.5 })
    if not d then Kit.box(win, x, y + 14 * win.U, w, 1, { 0.24, 0.16, 0.08, 0.45 }) end
end

-- style: "green", "confirm", "red" or nil. o = { size (font units), off = true, sound, parent }
function Kit.button(win, cx, cy, w, h, label, style, fn, o)
    o = o or {}
    return W.addButton(o.parent or win.group, win.m, win.U, Kit.font("title"), cx, cy, w, h, label, o.off and "off" or style,
        not o.off and fn or nil, { fontSize = max(9, (o.size or 19) * win.U), sound = not o.off and (o.sound or "button_click") })
end

-- Item card: a = { parent, cx, cy, w, h, image, tint, name, tag, tagBad, qty, selected, faded, dark }; dark puts a dark field behind a white icon
function Kit.card(win, a)
    local p, U, cx, cy, w, h = a.parent or win.group, win.U, a.cx, a.cy, a.w, a.h
    if not W.drawImg(p, IMG.slot, cx, cy, w, h) then W.drawRect(p, cx, cy, w, h, { 0.78, 0.64, 0.46 }, C.leather, 1.5 * U) end
    local foot = (a.name or a.qty) and max(17 * U, h * 0.2) or 0
    local top = a.tag and max(15 * U, h * 0.165) or 0
    local size = min(w * 0.80, (h - foot - top) * 0.98)
    if a.dark then W.drawRect(p, cx, cy, w * 0.93, h * 0.93, { 0.13, 0.10, 0.07, 0.92 }) end
    local pic = a.image and W.drawImg(p, a.image, cx, cy + (top - foot) / 2, size, size, a.tint)
    if pic and a.faded then pic.alpha = 0.4 end
    if a.tag then
        local ty, fill = cy - h / 2 + top / 2 + 3 * U, a.tagBad and { 0.58, 0.10, 0.06, 0.96 } or { 1.0, 0.902, 0.706, 0.96 }
        if not W.drawImg(p, IMG.plate, cx, ty, w * 0.93, top, fill) then W.drawRect(p, cx, ty, w * 0.93, top, fill) end
        Kit.text(win, a.tag, cx, ty, top / U * 0.62, { parent = p, ax = 0.5, max = w * 0.86, color = a.tagBad and CREAM or INK })
    end
    if foot > 0 then
        local fy = cy + h / 2 - foot / 2 - 3 * U
        W.drawRect(p, cx, fy, w - 5 * U, foot, { 0.09, 0.06, 0.03, 0.84 })
        local fs = foot / U * 0.58
        local room = w - 14 * U
        if a.qty then
            local q = Kit.text(win, a.qty, cx + w / 2 - 7 * U, fy, fs, { parent = p, ax = 1, color = GOLD, font = Kit.font("title"), max = room })
            room = room - q.width * q.xScale - 6 * U
        end
        if a.name and room > 20 * U then Kit.text(win, a.name, cx - w / 2 + 7 * U, fy, fs, { parent = p, color = CREAM, max = room }) end
    end
    if a.selected then W.drawImg(p, IMG.glow, cx, cy, w * 1.07, h * 1.07, { 0.76, 1.0, 0.45, 0.96 }) end
end

-- Scrolling grid ------------------------------------------------------------------------------------------------
local function setScroll(s, value)
    s.pos = FW.clampScroll(value, s.max)
    Kit.scroll[s.key] = s.pos
    s.content.y = -s.h / 2 + s.pos
    if s.thumb then
        local t = FW.computeThumbGeometry(s.pos, s.h, s.contentH, s.h, 720 * s.win.U)
        s.thumb.height, s.thumb.y = t.thumbH, s.y + s.h / 2 + t.thumbCenterY
    end
    local step = s.cellH + s.gap
    for row = max(1, floor(-s.pos / step)), min(s.rows, ceil((s.h - s.pos) / step) + 1) do -- rows are drawn when they first come near
        if not s.drawn[row] then
            s.drawn[row] = true
            for col = 1, s.cols do
                local i = (row - 1) * s.cols + col
                if i <= s.count then s.draw(s.content, i, -s.viewW / 2 + (col - 0.5) * s.cellW + (col - 1) * s.gap, (row - 0.5) * s.cellH + (row - 1) * s.gap, s.cellW, s.cellH) end
            end
        end
    end
end

local function cellAt(s, ex, ey)
    local x, y = s.box:contentToLocal(ex, ey)
    if abs(x) > s.viewW / 2 or abs(y) > s.h / 2 then return nil end
    x, y = x + s.viewW / 2, y + s.h / 2 - s.pos
    local col, row = floor(x / (s.cellW + s.gap)) + 1, floor(y / (s.cellH + s.gap)) + 1
    if col > s.cols or x - (col - 1) * (s.cellW + s.gap) > s.cellW or y - (row - 1) * (s.cellH + s.gap) > s.cellH then return nil end
    local i = (row - 1) * s.cols + col
    return i <= s.count and i or nil
end

-- a = { key, x, y, w, h, count, cols, cellH, gap, draw = function(parent, i, cx, cy, cw, ch), onTap = function(i) }
-- Scrolls by drag, bar or wheel when the rows do not fit, and keeps its place when the window is redrawn.
function Kit.grid(win, a)
    local U, gap = win.U, a.gap or 8 * win.U
    local rows = max(1, ceil(a.count / a.cols))
    local s = { win = win, key = win.id .. "/" .. a.key, x = a.x, y = a.y, w = a.w, h = a.h, count = a.count, cols = a.cols, cellH = a.cellH, gap = gap, rows = rows, draw = a.draw, drawn = {} }
    s.contentH = rows * a.cellH + (rows - 1) * gap
    s.max = max(0, s.contentH - a.h)
    local rail = s.max > 0 and 13 * U or 0
    s.viewW = a.w - (rail > 0 and rail + 7 * U or 0)
    s.cellW = (s.viewW - gap * (a.cols - 1)) / a.cols
    s.box = display.newContainer(win.group, s.viewW + 6 * U, a.h)
    s.box.x, s.box.y = a.x + s.viewW / 2, a.y + a.h / 2
    s.content = display.newGroup()
    s.box:insert(s.content)
    if rail > 0 then
        s.railX = a.x + a.w - rail / 2
        W.drawRect(win.group, s.railX, a.y + a.h / 2, rail, a.h, { 0.36, 0.24, 0.10, 0.28 }, { 0.36, 0.24, 0.10, 0.6 }, 1)
        s.thumb = W.drawRect(win.group, s.railX, a.y + a.h / 2, rail - 4 * U, a.h, { 0.72, 0.50, 0.20, 1 }, { 0.30, 0.19, 0.08, 1 }, 1)
    end
    local hit = display.newRect(win.group, a.x + a.w / 2, a.y + a.h / 2, a.w, a.h)
    hit.isVisible, hit.isHitTestable = false, true
    local g
    hit:addEventListener("touch", function(ev)
        if ev.phase == "began" then
            if g or not W.own(hit, ev.id) then return true end
            g = { id = ev.id, x = ev.x, y = ev.y, pos = s.pos, rail = rail > 0 and ev.x > s.railX - rail }
            if g.rail then setScroll(s, FW.scrollFromTrackY(ev.y - s.y - s.h / 2, s.h, s.thumb.height, s.max)) end
            return true
        end
        if not g or g.id ~= ev.id then return true end
        if ev.phase == "moved" then
            if g.rail then
                setScroll(s, FW.scrollFromTrackY(ev.y - s.y - s.h / 2, s.h, s.thumb.height, s.max))
            else
                if abs(ev.x - g.x) > 9 * U or abs(ev.y - g.y) > 9 * U then g.moved = true end
                if g.moved and s.max > 0 then setScroll(s, g.pos + ev.y - g.y) end
            end
        else
            local tap = ev.phase == "ended" and not g.rail and not g.moved
            g = nil
            W.drop(hit)
            local i = tap and a.onTap and cellAt(s, ev.x, ev.y)
            if i then
                W.playSound("button_click")
                a.onTap(i)
            end
        end
        return true
    end)
    hit:addEventListener("tap", swallow)
    win.surfaces[#win.surfaces + 1] = s
    setScroll(s, Kit.scroll[s.key] or 0)
    return s
end

-- Mouse wheel ---------------------------------------------------------------------------------------------------
local wheels = {}
function Kit.setWheel(id, fn) wheels[id] = fn end -- fn(event) returns true when it used the wheel; nil removes it
local function isWheel(ev) return ev.type == "scroll" and type(ev.scrollY) == "number" and ev.scrollY ~= 0 end
function FW._kitWheelAccept(ev) return isWheel(ev) and #windows > 0 end -- the map below an open window must not zoom
function FW._kitWheelHandler(ev)
    if not isWheel(ev) then return false end
    local win = windows[#windows]
    if not win then
        for _, fn in pairs(wheels) do if fn(ev) then return true end end
        return false
    end
    for _, s in ipairs(win.surfaces) do
        if s.max > 0 and ev.x >= s.x and ev.x <= s.x + s.w and ev.y >= s.y and ev.y <= s.y + s.h then
            setScroll(s, s.pos + (ev.scrollY > 0 and -1 or 1) * (s.cellH + s.gap) * 0.65)
        end
    end
    return true
end

return Kit
