-- Mercenary Tactical Battle Spawning, Real Ammo/Durability Sync, Callouts & AI
-- Day R Survival 1.920.1.2+ | ModLoader v4.0 ("Forge Core") | Lua 5.1

local Battle = {}

local floor = math.floor
local ceil = math.ceil
local max = math.max
local min = math.min
local abs = math.abs
local random = math.random
local sformat = string.format

Battle.UNIT_DIRECT_ID = "merc_companion_unit"
Battle.UNIT_AI_ID     = "merc_companion_ai_unit"

local CALLOUTS = {
    spawn = {
        en = { "On your six!", "Weapons hot.", "Covering your flank!" },
        vi = { "Yểm trợ phía sau!", "Súng đã lên đạn.", "Giữ sườn cho bạn!" },
    },
    kill = {
        en = { "Target down!", "Hostile neutralized.", "Clean hit!" },
        vi = { "Hạ một tên!", "Đã tiêu diệt mục tiêu.", "Trúng phóc!" },
    },
    heal = {
        en = { "Patching wounds!", "Applying tourniquet!", "Using medkit!" },
        vi = { "Đang băng bó!", "Garô cầm máu!", "Dùng túi cứu thương!" },
    },
    lowAmmo = {
        en = { "Mag's dry!", "Out of rounds!", "Switching weapon!" },
        vi = { "Hết sạch đạn!", "Cạn băng đạn rồi!", "Đổi vũ khí phụ!" },
    },
    downed = {
        en = { "Man down — KIA!", "Contract flatlined...!", "Tell HQ I'm out...!" },
        vi = { "Đồng đội tử trận — KIA!", "Mất tín hiệu sinh tồn...!", "Báo về Công Ty...!" },
    },
}

local function pickCallout(Roster, category)
    local tbl = CALLOUTS[category]
    if not tbl then return "" end
    local arr = Roster.isVietnamese() and tbl.vi or tbl.en
    if type(arr) ~= "table" or #arr == 0 then return "" end
    return arr[random(1, #arr)]
end

local function showFloatingCallout(unitObj, text, r, g, b)
    if type(unitObj) ~= "table" or type(text) ~= "string" or text == "" then return end
    if type(display) ~= "table" or type(display.newText) ~= "function" then return end
    local tb = _G.__tacticalBattlefield
    if type(tb) == "table" and type(tb.popupCell) == "function" then
        pcall(tb.popupCell, unitObj, text, r or 0.55, g or 0.95, b or 0.52)
        return
    end
    pcall(function()
        local mainTbl = _G.main
        local b = mainTbl and mainTbl.battle
        local grp = b and b.graphic and b.graphic.getMapObj and b.graphic:getMapObj()
        local img = unitObj.getImageObj and unitObj:getImageObj()
        if not grp or not img or not img.x or not img.y then return end
        local lbl = display.newText({
            parent = grp,
            text = text,
            x = img.x,
            y = img.y - 34,
            font = native and native.systemFontBold or nil,
            fontSize = 13,
        })
        lbl:setFillColor(r or 0.55, g or 0.95, b or 0.52)
        if transition and type(transition.to) == "function" then
            transition.to(lbl, {
                time = 1150,
                y = img.y - 62,
                alpha = 0,
                onComplete = function()
                    if lbl and lbl.removeSelf then pcall(lbl.removeSelf, lbl) end
                end,
            })
        end
    end)
end

-- Registers clean runtime-only human ally templates into lib.battle.obj_list.unit_ally_list
function Battle.registerUnitTemplates(ModAPI)
    if type(ModAPI) ~= "table" or type(ModAPI.appendUniqueById) ~= "function" then return end
    ModAPI.appendUniqueById("lib.battle.obj_list.unit_ally_list", {
        {
            id = Battle.UNIT_DIRECT_ID,
            factionId = "ally",
            isAlly = true,
            isControlPlayer = true,
            isUseAp = true,
            hp = 120,
            armor = 0,
            speed = 3,
            apStart = 5,
            apRegen = 4,
            apMax = 9,
            apMove = 1,
            dodgeChance = 0.08,
            tagList = { "human_tag" },
            immunityEffect = { "charm", "ch_mb_launcher_buff", "confuse", "sheepdog_debuff" },
            resistTable = { player_heal_tag = 2 },
            iconLayer = {
                color = "player_party",
                image = "image/battle/unit_icon/player/naked.png",
            },
            weaponList = { { id = "fist" } },
        },
        {
            id = Battle.UNIT_AI_ID,
            factionId = "ally",
            isAlly = true,
            isControlPlayer = false,
            isUseAp = true,
            hp = 120,
            armor = 0,
            speed = 3,
            apStart = 5,
            apRegen = 4,
            apMax = 9,
            apMove = 1,
            dodgeChance = 0.08,
            tagList = { "human_tag" },
            immunityEffect = { "charm", "ch_mb_launcher_buff", "confuse", "sheepdog_debuff" },
            resistTable = { player_heal_tag = 2 },
            iconLayer = {
                color = "player_party",
                image = "image/battle/unit_icon/player/naked.png",
            },
            weaponList = { { id = "fist" } },
        },
    })
end

-- Active battle session state (kept purely in RAM during battle)
Battle.session = {
    active = false,
    synced = false,
    unitsByUid = {},
    casingsEarned = {},
}

function Battle.resetSession()
    Battle.session.active = false
    Battle.session.synced = false
    Battle.session.unitsByUid = {}
    Battle.session.casingsEarned = {}
end

local function getDeployableOperators(Roster, Orders, saveTbl)
    local out = {}
    if type(saveTbl) ~= "table" or type(saveTbl.roster) ~= "table" then return out end
    local cap = (saveTbl.settings and tonumber(saveTbl.settings.maxActiveInBattle) == 2) and 2 or 1
    for i = 1, #saveTbl.roster do
        local op = saveTbl.roster[i]
        if Orders.isAvailableForBattle(op) then
            out[#out + 1] = op
            if #out >= cap then break end
        end
    end
    return out
end

function Battle.buildUnitSpec(Roster, saveTbl, op)
    local mainTbl = _G.main
    local stats = Roster.computeCombatStats(op)
    local roleSpec = Roster.ROLES[op.role] or Roster.ROLES.breacher

    local partyColor = { 0.45, 0.92, 0.38 }
    if type(mainTbl) == "table" and type(mainTbl.color) == "table" and type(mainTbl.color.getValue) == "function" then
        local okC, c = pcall(mainTbl.color.getValue, mainTbl.color, "player_party")
        if okC and type(c) == "table" then partyColor = c end
    end

    local iconPath = Roster.resolveOperatorPortrait(op)
    local isDirect = (op.controlMode ~= "ai")

    local weaponList = {}
    local slotMap = {}
    local maxSlots = Roster.maxWeaponSlots()
    local bwRegistry = mainTbl and mainTbl.battle and mainTbl.battle.weapon

    for s = 1, maxSlots do
        local ws = op.weaponSlots[s]
        if type(ws) == "table" and type(ws.id) == "string" and (tonumber(ws.dep) or 0) < 100 then
            local itemObj = Roster.resolveItemObj(ws.id)
            local bwId = (type(itemObj) == "table" and (itemObj.weaponId or itemObj.id)) or ws.id
            if type(bwRegistry) == "table" and type(bwRegistry.get) == "function" then
                local okW, bwObj = pcall(bwRegistry.get, bwRegistry, bwId)
                if okW and type(bwObj) == "table" and bwObj.id then
                    local entry = {
                        id = bwObj.id,
                        notAllyMultDamage = true,
                        _mercSlot = s,
                        _mercItemId = ws.id,
                    }
                    if bwObj.isSummon or bwObj.isEffect then
                        entry.maxUse = 3
                        entry.cooldown = 3
                    elseif bwObj.isTargetExplosion then
                        entry.cooldown = 1
                    end
                    weaponList[#weaponList + 1] = entry
                    slotMap[bwObj.id] = { slot = s, itemId = ws.id, slotRef = ws }
                end
            end
        end
    end
    weaponList[#weaponList + 1] = { id = "fist", notAllyMultDamage = true }

    return {
        id = isDirect and Battle.UNIT_DIRECT_ID or Battle.UNIT_AI_ID,
        name = tostring(op.callsign or "Merc"),
        factionId = "ally",
        isAlly = true,
        isControlPlayer = isDirect,
        isUseAp = true,
        initiative = 9,
        hp = max(1, stats.hp),
        hpMax = max(1, stats.hpMax),
        armor = max(0, stats.armor),
        armorMax = max(0, stats.armorMax),
        speed = stats.speed,
        apStart = stats.apStart,
        apRegen = stats.apRegen,
        apMax = stats.apMax,
        apMove = 1,
        dodgeChance = stats.dodgeChance,
        iconLayer = {
            image = iconPath,
            color = "player_party",
        },
        weaponList = weaponList,
        _isMercCompanion = true,
        _mercUid = op.uid,
        _mercRole = op.role,
        _mercStats = stats,
        _mercSlotMap = slotMap,
        _mercArmorStart = stats.armor,
    }
end

local function attachMercMetadataToUnit(unitObj, spec, op)
    if type(unitObj) ~= "table" or type(spec) ~= "table" then return end
    unitObj._isMercCompanion = true
    unitObj._mercUid = op.uid
    unitObj._mercOp = op
    unitObj._mercRole = op.role
    unitObj._mercStats = spec._mercStats
    unitObj._mercSlotMap = spec._mercSlotMap
    unitObj._mercArmorStart = spec._mercArmorStart
    unitObj._mercBattleKills = 0
    unitObj.isControlPlayer = spec.isControlPlayer
    unitObj.isUseAp = true
    unitObj.name = spec.name

    if type(unitObj.getWeaponList) == "function" then
        local okWL, wl = pcall(unitObj.getWeaponList, unitObj, { isAll = true })
        if not okWL or type(wl) ~= "table" then
            okWL, wl = pcall(unitObj.getWeaponList, unitObj, {})
        end
        if okWL and type(wl) == "table" then
            for i = 1, #wl do
                local w = wl[i]
                if type(w) == "table" then
                    w._mercUnit = unitObj
                    local wid = w.objId or w.id
                    local mapped = spec._mercSlotMap and spec._mercSlotMap[wid]
                    if mapped then
                        w._mercItemId = mapped.itemId
                        w._mercSlotRef = mapped.slotRef
                    end
                end
            end
        end
    end
    Battle.session.unitsByUid[op.uid] = unitObj
end

-- Resolves ammo requirement { ammoId, roundsPerShot } for a Mercenary's weapon instance
local function getMercWeaponAmmoReq(Roster, weaponObj)
    if type(weaponObj) ~= "table" then return nil, 0, nil end
    local itemId = weaponObj._mercItemId or weaponObj.objId or weaponObj.id
    if not itemId or itemId == "fist" then return nil, 0, nil end
    local itemObj = Roster.resolveItemObj(itemId)
    if type(itemObj) ~= "table" then return nil, 0, nil end
    if type(itemObj.ammo) == "table" and type(itemObj.ammo[1]) == "string" then
        local ammoId = itemObj.ammo[1]
        local perShot = max(1, floor(tonumber(itemObj.ammo[2]) or 1))
        return ammoId, perShot, itemObj
    end
    return nil, 0, itemObj
end

local function hasMercAmmo(Roster, saveTbl, op, ammoId, perShot)
    if not ammoId or perShot <= 0 then return true end
    if Roster.getAmmoCountInPouch(op, ammoId) >= perShot then
        return true
    end
    if type(saveTbl) == "table" and type(saveTbl.settings) == "table" and saveTbl.settings.shareHeroAmmoFallback == true then
        if Roster.getInventoryCount(ammoId) >= perShot then
            return true
        end
    end
    return false
end

local function spendMercShotAndWear(Roster, saveTbl, unitObj, weaponObj)
    if type(unitObj) ~= "table" or not unitObj._isMercCompanion or type(weaponObj) ~= "table" then return end
    local op = unitObj._mercOp
    if type(op) ~= "table" then return end

    -- Dedup per attack turn pulse so multi-target shotgun/burst animations only deduct once per trigger pull
    local nowClock = os.clock()
    if weaponObj._lastMercSpendClock and (nowClock - weaponObj._lastMercSpendClock) < 0.04 then
        return
    end
    weaponObj._lastMercSpendClock = nowClock

    local ammoId, perShot, itemObj = getMercWeaponAmmoReq(Roster, weaponObj)
    if ammoId and perShot > 0 then
        local paid = Roster.consumeAmmoFromPouch(op, ammoId, perShot)
        if not paid and saveTbl and saveTbl.settings and saveTbl.settings.shareHeroAmmoFallback == true then
            Roster.deductHeroItem(ammoId, perShot)
        end
        if not hasMercAmmo(Roster, saveTbl, op, ammoId, perShot) then
            weaponObj.isEmpty = true
            if saveTbl and saveTbl.settings and saveTbl.settings.calloutBubbles then
                showFloatingCallout(unitObj, pickCallout(Roster, "lowAmmo"), 1.0, 0.72, 0.24)
            end
        end
    end

    -- Apply realistic firearm durability wear & roll spent brass casings
    local slotRef = weaponObj._mercSlotRef
    if type(slotRef) == "table" and type(itemObj) == "table" then
        local usedEv = type(itemObj.events) == "table" and itemObj.events.usedInBattle or nil
        local rawDep = (type(usedEv) == "table" and tonumber(usedEv.depreciation)) or 1
        local durMax = max(1, tonumber(itemObj.durabilityMax) or 100)
        local deltaPct = (rawDep / durMax) * 100.0
        slotRef.dep = min(100, (tonumber(slotRef.dep) or 0) + deltaPct)
        if slotRef.dep >= 100 then
            weaponObj.isBroken = true
        end

        if type(usedEv) == "table" and type(usedEv.give) == "table" then
            for i = 1, #usedEv.give do
                local g = usedEv.give[i]
                if type(g) == "table" and type(g[1]) == "string" then
                    local shellId = g[1]
                    local qSpec = g[2]
                    local count = 0
                    if type(qSpec) == "number" then
                        count = floor(qSpec)
                    elseif type(qSpec) == "table" then
                        local lo = floor(tonumber(qSpec[1]) or 0)
                        local hi = floor(tonumber(qSpec[2]) or lo)
                        count = (hi >= lo) and random(lo, hi) or lo
                    end
                    if count > 0 then
                        unitObj._mercCasings = unitObj._mercCasings or {}
                        unitObj._mercCasings[shellId] = (unitObj._mercCasings[shellId] or 0) + count
                    end
                end
            end
        end
    end
end

-- Syncs PMC HP, Armor wear, XP, Kills, Surviving Casings, and Permanent KIA + Company Fine after battle
function Battle.syncPostBattle(Roster, saveTbl, outcome)
    if not Battle.session.active or Battle.session.synced then return end
    Battle.session.synced = true
    if type(saveTbl) ~= "table" then
        Battle.resetSession()
        return
    end

    local mainTbl = _G.main
    local ut = (type(mainTbl) == "table" and mainTbl.battle and type(mainTbl.battle.get) == "function")
        and select(2, pcall(mainTbl.battle.get, mainTbl.battle, "unitTable")) or nil
    local utHasEntries = (type(ut) == "table" and next(ut) ~= nil)

    local toRemoveIndices = {}
    local lastKiaSummary = nil

    for idx = 1, #saveTbl.roster do
        local op = saveTbl.roster[idx]
        local u = Battle.session.unitsByUid[op.uid]
        if type(u) == "table" then
            op.battles = (tonumber(op.battles) or 0) + 1
            op.ration = max(0, (tonumber(op.ration) or 80) - 6)

            -- Sync armor battle damage into armorSlot.dep
            if type(op.armorSlot) == "table" and type(op.armorSlot.id) == "string" then
                local aObj = Roster.resolveItemObj(op.armorSlot.id)
                local rawMax = (type(aObj) == "table" and tonumber(aObj.armor)) or 0
                local startA = tonumber(u._mercArmorStart) or 0
                local endA = max(0, tonumber(u.armor) or 0)
                local lostA = max(0, startA - endA)
                if rawMax > 0 and lostA > 0 then
                    local lostPct = min(35, (lostA / rawMax) * 100.0)
                    op.armorSlot.dep = min(100, (tonumber(op.armorSlot.dep) or 0) + lostPct)
                end
            end

            local purgedDeadFromTable = (utHasEntries and u.id ~= nil and ut[u.id] == nil)
            local died = (u._mercWasKilled == true)
                or (u.isDead == true)
                or ((tonumber(u.hp) or 0) <= 0)
                or (outcome == "lose")
                or purgedDeadFromTable

            if died then
                -- Corporate PMC KIA: 0% gear recovery (cannot loot dead companion) + Large Company Casualty Fine
                lastKiaSummary = Roster.recordOperatorKia(saveTbl, op)
                toRemoveIndices[#toRemoveIndices + 1] = idx
            else
                -- Only surviving PMCs bring back their recovered spent brass casings
                if type(u._mercCasings) == "table" then
                    for shellId, cnt in pairs(u._mercCasings) do
                        if cnt > 0 then
                            Roster.grantHeroItem(shellId, cnt, 0)
                        end
                    end
                end

                local endHp = max(1, floor(tonumber(u.hp) or op.hp or 1))
                -- Corpsman post-battle Field Triage passive
                if op.role == "corpsman" then
                    local triage = (op.level >= 5) and 20 or 15
                    endHp = min(Roster.computeMaxHp(op), endHp + triage)
                end
                op.hpMax = Roster.computeMaxHp(op)
                op.hp = min(op.hpMax, endHp)
                if op.hp <= max(15, floor(op.hpMax * 0.20)) then
                    op.isWounded = true
                    saveTbl.lastToast = sformat(
                        Roster.tr("%s survived critically wounded (%d/%d HP)! Patch up before next battle.",
                                  "%s sống sót trong tình trạng trọng thương (%d/%d Máu)! Hãy băng bó ngay."),
                        op.callsign, op.hp, op.hpMax)
                end
                local xpGain = (outcome == "win") and (45 + (u._mercBattleKills or 0) * 25) or 15
                Roster.awardOperatorXp(op, xpGain, u._mercBattleKills or 0)
            end
        end
    end

    for i = #toRemoveIndices, 1, -1 do
        table.remove(saveTbl.roster, toRemoveIndices[i])
    end
    if saveTbl.selectedIdx > max(1, #saveTbl.roster) then
        saveTbl.selectedIdx = max(1, #saveTbl.roster)
    end

    if lastKiaSummary then
        local fineCur, fineAmt, fineCaps = Roster.getPayableFineQuote(saveTbl, Roster.detectCurrentSettlement(saveTbl))
        saveTbl.lastToast = sformat(
            Roster.tr("%s KIA! All carried gear lost (%d stacks). Pay Company Fine (%d %s or %d Caps) to hire again.",
                      "%s TỬ TRẬN! Mất toàn bộ trang bị (%d món). Phải nộp Phạt Công Ty (%d %s hoặc %d Nắp Chai) để thuê PMC mới."),
            lastKiaSummary.callsign,
            lastKiaSummary.lostStacks or 0,
            fineAmt,
            Roster.resolveItemName(fineCur),
            fineCaps)
    end

    Battle.resetSession()
end

-- Autonomous Tactical AI self-triage at turn start when HP <= 45%
local function tryAiSelfTriage(Roster, saveTbl, unitObj)
    if type(unitObj) ~= "table" or not unitObj._isMercCompanion or unitObj.isControlPlayer then return end
    if unitObj.isDead or unitObj.isStun or unitObj.isSkipTurn then return end
    local curHp = tonumber(unitObj.hp) or 0
    local maxHp = max(1, tonumber(unitObj.hpMax) or 100)
    local curAp = tonumber(unitObj.ap) or 0
    if curHp > (maxHp * 0.45) or curAp < 2 then return end

    local op = unitObj._mercOp
    if type(op) ~= "table" or type(op.medPouch) ~= "table" then return end
    local stats = unitObj._mercStats or Roster.computeCombatStats(op)

    for i = 1, #op.medPouch do
        local row = op.medPouch[i]
        local spec = Roster.MED_HEAL_VALUES[row.id]
        if spec and row.qty > 0 then
            row.qty = row.qty - 1
            if row.qty <= 0 then table.remove(op.medPouch, i) end
            local healAmt = ceil(spec.hp * (stats.healMult or 1.0))
            unitObj.hp = min(maxHp, curHp + healAmt)
            unitObj.ap = max(0, curAp - 2)
            if saveTbl and saveTbl.settings and saveTbl.settings.calloutBubbles then
                showFloatingCallout(unitObj, sformat("%s (+%d HP)", pickCallout(Roster, "heal"), healAmt), 0.45, 1.0, 0.55)
            else
                showFloatingCallout(unitObj, sformat("+%d HP", healAmt), 0.45, 1.0, 0.55)
            end
            local mainTbl = _G.main
            if mainTbl and mainTbl.interface and type(mainTbl.interface.update) == "function" then
                pcall(mainTbl.interface.update, mainTbl.interface, "battle_ui")
            end
            return
        end
    end
end

-- ============================================================================
-- Hook Installation (weapon_method, unit_method, ally, battle_master, events)
-- ============================================================================

local function wrapMethodOnce(tbl, key, tagKey, builderFn)
    if type(tbl) ~= "table" or type(tbl[key]) ~= "function" then return end
    local guard = "_mercWrap_" .. tagKey .. "_" .. key
    if tbl[guard] then return end
    tbl[guard] = true
    tbl[key] = builderFn(tbl[key])
end

function Battle.installHooks(ModAPI, Roster, Orders, getSaveFn, saveNowFn)
    Battle.registerUnitTemplates(ModAPI)

    -- 1. Boost allyLimit dynamically so Hero's vanilla Pet + 1..2 Mercenaries never truncate each other
    if type(ModAPI) == "table" and type(ModAPI.overrideFormula) == "function" then
        ModAPI.overrideFormula("allyLimit", function(origVal)
            local base = tonumber(origVal) or 1
            local saveTbl = getSaveFn()
            local ops = getDeployableOperators(Roster, Orders, saveTbl)
            return base + #ops
        end)
    end

    -- 2. Weapon method hooks: real ammo check, range/crit/damage role bonuses, and ammo/wear deduction
    local function patchWeaponMethods(wm)
        if type(wm) ~= "table" then return end

        wrapMethodOnce(wm, "checkAmmo", "merc", function(origCheckAmmo)
            return function(self, params, ...)
                local attacker = (type(params) == "table" and params.unit1) or self.unit
                if type(attacker) == "table" and attacker._isMercCompanion and attacker._mercOp then
                    local slotRef = self._mercSlotRef
                    if type(slotRef) == "table" and (tonumber(slotRef.dep) or 0) >= 100 then
                        self.isBroken = true
                        return false
                    end
                    local ammoId, perShot = getMercWeaponAmmoReq(Roster, self)
                    local ok = hasMercAmmo(Roster, getSaveFn(), attacker._mercOp, ammoId, perShot)
                    self.isEmpty = not ok
                    return ok
                end
                return origCheckAmmo(self, params, ...)
            end
        end)

        wrapMethodOnce(wm, "checkUse", "merc", function(origCheckUse)
            return function(self, params, ...)
                local attacker = (type(params) == "table" and params.unit1) or self.unit
                if type(attacker) == "table" and attacker._isMercCompanion and attacker._mercOp then
                    local slotRef = self._mercSlotRef
                    if type(slotRef) == "table" and (tonumber(slotRef.dep) or 0) >= 100 then
                        self.isBroken = true
                        return false
                    end
                    local ammoId, perShot = getMercWeaponAmmoReq(Roster, self)
                    if not hasMercAmmo(Roster, getSaveFn(), attacker._mercOp, ammoId, perShot) then
                        self.isEmpty = true
                        return false
                    end
                    self.isEmpty = false
                end
                return origCheckUse(self, params, ...)
            end
        end)

        wrapMethodOnce(wm, "getRange", "merc", function(origGetRange)
            return function(self, params, ...)
                local r = tonumber(origGetRange(self, params, ...)) or tonumber(self.range) or 1
                local attacker = (type(params) == "table" and params.unit1) or self.unit
                if type(attacker) == "table" and attacker._isMercCompanion and not self.isMelee then
                    local st = attacker._mercStats
                    local bonus = st and tonumber(st.rifleRangeBonus) or 0
                    if bonus > 0 and r >= 4 then
                        r = r + bonus
                    end
                end
                return r
            end
        end)

        wrapMethodOnce(wm, "getChanceCrit", "merc", function(origCrit)
            return function(self, params, ...)
                local c = tonumber(origCrit(self, params, ...)) or 0
                local attacker = (type(params) == "table" and params.unit1) or self.unit
                if type(attacker) == "table" and attacker._isMercCompanion and attacker._mercStats then
                    c = min(1.0, c + (tonumber(attacker._mercStats.critBonus) or 0))
                end
                return c
            end
        end)

        wrapMethodOnce(wm, "getDamage", "merc", function(origDmg)
            return function(self, params, ...)
                local d1, d2 = origDmg(self, params, ...)
                local attacker = (type(params) == "table" and params.unit1) or self.unit
                if type(attacker) == "table" and attacker._isMercCompanion and attacker._mercStats then
                    local st = attacker._mercStats
                    local mult = 1.0
                    if (st.cqbMult or 0) > 0 then
                        local e1 = type(params) == "table" and params.enemy1 or nil
                        local dist = (e1 and attacker.x and e1.x) and (abs(attacker.x - e1.x) + abs(attacker.y - e1.y)) or 99
                        if self.isMelee or dist <= 3 or (tonumber(self.range) or 5) <= 4 then
                            mult = mult + st.cqbMult
                        end
                    end
                    if (st.armorDmgMult or 0) > 0 then
                        local e1 = type(params) == "table" and params.enemy1 or nil
                        if e1 and (tonumber(e1.armor) or 0) > 0 then
                            mult = mult + st.armorDmgMult
                        end
                    end
                    if mult ~= 1.0 then
                        if type(d1) == "table" then
                            return { floor((tonumber(d1[1]) or 0) * mult), ceil((tonumber(d1[2]) or d1[1] or 0) * mult) }
                        elseif type(d1) == "number" then
                            if type(d2) == "number" then
                                return floor(d1 * mult), ceil(d2 * mult)
                            end
                            return floor(d1 * mult), d2
                        end
                    end
                end
                return d1, d2
            end
        end)

        wrapMethodOnce(wm, "afterUseEvent", "merc", function(origAfterUse)
            return function(self, params, ...)
                local attacker = (type(params) == "table" and params.unit1) or self.unit
                if type(attacker) == "table" and attacker._isMercCompanion then
                    spendMercShotAndWear(Roster, getSaveFn(), attacker, self)
                end
                return origAfterUse(self, params, ...)
            end
        end)

        -- Tactical AI target scoring for AI-mode Mercenary
        wrapMethodOnce(wm, "calculateAttackDataPriority", "merc", function(origPrio)
            return function(self, params, ...)
                local res = origPrio(self, params, ...)
                local attacker = (type(params) == "table" and params.unit1) or self.unit
                if type(attacker) == "table" and attacker._isMercCompanion and not attacker.isControlPlayer
                    and type(params) == "table" and type(params.attackData) == "table" then
                    local e1 = params.enemy1
                    if type(e1) == "table" then
                        -- Prefer finishing wounded hostiles; avoid blasting allies with AoE
                        if (tonumber(e1.hp) or 100) <= 45 then
                            params.attackData.priority = (tonumber(params.attackData.priority) or 0) + 35
                        end
                        if self.isTargetExplosion and attacker.x and e1.x then
                            local d = abs(attacker.x - e1.x) + abs(attacker.y - e1.y)
                            if d <= 2 then
                                params.attackData.priority = (tonumber(params.attackData.priority) or 0) - 200
                            end
                        end
                    end
                end
                return res
            end
        end)
    end

    -- 3. Unit method hooks: AI cover positioning & reliable KIA flag capture
    local function patchUnitMethods(um)
        if type(um) ~= "table" then return end
        for _, deathFn in ipairs({ "kill", "dead", "die" }) do
            wrapMethodOnce(um, deathFn, "merc", function(origDeath)
                return function(self, ...)
                    if type(self) == "table" and self._isMercCompanion then
                        self._mercWasKilled = true
                        if self._mercOp then self._mercOp._isKia = true end
                    end
                    return origDeath(self, ...)
                end
            end)
        end
        wrapMethodOnce(um, "calculateMoveDataPriority", "merc", function(origMovePrio)
            return function(self, params, ...)
                local res = origMovePrio(self, params, ...)
                if type(self) == "table" and self._isMercCompanion and not self.isControlPlayer
                    and type(params) == "table" and type(params.moveData) == "table" and type(params.cell2) == "table" then
                    local c2 = params.cell2
                    local mainTbl = _G.main
                    local map = mainTbl and mainTbl.battle and mainTbl.battle:get("map")
                    if map and type(map.cell) == "table" and c2.x and c2.y then
                        -- Reward standing adjacent to cover obstacles
                        local adjCover = 0
                        local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
                        for i = 1, 4 do
                            local col = map.cell[c2.x + dirs[i][1]]
                            local nb = col and col[c2.y + dirs[i][2]]
                            if type(nb) == "table" and (nb.isBarrier or nb.isCover) then
                                adjCover = adjCover + 1
                            end
                        end
                        if adjCover > 0 then
                            params.moveData.priority = (tonumber(params.moveData.priority) or 0) + (adjCover * 18)
                        end
                    end
                end
                return res
            end
        end)
    end

    -- 4. Runtime hook attachment on main.ally, main.battle, unit_logic, weapon_method
    local function tryAttachRuntimeHooks()
        local mainTbl = _G.main
        if type(mainTbl) ~= "table" then return end

        local wm = package.loaded["lib.battle.method.weapon_method"]
            or (mainTbl.battle and mainTbl.battle.weapon and mainTbl.battle.weapon.defaultMethod)
        if type(wm) == "table" then patchWeaponMethods(wm) end

        local um = package.loaded["lib.battle.method.unit_method"]
            or (mainTbl.battle and mainTbl.battle.unit and mainTbl.battle.unit.defaultMethod)
        if type(um) == "table" then patchUnitMethods(um) end

        -- Wrap main.battle.unit:newObj so metadata attaches the instant our spec is instantiated
        if mainTbl.battle and type(mainTbl.battle.unit) == "table" then
            wrapMethodOnce(mainTbl.battle.unit, "newObj", "merc", function(origNewObj)
                return function(self, unitSpec, ...)
                    local uo = origNewObj(self, unitSpec, ...)
                    if type(unitSpec) == "table" and unitSpec._isMercCompanion and unitSpec._mercUid then
                        local saveTbl = getSaveFn()
                        local matchedOp = nil
                        if type(saveTbl) == "table" and type(saveTbl.roster) == "table" then
                            for i = 1, #saveTbl.roster do
                                if saveTbl.roster[i].uid == unitSpec._mercUid then
                                    matchedOp = saveTbl.roster[i]
                                    break
                                end
                            end
                        end
                        if matchedOp and type(uo) == "table" then
                            attachMercMetadataToUnit(uo, unitSpec, matchedOp)
                            if type(uo.weaponList) == "table" then
                                for wi = 1, #uo.weaponList do
                                    local w = uo.weaponList[wi]
                                    local mt = type(w) == "table" and getmetatable(w)
                                    if type(mt) == "table" and type(mt.__index) == "table" then
                                        patchWeaponMethods(mt.__index)
                                    end
                                end
                            end
                        end
                    end
                    return uo
                end
            end)
        end

        -- Spawn deployable Mercenaries right before main.battle.graphic:create builds battle sprites
        if type(mainTbl.battle) == "table" then
            local function findFreeAllyCell(battleObj, heroUnit)
                local map = type(battleObj.get) == "function" and select(2, pcall(battleObj.get, battleObj, "map")) or battleObj.map
                if type(map) ~= "table" or type(map.cell) ~= "table" or type(map.cell[1]) ~= "table" then return nil end
                local W, H = #map.cell, #map.cell[1]
                local hx = (type(heroUnit) == "table" and tonumber(heroUnit.x)) or 1
                local hy = (type(heroUnit) == "table" and tonumber(heroUnit.y)) or ceil(H * 0.5)
                local bestCell, bestScore = nil, 999999
                for x = 1, W do
                    for y = 1, H do
                        local cell = map.cell[x] and map.cell[x][y]
                        if type(cell) == "table" and not cell.unitId and not cell.isImpassable then
                            local okM, mv = true, true
                            if type(cell.isMove) == "function" then
                                okM, mv = pcall(cell.isMove, cell)
                            end
                            if okM and mv ~= false then
                                local dist = abs(x - hx) * 1.4 + abs(y - hy)
                                if dist > 0 and dist < bestScore then
                                    bestScore = dist
                                    bestCell = cell
                                end
                            end
                        end
                    end
                end
                return bestCell
            end

            local function spawnDeployableMercsIntoBattle(battleObj)
                Battle.resetSession()
                if type(battleObj) ~= "table" then return end
                local bOpts = type(battleObj.get) == "function" and select(2, pcall(battleObj.get, battleObj, "battleOptions")) or nil
                local isRog = type(battleObj.get) == "function" and select(2, pcall(battleObj.get, battleObj, "isRoguelikeBattle")) or false
                if isRog or (type(bOpts) == "table" and (bOpts.isOnlyPets or bOpts.notHeroInBattle)) then
                    return
                end
                local ut = type(battleObj.get) == "function" and select(2, pcall(battleObj.get, battleObj, "unitTable")) or nil
                if type(ut) ~= "table" or type(battleObj.unit) ~= "table" or type(battleObj.unit.newObj) ~= "function" then
                    return
                end

                local heroUnit = type(battleObj.getHeroObj) == "function" and select(2, pcall(battleObj.getHeroObj, battleObj)) or nil
                local saveTbl = getSaveFn()
                local ops = getDeployableOperators(Roster, Orders, saveTbl)
                local spawnedAny = false

                for i = 1, #ops do
                    local op = ops[i]
                    if not Battle.session.unitsByUid[op.uid] then
                        local cell = findFreeAllyCell(battleObj, heroUnit)
                        if cell then
                            local spec = Battle.buildUnitSpec(Roster, saveTbl, op)
                            local okU, uo = pcall(battleObj.unit.newObj, battleObj.unit, spec)
                            if okU and type(uo) == "table" and uo.id then
                                ut[uo.id] = uo
                                cell.unitId = uo.id
                                uo.x, uo.y = cell.x, cell.y
                                spawnedAny = true
                            end
                        end
                    end
                end

                if spawnedAny then
                    Battle.session.active = true
                    if type(battleObj.setOrderUnits) == "function" then
                        pcall(battleObj.setOrderUnits, battleObj)
                    end
                end
                if _G.MercenaryCompanion and _G.MercenaryCompanion.UI and _G.MercenaryCompanion.UI.refreshHudPill then
                    pcall(_G.MercenaryCompanion.UI.refreshHudPill)
                end
            end

            if type(mainTbl.battle.graphic) == "table" then
                wrapMethodOnce(mainTbl.battle.graphic, "create", "merc", function(origCreate)
                    return function(self, ...)
                        pcall(spawnDeployableMercsIntoBattle, mainTbl.battle)
                        return origCreate(self, ...)
                    end
                end)
            end

            wrapMethodOnce(mainTbl.battle, "win", "merc", function(origWin)
                return function(self, ...)
                    Battle.syncPostBattle(Roster, getSaveFn(), "win")
                    if type(saveNowFn) == "function" then pcall(saveNowFn) end
                    return origWin(self, ...)
                end
            end)

            wrapMethodOnce(mainTbl.battle, "lose", "merc", function(origLose)
                return function(self, ...)
                    Battle.syncPostBattle(Roster, getSaveFn(), "lose")
                    if type(saveNowFn) == "function" then pcall(saveNowFn) end
                    return origLose(self, ...)
                end
            end)

            wrapMethodOnce(mainTbl.battle, "afterBattle", "merc", function(origAfter)
                return function(self, ...)
                    Battle.syncPostBattle(Roster, getSaveFn(), "escape")
                    if type(saveNowFn) == "function" then pcall(saveNowFn) end
                    return origAfter(self, ...)
                end
            end)
        end
    end

    if type(ModAPI) == "table" then
        if type(ModAPI.onModule) == "function" then
            for _, modName in ipairs({
                "lib.battle.method.weapon_method",
                "lib.battle.method.unit_method",
                "lib.battle.battle_master",
                "lib.battle.graphic._graphic_master",
                "lib.ally.ally_logic",
            }) do
                ModAPI.onModule(modName, function(mod)
                    if modName == "lib.battle.method.weapon_method" then patchWeaponMethods(mod) end
                    if modName == "lib.battle.method.unit_method" then patchUnitMethods(mod) end
                    pcall(tryAttachRuntimeHooks)
                    return mod
                end)
            end
        end

        if type(ModAPI.onGameBoot) == "function" then
            ModAPI.onGameBoot(function()
                pcall(tryAttachRuntimeHooks)
            end)
        end

        if type(ModAPI.events) == "table" and type(ModAPI.events.on) == "function" then
            ModAPI.events.on("battle:init", function()
                pcall(tryAttachRuntimeHooks)
            end, { id = "merc_battle_init" })

            ModAPI.events.on("battle:round:begin", function(ev)
                local saveTbl = getSaveFn()
                local u = type(ev) == "table" and (ev.unit or ev.unit1) or nil
                if not u then
                    local b = _G.main and _G.main.battle
                    local curId = b and type(b.get) == "function" and select(2, pcall(b.get, b, "unitCurrent"))
                    local ut = b and type(b.get) == "function" and select(2, pcall(b.get, b, "unitTable"))
                    if curId and type(ut) == "table" then u = ut[curId] end
                end
                if type(u) == "table" and u._isMercCompanion then
                    if not u._mercGreeted then
                        u._mercGreeted = true
                        if saveTbl and saveTbl.settings and saveTbl.settings.calloutBubbles then
                            showFloatingCallout(u, pickCallout(Roster, "spawn"), 0.55, 0.95, 0.52)
                        end
                    end
                    tryAiSelfTriage(Roster, saveTbl, u)
                end
            end, { id = "merc_round_begin" })

            ModAPI.events.on("battle:attack:after", function(ev)
                if type(ev) ~= "table" then return end
                local attacker = ev.attacker or ev.unit1 or ev.unit
                local weapon = ev.weapon or ev.weapon1
                if type(attacker) == "table" and attacker._isMercCompanion and type(weapon) == "table" then
                    spendMercShotAndWear(Roster, getSaveFn(), attacker, weapon)
                end
            end, { id = "merc_attack_after" })

            ModAPI.events.on("battle:kill:after", function(ev)
                if type(ev) ~= "table" then return end
                local killer = ev.killer or ev.attacker or ev.unit1
                local victim = ev.victim or ev.target or ev.unit2 or ev.enemy1
                if type(killer) == "table" and killer._isMercCompanion then
                    killer._mercBattleKills = (tonumber(killer._mercBattleKills) or 0) + 1
                    local saveTbl = getSaveFn()
                    if saveTbl and saveTbl.settings and saveTbl.settings.calloutBubbles then
                        showFloatingCallout(killer, pickCallout(Roster, "kill"), 0.98, 0.86, 0.32)
                    end
                end
                if type(victim) == "table" and victim._isMercCompanion then
                    victim._mercWasKilled = true
                    if victim._mercOp then victim._mercOp._isKia = true end
                    local saveTbl = getSaveFn()
                    if saveTbl and saveTbl.settings and saveTbl.settings.calloutBubbles then
                        showFloatingCallout(victim, pickCallout(Roster, "downed"), 1.0, 0.35, 0.30)
                    end
                end
            end, { id = "merc_kill_after" })
        end
    end

    Battle.tryAttachRuntimeHooks = tryAttachRuntimeHooks
end

return Battle
