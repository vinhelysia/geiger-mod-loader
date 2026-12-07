-- Mercenary Overworld Passives (lib.calculate) & Timed Game-Clock Dispatch Orders
-- Day R Survival 1.920.1.2+ | ModLoader v4.0 ("Forge Core") | Lua 5.1

local Orders = {}

local floor = math.floor
local ceil = math.ceil
local max = math.max
local min = math.min
local sformat = string.format

Orders.ORDER_SPECS = {
    escort = {
        id = "escort",
        durationSec = 0,
        rationCost = 0,
        titleEn = "Active Combat Escort & Mule",
        titleVi = "Hộ Tống Chiến Đấu & Mang Vác",
        descEn = "Fights alongside you in every battle and grants full carry weight, search speed, and recon light passives.",
        descVi = "Tham chiến cùng bạn trong mọi trận đánh và cộng toàn bộ tải trọng, tốc độ lục soát, ánh sáng.",
    },
    guard = {
        id = "guard",
        durationSec = 0,
        rationCost = 0,
        titleEn = "Camp Perimeter Watch",
        titleVi = "Canh Gác Vành Đai Trại",
        descEn = "Suppresses random bandit/mutant ambush alarm buildup while resting or crafting, and stays battle-ready.",
        descVi = "Giảm nguy cơ bị cướp/dị biến tập kích khi ngủ hoặc chế đồ, vẫn sẵn sàng tham chiến.",
    },
    scavenge = {
        id = "scavenge",
        durationSec = 7200, -- 2 in-game hours
        rationCost = 18,
        titleEn = "Urban Scavenge Run (2h)",
        titleVi = "Đi Lục Soát Khu Đô Thị (2 giờ)",
        descEn = "Leaves party for 2 game hours to sweep nearby ruins for components, scrap, tools, and medical supplies.",
        descVi = "Rời đội 2 giờ trong game để quét tàn tích quanh vùng, mang về linh kiện, phế liệu và thuốc men.",
    },
    hunt = {
        id = "hunt",
        durationSec = 7200, -- 2 in-game hours
        rationCost = 20,
        ammoCost = 3,
        titleEn = "Wilderness Hunt & Forage (2h)",
        titleVi = "Đi Săn & Kiếm Thực Phẩm (2 giờ)",
        descEn = "Leaves party for 2 game hours (spends 3 rounds if armed) to bring back raw meat, fat, bones, and herbs.",
        descVi = "Rời đội 2 giờ trong game (tốn 3 viên đạn nếu có súng) để săn thịt tươi, mỡ, xương và thảo dược.",
    },
    maintain = {
        id = "maintain",
        durationSec = 3600, -- 1 in-game hour
        rationCost = 10,
        titleEn = "Field Gear Maintenance (1h)",
        titleVi = "Bảo Dưỡng Vũ Khí & Giáp (1 giờ)",
        descEn = "Spends 1 game hour cleaning equipped firearms and patching armor (-12% wear on equipped squad gear).",
        descVi = "Dành 1 giờ trong game lau chùi súng và gia cố giáp (-12% độ hao mòn trang bị đang mặc).",
    },
}

Orders.ORDER_LIST = { "escort", "guard", "scavenge", "hunt", "maintain" }

-- Verified vanilla Day R 1.920.1.2 scavenge & hunting pools (checked via resolveItemObj before granting)
local SCAVENGE_POOLS = {
    general = {
        { id = "scrap_metal", min = 6, max = 16, weight = 30 },
        { id = "nail",        min = 4, max = 12, weight = 24 },
        { id = "wire",        min = 3, max = 9,  weight = 22 },
        { id = "tape",        min = 1, max = 3,  weight = 18 },
        { id = "string",      min = 4, max = 10, weight = 20 },
        { id = "gunpowder",   min = 3, max = 8,  weight = 14 },
        { id = "oil",         min = 2, max = 6,  weight = 14 },
        { id = "cloth",       min = 3, max = 8,  weight = 18 },
        { id = "trapie",      min = 4, max = 10, weight = 18 },
        { id = "sugar",       min = 2, max = 6,  weight = 12 },
        { id = "salt",        min = 2, max = 6,  weight = 12 },
    },
    medical = {
        { id = "bint",            min = 2, max = 5, weight = 32 },
        { id = "sterile_bandage", min = 1, max = 2, weight = 16 },
        { id = "medicine1",       min = 1, max = 2, weight = 14 },
        { id = "medicine3",       min = 1, max = 2, weight = 10 },
        { id = "medicine7",       min = 1, max = 1, weight = 8  },
        { id = "clean_water",     min = 2, max = 5, weight = 20 },
    },
}

local HUNT_POOL = {
    { id = "tough_meat", min = 2, max = 5, weight = 32 },
    { id = "fat_meat",   min = 1, max = 3, weight = 20 },
    { id = "rat_meat",   min = 2, max = 4, weight = 18 },
    { id = "bone",       min = 3, max = 8, weight = 24 },
    { id = "skin",       min = 1, max = 2, weight = 14 },
    { id = "fresh_fish", min = 2, max = 4, weight = 18 },
}

function Orders.isDispatchedAway(op)
    if type(op) ~= "table" or type(op.order) ~= "table" then return false end
    local k = op.order.kind
    return (k == "scavenge" or k == "hunt" or k == "maintain") and (op.order.completed ~= true)
end

function Orders.isAvailableForBattle(op)
    if type(op) ~= "table" then return false end
    if not op.activeDeploy then return false end
    if op.isWounded then return false end
    if Orders.isDispatchedAway(op) then return false end
    return true
end

function Orders.getOrderRemainingSec(Roster, op)
    if not Orders.isDispatchedAway(op) then return 0 end
    local now = Roster.getGameSeconds()
    local endSec = tonumber(op.order.endSec) or now
    return max(0, endSec - now)
end

function Orders.formatDuration(sec)
    sec = max(0, floor(tonumber(sec) or 0))
    local h = floor(sec / 3600)
    local m = floor((sec % 3600) / 60)
    if h > 0 then
        return sformat("%dh %02dm", h, m)
    end
    return sformat("%dm", max(1, m))
end

function Orders.startOrder(Roster, op, orderId)
    if type(op) ~= "table" then return false, "No operator" end
    local spec = Orders.ORDER_SPECS[orderId]
    if not spec then return false, "Unknown order" end

    if Orders.isDispatchedAway(op) and orderId ~= op.order.kind then
        -- Recall early without reward
        op.order = (orderId == "guard") and { kind = "guard" } or nil
        if orderId == "escort" or orderId == "guard" then
            return true, Roster.tr("Recalled operator early", "Đã gọi đồng đội quay về sớm")
        end
    end

    if orderId == "escort" then
        op.order = nil
        return true, Roster.tr("Set to Active Combat Escort", "Đã chuyển sang Hộ Tống Chiến Đấu")
    elseif orderId == "guard" then
        op.order = { kind = "guard" }
        return true, Roster.tr("Assigned to Camp Perimeter Watch", "Đã phân công Canh Gác Vành Đai")
    end

    if op.isWounded then
        return false, Roster.tr("Treat critical wounds before dispatching", "Hãy chữa thương trước khi cử đi làm nhiệm vụ")
    end
    if (tonumber(op.ration) or 0) < spec.rationCost then
        return false, sformat(Roster.tr("Need at least %d Ration (feed operator first)", "Cần ít nhất %d Khẩu phần (hãy cho ăn trước)"), spec.rationCost)
    end

    -- Optional ammo consumption for hunting if firearm equipped
    if orderId == "hunt" then
        for s = 1, 5 do
            local ws = op.weaponSlots[s]
            if type(ws) == "table" and type(ws.id) == "string" then
                local wObj = Roster.resolveItemObj(ws.id)
                local ammoId = type(wObj) == "table" and type(wObj.ammo) == "table" and wObj.ammo[1] or nil
                if ammoId and Roster.getAmmoCountInPouch(op, ammoId) >= 3 then
                    Roster.consumeAmmoFromPouch(op, ammoId, 3)
                    op._huntArmedBonus = true
                    break
                end
            end
        end
    end

    local now = Roster.getGameSeconds()
    op.ration = max(0, (tonumber(op.ration) or 0) - spec.rationCost)
    op.order = {
        kind = orderId,
        startSec = now,
        endSec = now + spec.durationSec,
        completed = false,
        armedBonus = (op._huntArmedBonus == true),
    }
    op._huntArmedBonus = nil
    return true, sformat("%s (%s)", Roster.tr(spec.titleEn, spec.titleVi), Orders.formatDuration(spec.durationSec))
end

local function pickWeightedDrop(Roster, pool, seed)
    local valid = {}
    local totalW = 0
    for i = 1, #pool do
        local e = pool[i]
        if Roster.resolveItemObj(e.id) then
            valid[#valid + 1] = e
            totalW = totalW + e.weight
        end
    end
    if totalW <= 0 or #valid == 0 then return nil end
    local roll = (seed % totalW) + 1
    local acc = 0
    for i = 1, #valid do
        acc = acc + valid[i].weight
        if roll <= acc then
            local span = max(1, valid[i].max - valid[i].min + 1)
            local qty = valid[i].min + (floor(seed / 17) % span)
            return valid[i].id, qty
        end
    end
    return valid[1].id, valid[1].min
end

function Orders.completeDispatch(Roster, saveTbl, op)
    if type(op) ~= "table" or type(op.order) ~= "table" then return nil end
    local kind = op.order.kind
    local armedBonus = (op.order.armedBonus == true)
    op.order = nil

    local seedBase = Roster.getGameSeconds() + (op.uid * 7919) + (op.level * 131)
    local summaryParts = {}

    if kind == "maintain" then
        local fixed = 0
        if type(op.armorSlot) == "table" then
            op.armorSlot.dep = max(0, (tonumber(op.armorSlot.dep) or 0) - 12)
            fixed = fixed + 1
        end
        for s = 1, 5 do
            if type(op.weaponSlots[s]) == "table" then
                op.weaponSlots[s].dep = max(0, (tonumber(op.weaponSlots[s].dep) or 0) - 12)
                fixed = fixed + 1
            end
        end
        Roster.awardOperatorXp(op, 35, 0)
        local msg = sformat(Roster.tr("%s finished maintenance (%d items serviced)", "%s hoàn tất bảo dưỡng (%d trang bị)"), op.callsign, fixed)
        if saveTbl then saveTbl.lastToast = msg end
        return msg
    end

    local rolls = (kind == "hunt" and armedBonus) and 3 or 2
    if op.role == "marksman" and kind == "hunt" then rolls = rolls + 1 end
    if op.role == "corpsman" and kind == "scavenge" then rolls = rolls + 1 end

    for r = 1, rolls do
        local pool = HUNT_POOL
        if kind == "scavenge" then
            pool = (op.role == "corpsman" and r == rolls) and SCAVENGE_POOLS.medical or SCAVENGE_POOLS.general
        end
        local itemId, qty = pickWeightedDrop(Roster, pool, seedBase + r * 104729)
        if itemId and qty and qty > 0 then
            Roster.grantHeroItem(itemId, qty, 0)
            summaryParts[#summaryParts + 1] = sformat("+%d %s", qty, Roster.resolveItemName(itemId))
        end
    end

    Roster.awardOperatorXp(op, 55 + op.level * 3, 0)
    local joined = (#summaryParts > 0) and table.concat(summaryParts, ", ") or Roster.tr("nothing useful", "trắng tay")
    local msg = sformat(Roster.tr("%s returned: %s", "%s trở về: %s"), op.callsign, joined)
    if saveTbl then saveTbl.lastToast = msg end
    return msg
end

-- Periodic overworld tick: completes finished dispatches, handles daily ration upkeep & camp watch
function Orders.tickWorld(Roster, saveTbl, onNotify)
    if type(saveTbl) ~= "table" or not Roster.isInGameWorld() then return end
    local now = Roster.getGameSeconds()
    local mainTbl = _G.main
    local isBattle = mainTbl and mainTbl.cache and mainTbl.cache.get and select(2, pcall(mainTbl.cache.get, mainTbl.cache, "isBattle"))
    if isBattle then return end

    local hasGuard = false
    for i = 1, #saveTbl.roster do
        local op = saveTbl.roster[i]
        if type(op.order) == "table" and op.order.kind == "guard" and op.activeDeploy and not op.isWounded then
            hasGuard = true
        end
        if Orders.isDispatchedAway(op) and now >= (tonumber(op.order.endSec) or 0) then
            local msg = Orders.completeDispatch(Roster, saveTbl, op)
            if msg and type(onNotify) == "function" then
                pcall(onNotify, msg)
            end
        end

        -- Gentle ration & natural rest healing per elapsed game hour
        local lastHour = tonumber(op._lastTickHour)
        local curHour = floor(now / 3600)
        if lastHour == nil then
            op._lastTickHour = curHour
        elseif curHour > lastHour then
            local elapsedHours = min(24, curHour - lastHour)
            op._lastTickHour = curHour
            if op.activeDeploy then
                op.ration = max(0, (tonumber(op.ration) or 80) - elapsedHours * 2)
                if op.ration < 30 then
                    Roster.feedOperator(op)
                end
            end
            if not op.isWounded and op.ration >= 40 then
                local maxHp = Roster.computeMaxHp(op)
                op.hpMax = maxHp
                if op.hp < maxHp then
                    op.hp = min(maxHp, op.hp + elapsedHours * 4)
                end
            end
        end
    end

    -- Camp Perimeter Watch lowers random ambush alarmLevel gently
    if hasGuard and mainTbl and mainTbl.character and type(mainTbl.character.get) == "function" and type(mainTbl.character.edit) == "function" then
        local okA, alarm = pcall(mainTbl.character.get, mainTbl.character, "alarmLevel")
        if okA and tonumber(alarm) and tonumber(alarm) > 5 then
            pcall(mainTbl.character.edit, mainTbl.character, "alarmLevel", max(0, tonumber(alarm) - 2))
        end
    end
end

-- Installs verified lib.calculate formula overrides (workloadWalk, searchSpeed, graphicLight)
function Orders.installFormulaHooks(ModAPI, Roster, getSaveFn)
    if type(ModAPI) ~= "table" or type(ModAPI.overrideFormula) ~= "function" then return end

    ModAPI.overrideFormula("workloadWalk", function(origVal)
        local base = tonumber(origVal) or 0
        local saveTbl = getSaveFn()
        if type(saveTbl) ~= "table" or type(saveTbl.roster) ~= "table" then return base end
        local bonus = 0
        for i = 1, #saveTbl.roster do
            local op = saveTbl.roster[i]
            if Orders.isAvailableForBattle(op) and (tonumber(op.ration) or 0) > 15 then
                local st = Roster.computeCombatStats(op)
                bonus = bonus + st.workloadGrams
            end
        end
        return base + bonus
    end)

    ModAPI.overrideFormula("searchSpeed", function(origVal)
        local base = tonumber(origVal) or 0
        local saveTbl = getSaveFn()
        if type(saveTbl) ~= "table" or type(saveTbl.roster) ~= "table" then return base end
        local bonus = 0
        for i = 1, #saveTbl.roster do
            local op = saveTbl.roster[i]
            if Orders.isAvailableForBattle(op) and (tonumber(op.ration) or 0) > 15 then
                local st = Roster.computeCombatStats(op)
                bonus = bonus + st.searchSpeed
            end
        end
        return base + bonus
    end)

    ModAPI.overrideFormula("graphicLight", function(origVal)
        local base = tonumber(origVal) or 0
        local saveTbl = getSaveFn()
        if type(saveTbl) ~= "table" or type(saveTbl.roster) ~= "table" then return base end
        local bonus = 0
        for i = 1, #saveTbl.roster do
            local op = saveTbl.roster[i]
            if Orders.isAvailableForBattle(op) and (tonumber(op.ration) or 0) > 15 then
                local st = Roster.computeCombatStats(op)
                bonus = max(bonus, st.graphicLight)
            end
        end
        return base + bonus
    end)
end

return Orders
