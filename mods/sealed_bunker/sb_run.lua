-- sb_run.lua: the rules of one bunker run. Knows nothing about the game, so it can be tested on its own.
local ctx = ...
local D = ctx.data
local R = {}

local function rnd(n) return R.random(n) end
R.random = function(n) return math.random(n) end

local function pickWeighted(list, w)
    local sum = 0
    for i = 1, #list do sum = sum + w(list[i]) end
    local r = rnd(1000) / 1000 * sum
    for i = 1, #list do
        r = r - w(list[i])
        if r <= 0 then return list[i], i end
    end
    return list[#list], #list
end

local function shuffle(t)
    for i = #t, 2, -1 do
        local j = rnd(i)
        t[i], t[j] = t[j], t[i]
    end
    return t
end

function R.isLiftFloor(floor) return floor % D.LIFT_EVERY == 0 end
function R.entryFloors(best) -- B1 is always open; a cleared lift opens the floor below it
    local out = { 1 }
    for f = D.LIFT_EVERY + 1, (best or 0) + 1, D.LIFT_EVERY do out[#out + 1] = f end
    return out
end

function R.new(a)
    local run = {
        floor = a.floor or 1, startFloor = a.floor or 1, sector = 0, kind = nil, phase = "enter", alarm = 0, waves = 0,
        crate = {}, crateOrder = {}, weapons = a.weapons or {}, ammo = a.ammo or {}, ammoUse = a.ammoUse or {}, found = {}, worn = {}, allyId = a.allyId,
        cleared = 0, lastLayout = 0,
    }
    R.enter(run, "storage")
    return run
end

function R.streak(run)
    return math.min(D.STREAK_MAX, math.floor(run.cleared / (D.SECTORS_PER_FLOOR + 1 / D.LIFT_EVERY)) * D.STREAK_STEP)
end

-- Enemy list for a room -----------------------------------------------------------------------------------------
function R.kindsOf(stratum, boss)
    local out = {}
    for _, k in ipairs(D.kinds) do
        if k.s == stratum and (not not k.boss) == (not not boss) then out[#out + 1] = k end
    end
    return out
end

local function onePerRole(pool) -- a marksman or breacher brings one of several guns; more guns must not mean more of them
    local seen, out = {}, {}
    for _, k in ipairs(pool) do
        local single = k.name == "op_heavy" or k.name == "op_marksman"
        if not (single and seen[k.name]) then out[#out + 1] = k end
        if single then seen[k.name] = true end
    end
    return out
end

function R.rollEnemies(floor, kind)
    local s = D.stratum(floor)
    local step = (floor - 1) % 3
    local n = math.min(7, 3 + (step > 0 and 1 or 0) + D.sectors[kind].extra + (floor > D.BASE_FLOORS and 1 or 0))
    if kind == "lift" then n = 3 + (floor > D.BASE_FLOORS and 1 or 0) end
    local pool, out, count = onePerRole(shuffle(R.kindsOf(s))), {}, {}
    local i = 0
    while #out < n do
        i = i + 1
        local k = pool[(i - 1) % #pool + 1]
        local role = k.name or k.id
        local cap = (k.heal or k.gun == "cocktail_molotov" or k.gun == "gunpowder_grenade" or role == "op_heavy" or role == "op_marksman") and 1 or 3
        if (count[role] or 0) < cap or i > #pool * 4 then
            count[role] = (count[role] or 0) + 1
            out[#out + 1] = D.unitId(k.id, floor)
        end
    end
    if kind == "lift" then table.insert(out, 1, D.unitId(D.liftBoss[s], floor)) end
    return out
end

function R.rollWave(run)
    local n = math.min(4, 2 + math.floor(run.floor / 4))
    local pool, out = onePerRole(shuffle(R.kindsOf(D.stratum(run.floor)))), {}
    for i = 1, n do out[i] = D.unitId(pool[(i - 1) % #pool + 1].id, run.floor) end
    return out
end

-- Rooms ---------------------------------------------------------------------------------------------------------
function R.buildRoom(run)
    local set = run.kind == "lift" and D.liftLayouts or D.layouts
    local idx = rnd(#set)
    if idx == run.lastLayout and #set > 1 then idx = idx % #set + 1 end
    run.lastLayout = idx
    local dark = false
    if run.kind ~= "lift" and run.floor >= 4 then dark = rnd(100) <= (D.stratum(run.floor) == 4 and 40 or 20) end
    local boxes = {}
    for i, b in ipairs(D.sectors[run.kind].boxes) do boxes[i] = b end
    shuffle(boxes)
    local room = { layout = idx, dark = dark, cell = {}, pos = { hero = {}, ally = {}, quest_ally = {}, other = {} }, doors = {}, gates = {}, searched = {} }
    local rows, slots, doorCells, depth = set[idx], {}, {}, D.stratum(run.floor)
    for x = 1, D.COLS do room.cell[x] = {} end
    for y = 1, D.ROWS do
        for x = 1, D.COLS do
            local ch, id = rows[y]:sub(x, x), 1
            local tile = D.TILE[ch]
            if type(tile) == "table" then tile = tile[rnd(#tile)] end
            if tile then id = tile:sub(-1) == "_" and tile .. depth or tile
            elseif ch == "W" then id = (rows[y + 1] or ""):sub(x, x) == "W" and "sb_cap_" .. depth or "sb_part_" .. depth -- a wall seen from above, or its face
            elseif ch == "c" then slots[#slots + 1] = { x, y }
            elseif ch == "1" or ch == "2" or ch == "3" then doorCells[#doorCells + 1] = { x, y }
            elseif ch == "G" then id = dark and "sb_generator" or 1
            elseif ch == "H" then room.pos.hero[1] = { x, y }
            elseif ch == "A" then room.pos.ally[1] = { x, y }
            elseif ch == "e" and y <= D.ROWS - 4 then room.pos.other[#room.pos.other + 1] = { x, y } end -- nobody starts next to the hero
            if ch == "L" then room.liftCell = { x, y } end
            room.cell[x][y] = id
        end
    end
    local h = room.pos.hero[1]
    for _, d in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 } }) do -- spare ally spots next to the hero
        local x, y = h[1] + d[1], h[2] + d[2]
        if room.cell[x] and room.cell[x][y] == 1 then
            room.pos.ally[#room.pos.ally + 1] = { x, y }
            room.pos.quest_ally[#room.pos.quest_ally + 1] = { x, y }
        end
    end
    shuffle(slots)
    for i = 1, math.min(#slots, #boxes) do room.cell[slots[i][1]][slots[i][2]] = "sb_" .. boxes[i] .. (boxes[i] == "crates" and "_" .. depth or "") end
    shuffle(room.pos.other)
    local extra = {}
    for y = 2, 7 do
        for x = 1, D.COLS do
            if room.cell[x][y] == 1 and rows[y]:sub(x, x) ~= "e" then extra[#extra + 1] = { x, y } end
        end
    end
    shuffle(extra)
    for i = 1, 8 - #room.pos.other do room.pos.other[#room.pos.other + 1] = extra[i] end
    if run.kind == "lift" then
        room.gates[1] = { room.liftCell[1], room.liftCell[2] + 1 }
    else
        room.doors = R.rollDoors(run, #doorCells)
        local order = #room.doors == 1 and { 2 } or #room.doors == 2 and { 1, 3 } or { 1, 2, 3 }
        for i, door in ipairs(room.doors) do
            local c = doorCells[order[i]]
            door.x, door.y = c[1], c[2]
            room.cell[c[1]][c[2]] = "sb_door"
            room.gates[i] = { c[1], c[2] + 1 }
        end
        for i, c in ipairs(doorCells) do
            if room.cell[c[1]][c[2]] ~= "sb_door" then room.cell[c[1]][c[2]] = "sb_wall" end
        end
    end
    room.marks = {} -- litter and stains, only painted on the floor
    for i = 1, 11 do
        local x, y = rnd(D.COLS), 1 + rnd(D.ROWS - 1)
        local key = x * 100 + y
        if room.cell[x][y] == 1 and not room.marks[key] then room.marks[key] = { x = x, y = y, n = (i - 1) % 3 + 1, turn = (rnd(4) - 1) * 90 } end
    end
    room.enemies = R.rollEnemies(run.floor, run.kind)
    run.room = room
    return room
end

function R.nextSpot(run) -- floor, sector number, isLift
    if run.kind == "lift" then return run.floor + 1, 1, false end
    if run.sector >= D.SECTORS_PER_FLOOR then
        if R.isLiftFloor(run.floor) then return run.floor, run.sector + 1, true end
        return run.floor + 1, 1, false
    end
    return run.floor, run.sector + 1, false
end

function R.rollDoors(run, most)
    local floor, _, isLift = R.nextSpot(run)
    if isLift then return { { kind = "lift", floor = floor } } end
    local pool, out = {}, {}
    for _, id in ipairs(D.sectorOrder) do
        local s = D.sectors[id]
        if floor >= (s.from or 1) then pool[#pool + 1] = id end
    end
    for i = 1, math.min(most, rnd(100) <= 55 and 3 or 2) do
        local id, at = pickWeighted(pool, function(k) return D.sectors[k].weight end)
        table.remove(pool, at)
        out[i] = { kind = id, floor = floor }
    end
    return out
end

function R.enter(run, kind)
    if run.phase ~= "enter" or run.sector > 0 then
        local floor, sector = R.nextSpot(run)
        run.floor, run.sector = floor, sector
        run.alarm = math.max(0, run.alarm - D.ALARM_DOOR_DROP)
    else
        run.sector = 1
    end
    run.kind, run.phase = kind, "fight"
    return R.buildRoom(run)
end

function R.roomCleared(run)
    if run.phase ~= "fight" then return false end
    run.phase = "loot"
    if not run.room.cleared then
        run.room.cleared = true
        run.cleared = run.cleared + 1
        if run.kind == "lift" then R.toCrate(run, D.bossChest[D.stratum(run.floor)], 1 + math.floor((run.floor - 1) / D.BASE_FLOORS)) end
        return true
    end
    return false
end

-- Loot and alarm ------------------------------------------------------------------------------------------------
function R.toCrate(run, id, n)
    if not id or n <= 0 then return end
    if not run.crate[id] then
        run.crate[id] = 0
        run.crateOrder[#run.crateOrder + 1] = id
    end
    run.crate[id] = run.crate[id] + n
end

function R.crateCount(run)
    local n = 0
    for _, q in pairs(run.crate) do n = n + q end
    return n
end

function R.rollLoot(run, box)
    local got, s = {}, D.stratum(run.floor)
    local list = D.loot[box][s]
    local loop = math.floor((run.floor - 1) / D.BASE_FLOORS)
    for _ = 1, D.rolls[box] + (run.kind == "barracks" and box == "safe" and 1 or 0) do
        local it = pickWeighted(list, function(v) return v[4] end)
        local n = it[2] + rnd(it[3] - it[2] + 1) - 1
        n = n + math.floor(n * 0.5 * loop)
        got[#got + 1] = { it[1], n }
        R.toCrate(run, it[1], n)
    end
    return got
end

function R.packCap(run, ammoId) return (run.ammoUse[ammoId] or 1) * D.PACK_SHOTS end
function R.rollAmmo(run) -- rounds for the kind of ammo the pack is shortest on, about seven shots
    local best, low
    for id, use in pairs(run.ammoUse) do
        local part = (run.ammo[id] or 0) / (use * D.PACK_SHOTS)
        if not low or part < low or (part == low and id < best) then best, low = id, part end
    end
    if not best then return nil end
    return best, run.ammoUse[best] * (6 + rnd(3))
end

function R.addNoise(run, box)
    run.alarm = math.min(100, run.alarm + D.containers[box].noise)
    if run.alarm < 100 then return nil end
    run.alarm, run.waves, run.phase = 0, run.waves + 1, "fight"
    return R.rollWave(run)
end

-- End of a run --------------------------------------------------------------------------------------------------
function R.payout(run) -- { {id, quantity}, ... } with the bonus for floors cleared in one go
    local out, k = {}, 1 + R.streak(run)
    for _, id in ipairs(run.crateOrder) do
        local q = run.crate[id]
        out[#out + 1] = { id, run.worn[id] and q or math.max(q, math.floor(q * k + 0.5)) } -- no bonus guns: each one is a real find
    end
    return out
end

return R
