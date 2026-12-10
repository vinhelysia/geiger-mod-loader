-- Vietnam Z111 & Resistance Arsenal v1.1.0
-- Compatible with Day R Survival 1.920.1.2+ (Windows PC & Android Geiger Offline, ModLoader v4.0, Lua 5.1)
-- Works standalone AND as a modular CurseForge-style dependency of asia_world_expansion + realistic_calibers.
local ModAPI = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

local unpack = table.unpack or unpack
local MOD_ID = "vn_z111_arsenal"

local ALL_WEAPONS = { "vn_k50m", "vn_sn9p", "vn_stv022", "vn_stv215", "vn_stv380", "vn_sbt12m7" }
local ALL_AMMOS = { "ammo_762x39", "ammo_127x108", "ammo_9x19_nato" }
local ALL_SHELLS = { "shell_762x39", "shell_127x108", "shell_9x19_nato" }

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
local SOUND_AMMO_SWITCH = "vn_ammo_switch"
local ASSET_MAP = {
    ["sound/android/weapon/vn_ammo_switch.ogg"] = "mods/vn_z111_arsenal/sounds/vn_ammo_switch.ogg",
    ["sound/android/weapon/vn_k50m_shot.ogg"] = "mods/vn_z111_arsenal/sounds/vn_k50m_shot.ogg",
    ["sound/android/weapon/vn_sn9p_shot.ogg"] = "mods/vn_z111_arsenal/sounds/vn_sn9p_shot.ogg",
    ["sound/android/weapon/vn_stv022_shot.ogg"] = "mods/vn_z111_arsenal/sounds/vn_stv022_shot.ogg",
    ["sound/android/weapon/vn_stv215_shot.ogg"] = "mods/vn_z111_arsenal/sounds/vn_stv215_shot.ogg",
    ["sound/android/weapon/vn_stv380_shot.ogg"] = "mods/vn_z111_arsenal/sounds/vn_stv380_shot.ogg",
    ["sound/android/weapon/vn_sbt12m7_shot.ogg"] = "mods/vn_z111_arsenal/sounds/vn_sbt12m7_shot.ogg",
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
    {
        id = "ammo_127x108",
        template = "ammo",
        imageFile = "ammo_127x108",
        rank = 5,
        weight = 132,
        costAfterDeath = 12,
        addTags = { "ammo_tag", "ammo_loot_tag" },
        events = {
            craft = {
                need = {
                    { "ammo_127x108", 1, true },
                    { "tools_tag", 1 },
                },
                give = {
                    { "gunpowder", 5 },
                    { "capsule", 1 },
                },
            },
        },
    },
    {
        id = "ammo_9x19_nato",
        template = "ammo",
        imageFile = "ammo_9x19_nato",
        rank = 3,
        weight = 12,
        costAfterDeath = 4,
        addTags = { "ammo_tag", "ammo_loot_tag" },
        events = {
            craft = {
                need = {
                    { "ammo_9x19_nato", 1, true },
                    { "tools_tag", 1 },
                },
                give = {
                    { "gunpowder", 1 },
                    { "capsule", 1 },
                },
            },
        },
    },
}

local COMPONENT_ENTRIES = {
    { id = "shell_762x39", template = "shell", imageFile = "shell_762x39", weight = 7 },
    { id = "shell_127x108", template = "shell", imageFile = "shell_127x108", weight = 62 },
    { id = "shell_9x19_nato", template = "shell", imageFile = "shell_9x19_nato", weight = 4 },
}

-- 2. Firearms (Inventory & Battle Stats)
local WEAPON_ENTRIES = {
    {
        id = "vn_k50m",
        template = "firearm_template",
        imageFile = "vn_k50m",
        rank = 2,
        weight = 3400,
        durabilityMax = 75,
        level = { "weapon", 42 },
        addTags = { "light_weapon", "not_package", "assault_rifle_tag" },
        ammo = { "tt_ammo", 2 },
        events = {
            usedInBattle = {
                depreciation = 1,
                give = {
                    {
                        "tt_shell",
                        { 0, 2 },
                    },
                },
            },
        },
    },
    {
        id = "vn_sn9p",
        template = "firearm_template",
        imageFile = "vn_sn9p",
        rank = 3,
        weight = 2700,
        durabilityMax = 85,
        level = { "weapon", 58 },
        addTags = { "light_weapon", "not_package", "assault_rifle_tag" },
        ammo = { "ammo_9x19_nato", 2 },
        events = {
            usedInBattle = {
                depreciation = 1,
                give = {
                    {
                        "shell_9x19_nato",
                        { 0, 2 },
                    },
                },
            },
        },
    },
    {
        id = "vn_stv022",
        template = "firearm_template",
        imageFile = "vn_stv022",
        rank = 3,
        weight = 2800,
        durabilityMax = 90,
        level = { "weapon", 64 },
        addTags = { "light_weapon", "not_package", "assault_rifle_tag" },
        ammo = { "ammo_762x39", 2 },
        events = {
            usedInBattle = {
                depreciation = 1,
                give = {
                    {
                        "shell_762x39",
                        { 0, 2 },
                    },
                },
            },
        },
    },
    {
        id = "vn_stv215",
        template = "firearm_template",
        imageFile = "vn_stv215",
        rank = 4,
        weight = 3700,
        durabilityMax = 105,
        level = { "weapon", 74 },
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
        id = "vn_stv380",
        template = "firearm_template",
        imageFile = "vn_stv380",
        rank = 4,
        weight = 4100,
        durabilityMax = 120,
        level = { "weapon", 82 },
        addTags = { "light_weapon", "not_package", "assault_rifle_tag" },
        ammo = { "ammo_762x39", 4 },
        events = {
            usedInBattle = {
                depreciation = 1,
                give = {
                    {
                        "shell_762x39",
                        { 0, 4 },
                    },
                },
            },
        },
    },
    {
        id = "vn_sbt12m7",
        template = "firearm_template",
        imageFile = "vn_sbt12m7",
        rank = 5,
        weight = 11800,
        durabilityMax = 90,
        level = { "weapon", 94 },
        addTags = { "heavy_weapon", "not_package", "rifle_tag" },
        ammo = { "ammo_127x108", 1 },
        events = {
            usedInBattle = {
                depreciation = 1,
                give = {
                    {
                        "shell_127x108",
                        { 0, 1 },
                    },
                },
            },
        },
    },
}

local BATTLE_WEAPON_ENTRIES = {
    {
        id = "vn_k50m",
        ap = 1,
        damage = { 155, 205 },
        isArmorPiercing = false,
        chanceCrit = 0.22,
        damageCrit = { 240, 315 },
        range = 3,
        destroyDurability = 2,
        iconFile = "vn_k50m_battle",
        traumaGroupId = "firearm",
        tagList = { "range_tag", "firearm_tag", "assault_rifle_tag" },
        effectList = {
            { id = "bleeding", chance = 0.18 },
        },
        animTable = { onAttack = { id = "projectile_attack", shotNum = 3, type = "smg", soundId = "vn_k50m_shot" } },
        isIgnoreCounterAttack = true,
    },
    {
        id = "vn_sn9p",
        ap = 1,
        damage = { 255, 325 },
        isArmorPiercing = true,
        chanceCrit = 0.26,
        damageCrit = { 390, 495 },
        range = 4,
        destroyDurability = 2,
        iconFile = "vn_sn9p_battle",
        traumaGroupId = "firearm",
        tagList = { "range_tag", "firearm_tag", "assault_rifle_tag" },
        effectList = {
            { id = "bleeding", chance = 0.22 },
        },
        animTable = { onAttack = { id = "projectile_attack", shotNum = 3, type = "smg", soundId = "vn_sn9p_shot" } },
        damageArmorMult = 0.3,
        isIgnoreCounterAttack = true,
    },
    {
        id = "vn_stv022",
        ap = 1,
        damage = { 295, 375 },
        isArmorPiercing = true,
        chanceCrit = 0.25,
        damageCrit = { 445, 565 },
        range = 4,
        destroyDurability = 2,
        iconFile = "vn_stv022_battle",
        traumaGroupId = "firearm",
        tagList = { "range_tag", "firearm_tag", "assault_rifle_tag" },
        effectList = {
            { id = "bleeding", chance = 0.26 },
        },
        animTable = { onAttack = { id = "projectile_attack", shotNum = 2, type = "assaultRifle", soundId = "vn_stv022_shot" } },
        damageArmorMult = 0.38,
        isIgnoreCounterAttack = true,
    },
    {
        id = "vn_stv215",
        ap = 2,
        damage = { 510, 640 },
        isArmorPiercing = true,
        chanceCrit = 0.26,
        damageCrit = { 765, 960 },
        range = 5,
        destroyDurability = 2,
        iconFile = "vn_stv215_battle",
        traumaGroupId = "firearm",
        tagList = { "range_tag", "firearm_tag", "assault_rifle_tag" },
        effectList = {
            { id = "bleeding", chance = 0.3 },
        },
        animTable = { onAttack = { id = "projectile_attack", shotNum = 3, type = "assaultRifle", soundId = "vn_stv215_shot" } },
        damageArmorMult = 0.44,
        isIgnoreCounterAttack = true,
    },
    {
        id = "vn_stv380",
        ap = 2,
        damage = { 635, 795 },
        isArmorPiercing = true,
        chanceCrit = 0.28,
        damageCrit = { 950, 1190 },
        range = 6,
        destroyDurability = 2,
        iconFile = "vn_stv380_battle",
        traumaGroupId = "firearm",
        tagList = { "range_tag", "firearm_tag", "assault_rifle_tag" },
        effectList = {
            { id = "bleeding", chance = 0.34 },
        },
        animTable = { onAttack = { id = "projectile_attack", shotNum = 4, type = "assaultRifle", soundId = "vn_stv380_shot" } },
        damageArmorMult = 0.5,
        isCounterAttack = true,
    },
    {
        id = "vn_sbt12m7",
        ap = 2,
        damage = { 940, 1180 },
        isArmorPiercing = true,
        chanceCrit = 0.52,
        damageCrit = { 1650, 2070 },
        range = 8,
        destroyDurability = 2,
        iconFile = "vn_sbt12m7_battle",
        traumaGroupId = "firearm",
        tagList = { "range_tag", "firearm_tag", "rifle_tag" },
        effectList = {
            { id = "bleeding", chance = 0.55 },
        },
        animTable = { onAttack = { id = "projectile_attack", shotNum = 1, type = "rifle", soundId = "vn_sbt12m7_shot" } },
        damageArmorMult = 0.82,
    },
}

local SOUND_ENTRIES = {
    { id = "vn_ammo_switch", pathFile = "sound/android/weapon/vn_ammo_switch.ogg" },
    { id = "vn_k50m_shot", pathFile = "sound/android/weapon/vn_k50m_shot.ogg" },
    { id = "vn_sn9p_shot", pathFile = "sound/android/weapon/vn_sn9p_shot.ogg" },
    { id = "vn_stv022_shot", pathFile = "sound/android/weapon/vn_stv022_shot.ogg" },
    { id = "vn_stv215_shot", pathFile = "sound/android/weapon/vn_stv215_shot.ogg" },
    { id = "vn_stv380_shot", pathFile = "sound/android/weapon/vn_stv380_shot.ogg" },
    { id = "vn_sbt12m7_shot", pathFile = "sound/android/weapon/vn_sbt12m7_shot.ogg" },
}

-- 3. 1-Tap Durability-Preserving Dual-Ammo Switcher (EN / VI / RU)
local WEAPON_MODES = {}
local DUAL_AMMO_PROFILES = {
    vn_k50m = {
        shots = 3,
        en_base = "K-50M SMG",
        vi_base = "Tiểu liên K-50M",
        ru_base = "ПП К-50М",
        ap = {
            ammoId = "tt_ammo",
            shellId = "tt_shell",
            ammoConsume = 2,
            en_suffix = " [7.62x25]",
            vi_suffix = " [7.62x25]",
            ru_suffix = " [7,62x25]",
            en_btn = "Load 9x18 PM Surplus",
            vi_btn = "Nạp đạn 9x18 PM",
            ru_btn = "Зарядить 9x18 ПМ",
            battle = {
                ap = 1,
                damage = { 155, 205 },
                isArmorPiercing = false,
                chanceCrit = 0.22,
                damageCrit = { 240, 315 },
                range = 3,
                traumaGroupId = "firearm",
                effectChance = 0.18,
            },
        },
        surplus = {
            ammoId = "tt_ammo",
            shellId = "tt_shell",
            ammoConsume = 2,
            en_suffix = " [9x18 PM]",
            vi_suffix = " [9x18 PM]",
            ru_suffix = " [9x18 ПМ]",
            en_btn = "Load 7.62x25 TT",
            vi_btn = "Nạp đạn 7.62x25 TT",
            ru_btn = "Зарядить 7,62x25",
            battle = {
                ap = 1,
                damage = { 140, 185 },
                isArmorPiercing = false,
                chanceCrit = 0.2,
                damageCrit = { 215, 285 },
                range = 3,
                traumaGroupId = "firearm",
                effectChance = 0.16,
            },
        },
    },
    vn_sn9p = {
        shots = 3,
        en_base = "SN-9P SMG",
        vi_base = "Tiểu liên SN-9P",
        ru_base = "ПП SN-9P",
        ap = {
            ammoId = "ammo_9x19_nato",
            shellId = "shell_9x19_nato",
            ammoConsume = 2,
            en_suffix = " [9x19mm]",
            vi_suffix = " [9x19mm]",
            ru_suffix = " [9x19]",
            en_btn = "Load 7.62 TT Surplus",
            vi_btn = "Nạp đạn 7.62 TT",
            ru_btn = "Зарядить 7,62 ТТ",
            battle = {
                ap = 1,
                damage = { 255, 325 },
                isArmorPiercing = true,
                damageArmorMult = 0.3,
                chanceCrit = 0.26,
                damageCrit = { 390, 495 },
                range = 4,
                traumaGroupId = "firearm",
                effectChance = 0.22,
            },
        },
        surplus = {
            ammoId = "tt_ammo",
            shellId = "tt_shell",
            ammoConsume = 2,
            en_suffix = " [TT Surplus]",
            vi_suffix = " [Đạn TT]",
            ru_suffix = " [7,62 ТТ]",
            en_btn = "Load 9x19mm",
            vi_btn = "Nạp đạn 9x19mm",
            ru_btn = "Зарядить 9x19",
            battle = {
                ap = 1,
                damage = { 215, 275 },
                isArmorPiercing = false,
                chanceCrit = 0.2,
                damageCrit = { 325, 415 },
                range = 3,
                traumaGroupId = "firearm",
                effectChance = 0.18,
            },
        },
    },
    vn_stv022 = {
        shots = 2,
        en_base = "STV-022 Carbine",
        vi_base = "Súng trường STV-022",
        ru_base = "Карабин STV-022",
        ap = {
            ammoId = "ammo_762x39",
            shellId = "shell_762x39",
            ammoConsume = 2,
            en_suffix = " [7.62x39]",
            vi_suffix = " [7.62x39]",
            ru_suffix = " [7,62x39]",
            en_btn = "Load 5.45 AK Surplus",
            vi_btn = "Nạp đạn AK thường",
            ru_btn = "Зарядить патрон АК",
            battle = {
                ap = 1,
                damage = { 295, 375 },
                isArmorPiercing = true,
                damageArmorMult = 0.38,
                chanceCrit = 0.25,
                damageCrit = { 445, 565 },
                range = 4,
                traumaGroupId = "firearm",
                effectChance = 0.26,
            },
        },
        surplus = {
            ammoId = "ak74_ammo",
            shellId = "ak74_shell",
            ammoConsume = 2,
            en_suffix = " [AK Surplus]",
            vi_suffix = " [Đạn AK]",
            ru_suffix = " [АК об.]",
            en_btn = "Load 7.62x39mm",
            vi_btn = "Nạp đạn 7.62x39mm",
            ru_btn = "Зарядить 7,62x39",
            battle = {
                ap = 1,
                damage = { 250, 320 },
                isArmorPiercing = false,
                chanceCrit = 0.19,
                damageCrit = { 365, 465 },
                range = 4,
                traumaGroupId = "firearm",
                effectChance = 0.22,
            },
        },
    },
    vn_stv215 = {
        shots = 3,
        en_base = "STV-215 Carbine",
        vi_base = "Súng trường STV-215",
        ru_base = "Автомат STV-215",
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
                damage = { 510, 640 },
                isArmorPiercing = true,
                damageArmorMult = 0.44,
                chanceCrit = 0.26,
                damageCrit = { 765, 960 },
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
                damage = { 435, 550 },
                isArmorPiercing = false,
                chanceCrit = 0.2,
                damageCrit = { 630, 800 },
                range = 5,
                traumaGroupId = "firearm",
                effectChance = 0.24,
            },
        },
    },
    vn_stv380 = {
        shots = 4,
        en_base = "STV-380",
        vi_base = "STV-380",
        ru_base = "STV-380",
        ap = {
            ammoId = "ammo_762x39",
            shellId = "shell_762x39",
            ammoConsume = 4,
            en_suffix = " [7.62x39]",
            vi_suffix = " [7.62x39]",
            ru_suffix = " [7,62x39]",
            en_btn = "Load 5.45 AK Surplus",
            vi_btn = "Nạp đạn AK thường",
            ru_btn = "Зарядить патрон АК",
            battle = {
                ap = 2,
                damage = { 635, 795 },
                isArmorPiercing = true,
                damageArmorMult = 0.5,
                chanceCrit = 0.28,
                damageCrit = { 950, 1190 },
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
            en_btn = "Load 7.62x39mm",
            vi_btn = "Nạp đạn 7.62x39mm",
            ru_btn = "Зарядить 7,62x39",
            battle = {
                ap = 2,
                damage = { 540, 680 },
                isArmorPiercing = false,
                chanceCrit = 0.21,
                damageCrit = { 785, 985 },
                range = 5,
                traumaGroupId = "firearm",
                effectChance = 0.28,
            },
        },
    },
    vn_sbt12m7 = {
        shots = 1,
        en_base = "SBT-12M7",
        vi_base = "SBT-12M7",
        ru_base = "SBT-12M7",
        ap = {
            ammoId = "ammo_127x108",
            shellId = "shell_127x108",
            ammoConsume = 1,
            en_suffix = " [12.7x108]",
            vi_suffix = " [12.7x108]",
            ru_suffix = " [12,7x108]",
            en_btn = "Load 7.62x54R Surplus",
            vi_btn = "Nạp đạn Mosin 7.62x54R",
            ru_btn = "Зарядить 7,62x54R",
            battle = {
                ap = 2,
                damage = { 940, 1180 },
                isArmorPiercing = true,
                damageArmorMult = 0.82,
                chanceCrit = 0.52,
                damageCrit = { 1650, 2070 },
                range = 8,
                traumaGroupId = "firearm",
                effectChance = 0.55,
            },
        },
        surplus = {
            ammoId = "mosin_ammo",
            shellId = "mosin_shell",
            ammoConsume = 3,
            en_suffix = " [7.62x54R]",
            vi_suffix = " [Mosin]",
            ru_suffix = " [7,62x54R]",
            en_btn = "Load 12.7x108mm API",
            vi_btn = "Nạp đạn 12.7x108mm",
            ru_btn = "Зарядить 12,7x108",
            battle = {
                ap = 2,
                damage = { 760, 950 },
                isArmorPiercing = true,
                damageArmorMult = 0.55,
                chanceCrit = 0.42,
                damageCrit = { 1320, 1650 },
                range = 8,
                traumaGroupId = "firearm",
                effectChance = 0.42,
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
        id = "ammo_127x108",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 18,
            sound = "craft",
            spendTime = 15,
            give = {
                { "ammo_127x108", 4, 0 },
            },
            need = {
                { "lead", 22, true },
                { "steel", 2, true },
                { "gunpowder", 22, true },
                { "capsule", 4, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "ammo_127x108_reload",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 4,
            sound = "craft",
            spendTime = 4,
            give = {
                { "ammo_127x108", 1, 0 },
            },
            need = {
                { "shell_127x108", 1, true },
                { "lead", 4, true },
                { "gunpowder", 5, true },
                { "capsule", 1, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "ammo_9x19_nato",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 6,
            sound = "craft",
            spendTime = 9,
            give = {
                { "ammo_9x19_nato", 12, 0 },
            },
            need = {
                { "lead", 10, true },
                { "scrap_metal", 2, true },
                { "gunpowder", 9, true },
                { "capsule", 12, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "ammo_9x19_nato_reload",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 2,
            sound = "craft",
            spendTime = 4,
            give = {
                { "ammo_9x19_nato", 1, 0 },
            },
            need = {
                { "shell_9x19_nato", 1, true },
                { "lead", 1, true },
                { "gunpowder", 1, true },
                { "capsule", 1, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "vn_k50m",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 260,
            sound = "carbuild",
            spendTime = 50,
            give = {
                { "vn_k50m", 1, 0 },
            },
            need = {
                { "metal_plate", 3, true },
                { "plank", 1, true },
                { "coil", 3, true },
                { "screw", 4, true },
                { "weapons_parts", 2, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "vn_sn9p",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 520,
            sound = "carbuild",
            spendTime = 55,
            give = {
                { "vn_sn9p", 1, 0 },
            },
            need = {
                { "steel", 3, true },
                { "aluminium", 2, true },
                { "coil", 3, true },
                { "screw", 5, true },
                { "weapons_parts", 3, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "vn_stv022",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 640,
            sound = "carbuild",
            spendTime = 60,
            give = {
                { "vn_stv022", 1, 0 },
            },
            need = {
                { "steel", 3, true },
                { "aluminium", 2, true },
                { "coil", 3, true },
                { "screw", 5, true },
                { "weapons_parts", 3, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "vn_stv215",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 840,
            sound = "carbuild",
            spendTime = 65,
            give = {
                { "vn_stv215", 1, 0 },
            },
            need = {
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
        id = "vn_stv380",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 1120,
            sound = "carbuild",
            spendTime = 75,
            give = {
                { "vn_stv380", 1, 0 },
            },
            need = {
                { "titan", 1, true },
                { "steel", 4, true },
                { "aluminium", 3, true },
                { "coil", 5, true },
                { "screw", 6, true },
                { "weapons_parts", 5, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "vn_sbt12m7",
        tagList = { "weapon", "workbench_tag" },
        craft = {
            exp = 1580,
            sound = "carbuild",
            spendTime = 100,
            give = {
                { "vn_sbt12m7", 1, 0 },
            },
            need = {
                { "titan", 4, true },
                { "steel", 6, true },
                { "aluminium", 4, true },
                { "coil", 4, true },
                { "screw", 8, true },
                { "weapons_parts", 7, true },
                { "tools_tag", 1 },
            },
        },
    },
}

local WORKBENCH_UNLOCKS = {
    { id = "ammo_9x19_nato", benchLevel = 8 },
    { id = "ammo_9x19_nato_reload", benchLevel = 8 },
    { id = "ammo_762x39", benchLevel = 10 },
    { id = "ammo_762x39_reload", benchLevel = 10 },
    { id = "ammo_127x108", benchLevel = 17 },
    { id = "ammo_127x108_reload", benchLevel = 17 },
    { id = "vn_k50m", benchLevel = 8, isNeedUnlock = true, isBuyBaseNpc = true },
    { id = "vn_sn9p", benchLevel = 11, isNeedUnlock = true, isBuyBaseNpc = true },
    { id = "vn_stv022", benchLevel = 12, isNeedUnlock = true, isBuyBaseNpc = true },
    { id = "vn_stv215", benchLevel = 14, isNeedUnlock = true, isBuyBaseNpc = true },
    { id = "vn_stv380", benchLevel = 16, isNeedUnlock = true, isBuyBaseNpc = true },
    { id = "vn_sbt12m7", benchLevel = 20, isNeedUnlock = true, isBuyBaseNpc = true },
}

local REPAIR_ENTRIES = {
    { id = "vn_k50m", itemWorth = 3400 },
    { id = "vn_sn9p", itemWorth = 5200 },
    { id = "vn_stv022", itemWorth = 6000 },
    { id = "vn_stv215", itemWorth = 7800 },
    { id = "vn_stv380", itemWorth = 9400 },
    { id = "vn_sbt12m7", itemWorth = 14200 },
}

local SHOP_ENTRIES = {
    { id = "ammo_762x39", item = { "ammo_762x39", 60 }, textId = { "ammo_762x39", "description" }, needCaps = 45 },
    { id = "ammo_127x108", item = { "ammo_127x108", 15 }, textId = { "ammo_127x108", "description" }, needCaps = 75 },
    { id = "ammo_9x19_nato", item = { "ammo_9x19_nato", 80 }, textId = { "ammo_9x19_nato", "description" }, needCaps = 35 },
    { id = "vn_k50m", item = { "vn_k50m", 1 }, textId = { "vn_k50m", "description" }, needCaps = 390 },
    { id = "vn_sn9p", item = { "vn_sn9p", 1 }, textId = { "vn_sn9p", "description" }, needCaps = 540 },
    { id = "vn_stv022", item = { "vn_stv022", 1 }, textId = { "vn_stv022", "description" }, needCaps = 620 },
    { id = "vn_stv215", item = { "vn_stv215", 1 }, textId = { "vn_stv215", "description" }, needCaps = 760 },
    { id = "vn_stv380", item = { "vn_stv380", 1 }, textId = { "vn_stv380", "description" }, needCaps = 920 },
    { id = "vn_sbt12m7", item = { "vn_sbt12m7", 1 }, textId = { "vn_sbt12m7", "description" }, needCaps = 1240 },
}

local SHOP_WEIGHTS = {
    vn_k50m = 110,
    vn_sn9p = 111,
    vn_stv022 = 112,
    vn_stv215 = 113,
    vn_stv380 = 114,
    vn_sbt12m7 = 115,
    ammo_762x39 = 30,
    ammo_127x108 = 31,
    ammo_9x19_nato = 32,
}

local SHOP_BATTLE_IDS = {}
for _, wId in ipairs(ALL_WEAPONS) do SHOP_BATTLE_IDS[#SHOP_BATTLE_IDS + 1] = wId end
for _, aId in ipairs(ALL_AMMOS) do SHOP_BATTLE_IDS[#SHOP_BATTLE_IDS + 1] = aId end

local TRADER_BUY_ENTRIES = {
    { id = "ammo_762x39", quantity = 400, traderBuyMult = 2 },
    { id = "ammo_127x108", quantity = 55, traderBuyMult = 3 },
    { id = "ammo_9x19_nato", quantity = 420, traderBuyMult = 2 },
    {
        id = "vn_k50m",
        quantity = 1,
        itemWorth = 2400,
        reputationLevel = 1,
        traderBuyMult = 2,
    },
    {
        id = "vn_sn9p",
        quantity = 1,
        itemWorth = 3600,
        reputationLevel = 1,
        traderBuyMult = 2,
    },
    {
        id = "vn_stv022",
        quantity = 1,
        itemWorth = 4200,
        reputationLevel = 1,
        traderBuyMult = 2,
    },
    {
        id = "vn_stv215",
        quantity = 1,
        itemWorth = 5400,
        reputationLevel = 2,
        traderBuyMult = 2,
    },
    {
        id = "vn_stv380",
        quantity = 1,
        itemWorth = 6800,
        reputationLevel = 2,
        traderBuyMult = 2,
    },
    {
        id = "vn_sbt12m7",
        quantity = 1,
        itemWorth = 9800,
        reputationLevel = 3,
        traderBuyMult = 2,
    },
    { id = "recipe_vn_k50m", item = { "vn_k50m", 1 }, recipe = { "vn_k50m" }, quantity = 1, itemWorth = 1500, reputationLevel = 1, traderBuyMult = 2 },
    { id = "recipe_vn_sn9p", item = { "vn_sn9p", 1 }, recipe = { "vn_sn9p" }, quantity = 1, itemWorth = 2100, reputationLevel = 1, traderBuyMult = 2 },
    { id = "recipe_vn_stv022", item = { "vn_stv022", 1 }, recipe = { "vn_stv022" }, quantity = 1, itemWorth = 2400, reputationLevel = 1, traderBuyMult = 2 },
    { id = "recipe_vn_stv215", item = { "vn_stv215", 1 }, recipe = { "vn_stv215" }, quantity = 1, itemWorth = 2800, reputationLevel = 2, traderBuyMult = 2 },
    { id = "recipe_vn_stv380", item = { "vn_stv380", 1 }, recipe = { "vn_stv380" }, quantity = 1, itemWorth = 3300, reputationLevel = 2, traderBuyMult = 2 },
    { id = "recipe_vn_sbt12m7", item = { "vn_sbt12m7", 1 }, recipe = { "vn_sbt12m7" }, quantity = 1, itemWorth = 4200, reputationLevel = 3, traderBuyMult = 2 },
}

local STANDALONE_TRADER_IDS = {}
for _, aId in ipairs(ALL_AMMOS) do STANDALONE_TRADER_IDS[#STANDALONE_TRADER_IDS + 1] = aId end
for _, wId in ipairs(ALL_WEAPONS) do STANDALONE_TRADER_IDS[#STANDALONE_TRADER_IDS + 1] = wId end
for _, wId in ipairs(ALL_WEAPONS) do STANDALONE_TRADER_IDS[#STANDALONE_TRADER_IDS + 1] = "recipe_" .. wId end

local CAL_LOOT_SPECS = {
    {
        ammoId = "ammo_762x39",
        anchor = "ak74_ammo",
        chance = 0.42,
        qMin = 6,
        qMax = 18,
        boxQty = 25,
        boxMass = 105,
    },
    {
        ammoId = "ammo_127x108",
        anchor = "mosin_ammo",
        chance = 0.14,
        qMin = 2,
        qMax = 5,
        boxQty = 6,
        boxMass = 45,
    },
    {
        ammoId = "ammo_9x19_nato",
        anchor = "tt_ammo",
        chance = 0.34,
        qMin = 6,
        qMax = 16,
        boxQty = 24,
        boxMass = 85,
    },
}

-- 5. Localization (EN / VI / RU)
local ITEMS_LOC = {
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
        id = "ammo_127x108",
        en_name = "12.7x108mm B-32 API",
        en_desc = "Massive 12.7x108mm armor-piercing incendiary anti-materiel cartridge fired by the Vietnamese Z111 SBT-12M7 heavy sniper rifle.",
        vi_name = "Đạn 12.7x108mm B-32 Xuyên Cháy",
        vi_desc = "Đạn công phá hạng nặng 12.7x108mm đầu đen-đỏ xuyên giáp gây cháy dùng cho súng bắn tỉa hạng nặng SBT-12M7.",
        ru_name = "Патрон 12,7x108 мм Б-32 БЗ",
        ru_desc = "Крупнокалиберный бронебойно-зажигательный патрон 12,7x108 мм для антиматериальной винтовки SBT-12M7.",
    },
    {
        id = "shell_127x108",
        en_name = "12.7x108mm Shell",
        en_desc = "Huge spent 12.7x108mm bimetallic casing.",
        vi_name = "Vỏ đạn 12.7x108mm",
        vi_desc = "Vỏ đồng thau 12.7x108mm cỡ đại đã bắn.",
        ru_name = "Гильза 12,7x108 мм",
        ru_desc = "Массивная стреляная гильза 12,7x108 мм.",
    },
    {
        id = "ammo_127x108_reload",
        en_name = "12.7x108mm B-32 API (Reload)",
        en_desc = "Reload spent 12.7x108mm shell.",
        vi_name = "Đạn 12.7x108mm B-32 Xuyên Cháy (Nhồi lại)",
        vi_desc = "Nhồi lại vỏ đạn 12.7x108mm tại bàn chế tạo.",
        ru_name = "Патрон 12,7x108 мм Б-32 БЗ (переснаряжение)",
        ru_desc = "Переснаряжение: гильза 12,7x108 мм.",
    },
    {
        id = "ammo_9x19_nato",
        en_name = "9x19mm Parabellum",
        en_desc = "Widely adopted 9x19mm pistol and submachine-gun cartridge chambered for the Vietnamese Z111 SN-9P tactical SMG.",
        vi_name = "Đạn 9x19mm Parabellum",
        vi_desc = "Đạn tiêu chuẩn 9x19mm dùng cho tiểu liên chiến thuật SN-9P của Nhà máy Z111 và nhiều loại súng ngắn.",
        ru_name = "Патрон 9x19 мм Парабеллум",
        ru_desc = "Распространённый пистолетный патрон 9x19 мм для пистолета-пулемёта SN-9P и западных пистолетов.",
    },
    {
        id = "shell_9x19_nato",
        en_name = "9x19mm Brass Shell",
        en_desc = "Spent 9x19mm Parabellum brass casing.",
        vi_name = "Vỏ đạn 9x19mm",
        vi_desc = "Vỏ đồng 9x19mm đã bắn.",
        ru_name = "Гильза 9x19 мм",
        ru_desc = "Стреляная латунная гильза 9x19 мм.",
    },
    {
        id = "ammo_9x19_nato_reload",
        en_name = "9x19mm Parabellum (Reload)",
        en_desc = "Reload spent 9x19mm brass shell.",
        vi_name = "Đạn 9x19mm Parabellum (Nhồi lại)",
        vi_desc = "Nhồi lại vỏ đạn 9x19mm tại bàn chế tạo.",
        ru_name = "Патрон 9x19 мм Парабеллум (переснаряжение)",
        ru_desc = "Переснаряжение: гильза 9x19 мм.",
    },
    {
        id = "vn_k50m",
        en_name = "K-50M SMG [7.62x25]",
        en_desc = "Iconic Vietnamese jungle conversion of the PPSh-41/Type 50 with shortened perforated shroud, AK pistol grip, and French sliding wire stock. Fires swift 1-AP 3-round bursts without triggering counterattacks; switches between 7.62x25mm TT and 9x18mm PM when realistic_calibers is active.",
        vi_name = "Tiểu liên K-50M [7.62x25]",
        vi_desc = "Tiểu liên huyền thoại cải biên từ K-50/PPSh-41 với nòng cắt ngắn tản nhiệt lỗ, tay nắm kiểu AK và báng rút dây thép. Xả 3 viên chỉ tốn 1 ĐHĐ và bỏ qua phản công; đổi được giữa đạn 7.62x25mm TT và 9x18mm PM khi cài realistic_calibers.",
        ru_name = "ПП К-50М [7,62x25]",
        ru_desc = "Легендарный вьетнамский ПП с укороченным кожухом, пистолетной рукояткой АК и выдвижным прикладом. Очереди по 3 выстрела за 1 ОД без ответного огня; с realistic_calibers поддерживает 7,62x25 и 9x18 ПМ.",
    },
    {
        id = "vn_sn9p",
        en_name = "SN-9P SMG [9x19mm]",
        en_desc = "Compact Z111 Factory 9x19mm submachine gun featuring a full Picatinny top rail, folding tubular stock, and 30-round stick mag. Switchable in inventory between 9x19mm AP and 7.62mm TT surplus.",
        vi_name = "Tiểu liên SN-9P [9x19mm]",
        vi_desc = "Tiểu liên 9x19mm hiện đại do Nhà máy Z111 chế tạo với ray Picatinny trên thân và báng gập thép ống. Bắn 3 viên 1 ĐHĐ, bỏ qua phản công; chuyển nhanh giữa đạn 9x19mm và đạn TT trong kho.",
        ru_name = "ПП SN-9P [9x19]",
        ru_desc = "Компактный вьетнамский ПП 9x19 мм производства завода Z111 с планкой Пикатинни. Переключается в инвентаре между 9x19 мм и патронами ТТ.",
    },
    {
        id = "vn_stv022",
        en_name = "STV-022 Carbine [7.62x39]",
        en_desc = "Stockless ultra-compact 7.62x39mm Z111 close-quarters carbine engineered for armored vehicle crews and jungle tunnel sweeps. Fast 1-AP double taps ignore counterattacks; switchable to vanilla AK surplus.",
        vi_name = "Súng trường STV-022 [7.62x39]",
        vi_desc = "Phiên bản STV siêu gọn không báng cỡ nòng 7.62x39mm do Nhà máy Z111 thiết kế cho đặc công và kíp xe bọc thép. Bắn điểm xạ 2 viên chỉ 1 ĐHĐ và bỏ qua phản công; đổi sang đạn AK thường chỉ với 1 chạm.",
        ru_name = "Карабин STV-022 [7,62x39]",
        ru_desc = "Сверхкомпактный карабин 7,62x39 мм без приклада от завода Z111. Двойки за 1 ОД без ответного огня; переключение на штатные патроны АК.",
    },
    {
        id = "vn_stv215",
        en_name = "STV-215 Carbine [7.62x39]",
        en_desc = "Z111 Factory folding-stock 215mm carbine with full Picatinny dust cover and steel AK mags. Rugged tropical reliability with 3-round armor-piercing bursts that ignore counterattacks; switchable to AK surplus.",
        vi_name = "Súng trường STV-215 [7.62x39]",
        vi_desc = "Súng trường carbine nòng 215mm báng gập của Nhà máy Z111 trang bị ray Picatinny trên nắp hộp khóa nòng. Bền bỉ trong rừng mưa, bắn loạt 3 viên xuyên giáp bỏ qua phản công; hỗ trợ đổi đạn AK.",
        ru_name = "Автомат STV-215 [7,62x39]",
        ru_desc = "Вьетнамский укороченный автомат STV-215 калибра 7,62x39 мм со складным прикладом. Бронебойные очереди по 3 выстрела без ответного огня.",
    },
    {
        id = "vn_stv380",
        en_name = "STV-380 [7.62x39]",
        en_desc = "Flagship Vietnamese standard-issue 7.62x39mm service rifle built by Z111 Factory. Pairs a milled steel receiver, olive ribbed handguard, and folding stock for 120 durability, overwatch counterattacks, and heavy 4-round bursts.",
        vi_name = "STV-380 [7.62x39]",
        vi_desc = "Súng trường tiêu chuẩn chủ lực cỡ 7.62x39mm do Nhà máy Z111 sản xuất. Độ bền vượt trội (120), có bắn phản đòn và xả loạt 4 viên xuyên giáp tầm 6 ô; đổi sang đạn AK thường trong kho chỉ với 1 chạm.",
        ru_name = "STV-380 [7,62x39]",
        ru_desc = "Флагманский вьетнамский автомат STV-380 калибра 7,62x39 мм производства Z111. Прочность 120, ответный огонь и бронебойные очереди по 4 выстрела на 6 клеток.",
    },
    {
        id = "vn_sbt12m7",
        en_name = "SBT-12M7 [12.7x108]",
        en_desc = "Heavy Vietnamese Z111 Factory 12.7x108mm bolt-action anti-materiel sniper rifle with fluted barrel and massive baffle brake. Punches straight through bandit fortress armor at range 8 (52% crit); emergency-switchable to 3x 7.62x54R.",
        vi_name = "SBT-12M7 [12.7x108]",
        vi_desc = "Súng bắn tỉa công phá cỡ nòng 12.7x108mm do Nhà máy Z111 phát triển. Xuyên phá 82% giáp ở tầm tối đa 8 ô với 52% chí mạng; có chế độ chuyển khẩn cấp sang bắn chụm 3 viên đạn Mosin trong kho.",
        ru_name = "SBT-12M7 [12,7x108]",
        ru_desc = "Крупнокалиберная вьетнамская винтовка SBT-12M7 (12,7x108 мм) завода Z111. Пробивает 82% брони на дальности 8 клеток (крит 52%); резервный режим 7,62x54R.",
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
