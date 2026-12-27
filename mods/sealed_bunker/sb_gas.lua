-- sb_gas.lua: the M7290 flashbang, the 8230 CS gas canister and the M67 of the Unknown Operatives.
local ctx = ...
local D, B, V = ctx.data, ctx.battle, ctx.voice
local T, N = D.T, D.nade
local G = {}

-- Rules: no game calls in this part, so it can be tested on its own ---------------------------------------------
G.random = function(n) return math.random(n) end

function G.protection(items) -- 2: filter and eyes covered, 1: filter only, 0: nothing
    local best, name = 0, nil
    for _, item in ipairs(items or {}) do
        local tags, events = item.tagTable or {}, item.events or {}
        if tags.breath and events.radiationResist then
            local level = tags.gasmask_tag and 2 or 1
            if level > best then best, name = level, item.name end
        end
    end
    return best, name
end

function G.spread(isOpen, cx, cy) -- the cells the gas reaches: 3 x 3, but it has to flow there around the walls
    local cells, seen, queue, i = {}, {}, { { cx, cy } }, 1
    while queue[i] do
        local x, y = queue[i][1], queue[i][2]
        i = i + 1
        local key = x * 100 + y
        if not seen[key] and math.abs(x - cx) <= 1 and math.abs(y - cy) <= 1 and isOpen(x, y) then
            seen[key] = true
            cells[#cells + 1] = { x, y }
            for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do queue[#queue + 1] = { x + d[1], y + d[2] } end
        end
    end
    return cells, seen
end

function G.leftover(ap, regen, loss) -- AP to keep before the game adds the new turn's AP; one step always stays possible
    return math.min(ap, math.max(1, ap + regen - loss) - regen)
end

function G.choose(s) -- which grenade an operative throws instead of shooting, or nil
    local can = N.roles[s.role]
    if not can or s.turn < N.FIRST_TURN or s.turn - s.last < N.GAP or s.dist > N.RANGE or s.cloud or s.roll > N.CHANCE then return nil end
    local fits, dug = {}, s.still >= 2 or s.covered -- dug in: the hero camps or hugs cover
    if can.gas and s.gas > 0 and dug then fits[#fits + 1] = "gas" end
    if can.frag and s.frag > 0 and (dug or s.grouped) and s.dist >= 2 and s.turn - s.stunned > 1 then fits[#fits + 1] = "frag" end
    if can.flash and s.flash > 0 and s.dist >= 2 and s.turn - s.stunned > N.BRACED then fits[#fits + 1] = "flash" end
    return fits[1] and fits[G.random(#fits)]
end

function G.landing(isOpen, x, y, isNear) -- a flashbang bounces: next to the target, or two cells short of it
    local spots = {}
    for dx = -2, 2 do
        for dy = -2, 2 do
            local d = math.max(math.abs(dx), math.abs(dy))
            if ((isNear and d <= 1) or (not isNear and d == 2)) and isOpen(x + dx, y + dy) then spots[#spots + 1] = { x + dx, y + dy } end
        end
    end
    return spots[1] and spots[G.random(#spots)]
end

function G.stock(floor) -- what one room's operatives carry between them
    if D.stratum(floor) ~= 4 then return 0, 0, 0 end
    local s = N.stock[D.baseFloor(floor)]
    return s[1], s[2], s[3]
end

-- State of the room ---------------------------------------------------------------------------------------------
local puffs -- display group of the cloud
local function role(u) return u and type(u.objId) == "string" and u.objId:match("^sb_op_(%a+)_") or nil end
local function room()
    local r = B.run and B.run.room
    if not r then return nil end
    if not r.nade then
        local flash, gas, frag = G.stock(B.run.floor)
        r.nade = { turn = 0, last = -9, stunned = -9, still = 0, flash = flash, gas = gas, frag = frag }
    end
    return r.nade
end
G.room = room
local function fighting() return B.inRoom() and B.run.phase == "fight" and not B.leaving end
local function isOpen(x, y)
    if x < 1 or y < 1 or x > D.COLS or y > D.ROWS then return false end
    local c = main.battle:getCell(x, y)
    return c ~= nil and not c.isBarrier
end
local function apart(a, x, y) return math.max(math.abs(a.x - x), math.abs(a.y - y)) end
local function sound(id) pcall(main.sound.run, main.sound, { id = id }) end
local function cough() sound("sb_fx_cough_" .. math.random(N.COUGHS)) end

function G.worn() return G.protection(main.equipment:getWearItemObjList()) end

local function queue(what, fn) -- runs fn when the board's animations get there
    local anim = main.battle.animation
    local obj = { id = "sb_" .. what, action = function()
        B.guard(what, fn)
        anim:complete()
    end }
    anim:addAnimQueue({ obj = obj, animObj = obj })
end

local burst -- what the player sees when the grenade goes off, in step with its sound
function G.burst()
    local fn = burst
    burst = nil
    if fn then fn() end
end
local function onBurst(what, fn)
    burst = fn
    queue(what, G.burst) -- in case the sound never came, for example with the game muted
end

local function give(u, id, from) -- adds an effect; one that is already there starts again
    local b = main.battle
    for _, e in ipairs(u.effectList or {}) do
        if e.sbId == id then
            e.durationInRound = math.max(e.durationInRound or 0, N.effects[id] or 1)
            return e
        end
    end
    if not b.effect:checkAdd({ unit1 = u, effect1 = { id = id }, enemy1 = from }) then return nil end
    local e = u:addEffect({ effect1 = { id = id } })
    if not e then return nil end
    e.sbId = id
    if N.effects[id] then e.name = T("fx_" .. id) end
    b.animation:addAnimQueueById({ id = "unit_update_effects", unit1 = u, effect1 = e })
    return e
end

-- Pictures ------------------------------------------------------------------------------------------------------
local function whiteOut(strength) -- one flash that fades smoothly; it never blinks
    local r = display.newRect(ctx.ModAPI.getOverlayLayer(), SW / 2, SH / 2, SW * 1.5, SH * 1.5)
    r:setFillColor(1, 1, 0.96)
    r.alpha = strength
    transition.to(r, { time = 500 + 1100 * strength, alpha = 0, transition = easing.inQuad, onComplete = function() r:removeSelf() end })
end

local function drawCloud(cells)
    local v = main.battle.graphic:getMapObj()
    if not v then return end
    local c = v.cellWidth
    puffs = display.newGroup()
    v:insert(puffs)
    for i, cell in ipairs(cells) do
        for k = 1, 2 do
            local size = c * (1.45 + 0.35 * math.random())
            local o = display.newImageRect(puffs, "image/battle/sb/gas_" .. ((i + k) % 3 + 1) .. ".png", size, size)
            if o then
                o.x = (cell[1] - 0.5 - D.COLS / 2 + (math.random() - 0.5) * 0.36) * c
                o.y = (cell[2] - 0.5 - D.ROWS / 2 + (math.random() - 0.5) * 0.36) * c
                o.rotation, o.alpha = math.random(360), 0
                transition.to(o, { time = 700 + 60 * i, alpha = 0.40, tag = "sb_gas" })
                transition.to(o, { time = 30000, rotation = o.rotation + (k == 1 and 200 or -170), tag = "sb_gas" })
                transition.to(o, { time = 2600 + 170 * i, x = o.x + c * (k == 1 and 0.16 or -0.16), iterations = -1, transition = easing.continuousLoop, tag = "sb_gas" })
            end
        end
    end
end

function G.forget() -- the board is going away and takes the pictures with it
    transition.cancel("sb_gas")
    puffs, burst = nil, nil
end

function G.clear(quiet) -- the cloud thins out
    local n = room()
    if not (n and n.cloud) then return end
    n.cloud = nil
    local g = puffs
    transition.cancel("sb_gas")
    puffs = nil
    if g and g.removeSelf then
        transition.to(g, { time = 900, alpha = 0, tag = "sb_gas", onComplete = function() if g.removeSelf then g:removeSelf() end end })
    end
    if not quiet then B.say(T("gas_gone")) end
end

function G.calm() -- the fight is over: no turns pass any more, so nothing may linger until the next alarm
    G.clear(true)
    local b = main.battle
    local list = { b:getHeroObj() }
    for _, u in ipairs(b:get("allyUnitList") or {}) do list[#list + 1] = u end
    for _, u in ipairs(list) do
        local had = false
        for i = #(u.effectList or {}), 1, -1 do
            if u.effectList[i].sbId then
                u:removeEffect({ effect1 = u.effectList[i] })
                had = true
            end
        end
        if had and not u.isDead then pcall(b.graphic.unit.updateEffects, b.graphic.unit, { unit1 = u }) end
    end
end

-- Throwing ------------------------------------------------------------------------------------------------------
local function toss(u, kind, cell)
    local b = main.battle
    local w = b.weapon:newObj({ id = N[kind].id }, u)
    u.ap = math.max(0, (u.ap or 0) - 1)
    u.countUseWeapon = (u.countUseWeapon or 0) + 1
    b.animation:attack({ weapon1 = w, unit1 = u, cell1 = u:getCell(), cell2 = cell, unitList = {}, damageList = {}, cellDamageDataList = {} })
end

local function friends() -- the hero and the companion
    local b, out = main.battle, {}
    local h = b:getHeroObj()
    for _, u in ipairs(b:getUnitList({ factionId = h.factionId, isAlly = true, isLife = true }) or {}) do
        if not u.isDead and not u.isHero then out[#out + 1] = u end
    end
    out[#out + 1] = h
    return out
end

local function seesBlast(cell, u) -- a wall in between takes the flash
    return (cell.x == u.x and cell.y == u.y) or #(main.battle.map:getTrajectoryWallList({ cell1 = cell, cell2 = u:getCell() }) or {}) == 0
end

function G.flash(u, cell) -- masks do not help: it is light and noise
    local n, h = room(), main.battle:getHeroObj()
    toss(u, "flash", cell)
    for _, t in ipairs(friends()) do
        local d = apart(t, cell.x, cell.y)
        if d <= 2 and seesBlast(cell, t) then
            local stun = d <= 1 and give(t, "sb_stunned", u)
            local dazzled = give(t, "sb_dazzled", u)
            if t == h then
                if stun then n.stunned = n.turn end
                onBurst("white", function()
                    whiteOut(stun and 0.92 or 0.5)
                    if stun then sound("sb_fx_ring") end
                    if stun or dazzled then B.say(T(stun and "stunned" or "dazzled")) end
                end)
            end
        end
    end
end

function G.gas(u, cell)
    local n = room()
    toss(u, "gas", cell)
    local cells, seen = G.spread(isOpen, cell.x, cell.y)
    n.cloud = { cells = cells, seen = seen, left = N.CLOUD_TURNS }
    onBurst("cloud", function()
        if not (n.cloud and fighting()) then return end
        drawCloud(cells)
        B.say(T("gas_out"))
    end)
end

local function m67(u) -- as strong as the shots of that floor, whoever throws it
    local gun, power, damage = u:getWeapon(), D.power[u.objId] or 1, {}
    for i = 1, 2 do damage[i] = math.ceil(gun.damage[i] / power * N.frag.dmg) end
    return main.battle.weapon:newObj({ id = N.frag.id, damage = damage }, u)
end

function G.frag(u, cell) -- the game's own explosion: it hits everyone around, ignores cover and tears up low cover
    main.battle.unit:attack({ unit1 = u, weapon1 = m67(u), cell2 = cell })
    onBurst("frag", function()
        if fighting() then B.say(T("frag_out")) end
    end)
end

function G.act(u) -- called before an enemy's turn; true when a grenade took the place of the shot
    local n, h, b = fighting() and room(), main.battle:getHeroObj(), main.battle
    local who = role(u)
    if not (n and who and h) or h.isDead or u.isDead then return false end
    local here = h:getCell()
    local covered = here.isCover == true
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        local c = b:getCell(h.x + d[1], h.y + d[2])
        covered = covered or (c ~= nil and c.isCover == true)
    end
    local grouped = false -- one M67 would hit the hero and the companion
    for _, t in ipairs(friends()) do grouped = grouped or (t ~= h and apart(t, h.x, h.y) <= 1) end
    local kind = G.choose({
        turn = n.turn, last = n.last, stunned = n.stunned, still = n.still, flash = n.flash, gas = n.gas, frag = n.frag, cloud = n.cloud,
        covered = covered, grouped = grouped,
        role = who, dist = math.floor(math.sqrt((u.x - h.x) ^ 2 + (u.y - h.y) ^ 2)), roll = G.random(100),
    })
    if not kind then return false end
    local cell = here
    if kind ~= "gas" then
        local spot = { h.x, h.y }
        if kind == "flash" then
            spot = G.landing(isOpen, h.x, h.y, G.random(100) <= N.flash.near)
        elseif G.random(100) > N.frag.onTarget then
            spot = G.landing(isOpen, h.x, h.y, true)
        end
        if not spot then return false end
        for _, m in ipairs(b:getUnitList({ factionId = h.factionId, isEnemy = true, isLife = true }) or {}) do
            if not m.isDead and apart(m, spot[1], spot[2]) <= 1 then return false end -- one of their own stands there
        end
        cell = b:getCell(spot[1], spot[2])
    end
    if kind == "frag" and not b.unit:checkAttackCell({ unit1 = u, weapon1 = m67(u), cell2 = cell }) then return false end -- the game would skip it
    b:edit("unitAI", u.id) -- the game passes the turn on when this unit's animations are over
    n[kind], n.last = n[kind] - 1, n.turn
    G[kind](u, cell)
    return true
end

-- Turns ---------------------------------------------------------------------------------------------------------
local function breathe(u, n) -- a unit begins its turn inside the cloud
    local level = 1 -- a companion has no mask of its own: eyes and lungs burn, but it is never hurt
    if u.isHero then level = G.worn() end
    if level == 2 then
        if not n.cloud.told then
            n.cloud.told = true
            B.say(T("gas_safe"))
        end
        return
    end
    local e = N.gas[level]
    if u.isHero then
        u.ap = G.leftover(u.ap or 0, u:getApRegen(), e.ap)
        if e.damage then
            local hurt = math.min(math.ceil(u.hpMax * e.damage), u.hp - 1) -- gas alone never kills
            if hurt > 0 then
                u:addDamage({ damageHp = hurt, damageArmor = 0 })
                main.battle.animation:addAnimQueueById({ id = "unit_show_damage", unit1 = u, damageHp = hurt, damageArmor = 0, isUpdateHp = true })
            end
        end
        cough()
        B.say(T(level == 1 and "gas_eyes" or "gas_full"))
    end
    for i = #(u.effectList or {}), 1, -1 do -- one kind of gas trouble at a time
        local old = u.effectList[i]
        if old.sbId and old.sbId ~= e.effect and old.sbId:find("^sb_gas") then u:removeEffect({ effect1 = old }) end
    end
    give(u, e.effect)
end

function G.beginTurn(u)
    local n = fighting() and room()
    if not n or not u or u.isDead or role(u) then return end
    if u.isHero then
        n.turn = n.turn + 1
        n.still = (n.x == u.x and n.y == u.y) and n.still + 1 or 1
        n.x, n.y = u.x, u.y
    end
    if n.cloud and n.cloud.seen[u.x * 100 + u.y] then breathe(u, n) end
end

function G.endTurn(u)
    local n = fighting() and room()
    if not (n and n.cloud and u and u.isHero) then return end
    n.cloud.left = n.cloud.left - 1
    if n.cloud.left <= 0 then G.clear() end
end

function G.kindOf(w) -- "flash", "gas", "frag" or nil for a weapon object
    return w and (w.id == N.flash.id and "flash" or w.id == N.gas.id and "gas" or w.id == N.frag.id and "frag") or nil
end

return G
