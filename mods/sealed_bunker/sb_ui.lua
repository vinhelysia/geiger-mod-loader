-- sb_ui.lua: the prep window, the status strip, the lift card and the result card.
-- Every window comes from the Geiger UI Framework: its paper, buttons, item cards, scroll lists and mouse wheel.
local ctx = ...
local D, R, B, ModAPI = ctx.data, ctx.run, ctx.battle, ctx.ModAPI
local T = D.T
local UI = {}
local STRIP = 38 -- height of the status strip in units
local hud, cover

local function kit() return (ModAPI.getFramework("geiger_ui_kit", "2.2.0")) end
function UI.font(kind) return kit().font(kind) end
function UI.setWheel(fn) kit().setWheel(D.ID, fn) end
function UI.stripBottom()
    local m, U = kit().metrics()
    return m.safeTop + STRIP * U + 2 * U
end
function UI.isBlocking() return cover ~= nil or kit().isOpen() end

-- Prep window --------------------------------------------------------------------------------------------------
local prep
local function pickWeapon(e)
    local p = prep
    if p.pick[e.id] then
        p.pick[e.id] = nil
        for n = #p.order, 1, -1 do if p.order[n] == e.id then table.remove(p.order, n) end end
    else
        if #p.order >= p.limit then p.pick[table.remove(p.order, 1)] = nil end
        p.pick[e.id] = e
        p.order[#p.order + 1] = e.id
    end
    p.msg = nil
end

local drawPrep
local function drawSite(K, win, x, y, w, h) -- left: the station, the rules and the entry floor
    local U, p, c = win.U, prep, K.COLORS
    local best = ModAPI.getSaveData(D.ID).best or 0
    local artH = math.min(w * 0.58, h * 0.36)
    K.box(win, x - 3 * U, y - 3 * U, w + 6 * U, artH + 6 * U, { 0.13, 0.08, 0.04, 1 })
    local art = display.newContainer(win.group, w, artH)
    art.x, art.y = x + w / 2, y + artH / 2
    K.image(win, "image/battle/sb/lift_station.png", 0, 0, math.max(w, artH * 1.5), math.max(w / 1.5, artH), nil, art)
    local ly = y + artH + 14 * U
    local _, used = K.text(win, T("prep_rules"), x, ly, 16, { width = w })
    ly = ly + used + 18 * U
    K.text(win, best > 0 and T("best", best) or T("best0"), x, ly, 15, { color = c.mute, max = w })
    local level, mask = ctx.gas.worn() -- what the hero's face cover does against tear gas
    K.text(win, T("face" .. level, mask), x, ly + 16 * U, 15, { color = level == 0 and c.bad or level == 2 and c.good or nil, width = w })

    local floors = R.entryFloors(best)
    local per = math.max(4, math.min(6, #floors))
    while #floors > per do table.remove(floors, 2) end -- B1 and the deepest ones
    local gap, fy = 7 * U, y + h - 58 * U
    local fw = (w - gap * (per - 1)) / per
    K.section(win, T("start"), x, fy - 48 * U, w)
    for i, f in ipairs(floors) do
        K.button(win, x + fw / 2 + (i - 1) * (fw + gap), fy, fw, 42 * U, T("floor", f), p.floor == f and "green" or nil, function()
            p.floor = f
            drawPrep()
        end)
    end
    K.text(win, T("s" .. D.stratum(p.floor)) .. (p.floor > 1 and ". " .. T("entry_note") or ""), x, fy + 40 * U, 14.5, { color = c.mute, max = w })
end

local function drawKit(K, win, x, y, w, h) -- right: weapons, companion, buttons
    local U, p, c = win.U, prep, K.COLORS
    local btnH, allyH, gap = 52 * U, 96 * U, 8 * U
    local by = y + h - btnH / 2
    local allyY = by - btnH / 2 - 14 * U - allyH
    local gridY = y + 32 * U
    K.section(win, T("weapons") .. "  " .. #p.order .. "/" .. p.limit, x, y + 8 * U, w)
    local gridH = allyY - 46 * U - gridY
    local cols = math.max(4, math.min(7, math.floor(w / (140 * U))))
    if #p.weapons == 0 then
        K.text(win, T("weapons_empty"), x + w / 2, gridY + gridH / 2, 18, { ax = 0.5, color = c.bad })
    else
        K.grid(win, { key = "weapons", x = x, y = gridY, w = w, h = gridH, count = #p.weapons, cols = cols, cellH = math.min(gridH, w / cols * 0.94), gap = gap,
            draw = function(parent, i, cx, cy, cw, ch)
                local e = p.weapons[i]
                local low = e.ammoId and e.pack < e.use
                K.card(win, { parent = parent, cx = cx, cy = cy, w = cw, h = ch, image = e.image, name = e.name, selected = p.pick[e.id] ~= nil,
                    tag = not e.ammoId and T("melee") or low and T("no_ammo") or e.ammoId == e.id and "x" .. e.pack or T("rounds", e.pack), tagBad = low })
            end,
            onTap = function(i)
                pickWeapon(p.weapons[i])
                drawPrep()
            end })
    end

    K.section(win, T("companion"), x, allyY - 24 * U, w)
    local list = { false }
    for _, a in ipairs(p.allies) do list[#list + 1] = a end
    K.grid(win, { key = "allies", x = x, y = allyY, w = w, h = allyH, count = #list, cols = math.max(5, math.min(8, math.floor(w / (118 * U)))), cellH = allyH, gap = gap,
        draw = function(parent, i, cx, cy, cw, ch)
            local a = list[i]
            K.card(win, { parent = parent, cx = cx, cy = cy, w = cw, h = ch, image = a and a.image or D.icon("door"), dark = true,
                name = a and a.name or T("none"), tag = a and not a.fit and T("hurt") or nil, tagBad = true, faded = a and not a.fit,
                selected = (a and a.id or false) == (p.ally and p.ally.id or false) })
        end,
        onTap = function(i)
            local a = list[i]
            if a and not a.fit then return end
            p.ally = a or nil
            drawPrep()
        end })

    local goW, outW = math.min(260 * U, w * 0.36), math.min(170 * U, w * 0.24)
    if p.msg then K.text(win, p.msg, x, by, 17, { color = c.bad, max = w - goW - outW - 28 * U }) end
    K.button(win, x + w - goW / 2, by, goW, btnH, T("descend"), "green", function()
        if #p.order == 0 then
            p.msg = T("no_weapon")
            return drawPrep()
        end
        local picked = {}
        for i, id in ipairs(p.order) do picked[i] = p.pick[id] end
        local floor, ally = p.floor, p.ally
        UI.closePrep()
        B.guard("descend", B.start, { floor = floor, weapons = picked, ally = ally })
    end, { size = 22 })
    K.button(win, x + w - goW - 12 * U - outW / 2, by, outW, btnH, T("leave"), nil, UI.closePrep)
end

function drawPrep()
    local K = kit()
    local win = K.open({ id = "sb_prep", w = 1240, h = 696, title = D.siteName(), line = T("place_sub", D.site.from, D.site.to), onClose = function() prep = nil end })
    local b, U = win.body, win.U
    local left = b.w * 0.335
    drawSite(K, win, b.x + 4 * U, b.y, left, b.h)
    drawKit(K, win, b.x + left + 28 * U, b.y, b.w - left - 32 * U, b.h)
end

function UI.openPrep()
    if not kit() then return main.animation:run({ id = "warning", text = T("need_kit") }) end
    if B.run or B.busy or UI.isBlocking() then return end
    local K = kit()
    K.scroll["sb_prep/weapons"], K.scroll["sb_prep/allies"] = nil, nil
    prep = {
        floor = 1, weapons = B.weaponChoices(), allies = B.allyChoices(), pick = {}, order = {},
        limit = math.max(1, math.min(D.MAX_WEAPONS, tonumber(main.calculate:get("weaponLimit")) or D.MAX_WEAPONS)),
    }
    for _, e in ipairs(prep.weapons) do
        if #prep.order < prep.limit and (not e.ammoId or e.pack >= e.use) then
            prep.pick[e.id] = e
            prep.order[#prep.order + 1] = e.id
        end
    end
    for _, a in ipairs(prep.allies) do if a.fit and not prep.ally then prep.ally = a end end
    drawPrep()
end
function UI.closePrep()
    prep = nil
    kit().close("sb_prep")
end

-- Black card between sectors -------------------------------------------------------------------------------------
local function swallow() return true end
function UI.cover(on)
    local K = kit()
    if not on then
        local old = cover
        cover = nil
        if old then transition.to(old.group, { time = 220, alpha = 0, onComplete = function() K.close(old) end }) end
        return
    end
    if cover then return end
    cover = K.layer("sb_cover")
    local m, U, g = cover.m, cover.U, cover.group
    local b = K.box(cover, m.viewLeft - 4, m.viewTop - 4, m.viewW + 8, m.viewH + 8, { 0.03, 0.03, 0.03, 1 })
    b:addEventListener("touch", swallow)
    b:addEventListener("tap", swallow)
    K.image(cover, D.icon("stairs"), m.centerX, m.centerY - 27 * U, 87 * U, 87 * U, K.COLORS.cream)
    K.text(cover, T("loading"), m.centerX, m.centerY + 44 * U, 21, { font = K.font("title"), ax = 0.5, color = K.COLORS.cream })
    g.alpha = 0
    transition.to(g, { time = 180, alpha = 1 })
end

-- Status strip above the board ----------------------------------------------------------------------------------
function UI.hideHud()
    if hud then kit().close(hud.layer) end
    hud = nil
end

function UI.showHud(run)
    UI.hideHud()
    local K = kit()
    local s = K.layer("sb_strip")
    local m, U, c = s.m, s.U, K.COLORS
    local w, h = math.min(m.safeW - SHK * 0.78, 600 * U), STRIP * U
    local x, y = m.safeCx - w / 2, m.safeTop + 1 * U
    local cy, k = y + h / 2, w / 600 -- k spreads the parts over a narrower strip
    local back = K.box(s, x, y, w, h, { 0.10, 0.07, 0.04, 0.92 }, { 0.42, 0.28, 0.14, 0.9 })
    back:addEventListener("touch", swallow)
    back:addEventListener("tap", swallow)
    local icon = math.min(25 * U, 25 * k)
    local function pic(name, at) K.image(s, D.icon(name), x + at * k, cy, icon, icon, c.cream) end
    local function put(str, at, size, color, room, o)
        o = o or {}
        o.color, o.max = color, room * k
        return (K.text(s, str, x + at * k, cy, size * math.min(1, k / U), o))
    end
    hud = { layer = s, U = U }
    pic(run.kind, 20)
    put(T("floor", run.floor), 38, 20, c.gold, 44, { font = K.font("title") })
    put(T("k_" .. run.kind), 86, 15, c.cream, 88)
    pic("crate", 190)
    hud.crate = put("0", 206, 17, c.cream, 40)
    hud.bonus = put("", 238, 14, c.gold, 50)
    pic("alarm", 300)
    local barX, barW = x + 316 * k, 70 * k
    K.box(s, barX, cy - 6 * U, barW, 12 * U, { 0.20, 0.13, 0.08, 1 }, { 0.55, 0.40, 0.22, 0.9 })
    hud.bar, hud.barW = K.box(s, barX + 1.5 * U, cy - 4.5 * U, barW - 3 * U, 9 * U, { 0.86, 0.30, 0.16, 1 }), barW - 3 * U
    hud.bar.anchorX, hud.bar.x = 0, barX + 1.5 * U
    hud.state = put(" ", 396, 14, c.cream, 104)
    K.button(s, x + 532 * k, cy, 50 * k, 29 * U, T("view"), nil, ctx.board.cam.toggle, { size = 13 })
    K.button(s, x + 577 * k, cy, 34 * k, 29 * U, "X", "red", UI.confirmAbandon, { size = 16 })
    if cover then cover.group:toFront() end
    UI.updateHud()
end

function UI.updateHud()
    local run = B.run
    if not (hud and run) then return end
    local function set(o, str) if o.text ~= str then o.text = str end end
    set(hud.crate, tostring(R.crateCount(run)))
    local bonus = math.floor(R.streak(run) * 100 + 0.5)
    set(hud.bonus, bonus > 0 and ("+" .. bonus .. "%") or " ")
    local free = run.phase == "loot"
    set(hud.state, free and T("free") or T("hostile", B.hostiles()))
    if free then hud.state:setFillColor(0.70, 0.90, 0.42) else hud.state:setFillColor(1.0, 0.62, 0.46) end
    local part = math.max(0, math.min(1, run.alarm / 100))
    hud.bar.isVisible = part > 0
    if part > 0 then hud.bar.width = hud.barW * part end
    if part >= 0.7 then hud.bar:setFillColor(1.0, 0.22, 0.12) else hud.bar:setFillColor(0.93, 0.62, 0.22) end
end

function UI.confirmAbandon()
    if UI.isBlocking() or not B.run or B.walking or B.busy then return end
    local K = kit()
    local win = K.open({ id = "sb_abandon", w = 600, h = 250, title = T("abandon"), line = D.siteName() })
    local b, U = win.body, win.U
    K.text(win, T("abandon_q"), b.x + 6 * U, b.y + 6 * U, 18, { width = b.w - 12 * U })
    K.button(win, b.x + b.w * 0.25, b.y + b.h - 28 * U, b.w * 0.47, 50 * U, T("no"), "green", function() K.close(win) end)
    K.button(win, b.x + b.w * 0.75, b.y + b.h - 28 * U, b.w * 0.47, 50 * U, T("yes"), "red", function()
        K.close(win)
        B.guard("abandon", B.fail, "abandoned")
    end)
end

-- Lift card and result card ---------------------------------------------------------------------------------------
local function itemGrid(K, win, items, x, y, w, h)
    if #items == 0 then return K.text(win, T("crate_empty"), x + w / 2, y + h / 2, 18, { ax = 0.5, color = K.COLORS.mute }) end
    local cols = math.max(4, math.floor(w / (108 * win.U)))
    K.grid(win, { key = "items", x = x, y = y, w = w, h = h, count = #items, cols = cols, cellH = math.min(h, w / cols), gap = 7 * win.U,
        draw = function(parent, i, cx, cy, cw, ch)
            local it = items[i]
            local o = main.itemlist:get(it[1])
            K.card(win, { parent = parent, cx = cx, cy = cy, w = cw, h = ch, image = o and o.image, name = o and o.name or it[1], qty = "x" .. it[2] })
        end })
end

function UI.liftCard(run)
    if UI.isBlocking() then return end
    local K = kit()
    K.scroll["sb_lift/items"] = nil
    local win = K.open({ id = "sb_lift", w = 860, h = 560, title = T("lift_title", run.floor), line = T("bonus_line", math.floor(R.streak(run) * 100 + 0.5)) })
    local b, U = win.body, win.U
    K.text(win, T("lift_text"), b.x + 4 * U, b.y + 10 * U, 17, { max = b.w - 8 * U })
    K.text(win, T("next_floor", run.floor + 1, T("s" .. D.stratum(run.floor + 1))), b.x + 4 * U, b.y + 36 * U, 16, { color = K.COLORS.bad, max = b.w - 8 * U })
    itemGrid(K, win, R.payout(run), b.x, b.y + 58 * U, b.w, b.h - 58 * U - 70 * U)
    K.button(win, b.x + b.w * 0.25, b.y + b.h - 28 * U, b.w * 0.47, 54 * U, T("extract"), "green", function()
        K.close(win)
        B.guard("extract", B.leave, { extract = true })
    end, { size = 22 })
    K.button(win, b.x + b.w * 0.75, b.y + b.h - 28 * U, b.w * 0.47, 54 * U, T("deeper"), "red", function()
        K.close(win)
        B.guard("deeper", B.leave, { kind = "storage" })
    end, { size = 22 })
end

function UI.result(res, done)
    local K, won = kit(), res.how == "banked"
    K.scroll["sb_result/items"] = nil
    local win = K.open({ id = "sb_result", w = won and 860 or 600, h = won and 560 or 280, title = T(won and "banked" or "lost"), onClose = done,
        line = won and T("bonus_line", math.floor(res.bonus * 100 + 0.5)) or T("floor", res.floor) })
    local b, U = win.body, win.U
    local line = won and "banked_text" or res.how == "abandoned" and "abandon_text" or "lost_text"
    local _, used = K.text(win, T(line, res.floor), b.x + 4 * U, b.y + 2 * U, 18, { width = b.w - 8 * U })
    local top = b.y + used + 14 * U
    if won then
        itemGrid(K, win, res.items, b.x, top, b.w, b.y + b.h - 68 * U - top)
    else
        K.text(win, T("lost_items", res.lost), b.x + 4 * U, top + 12 * U, 18, { color = K.COLORS.bad, max = b.w - 8 * U })
    end
    K.button(win, b.x + b.w / 2, b.y + b.h - 28 * U, b.w * 0.56, 54 * U, T("ok"), "green", function()
        K.close(win)
        done()
    end)
end

return UI
