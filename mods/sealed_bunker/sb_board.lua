-- sb_board.lua: the painted room, its lights, the door signs, and the camera over a board larger than the screen.
local ctx = ...
local D, B = ctx.data, ctx.battle
local Board = {}
local GOLD, CREAM = { 0.98, 0.80, 0.40 }, { 1.0, 0.92, 0.74 }

local function tint(o, c, a) if o then o:setFillColor(c[1], c[2], c[3], a or c[4] or 1) end return o end
local function img(parent, path, x, y, w, h)
    local ok, o = pcall(display.newImageRect, parent, path, w, h)
    if not (ok and o) then return nil end
    o.x, o.y = x, y
    return o
end

-- Camera --------------------------------------------------------------------------------------------------------
-- The picture of a room is one cell wider than the board and 0.7 cells taller: walls on the sides, above and below.
local Cam = { s = 1, blockTaps = 0 }
Board.cam = Cam
local WALL_W, WALL_H, SIDE, NEAR, MOST = 1, 0.7, 0.39, 0.0917, 1.35

function Cam.cellSize() return SHK * NEAR end
local function freeArea() -- between the game's side columns and under the status strip
    local top = ctx.ui.stripBottom()
    return SHK * SIDE, top, SW - 2 * SHK * SIDE, SH - top
end

local function clampAxis(c, half, from, size)
    if half * 2 <= size then return from + size / 2 end
    return math.max(from + size - half, math.min(from + half, c))
end
local function apply(s, x, y, ms)
    local v = Cam.view
    if not (v and v.removeSelf) then return end
    s = math.max(Cam.fit, math.min(MOST, s))
    local ax, ay, aw, ah = freeArea()
    x = clampAxis(x, (D.COLS + WALL_W) * Cam.cell * s / 2, ax, aw)
    y = clampAxis(y, (D.ROWS + WALL_H) * Cam.cell * s / 2, ay, ah)
    transition.cancel("sb_cam")
    Cam.s, Cam.x, Cam.y = s, x, y
    if ms then
        transition.to(v, { time = ms, x = x, y = y, xScale = s, yScale = s, transition = easing.outQuad, tag = "sb_cam" })
    else
        v.x, v.y, v.xScale, v.yScale = x, y, s, s
    end
end

function Cam.stop()
    transition.cancel("sb_cam")
    ctx.ui.setWheel(nil)
    Cam.view, Cam.drag, Cam.unit = nil, nil, nil
end

local function offset(cx, cy) return ((cx - 0.5) - D.COLS / 2) * Cam.cell, ((cy - 0.5) - D.ROWS / 2) * Cam.cell end
function Cam.focus(cx, cy, ms, always) -- brings a cell near the middle, unless it already sits well inside the view
    if not (Cam.view and cx and cy) or Cam.s <= Cam.fit * 1.02 then return end
    local ax, ay, aw, ah = freeArea()
    local ox, oy = offset(cx, cy)
    local px, py = (Cam.x + ox * Cam.s - ax) / aw, (Cam.y + oy * Cam.s - ay) / ah
    if not always and px > 0.24 and px < 0.76 and py > 0.24 and py < 0.76 then return end
    apply(Cam.s, ax + aw / 2 - ox * Cam.s, ay + ah / 2 - oy * Cam.s, ms or 320)
end
local function between(a, b, cells) -- the middle of a and b, but never so far that a leaves the view
    local reach = math.max(0, cells / 2 - 1.2)
    return a + math.max(-reach, math.min(reach, (b - a) / 2))
end
function Cam.follow() -- called after every board update: looks at whoever acts now
    if not Cam.view then return end
    local u = main.battle:getCurrentUnitObj()
    if not u or u.isDead or not u.x then return end
    local key = tostring(u.id) .. "/" .. u.x .. "/" .. u.y
    if key ~= Cam.unit then
        Cam.unit = key
        local h = main.battle:getHeroObj()
        if u.isControlPlayer or not h or h.isDead then return Cam.focus(u.x, u.y, 320) end
        local _, _, aw, ah = freeArea() -- an enemy acts: show who shoots and who is shot at
        local c = Cam.cell * Cam.s
        Cam.focus(between(u.x, h.x, aw / c), between(u.y, h.y, ah / c), 320, true)
    end
end
function Cam.zoom(s, ex, ey) -- keeps the board point under (ex, ey) where it is
    if not Cam.view then return end
    local ax, ay, aw, ah = freeArea()
    ex, ey = ex or ax + aw / 2, ey or ay + ah / 2
    s = math.max(Cam.fit, math.min(MOST, s))
    local k = s / Cam.s
    apply(s, ex + (Cam.x - ex) * k, ey + (Cam.y - ey) * k, 140)
end
function Cam.isWhole() return Cam.view ~= nil and Cam.s <= Cam.fit * 1.02 end
function Cam.toggle() -- the whole room, or close to the hero
    if not Cam.view then return end
    if Cam.isWhole() and Cam.fit < 0.98 then
        local h = main.battle:getHeroObj()
        Cam.s = 1
        if h then Cam.focus(h.x, h.y, 260, true) end
    else
        apply(Cam.fit, 0, 0, 260)
    end
end

function Cam.start(v)
    local _, _, aw, ah = freeArea()
    Cam.view, Cam.cell, Cam.drag, Cam.unit = v, v.cellWidth, nil, nil
    Cam.fit = math.min(1, aw / ((D.COLS + WALL_W) * Cam.cell), ah / ((D.ROWS + WALL_H) * Cam.cell))
    apply(Cam.fit, 0, 0) -- first the whole room, then down to the hero
    B.after(900, "camera", function()
        local h = Cam.view == v and not Cam.drag and Cam.isWhole() and Cam.fit < 0.98 and main.battle:getHeroObj()
        if not h or h.isDead then return end
        Cam.s = 1
        Cam.focus(h.x, h.y, 420, true)
    end)
    ctx.ui.setWheel(function(ev)
        local ax, ay, w, hh = freeArea()
        if not Cam.view or ctx.ui.isBlocking() or ev.x < ax or ev.x > ax + w or ev.y < ay or ev.y > ay + hh then return false end
        Cam.zoom(Cam.s * (ev.scrollY > 0 and 0.87 or 1.15), ev.x, ev.y)
        return true
    end)
end

function Cam.touch(ev) -- one finger drags the room; a drag is never also a tap
    if not Cam.view then return false end
    local t = Cam.drag
    if ev.phase == "began" then
        if not t then Cam.drag = { id = ev.id, x = ev.x, y = ev.y, cx = Cam.x, cy = Cam.y } end
        return false
    end
    if not t or t.id ~= ev.id then return false end
    if ev.phase == "moved" then
        local dx, dy = ev.x - t.x, ev.y - t.y
        if not t.on and dx * dx + dy * dy > (SHK * 0.018) ^ 2 then
            t.on = true
            display.getCurrentStage():setFocus(ev.target, ev.id)
        end
        if t.on then apply(Cam.s, t.cx + dx, t.cy + dy) end
        return t.on == true
    end
    Cam.drag = nil
    if t.on then
        display.getCurrentStage():setFocus(ev.target, nil)
        Cam.blockTaps = system.getTimer() + 220
    end
    return t.on == true
end

function Cam.tap(ev)
    local v = Cam.view
    if not v or system.getTimer() < Cam.blockTaps then return true end
    local lx, ly = v:contentToLocal(ev.x, ev.y)
    local x, y = math.floor((lx + v.mapWidth / 2) / Cam.cell) + 1, math.floor((ly + v.mapHeight / 2) / Cam.cell) + 1
    if x >= 1 and x <= D.COLS and y >= 1 and y <= D.ROWS then main.battle.graphic:actionMapCell({ cellX = x, cellY = y }) end
    return true
end

-- Room picture ----------------------------------------------------------------------------------------------------
local alarmLight
function Board.stop() -- before the board goes away: transitions must not outlive their pictures
    transition.cancel("sb_light")
    ctx.gas.forget()
    Cam.stop()
    alarmLight = nil
end

function Board.paint(v, battle)
    Board.stop()
    local run = battle.run
    local w, h, c = v.mapWidth, v.mapHeight, v.cellWidth
    local depth = D.stratum(run.floor)
    local key = run.kind == "lift" and "lift" or depth
    local pw, ph = c * (D.COLS + WALL_W), c * (D.ROWS + WALL_H)
    tint(display.newRect(v.groupBg, 0, 0, w * 4, h * 4), { 0.035, 0.030, 0.027 })
    if not img(v.groupBg, "image/battle/sb/room_" .. key .. ".jpg", 0, 0, pw, ph) then
        tint(display.newRect(v.groupBg, 0, 0, w, h), { 0.22, 0.19, 0.16 })
    end
    local function at(x, y) return (x - 0.5 - D.COLS / 2) * c, (y - 0.5 - D.ROWS / 2) * c end
    for _, m in pairs(run.room.marks) do
        local x, y = at(m.x, m.y)
        local o = img(v.groupBg, "image/battle/terrain/" .. D.marks[depth][m.n] .. ".png", x, y, c * 0.92, c * 0.92)
        if o then
            o.rotation = m.turn
            tint(o, { 0.62, 0.60, 0.58 }, 0.60)
        end
    end
    for i, l in ipairs(D.lamps[key]) do
        local x, y = at(l[1], 0.9)
        local g = img(v.groupBg, "image/battle/sb/glow.png", x, y, c * 3.4, c * 3.0)
        if g then
            g.blendMode = "add"
            tint(g, l[3])
            g.alpha = 0.30 * l[2]
            if i == 1 then transition.to(g, { time = 90, delay = 1400, alpha = 0.10, iterations = -1, transition = easing.continuousLoop, tag = "sb_light" }) end
        end
    end
    v.grid:toFront()
    v.grid.alpha = 0.16
    v.grid.strokeWidth = math.max(1, c * 0.012)
    alarmLight = display.newRect(v.groupBg, 0, 0, pw, ph)
    alarmLight:setFillColor(0.85, 0.06, 0.02)
    alarmLight.blendMode = "add"
    alarmLight.isVisible = false
    if run.room.dark then
        battle.shade = display.newRect(v.groupBg, 0, 0, pw, ph)
        battle.shade:setFillColor(0.005, 0.01, 0.03, 0.72)
    end
end

function Board.redLight(on) -- the alarm lamp turns over the room while reinforcements are inside
    local a = alarmLight
    if not (a and a.removeSelf) then return end
    transition.cancel(a)
    a.isVisible = on
    if on then
        a.alpha = 0.04
        transition.to(a, { time = 1100, alpha = 0.22, iterations = -1, transition = easing.continuousLoop, tag = "sb_light" })
    end
end

function Board.markCells() -- after a clear nothing costs AP, so only what can still be used is lit
    for _, cell in ipairs(main.battle:getCellList() or {}) do
        local id, o = cell.objId, cell:getXYImageObj()
        if o and o.setSelect then o:setSelect((D.boxOf(id) or id == "sb_door" or id == "sb_lift") and true or false) end
    end
end

function Board.doorSign(g, cell, width, run)
    local kind = "lift"
    if cell.objId == "sb_door" then
        kind = nil
        for _, d in ipairs(run.room.doors) do if d.x == cell.x and d.y == cell.y then kind = d.kind end end
    end
    if not kind then return end
    local s = display.newText({ parent = g, text = D.T("k_" .. kind), x = 0, y = width * 0.385, font = ctx.ui.font("mono"), fontSize = math.max(8, width * 0.17) })
    if s.width > width * 1.04 then s.xScale, s.yScale = width * 1.04 / s.width, width * 1.04 / s.width end
    local plate = display.newRect(g, 0, width * 0.385, s.width * s.xScale + width * 0.10, width * 0.23)
    plate:setFillColor(0.07, 0.05, 0.035, 0.90)
    s:toFront()
    tint(s, GOLD)
    if kind ~= "lift" then -- an enamel sign on the door leaf
        local r = width * 0.215
        local disc = display.newCircle(g, 0, width * 0.02, r)
        disc:setFillColor(0.09, 0.065, 0.045, 0.94)
        disc.strokeWidth = math.max(1, width * 0.025)
        disc:setStrokeColor(GOLD[1], GOLD[2], GOLD[3], 0.85)
        tint(img(g, D.icon(kind), 0, width * 0.02, r * 1.45, r * 1.45), CREAM)
    end
end

return Board
