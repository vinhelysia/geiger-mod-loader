-- gs_data.lua: AKM-first 3-part / 5-combo data, stat math, audio/flash suppression, and asset registration.
-- Lua 5.1 only. No procedural 2D sticker compositing, no metatable hijacking.
local ctx = ...
ctx = ctx or {}

local D = {}

D.MOD_ID = "gunsmith_bench"
D.VERSION = "0.4.0"
D.VARIANT_SEP = "__gs_"
D.CODE_SEP = "-"

D.LIMITS = {
    attackChanceMax = 0.60,
    damageMultMin = -0.50,
    damageMultMax = 1.00,
    weightMin = 100,
    critDamageFactor = 1.5,
}

-- 3 plain Tarkov attachment parts (no per-caliber variants).
D.PARTS = {
    pbs1 = {
        code = "pbs1",
        itemId = "gsp_pbs1",
        slot = "muzzle",
        tier = 2,
        shortName = "PBS-1",
        name = "PBS-1 Suppressor",
        desc = "Steel AK baffle suppressor. Quiets shots and blocks enemy counter-attacks.",
        weight = 435,
        ignoreCounter = true,
        damageMult = -0.05,
        soundTag = "sup",
        icon = "steel",
        worth = 1200,
    },
    okp7 = {
        code = "okp7",
        itemId = "gsp_okp7",
        slot = "optic",
        tier = 1,
        shortName = "OKP-7",
        name = "OKP-7 Dovetail Reflex",
        desc = "Side-mounted Russian dovetail reflex sight for AKM & AK-74. Faster aim and sharper crits.",
        weight = 255,
        attackChance = 0.08,
        chanceCrit = 0.02,
        icon = "electronic_part",
        worth = 900,
    },
    pso1 = {
        code = "pso1",
        itemId = "gsp_pso1",
        slot = "optic",
        tier = 2,
        shortName = "PSO-1M2",
        name = "PSO-1M2 4x24 Scope",
        desc = "Side-mounted Soviet dovetail 4x24 scope for AKM & AK-74. Extends range, hit chance, and critical hits.",
        weight = 600,
        attackChance = 0.12,
        range = 1,
        chanceCrit = 0.05,
        ap = 1,
        icon = "electronic_part",
        worth = 1600,
    },
}

D.PART_CODES = { "pbs1", "okp7", "pso1" }

-- Supported rifles -> 5 exact modded combinations + 1 stock state = 6 (3! = 6).
D.WEAPONS = {
    akm = { family = "akm", muzzle = { "pbs1" }, optic = { "okp7", "pso1" } },
    akms = { family = "akm", muzzle = { "pbs1" }, optic = { "okp7", "pso1" } },
    ak47_gold = { family = "akm", muzzle = { "pbs1" }, optic = { "okp7", "pso1" } },
    ak74 = { family = "ak74", muzzle = { "pbs1" }, optic = { "okp7", "pso1" } },
    ak74_single = { family = "ak74", muzzle = { "pbs1" }, optic = { "okp7", "pso1" } },
}

D.COMBO_SUFFIXES = {
    "okp7",
    "pbs1",
    "pbs1_okp7",
    "pso1",
    "pbs1_pso1",
}

D.KNOWN_BUILD_KEYS = {
    "akm_okp7",
    "akm_pbs1",
    "akm_pbs1_okp7",
    "akm_pso1",
    "akm_pbs1_pso1",
    "ak74_okp7",
    "ak74_pbs1",
    "ak74_pbs1_okp7",
    "ak74_pso1",
    "ak74_pbs1_pso1",
}

local function copyTable(v, seen)
    if type(v) ~= "table" then
        return v
    end
    seen = seen or {}
    if seen[v] then
        return seen[v]
    end
    local out = {}
    seen[v] = out
    for k, val in pairs(v) do
        out[k] = copyTable(val, seen)
    end
    return out
end

local function round(x)
    return math.floor(x + 0.5)
end

local function clamp(x, lo, hi)
    if x < lo then return lo end
    if x > hi then return hi end
    return x
end

function D.encode(baseId, muzzleCode, opticCode)
    if type(baseId) ~= "string" or baseId == "" then
        return nil
    end
    local codes = {}
    if muzzleCode then codes[#codes + 1] = muzzleCode end
    if opticCode then codes[#codes + 1] = opticCode end
    if #codes == 0 then
        return baseId
    end
    return baseId .. D.VARIANT_SEP .. table.concat(codes, D.CODE_SEP)
end

-- Returns baseId, muzzleCode, opticCode for any supported stock or variant id; nil if unsupported.
function D.decode(itemId)
    if type(itemId) ~= "string" or itemId == "" then
        return nil
    end
    local i, j = string.find(itemId, D.VARIANT_SEP, 1, true)
    if not i then
        if D.WEAPONS[itemId] then
            return itemId, nil, nil
        end
        return nil
    end
    local baseId = string.sub(itemId, 1, i - 1)
    local spec = D.WEAPONS[baseId]
    if not spec then
        return nil
    end
    local rest = string.sub(itemId, j + 1)
    if rest == "" then
        return nil
    end
    local muzzleCode, opticCode = nil, nil
    for partCode in string.gmatch(rest, "[^%-]+") do
        local part = D.PARTS[partCode]
        if not part then
            return nil
        end
        if part.slot == "muzzle" then
            if muzzleCode then return nil end
            muzzleCode = partCode
        elseif part.slot == "optic" then
            if opticCode then return nil end
            opticCode = partCode
        end
    end
    if not muzzleCode and not opticCode then
        return nil
    end
    return baseId, muzzleCode, opticCode
end

function D.comboKey(baseId, muzzleCode, opticCode)
    local spec = D.WEAPONS[baseId]
    if not spec or (not muzzleCode and not opticCode) then
        return nil
    end
    local codes = { spec.family }
    if muzzleCode then codes[#codes + 1] = muzzleCode end
    if opticCode then codes[#codes + 1] = opticCode end
    return table.concat(codes, "_")
end

function D.soundLabel(muzzleCode)
    return (muzzleCode == "pbs1") and "Suppressed" or "Stock"
end

function D.compute(bwBase, itemBase, muzzleCode, opticCode)
    local mPart = muzzleCode and D.PARTS[muzzleCode] or nil
    local oPart = opticCode and D.PARTS[opticCode] or nil
    local parts = {}
    if mPart then parts[#parts + 1] = mPart end
    if oPart then parts[#parts + 1] = oPart end

    local out = { bw = {}, item = {}, meta = {} }
    local ap = tonumber(bwBase.ap) or 1
    local range = tonumber(bwBase.range) or 1
    local dm = 0
    local ac = tonumber(bwBase.attackChance) or 0
    local ccAdd = 0
    local weight = tonumber(itemBase.weight) or 0
    local ignoreCounter = bwBase.isIgnoreCounterAttack and true or false
    local names = {}

    for _, p in ipairs(parts) do
        ap = ap + (p.ap or 0)
        range = range + (p.range or 0)
        dm = dm + (p.damageMult or 0)
        ac = ac + (p.attackChance or 0)
        ccAdd = ccAdd + (p.chanceCrit or 0)
        weight = weight + (p.weight or 0)
        if p.ignoreCounter then
            ignoreCounter = true
        end
        names[#names + 1] = p.shortName
    end

    dm = clamp(dm, D.LIMITS.damageMultMin, D.LIMITS.damageMultMax)
    out.bw.ap = math.max(1, ap)
    out.bw.range = math.max(1, range)
    if type(bwBase.damage) == "table" and #bwBase.damage >= 2 then
        out.bw.damage = {
            math.max(1, round(bwBase.damage[1] * (1 + dm))),
            math.max(1, round(bwBase.damage[2] * (1 + dm))),
        }
    end
    out.bw.attackChance = clamp(ac, -1, D.LIMITS.attackChanceMax)
    if ccAdd ~= 0 then
        out.bw.chanceCrit = clamp((tonumber(bwBase.chanceCrit) or 0) + ccAdd, 0, 1)
        if type(bwBase.damageCrit) == "table" and #bwBase.damageCrit >= 2 then
            out.bw.damageCrit = {
                math.max(1, round(bwBase.damageCrit[1] * (1 + dm))),
                math.max(1, round(bwBase.damageCrit[2] * (1 + dm))),
            }
        elseif out.bw.damage then
            out.bw.damageCrit = {
                math.max(1, round(out.bw.damage[1] * D.LIMITS.critDamageFactor)),
                math.max(1, round(out.bw.damage[2] * D.LIMITS.critDamageFactor)),
            }
        end
    end
    if ignoreCounter then
        out.bw.isIgnoreCounterAttack = true
    end
    local anim = D.resolveAnim(bwBase.animTable, muzzleCode)
    if anim then
        out.bw.animTable = anim
    end
    out.item.weight = math.max(D.LIMITS.weightMin, weight)
    out.meta = {
        muzzle = muzzleCode,
        optic = opticCode,
        soundLabel = D.soundLabel(muzzleCode),
        partNames = names,
    }
    return out
end

-- ---- Audio & Muzzle Flash Suppression ----
D._animCfg = nil

local function buildSuppressedEntry(baseEntry)
    if type(baseEntry) ~= "table" then
        return nil
    end
    local entry = copyTable(baseEntry)
    entry.soundId = "gs_sup_ar"
    entry.flashSize = (tonumber(baseEntry.flashSize) or 1) * 0.35
    entry.flashLight = nil
    entry.recoil = (tonumber(baseEntry.recoil) or 1) * 0.85
    if type(baseEntry.shotRecoil) == "number" then
        entry.shotRecoil = baseEntry.shotRecoil * 0.85
    end
    return entry
end

function D.patchAnimConfig(cfg)
    if type(cfg) ~= "table" then
        return cfg
    end
    D._animCfg = cfg
    local atk = cfg.projectile_attack
    if type(atk) == "table" then
        for _, baseType in ipairs({ "assaultRifle", "rifle", "smg" }) do
            if type(atk[baseType]) == "table" and type(atk[baseType .. "__gs_sup"]) ~= "table" then
                atk[baseType .. "__gs_sup"] = buildSuppressedEntry(atk[baseType])
            end
        end
    end
    return cfg
end

function D.resolveAnim(baseAnimTable, muzzleCode)
    if muzzleCode ~= "pbs1" or type(baseAnimTable) ~= "table" then
        return nil
    end
    local atk = baseAnimTable.onAttack
    if type(atk) ~= "table" or atk.id ~= "projectile_attack" or type(atk.type) ~= "string" or atk.type == "" then
        return nil
    end
    local derived = atk.type .. "__gs_sup"
    if type(D._animCfg) == "table" and type(D._animCfg.projectile_attack) == "table" then
        local pa = D._animCfg.projectile_attack
        if type(pa[derived]) ~= "table" then
            if type(pa[atk.type]) ~= "table" then
                return nil
            end
            pa[derived] = buildSuppressedEntry(pa[atk.type])
        end
    end
    local animCopy = copyTable(baseAnimTable)
    animCopy.onAttack.type = derived
    return animCopy
end

-- ---- Assets (Part Icons + Exact Combo Art + Suppressed Sound) ----
local checked = {}
local activeModAPI = nil
D.hasPart = {}
D.hasBuild = {}

local function readable(rel)
    if checked[rel] ~= nil then
        return checked[rel]
    end
    local ok = false
    if type(system) == "table" and type(system.pathForFile) == "function" then
        for _, dir in ipairs({ system.DocumentsDirectory, system.ResourceDirectory }) do
            if dir ~= nil then
                local p = system.pathForFile("mods/" .. D.MOD_ID .. "/" .. rel, dir)
                if p then
                    local f = io.open(p, "rb")
                    if f then
                        f:close()
                        ok = true
                        break
                    end
                end
            end
        end
    end
    checked[rel] = ok
    return ok
end

function D.partVirtualPath(code)
    return "image/items/gsp_" .. code .. ".png"
end

function D.buildVirtualPath(key)
    return "image/items/gsb_" .. key .. ".png"
end

function D.partImage(code)
    if D.hasPart[code] then
        return D.partVirtualPath(code)
    end
    return nil
end

function D.resolveBuildIcon(baseId, muzzleCode, opticCode)
    local key = D.comboKey(baseId, muzzleCode, opticCode)
    if not key then
        return nil
    end
    if D.hasBuild[key] then
        return D.buildVirtualPath(key), key
    end
    local rel = "assets/builds/" .. key .. ".png"
    if readable(rel) then
        D.hasBuild[key] = true
        local vpath = D.buildVirtualPath(key)
        if type(activeModAPI) == "table" and type(activeModAPI.registerAssets) == "function" then
            activeModAPI.registerAssets(D.MOD_ID, { [vpath] = rel })
        end
        return vpath, key
    end
    return nil
end

function D.registerAssets(ModAPI)
    activeModAPI = ModAPI
    if type(ModAPI) ~= "table" then
        return {}
    end
    local map = {}
    for _, code in ipairs(D.PART_CODES) do
        local rel = "assets/parts/" .. code .. ".png"
        if readable(rel) then
            map[D.partVirtualPath(code)] = rel
            D.hasPart[code] = true
        end
    end
    for _, key in ipairs(D.KNOWN_BUILD_KEYS) do
        local rel = "assets/builds/" .. key .. ".png"
        if readable(rel) then
            map[D.buildVirtualPath(key)] = rel
            D.hasBuild[key] = true
        end
    end
    local sndVpath = "sound/android/weapon/gs_sup_ar.ogg"
    map[sndVpath] = "sounds/gs_sup_ar.ogg"
    if type(ModAPI.registerAssets) == "function" then
        ModAPI.registerAssets(D.MOD_ID, map)
    end
    if type(ModAPI.registerSound) == "function" then
        ModAPI.registerSound({ { id = "gs_sup_ar", pathFile = sndVpath } })
    end
    if type(ModAPI.onModule) == "function" then
        ModAPI.onModule("lib.config.battle_animation_config", D.patchAnimConfig)
    end
    return map
end

-- Eagerly register the 3 plain attachment items + all 5 explicit combinations per supported rifle.
function D.registerAll(env)
    local strings = {}
    local partCount, buildCount = 0, 0

    for _, code in ipairs(D.PART_CODES) do
        local part = D.PARTS[code]
        if rawget(env.itemTable, part.itemId) == nil then
            local donor = env.getItem(part.icon or "weapons_parts") or env.getItem("weapons_parts")
            if type(donor) == "table" then
                local clone = copyTable(donor)
                clone.id = part.itemId
                clone.weight = part.weight
                clone.image = D.partImage(code) or clone.image
                clone.name = part.name
                clone.description = part.desc
                clone.gsPart = { code = part.code, slot = part.slot }
                if type(clone.tagList) == "table" then
                    clone.tagList[#clone.tagList + 1] = "gs_part"
                end
                rawset(env.itemTable, part.itemId, clone)
                strings[part.itemId .. ".name"] = part.name
                strings[part.itemId .. ".description"] = part.desc
                if env.setWorth then
                    env.setWorth(part.itemId, part.worth)
                end
                partCount = partCount + 1
            end
        end
    end

    local combos = {
        { nil, "okp7" },
        { "pbs1", nil },
        { "pbs1", "okp7" },
        { nil, "pso1" },
        { "pbs1", "pso1" },
    }
    for baseId, _ in pairs(D.WEAPONS) do
        local itemBase = env.getItem(baseId)
        local bwId = type(itemBase) == "table" and (itemBase.weaponId or itemBase.id or baseId) or nil
        local bwBase = bwId and env.getBattle(bwId) or nil
        if type(itemBase) == "table" and type(bwBase) == "table" then
            local baseName = env.nameOf(baseId)
            local baseWorth = env.worthOf and env.worthOf(baseId) or 0
            for _, pair in ipairs(combos) do
                local mCode, oCode = pair[1], pair[2]
                local vItemId = D.encode(baseId, mCode, oCode)
                local vBwId = D.encode(bwId, mCode, oCode)
                if rawget(env.itemTable, vItemId) == nil then
                    local calc = D.compute(bwBase, itemBase, mCode, oCode)
                    local bwClone = copyTable(bwBase)
                    for k, v in pairs(calc.bw) do
                        bwClone[k] = v
                    end
                    bwClone.id = vBwId
                    bwClone.itemId = vItemId

                    local itemClone = copyTable(itemBase)
                    itemClone.id = vItemId
                    itemClone.weaponId = vBwId
                    itemClone.weight = calc.item.weight
                    local buildImg = D.resolveBuildIcon(baseId, mCode, oCode)
                    if buildImg then
                        itemClone.image = buildImg
                    end
                    local label = table.concat(calc.meta.partNames, ", ")
                    strings[vItemId .. ".name"] = baseName .. " [" .. label .. "]"
                    strings[vItemId .. ".description"] = "Modified " .. baseName .. ": " .. label .. "."
                    itemClone.name = strings[vItemId .. ".name"]
                    itemClone.description = strings[vItemId .. ".description"]

                    rawset(env.itemTable, vItemId, itemClone)
                    rawset(env.bwTable, vBwId, bwClone)
                    if env.setWorth then
                        local wAdd = (mCode and D.PARTS[mCode].worth or 0) + (oCode and D.PARTS[oCode].worth or 0)
                        env.setWorth(vItemId, math.max(1, baseWorth + wAdd))
                    end
                    buildCount = buildCount + 1
                end
            end
        end
    end

    if next(strings) and env.addStrings then
        env.addStrings(strings)
    end
    return partCount, buildCount
end

return D
