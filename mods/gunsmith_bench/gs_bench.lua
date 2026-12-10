-- gs_bench.lua: backpack scan, 3-part attach/detach, and 6-row stat diff. Lua 5.1.
local ctx = ...
ctx = ctx or {}

local D = ctx.data
local env = ctx.env

local H = {}

local function inv()
    return type(main) == "table" and main.inventory or nil
end

local function clamp(x, lo, hi)
    if x < lo then return lo end
    if x > hi then return hi end
    return x
end

local function round(x)
    return math.floor(x + 0.5)
end

function H.rows()
    if type(main) ~= "table" or type(main.character) ~= "table" then
        return {}
    end
    local ok, rows = pcall(main.character.get, main.character, "inventory")
    if ok and type(rows) == "table" then
        return rows
    end
    local t = main.character.table
    if type(t) == "table" and type(t.inventory) == "table" then
        return t.inventory
    end
    return {}
end

function H.count(itemId)
    local api = inv()
    if not api or type(api.getItemCount) ~= "function" then
        return 0
    end
    local ok, c = pcall(api.getItemCount, itemId)
    if ok and type(c) == "number" then
        return math.max(0, math.floor(c))
    end
    return 0
end

function H.grant(itemId, qty)
    local api = inv()
    if not api or rawget(env.itemTable, itemId) == nil then
        return false
    end
    local before = H.count(itemId)
    pcall(api.add, { id = itemId, quantity = qty, depreciation = 0 })
    return H.count(itemId) >= before + qty
end

function H.spend(itemId, qty)
    local api = inv()
    if not api then
        return false
    end
    local have = H.count(itemId)
    if have < qty then
        return false
    end
    if type(api.spendItemInfo) == "function" then
        pcall(api.spendItemInfo, api, { info = { itemId, qty } })
    end
    if H.count(itemId) > have - qty and type(api.removeItem) == "function" then
        pcall(api.removeItem, { id = itemId, quantity = qty })
    end
    return H.count(itemId) <= have - qty
end

local function refreshInventory()
    local api = inv()
    if api and type(api.updateMatrix) == "function" then
        pcall(api.updateMatrix, api)
    end
end

-- Supported rifles in backpack (unequipped).
function H.weapons()
    local out = {}
    for _, row in ipairs(H.rows()) do
        if type(row) == "table" and type(row[1]) == "string" then
            local baseId, muzzle, optic = D.decode(row[1])
            if baseId then
                local itemObj = env.getItem(baseId)
                local durPct, left, max = 1, nil, nil
                if type(itemObj) == "table" and type(itemObj.getInfoDurability) == "function" then
                    local okD, l = pcall(itemObj.getInfoDurability, itemObj, row)
                    local okM, m = pcall(itemObj.getDurabilityMax, itemObj)
                    if okD and okM and type(l) == "number" and type(m) == "number" and m > 0 then
                        left, max, durPct = l, m, clamp(l / m, 0, 1)
                    end
                end
                out[#out + 1] = {
                    row = row,
                    id = row[1],
                    baseId = baseId,
                    muzzle = muzzle,
                    optic = optic,
                    durability = left,
                    durMax = max,
                    durPct = durPct,
                }
            end
        end
    end
    return out
end

-- Attach or detach parts on entry's rifle in place, preserving exact durability.
function H.assemble(entry, newMuzzle, newOptic)
    local newId = D.encode(entry.baseId, newMuzzle, newOptic)
    if not newId or rawget(env.itemTable, newId) == nil then
        return false, "unavailable configuration"
    end
    if newId == entry.id then
        return true, newId
    end

    local toAdd, toRemove = {}, {}
    if newMuzzle ~= entry.muzzle then
        if newMuzzle then toAdd[#toAdd + 1] = D.PARTS[newMuzzle] end
        if entry.muzzle then toRemove[#toRemove + 1] = D.PARTS[entry.muzzle] end
    end
    if newOptic ~= entry.optic then
        if newOptic then toAdd[#toAdd + 1] = D.PARTS[newOptic] end
        if entry.optic then toRemove[#toRemove + 1] = D.PARTS[entry.optic] end
    end

    for _, part in ipairs(toAdd) do
        if H.count(part.itemId) < 1 then
            return false, "missing " .. part.name
        end
    end
    local spent = {}
    for _, part in ipairs(toAdd) do
        if not H.spend(part.itemId, 1) then
            for _, s in ipairs(spent) do
                H.grant(s.itemId, 1)
            end
            return false, "could not take " .. part.name
        end
        spent[#spent + 1] = part
    end

    entry.row[1] = newId
    for _, part in ipairs(toRemove) do
        H.grant(part.itemId, 1)
    end
    refreshInventory()
    entry.id = newId
    entry.muzzle = newMuzzle
    entry.optic = newOptic
    return true, newId
end

-- Compact 6-row stat comparison for the custom attachment UI.
function H.statRows(entry, newMuzzle, newOptic)
    local itemBase = env.getItem(entry.baseId)
    local bwId = itemBase.weaponId or itemBase.id or entry.baseId
    local bwBase = env.getBattle(bwId)
    local cur = D.compute(bwBase, itemBase, entry.muzzle, entry.optic)
    local nxt = D.compute(bwBase, itemBase, newMuzzle, newOptic)
    local rows = {}

    local function add(label, a, b, higherIsBetter, fmt)
        local better = 0
        if a ~= b then
            better = ((b > a) == higherIsBetter) and 1 or -1
        end
        rows[#rows + 1] = { label = label, before = fmt(a), after = fmt(b), better = better }
    end
    local function num(v) return tostring(round(v)) end
    local function pct(v)
        local n = round(v * 100)
        return (n > 0 and "+" or "") .. tostring(n) .. "%"
    end

    add("AP cost", cur.bw.ap, nxt.bw.ap, false, num)
    add("Range", cur.bw.range, nxt.bw.range, true, num)
    local avgA = cur.bw.damage and (cur.bw.damage[1] + cur.bw.damage[2]) / 2 or 0
    local avgB = nxt.bw.damage and (nxt.bw.damage[1] + nxt.bw.damage[2]) / 2 or 0
    add("Avg damage", avgA, avgB, true, num)
    add("Hit bonus", cur.bw.attackChance, nxt.bw.attackChance, true, pct)
    add("Crit chance", cur.bw.chanceCrit or 0, nxt.bw.chanceCrit or 0, true, pct)
    rows[#rows + 1] = {
        label = "Sound",
        before = cur.meta.soundLabel,
        after = nxt.meta.soundLabel,
        better = (cur.meta.soundLabel == nxt.meta.soundLabel) and 0 or (nxt.meta.soundLabel == "Suppressed" and 1 or 0),
    }
    return rows
end

return H
