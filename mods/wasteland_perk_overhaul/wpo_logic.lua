-- wpo_logic.lua: Core perk & level engine hooks, checksum-safe point/rank mutations,
-- 0-Cap offline respecs, 3 build loadouts, save reconciliation, and 1-click safe uninstall.
-- Strict Lua 5.1 (<= 120 locals per function).

local Logic = {}

local floor = math.floor
local max = math.max
local min = math.min
local sformat = string.format

local MOD_REF = nil
local Data = nil
local getSaveFn = nil
local flushSaveFn = nil
local reconciling = false

local CURRENCY_IDS = { "black_ruble", "iron_nut", "ration_card" }

local function safeMain()
    return type(_G.main) == "table" and _G.main or nil
end

function Logic.isVietnamese()
    local m = safeMain()
    if m and type(m.setting) == "table" and type(m.setting.get) == "function" then
        local ok, lang = pcall(m.setting.get, m.setting, "language")
        if ok and type(lang) == "string" and string.lower(string.sub(lang, 1, 2)) == "vi" then
            return true
        end
    end
    local s = _G.strings
    if type(s) == "table" and (s.perks == "Kỹ năng" or s.shop == "Cửa hàng") then
        return true
    end
    return false
end

function Logic.tr(enStr, viStr)
    if Logic.isVietnamese() and type(viStr) == "string" and viStr ~= "" then
        return viStr
    end
    return tostring(enStr or "")
end

local function ensureSaveStructure()
    local sd = (type(getSaveFn) == "function") and getSaveFn() or {}
    if type(sd) ~= "table" then sd = {} end
    if type(sd.earlyPointsGranted) ~= "number" then
        sd.earlyPointsGranted = 0
    end
    if type(sd.loadouts) ~= "table" then
        sd.loadouts = {}
    end
    for i = 1, 3 do
        if type(sd.loadouts[i]) ~= "table" then
            sd.loadouts[i] = {
                nameEn = "Loadout " .. string.char(64 + i),
                nameVi = "Bộ Kỹ Năng " .. string.char(64 + i),
                perks = {},
                count = 0,
                points = 0,
            }
        elseif type(sd.loadouts[i].perks) ~= "table" then
            sd.loadouts[i].perks = {}
        end
    end
    return sd
end

local function patchLevelRows(levelObj)
    if type(levelObj) ~= "table" or type(levelObj.get) ~= "function" then
        return
    end
    local m = safeMain()
    local codec = _G.math2 or (m and m.math2)
    if not Data or not codec or type(codec.numToCode2)~="function" then return end
    for lv = 2, Data.MAX_LEVEL do
        local row = levelObj:get(lv)
        if type(row) == "table" then row.pointPerk = codec.numToCode2(Data.getPointsForLevel(lv)) end
    end
    if type(levelObj.cacheClearAll) == "function" then levelObj:cacheClearAll() end
end

local function readLevelExp(selfObj, lv)
    if type(selfObj) ~= "table" then return nil end
    if type(selfObj.getLevelExp) == "function" then
        local ok, v = pcall(selfObj.getLevelExp, selfObj, lv)
        if ok and type(v) == "number" then return v end
    end
    if type(selfObj.get) == "function" then
        local okR, row = pcall(selfObj.get, selfObj, lv)
        if okR and type(row) == "table" then
            if type(row.getExp) == "function" then
                local okE, v = pcall(row.getExp, row)
                if okE and type(v) == "number" then return v end
            end
            local m = safeMain()
            local codec = _G.math2 or (m and m.math2)
            if type(codec) == "table" and type(codec.codeToNum) == "function" then
                local okC, v = pcall(codec.codeToNum, row.exp)
                if okC and type(v) == "number" then return v end
            end
        end
    end
    return nil
end

local getHeroVal

local function wrapSetLevel(origSetLevel)
    return function(selfObj, lvArg, ...)
        local lv = tonumber(lvArg)
        local cur = getHeroVal("level")
        if lv == nil or (cur <= 100 and lv <= 100) then
            return origSetLevel(selfObj, lvArg, ...)
        end
        if lv ~= lv then return end
        lv = max(1, min(Data.MAX_LEVEL, floor(lv)))
        if cur == lv then return false, "This is current level" end
        if type(selfObj.cacheClearAll) == "function" then pcall(selfObj.cacheClearAll, selfObj) end
        local exp = getHeroVal("exp")
        local m = safeMain()
        local math2Tbl = _G.math2 or (m and m.math2)
        if cur < lv then
            local expTgt = readLevelExp(selfObj, lv)
            if not expTgt then return end
            local delta = expTgt - exp
            local lvl = (m and type(m.level) == "table") and m.level or selfObj
            if type(lvl.addExp) == "function" then
                pcall(lvl.addExp, lvl, { expValue = delta, notAddQuest = true })
                return true, "Level has been set to " .. lv
            end
            return
        end
        local delta = cur - lv
        local expTgt = readLevelExp(selfObj, lv) or 7829044
        local expCur = readLevelExp(selfObj, cur)
        if not expCur then return end
        local expUpper = readLevelExp(selfObj, cur + delta)
        local frac = 0
        if type(expUpper) == "number" then
            local span = expUpper - expCur
            if span > 0 then frac = (exp - expCur) / span end
        end
        if type(math2Tbl) == "table" and type(math2Tbl.limit) == "function" then
            local okL, lim = pcall(math2Tbl.limit, math2Tbl, frac, 0, 0.99)
            if okL and type(lim) == "number" then frac = lim end
        end
        frac = max(0, min(0.99, frac))
        local newExp = floor(expTgt + (expCur - expTgt) * frac)
        if type(selfObj.editHeroValue) == "function" then
            pcall(selfObj.editHeroValue, selfObj, "exp", newExp)
            pcall(selfObj.editHeroValue, selfObj, "level", lv)
            pcall(selfObj.editHeroValue, selfObj, "levelMax", lv)
        end
        return true, "Level has been set to " .. lv
    end
end

local function wrapLevelLogic(lvlMod)
    if type(lvlMod) ~= "table" or lvlMod.__wpoLevelWrapped then
        return lvlMod
    end
    lvlMod.__wpoLevelWrapped = true

    if type(lvlMod.init) == "function" then
        local origInit = lvlMod.init
        lvlMod.init = function(selfObj, ...)
            local r = origInit(selfObj, ...)
            pcall(patchLevelRows, selfObj)
            return r
        end
    end

    if type(lvlMod.getLevelForPerks) == "function" then
        lvlMod.getLevelForPerks = function(selfObj)
            local lm = 1
            if type(selfObj.getHeroValue) == "function" then
                local ok, v = pcall(selfObj.getHeroValue, selfObj, "levelMax")
                if ok and type(v) == "number" then lm = v end
            end
            return max(lm, 2)
        end
    end

    if type(lvlMod.setLevel) == "function" and not lvlMod.__wpoSetLevelWrapped then
        lvlMod.__wpoSetLevelWrapped = true
        lvlMod.setLevel = wrapSetLevel(lvlMod.setLevel)
    end

    -- Retrofit already constructed level rows as well as future initializations.
    pcall(patchLevelRows, lvlMod)
    return lvlMod
end

local function getInventoryCount(itemId)
    local m = safeMain()
    local inv = m and m.inventory or nil
    if type(inv) ~= "table" or type(inv.getItemCount) ~= "function" then
        return 0
    end
    local ok1, q1 = pcall(inv.getItemCount, itemId)
    if ok1 and type(q1) == "number" then return max(0, floor(q1)) end
    local ok2, q2 = pcall(inv.getItemCount, inv, itemId)
    if ok2 and type(q2) == "number" then return max(0, floor(q2)) end
    return 0
end

local function getFieldBalance()
    local total = 0
    for i = 1, #CURRENCY_IDS do
        total = total + getInventoryCount(CURRENCY_IDS[i])
    end
    return total
end

local function deductInventoryItem(itemId, qty)
    if qty <= 0 then return true end
    local m = safeMain()
    local inv = m and m.inventory or nil
    if type(inv) ~= "table" then return false end
    local before = getInventoryCount(itemId)
    if before < qty then return false end

    if type(inv.spendItemInfo) == "function" then
        pcall(inv.spendItemInfo, inv, { info = { itemId, qty } })
    end
    if getInventoryCount(itemId) == before then
        local rem = before - qty
        if rem <= 0 and type(inv.removeItem) == "function" then
            pcall(inv.removeItem, inv, itemId)
        elseif rem > 0 and type(inv.setItemQuantity) == "function" then
            pcall(inv.setItemQuantity, inv, itemId, rem)
        end
        if type(inv.afterAction) == "function" then
            pcall(inv.afterAction)
        end
    end
    return getInventoryCount(itemId) <= (before - qty)
end

local function chargeFieldRubles(amount)
    if amount <= 0 then return true end
    if getFieldBalance() < amount then return false end
    local rem = amount
    for i = 1, #CURRENCY_IDS do
        if rem <= 0 then break end
        local cid = CURRENCY_IDS[i]
        local have = getInventoryCount(cid)
        if have > 0 then
            local take = min(have, rem)
            if deductInventoryItem(cid, take) then
                rem = rem - take
            end
        end
    end
    return rem <= 0
end

local function isInSettlement()
    local m = safeMain()
    if not m or type(m.baseNpc) ~= "table" then return false end
    if type(m.baseNpc.checkAccessArea) == "function" then
        local ok, res = pcall(m.baseNpc.checkAccessArea, m.baseNpc)
        if ok and res == true then return true end
    end
    return false
end

function Logic.isAtCamp()
    local m = safeMain()
    if not m then return false end
    if type(m.camp) == "table" then
        if type(m.camp.checkAccessArea) == "function" then
            local ok, res = pcall(m.camp.checkAccessArea, m.camp)
            if ok and res == true then return true end
        end
        if type(m.camp.isInCamp) == "function" then
            local ok, res = pcall(m.camp.isInCamp, m.camp)
            if ok and res == true then return true end
        end
    end
    if type(m.cache) == "table" and type(m.cache.get) == "function" then
        local ok, cVal = pcall(m.cache.get, m.cache, "isCamp")
        if ok and cVal == true then return true end
    end
    return false
end

function getHeroVal(name)
    local m = safeMain()
    if not m or type(m.level) ~= "table" or type(m.level.getHeroValue) ~= "function" then
        return 0
    end
    local ok, v = pcall(m.level.getHeroValue, m.level, name)
    return (ok and type(v) == "number") and v or 0
end

local function setPointPerk(newVal)
    local m = safeMain()
    if not m or type(m.level) ~= "table" or type(m.level.editHeroValue) ~= "function" then
        return false
    end
    local clamped = max(0, floor(tonumber(newVal) or 0))
    local ok = pcall(m.level.editHeroValue, m.level, "pointPerk", clamped)
    if type(m.level.cacheClearAll) == "function" then
        pcall(m.level.cacheClearAll, m.level)
    end
    return ok
end

local function refreshPerkCachesAndSave(doSave)
    local m = safeMain()
    if not m then return end
    if type(m.level) == "table" and type(m.level.cacheClearAll) == "function" then
        pcall(m.level.cacheClearAll, m.level)
    end
    if type(m.perk) == "table" and type(m.perk.updateAll) == "function" then
        pcall(m.perk.updateAll, m.perk)
    end
    if doSave and type(m.game) == "table" and type(m.game.save) == "function" then
        pcall(m.game.save, m.game)
    end
end

local function getPerkObj(id)
    local m = safeMain()
    if m and type(m.perk) == "table" and type(m.perk.get) == "function" then
        local ok, obj = pcall(m.perk.get, m.perk, id)
        if ok and type(obj) == "table" then return obj end
    end
    return nil
end

local function getPerkTable(m)
    m = m or safeMain()
    if not m or type(m.character) ~= "table" then return nil end
    local ch = m.character
    if type(ch.get) == "function" then
        local ok, pt = pcall(ch.get, ch, "perkTable")
        if ok and type(pt) == "table" then return pt end
    end
    local raw = type(ch.table) == "table" and ch.table.perkTable or nil
    if type(raw) == "table" then return raw end
    return nil
end

local function decodePerkTableRank(id)
    local m = safeMain()
    local pt = getPerkTable(m)
    if type(pt) ~= "table" then return 0 end
    local entry = pt[id]
    if type(entry) ~= "table" or entry[1] == nil then return 0 end
    local math2Tbl = _G.math2 or (m and m.math2)
    if type(math2Tbl) == "table" and type(math2Tbl.codeToNum2) == "function" then
        local ok, v = pcall(math2Tbl.codeToNum2, entry[1])
        if ok and type(v) == "number" then return max(0, floor(v)) end
    end
    return tonumber(entry[1]) or 0
end

function Logic.getPerkRank(id)
    local obj = getPerkObj(id)
    if obj and type(obj.getLevel) == "function" then
        local ok, lv = pcall(obj.getLevel, obj)
        if ok and type(lv) == "number" then
            local node = Data.NODE_BY_ID[id]
            local maxR = (node and #node.levelList) or (obj.levelList and #obj.levelList) or 1
            return max(0, floor(lv)), maxR
        end
    end
    local node = Data.NODE_BY_ID[id]
    return decodePerkTableRank(id), (node and #node.levelList) or 1
end

local function getRankOverride(id, overrides, ranks)
    if type(overrides) == "table" and overrides[id] ~= nil then
        return overrides[id]
    end
    if type(ranks) == "table" and ranks[id] ~= nil then
        return ranks[id]
    end
    local r = Logic.getPerkRank(id)
    return r
end

local function evaluatePrereqs(node, overrides, ranks)
    local list = node.prereqs
    if type(list) ~= "table" or #list == 0 then
        return true, {}
    end
    local mode = node.prereqMode or "all"
    local status = {}
    local anyOk = false
    local allOk = true
    for i = 1, #list do
        local req = list[i]
        local pNode = Data.NODE_BY_ID[req.id]
        local pName = pNode and Logic.tr(pNode.name.en, pNode.name.vi) or tostring(req.id)
        local have = getRankOverride(req.id, overrides, ranks)
        local ok = have >= (req.rank or 1)
        if ok then anyOk = true else allOk = false end
        status[#status + 1] = {
            id = req.id,
            name = pName,
            need = req.rank or 1,
            have = have,
            ok = ok,
        }
    end
    local passed = (mode == "any") and anyOk or allOk
    return passed, status
end

local function collectRankSnapshot()
    local ranks = {}
    local spent = 0
    for i = 1, #Data.NODES do
        local nd = Data.NODES[i]
        local r = Logic.getPerkRank(nd.id)
        ranks[nd.id] = r
        if r > 0 then
            spent = spent + r * (nd.cost or 1)
        end
    end
    return ranks, spent
end

function Logic.getHeroStats(spentOpt)
    local lv = getHeroVal("level")
    local lvMax = getHeroVal("levelMax")
    local avail = getHeroVal("pointPerk")
    local spent = spentOpt
    if type(spent) ~= "number" then
        spent = 0
        for i = 1, #Data.NODES do
            local nd = Data.NODES[i]
            local r = Logic.getPerkRank(nd.id)
            if r > 0 then
                spent = spent + r * (nd.cost or 1)
            end
        end
    end
    local rubles = getFieldBalance()
    local free = (lv <= 15) or isInSettlement() or Logic.isAtCamp()
    return {
        level = lv,
        levelMax = lvMax,
        availPoints = avail,
        spentPoints = spent,
        totalMaxPoints = Data.getTotalMaxPoints(),
        rubles = rubles,
        isFreeRespecZone = free,
        singleRefundRub = free and 0 or 250,
        fullRespecRub = free and 0 or 1000,
    }
end

function Logic.getTreeInvestedPoints(treeId)
    local total = 0
    for i = 1, #Data.NODES do
        local nd = Data.NODES[i]
        if nd.tree == treeId then
            local r = Logic.getPerkRank(nd.id)
            if r > 0 then
                total = total + r * (nd.cost or 1)
            end
        end
    end
    return total
end

local function findDependentChildren(targetId, simulatedRank, ranks)
    local overrides = { [targetId] = simulatedRank }
    local blockers = {}
    for i = 1, #Data.NODES do
        local other = Data.NODES[i]
        if other.id ~= targetId and type(other.prereqs) == "table" then
            local otherRank = (ranks and ranks[other.id]) or Logic.getPerkRank(other.id)
            local depends = false
            for _,req in ipairs(other.prereqs) do
                if req.id==targetId and simulatedRank<(req.rank or 1) then depends=true;break end
            end
            if depends and otherRank > 0 and evaluatePrereqs(other,nil,ranks) then
                local ok = evaluatePrereqs(other, overrides, ranks)
                if not ok then
                    blockers[#blockers + 1] = Logic.tr(other.name.en, other.name.vi)
                end
            end
        end
    end
    return blockers
end

local function getNodeDisplayWithCtx(id, ctx)
    local nd = Data.NODE_BY_ID[id]
    if not nd then return nil end

    local ranks = ctx and ctx.ranks
    local stats = (ctx and ctx.stats) or Logic.getHeroStats()
    local curRank, maxRank
    if ranks and ranks[id] ~= nil then
        curRank = ranks[id]
        maxRank = #nd.levelList
    else
        curRank, maxRank = Logic.getPerkRank(id)
    end
    local nextReq = (curRank < maxRank) and nd.levelList[curRank + 1] or nil
    local prereqOk, prereqStatus = evaluatePrereqs(nd, nil, ranks)

    local canLearn = false
    local lockReason = nil
    if curRank >= maxRank then
        lockReason = Logic.tr("Max Rank Reached", "Đã đạt cấp tối đa")
    elseif not prereqOk then
        lockReason = Logic.tr("Requires prerequisite perk(s)", "Cần mở khóa kỹ năng điều kiện")
    elseif nextReq and stats.level < nextReq then
        lockReason = sformat(Logic.tr("Requires Hero Lv.%d", "Yêu cầu Nhân vật Cấp %d"), nextReq)
    elseif stats.availPoints < nd.cost then
        lockReason = sformat(Logic.tr("Need %d Perk Point(s)", "Cần %d Điểm kỹ năng"), nd.cost)
    else
        canLearn = true
    end

    local canRefund = false
    local refundBlockReason = nil
    if curRank <= 0 then
        refundBlockReason = Logic.tr("Not learned yet", "Chưa học kỹ năng này")
    else
        local blockers = findDependentChildren(id, curRank - 1, ranks)
        if #blockers > 0 then
            refundBlockReason = Logic.tr("Required by: ", "Đang cần bởi: ") .. table.concat(blockers, ", ")
        elseif (not stats.isFreeRespecZone) and (stats.rubles < stats.singleRefundRub) then
            refundBlockReason = sformat(Logic.tr("Need %d Rubles in field", "Cần %d Rúp ngoài thực địa"), stats.singleRefundRub)
        else
            canRefund = true
        end
    end

    local sumList = Logic.isVietnamese() and nd.summary.vi or nd.summary.en
    local allRanksText = {}
    for i = 1, maxRank do
        local line = sumList[i] or sumList[#sumList] or ""
        allRanksText[i] = sformat(Logic.tr("Rank %d: %s", "Cấp %d: %s"), i, line)
    end
    local curEffectText = (curRank > 0) and (sumList[curRank] or sumList[#sumList] or "") or Logic.tr("Not learned", "Chưa học")
    local nextEffectText = (curRank < maxRank) and (sumList[curRank + 1] or "") or Logic.tr("Max rank reached", "Đã đạt tối đa")

    return {
        id = id,
        name = Logic.tr(nd.name.en, nd.name.vi),
        curRank = curRank,
        maxRank = maxRank,
        cost = nd.cost,
        tier = nd.tier,
        tree = nd.tree,
        iconPath = nd.iconPath,
        nextReqLevel = nextReq,
        canLearn = canLearn,
        lockReason = lockReason,
        canRefund = canRefund,
        refundBlockReason = refundBlockReason,
        curEffectText = curEffectText,
        nextEffectText = nextEffectText,
        allRanksText = allRanksText,
        prereqMode = nd.prereqMode or "all",
        prereqStatus = prereqStatus,
        synergyText = nd.synergyNote and Logic.tr(nd.synergyNote.en, nd.synergyNote.vi) or nil,
    }
end

function Logic.getNodeDisplay(id)
    return getNodeDisplayWithCtx(id, nil)
end

function Logic.getSnapshot()
    local ranks, spent = collectRankSnapshot()
    local stats = Logic.getHeroStats(spent)
    return {
        ranks = ranks,
        stats = stats,
        ctx = { ranks = ranks, stats = stats },
    }
end

function Logic.getNodeDisplayFromSnapshot(id, snap)
    return getNodeDisplayWithCtx(id, snap and snap.ctx or nil)
end

local function learnSingleInternal(id, skipSave)
    local nd = Data.NODE_BY_ID[id]
    if not nd then return false, Logic.tr("Unknown perk", "Không rõ kỹ năng") end
    local obj = getPerkObj(id)
    if not obj or type(obj.addLevel) ~= "function" then
        return false, Logic.tr("Perk engine not ready", "Hệ thống kỹ năng chưa sẵn sàng")
    end

    local curRank, maxRank = Logic.getPerkRank(id)
    if curRank >= maxRank then
        return false, Logic.tr("Max rank reached", "Đã đạt cấp tối đa")
    end
    local prereqOk = evaluatePrereqs(nd, nil)
    if not prereqOk then
        return false, Logic.tr("Prerequisites not met", "Chưa đủ kỹ năng điều kiện")
    end
    local heroLv = getHeroVal("level")
    local reqLv = nd.levelList[curRank + 1]
    if reqLv and heroLv < reqLv then
        return false, sformat(Logic.tr("Requires Hero Lv.%d", "Cần Nhân vật Cấp %d"), reqLv)
    end
    local avail = getHeroVal("pointPerk")
    if avail < nd.cost then
        return false, sformat(Logic.tr("Need %d Perk Point(s)", "Cần %d Điểm kỹ năng"), nd.cost)
    end

    setPointPerk(avail - nd.cost)
    -- addLevel writes the rank before refreshing stats; a persisted rank increment is the success signal.
    local beforeLv = getHeroVal("level")
    local beforeMax = getHeroVal("levelMax")
    local beforeExp = getHeroVal("exp")
    pcall(obj.addLevel, obj)
    local newRank = Logic.getPerkRank(id)
    if newRank ~= curRank + 1 then
        setPointPerk(avail)
        return false, Logic.tr("Failed to apply perk rank", "Lỗi khi tăng cấp kỹ năng")
    end
    -- Vanilla stat perks refresh character stats. Guard hero level/exp against
    -- side-effect death penalties raised on an uninitialized test character.
    if getHeroVal("level") < beforeLv or getHeroVal("exp") < beforeExp then
        local m = safeMain()
        if m and type(m.level) == "table" and type(m.level.editHeroValue) == "function" then
            pcall(m.level.editHeroValue, m.level, "exp", beforeExp)
            pcall(m.level.editHeroValue, m.level, "level", beforeLv)
            pcall(m.level.editHeroValue, m.level, "levelMax", beforeMax)
            if type(m.level.cacheClearAll) == "function" then pcall(m.level.cacheClearAll, m.level) end
        end
    end

    refreshPerkCachesAndSave(not skipSave)
    return true, sformat(Logic.tr("Learned %s (%d/%d)", "Đã học %s (%d/%d)"), Logic.tr(nd.name.en, nd.name.vi), newRank, maxRank)
end

function Logic.learnPerk(id)
    return learnSingleInternal(id, false)
end

local function cancelOneRankSafe(id)
    local obj = getPerkObj(id)
    local before = Logic.getPerkRank(id)
    if obj and type(obj.cancelLevel) == "function" then
        pcall(obj.cancelLevel, obj)
    end
    local after = Logic.getPerkRank(id)
    if after >= before then
        local m = safeMain()
        local pt = getPerkTable(m)
        if type(pt) == "table" and pt[id] ~= nil then
            local nextLv = max(0, before - 1)
            if nextLv <= 0 then
                pt[id] = nil
            else
                local math2Tbl = _G.math2 or (m and m.math2)
                if type(math2Tbl) == "table" and type(math2Tbl.numToCode2) == "function" then
                    local okE, enc = pcall(math2Tbl.numToCode2, nextLv)
                    if okE and enc then pt[id] = { enc, {} } end
                end
            end
        end
    end
end

function Logic.refundPerkRank(id)
    local nd = Data.NODE_BY_ID[id]
    if not nd then return false, Logic.tr("Unknown perk", "Không rõ kỹ năng") end
    local obj = getPerkObj(id)
    if obj and obj.notActionCancel then
        return false, Logic.tr("Cannot refund seasonal perk", "Không thể hoàn trả kỹ năng sự kiện")
    end
    local curRank = Logic.getPerkRank(id)
    if curRank <= 0 then
        return false, Logic.tr("Not learned", "Chưa học kỹ năng này")
    end
    local blockers = findDependentChildren(id, curRank - 1)
    if #blockers > 0 then
        return false, Logic.tr("Required by: ", "Đang cần bởi: ") .. table.concat(blockers, ", ")
    end

    local stats = Logic.getHeroStats()
    if not stats.isFreeRespecZone then
        if not chargeFieldRubles(stats.singleRefundRub) then
            return false, sformat(Logic.tr("Need %d Rubles in field", "Cần %d Rúp ngoài thực địa"), stats.singleRefundRub)
        end
    end

    local avail = getHeroVal("pointPerk")
    cancelOneRankSafe(id)
    setPointPerk(avail + nd.cost)
    refreshPerkCachesAndSave(true)
    return true, sformat(Logic.tr("Refunded %s (+%d PT)", "Đã hoàn %s (+%d điểm)"), Logic.tr(nd.name.en, nd.name.vi), nd.cost)
end

function Logic.respecTree(treeIdOrNil)
    local targets = {}
    local refundSum = 0
    local ownedSet = {}
    for i = 1, #Data.NODES do
        local nd = Data.NODES[i]
        if (treeIdOrNil == nil) or (nd.tree == treeIdOrNil) then
            local r = Logic.getPerkRank(nd.id)
            if r > 0 then
                targets[#targets + 1] = { node = nd, rank = r }
                refundSum = refundSum + r * (nd.cost or 1)
                ownedSet[nd.id] = true
            end
        end
    end
    if #targets == 0 then
        return false, Logic.tr("No perks to respec", "Chưa có kỹ năng nào để tẩy")
    end

    if treeIdOrNil ~= nil then
        for i = 1, #Data.NODES do
            local other = Data.NODES[i]
            if other.tree ~= treeIdOrNil and type(other.prereqs) == "table" and Logic.getPerkRank(other.id) > 0 then
                for j = 1, #other.prereqs do
                    if ownedSet[other.prereqs[j].id] then
                        return false, Logic.tr("Needed by cross-tree perk: ", "Đang được nhánh khác sử dụng: ") .. Logic.tr(other.name.en, other.name.vi)
                    end
                end
            end
        end
    end

    local stats = Logic.getHeroStats()
    if not stats.isFreeRespecZone then
        if not chargeFieldRubles(stats.fullRespecRub) then
            return false, sformat(Logic.tr("Need %d Rubles in field", "Cần %d Rúp ngoài thực địa"), stats.fullRespecRub)
        end
    end

    for i = #targets, 1, -1 do
        local t = targets[i]
        for _ = 1, t.rank do
            cancelOneRankSafe(t.node.id)
        end
    end

    local avail = getHeroVal("pointPerk")
    setPointPerk(avail + refundSum)
    refreshPerkCachesAndSave(true)
    return true, sformat(Logic.tr("Respec complete (+%d PT)", "Đã tẩy điểm (+%d điểm)"), refundSum)
end

function Logic.getLoadouts()
    local sd = ensureSaveStructure()
    local out = {}
    for i = 1, 3 do
        local slot = sd.loadouts[i]
        out[i] = {
            index = i,
            name = Logic.tr(slot.nameEn or ("Loadout " .. string.char(64 + i)), slot.nameVi or ("Bộ " .. string.char(64 + i))),
            count = tonumber(slot.count) or 0,
            points = tonumber(slot.points) or 0,
        }
    end
    return out
end

function Logic.saveLoadout(slotIdx)
    if slotIdx < 1 or slotIdx > 3 then return false, "Invalid slot" end
    local sd = ensureSaveStructure()
    local perks = {}
    local count = 0
    local points = 0
    for i = 1, #Data.NODES do
        local nd = Data.NODES[i]
        local r = Logic.getPerkRank(nd.id)
        if r > 0 then
            perks[nd.id] = r
            count = count + r
            points = points + r * (nd.cost or 1)
        end
    end
    sd.loadouts[slotIdx] = {
        nameEn = "Loadout " .. string.char(64 + slotIdx),
        nameVi = "Bộ " .. string.char(64 + slotIdx),
        perks = perks,
        count = count,
        points = points,
    }
    if type(flushSaveFn) == "function" then flushSaveFn() end
    return true, sformat(Logic.tr("Saved Loadout %s (%d pts)", "Đã lưu Bộ %s (%d điểm)"), string.char(64 + slotIdx), points)
end

function Logic.applyLoadout(slotIdx)
    if slotIdx < 1 or slotIdx > 3 then return false, "Invalid slot" end
    local sd = ensureSaveStructure()
    local slot = sd.loadouts[slotIdx]
    if type(slot) ~= "table" or type(slot.perks) ~= "table" or (tonumber(slot.count) or 0) <= 0 then
        return false, sformat(Logic.tr("Loadout %s is empty", "Bộ %s đang trống"), string.char(64 + slotIdx))
    end

    local statsBefore = Logic.getHeroStats()
    if statsBefore.spentPoints > 0 then
        local okR, msgR = Logic.respecTree(nil)
        if not okR then return false, msgR end
    end

    local applied = 0
    local skipped = 0
    -- A radial fork can require a rank in another spoke's earlier column.
    -- Use the authored DAG order, not array order or the medal's tier.
    local order={}
    for _,n in ipairs(Data.NODES) do order[#order+1]=n end
    table.sort(order,function(a,b)
        local ca,cb=Data.GRAPH.byId[a.id].col,Data.GRAPH.byId[b.id].col
        if ca==cb then return a.id<b.id end
        return ca<cb
    end)
    for _,nd in ipairs(order) do
        local want=min(#nd.levelList,max(0,floor(tonumber(slot.perks[nd.id]) or 0)))
        for k=1,want do
            if learnSingleInternal(nd.id,true) then
                applied=applied+1
            else
                skipped=skipped+(want-k+1)
                break
            end
        end
    end

    refreshPerkCachesAndSave(true)
    return true, sformat(Logic.tr("Applied Loadout %s (%d ranks, %d skipped)", "Đã nạp Bộ %s (%d bậc, bỏ qua %d)"), string.char(64 + slotIdx), applied, skipped)
end

function Logic.reconcileSave()
    if reconciling then return false, "reconciling" end
    local m = safeMain()
    if not m or type(m.character) ~= "table" or type(m.character.table) ~= "table" then
        return false, "no_character"
    end
    reconciling = true

    local changed = false
    local refundPts = 0

    -- Clamp above-cap legacy ranks and refund only successfully removed ranks.
    for i = 1, #Data.NODES do
        local nd = Data.NODES[i]
        local cur = Logic.getPerkRank(nd.id)
        local maxR = #nd.levelList
        if cur > maxR then
            local excess = cur - maxR
            for _ = 1, excess do
                cancelOneRankSafe(nd.id)
            end
            local removed=max(0,cur-Logic.getPerkRank(nd.id))
            refundPts = refundPts + removed * (nd.cost or 1)
            changed = changed or removed>0
        end
    end

    if refundPts > 0 then
        setPointPerk(getHeroVal("pointPerk") + refundPts)
    end

    -- Grant only a proven shortfall, bounded by unclaimed bonus over the vanilla curve.
    local sd = ensureSaveStructure()
    local lvMax = min(Data.MAX_LEVEL, max(getHeroVal("levelMax"), getHeroVal("level")))
    local avail = getHeroVal("pointPerk")
    local spentAll = nil
    if m and type(m.level) == "table" and type(m.level.getPointPerkSpendAll) == "function" then
        local okS, sVal = pcall(m.level.getPointPerkSpendAll, m.level)
        if okS and type(sVal) == "number" then spentAll = sVal end
    end
    if spentAll == nil then spentAll = Logic.getHeroStats().spentPoints end
    local expectedTotal = Data.getCumulativePointsForLevel(lvMax)
    local vanillaEarned = max(0, min(lvMax, 100) - 9)
    local currentTotal = avail + spentAll
    local maxEarly = max(0, expectedTotal - vanillaEarned)
    local alreadyGranted = max(0, tonumber(sd.earlyPointsGranted) or 0)
    local remainingEarly = max(0, maxEarly - alreadyGranted)
    if expectedTotal > currentTotal and remainingEarly > 0 then
        local delta = min(expectedTotal - currentTotal, remainingEarly)
        if delta > 0 and setPointPerk(avail + delta) then
            sd.earlyPointsGranted = alreadyGranted + delta
            changed = true
        end
    end

    if changed then
        refreshPerkCachesAndSave(true)
        if type(flushSaveFn) == "function" then flushSaveFn() end
    end

    reconciling = false
    return changed, changed and Logic.tr("Save reconciled cleanly", "Đã đồng bộ dữ liệu kỹ năng") or "ok"
end

function Logic.prepareSafeUninstall()
    local m = safeMain()
    if not m or type(m.character) ~= "table" then
        return false, Logic.tr("No active save loaded", "Chưa tải file lưu nào")
    end

    local pt = getPerkTable(m)
    local customIds = {}
    local seen = {}
    for i = 1, #Data.NODES do
        local nd = Data.NODES[i]
        if nd.isCustom then
            customIds[#customIds + 1] = nd.id
            seen[nd.id] = true
        end
    end
    if type(pt) == "table" then
        for k in pairs(pt) do
            if type(k) == "string" and string.sub(k, 1, 4) == "wpo_" and not seen[k] then
                customIds[#customIds + 1] = k
                seen[k] = true
            end
        end
    end

    local refundSum = 0
    for i = 1, #customIds do
        local cid = customIds[i]
        local r = Logic.getPerkRank(cid)
        local nd = Data.NODE_BY_ID[cid]
        local cost = (nd and nd.cost) or 1
        if r > 0 then
            for _ = 1, r do
                cancelOneRankSafe(cid)
            end
            refundSum = refundSum + r * cost
        end
        if type(pt) == "table" then
            pt[cid] = nil
        end
    end

    local sd = ensureSaveStructure()
    local avail = getHeroVal("pointPerk") + refundSum
    local early = max(0, tonumber(sd.earlyPointsGranted) or 0)
    local deduct = min(avail, early)
    setPointPerk(avail - deduct)

    sd.earlyPointsGranted = 0
    for i = 1, 3 do
        sd.loadouts[i] = {
            nameEn = "Loadout " .. string.char(64 + i),
            nameVi = "Bộ " .. string.char(64 + i),
            perks = {},
            count = 0,
            points = 0,
        }
    end

    local curLv = getHeroVal("level")
    local curMax = getHeroVal("levelMax")
    if (curLv > 100 or curMax > 100) and type(m.level) == "table" then
        local lvlObj = m.level
        local newLv = min(100, max(1, curLv))
        local newMax = min(100, max(1, curMax))
        if type(lvlObj.editHeroValue) == "function" then
            pcall(lvlObj.editHeroValue, lvlObj, "level", newLv)
            pcall(lvlObj.editHeroValue, lvlObj, "levelMax", newMax)
            if curLv > 100 then
                local exp100 = nil
                local okRow, row = pcall(lvlObj.get, lvlObj, 100)
                if okRow and type(row) == "table" then
                    if type(row.getExp) == "function" then
                        local okE, v = pcall(row.getExp, row)
                        if okE and type(v) == "number" then exp100 = v end
                    end
                    if exp100 == nil then
                        local codec = _G.math2 or (m and m.math2)
                        if type(codec) == "table" and type(codec.codeToNum) == "function" then
                            local okC, v = pcall(codec.codeToNum, row.exp)
                            if okC and type(v) == "number" then exp100 = v end
                        end
                    end
                end
                if exp100 == nil then exp100 = 7829044 end
                pcall(lvlObj.editHeroValue, lvlObj, "exp", floor(exp100))
            end
            if type(lvlObj.cacheClearAll) == "function" then pcall(lvlObj.cacheClearAll, lvlObj) end
        end
    end

    refreshPerkCachesAndSave(true)
    if type(flushSaveFn) == "function" then flushSaveFn() end
    return true, sformat(Logic.tr("Safe Uninstall ready (%d custom points returned, 0 wpo_ IDs in save)", "An toàn gỡ mod (hoàn %d điểm, xóa sạch ID wpo_)"), refundSum)
end

function Logic.init(ModAPI, dataRef, getSave, flushSave)
    MOD_REF = ModAPI
    Data = dataRef
    getSaveFn = getSave
    flushSaveFn = flushSave

    if MOD_REF and type(MOD_REF.onModule) == "function" then
        MOD_REF.onModule("lib.level.level_logic", wrapLevelLogic)
    end
    local m = safeMain()
    if m and type(m.level) == "table" then
        wrapLevelLogic(m.level)
    end
end

function Logic.onBoot()
    local m = safeMain()
    if m and type(m.level) == "table" then
        wrapLevelLogic(m.level)
        pcall(patchLevelRows,m.level)
    end
    pcall(Logic.reconcileSave)
end

return Logic
