-- sb_battle.lua: runs a bunker trip on top of the game's own battle engine.
local ctx = ...
local D, R, ModAPI = ctx.data, ctx.run, ctx.ModAPI
local T = D.T
local B = { run = nil, busy = false }
local ROOM = "sb_room"
local hooked = false

local function log(msg) ModAPI.log(D.ID .. ": " .. tostring(msg)) end
local function guard(what, fn, ...) -- an error inside a Corona timer would stop every timer in the game
    local ok, err = pcall(fn, ...)
    if not ok then log(what .. " failed: " .. tostring(err)) end
    return ok, err
end
local function after(ms, what, fn) timer.performWithDelay(ms, function() guard(what, fn) end) end
B.after, B.guard, B.log = after, guard, log

local function battle() return main.battle end
local function hero() return main.battle:getHeroObj() end
local function inRoom()
    if not B.run then return false end
    local map = main.battle:get("map")
    return map ~= nil and map.objId == ROOM
end
B.inRoom = inRoom
local function say(text) main.animation:run({ id = "warning", text = text }) end
B.say = say
local function sound(id) pcall(main.sound.run, main.sound, { id = id }) end

local rawCount
local function count(id) return (rawCount or main.inventory.getItemCount)(id) or 0 end

-- What the hero can bring ---------------------------------------------------------------------------------------
function B.weaponChoices()
    local out, seen = {}, {}
    local ids = main.equipment:getItemWeaponList({ isAll = true }) or {}
    for i = 1, #ids do
        local item = main.itemlist:get(ids[i])
        local w = item and item:getWeaponObj()
        if w and not seen[item.id] and count(item.id) > 0 then
            seen[item.id] = true
            local info = item:getWeaponAmmoInfo()
            local e = { id = item.id, name = item.name, image = item.image, damage = w.damage and w.damage[2] or 0 }
            if info and info[1] then
                e.ammoId, e.use = info[1], math.max(1, info[2] or 1)
                e.have = count(e.ammoId)
                e.cap = (e.ammoId == e.id) and 6 or e.use * D.PACK_SHOTS
                e.pack = math.min(e.have, e.cap)
            end
            out[#out + 1] = e
        end
    end
    table.sort(out, function(a, b)
        local x, y = (a.ammoId and a.pack < a.use) and 1 or 0, (b.ammoId and b.pack < b.use) and 1 or 0
        if x ~= y then return x < y end
        if a.damage ~= b.damage then return a.damage > b.damage end
        return a.id < b.id
    end)
    return out
end

function B.allyChoices()
    local out = {}
    local ok, list = pcall(main.ally.getUnitList, main.ally)
    if not ok or type(list) ~= "table" then return out end
    for i = 1, #list do
        local u = list[i]
        local obj = main.ally:get(u.allyId)
        local fit = main.ally:checkAccess({ id = u.id })
        out[#out + 1] = {
            id = u.id, allyId = u.allyId, name = u.name or (obj and obj.name) or u.allyId, fit = fit and true or false,
            image = (u.iconLayer and u.iconLayer.image) or (obj and obj.image),
        }
    end
    return out
end

-- Ammo pack: the run may only fire what was packed at the gate or found below. ----------------------------------
local lastCount = {}
local function syncAmmo()
    local run = B.run
    if not run then return end
    for id in pairs(run.ammo) do
        local now = count(id)
        local used = (lastCount[id] or now) - now
        if used > 0 then run.ammo[id] = math.max(0, run.ammo[id] - used) end
        lastCount[id] = now
    end
end
B.syncAmmo = syncAmmo

local function addAmmo(id, n)
    syncAmmo()
    main.inventory.add({ id = id, quantity = n, notDrop = true })
    B.run.ammo[id] = (B.run.ammo[id] or 0) + n
    B.run.found[id] = (B.run.found[id] or 0) + n
    lastCount[id] = count(id)
end

local function returnFoundAmmo() -- ammo found below belongs to the crate: it stays there when the crate does
    syncAmmo()
    for id, n in pairs(B.run.found) do
        local back = math.min(n, B.run.ammo[id] or 0, count(id))
        if back > 0 then main.inventory:spendItemInfo({ info = { id, back } }) end
    end
    B.run.found = {}
end

local function lockKit(h)
    local run = B.run
    if not (run and h and type(h.weaponList) == "table") then return end
    local kit = {}
    for _, id in ipairs(run.weapons) do kit[id] = true end
    for i = #h.weaponList, 1, -1 do
        local w = h.weaponList[i]
        if w.itemId and not kit[w.itemId] then table.remove(h.weaponList, i) end
    end
    for i, w in ipairs(h.weaponList) do
        w.pos, w.weaponPos = i, i
        if w.ammo and w.ammo[1] and run.ammo[w.ammo[1]] then
            local id, use, check = w.ammo[1], w.ammo[2] or 1, w.checkAmmo
            w.checkAmmo = function(self, ...)
                if B.run and (B.run.ammo[id] or 0) < use then return false end
                return check(self, ...)
            end
        end
    end
    h.weaponCurrent = h.weaponList[1]
end

-- Board helpers ------------------------------------------------------------------------------------------------
local function view() return main.battle.graphic:getMapObj() end

local function swap(cell) -- replaces a prop with its "used" version, on the board and on the screen
    local b, v = main.battle, view()
    local x, y = cell.x, cell.y
    local old = v and v:getXYCellObj(x, y)
    if old then v:removeCellObj(old) end
    b.map:removeCell(cell)
    local new = b:getCell(x, y)
    if v and new then
        local g = b.graphic.cell:newObj({ obj = new, cellWidth = v.cellWidth })
        if g then v:addCellObj(g, x, y) end
    end
    return new
end
B.swap = swap

local function refresh(h)
    local b = main.battle
    b.graphic.unit:update(h)
    b.graphic:updateUnits()
    b.graphic:update()
    main.interface:update("battle_ui")
    ctx.ui.updateHud()
    ctx.board.cam.follow()
end

local function freeTurn(h) -- no enemy is alive: walking and searching cost nothing and never end a turn
    local b = main.battle
    if h.isDead then return end
    b:edit("unitCurrent", h.id)
    b:edit("unitActual", h)
    h.ap, h.countMove, h.countUseWeapon = h.apMax, 0, 0
    b.unit:chooseMove(h)
    h:updatePath()
    refresh(h)
end

local function whenStill(what, fn, most) -- runs fn once the board's animation queue is empty
    local tries = 0
    most = most or 80
    local function step()
        tries = tries + 1
        if not inRoom() then return end
        local anim = main.battle.animation
        if tries < most and anim.getCurrentData and anim:getCurrentData() then return after(60, what, step) end
        fn()
    end
    after(60, what, step)
end

local function near(h, cell) return math.abs(h.x - cell.x) + math.abs(h.y - cell.y) == 1 end

local tapped
local function walk(h, cell, fn) -- any distance, no AP, at double pace; only used while nobody hostile is alive
    local b = main.battle
    h.ap = h.apMax
    local args = { unit1 = h, cell2 = cell, notSpeed = true, notAp = true, animationSpeed = 2 }
    if not b.unit:checkMove(args) then return false end
    B.walking, B.nextTap = true, nil
    b.unit:move(args)
    ctx.board.cam.focus(h.x, h.y, 600) -- the camera walks along instead of catching up
    whenStill("walk", function()
        local to = B.nextTap
        B.walking, B.nextTap = false, nil
        if not (B.run and B.run.phase == "loot") or B.leaving or h.isDead then return end
        freeTurn(h)
        if to then tapped(h, b:getCell(to[1], to[2])) elseif fn then fn() end -- a tap made on the way wins
    end, 400)
    return true
end

local function goTo(h, cell, fn)
    if near(h, cell) or h.x == cell.x and h.y == cell.y then return fn() end
    local best, cost
    for _, d in ipairs({ { 0, 1 }, { -1, 0 }, { 1, 0 }, { 0, -1 } }) do
        local c = main.battle:getCell(cell.x + d[1], cell.y + d[2])
        if c and main.battle.unit:checkMove({ unit1 = h, cell2 = c, notSpeed = true }) then
            local n = h:getMovePathCost({ cell2 = c, notSpeed = true }) or 999
            if not cost or n < cost then best, cost = c, n end
        end
    end
    if not best or not walk(h, best, fn) then say(T("too_far")) end
end

-- Searching ----------------------------------------------------------------------------------------------------
local function heal(u, part)
    if not u or u.isDead then return 0 end
    local n = math.min(math.ceil(u.hpMax * part), u.hpMax - u.hp)
    if n > 0 then u.hp = u.hp + n main.battle.graphic.unit:update(u) end
    return math.max(0, n)
end

local function repairWorn(part) -- takes wear off everything worn; returns the armor points that came back
    local gained = 0
    for _, item in ipairs(main.equipment:getWearItemObjList() or {}) do
        local info = main.inventory.getItem(item.id)
        if info and type(info[4]) == "table" and type(info[4][1]) == "number" and info[4][1] > 0 then
            local before = item:getArmorValue(info) or 0
            local full = item:getDurabilityMax() or 100
            info[4][1] = math.max(0, math.floor(info[4][1] - full * part))
            gained = gained + math.max(0, (item:getArmorValue(info) or 0) - before)
        end
    end
    return gained
end

local function lootText(got)
    local out = {}
    for i, g in ipairs(got) do
        local o = main.itemlist:get(g[1])
        out[i] = (o and o.name or g[1]) .. " x" .. g[2]
    end
    return table.concat(out, ", ")
end

local function spawnWave(ids)
    local b, n = main.battle, 0
    for i, id in ipairs(ids) do
        local g = B.run.room.gates[(i - 1) % #B.run.room.gates + 1]
        local cell = b:getCell(g[1], g[2])
        local ok, u = pcall(b.unit.spawn, b.unit, { unitInfo = { id = id }, eventInfo = {}, cell2 = cell, isVisible = true })
        if ok and u then
            n = n + 1
            u.loot = {}
        else
            log("reinforcement " .. id .. " did not spawn: " .. tostring(u))
        end
    end
    b:setOrderUnits()
    if n > 0 then ctx.voice.call("wave", 1500) end
    return n
end

function B.search(h, cell)
    local run, box = B.run, D.boxOf(cell.objId)
    if not run or run.phase ~= "loot" or not box then return end
    sound("search")
    local gear = cell.sbGear
    swap(cell)
    if box == "drop" then
        local got, round, n = ctx.loot.take(run, gear)
        if round then addAmmo(round, n) end
        local text = got[1] and T("got", lootText(got))
        say(round and (text and text .. ". " or "") .. T("ammo_got", n) or text)
    elseif box == "ammo" then
        local id, n = R.rollAmmo(run)
        if id then
            addAmmo(id, n)
            say(T("ammo_got", n))
        else
            say(T("got", lootText(R.rollLoot(run, "locker"))))
        end
    elseif box == "med" then
        local n = heal(h, 0.30)
        for _, u in ipairs(main.battle:get("allyUnitList") or {}) do heal(u, 0.30) end
        if n > 0 then say(T("healed", n)) else R.rollLoot(run, "med") say(T("heal_full")) end
    elseif box == "bench" then
        local worn = repairWorn(0.15)
        h.armorMax = (h.armorMax or 0) + worn
        local n = math.min(math.ceil(worn + h.armorMax * 0.35), h.armorMax - h.armor)
        if n > 0 then
            h.armor, h.armorStart = h.armor + n, (h.armorStart or h.armor) + n -- both, so the wear bill stays honest
            say(T("repaired", n))
        else
            R.rollLoot(run, "bench")
            say(T("repair_full"))
        end
    else
        say(T("got", lootText(R.rollLoot(run, box))))
    end
    local wave = R.addNoise(run, box)
    if wave then
        if spawnWave(wave) > 0 then
            sound("terrain_metal")
            ctx.board.redLight(true)
            after(900, "wave text", function() if inRoom() then say(T("wave")) end end)
        else
            run.phase = "loot"
        end
        h.ap = h.apMax
        h:updatePath()
        refresh(h)
    else
        freeTurn(h)
    end
end

function B.hostiles() -- enemies still standing, counted the way the game decides a fight
    local h = hero()
    return h and #(main.battle:getUnitList({ factionId = h.factionId, isEnemy = true, isLife = true }) or {}) or 0
end

function B.startGenerator(h, cell)
    if B.run.phase == "fight" and (h.ap or 0) < 1 then return end
    swap(cell)
    sound("terrain_metal")
    for i = #(h.effectList or {}), 1, -1 do
        if h.effectList[i].sbDark then h:removeEffect({ effect1 = h.effectList[i] }) end
    end
    if B.shade then
        transition.to(B.shade, { time = 700, alpha = 0 })
        B.shade = nil
    end
    B.run.room.dark = false
    say(T("lights"))
    if B.run.phase == "fight" then
        h.ap = h.ap - 1
        main.battle.unit:afterAction(h)
        refresh(h)
    else
        freeTurn(h)
    end
end

-- Taps on the board --------------------------------------------------------------------------------------------
function tapped(h, cell)
    local id, run = cell.objId, B.run
    local loot = run.phase == "loot"
    if loot and B.walking then
        B.nextTap = { cell.x, cell.y }
        return true
    end
    if id == "sb_generator" then
        if not loot and not near(h, cell) then return false end
        goTo(h, cell, function() B.startGenerator(h, cell) end)
        return true
    end
    if not loot then
        if id == "sb_door" or id == "sb_lift" then
            say(T(id == "sb_lift" and "lift_locked" or "door_locked"))
            return true
        end
        return false
    end
    if id == "sb_door" then
        for _, door in ipairs(run.room.doors) do
            if door.x == cell.x and door.y == cell.y then
                goTo(h, cell, function()
                    swap(cell)
                    B.leave({ kind = door.kind })
                end)
                return true
            end
        end
    elseif id == "sb_lift" then
        goTo(h, cell, function() ctx.ui.liftCard(run) end)
        return true
    elseif D.boxOf(id) then
        goTo(h, cell, function() B.search(h, cell) end)
        return true
    elseif type(id) == "string" and id:sub(-5) == "_used" and D.boxOf(id:sub(1, -6)) then
        say(T("empty"))
        return true
    elseif not cell.unitId and not cell.isImpassable then
        if not walk(h, cell) then say(T("too_far")) end
        return true
    end
    return false
end

-- Rooms --------------------------------------------------------------------------------------------------------
local function applyRoom(run)
    local map, enemy, room = main.battle.map:get(ROOM), main.battle.enemy:get(ROOM), run.room
    map.cell, map.listPosForUnit = room.cell, room.pos
    enemy.list = room.enemies
    local m = D.loopMult(run.floor)
    enemy.addUnitMult = m and { effect = { hp = m.hp, armor = m.armor, damage = m.damage } } or nil
    enemy.unitObjList = nil
end

local function onStarted()
    local run, h = B.run, hero()
    if not (run and h) then return end
    for id in pairs(run.ammo) do lastCount[id] = count(id) end
    if (run.armorGap or 0) > 0 and (h.armor or 0) > 0 then -- the game refills armor every battle; here half the damage stays
        h.armor = math.max(0, math.floor(h.armor - run.armorGap * 0.5))
        h.armorStart = h.armor
    end
    if run.room.dark then
        local e = h:addEffect({ effect1 = { id = "blindness_endless" } })
        if e then e.sbDark = true end
        pcall(main.battle.graphic.unit.updateEffects, main.battle.graphic.unit, { unit1 = h })
        after(700, "dark text", function()
            if inRoom() then say(T(D.stratum(run.floor) == 4 and "dark_seen" or "dark")) end
        end)
    end
    ctx.ui.showHud(run)
    refresh(h)
    guard("voices", ctx.voice.roomStarted)
end

function B.enterRoom()
    local run = B.run
    applyRoom(run)
    B.leaving, B.walking, B.shade = nil, false, nil
    local take = {}
    if run.allyId and main.ally:checkAccess({ id = run.allyId }) then take[1] = run.allyId end
    main.battle:meetEnemy({
        enemyId = ROOM, isInstantBattle = true, isSkipAnimation = true, skipWeaponSelect = true, battleOptions = { allyTakeList = take },
    })
    if not inRoom() then error("the room did not load") end
    onStarted()
    B.busy = false
end

function B.leave(to) -- to = { kind = next sector } or { extract = true }
    if B.leaving or not B.run then return end
    B.leaving, B.busy = to, true
    syncAmmo()
    local h = hero()
    B.run.armorGap = h and math.max(0, (h.armorMax or 0) - (h.armor or 0)) or 0
    ctx.ui.cover(true)
    after(260, "leave", function()
        local ok, err = guard("finish room", main.battle.win, main.battle)
        if not ok then B.finish("lost", err) end
    end)
end

local function afterRoom(battleData) -- called in place of the game's own result window
    local to, run = B.leaving, B.run
    ctx.board.stop()
    guard("close room", main.battle.close, main.battle, { isWin = true, itemList = {}, unitListObj = battleData and battleData.unitEnemyList })
    B.restoreMeal()
    if to.extract then return B.finish("banked") end
    R.enter(run, to.kind)
    after(120, "next room", function()
        if not guard("enter room", B.enterRoom) then return B.finish("lost") end
        ctx.ui.cover(false)
    end)
end

function B.restoreMeal() -- a companion eats once per floor, not once per sector
    local run = B.run
    if not (run and run.allyKey) then return end
    local info = main.character:getObj("allyList", run.allyKey)
    if not info then return end
    if run.mealFloor == run.floor and run.food then info.food = math.max(info.food or 0, run.food) end
    run.mealFloor, run.food = run.floor, info.food
end

function B.start(a) -- a = { floor, weapons = {choice...}, ally = choice or nil }
    if B.run then return false end
    B.install()
    local ids, ammo, use = {}, {}, {}
    for i, w in ipairs(a.weapons) do
        ids[i] = w.id
        if w.ammoId then
            ammo[w.ammoId] = math.min(w.have, (ammo[w.ammoId] or 0) + w.cap)
            use[w.ammoId] = math.max(use[w.ammoId] or 1, w.use)
            if w.ammoId == w.id then use[w.ammoId] = nil end
        end
    end
    B.oldWear = {}
    for i, id in ipairs(main.character:get("wearWeaponList") or {}) do B.oldWear[i] = id end
    B.run = R.new({ floor = a.floor, weapons = ids, ammo = ammo, ammoUse = use, allyId = a.ally and a.ally.id })
    B.run.allyKey = a.ally and a.ally.allyId
    B.busy = true
    ctx.ui.cover(true)
    after(260, "first room", function()
        if guard("enter room", B.enterRoom) then ctx.ui.cover(false) else B.finish("lost") end
    end)
    return true
end

-- Ending a run: "banked", "lost" or "abandoned" -----------------------------------------------------------------
function B.finish(how)
    local run = B.run
    if not run then return end
    B.busy = true
    local res = { how = how, floor = run.floor, bonus = R.streak(run), items = R.payout(run), lost = R.crateCount(run) }
    if how == "banked" then
        for _, it in ipairs(res.items) do
            local worn = run.worn[it[1]]
            if worn then
                for _, wear in ipairs(worn) do main.inventory.add({ id = it[1], quantity = 1, notDrop = true, depreciation = wear }) end
            else
                main.inventory.add({ id = it[1], quantity = it[2], notDrop = true })
            end
        end
    else
        guard("return ammo", returnFoundAmmo)
    end
    B.run, B.leaving, B.walking, B.nextTap, B.shade = nil, nil, false, nil, nil
    main.character:edit("wearWeaponList", B.oldWear or {})
    guard("save", main.game.save, main.game)
    ctx.voice.release()
    ctx.ui.hideHud()
    ctx.ui.cover(false)
    log(how .. " at B" .. res.floor .. ", " .. #res.items .. " kinds of items")
    ctx.ui.result(res, function() B.busy = false end)
end

function B.fail(how)
    if not B.run or B.failing then return end
    B.failing = true
    syncAmmo()
    ctx.ui.cover(true)
    local h = hero()
    guard("after battle", main.battle.afterBattle, main.battle, { isWin = false, battleData = {} })
    local floorHp = math.max(1, math.floor((h and h.hpMax or 100) * 0.15))
    if how == "lost" or (main.character:get("hp") or 0) < 1 then main.character:edit("hp", math.max(floorHp, h and h.hp or 0)) end
    B.busy = true
    after(200, "leave bunker", function()
        ctx.board.stop()
        guard("close room", main.battle.close, main.battle, { isEscape = true, unitListObj = {} })
        B.failing = false
        B.finish(how)
    end)
end

function B.reachedLift(run) -- a cleared station opens the floor below as an entry
    local save = ModAPI.getSaveData(D.ID)
    if not save then return nil end
    if run.floor > (save.best or 0) then
        save.best = run.floor
        return run.floor + 1
    end
    return nil
end

local function onClear()
    local run = B.run
    if not R.roomCleared(run) and run.phase ~= "loot" then return end
    syncAmmo()
    local opened = run.kind == "lift" and B.reachedLift(run)
    whenStill("sector clear", function()
        local h = hero()
        if not (B.run == run and run.phase == "loot" and h) then return end
        ctx.board.redLight(false)
        ctx.gas.calm()
        guard("fallen gear", ctx.loot.scatter)
        freeTurn(h)
        say(T(run.kind == "lift" and "lift_clear" or "clear"))
        if opened then after(1800, "entry text", function() if inRoom() then say(T("unlocked", opened)) end end) end
    end)
end

-- Hooks: installed at the first descent, when every game module is loaded. ---------------------------------------
local function wrap(tbl, name, fn)
    local orig = tbl and tbl[name]
    if type(orig) ~= "function" then error("missing game function " .. name) end
    tbl[name] = function(...) return fn(orig, ...) end
end

function B.install()
    if hooked then return end
    hooked = true
    local b = main.battle
    wrap(b, "checkFinish", function(orig, self, ...)
        local res = orig(self, ...)
        if not res or not inRoom() then return res end
        local h = hero()
        if res == "win" and h and not h.isDead then
            if B.leaving then return res end
            if B.run.phase == "fight" then onClear() end
            return nil
        end
        return h and h.isDead and "death" or res
    end)
    wrap(b, "nextRound", function(orig, self, ...)
        if inRoom() and B.run.phase == "fight" then b:checkFinish() end -- the last enemy may have just fallen
        if inRoom() and B.run.phase == "loot" and not B.leaving then
            local h = hero()
            if h and not h.isDead then return freeTurn(h) end
        end
        syncAmmo()
        local res = orig(self, ...)
        if inRoom() then ctx.ui.updateHud() end
        return res
    end)
    wrap(b.unit, "checkUnitNextRound", function(orig, self, u, ...)
        if inRoom() then
            syncAmmo()
            if B.run.phase == "loot" and not B.leaving then return end
        end
        return orig(self, u, ...)
    end)
    wrap(b.unit, "beginRound", function(orig, self, u, ...)
        if inRoom() then guard("gas turn", ctx.gas.beginTurn, u) end
        return orig(self, u, ...)
    end)
    wrap(b.unit, "endingRound", function(orig, self, u, ...)
        if inRoom() then guard("gas turn end", ctx.gas.endTurn, u) end
        return orig(self, u, ...)
    end)
    wrap(b.ai, "start", function(orig, self, u, ...)
        if inRoom() then
            local ok, thrown = guard("grenade", ctx.gas.act, u)
            if ok and thrown then return end
        end
        return orig(self, u, ...)
    end)
    for _, name in ipairs({ "death", "lose" }) do
        wrap(b, name, function(orig, self, ...)
            if inRoom() then return B.fail("lost") end
            return orig(self, ...)
        end)
    end
    wrap(b, "updateUnitsWeaponList", function(orig, self, ...)
        local res = orig(self, ...)
        if inRoom() then lockKit(hero()) end
        return res
    end)
    wrap(main.equipment, "wearAvailableWeapon", function(orig, self, ...)
        if not inRoom() then return orig(self, ...) end
        local list = {}
        for i, id in ipairs(B.run.weapons) do list[i] = id end
        main.character:edit("wearWeaponList", list)
    end)
    rawCount = main.inventory.getItemCount
    main.inventory.getItemCount = function(id, ...)
        local n = rawCount(id, ...)
        local run = B.run
        if run and n and type(id) == "string" and run.ammo[id] and inRoom() then return math.min(n, run.ammo[id]) end
        return n
    end
    wrap(b.graphic, "actionMapCell", function(orig, self, args)
        if inRoom() then
            local h, cell = b:getCurrentUnitObj(), b:getCell(args.cellX, args.cellY)
            if B.leaving or ctx.ui.isBlocking() then return end
            local free = B.run.phase == "loot" -- then a tap walks in every mode, also with a weapon in hand
            if h and h.isHero and h.isControlPlayer and (free or h.isMove) and not h.isDead and cell and (not cell.unitId or free and cell.unitId == h.id and cell.sbGear) and tapped(h, cell) then return end
        end
        local res = orig(self, args)
        if inRoom() then ctx.ui.updateHud() end
        return res
    end)
    wrap(b.graphic, "updateMapTerrainAll", function(orig, self, ...)
        local res = orig(self, ...)
        if inRoom() and B.run.phase == "loot" then guard("cell marks", ctx.board.markCells) end
        return res
    end)
    wrap(b.graphic, "update", function(orig, self, ...)
        local res = orig(self, ...)
        if inRoom() then guard("camera", ctx.board.cam.follow) end
        return res
    end)
    wrap(b.graphic.map, "create", function(orig, self, args) -- the room is larger than the screen: own cell size, own camera
        if not (inRoom() and args) then return orig(self, args) end
        local cam = ctx.board.cam
        args.height = cam.cellSize() * math.max(D.COLS, D.ROWS)
        args.cellWidth = cam.cellSize()
        args.actionTap, args.actionTouch = cam.tap, cam.touch
        local res = orig(self, args)
        guard("camera", cam.start, view())
        return res
    end)
    wrap(b.graphic.map, "newMapGroup", function(orig, self, args)
        local v = orig(self, args)
        if v and args.obj and args.obj.objId == ROOM and B.run then guard("board art", ctx.board.paint, v, B) end
        return v
    end)
    wrap(b.graphic.cell, "newObj", function(orig, self, args)
        local g = orig(self, args)
        local o = args.obj
        if g and o and B.run and (o.objId == "sb_door" or o.objId == "sb_lift") and args.cellWidth then
            guard("door sign", ctx.board.doorSign, g, o, args.cellWidth, B.run)
        elseif g and o and o.objId == "sb_bench_used" then
            g.alpha = 0.45 -- the workbench has no opened picture, so a searched one fades
        end
        return g
    end)
    wrap(b.animation, "step", function(orig, self, data, ...)
        if inRoom() and type(data) == "table" then guard("voice", ctx.voice.onStep, data) end
        return orig(self, data, ...)
    end)
    wrap(main.sound, "run", function(orig, self, args, ...)
        if type(args) == "table" then
            if D.shotGun[args.id] then args.id = ctx.voice.shot(args.id) end
            if D.burst[args.id] and inRoom() then guard("burst", ctx.gas.burst) end
        end
        return orig(self, args, ...)
    end)
    wrap(main.interface, "open", function(orig, self, args, ...)
        if B.run and B.leaving and type(args) == "table" and args.id == "battle_end" then
            local data = args.battleData
            after(30, "after room", function() afterRoom(data) end)
            return
        end
        return orig(self, args, ...)
    end)
end

return B
