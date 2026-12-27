-- sb_loot.lua: what a fallen operative leaves behind. His gun and his rounds are ordinary items, usable anywhere.
local ctx = ...
local ModAPI, D, B, R = ctx.ModAPI, ctx.data, ctx.battle, ctx.run
local L = {}

L.GUN_CHANCE = 15 -- of 100 operatives, how many leave a gun that still works; the commander always does
L.WEAR = { 30, 65 } -- how much of its life such a gun has already lost, in percent

-- Rounds share their ids and numbers with the NATO arsenal and the caliber mods: the first mod to load adds them. --
L.rounds = {
    ["556"] = { id = "ammo_556x45_nato", shell = "shell_556x45_nato", name = "5.56x45mm NATO", rank = 4, weight = 13, lose = 6, powder = 2, worth = 15 },
    ["762"] = { id = "ammo_762x51_nato", shell = "shell_762x51_nato", name = "7.62x51mm NATO", rank = 5, weight = 25, lose = 7, powder = 3, worth = 25 },
    ["9x19"] = { id = "ammo_9x19_nato", shell = "shell_9x19_nato", name = "9x19mm NATO", rank = 3, weight = 12, lose = 4, powder = 1, worth = 10 },
    ["45"] = { id = "ammo_45_acp", shell = "shell_45_acp", name = ".45 ACP", rank = 3, weight = 21, lose = 5, powder = 2, worth = 12 },
    ["57"] = { id = "ammo_57x28_nato", shell = "shell_57x28_nato", name = "5.7x28mm", rank = 4, weight = 7, lose = 5, powder = 1, worth = 14 },
    ["46"] = { id = "ammo_46x30_nato", name = "4.6x30mm", rank = 4, weight = 7, lose = 5, powder = 1, worth = 14 },
}
local ORDER = { "556", "762", "9x19", "45", "57", "46" }

-- In the hero's hands: round, rounds per attack, AP, damage, armor share, critical chance, weapon skill, grams, life
L.guns = {
    mk16 = { "556", 3, 2, 640, 800, 0.42, 0.20, 90, 3500, 95 },
    hk416a5 = { "556", 4, 2, 650, 810, 0.45, 0.25, 92, 3550, 100 },
    type20 = { "556", 3, 2, 610, 770, 0.42, 0.22, 88, 3500, 90 },
    aug_a3 = { "556", 3, 2, 630, 790, 0.40, 0.20, 91, 3600, 95 },
    m4a1 = { "556", 4, 2, 590, 740, 0.35, 0.15, 86, 3200, 85 },
    mcx = { "556", 3, 2, 620, 780, 0.42, 0.25, 90, 3000, 90 },
    mp9n = { "9x19", 6, 2, 430, 540, nil, 0.20, 76, 1700, 75 },
    mp5 = { "9x19", 5, 2, 430, 540, nil, 0.20, 76, 2900, 80 },
    mpx = { "9x19", 5, 2, 450, 570, nil, 0.20, 80, 2900, 85 },
    ump45 = { "45", 3, 2, 490, 620, nil, 0.20, 80, 2700, 85 },
    mp7a1 = { "46", 5, 2, 500, 630, 0.40, 0.22, 82, 2100, 85 },
    p90 = { "57", 7, 2, 580, 730, 0.40, 0.25, 86, 3000, 85 },
    sr25 = { "762", 1, 1, 370, 460, 0.55, 0.35, 93, 5200, 90 },
    rsass = { "762", 1, 1, 400, 500, 0.55, 0.35, 95, 5900, 90 },
    m1a = { "762", 1, 1, 380, 470, 0.55, 0.30, 90, 5400, 85 },
    m60e6 = { "762", 6, 3, 1120, 1400, 0.50, 0.10, 96, 9600, 110 },
}
local CLASS = { -- item weight class, item tag, worth to a trader, price of a full repair
    smg = { "light_weapon", "pistol_tag", 900, 7500 }, assaultRifle = { "light_weapon", "assault_rifle_tag", 1400, 9800 },
    rifle = { "heavy_weapon", "rifle_tag", 1600, 11000 }, machineGun = { "heavy_weapon", "machine_gun_tag", 1900, 13000 },
}
function L.itemId(gun) return "sb_gun_" .. gun end
L.isGun = {}
for gun in pairs(L.guns) do L.isGun[L.itemId(gun)] = gun end

-- Items ----------------------------------------------------------------------------------------------------------
function L.newRounds()
    local out = {}
    for i, key in ipairs(ORDER) do
        local r = L.rounds[key]
        out[i] = {
            id = r.id, template = "ammo", name = r.name, imageFile = "sb_ammo_" .. key, rank = r.rank, weight = r.weight, costAfterDeath = r.lose,
            addTags = { "ammo_tag", "ammo_loot_tag" },
            events = { craft = { need = { { r.id, 1, true }, { "tools_tag", 1 } }, give = { { "gunpowder", r.powder }, { "capsule", 1 } } } },
        }
    end
    return out
end

function L.newItems(brass) -- brass: another mod adds the spent cases, so the guns may drop them
    local out = {}
    for i, g in ipairs(D.guns) do
        local s, class = L.guns[g.id], CLASS[g.type]
        local round = L.rounds[s[1]]
        out[i] = {
            id = L.itemId(g.id), template = "firearm_template", name = g.name, imageFile = L.itemId(g.id), rank = 5, weight = s[9], durabilityMax = s[10],
            level = { "weapon", s[8] }, addTags = { class[1], "not_package", class[2] }, ammo = { round.id, s[2] },
            events = { usedInBattle = { depreciation = 1, give = brass and round.shell and { { round.shell, { 0, s[2] } } } or nil } },
        }
    end
    return out
end

function L.newWeapons()
    local out = {}
    for i, g in ipairs(D.guns) do
        local s = L.guns[g.id]
        out[i] = {
            id = L.itemId(g.id), name = g.name, ap = s[3], range = g.range, damage = { s[4], s[5] },
            chanceCrit = s[7], damageCrit = { math.floor(s[4] * 1.42), math.floor(s[5] * 1.42) },
            isArmorPiercing = s[6] and true or nil, damageArmorMult = s[6], isIgnoreCounterAttack = not g.loud or nil,
            destroyDurability = 2, traumaGroupId = "firearm", iconFile = "sb_" .. g.id,
            tagList = { "range_tag", "firearm_tag", CLASS[g.type][2] }, effectList = { { id = "bleeding", chance = 0.25 } },
            animTable = { onAttack = { id = "projectile_attack", shotNum = g.shots, type = g.type, soundId = D.shotId(g.id) } },
        }
    end
    return out
end

function L.newStrings(texts) -- names stand on the items themselves; descriptions follow the language
    local out = {}
    for _, g in ipairs(D.guns) do
        local s = L.guns[g.id]
        out[L.itemId(g.id) .. ".description"] = string.format(texts[g.loud and "gun_loud" or "gun_quiet"], s[2], L.rounds[s[1]].name)
    end
    return out
end

local function dropId(gun, whole) return "sb_drop_" .. (whole and gun or "a" .. L.guns[gun][1]) end

function L.newTerrain(floorId) -- lies flat: nobody is stopped or covered by it
    local out = {}
    local function add(name)
        out[#out + 1] = { id = "sb_drop_" .. name, destroyToTerrain = floorId, layerList = { [2] = { id = "img", image = "image/battle/terrain/sb_drop_" .. name .. ".png", width = 0.96 } } }
    end
    for _, g in ipairs(D.guns) do add(g.id) end
    for _, key in ipairs(ORDER) do add("a" .. key) end
    return out
end

function L.assets()
    local a = {}
    for _, g in ipairs(D.guns) do
        a["image/items/" .. L.itemId(g.id) .. ".png"] = "assets/item_" .. g.id .. ".png"
        a["image/battle/terrain/sb_drop_" .. g.id .. ".png"] = "assets/drop_" .. g.id .. ".png"
    end
    for _, key in ipairs(ORDER) do
        a["image/items/sb_ammo_" .. key .. ".png"] = "assets/ammo_" .. key .. ".png"
        a["image/battle/terrain/sb_drop_a" .. key .. ".png"] = "assets/drop_a" .. key .. ".png"
    end
    return a
end

function L.addWorth(list) -- rows are { item id, worth }; a price another mod has set stays
    local known = {}
    for _, row in ipairs(list) do known[row[1]] = true end
    local function add(id, worth) if not known[id] then list[#list + 1] = { id, worth } end end
    for _, g in ipairs(D.guns) do add(L.itemId(g.id), CLASS[g.type][3]) end
    for _, key in ipairs(ORDER) do add(L.rounds[key].id, L.rounds[key].worth) end
    return list
end

function L.newRepairs()
    local out = {}
    for i, g in ipairs(D.guns) do out[i] = { id = L.itemId(g.id), itemWorth = CLASS[g.type][4] } end
    return out
end

function L.register(modId)
    ModAPI.registerAssets(modId, L.assets())
    ModAPI.addStrings("en", L.newStrings(D.EN))
    ModAPI.addStrings("vi", L.newStrings(D.VI))
    ModAPI.appendUniqueById("lib.battle.obj_list.terrain_list", L.newTerrain(1))
    ModAPI.appendUniqueById("lib.battle.obj_list.weapon_human_list", L.newWeapons())
    ModAPI.appendUniqueById("lib.items.obj_list.ammo", L.newRounds())
    ModAPI.appendUniqueById("lib.base_npc.obj_list.product_repair_list", L.newRepairs())
    ModAPI.onModule("lib.items.obj_list.weapon", function(list) -- runs once every mod is loaded
        if type(list) ~= "table" then return list end
        local mods = ModAPI.modMeta or {}
        for _, item in ipairs(L.newItems(mods.nato_us_arsenal or mods.realistic_calibers)) do list[#list + 1] = item end
        return list
    end)
    ModAPI.onModule("lib.item_worth_list", function(list)
        return type(list) == "table" and L.addWorth(list) or list
    end)
end

-- What one man leaves --------------------------------------------------------------------------------------------
function L.gunOf(objId) return type(objId) == "string" and objId:match("^sb_op_%a+_(.+)_%d+$") or nil end

function L.roll(objId) -- { gun, whole, wear, n }: his gun, whether it still works, how worn it is, loose rounds
    local gun = L.gunOf(objId)
    local s = gun and L.guns[gun]
    if not s then return nil end
    local gear = { gun = gun, n = math.max(s[2] * (2 + R.random(3)), 3 + R.random(5)) }
    gear.whole = objId:find("^sb_op_commander_") ~= nil or R.random(100) <= L.GUN_CHANCE
    if gear.whole then gear.wear = math.floor(s[10] * (L.WEAR[1] + R.random(L.WEAR[2] - L.WEAR[1])) / 100) end
    return gear
end

function L.spot(cellAt, x, y) -- the closest bare floor to where he fell, never behind a wall
    local queue, seen, i = { { x, y } }, { [x * 100 + y] = true }, 0
    while queue[i + 1] do
        i = i + 1
        local at = queue[i]
        local c = cellAt(at[1], at[2])
        if c and c.objId == 1 and not c.unitId then return c end
        for _, d in ipairs({ { 0, 1 }, { 1, 0 }, { -1, 0 }, { 0, -1 } }) do
            local nx, ny = at[1] + d[1], at[2] + d[2]
            local n = not seen[nx * 100 + ny] and cellAt(nx, ny)
            if n and not n.isImpassable then
                seen[nx * 100 + ny] = true
                queue[#queue + 1] = { nx, ny }
            end
        end
    end
    return nil
end

function L.scatter() -- once the room is clear, every operative who fell in it leaves his gear on the floor
    local b, n = main.battle, 0
    for _, u in pairs(b:get("unitTable") or {}) do
        local gear = u.isDead and not u.sbStripped and L.roll(u.objId)
        if gear then
            u.sbStripped = true
            local cell = L.spot(function(x, y) return b:getCell(x, y) end, u.x, u.y)
            if cell then
                cell.destroyToTerrain = dropId(gear.gun, gear.whole) -- the board puts down whatever a cell names here
                local new = B.swap(cell)
                if new then new.sbGear, n = gear, n + 1 end
            end
        end
    end
    return n
end

function L.take(run, gear) -- returns what went into the crate, and the rounds that went into the ammo pack
    local got, s = {}, L.guns[gear.gun]
    if gear.whole then
        local id = L.itemId(gear.gun)
        R.toCrate(run, id, 1)
        run.worn[id] = run.worn[id] or {}
        table.insert(run.worn[id], gear.wear)
        got[1] = { id, 1 }
    end
    local round = L.rounds[s[1]].id
    if run.ammoUse[round] then return got, round, gear.n end
    R.toCrate(run, round, gear.n)
    got[#got + 1] = { round, gear.n }
    return got
end

return L
