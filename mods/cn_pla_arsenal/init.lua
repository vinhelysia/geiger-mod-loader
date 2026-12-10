-- China PLA & Norinco 5.8x42mm Arsenal v1.1.0
-- Compatible with Day R Survival 1.920.1.2+ (Windows PC & Android Geiger Offline, ModLoader v4.0, Lua 5.1)
-- Works standalone AND as a modular CurseForge-style dependency of asia_world_expansion + realistic_calibers.
local ModAPI = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

local unpack = table.unpack or unpack
local MOD_ID = "cn_pla_arsenal"

local ALL_WEAPONS = { "cn_qsz92", "cn_qcw05", "cn_type81", "cn_qbz95", "cn_qbz191", "cn_qbu88", "cn_qjb95" }
local ALL_AMMOS = { "ammo_58x42", "ammo_762x39" }
local ALL_SHELLS = { "shell_58x42", "shell_762x39" }

local function appendUniqueById(list, entries)
    if type(list) ~= "table" then
        return list, 0
    end
    local exists = {}
    for _, item in ipairs(list) do
        if type(item) == "table" and item.id then
            exists[item.id] = true
        end
    end
    local added = 0
    for _, entry in ipairs(entries) do
        if not exists[entry.id] then
            list[#list + 1] = entry
            exists[entry.id] = true
            added = added + 1
        end
    end
    return list, added
end

-- Universal PC + Android Custom Asset Overlay (PNG sprites & OGG audio)
local SOUND_AMMO_SWITCH = "cn_ammo_switch"
local ASSET_MAP = {
    ["sound/android/weapon/cn_ammo_switch.ogg"] = "mods/cn_pla_arsenal/sounds/cn_ammo_switch.ogg",
    ["sound/android/weapon/cn_qsz92_shot.ogg"] = "mods/cn_pla_arsenal/sounds/cn_qsz92_shot.ogg",
    ["sound/android/weapon/cn_qcw05_shot.ogg"] = "mods/cn_pla_arsenal/sounds/cn_qcw05_shot.ogg",
    ["sound/android/weapon/cn_type81_shot.ogg"] = "mods/cn_pla_arsenal/sounds/cn_type81_shot.ogg",
    ["sound/android/weapon/cn_qbz95_shot.ogg"] = "mods/cn_pla_arsenal/sounds/cn_qbz95_shot.ogg",
    ["sound/android/weapon/cn_qbz191_shot.ogg"] = "mods/cn_pla_arsenal/sounds/cn_qbz191_shot.ogg",
    ["sound/android/weapon/cn_qbu88_shot.ogg"] = "mods/cn_pla_arsenal/sounds/cn_qbu88_shot.ogg",
    ["sound/android/weapon/cn_qjb95_shot.ogg"] = "mods/cn_pla_arsenal/sounds/cn_qjb95_shot.ogg",
}
for _, aId in ipairs(ALL_AMMOS) do
    ASSET_MAP["image/items/" .. aId .. ".png"] = "mods/" .. MOD_ID .. "/assets/" .. aId .. ".png"
end
for _, sId in ipairs(ALL_SHELLS) do
    ASSET_MAP["image/items/" .. sId .. ".png"] = "mods/" .. MOD_ID .. "/assets/" .. sId .. ".png"
end
for _, wId in ipairs(ALL_WEAPONS) do
    ASSET_MAP["image/items/" .. wId .. ".png"] = "mods/" .. MOD_ID .. "/assets/" .. wId .. ".png"
    ASSET_MAP["image/battle/weapon_icon/" .. wId .. "_battle.png"] = "mods/" .. MOD_ID .. "/assets/" .. wId .. "_battle.png"
end

if type(ModAPI) == "table" and type(ModAPI.registerAssets) == "function" then
    ModAPI.registerAssets(MOD_ID, ASSET_MAP)
end

local function normalizeAssetPath(p)
    if type(p) ~= "string" then
        return nil
    end
    return (p:gsub("\\", "/"):gsub("^/+", ""))
end

local function installAssetOverlay()
    if _G["__" .. MOD_ID .. "_overlay_installed"] then
        return
    end
    if type(system) ~= "table" or type(system.pathForFile) ~= "function" then
        return
    end
    _G["__" .. MOD_ID .. "_overlay_installed"] = true

    local origPathForFile = system.pathForFile

    local function isReadableFile(absPath)
        if type(absPath) ~= "string" or absPath == "" then
            return false
        end
        local fh = io.open(absPath, "rb")
        if fh then
            fh:close()
            return true
        end
        return false
    end

    local function resolveAsset(virtualPath)
        local norm = normalizeAssetPath(virtualPath)
        local rel = norm and ASSET_MAP[norm]
        if not rel then
            return nil, nil, nil
        end
        local dirs = {}
        if system.DocumentsDirectory ~= nil then dirs[#dirs + 1] = system.DocumentsDirectory end
        if system.ResourceDirectory ~= nil then dirs[#dirs + 1] = system.ResourceDirectory end
        for _, dir in ipairs(dirs) do
            local okP, full = pcall(origPathForFile, rel, dir)
            if okP and isReadableFile(full) then
                return rel, dir, full
            end
        end
        return nil, nil, nil
    end

    local function isDirToken(val)
        return val ~= nil and (
            val == system.ResourceDirectory
            or val == system.DocumentsDirectory
            or val == system.TemporaryDirectory
            or val == system.CachesDirectory
            or type(val) == "userdata"
        )
    end

    local function rewriteDisplayArgs(origFn, ...)
        local n = select("#", ...)
        local args = { ... }
        local fnIdx = type(args[1]) == "string" and 1 or (n >= 2 and type(args[2]) == "string" and 2 or nil)
        if fnIdx then
            local rel, dir = resolveAsset(args[fnIdx])
            if rel then
                args[fnIdx] = rel
                local dirIdx = fnIdx + 1
                if isDirToken(args[dirIdx]) then
                    args[dirIdx] = dir
                else
                    for i = n, dirIdx, -1 do
                        args[i + 1] = args[i]
                    end
                    args[dirIdx] = dir
                    n = n + 1
                end
            end
        end
        return origFn(unpack(args, 1, n))
    end

    system.pathForFile = function(filename, baseDir)
        if type(filename) == "string" then
            local _, _, full = resolveAsset(filename)
            if full then
                return full
            end
        end
        return origPathForFile(filename, baseDir)
    end

    if type(display) == "table" then
        if type(display.newImage) == "function" then
            local origNewImage = display.newImage
            display.newImage = function(...)
                return rewriteDisplayArgs(origNewImage, ...)
            end
        end
        if type(display.newImageRect) == "function" then
            local origNewImageRect = display.newImageRect
            display.newImageRect = function(...)
                return rewriteDisplayArgs(origNewImageRect, ...)
            end
        end
    end

    if type(graphics) == "table" and type(graphics.newTexture) == "function" then
        local origNewTexture = graphics.newTexture
        graphics.newTexture = function(options)
            if type(options) == "table" and type(options.filename) == "string" then
                local rel, dir = resolveAsset(options.filename)
                if rel then
                    local copy = {}
                    for k, v in pairs(options) do copy[k] = v end
                    copy.filename = rel
                    copy.baseDir = dir
                    return origNewTexture(copy)
                end
            end
            return origNewTexture(options)
        end
    end

    if type(audio) == "table" then
        if type(audio.loadSound) == "function" then
            local origLoadSound = audio.loadSound
            audio.loadSound = function(filename, baseDir)
                local rel, dir = resolveAsset(filename)
                if rel then
                    return origLoadSound(rel, dir)
                end
                return origLoadSound(filename, baseDir)
            end
        end
        if type(audio.loadStream) == "function" then
            local origLoadStream = audio.loadStream
            audio.loadStream = function(filename, baseDir)
                local rel, dir = resolveAsset(filename)
                if rel then
                    return origLoadStream(rel, dir)
                end
                return origLoadStream(filename, baseDir)
            end
        end
    end
end

if not (type(ModAPI) == "table" and type(ModAPI.registerAssets) == "function") then
    installAssetOverlay()
end

-- 1. Shared Calibers & Shells
local AMMO_ENTRIES = {
    {
        id = "ammo_58x42",
        template = "ammo",
        imageFile = "ammo_58x42",
        rank = 4,
        weight = 13,
        costAfterDeath = 6,
        addTags = { "ammo_tag", "ammo_loot_tag" },
        events = {
            craft = {
                need = {
                    { "ammo_58x42", 1, true },
                    { "tools_tag", 1 },
                },
                give = {
                    { "gunpowder", 2 },
                    { "capsule", 1 },
                },
            },
        },
    },
    {
        id = "ammo_762x39",
        template = "ammo",
        imageFile = "ammo_762x39",
        rank = 3,
        weight = 16,
        costAfterDeath = 6,
        addTags = { "ammo_tag", "ammo_loot_tag" },
        events = {
            craft = {
                need = {
                    { "ammo_762x39", 1, true },
                    { "tools_tag", 1 },
                },
                give = {
                    { "gunpowder", 2 },
                    { "capsule", 1 },
                },
            },
        },
    },
}

local COMPONENT_ENTRIES = {
    { id = "shell_58x42", template = "shell", imageFile = "shell_58x42", weight = 6 },
    { id = "shell_762x39", template = "shell", imageFile = "shell_762x39", weight = 7 },
}

-- 2. Firearms (Inventory & Battle Stats)
local WEAPON_ENTRIES = {
    {
        id = "cn_qsz92",
        template = "firearm_template",
        imageFile = "cn_qsz92",
        rank = 3,
        weight = 760,
        durabilityMax = 80,
        level = { "weapon", 56 },
        addTags = { "light_weapon", "not_package", "pistol_tag" },
        ammo = { "ammo_58x42", 2 },
        events = {
            usedInBattle = {
                depreciation = 1,
                give = {
                    {
                        "shell_58x42",
                        { 0, 2 },
                    },
                },
            },
        },
    },
    {
        id = "cn_qcw05",
        template = "firearm_template",
        imageFile = "cn_qcw05",
        rank = 4,
        weight = 2600,
        durabilityMax = 85,
        level = { "weapon", 68 },
        addTags = { "light_weapon", "not_package", "assault_rifle_tag" },
        ammo = { "ammo_58x42", 3 },
        events = {
            usedInBattle = {
                depreciation = 1,
                give = {
                    {
                        "shell_58x42",
                        { 0, 3 },
                    },
                },
            },
        },
    },
    {
        id = "cn_type81",
        template = "firearm_template",
        imageFile = "cn_type81",
        rank = 3,
        weight = 3500,
        durabilityMax = 115,
        level = { "weapon", 66 },
        addTags = { "light_weapon", "not_package", "assault_rifle_tag" },
        ammo = { "ammo_762x39", 3 },
        events = {
            usedInBattle = {
                depreciation = 1,
                give = {
                    {
                        "shell_762x39",
                        { 0, 3 },
                    },
                },
            },
        },
    },
    {
        id = "cn_qbz95",
        template = "firearm_template",
        imageFile = "cn_qbz95",
        rank = 4,
        weight = 3300,
        durabilityMax = 105,
        level = { "weapon", 78 },
        addTags = { "light_weapon", "not_package", "assault_rifle_tag" },
        ammo = { "ammo_58x42", 4 },
        events = {
            usedInBattle = {
                depreciation = 1,
                give = {
                    {
                        "shell_58x42",
                        { 0, 4 },
                    },
                },
            },
        },
    },
    {
        id = "cn_qbz191",
        template = "firearm_template",
        imageFile = "cn_qbz191",
        rank = 5,
        weight = 3400,
        durabilityMax = 115,
        level = { "weapon", 86 },
        addTags = { "light_weapon", "not_package", "assault_rifle_tag" },
        ammo = { "ammo_58x42", 4 },
        events = {
            usedInBattle = {
                depreciation = 1,
                give = {
                    {
                        "shell_58x42",
                        { 0, 4 },
                    },
                },
            },
        },
    },
    {
        id = "cn_qbu88",
        template = "firearm_template",
        imageFile = "cn_qbu88",
        rank = 4,
        weight = 4100,
        durabilityMax = 90,
        level = { "weapon", 84 },
        addTags = { "heavy_weapon", "not_package", "rifle_tag" },
        ammo = { "ammo_58x42", 2 },
        events = {
            usedInBattle = {
                depreciation = 1,
                give = {
                    {
                        "shell_58x42",
                        { 0, 2 },
                    },
                },
            },
        },
    },
    {
        id = "cn_qjb95",
        template = "firearm_template",
        imageFile = "cn_qjb95",
        rank = 5,
        weight = 4400,
        durabilityMax = 95,
        level = { "weapon", 92 },
        addTags = { "heavy_weapon", "not_package", "machine_gun_tag" },
        ammo = { "ammo_58x42", 6 },
        events = {
            usedInBattle = {
                depreciation = 1,
                give = {
                    {
                        "shell_58x42",
                        { 0, 6 },
                    },
                },
            },
        },
    },
}

local BATTLE_WEAPON_ENTRIES = {
    {
        id = "cn_qsz92",
        ap = 1,
        damage = { 235, 295 },
        isArmorPiercing = true,
        chanceCrit = 0.25,
        damageCrit = { 355, 445 },
        range = 3,
        destroyDurability = 2,
        iconFile = "cn_qsz92_battle",
        traumaGroupId = "firearm",
        tagList = { "range_tag", "firearm_tag", "pistol_tag" },
        effectList = {
            { id = "bleeding", chance = 0.2 },
        },
        animTable = { onAttack = { id = "projectile_attack", shotNum = 2, type = "pistol", soundId = "cn_qsz92_shot" } },
        damageArmorMult = 0.35,
    },
    {
        id = "cn_qcw05",
        ap = 1,
        damage = { 310, 390 },
        isArmorPiercing = true,
        chanceCrit = 0.28,
        damageCrit = { 475, 595 },
        range = 4,
        destroyDurability = 2,
        iconFile = "cn_qcw05_battle",
        traumaGroupId = "firearm",
        tagList = { "range_tag", "firearm_tag", "assault_rifle_tag" },
        effectList = {
            { id = "bleeding", chance = 0.24 },
        },
        animTable = { onAttack = { id = "projectile_attack", shotNum = 4, type = "smg", soundId = "cn_qcw05_shot" } },
        damageArmorMult = 0.32,
        isIgnoreCounterAttack = true,
    },
    {
        id = "cn_type81",
        ap = 2,
        damage = { 500, 625 },
        isArmorPiercing = true,
        chanceCrit = 0.24,
        damageCrit = { 750, 940 },
        range = 5,
        destroyDurability = 2,
        iconFile = "cn_type81_battle",
        traumaGroupId = "firearm",
        tagList = { "range_tag", "firearm_tag", "assault_rifle_tag" },
        effectList = {
            { id = "bleeding", chance = 0.3 },
        },
        animTable = { onAttack = { id = "projectile_attack", shotNum = 3, type = "assaultRifle", soundId = "cn_type81_shot" } },
        damageArmorMult = 0.45,
        isCounterAttack = true,
    },
    {
        id = "cn_qbz95",
        ap = 2,
        damage = { 600, 750 },
        isArmorPiercing = true,
        chanceCrit = 0.27,
        damageCrit = { 900, 1125 },
        range = 6,
        destroyDurability = 2,
        iconFile = "cn_qbz95_battle",
        traumaGroupId = "firearm",
        tagList = { "range_tag", "firearm_tag", "assault_rifle_tag" },
        effectList = {
            { id = "bleeding", chance = 0.3 },
        },
        animTable = { onAttack = { id = "projectile_attack", shotNum = 4, type = "assaultRifle", soundId = "cn_qbz95_shot" } },
        damageArmorMult = 0.46,
        isIgnoreCounterAttack = true,
    },
    {
        id = "cn_qbz191",
        ap = 2,
        damage = { 660, 825 },
        isArmorPiercing = true,
        chanceCrit = 0.3,
        damageCrit = { 995, 1245 },
        range = 6,
        destroyDurability = 2,
        iconFile = "cn_qbz191_battle",
        traumaGroupId = "firearm",
        tagList = { "range_tag", "firearm_tag", "assault_rifle_tag" },
        effectList = {
            { id = "bleeding", chance = 0.34 },
        },
        animTable = { onAttack = { id = "projectile_attack", shotNum = 4, type = "assaultRifle", soundId = "cn_qbz191_shot" } },
        damageArmorMult = 0.52,
        isCounterAttack = true,
    },
    {
        id = "cn_qbu88",
        ap = 1,
        damage = { 355, 445 },
        isArmorPiercing = true,
        chanceCrit = 0.46,
        damageCrit = { 640, 800 },
        range = 7,
        destroyDurability = 2,
        iconFile = "cn_qbu88_battle",
        traumaGroupId = "firearm",
        tagList = { "range_tag", "firearm_tag", "rifle_tag" },
        effectList = {
            { id = "bleeding", chance = 0.4 },
        },
        animTable = { onAttack = { id = "projectile_attack", shotNum = 2, type = "rifle", soundId = "cn_qbu88_shot" } },
        damageArmorMult = 0.62,
    },
    {
        id = "cn_qjb95",
        ap = 3,
        damage = { 1090, 1360 },
        isArmorPiercing = true,
        chanceCrit = 0.25,
        damageCrit = { 1580, 1970 },
        range = 6,
        destroyDurability = 3,
        iconFile = "cn_qjb95_battle",
        traumaGroupId = "firearm",
        tagList = { "range_tag", "firearm_tag", "machine_gun_tag" },
        effectList = {
            { id = "bleeding", chance = 0.38 },
        },
        animTable = { onAttack = { id = "projectile_attack", shotNum = 6, type = "machineGun", soundId = "cn_qjb95_shot" } },
        damageArmorMult = 0.48,
    },
}

local SOUND_ENTRIES = {
    { id = "cn_ammo_switch", pathFile = "sound/android/weapon/cn_ammo_switch.ogg" },
    { id = "cn_qsz92_shot", pathFile = "sound/android/weapon/cn_qsz92_shot.ogg" },
    { id = "cn_qcw05_shot", pathFile = "sound/android/weapon/cn_qcw05_shot.ogg" },
    { id = "cn_type81_shot", pathFile = "sound/android/weapon/cn_type81_shot.ogg" },
    { id = "cn_qbz95_shot", pathFile = "sound/android/weapon/cn_qbz95_shot.ogg" },
    { id = "cn_qbz191_shot", pathFile = "sound/android/weapon/cn_qbz191_shot.ogg" },
    { id = "cn_qbu88_shot", pathFile = "sound/android/weapon/cn_qbu88_shot.ogg" },
    { id = "cn_qjb95_shot", pathFile = "sound/android/weapon/cn_qjb95_shot.ogg" },
}

-- 3. 1-Tap Durability-Preserving Dual-Ammo Switcher (EN / VI / RU)
local WEAPON_MODES = {}
local DUAL_AMMO_PROFILES = {
    cn_qsz92 = {
        shots = 2,
        en_base = "QSZ-92",
        vi_base = "QSZ-92",
        ru_base = "QSZ-92",
        ap = {
            ammoId = "ammo_58x42",
            shellId = "shell_58x42",
            ammoConsume = 2,
            en_suffix = " [5.8x42]",
            vi_suffix = " [5.8x42]",
            ru_suffix = " [5,8x42]",
            en_btn = "Load 7.62 TT Surplus",
            vi_btn = "Nạp đạn 7.62 TT",
            ru_btn = "Зарядить 7,62 ТТ",
            battle = {
                ap = 1,
                damage = { 235, 295 },
                isArmorPiercing = true,
                damageArmorMult = 0.35,
                chanceCrit = 0.25,
                damageCrit = { 355, 445 },
                range = 3,
                traumaGroupId = "firearm",
                effectChance = 0.2,
            },
        },
        surplus = {
            ammoId = "tt_ammo",
            shellId = "tt_shell",
            ammoConsume = 2,
            en_suffix = " [TT Surplus]",
            vi_suffix = " [Đạn TT]",
            ru_suffix = " [7,62 ТТ]",
            en_btn = "Load 5.8mm AP",
            vi_btn = "Nạp đạn 5.8mm",
            ru_btn = "Зарядить 5,8 мм",
            battle = {
                ap = 1,
                damage = { 195, 250 },
                isArmorPiercing = false,
                chanceCrit = 0.19,
                damageCrit = { 290, 370 },
                range = 2,
                traumaGroupId = "firearm",
                effectChance = 0.16,
            },
        },
    },
    cn_qcw05 = {
        shots = 4,
        en_base = "QCW-05 Suppressed",
        vi_base = "QCW-05 Giảm thanh",
        ru_base = "QCW-05",
        ap = {
            ammoId = "ammo_58x42",
            shellId = "shell_58x42",
            ammoConsume = 3,
            en_suffix = " [5.8mm]",
            vi_suffix = " [5.8mm]",
            ru_suffix = " [5,8 мм]",
            en_btn = "Load 7.62 TT Surplus",
            vi_btn = "Nạp đạn 7.62 TT",
            ru_btn = "Зарядить 7,62 ТТ",
            battle = {
                ap = 1,
                damage = { 310, 390 },
                isArmorPiercing = true,
                damageArmorMult = 0.32,
                chanceCrit = 0.28,
                damageCrit = { 475, 595 },
                range = 4,
                traumaGroupId = "firearm",
                effectChance = 0.24,
            },
        },
        surplus = {
            ammoId = "tt_ammo",
            shellId = "tt_shell",
            ammoConsume = 3,
            en_suffix = " [TT Surplus]",
            vi_suffix = " [Đạn TT]",
            ru_suffix = " [7,62 ТТ]",
            en_btn = "Load 5.8mm",
            vi_btn = "Nạp đạn 5.8mm",
            ru_btn = "Зарядить 5,8 мм",
            battle = {
                ap = 1,
                damage = { 260, 330 },
                isArmorPiercing = false,
                chanceCrit = 0.21,
                damageCrit = { 385, 485 },
                range = 3,
                traumaGroupId = "firearm",
                effectChance = 0.18,
            },
        },
    },
    cn_type81 = {
        shots = 3,
        en_base = "Type 81-1",
        vi_base = "Kiểu 81-1",
        ru_base = "Тип 81-1",
        ap = {
            ammoId = "ammo_762x39",
            shellId = "shell_762x39",
            ammoConsume = 3,
            en_suffix = " [7.62x39]",
            vi_suffix = " [7.62x39]",
            ru_suffix = " [7,62x39]",
            en_btn = "Load 5.45 AK Surplus",
            vi_btn = "Nạp đạn AK thường",
            ru_btn = "Зарядить патрон АК",
            battle = {
                ap = 2,
                damage = { 500, 625 },
                isArmorPiercing = true,
                damageArmorMult = 0.45,
                chanceCrit = 0.24,
                damageCrit = { 750, 940 },
                range = 5,
                traumaGroupId = "firearm",
                effectChance = 0.3,
            },
        },
        surplus = {
            ammoId = "ak74_ammo",
            shellId = "ak74_shell",
            ammoConsume = 3,
            en_suffix = " [AK Surplus]",
            vi_suffix = " [Đạn AK]",
            ru_suffix = " [АК об.]",
            en_btn = "Load 7.62x39mm",
            vi_btn = "Nạp đạn 7.62x39mm",
            ru_btn = "Зарядить 7,62x39",
            battle = {
                ap = 2,
                damage = { 425, 535 },
                isArmorPiercing = false,
                chanceCrit = 0.18,
                damageCrit = { 615, 775 },
                range = 5,
                traumaGroupId = "firearm",
                effectChance = 0.24,
            },
        },
    },
    cn_qbz95 = {
        shots = 4,
        en_base = "QBZ-95-1",
        vi_base = "QBZ-95-1",
        ru_base = "QBZ-95-1",
        ap = {
            ammoId = "ammo_58x42",
            shellId = "shell_58x42",
            ammoConsume = 4,
            en_suffix = " [5.8x42]",
            vi_suffix = " [5.8x42]",
            ru_suffix = " [5,8x42]",
            en_btn = "Load 5.45 AK Surplus",
            vi_btn = "Nạp đạn AK thường",
            ru_btn = "Зарядить патрон АК",
            battle = {
                ap = 2,
                damage = { 600, 750 },
                isArmorPiercing = true,
                damageArmorMult = 0.46,
                chanceCrit = 0.27,
                damageCrit = { 900, 1125 },
                range = 6,
                traumaGroupId = "firearm",
                effectChance = 0.3,
            },
        },
        surplus = {
            ammoId = "ak74_ammo",
            shellId = "ak74_shell",
            ammoConsume = 4,
            en_suffix = " [AK Surplus]",
            vi_suffix = " [Đạn AK]",
            ru_suffix = " [АК об.]",
            en_btn = "Load 5.8x42mm",
            vi_btn = "Nạp đạn 5.8x42mm",
            ru_btn = "Зарядить 5,8x42",
            battle = {
                ap = 2,
                damage = { 510, 640 },
                isArmorPiercing = false,
                chanceCrit = 0.2,
                damageCrit = { 740, 930 },
                range = 5,
                traumaGroupId = "firearm",
                effectChance = 0.24,
            },
        },
    },
    cn_qbz191 = {
        shots = 4,
        en_base = "QBZ-191",
        vi_base = "QBZ-191",
        ru_base = "QBZ-191",
        ap = {
            ammoId = "ammo_58x42",
            shellId = "shell_58x42",
            ammoConsume = 4,
            en_suffix = " [5.8x42]",
            vi_suffix = " [5.8x42]",
            ru_suffix = " [5,8x42]",
            en_btn = "Load 5.45 AK Surplus",
            vi_btn = "Nạp đạn AK thường",
            ru_btn = "Зарядить патрон АК",
            battle = {
                ap = 2,
                damage = { 660, 825 },
                isArmorPiercing = true,
                damageArmorMult = 0.52,
                chanceCrit = 0.3,
                damageCrit = { 995, 1245 },
                range = 6,
                traumaGroupId = "firearm",
                effectChance = 0.34,
            },
        },
        surplus = {
            ammoId = "ak74_ammo",
            shellId = "ak74_shell",
            ammoConsume = 4,
            en_suffix = " [AK Surplus]",
            vi_suffix = " [Đạn AK]",
            ru_suffix = " [АК об.]",
            en_btn = "Load 5.8x42mm",
            vi_btn = "Nạp đạn 5.8x42mm",
            ru_btn = "Зарядить 5,8x42",
            battle = {
                ap = 2,
                damage = { 560, 700 },
                isArmorPiercing = false,
                chanceCrit = 0.22,
                damageCrit = { 820, 1025 },
                range = 5,
                traumaGroupId = "firearm",
                effectChance = 0.26,
            },
        },
    },
    cn_qbu88 = {
        shots = 2,
        en_base = "QBU-88 DMR",
        vi_base = "QBU-88",
        ru_base = "QBU-88",
        ap = {
            ammoId = "ammo_58x42",
            shellId = "shell_58x42",
            ammoConsume = 2,
            en_suffix = " [5.8x42]",
            vi_suffix = " [5.8x42]",
            ru_suffix = " [5,8x42]",
            en_btn = "Load 7.62x54R Surplus",
            vi_btn = "Nạp đạn Mosin 7.62x54R",
            ru_btn = "Зарядить 7,62x54R",
            battle = {
                ap = 1,
                damage = { 355, 445 },
                isArmorPiercing = true,
                damageArmorMult = 0.62,
                chanceCrit = 0.46,
                damageCrit = { 640, 800 },
                range = 7,
                traumaGroupId = "firearm",
                effectChance = 0.4,
            },
        },
        surplus = {
            ammoId = "mosin_ammo",
            shellId = "mosin_shell",
            ammoConsume = 2,
            en_suffix = " [7.62x54R]",
            vi_suffix = " [Mosin]",
            ru_suffix = " [7,62x54R]",
            en_btn = "Load 5.8x42mm",
            vi_btn = "Nạp đạn 5.8x42mm",
            ru_btn = "Зарядить 5,8x42",
            battle = {
                ap = 1,
                damage = { 300, 380 },
                isArmorPiercing = true,
                damageArmorMult = 0.42,
                chanceCrit = 0.36,
                damageCrit = { 510, 640 },
                range = 7,
                traumaGroupId = "firearm",
                effectChance = 0.3,
            },
        },
    },
    cn_qjb95 = {
        shots = 6,
        en_base = "QJB-95-1 LMG",
        vi_base = "QJB-95-1",
        ru_base = "QJB-95-1",
        ap = {
            ammoId = "ammo_58x42",
            shellId = "shell_58x42",
            ammoConsume = 6,
            en_suffix = " [5.8x42]",
            vi_suffix = " [5.8x42]",
            ru_suffix = " [5,8x42]",
            en_btn = "Load 5.45 AK Surplus",
            vi_btn = "Nạp đạn AK thường",
            ru_btn = "Зарядить патрон АК",
            battle = {
                ap = 3,
                damage = { 1090, 1360 },
                isArmorPiercing = true,
                damageArmorMult = 0.48,
                chanceCrit = 0.25,
                damageCrit = { 1580, 1970 },
                range = 6,
                traumaGroupId = "firearm",
                effectChance = 0.38,
            },
        },
        surplus = {
            ammoId = "ak74_ammo",
            shellId = "ak74_shell",
            ammoConsume = 6,
            en_suffix = " [AK Surplus]",
            vi_suffix = " [Đạn AK]",
            ru_suffix = " [АК об.]",
            en_btn = "Load 5.8x42mm",
            vi_btn = "Nạp đạn 5.8x42mm",
            ru_btn = "Зарядить 5,8x42",
            battle = {
                ap = 3,
                damage = { 930, 1160 },
                isArmorPiercing = false,
                chanceCrit = 0.18,
                damageCrit = { 1280, 1600 },
                range = 5,
                traumaGroupId = "firearm",
                effectChance = 0.3,
            },
        },
    },
}
for wId in pairs(DUAL_AMMO_PROFILES) do
    WEAPON_MODES[wId] = "ap"
end

local function findById(list, targetId)
    for _, entry in ipairs(list) do
        if type(entry) == "table" and entry.id == targetId then
            return entry
        end
    end
    return nil
end

local function detectLang()
    local m = _G.main
    if type(m) == "table" and tostring(m) ~= "<main>" then
        if type(m.setting) == "table" and type(m.setting.get) == "function" then
            local okS, sLang = pcall(m.setting.get, m.setting, "language")
            if okS and type(sLang) == "string" and sLang ~= "" then
                local sl = string.lower(sLang)
                if string.sub(sl, 1, 2) == "vi" or sl == "vn" then return "vi" end
                if string.sub(sl, 1, 2) == "ru" then return "ru" end
            end
        end
        if type(m.language) == "table" then
            local okL, raw = pcall(function()
                return m.language.lang or m.language.currentLang or m.language.id
            end)
            if okL and type(raw) == "string" then
                local l = string.lower(raw)
                if string.sub(l, 1, 2) == "vi" or l == "vn" then return "vi" end
                if string.sub(l, 1, 2) == "ru" then return "ru" end
            end
        end
    end
    if type(_G.strings) == "table" and tostring(_G.strings) ~= "<main>" and type(_G.strings.asia_language_tag) == "string" then
        if _G.strings.asia_language_tag == "vi" then return "vi" end
    end
    return "en"
end

local function getModesSavePath()
    if type(system) == "table" and type(system.pathForFile) == "function" and system.DocumentsDirectory ~= nil then
        local ok, p = pcall(system.pathForFile, MOD_ID .. "_modes.cfg", system.DocumentsDirectory)
        if ok and type(p) == "string" and p ~= "" then
            return p
        end
    end
    return nil
end

local function loadSavedModes()
    local path = getModesSavePath()
    if not path then return end
    local fh = io.open(path, "r")
    if not fh then return end
    for line in fh:lines() do
        local k, v = line:match("^%s*([%w_]+)%s*=%s*([%w_]+)%s*$")
        if k and DUAL_AMMO_PROFILES[k] and (v == "ap" or v == "surplus") then
            WEAPON_MODES[k] = v
        end
    end
    fh:close()
end

local function saveWeaponModes()
    local path = getModesSavePath()
    if not path then return end
    local fh = io.open(path, "w")
    if not fh then return end
    for _, wId in ipairs(ALL_WEAPONS) do
        if DUAL_AMMO_PROFILES[wId] then
            fh:write(wId .. "=" .. tostring(WEAPON_MODES[wId] or "ap") .. "\n")
        end
    end
    fh:close()
end

local applyWeaponMode

local function makeToggleAction(wId)
    return function()
        local cur = WEAPON_MODES[wId] or "ap"
        local nextMode = (cur == "ap") and "surplus" or "ap"
        applyWeaponMode(wId, nextMode)
        saveWeaponModes()
        if type(ModAPI) == "table" and type(ModAPI.log) == "function" then
            ModAPI.log(MOD_ID .. ": switched " .. wId .. " ammo mode -> " .. nextMode)
        end
        if type(_G.main) == "table" and tostring(_G.main) ~= "<main>" and type(_G.main.interface) == "table" then
            pcall(function()
                local popup = _G.main.interface.item_obj_info
                if type(popup) == "table" and type(popup.closeAction) == "function" then
                    popup.closeAction()
                end
            end)
        end
    end
end

local function isRealisticCalibersLoaded()
    if type(_G.RealisticCalibers) == "table" then return true end
    if type(ModAPI) == "table" then
        if type(ModAPI.hasMod) == "function" and ModAPI.hasMod("realistic_calibers") then return true end
        if type(ModAPI.modMeta) == "table" and ModAPI.modMeta["realistic_calibers"] ~= nil then return true end
    end
    local m = _G.main
    if type(m) == "table" and tostring(m) ~= "<main>" and type(m.itemlist) == "table" and type(m.itemlist.get) == "function" then
        local ok, obj = pcall(m.itemlist.get, m.itemlist, "pm_ammo")
        if ok and type(obj) == "table" then return true end
    end
    return false
end

local function isHardcoreTiersLoaded()
    if type(_G.RealisticCalibersHardcore) == "table" then return true end
    if type(ModAPI) == "table" then
        if type(ModAPI.hasMod) == "function" and ModAPI.hasMod("realistic_calibers_hardcore") then return true end
        if type(ModAPI.modMeta) == "table" and ModAPI.modMeta["realistic_calibers_hardcore"] ~= nil then return true end
    end
    return false
end

local function resolveProfileAmmoPair(wId, mode, prof)
    if mode == "surplus" and (wId == "vn_sn9p" or wId == "vn_k50m") then
        if isRealisticCalibersLoaded() then
            return "pm_ammo", "pm_shell"
        end
        return "tt_ammo", "tt_shell"
    end
    return prof.ammoId, prof.shellId
end

applyWeaponMode = function(wId, mode)
    local spec = DUAL_AMMO_PROFILES[wId]
    if not spec then return end
    if isHardcoreTiersLoaded() then
        -- When Realistic Calibers: Hardcore Tiers is active, preserve authentic chambering and do not clobber tier switching
        mode = "ap"
    end
    if mode ~= "ap" and mode ~= "surplus" then mode = "ap" end
    WEAPON_MODES[wId] = mode
    local prof = spec[mode]
    local resolvedAmmoId, resolvedShellId = resolveProfileAmmoPair(wId, mode, prof)
    local lang = detectLang()
    local baseName = (lang == "vi" and spec.vi_base) or (lang == "ru" and spec.ru_base) or spec.en_base
    local suf = (lang == "vi" and prof.vi_suffix) or (lang == "ru" and prof.ru_suffix) or prof.en_suffix
    local displayName = baseName .. suf
    local btnLabel = (lang == "vi" and prof.vi_btn) or (lang == "ru" and prof.ru_btn) or prof.en_btn
    local consume = prof.ammoConsume or spec.shots
    local hcInitialized = (type(_G.RealisticCalibersHardcore) == "table")
    local enableButton = (not hcInitialized) and (wId ~= "vn_k50m" or isRealisticCalibersLoaded())

    local function patchItemTable(t)
        if type(t) ~= "table" then return end
        t.name = displayName
        if hcInitialized then
            return
        end
        t.ammo = { resolvedAmmoId, consume }
        t.events = t.events or {}
        t.events.usedInBattle = {
            depreciation = 1,
            give = { { resolvedShellId, { 0, consume } } },
        }
        if enableButton then
            t.events.use = {
                name = btnLabel,
                spendTime = 0,
                sound = SOUND_AMMO_SWITCH,
                action = makeToggleAction(wId),
            }
        end
    end

    local function patchBattleTable(b)
        if type(b) ~= "table" then return end
        local bp = prof.battle
        b.name = displayName
        if hcInitialized then
            return
        end
        b.ap = bp.ap
        b.damage = { bp.damage[1], bp.damage[2] }
        b.isArmorPiercing = bp.isArmorPiercing
        b.damageArmorMult = bp.damageArmorMult
        b.chanceCrit = bp.chanceCrit
        b.damageCrit = bp.damageCrit and { bp.damageCrit[1], bp.damageCrit[2] } or nil
        b.range = bp.range
        b.traumaGroupId = bp.traumaGroupId
        b.effectList = { { id = "bleeding", chance = bp.effectChance } }
    end

    patchItemTable(findById(WEAPON_ENTRIES, wId))
    patchBattleTable(findById(BATTLE_WEAPON_ENTRIES, wId))

    if type(_G.strings) == "table" and tostring(_G.strings) ~= "<main>" and type(_G.strings[wId]) == "table" then
        _G.strings[wId].name = displayName
    end

    if type(_G.main) == "table" and tostring(_G.main) ~= "<main>" then
        pcall(function()
            if type(_G.main.itemlist) == "table" and type(_G.main.itemlist.get) == "function" then
                patchItemTable(_G.main.itemlist:get(wId))
            end
            if type(_G.main.battle) == "table" and type(_G.main.battle.weapon) == "table" and type(_G.main.battle.weapon.get) == "function" then
                patchBattleTable(_G.main.battle.weapon:get(wId))
            end
        end)
    end
end

loadSavedModes()
for _, wId in ipairs(ALL_WEAPONS) do
    applyWeaponMode(wId, WEAPON_MODES[wId])
end

-- 4. Workbench Recipes, Repairs, Caps Shop & Trader Stock
local RECIPE_ENTRIES = {
    {
        id = "ammo_58x42",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 8,
            sound = "craft",
            spendTime = 10,
            give = {
                { "ammo_58x42", 10, 0 },
            },
            need = {
                { "lead", 14, true },
                { "steel", 1, true },
                { "gunpowder", 11, true },
                { "capsule", 10, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "ammo_58x42_reload",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 2,
            sound = "craft",
            spendTime = 4,
            give = {
                { "ammo_58x42", 1, 0 },
            },
            need = {
                { "shell_58x42", 1, true },
                { "lead", 2, true },
                { "gunpowder", 2, true },
                { "capsule", 1, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "ammo_762x39",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 8,
            sound = "craft",
            spendTime = 10,
            give = {
                { "ammo_762x39", 10, 0 },
            },
            need = {
                { "lead", 18, true },
                { "scrap_metal", 3, true },
                { "gunpowder", 11, true },
                { "capsule", 10, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "ammo_762x39_reload",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 2,
            sound = "craft",
            spendTime = 4,
            give = {
                { "ammo_762x39", 1, 0 },
            },
            need = {
                { "shell_762x39", 1, true },
                { "lead", 2, true },
                { "gunpowder", 1, true },
                { "capsule", 1, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "cn_qsz92",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 360,
            sound = "carbuild",
            spendTime = 45,
            give = {
                { "cn_qsz92", 1, 0 },
            },
            need = {
                { "steel", 2, true },
                { "aluminium", 2, true },
                { "coil", 3, true },
                { "screw", 5, true },
                { "weapons_parts", 2, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "cn_qcw05",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 680,
            sound = "carbuild",
            spendTime = 60,
            give = {
                { "cn_qcw05", 1, 0 },
            },
            need = {
                { "steel", 3, true },
                { "aluminium", 3, true },
                { "coil", 3, true },
                { "screw", 5, true },
                { "weapons_parts", 4, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "cn_type81",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 720,
            sound = "carbuild",
            spendTime = 60,
            give = {
                { "cn_type81", 1, 0 },
            },
            need = {
                { "steel", 4, true },
                { "plank", 3, true },
                { "coil", 3, true },
                { "screw", 5, true },
                { "weapons_parts", 3, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "cn_qbz95",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 980,
            sound = "carbuild",
            spendTime = 70,
            give = {
                { "cn_qbz95", 1, 0 },
            },
            need = {
                { "titan", 1, true },
                { "steel", 4, true },
                { "aluminium", 3, true },
                { "coil", 4, true },
                { "screw", 6, true },
                { "weapons_parts", 4, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "cn_qbz191",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 1220,
            sound = "carbuild",
            spendTime = 80,
            give = {
                { "cn_qbz191", 1, 0 },
            },
            need = {
                { "titan", 2, true },
                { "steel", 4, true },
                { "aluminium", 4, true },
                { "coil", 5, true },
                { "screw", 6, true },
                { "weapons_parts", 5, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "cn_qbu88",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 1160,
            sound = "carbuild",
            spendTime = 80,
            give = {
                { "cn_qbu88", 1, 0 },
            },
            need = {
                { "titan", 2, true },
                { "steel", 4, true },
                { "aluminium", 3, true },
                { "coil", 3, true },
                { "screw", 6, true },
                { "weapons_parts", 5, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "cn_qjb95",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 1460,
            sound = "carbuild",
            spendTime = 95,
            give = {
                { "cn_qjb95", 1, 0 },
            },
            need = {
                { "titan", 3, true },
                { "steel", 5, true },
                { "aluminium", 4, true },
                { "coil", 5, true },
                { "screw", 8, true },
                { "weapons_parts", 6, true },
                { "tools_tag", 1 },
            },
        },
    },
}

local WORKBENCH_UNLOCKS = {
    { id = "ammo_762x39", benchLevel = 10 },
    { id = "ammo_762x39_reload", benchLevel = 10 },
    { id = "ammo_58x42", benchLevel = 12 },
    { id = "ammo_58x42_reload", benchLevel = 12 },
    { id = "cn_qsz92", benchLevel = 10, isNeedUnlock = true, isBuyBaseNpc = true },
    { id = "cn_qcw05", benchLevel = 12, isNeedUnlock = true, isBuyBaseNpc = true },
    { id = "cn_type81", benchLevel = 13, isNeedUnlock = true, isBuyBaseNpc = true },
    { id = "cn_qbz95", benchLevel = 15, isNeedUnlock = true, isBuyBaseNpc = true },
    { id = "cn_qbz191", benchLevel = 17, isNeedUnlock = true, isBuyBaseNpc = true },
    { id = "cn_qbu88", benchLevel = 17, isNeedUnlock = true, isBuyBaseNpc = true },
    { id = "cn_qjb95", benchLevel = 19, isNeedUnlock = true, isBuyBaseNpc = true },
}

local REPAIR_ENTRIES = {
    { id = "cn_qsz92", itemWorth = 4200 },
    { id = "cn_qcw05", itemWorth = 6800 },
    { id = "cn_type81", itemWorth = 6400 },
    { id = "cn_qbz95", itemWorth = 8800 },
    { id = "cn_qbz191", itemWorth = 10600 },
    { id = "cn_qbu88", itemWorth = 9800 },
    { id = "cn_qjb95", itemWorth = 12800 },
}

local SHOP_ENTRIES = {
    { id = "ammo_58x42", item = { "ammo_58x42", 50 }, textId = { "ammo_58x42", "description" }, needCaps = 50 },
    { id = "ammo_762x39", item = { "ammo_762x39", 60 }, textId = { "ammo_762x39", "description" }, needCaps = 45 },
    { id = "cn_qsz92", item = { "cn_qsz92", 1 }, textId = { "cn_qsz92", "description" }, needCaps = 460 },
    { id = "cn_qcw05", item = { "cn_qcw05", 1 }, textId = { "cn_qcw05", "description" }, needCaps = 670 },
    { id = "cn_type81", item = { "cn_type81", 1 }, textId = { "cn_type81", "description" }, needCaps = 650 },
    { id = "cn_qbz95", item = { "cn_qbz95", 1 }, textId = { "cn_qbz95", "description" }, needCaps = 840 },
    { id = "cn_qbz191", item = { "cn_qbz191", 1 }, textId = { "cn_qbz191", "description" }, needCaps = 960 },
    { id = "cn_qbu88", item = { "cn_qbu88", 1 }, textId = { "cn_qbu88", "description" }, needCaps = 890 },
    { id = "cn_qjb95", item = { "cn_qjb95", 1 }, textId = { "cn_qjb95", "description" }, needCaps = 1160 },
}

local SHOP_WEIGHTS = {
    cn_qsz92 = 110,
    cn_qcw05 = 111,
    cn_type81 = 112,
    cn_qbz95 = 113,
    cn_qbz191 = 114,
    cn_qbu88 = 115,
    cn_qjb95 = 116,
    ammo_58x42 = 30,
    ammo_762x39 = 31,
}

local SHOP_BATTLE_IDS = {}
for _, wId in ipairs(ALL_WEAPONS) do SHOP_BATTLE_IDS[#SHOP_BATTLE_IDS + 1] = wId end
for _, aId in ipairs(ALL_AMMOS) do SHOP_BATTLE_IDS[#SHOP_BATTLE_IDS + 1] = aId end

local TRADER_BUY_ENTRIES = {
    { id = "ammo_58x42", quantity = 240, traderBuyMult = 3 },
    { id = "ammo_762x39", quantity = 400, traderBuyMult = 2 },
    {
        id = "cn_qsz92",
        quantity = 1,
        itemWorth = 2900,
        reputationLevel = 1,
        traderBuyMult = 2,
    },
    {
        id = "cn_qcw05",
        quantity = 1,
        itemWorth = 4800,
        reputationLevel = 2,
        traderBuyMult = 2,
    },
    {
        id = "cn_type81",
        quantity = 1,
        itemWorth = 4600,
        reputationLevel = 1,
        traderBuyMult = 2,
    },
    {
        id = "cn_qbz95",
        quantity = 1,
        itemWorth = 6200,
        reputationLevel = 2,
        traderBuyMult = 2,
    },
    {
        id = "cn_qbz191",
        quantity = 1,
        itemWorth = 7400,
        reputationLevel = 2,
        traderBuyMult = 2,
    },
    {
        id = "cn_qbu88",
        quantity = 1,
        itemWorth = 7000,
        reputationLevel = 2,
        traderBuyMult = 2,
    },
    {
        id = "cn_qjb95",
        quantity = 1,
        itemWorth = 8800,
        reputationLevel = 3,
        traderBuyMult = 2,
    },
    { id = "recipe_cn_qsz92", item = { "cn_qsz92", 1 }, recipe = { "cn_qsz92" }, quantity = 1, itemWorth = 1900, reputationLevel = 1, traderBuyMult = 2 },
    { id = "recipe_cn_qcw05", item = { "cn_qcw05", 1 }, recipe = { "cn_qcw05" }, quantity = 1, itemWorth = 2500, reputationLevel = 2, traderBuyMult = 2 },
    { id = "recipe_cn_type81", item = { "cn_type81", 1 }, recipe = { "cn_type81" }, quantity = 1, itemWorth = 2600, reputationLevel = 1, traderBuyMult = 2 },
    { id = "recipe_cn_qbz95", item = { "cn_qbz95", 1 }, recipe = { "cn_qbz95" }, quantity = 1, itemWorth = 3100, reputationLevel = 2, traderBuyMult = 2 },
    { id = "recipe_cn_qbz191", item = { "cn_qbz191", 1 }, recipe = { "cn_qbz191" }, quantity = 1, itemWorth = 3500, reputationLevel = 2, traderBuyMult = 2 },
    { id = "recipe_cn_qbu88", item = { "cn_qbu88", 1 }, recipe = { "cn_qbu88" }, quantity = 1, itemWorth = 3400, reputationLevel = 2, traderBuyMult = 2 },
    { id = "recipe_cn_qjb95", item = { "cn_qjb95", 1 }, recipe = { "cn_qjb95" }, quantity = 1, itemWorth = 3900, reputationLevel = 3, traderBuyMult = 2 },
}

local STANDALONE_TRADER_IDS = {}
for _, aId in ipairs(ALL_AMMOS) do STANDALONE_TRADER_IDS[#STANDALONE_TRADER_IDS + 1] = aId end
for _, wId in ipairs(ALL_WEAPONS) do STANDALONE_TRADER_IDS[#STANDALONE_TRADER_IDS + 1] = wId end
for _, wId in ipairs(ALL_WEAPONS) do STANDALONE_TRADER_IDS[#STANDALONE_TRADER_IDS + 1] = "recipe_" .. wId end

local CAL_LOOT_SPECS = {
    {
        ammoId = "ammo_58x42",
        anchor = "ak74_ammo",
        chance = 0.2,
        qMin = 5,
        qMax = 14,
        boxQty = 18,
        boxMass = 65,
    },
    {
        ammoId = "ammo_762x39",
        anchor = "ak74_ammo",
        chance = 0.42,
        qMin = 6,
        qMax = 18,
        boxQty = 25,
        boxMass = 105,
    },
}

-- 5. Localization (EN / VI / RU)
local ITEMS_LOC = {
    {
        id = "ammo_58x42",
        en_name = "5.8x42mm DBP87",
        en_desc = "High-velocity Chinese intermediate service cartridge in a brown-lacquered steel case for the QBZ-95, QBU-88 sniper rifle, and QJY-88/QJB-95 LMG.",
        vi_name = "Đạn 5.8x42mm DBP87",
        vi_desc = "Đạn súng trường tiêu chuẩn 5.8x42mm vỏ thép phủ sơn nâu dùng cho QBZ-95-1, QBZ-191, QBU-88 và trung liên QJB-95-1.",
        ru_name = "Патрон 5,8x42 мм DBP87",
        ru_desc = "Высокоскоростной китайский промежуточный патрон 5,8x42 мм для QBZ-95-1, QBZ-191, QBU-88 и пулемёта QJB-95-1.",
    },
    {
        id = "shell_58x42",
        en_name = "5.8x42mm Shell",
        en_desc = "Spent 5.8x42mm brown-lacquered steel casing.",
        vi_name = "Vỏ đạn 5.8x42mm",
        vi_desc = "Vỏ thép 5.8x42mm đã bắn.",
        ru_name = "Гильза 5,8x42 мм",
        ru_desc = "Стреляная стальная гильза 5,8x42 мм.",
    },
    {
        id = "ammo_58x42_reload",
        en_name = "5.8x42mm DBP87 (Reload)",
        en_desc = "Reload spent 5.8x42mm shell.",
        vi_name = "Đạn 5.8x42mm DBP87 (Nhồi lại)",
        vi_desc = "Nhồi lại vỏ đạn 5.8x42mm tại bàn chế tạo.",
        ru_name = "Патрон 5,8x42 мм DBP87 (переснаряжение)",
        ru_desc = "Переснаряжение: гильза 5,8x42 мм.",
    },
    {
        id = "ammo_762x39",
        en_name = "7.62x39mm PS (M43)",
        en_desc = "Iconic 7.62x39mm M43 intermediate cartridge with a steel-core bullet in an olive-lacquered tapered steel case. Fired by Vietnamese STV-380/215/022 rifles and Type 81-1.",
        vi_name = "Đạn 7.62x39mm PS (K56/M43)",
        vi_desc = "Đạn súng trường tấn công 7.62x39mm lõi thép vỏ sơn xanh ô-liu dùng cho dòng súng STV-380, STV-215, STV-022 và Kiểu 81-1.",
        ru_name = "Патрон 7,62x39 мм ПС (М43)",
        ru_desc = "Классический промежуточный патрон 7,62x39 мм со стальным сердечником для STV-380, STV-215, STV-022 и Тип 81-1.",
    },
    {
        id = "shell_762x39",
        en_name = "7.62x39mm Shell",
        en_desc = "Spent 7.62x39mm olive-lacquered steel casing.",
        vi_name = "Vỏ đạn 7.62x39mm",
        vi_desc = "Vỏ thép 7.62x39mm đã bắn.",
        ru_name = "Гильза 7,62x39 мм",
        ru_desc = "Стреляная стальная гильза 7,62x39 мм.",
    },
    {
        id = "ammo_762x39_reload",
        en_name = "7.62x39mm PS (M43) (Reload)",
        en_desc = "Reload spent 7.62x39mm shell.",
        vi_name = "Đạn 7.62x39mm PS (K56/M43) (Nhồi lại)",
        vi_desc = "Nhồi lại vỏ đạn 7.62x39mm tại bàn chế tạo.",
        ru_name = "Патрон 7,62x39 мм ПС (М43) (переснаряжение)",
        ru_desc = "Переснаряжение: гильза 7,62x39 мм.",
    },
    {
        id = "cn_qsz92",
        en_name = "QSZ-92 [5.8x42]",
        en_desc = "Standard Chinese Type 92 military sidearm feeding armor-piercing 5.8mm rounds at 1 AP out to range 3. Switchable in inventory to common 7.62mm TT surplus.",
        vi_name = "QSZ-92 [5.8x42]",
        vi_desc = "Súng ngắn quân dụng tiêu chuẩn QSZ-92 (Kiểu 92) bắn đạn xuyên giáp 5.8mm với 1 ĐHĐ ở tầm 3 ô. Đổi nhanh sang đạn TT thường trong kho.",
        ru_name = "QSZ-92 [5,8x42]",
        ru_desc = "Штатный армейский пистолет НОАК QSZ-92 под высокоскоростной боеприпас 5,8 мм. Переключение на патроны ТТ в инвентаре.",
    },
    {
        id = "cn_qcw05",
        en_name = "QCW-05 Suppressed [5.8mm]",
        en_desc = "PLA special-operations suppressed bullpup submachine gun with thick 50-round quad-stack rear mag. Fires stealthy 1-AP 4-round bursts that completely suppress enemy counterattacks; switchable to TT surplus.",
        vi_name = "QCW-05 Giảm thanh [5.8mm]",
        vi_desc = "Tiểu liên bullpup giảm thanh đặc chủng QCW-05 với hộp tiếp đạn 4 hàng phía sau tay nắm. Bắn loạt 4 viên chỉ 1 ĐHĐ và hoàn toàn vô hiệu hóa phản công; hỗ trợ đổi đạn TT.",
        ru_name = "QCW-05 [5,8 мм]",
        ru_desc = "Бесшумный булл-пап ПП спецназа НОАК QCW-05. Скрытные очереди из 4 выстрелов за 1 ОД, подавляющие ответный огонь.",
    },
    {
        id = "cn_type81",
        en_name = "Type 81-1 [7.62x39]",
        en_desc = "Iconic 7.62x39mm short-stroke piston Chinese classic with warm wood furniture and side-folding steel stock. Boasts 115 durability and overwatch counterattacks; switchable to vanilla AK surplus.",
        vi_name = "Kiểu 81-1 [7.62x39]",
        vi_desc = "Súng trường huyền thoại Kiểu 81-1 báng gập ốp gỗ cỡ đạn 7.62x39mm. Nổi tiếng siêu bền (115), có bắn phản đòn; đổi sang đạn AK thường chỉ với 1 chạm.",
        ru_name = "Тип 81-1 [7,62x39]",
        ru_desc = "Знаменитый китайский автомат Тип 81-1 под 7,62x39 мм со складным прикладом. Повышенная прочность (115) и ответный огонь.",
    },
    {
        id = "cn_qbz95",
        en_name = "QBZ-95-1 [5.8x42]",
        en_desc = "Signature PLA dark-polymer bullpup rifle firing high-velocity 5.8x42mm DBP87 rounds through an iconic integral carry-handle chassis. Accurate 4-round bursts out to range 6 ignore counterattacks; switchable to AK surplus.",
        vi_name = "QBZ-95-1 [5.8x42]",
        vi_desc = "Súng trường bullpup biểu tượng QBZ-95-1 dùng đạn tốc độ cao 5.8x42mm DBP87. Bắn loạt 4 viên tầm 6 ô xuyên giáp, bỏ qua phản công; hỗ trợ chuyển sang đạn AK thường.",
        ru_name = "QBZ-95-1 [5,8x42]",
        ru_desc = "Знаменитый китайский булл-пап автомат QBZ-95-1 калибра 5,8x42 мм. Очереди из 4 выстрелов на 6 клеток без ответного огня.",
    },
    {
        id = "cn_qbz191",
        en_name = "QBZ-191 [5.8x42]",
        en_desc = "Next-generation conventional PLA service rifle rendered from Norinco QBZ-191 368mm carbine hardware: full-length monolithic Picatinny top rail with flip-up iron sights, ribbed PLA polymer handguard, 30-round 5.8x42mm waffle magazine, and telescoping triangular-cutout buttstock. Superior 5.8x42mm armor penetration, 30% crit, and overwatch counterattacks.",
        vi_name = "QBZ-191 [5.8x42]",
        vi_desc = "Súng trường tấn công thế hệ mới Norinco QBZ-191 nòng 368mm: ray Picatinny liền khối toàn thân kèm thước ngắm-đầu ruồi bật gập, ốp lót tay polymer có gân, băng đạn 30 viên 5.8x42mm và báng rút khoét tam giác đặc trưng. Xuyên giáp 52%, 30% chí mạng và có bắn phản đòn.",
        ru_name = "QBZ-191 [5,8x42]",
        ru_desc = "Новейший автомат НОАК Norinco QBZ-191 со стволом 368 мм, сплошной планкой Пикатинни, складными механическими прицелами, ребристым полимерным цевьём, магазином 5,8x42 мм и телескопическим прикладом. 52% пробития брони, 30% крит и ответный огонь.",
    },
    {
        id = "cn_qbu88",
        en_name = "QBU-88 DMR [5.8x42]",
        en_desc = "Chinese bullpup designated marksman rifle with free-floated sniper barrel, bipod, and telescopic scope. Fires rapid 1-AP double taps out to range 7 with 46% crit; switchable to 7.62x54R.",
        vi_name = "QBU-88 [5.8x42]",
        vi_desc = "Súng bắn tỉa bullpup QBU-88 có chân chống và kính ngắm tầm xa. Điểm xạ 2 viên chỉ tốn 1 ĐHĐ ở tầm 7 ô với 46% chí mạng; có thể đổi sang đạn Mosin trong kho.",
        ru_name = "QBU-88 [5,8x42]",
        ru_desc = "Снайперская винтовка QBU-88 схемы булл-пап (5,8x42 мм). Быстрые двойки за 1 ОД на 7 клеток с шансом крита 46%.",
    },
    {
        id = "cn_qjb95",
        en_name = "QJB-95-1 LMG [5.8x42]",
        en_desc = "Heavy-barrel squad support variant of the QBZ-95 fitted with a 75-round drum magazine and front bipod. Unleashes devastating 6-round armor-piercing bursts out to range 6; switchable to AK surplus.",
        vi_name = "QJB-95-1 [5.8x42]",
        vi_desc = "Phiên bản trung liên yểm trợ hỏa lực QJB-95-1 gắn trống đạn tròn 75 viên và chân chống gập. Xả loạt 6 viên tầm 6 ô sát thương khủng khiếp; hỗ trợ chuyển sang đạn AK thường.",
        ru_name = "QJB-95-1 [5,8x42]",
        ru_desc = "Ручной пулемёт отделения НОАК QJB-95-1 с барабанным магазином на 75 патронов. Очереди по 6 выстрелов на 6 клеток с бронебойным уроном.",
    },
}

local STR_EN, STR_VI, STR_RU = {}, {}, {}
for _, item in ipairs(ITEMS_LOC) do
    STR_EN[#STR_EN + 1] = { item.id .. ".name", item.en_name }
    STR_EN[#STR_EN + 1] = { item.id .. ".description", item.en_desc }
    STR_VI[#STR_VI + 1] = { item.id .. ".name", item.vi_name }
    STR_VI[#STR_VI + 1] = { item.id .. ".description", item.vi_desc }
    STR_RU[#STR_RU + 1] = { item.id .. ".name", item.ru_name }
    STR_RU[#STR_RU + 1] = { item.id .. ".description", item.ru_desc }
end

-- Module Hooks (Idempotent)
ModAPI.onModule("lib.items.obj_list.ammo", function(list)
    local out, n = appendUniqueById(list, AMMO_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " caliber entry(s)")
    return out
end)

ModAPI.onModule("lib.items.obj_list.component", function(list)
    local out, n = appendUniqueById(list, COMPONENT_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " shell casing(s)")
    return out
end)

ModAPI.onModule("lib.items.obj_list.weapon", function(list)
    local out, n = appendUniqueById(list, WEAPON_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " firearm(s)")
    return out
end)

ModAPI.onModule("lib.battle.obj_list.weapon_human_list", function(list)
    local out, n = appendUniqueById(list, BATTLE_WEAPON_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " battle weapon profile(s)")
    return out
end)

ModAPI.onModule("lib.audio.obj_list.sound_list", function(list)
    local out, n = appendUniqueById(list, SOUND_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " Tarkov sound(s)")
    return out
end)

ModAPI.onModule("lib.recipe.obj_list.recipe_list", function(list)
    local out, n = appendUniqueById(list, RECIPE_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " workbench recipe(s)")
    return out
end)

local function upsertUnlockEntries(recipeList, unlocks, scaleLv, filterFn)
    if type(recipeList) ~= "table" then return 0 end
    local byId = {}
    for _, item in ipairs(recipeList) do
        if type(item) == "table" and item.id then byId[item.id] = item end
    end
    local count = 0
    for _, u in ipairs(unlocks) do
        if not filterFn or filterFn(u) then
            local lvl = scaleLv and math.max(1, math.min(10, math.ceil((tonumber(u.benchLevel) or 1) / 2))) or u.benchLevel
            local ex = byId[u.id]
            if ex then
                if ex._fwFallback or (tonumber(ex.benchLevel) or 1) ~= lvl then
                    ex.benchLevel = lvl
                end
                if u.isNeedUnlock ~= nil then ex.isNeedUnlock = u.isNeedUnlock end
                if u.isBuyBaseNpc ~= nil then ex.isBuyBaseNpc = u.isBuyBaseNpc end
                ex._fwFallback = nil
            else
                local entry = { id = u.id, benchLevel = lvl }
                if u.isNeedUnlock ~= nil then entry.isNeedUnlock = u.isNeedUnlock end
                if u.isBuyBaseNpc ~= nil then entry.isBuyBaseNpc = u.isBuyBaseNpc end
                recipeList[#recipeList + 1] = entry
                byId[u.id] = entry
                count = count + 1
            end
        end
    end
    if scaleLv and #recipeList > 1 then
        table.sort(recipeList, function(a, b)
            local la = tonumber(type(a) == "table" and a.benchLevel) or 1
            local lb = tonumber(type(b) == "table" and b.benchLevel) or 1
            if la ~= lb then return la < lb end
            return tostring(type(a) == "table" and a.id or "") < tostring(type(b) == "table" and b.id or "")
        end)
    end
    return count
end

ModAPI.onModule("lib.camp.obj_list.camp_bench_list", function(list)
    if type(list) ~= "table" then return list end
    for _, bench in ipairs(list) do
        if type(bench) == "table" and type(bench.recipeList) == "table" then
            if bench.id == "workbench" then
                local n = upsertUnlockEntries(bench.recipeList, WORKBENCH_UNLOCKS, false)
                ModAPI.log(MOD_ID .. ": unlocked " .. n .. " recipe(s) on workbench")
            elseif bench.id == "firearms_bench" then
                upsertUnlockEntries(bench.recipeList, WORKBENCH_UNLOCKS, true, function(u) return u.isNeedUnlock == true end)
            elseif bench.id == "ammo_bench" then
                upsertUnlockEntries(bench.recipeList, WORKBENCH_UNLOCKS, true, function(u) return u.isNeedUnlock ~= true end)
            end
        end
    end
    return list
end)

ModAPI.onModule("lib.base_npc.obj_list.product_repair_list", function(list)
    local out = appendUniqueById(list, REPAIR_ENTRIES)
    return out
end)

ModAPI.onModule("lib.shop.obj_list.shop_list", function(list)
    local out = appendUniqueById(list, SHOP_ENTRIES)
    return out
end)

ModAPI.onModule("lib.config.shop_config", function(cfg)
    if type(cfg) ~= "table" then return cfg end
    if type(cfg.cardTemplatesForObject) == "table" then
        for _, wId in ipairs(ALL_WEAPONS) do
            if cfg.cardTemplatesForObject[wId] == nil then
                cfg.cardTemplatesForObject[wId] = { cardId = "ui_shop_medium_card" }
            end
        end
        for _, aId in ipairs(ALL_AMMOS) do
            if cfg.cardTemplatesForObject[aId] == nil then
                cfg.cardTemplatesForObject[aId] = { cardId = "ui_shop_small_card" }
            end
        end
    end
    if type(cfg.shopObjectWeight) == "table" then
        for id, wt in pairs(SHOP_WEIGHTS) do
            if cfg.shopObjectWeight[id] == nil then
                cfg.shopObjectWeight[id] = wt
            end
        end
    end
    if type(cfg.categoryTable) == "table" then
        for _, catName in ipairs({ "battle", "battle2" }) do
            local catTbl = cfg.categoryTable[catName]
            if type(catTbl) == "table" then
                local existing = {}
                local maxKey = 0
                for k, slot in pairs(catTbl) do
                    if type(k) == "number" and k > maxKey then maxKey = k end
                    if type(slot) == "table" then
                        for _, id in ipairs(slot) do existing[id] = true end
                    end
                end
                for _, id in ipairs(SHOP_BATTLE_IDS) do
                    if not existing[id] then
                        maxKey = maxKey + 1
                        catTbl[maxKey] = { id }
                        existing[id] = true
                    end
                end
            end
        end
    end
    return cfg
end)

ModAPI.onModule("lib.base_npc.obj_list.product_buy_list", function(list)
    local out = appendUniqueById(list, TRADER_BUY_ENTRIES)
    return out
end)

local function isAsiaExpansionActive()
    return type(ModAPI) == "table" and type(ModAPI.hasMod) == "function" and ModAPI.hasMod("asia_world_expansion")
end

ModAPI.onModule("lib.base_npc.obj_list.trader_list", function(list)
    if type(list) ~= "table" then return list end
    if isAsiaExpansionActive() then
        ModAPI.log(MOD_ID .. ": asia_world_expansion active -> deferring regional trader distribution to expansion modpack")
        return list
    end
    local stocked = 0
    for _, trader in ipairs(list) do
        if type(trader) == "table" and type(trader.productList) == "table" then
            local hasAk, hasId = false, {}
            for _, pid in ipairs(trader.productList) do
                hasId[pid] = true
                if pid == "ak74_ammo" then hasAk = true end
            end
            if hasAk then
                local changed = false
                for _, addId in ipairs(STANDALONE_TRADER_IDS) do
                    if not hasId[addId] then
                        trader.productList[#trader.productList + 1] = addId
                        hasId[addId] = true
                        changed = true
                    end
                end
                if changed then stocked = stocked + 1 end
            end
        end
    end
    ModAPI.log(MOD_ID .. ": standalone mode -> stocked " .. stocked .. " vanilla trader(s)")
    return list
end)

ModAPI.onModule("lib.loot.obj_list.miniloc_loot_list", function(list)
    if type(list) ~= "table" then return list end
    if isAsiaExpansionActive() then
        return list
    end
    for _, entry in ipairs(list) do
        if type(entry) == "table" and type(entry.itemList) == "table" then
            local seen = {}
            for _, slot in ipairs(entry.itemList) do
                if type(slot) == "table" then
                    for _, drop in ipairs(slot) do
                        if type(drop) == "table" and drop.id then seen[drop.id] = true end
                    end
                end
            end
            for _, c in ipairs(CAL_LOOT_SPECS) do
                if seen[c.anchor] and not seen[c.ammoId] then
                    entry.itemList[#entry.itemList + 1] = { { id = c.ammoId, chance = c.chance, quantity = { c.qMin, c.qMax } } }
                    seen[c.ammoId] = true
                end
            end
        end
    end
    return list
end)

ModAPI.onModule("lib.lootbox.obj_list.lootbox_list", function(list)
    if type(list) ~= "table" then return list end
    for _, entry in ipairs(list) do
        if type(entry) == "table" and type(entry.itemList) == "table" then
            local seen, usesMass = {}, false
            for _, drop in ipairs(entry.itemList) do
                if type(drop) == "table" then
                    if drop.mass ~= nil or type(drop.quantity) == "number" then usesMass = true end
                    if drop.id then seen[drop.id] = true end
                end
            end
            for _, c in ipairs(CAL_LOOT_SPECS) do
                if seen[c.anchor] and not seen[c.ammoId] then
                    if usesMass then
                        entry.itemList[#entry.itemList + 1] = { id = c.ammoId, quantity = c.boxQty, chanceText = 0.07, mass = c.boxMass }
                    else
                        entry.itemList[#entry.itemList + 1] = { id = c.ammoId, chance = c.chance, quantity = { c.qMin, c.qMax } }
                    end
                    seen[c.ammoId] = true
                end
            end
        end
    end
    return list
end)

local function applyLocalizationPairs(tbl, pairsList)
    if type(tbl) ~= "table" then return tbl end
    local seen = {}
    for _, item in ipairs(tbl) do
        if type(item) == "table" and type(item[1]) == "string" then
            seen[item[1]] = true
        end
    end
    for _, pair in ipairs(pairsList) do
        if not seen[pair[1]] then
            tbl[#tbl + 1] = { pair[1], pair[2] }
            seen[pair[1]] = true
        end
    end
    return tbl
end

local EN_FALLBACK_LANGS = {
    "en", "en_v2", "br", "br_v2", "ch", "ch_v2", "ch_tr", "ch_tr_v2",
    "de", "de_v2", "es", "es_v2", "fr", "fr_v2", "id", "id_v2",
    "it", "it_v2", "ja", "ja_v2", "ko", "ko_v2",
}
for _, code in ipairs(EN_FALLBACK_LANGS) do
    ModAPI.onModule("lib.localization." .. code, function(tbl)
        local pairsList = (detectLang() == "vi") and STR_VI or STR_EN
        return applyLocalizationPairs(tbl, pairsList)
    end)
end
ModAPI.onModule("lib.localization.ru_v2", function(tbl)
    return applyLocalizationPairs(tbl, STR_RU)
end)

ModAPI.onGameBoot(function()
    local function syncStringsForLang()
        local lang = detectLang()
        if type(_G.strings) == "table" and tostring(_G.strings) ~= "<main>" then
            for _, item in ipairs(ITEMS_LOC) do
                local defName = (lang == "vi" and item.vi_name) or (lang == "ru" and item.ru_name) or item.en_name
                local defDesc = (lang == "vi" and item.vi_desc) or (lang == "ru" and item.ru_desc) or item.en_desc
                local cur = _G.strings[item.id]
                if type(cur) == "table" then
                    cur.name = defName
                    cur.description = defDesc
                elseif cur == nil then
                    _G.strings[item.id] = { name = defName, description = defDesc }
                end
            end
        end
        for _, wId in ipairs(ALL_WEAPONS) do
            if DUAL_AMMO_PROFILES[wId] then
                applyWeaponMode(wId, WEAPON_MODES[wId])
            end
        end
    end
    loadSavedModes()
    syncStringsForLang()
    _G["__" .. MOD_ID .. "_sync_lang"] = syncStringsForLang
end)

_G["__" .. MOD_ID .. "_switch_ammo"] = applyWeaponMode
ModAPI.log(MOD_ID .. ": initialized " .. #ALL_WEAPONS .. " firearm(s) + " .. #ALL_AMMOS .. " caliber(s)")
