-- Factory Boss: Tagilla & Scav Raiders (v1.2.2)
-- Adds Escape from Tarkov's Factory Boss Tagilla and dual-weapon Scav raiders to Production Workshop, Factory, and Production Plant (Zavod) locations.
-- Bots fire AKs, Saiga-12, and MP / IZH shotguns from afar, and switch to Tagilla's Sledgehammer in close quarters.
-- Compatible with build 1.920.1.2+ on Windows PC & Android (Geiger Mod Loader v3/v4, Lua 5.1).

local ModAPI = (...) or _G.ModAPI
local MOD_ID = "factory_tagilla_raid"

local WORKPLACE_MAPS = {
    "workplace_m1", "workplace_m2", "workplace_m3", "workplace_m4", "workplace_m5",
    "workplace_m6", "workplace_m7", "workplace_m8", "workplace_m9", "workplace_m10",
}

local FACTORY_MAPS = {
    "factory_m1", "factory_m2", "factory_m3", "factory_m4", "factory_m5",
    "factory_m6", "factory_m7", "factory_m8", "factory_m9", "factory_m10",
}

local ZAVOD_MAPS = {
    "zavod_m1", "zavod_m2", "zavod_m3", "zavod_m4", "zavod_m5",
    "zavod_m6", "zavod_m7", "zavod_m8", "zavod_m9", "zavod_m10",
}

local DUAL_BOT_IDS = {
    tagilla_boss_saiga = true,
    tagilla_boss_ak = true,
    factory_scav_ak = true,
    factory_scav_mp = true,
    factory_scav_shotgun = true,
}

local ASSET_MAP = {
    ["image/items/tagilla_sledgehammer.png"] = "mods/" .. MOD_ID .. "/assets/tagilla_sledgehammer.png",
    ["image/battle/weapon_icon/tagilla_sledgehammer_battle.png"] = "mods/" .. MOD_ID .. "/assets/tagilla_sledgehammer_battle.png",
    ["image/battle/unit_icon/tagilla_boss_unit.png"] = "mods/" .. MOD_ID .. "/assets/tagilla_boss_unit.png",
    ["image/battle/unit_icon/tagilla_gorilla_unit.png"] = "mods/" .. MOD_ID .. "/assets/tagilla_gorilla_unit.png",
    ["image/battle/unit_icon/factory_scav_unit.png"] = "mods/" .. MOD_ID .. "/assets/factory_scav_unit.png",
}

local VOICE_IDS = {
    "tagilla_taunt_1", "tagilla_taunt_2", "tagilla_taunt_3",
    "tagilla_ranged_1", "tagilla_ranged_2",
    "tagilla_hammer_1", "tagilla_hammer_2", "tagilla_hammer_3", "tagilla_hammer_4",
    "tagilla_hurt_1", "tagilla_hurt_2", "tagilla_death_1",
    "scav_spot_1", "scav_spot_2",
    "scav_shoot_1", "scav_shoot_2", "scav_shoot_3",
    "scav_hammer_1", "scav_hammer_2",
    "scav_hurt_1", "scav_hurt_2", "scav_death_1",
}
for _, sId in ipairs(VOICE_IDS) do
    ASSET_MAP["sound/android/weapon/" .. sId .. ".ogg"] = "mods/" .. MOD_ID .. "/sounds/" .. sId .. ".ogg"
end

local STRINGS_EN = {
    ["tagilla_sledgehammer.name"] = "Tagilla's Sledgehammer",
    ["tagilla_sledgehammer.description"] = "Heavy black-headed dead-blow factory sledgehammer with a crimson shaft looted from Tagilla. Ignores armor and delivers devastating close-quarters blunt trauma with a chance to stun.",
    ["tagilla_saiga12_bot.name"] = "Saiga-12K",
    ["tagilla_aks74u_bot.name"] = "AKS-74U",
    ["scav_ak74_bot.name"] = "AK-74",
    ["scav_mp_shotgun_bot.name"] = "MP-155 Shotgun",
    ["scav_izh_shotgun_bot.name"] = "IZH-43 Shotgun",
    ["scav_hammer_bot.name"] = "Heavy Factory Hammer",
    ["enemies.tagilla_boss.name"] = "Tagilla",
    ["enemies.tagilla_squad.name"] = "Tagilla & Factory Scavs",
    ["enemies.factory_scav_ak.name"] = "Factory Scav (AK-74)",
    ["enemies.factory_scav_mp.name"] = "Factory Scav (MP Shotgun)",
    ["enemies.factory_scav_shotgun.name"] = "Factory Scav (Shotgun)",
    ["randomEvent.tagilla_factory_ambush.choice.1"] = "Raid Tagilla's Workshop (Factory Boss)",
    ["randomEvent.tagilla_factory_ambush.choice.2"] = "Search building normally",
    ["randomEvent.tagilla_factory_ambush.episode.1"] = "Heavy metallic clanging echoes off the rusted conveyor lines. Through the welding smoke steps Tagilla wearing a jagged painted welding mask, gripping a Saiga-12 shotgun with a massive red sledgehammer slung across his back, flanked by armed factory Scavs!",
    ["randomEvent.tagilla_factory_ambush.episode.2"] = "A ragged siren howls in the dark workshop. Tagilla charges out of the foundry mist firing bursts from a short AKS-74U while clutching a heavy red sledgehammer for anyone foolish enough to close the distance!",
    ["randomEvent.tagilla_factory_ambush.episode.3"] = "Heavy metallic footsteps and muffled Russian curses echo behind the rusted machinery. Tagilla and his Factory Scavs have fortified this workshop - will you breach in and fight them, or slip past to scavenge?",
    ["phrases.tagilla.start1"] = "Ahahaha! Fresh meat just walked in!",
    ["phrases.tagilla.start2"] = "Do you know who the hell I am?!",
    ["phrases.tagilla.attack1"] = "KILL! KILL! KILL! KIIIIILL!",
    ["phrases.tagilla.attack2"] = "I'll smash your skull right open! Time for Head, Eyes!",
    ["phrases.tagilla.attack3"] = "Run, bitch, run! Come on, shoot!",
    ["phrases.tagilla.hurt1"] = "Think I'm finished?! Screw you — I don't give a damn!",
    ["phrases.tagilla.ally_death1"] = "Bitch, I'll crush your skull myself!",
    ["phrases.scav.start1"] = "Opachki! Boys, surround him!",
    ["phrases.scav.attack1"] = "Cheeki-breeki, palchik vykin!",
    ["phrases.scav.attack2"] = "There he is — light him up! Eat lead!",
    ["phrases.scav.hammer1"] = "Left hook's the signature, right hook's the funeral!",
    ["phrases.scav.hurt1"] = "Argh, caught a bullet! I'm clipped!",
    ["phrases.scav.ally_death1"] = "Damn it, they dropped one of ours!",
}

local STRINGS_VI = {
    ["tagilla_sledgehammer.name"] = "Búa Tạ Của Tagilla",
    ["tagilla_sledgehammer.description"] = "Cây búa tạ dead-blow đầu đen cán đỏ nặng nề cướp được từ Tagilla ở nhà máy. Xuyên giáp cực mạnh, gây chảy máu và có tỷ lệ làm choáng khi cận chiến.",
    ["tagilla_saiga12_bot.name"] = "Saiga-12K",
    ["tagilla_aks74u_bot.name"] = "AKS-74U",
    ["scav_ak74_bot.name"] = "AK-74",
    ["scav_mp_shotgun_bot.name"] = "Shotgun MP",
    ["scav_izh_shotgun_bot.name"] = "Shotgun IZH-43",
    ["scav_hammer_bot.name"] = "Búa Sắt Nhà Máy",
    ["enemies.tagilla_boss.name"] = "Tagilla",
    ["enemies.tagilla_squad.name"] = "Tagilla & Băng Scav Nhà Máy",
    ["enemies.factory_scav_ak.name"] = "Scav Nhà Máy (AK-74)",
    ["enemies.factory_scav_mp.name"] = "Scav Nhà Máy (Shotgun MP)",
    ["enemies.factory_scav_shotgun.name"] = "Scav Nhà Máy (Shotgun)",
    ["randomEvent.tagilla_factory_ambush.choice.1"] = "Đột kích xưởng của Tagilla (Trùm Nhà Máy)",
    ["randomEvent.tagilla_factory_ambush.choice.2"] = "Tìm kiếm tòa nhà bình thường",
    ["randomEvent.tagilla_factory_ambush.episode.1"] = "Tiếng búa đập kim loại vang dội khắp dây chuyền gỉ sét. Từ trong làn khói hàn bước ra gã trùm Tagilla đeo mặt nạ hàn răng cưa đáng sợ, tay lăm lăm khẩu shotgun Saiga-12 cùng cây búa tạ đỏ khổng lồ sau lưng, đi kèm đám Scav nhà máy lăm lăm súng!",
    ["randomEvent.tagilla_factory_ambush.episode.2"] = "Còi báo động cũ rít lên giữa xưởng tối. Tagilla lao ra từ màn sương dầu mỡ, nã đạn liên thanh từ khẩu AKS-74U từ xa và sẵn sàng rút búa tạ đập nát bất kỳ ai áp sát!",
    ["randomEvent.tagilla_factory_ambush.episode.3"] = "Tiếng bước chân kim loại nặng nề cùng tiếng chửi thề vang lên sau dãy máy móc gỉ sét. Tagilla và băng Scav Nhà Máy đã chiếm giữ khu xưởng này — bạn sẽ xông vào đột kích hay lặng lẽ tìm kiếm tòa nhà?",
    ["phrases.tagilla.start1"] = "Ha-ha-ha! Thịt tươi vừa tự mò xác vào kìa!",
    ["phrases.tagilla.start2"] = "Mày có biết tao là ai không hả?!",
    ["phrases.tagilla.attack1"] = "GIẾT! GIẾT! GIẾT! ĐẬP CHẾT NÓ!",
    ["phrases.tagilla.attack2"] = "Lại đây tao đập nát sọ mày ra! Cho mày ăn đạn vỡ đầu!",
    ["phrases.tagilla.attack3"] = "Chạy đi con chó, chạy đi! Bắn thử xem!",
    ["phrases.tagilla.hurt1"] = "Tưởng tao gục rồi hả?! Còn khuya — tao đếch ngán đâu!",
    ["phrases.tagilla.ally_death1"] = "Mẹ kiếp, để đích thân tao nghiền nát sọ mày!",
    ["phrases.scav.start1"] = "Opachki! Anh em, bao vây lấy nó!",
    ["phrases.scav.attack1"] = "Cheeki-breeki! Nếm kẹo đồng đi con!",
    ["phrases.scav.attack2"] = "Nó kìa, nó kìa — xả đạn nát người nó đi!",
    ["phrases.scav.hammer1"] = "Cú trái gia truyền, cú phải tiễn vong! Ăn búa này!",
    ["phrases.scav.hurt1"] = "Ái chà, ăn kẹo đồng rồi! Trúng đạn rồi anh em ơi!",
    ["phrases.scav.ally_death1"] = "Chết tiệt, nó bắn gục người mình rồi!",
}

local UNIT_STRING_KEYS = {
    tagilla_boss_saiga = "enemies.tagilla_boss.name",
    tagilla_boss_ak = "enemies.tagilla_boss.name",
    factory_scav_ak = "enemies.factory_scav_ak.name",
    factory_scav_mp = "enemies.factory_scav_mp.name",
    factory_scav_shotgun = "enemies.factory_scav_shotgun.name",
}

local function isVietnameseActive()
    if _G.__vi_translation_font_hooked then
        return true
    end
    if ModAPI and type(ModAPI.hasMod) == "function" and ModAPI.hasMod("vietnamese_translation") then
        return true
    end
    local lang = (_G.main and _G.main.language) or (_G.main and _G.main.settings and _G.main.settings.language)
    return type(lang) == "string" and string.sub(lang, 1, 2) == "vi"
end

local function getLoc(key)
    local tbl = isVietnameseActive() and STRINGS_VI or STRINGS_EN
    return tbl[key] or STRINGS_EN[key] or key
end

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

-- ============================================================================
-- 1. Universal PC + Android Asset Overlay
-- ============================================================================
local function installAssetOverlay()
    if _G.__factory_tagilla_raid_assets_installed
        or type(system) ~= "table" or type(system.pathForFile) ~= "function" then
        return
    end
    local origPathForFile = system.pathForFile

    local function resolveCustomAsset(filename)
        if type(filename) ~= "string" then
            return nil
        end
        local norm = (filename:gsub("\\", "/"):gsub("^/+", ""))
        local rel = ASSET_MAP[norm]
        if not rel then
            return nil
        end
        local dirs = { system.DocumentsDirectory, system.ResourceDirectory }
        for i = 1, 2 do
            local dir = dirs[i]
            if dir then
                local real = origPathForFile(rel, dir)
                if real then
                    local fh = io.open(real, "rb")
                    if fh then
                        fh:close()
                        return rel, dir
                    end
                end
            end
        end
        return nil
    end

    system.pathForFile = function(filename, baseDir, ...)
        local rel, dir = resolveCustomAsset(filename)
        if rel then
            return origPathForFile(rel, dir)
        end
        if baseDir ~= nil then
            return origPathForFile(filename, baseDir, ...)
        end
        return origPathForFile(filename)
    end

    if type(display) == "table" then
        if type(display.newImage) == "function" then
            local origNewImage = display.newImage
            display.newImage = function(a, b, ...)
                if type(a) == "string" then
                    local rel, dir = resolveCustomAsset(a)
                    if rel then
                        return origNewImage(rel, dir, ...)
                    end
                elseif type(b) == "string" then
                    local rel, dir = resolveCustomAsset(b)
                    if rel then
                        return origNewImage(a, rel, dir, ...)
                    end
                end
                return origNewImage(a, b, ...)
            end
        end

        if type(display.newImageRect) == "function" then
            local origNewImageRect = display.newImageRect
            display.newImageRect = function(a, b, c, d, ...)
                if type(a) == "string" then
                    local rel, dir = resolveCustomAsset(a)
                    if rel then
                        if type(b) == "userdata" then
                            return origNewImageRect(rel, dir, c, d, ...)
                        end
                        return origNewImageRect(rel, dir, b, c, ...)
                    end
                elseif type(b) == "string" then
                    local rel, dir = resolveCustomAsset(b)
                    if rel then
                        if type(c) == "userdata" then
                            return origNewImageRect(a, rel, dir, d, ...)
                        end
                        return origNewImageRect(a, rel, dir, c, d, ...)
                    end
                end
                return origNewImageRect(a, b, c, d, ...)
            end
        end
    end

    if type(graphics) == "table" and type(graphics.newTexture) == "function" then
        local origNewTexture = graphics.newTexture
        graphics.newTexture = function(params, ...)
            if type(params) == "table" and type(params.filename) == "string" then
                local rel, dir = resolveCustomAsset(params.filename)
                if rel then
                    local patched = {}
                    for k, v in pairs(params) do
                        patched[k] = v
                    end
                    patched.filename = rel
                    patched.baseDir = dir
                    return origNewTexture(patched, ...)
                end
            end
            return origNewTexture(params, ...)
        end
    end

    if type(audio) == "table" then
        if type(audio.loadSound) == "function" then
            local origLoadSound = audio.loadSound
            audio.loadSound = function(filename, baseDir, ...)
                local rel, dir = resolveCustomAsset(filename)
                if rel then
                    return origLoadSound(rel, dir)
                end
                if baseDir ~= nil then
                    return origLoadSound(filename, baseDir, ...)
                end
                return origLoadSound(filename)
            end
        end
        if type(audio.loadStream) == "function" then
            local origLoadStream = audio.loadStream
            audio.loadStream = function(filename, baseDir, ...)
                local rel, dir = resolveCustomAsset(filename)
                if rel then
                    return origLoadStream(rel, dir)
                end
                if baseDir ~= nil then
                    return origLoadStream(filename, baseDir, ...)
                end
                return origLoadStream(filename)
            end
        end
    end

    _G.__factory_tagilla_raid_assets_installed = true
end

if ModAPI and type(ModAPI.registerAssets) == "function" then
    ModAPI.registerAssets(MOD_ID, ASSET_MAP)
else
    installAssetOverlay()
end

ModAPI.onModule("lib.audio.obj_list.sound_list", function(list)
    local entries = {}
    for _, sId in ipairs(VOICE_IDS) do
        entries[#entries + 1] = {
            id = sId,
            pathFile = "sound/android/weapon/" .. sId .. ".ogg",
        }
    end
    local _, added = appendUniqueById(list, entries)
    ModAPI.log(MOD_ID .. ": registered " .. tostring(added) .. " voiceover clip(s) in lib.audio.obj_list.sound_list")
    return list
end)

-- ============================================================================
-- 2. Weapons (Tagilla's Sledgehammer + Bot Ranged & Melee Loadouts)
-- ============================================================================
ModAPI.onModule("lib.items.obj_list.weapon", function(list)
    local _, added = appendUniqueById(list, {
        {
            id = "tagilla_sledgehammer",
            imageFile = "tagilla_sledgehammer",
            durabilityMax = 120,
            weight = 2800,
            rank = 5,
            level = { "weapon", 60 },
            singleDepreciation = true,
            tagList = { "weapon", "category_equipment", "durability", "slot_durability", "steel_arms", "not_package" },
            events = {
                usedInBattle = {
                    depreciation = 1,
                    isPerkEffect = true,
                },
            },
        },
    })
    ModAPI.log(MOD_ID .. ": registered " .. tostring(added) .. " boss weapon(s) in lib.items.obj_list.weapon")
    return list
end)

ModAPI.onModule("lib.base_npc.obj_list.product_repair_list", function(list)
    appendUniqueById(list, {
        { id = "tagilla_sledgehammer", itemWorth = 8500 },
    })
    return list
end)

ModAPI.onModule("lib.battle.obj_list.weapon_human_list", function(list)
    local _, added = appendUniqueById(list, {
        {
            id = "tagilla_sledgehammer",
            iconFile = "tagilla_sledgehammer_battle",
            ap = 1,
            range = 1,
            damage = { 240, 320 },
            isMelee = true,
            isArmorPiercing = true,
            traumaGroupId = "melee",
            tagList = { "melee_tag" },
            effectList = {
                { id = "bleeding", chance = 0.65, damage = 25 },
                { id = "stuned", chance = 0.35 },
            },
            animTable = {
                onAttack = {
                    id = "slash_attack",
                    type = "axe",
                    imageId = "hammer",
                    width = 1.05,
                    alpha = 1,
                    startAlpha = 0,
                    finishAlpha = 0,
                    startAngle = -30,
                    finishAngle = 30,
                    startWidth = 0.45,
                    finishWidth = 0.45,
                    startAnimTime = 140,
                    animTime = 340,
                    finishAnimTime = 150,
                    posShift = 0.5,
                },
            },
        },
        {
            id = "tagilla_saiga12_bot",
            iconFile = "saiga",
            ap = 2,
            range = 3,
            damage = { 115, 155 },
            attackChance = 0.1,
            destroyDurability = 2,
            isHalfDamage = true,
            isIgnoreCounterAttack = true,
            isTargetShotgun = true,
            tagList = { "range_tag", "firearm_tag", "shotgun_tag" },
            animTable = {
                onAttack = { id = "shotgun_attack", shotNum = 3, type = "shotgun" },
            },
        },
        {
            id = "tagilla_aks74u_bot",
            iconFile = "aks74u",
            ap = 2,
            range = 4,
            damage = { 105, 145 },
            destroyDurability = 2,
            traumaGroupId = "firearm",
            tagList = { "range_tag", "firearm_tag", "assault_rifle_tag" },
            animTable = {
                onAttack = { id = "projectile_attack", shotNum = 5, type = "assaultRifle" },
            },
        },
        {
            id = "scav_ak74_bot",
            iconFile = "ak74",
            ap = 2,
            range = 4,
            damage = { 55, 80 },
            destroyDurability = 2,
            traumaGroupId = "firearm",
            tagList = { "range_tag", "firearm_tag", "assault_rifle_tag" },
            animTable = {
                onAttack = { id = "projectile_attack", shotNum = 3, type = "assaultRifle" },
            },
        },
        {
            id = "scav_mp_shotgun_bot",
            iconFile = "toz",
            ap = 2,
            range = 2,
            damage = { 70, 100 },
            attackChance = 0.1,
            destroyDurability = 2,
            isHalfDamage = true,
            isIgnoreCounterAttack = true,
            isTargetShotgun = true,
            tagList = { "range_tag", "firearm_tag", "shotgun_tag" },
            animTable = {
                onAttack = { id = "shotgun_attack", shotNum = 2, type = "shotgun" },
            },
        },
        {
            id = "scav_izh_shotgun_bot",
            iconFile = "izh",
            ap = 2,
            range = 2,
            damage = { 50, 75 },
            attackChance = 0.1,
            destroyDurability = 2,
            isHalfDamage = true,
            isIgnoreCounterAttack = true,
            isTargetShotgun = true,
            tagList = { "range_tag", "firearm_tag", "shotgun_tag" },
            animTable = {
                onAttack = { id = "shotgun_attack", type = "shotgun" },
            },
        },
        {
            id = "scav_hammer_bot",
            iconFile = "tagilla_sledgehammer_battle",
            ap = 1,
            range = 1,
            damage = { 85, 120 },
            isMelee = true,
            isArmorPiercing = true,
            traumaGroupId = "melee",
            tagList = { "melee_tag" },
            effectList = {
                { id = "bleeding", chance = 0.4, damage = 15 },
            },
            animTable = {
                onAttack = {
                    id = "slash_attack",
                    type = "axe",
                    imageId = "hammer",
                    width = 0.9,
                    alpha = 1,
                    startAlpha = 0,
                    finishAlpha = 0,
                    startAngle = -25,
                    finishAngle = 25,
                    startWidth = 0.4,
                    finishWidth = 0.4,
                    startAnimTime = 150,
                    animTime = 350,
                    finishAnimTime = 150,
                    posShift = 0.5,
                },
            },
        },
    })
    ModAPI.log(MOD_ID .. ": registered " .. tostring(added) .. " battle weapons in lib.battle.obj_list.weapon_human_list")
    return list
end)

-- ============================================================================
-- 3. AI Archetypes, Boss/Scav Units & Squads
-- ============================================================================
ModAPI.onModule("lib.battle.obj_list.ai_archetype_list", function(list)
    appendUniqueById(list, {
        {
            id = "tagilla_berserker",
            actionOrderList = { "attack" },
            isAfterUseWeaponMoveToAfterEnemy = false,
            isAfterUseWeaponMoveToCover = false,
            isAlwaysAttackAggro = true,
            isBeginRoundFlee = false,
            isCanAttackHealAlly = false,
            isCanAttackTerrain = true,
            isCanMassDamageAlly = true,
            isCanMassDamageSelf = false,
            isCanUseWeaponFlee = false,
            isCareful = false,
            isChicken = false,
            isEndingRoundFlee = false,
            isIdiotPriorityPath = false,
            isNearEnemyPath = true,
            isSafePath = false,
            isSummonAfarEnemy = false,
            isSummonNearEnemy = false,
        },
        {
            id = "factory_scav_raider",
            actionOrderList = { "useTerrain", "attack" },
            isAfterUseWeaponMoveToAfterEnemy = false,
            isAfterUseWeaponMoveToCover = true,
            isAlwaysAttackAggro = true,
            isBeginRoundFlee = false,
            isCanAttackHealAlly = false,
            isCanAttackTerrain = true,
            isCanMassDamageAlly = false,
            isCanMassDamageSelf = false,
            isCanUseWeaponFlee = false,
            isCareful = false,
            isChicken = false,
            isEndingRoundFlee = false,
            isIdiotPriorityPath = false,
            isNearEnemyPath = false,
            isSafePath = true,
            isSummonAfarEnemy = false,
            isSummonNearEnemy = false,
        },
    })
    return list
end)

ModAPI.onModule("lib.battle.obj_list.unit_bandit_list", function(list)
    local _, added = appendUniqueById(list, {
        {
            id = "tagilla_boss_saiga",
            name = getLoc("enemies.tagilla_boss.name"),
            template = "bandit",
            archetypeId = "tagilla_berserker",
            bgLayer = { imageFile = "unit_bg2" },
            iconLayer = { imageFile = "tagilla_boss_unit" },
            hp = 950,
            armor = 1400,
            speed = 3,
            apMax = 4,
            apRegen = 2,
            immunityEffect = { "stuned" },
            addTags = { "human_tag", "bandit_tag", "tagilla_boss_tag" },
            weaponList = {
                { id = "tagilla_saiga12_bot", damage = { 115, 155 }, range = 3, tagList = { "human_tag" } },
                { id = "tagilla_sledgehammer", damage = { 240, 320 }, range = 1, isMelee = true, tagList = { "human_tag" } },
            },
            loot = {
                { "tagilla_sledgehammer", 1 },
                { "saiga", 1 },
                { "shotgun_ammo", 15 },
                { "corpse_bandit_rifle", 1 },
            },
        },
        {
            id = "tagilla_boss_ak",
            name = getLoc("enemies.tagilla_boss.name"),
            template = "bandit",
            archetypeId = "tagilla_berserker",
            bgLayer = { imageFile = "unit_bg2" },
            iconLayer = { imageFile = "tagilla_gorilla_unit" },
            hp = 950,
            armor = 1400,
            speed = 3,
            apMax = 4,
            apRegen = 2,
            immunityEffect = { "stuned" },
            addTags = { "human_tag", "bandit_tag", "tagilla_boss_tag" },
            weaponList = {
                { id = "tagilla_aks74u_bot", damage = { 105, 145 }, range = 4, tagList = { "human_tag" } },
                { id = "tagilla_sledgehammer", damage = { 240, 320 }, range = 1, isMelee = true, tagList = { "human_tag" } },
            },
            loot = {
                { "tagilla_sledgehammer", 1 },
                { "aks74u", 1 },
                { "ak74_ammo", 30 },
                { "corpse_bandit_rifle", 1 },
            },
        },
        {
            id = "factory_scav_ak",
            name = getLoc("enemies.factory_scav_ak.name"),
            template = "bandit",
            archetypeId = "factory_scav_raider",
            iconLayer = { imageFile = "factory_scav_unit" },
            hp = 260,
            armor = 340,
            speed = 2,
            apMax = 3,
            apRegen = 2,
            addTags = { "human_tag", "bandit_tag", "factory_scav_tag" },
            weaponList = {
                { id = "scav_ak74_bot", damage = { 55, 80 }, range = 4, tagList = { "human_tag" } },
                { id = "scav_hammer_bot", damage = { 85, 120 }, range = 1, isMelee = true, tagList = { "human_tag" } },
            },
            loot = {
                { "ak74_ammo", 12 },
                { "corpse_bandit_rifle", 1 },
            },
        },
        {
            id = "factory_scav_mp",
            name = getLoc("enemies.factory_scav_mp.name"),
            template = "bandit",
            archetypeId = "factory_scav_raider",
            iconLayer = { imageFile = "factory_scav_unit" },
            hp = 290,
            armor = 380,
            speed = 2,
            apMax = 3,
            apRegen = 2,
            addTags = { "human_tag", "bandit_tag", "factory_scav_tag" },
            weaponList = {
                { id = "scav_mp_shotgun_bot", damage = { 70, 100 }, range = 2, tagList = { "human_tag" } },
                { id = "scav_hammer_bot", damage = { 85, 120 }, range = 1, isMelee = true, tagList = { "human_tag" } },
            },
            loot = {
                { "shotgun_ammo", 8 },
                { "corpse_bandit_rifle", 1 },
            },
        },
        {
            id = "factory_scav_shotgun",
            name = getLoc("enemies.factory_scav_shotgun.name"),
            template = "bandit",
            archetypeId = "factory_scav_raider",
            iconLayer = { imageFile = "factory_scav_unit" },
            hp = 240,
            armor = 300,
            speed = 2,
            apMax = 3,
            apRegen = 2,
            addTags = { "human_tag", "bandit_tag", "factory_scav_tag" },
            weaponList = {
                { id = "scav_izh_shotgun_bot", damage = { 50, 75 }, range = 2, tagList = { "human_tag" } },
                { id = "scav_hammer_bot", damage = { 85, 120 }, range = 1, isMelee = true, tagList = { "human_tag" } },
            },
            loot = {
                { "shotgun_ammo", 6 },
                { "corpse_bandit_rifle", 1 },
            },
        },
    })
    ModAPI.log(MOD_ID .. ": registered " .. tostring(added) .. " factory boss/scav units in lib.battle.obj_list.unit_bandit_list")
    return list
end)

ModAPI.onModule("lib.battle.obj_list.enemy_bandit_list", function(list)
    local _, added = appendUniqueById(list, {
        {
            id = "workplace_tagilla_squad_saiga",
            name = getLoc("enemies.tagilla_squad.name"),
            template = "bandit",
            isFixedPosition = true,
            isInstantBattle = true,
            exp = 280,
            mapId = WORKPLACE_MAPS,
            list = { "tagilla_boss_saiga", "factory_scav_ak", "factory_scav_shotgun" },
            loot = {},
            winAdId = "battle_city1",
        },
        {
            id = "workplace_tagilla_squad_ak",
            name = getLoc("enemies.tagilla_squad.name"),
            template = "bandit",
            isFixedPosition = true,
            isInstantBattle = true,
            exp = 280,
            mapId = WORKPLACE_MAPS,
            list = { "tagilla_boss_ak", "factory_scav_mp", "factory_scav_shotgun" },
            loot = {},
            winAdId = "battle_city1",
        },
        {
            id = "factory_tagilla_squad_saiga",
            name = getLoc("enemies.tagilla_squad.name"),
            template = "bandit",
            isFixedPosition = true,
            isInstantBattle = true,
            exp = 320,
            mapId = FACTORY_MAPS,
            list = { "tagilla_boss_saiga", "factory_scav_ak", "factory_scav_mp", "factory_scav_shotgun" },
            loot = {},
            winAdId = "battle_city1",
        },
        {
            id = "factory_tagilla_squad_ak",
            name = getLoc("enemies.tagilla_squad.name"),
            template = "bandit",
            isFixedPosition = true,
            isInstantBattle = true,
            exp = 320,
            mapId = FACTORY_MAPS,
            list = { "tagilla_boss_ak", "factory_scav_mp", "factory_scav_shotgun", "factory_scav_ak" },
            loot = {},
            winAdId = "battle_city1",
        },
        {
            id = "zavod_tagilla_squad_saiga",
            name = getLoc("enemies.tagilla_squad.name"),
            template = "bandit",
            isFixedPosition = true,
            isInstantBattle = true,
            exp = 380,
            mapId = ZAVOD_MAPS,
            list = { "tagilla_boss_saiga", "factory_scav_ak", "factory_scav_mp", "factory_scav_shotgun", "factory_scav_ak" },
            loot = {},
            winAdId = "battle_city1",
        },
        {
            id = "zavod_tagilla_squad_ak",
            name = getLoc("enemies.tagilla_squad.name"),
            template = "bandit",
            isFixedPosition = true,
            isInstantBattle = true,
            exp = 380,
            mapId = ZAVOD_MAPS,
            list = { "tagilla_boss_ak", "factory_scav_mp", "factory_scav_ak", "factory_scav_shotgun", "factory_scav_mp" },
            loot = {},
            winAdId = "battle_city1",
        },
    })
    ModAPI.log(MOD_ID .. ": registered " .. tostring(added) .. " factory/zavod squads in lib.battle.obj_list.enemy_bandit_list")
    return list
end)

-- ============================================================================
-- 3b. Native Battle Speech Bubbles (lib.battle.obj_list.unit_phrase_list)
-- ============================================================================
local PHRASE_SPECS = {
    { id = "phrase_tagilla_start_1", eventId = "onBeforeBattle", tag = "tagilla_boss_tag", key = "phrases.tagilla.start1", isNecessarily = true },
    { id = "phrase_tagilla_start_2", eventId = "onBeforeBattle", tag = "tagilla_boss_tag", key = "phrases.tagilla.start2", isNecessarily = true },
    { id = "phrase_tagilla_atk_1", eventId = "onBeforeAttack", tag = "tagilla_boss_tag", key = "phrases.tagilla.attack1", isNecessarily = true },
    { id = "phrase_tagilla_atk_2", eventId = "onBeforeAttack", tag = "tagilla_boss_tag", key = "phrases.tagilla.attack2", isNecessarily = true },
    { id = "phrase_tagilla_atk_3", eventId = "onBeforeAttack", tag = "tagilla_boss_tag", key = "phrases.tagilla.attack3", isNecessarily = false },
    { id = "phrase_tagilla_hurt_1", eventId = "onUnitDamage", tag = "tagilla_boss_tag", key = "phrases.tagilla.hurt1", isNecessarily = false },
    { id = "phrase_tagilla_ally_1", eventId = "onAllyDeath", tag = "tagilla_boss_tag", key = "phrases.tagilla.ally_death1", isNecessarily = false },
    { id = "phrase_scav_start_1", eventId = "onBeforeBattle", tag = "factory_scav_tag", key = "phrases.scav.start1", isNecessarily = false },
    { id = "phrase_scav_atk_1", eventId = "onBeforeAttack", tag = "factory_scav_tag", key = "phrases.scav.attack1", isNecessarily = false },
    { id = "phrase_scav_atk_2", eventId = "onBeforeAttack", tag = "factory_scav_tag", key = "phrases.scav.attack2", isNecessarily = false },
    { id = "phrase_scav_hammer_1", eventId = "onBeforeAttack", tag = "factory_scav_tag", key = "phrases.scav.hammer1", isNecessarily = false },
    { id = "phrase_scav_hurt_1", eventId = "onUnitDamage", tag = "factory_scav_tag", key = "phrases.scav.hurt1", isNecessarily = false },
    { id = "phrase_scav_ally_1", eventId = "onAllyDeath", tag = "factory_scav_tag", key = "phrases.scav.ally_death1", isNecessarily = false },
}

local PHRASE_KEY_BY_ID = {}
for _, sp in ipairs(PHRASE_SPECS) do
    PHRASE_KEY_BY_ID[sp.id] = sp.key
end

ModAPI.onModule("lib.battle.obj_list.unit_phrase_list", function(list)
    local entries = {}
    for _, sp in ipairs(PHRASE_SPECS) do
        entries[#entries + 1] = {
            id = sp.id,
            eventId = sp.eventId,
            factionId = "bandit",
            tagList = { sp.tag },
            isNecessarily = sp.isNecessarily,
            text = getLoc(sp.key),
        }
    end
    local _, added = appendUniqueById(list, entries)
    ModAPI.log(MOD_ID .. ": registered " .. tostring(added) .. " battle phrase(s) in lib.battle.obj_list.unit_phrase_list")
    return list
end)

-- Track area for active Tagilla squad battle so victory marks that tile cleared cleanly
local fallbackDefeatedAreas = {}
local sessionSkippedAreas = {}
local activeTagillaBattleAreaId = nil
local activeDirectRaidAreaId = nil

local TAGILLA_SQUAD_IDS = {
    workplace_tagilla_squad_saiga = true,
    workplace_tagilla_squad_ak = true,
    factory_tagilla_squad_saiga = true,
    factory_tagilla_squad_ak = true,
    zavod_tagilla_squad_saiga = true,
    zavod_tagilla_squad_ak = true,
}

local TAGILLA_EVENT_TO_TIER = {
    miniloc_battle_workplace_bandit = "workplace",
    miniloc_battle_workplace_insect = "workplace",
    miniloc_battle_factory_bandit = "factory",
    miniloc_battle_factory_insect = "factory",
    miniloc_battle_zavod_bandit = "zavod",
    miniloc_battle_zavod_insect = "zavod",
}

local DIRECT_RAID_EVENT_BY_TIER = {
    workplace = "tagilla_direct_raid_workplace",
    factory = "tagilla_direct_raid_factory",
    zavod = "tagilla_direct_raid_zavod",
}

local DIRECT_RAID_EVENT_SET = {
    tagilla_direct_raid_workplace = true,
    tagilla_direct_raid_factory = true,
    tagilla_direct_raid_zavod = true,
}

if ModAPI and type(ModAPI.registerSaveData) == "function" then
    pcall(ModAPI.registerSaveData, MOD_ID, {
        default = { defeatedAreas = {} },
    })
end

local function getDefeatedAreasMap()
    if ModAPI and type(ModAPI.getSaveData) == "function" then
        local ok, data = pcall(ModAPI.getSaveData, MOD_ID)
        if ok and type(data) == "table" then
            if type(data.defeatedAreas) ~= "table" then
                data.defeatedAreas = {}
            end
            return data.defeatedAreas
        end
    end
    return fallbackDefeatedAreas
end

local function isTagillaDefeatedOnArea(areaId)
    return type(areaId) == "string" and areaId ~= "" and getDefeatedAreasMap()[areaId] == true
end

local function markTagillaAreaDefeated(areaId)
    if type(areaId) == "string" and areaId ~= "" then
        getDefeatedAreasMap()[areaId] = true
        sessionSkippedAreas[areaId] = true
    end
end

local function resolveTagillaTierForArea(area)
    if type(area) ~= "table" then
        return nil
    end
    if area.randomEventId and TAGILLA_EVENT_TO_TIER[area.randomEventId] then
        return TAGILLA_EVENT_TO_TIER[area.randomEventId]
    end
    local rawId = tostring(area.fromId or area.objId or (type(area.obj) == "table" and area.obj.id) or "")
    if string.match(rawId, "^410") or string.match(rawId, "^411") then
        return "workplace"
    end
    if string.match(rawId, "^420") or string.match(rawId, "^421") then
        return "factory"
    end
    if string.match(rawId, "^430") or string.match(rawId, "^431") then
        return "zavod"
    end
    return nil
end

local function captureActiveTagillaArea(meetParams)
    if type(meetParams) == "table" and TAGILLA_SQUAD_IDS[meetParams.enemyId] then
        local curArea = _G.main and _G.main.cache and type(_G.main.cache.get) == "function" and _G.main.cache:get("area") or nil
        local charAreaId = _G.main and _G.main.character and type(_G.main.character.get) == "function" and _G.main.character:get("randomEventAreaId") or nil
        activeTagillaBattleAreaId = (type(curArea) == "table" and type(curArea.id) == "string" and curArea.id) or activeDirectRaidAreaId or charAreaId
    end
end

-- ============================================================================
-- 4. Dual-Weapon Range-vs-Melee Stance Switching & Voiceover Playback
-- ============================================================================
local function getUnitDefId(unitObj)
    if type(unitObj) ~= "table" then
        return nil
    end
    return unitObj.objId or unitObj.unitId or unitObj.id
end

local function findUnitDualWeapons(unitObj)
    if type(unitObj) ~= "table" or type(unitObj.weaponList) ~= "table" then
        return nil, nil
    end
    local meleeWpn, rangedWpn = nil, nil
    for _, w in ipairs(unitObj.weaponList) do
        if type(w) == "table" then
            if w.isMelee then
                meleeWpn = meleeWpn or w
            else
                rangedWpn = rangedWpn or w
            end
        end
    end
    return rangedWpn, meleeWpn
end

local TAGILLA_VOICE_POOLS = {
    start = { "tagilla_taunt_1", "tagilla_taunt_2", "tagilla_taunt_3" },
    ranged = { "tagilla_ranged_1", "tagilla_ranged_2", "tagilla_taunt_2" },
    hammer_switch = { "tagilla_hammer_4", "tagilla_hammer_3" },
    hammer = { "tagilla_hammer_1", "tagilla_hammer_2", "tagilla_hammer_3" },
    hurt = { "tagilla_hurt_1", "tagilla_hurt_2" },
    death = { "tagilla_death_1" },
}

local SCAV_VOICE_POOLS = {
    start = { "scav_spot_1", "scav_spot_2" },
    ranged = { "scav_shoot_1", "scav_shoot_2", "scav_shoot_3" },
    hammer_switch = { "scav_hammer_2", "scav_hammer_1" },
    hammer = { "scav_hammer_1", "scav_hammer_2" },
    hurt = { "scav_hurt_1", "scav_hurt_2" },
    death = { "scav_death_1" },
}

local lastVoicePlayMs = -99999
local lastClipByPoolKey = {}
local loadedAudioHandles = {}
local lastBattleIntroMs = -99999
local lastIntroHeroObj = nil
local pendingIntroScheduled = false

local function getClockMs()
    if type(system) == "table" and type(system.getTimer) == "function" then
        local ok, t = pcall(system.getTimer)
        if ok and type(t) == "number" then
            return t
        end
    end
    return os.clock() * 1000
end

local function isBossUnitId(uid)
    return uid == "tagilla_boss_saiga" or uid == "tagilla_boss_ak"
end

local function playBotVoiceLine(unitObj, category, forcePlay)
    local uid = getUnitDefId(unitObj)
    if not uid or not DUAL_BOT_IDS[uid] then
        return nil
    end
    local poolMap = isBossUnitId(uid) and TAGILLA_VOICE_POOLS or SCAV_VOICE_POOLS
    local pool = poolMap[category]
    if type(pool) ~= "table" or #pool == 0 then
        return nil
    end
    local nowMs = getClockMs()
    local minGap = (category == "death") and 500 or 1350
    if (not forcePlay) and (nowMs - lastVoicePlayMs) < minGap then
        return nil
    end
    local poolKey = (isBossUnitId(uid) and "boss:" or "scav:") .. tostring(category)
    local idx = math.random(1, #pool)
    if #pool > 1 and pool[idx] == lastClipByPoolKey[poolKey] then
        idx = (idx % #pool) + 1
    end
    local clipId = pool[idx]
    lastClipByPoolKey[poolKey] = clipId
    lastVoicePlayMs = nowMs

    local played = false
    if type(_G.main) == "table" and type(_G.main.sound) == "table" and type(_G.main.sound.run) == "function" then
        local okRun = pcall(_G.main.sound.run, _G.main.sound, { id = clipId })
        if okRun then
            played = true
        end
    end
    if not played and type(audio) == "table" and type(audio.loadSound) == "function" and type(audio.play) == "function" then
        local handle = loadedAudioHandles[clipId]
        if not handle then
            local okLoad, h = pcall(audio.loadSound, "sound/android/weapon/" .. clipId .. ".ogg")
            if okLoad and h then
                handle = h
                loadedAudioHandles[clipId] = h
            end
        end
        if handle then
            pcall(audio.play, handle)
            played = true
        end
    end

    local stats = _G.__factory_tagilla_voice_stats
    if type(stats) ~= "table" then
        stats = { count = 0, lastClip = nil, history = {} }
        _G.__factory_tagilla_voice_stats = stats
    end
    stats.count = (stats.count or 0) + 1
    stats.lastClip = clipId
    stats.history[#stats.history + 1] = clipId
    return clipId
end

local function triggerBattleIntroVoice(battleMgr)
    pendingIntroScheduled = false
    local b = battleMgr or (type(_G.main) == "table" and _G.main.battle) or nil
    if not b or type(b.getUnitList) ~= "function" then
        return
    end
    local heroObj = (type(b.getHeroObj) == "function") and b:getHeroObj() or nil
    if heroObj and heroObj == lastIntroHeroObj then
        return
    end
    local nowMs = getClockMs()
    if (not heroObj) and (nowMs - lastBattleIntroMs) < 1500 then
        return
    end
    local okList, allUnits = pcall(b.getUnitList, b)
    if not okList or type(allUnits) ~= "table" then
        return
    end
    local bossUnit, scavUnit = nil, nil
    for _, u in ipairs(allUnits) do
        if type(u) == "table" and not u.isDead and (u.hp or 0) > 0 then
            local uid = getUnitDefId(u)
            if isBossUnitId(uid) then
                bossUnit = bossUnit or u
            elseif uid and DUAL_BOT_IDS[uid] then
                scavUnit = scavUnit or u
            end
        end
    end
    if bossUnit or scavUnit then
        lastBattleIntroMs = nowMs
        if heroObj then
            lastIntroHeroObj = heroObj
        end
        if bossUnit then
            playBotVoiceLine(bossUnit, "start", true)
        elseif scavUnit then
            playBotVoiceLine(scavUnit, "start", true)
        end
    end
end

local function scheduleBattleIntroVoice()
    if pendingIntroScheduled then
        return
    end
    local b = type(_G.main) == "table" and _G.main.battle or nil
    local heroObj = (b and type(b.getHeroObj) == "function") and b:getHeroObj() or nil
    if heroObj and heroObj == lastIntroHeroObj then
        return
    end
    pendingIntroScheduled = true
    if type(timer) == "table" and type(timer.performWithDelay) == "function" then
        timer.performWithDelay(450, function()
            triggerBattleIntroVoice(_G.main and _G.main.battle)
        end)
    else
        triggerBattleIntroVoice(_G.main and _G.main.battle)
    end
end

local function selectUnitWeapon(battleMgr, unitObj, wantWpn)
    if not battleMgr or not battleMgr.unit or type(unitObj) ~= "table" or type(wantWpn) ~= "table" then
        return
    end
    local curWpn = (type(unitObj.getWeapon) == "function" and unitObj:getWeapon()) or unitObj.weaponCurrent or unitObj.weapon1
    if curWpn == wantWpn then
        return
    end
    if wantWpn.isMelee and (not curWpn or not curWpn.isMelee) then
        if isBossUnitId(getUnitDefId(unitObj)) or math.random() <= 0.70 then
            playBotVoiceLine(unitObj, "hammer_switch", false)
        end
    end
    if type(battleMgr.unit.chooseWeapon) == "function" then
        pcall(battleMgr.unit.chooseWeapon, battleMgr.unit, { unit1 = unitObj, weapon1 = wantWpn })
        local checkAfter = (type(unitObj.getWeapon) == "function" and unitObj:getWeapon()) or unitObj.weaponCurrent
        if checkAfter ~= wantWpn then
            pcall(battleMgr.unit.chooseWeapon, battleMgr.unit, unitObj, wantWpn)
        end
    end
    unitObj.weaponCurrent = wantWpn
    if type(_G.main) == "table" and type(_G.main.interface) == "table" then
        if type(_G.main.interface.getObj) == "function" then
            local okUi, uiObj = pcall(_G.main.interface.getObj, _G.main.interface, "ui_battle")
            if okUi and type(uiObj) == "table" and type(uiObj.updateEnemyAll) == "function" then
                pcall(uiObj.updateEnemyAll, uiObj)
            end
        end
        if type(_G.main.interface.update) == "function" then
            pcall(_G.main.interface.update, _G.main.interface, "ui_battle")
        end
    end
end

local origCheckUseWeaponUnitFn = nil
local origCheckAttackEnemyFn = nil

local function hasAdjacentHammerTarget(battleUnitSelf, checkFn, unit1, meleeWpn, ignoreAp, cell1Override)
    if type(checkFn) ~= "function" or type(unit1) ~= "table" or type(meleeWpn) ~= "table" then
        return false
    end
    local battleMgr = type(_G.main) == "table" and _G.main.battle or nil
    if not battleMgr or type(battleMgr.getUnitList) ~= "function" then
        return false
    end
    local okList, allUnits = pcall(battleMgr.getUnitList, battleMgr)
    if not okList or type(allUnits) ~= "table" then
        return false
    end
    local unitCell = cell1Override or (type(unit1.getCell) == "function" and unit1:getCell()) or unit1.cell
    for _, cand in ipairs(allUnits) do
        if type(cand) == "table"
            and cand ~= unit1
            and not cand.isDead
            and not cand.isEscape
            and (cand.hp or 0) > 0
            and cand.factionId ~= unit1.factionId
        then
            unit1._checkingTagillaHammer = true
            local okChk, canMelee = pcall(checkFn, battleUnitSelf, {
                unit1 = unit1,
                weapon1 = meleeWpn,
                enemy1 = cand,
                cell1 = unitCell,
                notAp = (ignoreAp == true) or nil,
                notCheckUseWeapon = (ignoreAp == true) or nil,
            })
            unit1._checkingTagillaHammer = nil
            if okChk and canMelee then
                return true
            end
            if ignoreAp and type(unitCell) == "table" then
                local eCell = (type(cand.getCell) == "function" and cand:getCell()) or cand.cell
                if type(eCell) == "table" and unitCell.x and unitCell.y and eCell.x and eCell.y then
                    local dx = math.abs(unitCell.x - eCell.x)
                    local dy = math.abs(unitCell.y - eCell.y)
                    if math.max(dx, dy) <= (meleeWpn.range or 1) then
                        return true
                    end
                end
            end
        end
    end
    return false
end

local function syncDualWeaponStance(unitObj, battleMgr)
    local uid = getUnitDefId(unitObj)
    if not uid or not DUAL_BOT_IDS[uid] or not battleMgr or not battleMgr.unit then
        return
    end
    local rangedWpn, meleeWpn = findUnitDualWeapons(unitObj)
    if not rangedWpn or not meleeWpn then
        return
    end
    local checkFn = origCheckAttackEnemyFn or battleMgr.unit.checkAttackEnemy or origCheckUseWeaponUnitFn or battleMgr.unit.checkUseWeaponUnit
    local adjacentTarget = hasAdjacentHammerTarget(battleMgr.unit, checkFn, unitObj, meleeWpn, true, nil)
    local wantWpn = adjacentTarget and meleeWpn or rangedWpn
    selectUnitWeapon(battleMgr, unitObj, wantWpn)
end

local function syncAllDualWeaponBots(battleMgr)
    if not battleMgr or type(battleMgr.getUnitList) ~= "function" then
        return
    end
    local okList, allUnits = pcall(battleMgr.getUnitList, battleMgr)
    if not okList or type(allUnits) ~= "table" then
        return
    end
    for _, u in ipairs(allUnits) do
        if type(u) == "table" and not u.isDead and (u.hp or 0) > 0 then
            local uid = getUnitDefId(u)
            if uid and DUAL_BOT_IDS[uid] then
                syncDualWeaponStance(u, battleMgr)
            end
        end
    end
end

local function attachAi2Wrapper(battleMgr)
    if not battleMgr then
        return
    end
    local ai2 = battleMgr.ai2
    if type(ai2) == "table" and type(ai2.unitStep) == "function" and not ai2._tagillaWrapped then
        local origAi2Step = ai2.unitStep
        ai2.unitStep = function(selfObj, arg1, ...)
            local b = _G.main and _G.main.battle or battleMgr
            local unitObj = (type(arg1) == "table" and arg1.unit1) or arg1
            syncAllDualWeaponBots(b)
            local r1, r2, r3 = origAi2Step(selfObj, arg1, ...)
            syncDualWeaponStance(unitObj, b)
            return r1, r2, r3
        end
        ai2._tagillaWrapped = true
    end
end

local wrappedFnSet = {}

local function wrapUnitMethodDirect(uTbl, methodName, makeWrapper)
    if type(uTbl) ~= "table" then
        return
    end
    local cur = uTbl[methodName]
    if type(cur) ~= "function" or wrappedFnSet[cur] then
        return
    end
    local wrapped = makeWrapper(cur)
    wrappedFnSet[wrapped] = true
    uTbl[methodName] = wrapped
end

-- Shared weapon blocker: if a dual-weapon bot can hit ANY adjacent enemy with its hammer,
-- disallow all non-melee ranged checks across checkAttackEnemy, checkAttackCell, checkUseWeaponUnit, and checkUseWeaponCell
local function handleWeaponUseCheck(preferEnemyAtk, orig, selfObj, arg1, arg2, arg3, ...)
    local ok, r2, r3 = orig(selfObj, arg1, arg2, arg3, ...)
    if not ok then
        return ok, r2, r3
    end
    local isParamTbl = (type(arg1) == "table" and arg1.unit1 ~= nil)
    local unit1 = isParamTbl and arg1.unit1 or arg1
    local weapon1 = isParamTbl and arg1.weapon1 or arg2
    local cell1Override = isParamTbl and arg1.cell1 or nil
    local uid = getUnitDefId(unit1)
    if not uid or not DUAL_BOT_IDS[uid] or unit1._checkingTagillaHammer then
        return ok, r2, r3
    end
    if type(weapon1) == "table" and not weapon1.isMelee then
        local _, meleeWpn = findUnitDualWeapons(unit1)
        if meleeWpn then
            local ignoreAp = isParamTbl and (arg1.notAp == true)
            local canAffordHammer = ignoreAp or (unit1.ap == nil) or (unit1.ap >= (meleeWpn.ap or 1))
            local checkFn = preferEnemyAtk
                and (origCheckAttackEnemyFn or selfObj.checkAttackEnemy)
                or (origCheckUseWeaponUnitFn or origCheckAttackEnemyFn or orig)
            local curCell = (type(unit1.getCell) == "function" and unit1:getCell()) or unit1.cell
            local inMeleeNow = hasAdjacentHammerTarget(selfObj, checkFn, unit1, meleeWpn, ignoreAp, curCell)
            local inMeleeAtCand = (not inMeleeNow) and cell1Override and (cell1Override ~= curCell)
                and hasAdjacentHammerTarget(selfObj, checkFn, unit1, meleeWpn, ignoreAp, cell1Override)
            if canAffordHammer and (inMeleeNow or inMeleeAtCand) then
                -- Keep melee equipped whenever the bot already has an enemy in hammer reach (prevents stepping back to shoot)
                if inMeleeNow or not cell1Override or cell1Override == curCell then
                    selectUnitWeapon(_G.main and _G.main.battle, unit1, meleeWpn)
                end
                return false
            end
        end
    end
    return ok, r2, r3
end

local function attachBattleUnitWrappers(battleMgr)
    local b = battleMgr or (type(_G.main) == "table" and _G.main.battle) or nil
    local uTbl = (type(b) == "table") and b.unit or nil
    if type(uTbl) == "table" then
        wrapUnitMethodDirect(uTbl, "newObj", function(orig)
            return function(selfObj, ...)
                local res, r2, r3 = orig(selfObj, ...)
                if type(res) == "table" then
                    local uid = getUnitDefId(res)
                    local skey = uid and UNIT_STRING_KEYS[uid]
                    if skey then
                        res.name = getLoc(skey)
                    end
                    if uid and DUAL_BOT_IDS[uid] then
                        scheduleBattleIntroVoice()
                    end
                end
                return res, r2, r3
            end
        end)
        wrapUnitMethodDirect(uTbl, "checkAttackEnemy", function(orig)
            origCheckAttackEnemyFn = origCheckAttackEnemyFn or orig
            return function(selfObj, arg1, arg2, arg3, ...)
                return handleWeaponUseCheck(true, orig, selfObj, arg1, arg2, arg3, ...)
            end
        end)
        wrapUnitMethodDirect(uTbl, "checkAttackCell", function(orig)
            return function(selfObj, arg1, arg2, arg3, ...)
                return handleWeaponUseCheck(true, orig, selfObj, arg1, arg2, arg3, ...)
            end
        end)
        wrapUnitMethodDirect(uTbl, "checkUseWeaponUnit", function(orig)
            origCheckUseWeaponUnitFn = origCheckUseWeaponUnitFn or orig
            return function(selfObj, arg1, arg2, arg3, ...)
                return handleWeaponUseCheck(false, orig, selfObj, arg1, arg2, arg3, ...)
            end
        end)
        wrapUnitMethodDirect(uTbl, "checkUseWeaponCell", function(orig)
            return function(selfObj, arg1, arg2, arg3, ...)
                return handleWeaponUseCheck(true, orig, selfObj, arg1, arg2, arg3, ...)
            end
        end)
        wrapUnitMethodDirect(uTbl, "afterMove", function(orig)
            return function(selfObj, ...)
                local r1, r2, r3 = orig(selfObj, ...)
                syncAllDualWeaponBots(_G.main and _G.main.battle)
                return r1, r2, r3
            end
        end)
        wrapUnitMethodDirect(uTbl, "beginRound", function(orig)
            return function(selfObj, ...)
                local r1, r2, r3 = orig(selfObj, ...)
                syncAllDualWeaponBots(_G.main and _G.main.battle)
                return r1, r2, r3
            end
        end)
        wrapUnitMethodDirect(uTbl, "attack", function(orig)
            return function(selfObj, arg1, ...)
                if type(arg1) == "table" then
                    local atkUnit = arg1.unit1
                    local wpn = arg1.weapon1
                    local enemy = arg1.enemy1
                    local atkId = getUnitDefId(atkUnit)
                    if atkId and DUAL_BOT_IDS[atkId] and type(wpn) == "table" then
                        if wpn.isMelee then
                            if isBossUnitId(atkId) or math.random() <= 0.80 then
                                playBotVoiceLine(atkUnit, "hammer", isBossUnitId(atkId))
                            end
                        else
                            local chance = isBossUnitId(atkId) and 0.65 or 0.55
                            if math.random() <= chance then
                                playBotVoiceLine(atkUnit, "ranged", false)
                            end
                        end
                    end
                    local r1, r2, r3 = orig(selfObj, arg1, ...)
                    local defId = getUnitDefId(enemy)
                    if defId and DUAL_BOT_IDS[defId] and type(enemy) == "table" then
                        local died = (enemy.isDead == true) or ((enemy.hp or 0) <= 0)
                        if died then
                            playBotVoiceLine(enemy, "death", isBossUnitId(defId))
                        elseif math.random() <= 0.65 then
                            if type(timer) == "table" and type(timer.performWithDelay) == "function" then
                                local targetRef = enemy
                                timer.performWithDelay(250, function()
                                    if type(targetRef) == "table" and not targetRef.isDead and (targetRef.hp or 0) > 0 then
                                        playBotVoiceLine(targetRef, "hurt", false)
                                    end
                                end)
                            else
                                playBotVoiceLine(enemy, "hurt", false)
                            end
                        end
                    end
                    return r1, r2, r3
                end
                return orig(selfObj, arg1, ...)
            end
        end)
    end
    if b then
        attachAi2Wrapper(b)
    end
end

ModAPI.onModule("lib.battle.unit.unit_attack", function(res)
    attachBattleUnitWrappers(_G.main and _G.main.battle)
    return res
end)

ModAPI.onModule("lib.battle.unit.unit_action", function(res)
    attachBattleUnitWrappers(_G.main and _G.main.battle)
    return res
end)

local function installDualWeaponAIHooks()
    if _G.__factory_tagilla_raid_ai_installed then
        attachBattleUnitWrappers(_G.main and _G.main.battle)
        return
    end
    _G.__factory_tagilla_raid_ai_installed = true

    -- Ensure localized names resolve cleanly regardless of mod load order
    ModAPI.wrapClassMethod("battle_unit", "newObj", function(orig, selfObj, ...)
        attachBattleUnitWrappers(_G.main and _G.main.battle)
        local res, r2, r3 = orig(selfObj, ...)
        if type(res) == "table" then
            local uid = getUnitDefId(res)
            local skey = uid and UNIT_STRING_KEYS[uid]
            if skey then
                res.name = getLoc(skey)
            end
            if uid and DUAL_BOT_IDS[uid] then
                scheduleBattleIntroVoice()
            end
        end
        return res, r2, r3
    end)

    -- Keep active displayed weapon icons & unit_attack/unit_action hooks attached across battle load transitions
    if ModAPI.events and type(ModAPI.events.on) == "function" then
        ModAPI.events.on("battle:init", function()
            local b = type(_G.main) == "table" and _G.main.battle or nil
            attachBattleUnitWrappers(b)
            syncAllDualWeaponBots(b)
            scheduleBattleIntroVoice()
        end)
    end

    if type(ModAPI.wrapMethod) == "function" then
        ModAPI.wrapMethod("lib.battle.battle_logic", "initAll", function(orig, selfObj, ...)
            local r1, r2, r3 = orig(selfObj, ...)
            local b = type(_G.main) == "table" and _G.main.battle or selfObj
            attachBattleUnitWrappers(b)
            syncAllDualWeaponBots(b)
            scheduleBattleIntroVoice()
            return r1, r2, r3
        end)
        ModAPI.wrapMethod("lib.battle.battle_logic", "meetEnemy", function(orig, selfObj, ...)
            local arg1 = ...
            captureActiveTagillaArea(arg1)
            local b = type(_G.main) == "table" and _G.main.battle or selfObj
            attachBattleUnitWrappers(b)
            local r1, r2, r3 = orig(selfObj, ...)
            attachBattleUnitWrappers(type(_G.main) == "table" and _G.main.battle or b)
            syncAllDualWeaponBots(type(_G.main) == "table" and _G.main.battle or b)
            scheduleBattleIntroVoice()
            return r1, r2, r3
        end)
    end

    -- Fallback: hook main.battle.meetEnemy directly in case battle instance already existed before onGameBoot
    if type(_G.main) == "table" and type(_G.main.battle) == "table" then
        local bInst = _G.main.battle
        if type(bInst.meetEnemy) == "function" and not wrappedFnSet[bInst.meetEnemy] then
            local origMeet = bInst.meetEnemy
            local wrappedMeet = function(selfObj, ...)
                local arg1 = ...
                captureActiveTagillaArea(arg1)
                attachBattleUnitWrappers(selfObj)
                local r1, r2, r3 = origMeet(selfObj, ...)
                attachBattleUnitWrappers(selfObj)
                syncAllDualWeaponBots(selfObj)
                scheduleBattleIntroVoice()
                return r1, r2, r3
            end
            wrappedFnSet[wrappedMeet] = true
            bInst.meetEnemy = wrappedMeet
        end
        if type(bInst.initAll) == "function" and not wrappedFnSet[bInst.initAll] then
            local origInitAll = bInst.initAll
            local wrappedInitAll = function(selfObj, ...)
                local r1, r2, r3 = origInitAll(selfObj, ...)
                attachBattleUnitWrappers(selfObj)
                syncAllDualWeaponBots(selfObj)
                scheduleBattleIntroVoice()
                return r1, r2, r3
            end
            wrappedFnSet[wrappedInitAll] = true
            bInst.initAll = wrappedInitAll
        end
    end

    -- Keep active displayed weapon icon synced in class ai_new as well
    ModAPI.wrapClassMethod("ai_new", "unitStep", function(orig, selfObj, arg1, ...)
        local b = type(_G.main) == "table" and _G.main.battle or nil
        local unitObj = (type(arg1) == "table" and arg1.unit1) or arg1
        if b then
            attachBattleUnitWrappers(b)
            syncAllDualWeaponBots(b)
        end
        local r1, r2, r3 = orig(selfObj, arg1, ...)
        if b and type(unitObj) == "table" then
            syncDualWeaponStance(unitObj, b)
        end
        return r1, r2, r3
    end)

    attachBattleUnitWrappers(_G.main and _G.main.battle)
end

-- ============================================================================
-- 5. Workplace, Factory & Zavod Random Event Injection (Explore Ambush + Direct Raid)
-- ============================================================================
local function patchFactoryEvent(ev, locTier)
    if type(ev) ~= "table" or type(ev.choiceTable) ~= "table" or type(ev.episodeTable) ~= "table" then
        return false
    end
    if ev._tagillaPatched then
        return false
    end

    local squadSaiga = "factory_tagilla_squad_saiga"
    local squadAk = "factory_tagilla_squad_ak"
    if locTier == "workplace" then
        squadSaiga = "workplace_tagilla_squad_saiga"
        squadAk = "workplace_tagilla_squad_ak"
    elseif locTier == "zavod" then
        squadSaiga = "zavod_tagilla_squad_saiga"
        squadAk = "zavod_tagilla_squad_ak"
    end
    local epImage = "event_bandits_miniloc"

    -- Choices to fight each Tagilla squad
    local chSaigaIdx = #ev.choiceTable + 1
    ev.choiceTable[chSaigaIdx] = {
        enemyId = squadSaiga,
        isInstantBattle = true,
        onAfterLose = {
            isEscapeFromArea = true,
            isEventPause = true,
        },
        textId = { "enemies", "attack" },
    }

    local chAkIdx = #ev.choiceTable + 1
    ev.choiceTable[chAkIdx] = {
        enemyId = squadAk,
        isInstantBattle = true,
        onAfterLose = {
            isEscapeFromArea = true,
            isEventPause = true,
        },
        textId = { "enemies", "attack" },
    }

    local quitIdx = 2
    for idx, ch in ipairs(ev.choiceTable) do
        if type(ch) == "table" and ch.isEscapeFromArea == true and not ch.enemyId and not ch.enemyEventGroup and not ch.enemyList then
            quitIdx = idx
            break
        end
    end

    local origEpisodeCount = #ev.episodeTable

    -- Ambush episodes for normal scavenging inside Production Workshop / Factory / Zavod
    local epAmbushSaigaIdx = #ev.episodeTable + 1
    ev.episodeTable[epAmbushSaigaIdx] = {
        chance = 0.35,
        choiceList = { chSaigaIdx, quitIdx },
        imageId = epImage,
        textId = { "randomEvent", "tagilla_factory_ambush", "episode", 1 },
    }
    local epAmbushAkIdx = #ev.episodeTable + 1
    ev.episodeTable[epAmbushAkIdx] = {
        chance = 0.35,
        choiceList = { chAkIdx, quitIdx },
        imageId = epImage,
        textId = { "randomEvent", "tagilla_factory_ambush", "episode", 2 },
    }

    if type(ev.choiceTable[1]) == "table" and type(ev.choiceTable[1].goToEpisode) == "table" then
        local g = ev.choiceTable[1].goToEpisode
        g[#g + 1] = epAmbushSaigaIdx
        g[#g + 1] = epAmbushAkIdx
    end

    -- Dedicated guaranteed Raid episodes + button on ALL vanilla episodes (including Madman Ep 4)
    local epRaidSaigaIdx = #ev.episodeTable + 1
    ev.episodeTable[epRaidSaigaIdx] = {
        chance = 0.5,
        choiceList = { chSaigaIdx, quitIdx },
        imageId = epImage,
        textId = { "randomEvent", "tagilla_factory_ambush", "episode", 1 },
    }
    local epRaidAkIdx = #ev.episodeTable + 1
    ev.episodeTable[epRaidAkIdx] = {
        chance = 1.0,
        choiceList = { chAkIdx, quitIdx },
        imageId = epImage,
        textId = { "randomEvent", "tagilla_factory_ambush", "episode", 2 },
    }

    local chRaidIdx = #ev.choiceTable + 1
    ev.choiceTable[chRaidIdx] = {
        goToEpisode = { epRaidSaigaIdx, epRaidAkIdx },
        textId = { "randomEvent", "tagilla_factory_ambush", "choice", 1 },
    }

    for epIdx = 1, origEpisodeCount do
        local ep = ev.episodeTable[epIdx]
        if type(ep) == "table" and type(ep.choiceList) == "table" then
            local alreadyPresent = false
            for _, cId in ipairs(ep.choiceList) do
                if cId == chRaidIdx then
                    alreadyPresent = true
                    break
                end
            end
            if not alreadyPresent then
                local inserted = false
                for i, cId in ipairs(ep.choiceList) do
                    if cId == quitIdx then
                        table.insert(ep.choiceList, i, chRaidIdx)
                        inserted = true
                        break
                    end
                end
                if not inserted then
                    ep.choiceList[#ep.choiceList + 1] = chRaidIdx
                end
            end
        end
    end

    ev._tagillaPatched = true
    return true
end

local function buildDirectRaidEvent(eventId, tierImageId, squadSaiga, squadAk)
    return {
        id = eventId,
        isRemoveOnPause = true,
        notArea = true,
        isAlwaysFirstEpisode = true,
        choiceTable = {
            [1] = {
                goToEpisode = { 2, 3 },
                textId = { "randomEvent", "tagilla_factory_ambush", "choice", 1 },
            },
            [2] = {
                textId = { "randomEvent", "tagilla_factory_ambush", "choice", 2 },
            },
            [3] = {
                enemyId = squadSaiga,
                isInstantBattle = true,
                onAfterLose = {
                    isEscapeFromArea = true,
                    isEventPause = true,
                },
                textId = { "enemies", "attack" },
            },
            [4] = {
                enemyId = squadAk,
                isInstantBattle = true,
                onAfterLose = {
                    isEscapeFromArea = true,
                    isEventPause = true,
                },
                textId = { "enemies", "attack" },
            },
            [5] = {
                isEscapeFromArea = true,
                isEventPause = true,
                textId = { "buttons", "quit" },
            },
        },
        episodeTable = {
            [1] = {
                choiceList = { 1, 2 },
                imageId = tierImageId,
                textId = { "randomEvent", "tagilla_factory_ambush", "episode", 3 },
            },
            [2] = {
                chance = 0.5,
                choiceList = { 3, 5 },
                imageId = "event_bandits_miniloc",
                textId = { "randomEvent", "tagilla_factory_ambush", "episode", 1 },
            },
            [3] = {
                chance = 1.0,
                choiceList = { 4, 5 },
                imageId = "event_bandits_miniloc",
                textId = { "randomEvent", "tagilla_factory_ambush", "episode", 2 },
            },
        },
    }
end

local function installLocationRaidHooks(reOverride)
    local reInst = (type(reOverride) == "table" and reOverride) or (_G.main and _G.main.randomEvent)
    if type(reInst) ~= "table" then
        return
    end

    if type(reInst.enterToArea) == "function" and not wrappedFnSet[reInst.enterToArea] then
        local origEnter = reInst.enterToArea
        local wrappedEnter = function(selfObj, area, ...)
            local r1, r2, r3 = origEnter(selfObj, area, ...)
            if type(area) == "table" and type(area.id) == "string" and area.id ~= "" then
                local tier = resolveTagillaTierForArea(area)
                if tier and (not isTagillaDefeatedOnArea(area.id)) and (not sessionSkippedAreas[area.id]) then
                    local inBattle = _G.main and _G.main.cache and type(_G.main.cache.get) == "function" and _G.main.cache:get("isBattle")
                    local activeEvId = _G.main and _G.main.character and type(_G.main.character.get) == "function" and _G.main.character:get("randomEventId")
                    local savedAreaEv = _G.main and _G.main.character and type(_G.main.character.get) == "function" and _G.main.character:get("randomEventArea", area.id)
                    local isWinOpen = _G.main and _G.main.interface and type(_G.main.interface.isOpen) == "function" and _G.main.interface:isOpen("random_event")
                    local directId = DIRECT_RAID_EVENT_BY_TIER[tier]
                    if (not inBattle) and (not activeEvId) and (not savedAreaEv) and (not isWinOpen) and directId and type(selfObj.get) == "function" and selfObj:get(directId) ~= nil then
                        activeDirectRaidAreaId = area.id
                        selfObj:run({ id = directId, notArea = true })
                    end
                end
            end
            return r1, r2, r3
        end
        wrappedFnSet[wrappedEnter] = true
        reInst.enterToArea = wrappedEnter
    end

    if type(reInst.afterBattle) == "function" and not wrappedFnSet[reInst.afterBattle] then
        local origAfterBattle = reInst.afterBattle
        local wrappedAfterBattle = function(selfObj, params, ...)
            if activeTagillaBattleAreaId then
                local isLoseOrEscape = type(params) == "table" and (params.isEscape == true or params.isEventPause == true or params.isEscapeFromArea == true)
                if not isLoseOrEscape then
                    markTagillaAreaDefeated(activeTagillaBattleAreaId)
                end
                activeTagillaBattleAreaId = nil
            end
            return origAfterBattle(selfObj, params, ...)
        end
        wrappedFnSet[wrappedAfterBattle] = true
        reInst.afterBattle = wrappedAfterBattle
    end

    if type(reInst.complete) == "function" and not wrappedFnSet[reInst.complete] then
        local origComplete = reInst.complete
        local wrappedComplete = function(selfObj, params, ...)
            local evId = nil
            if type(params) == "table" then
                evId = (type(params.obj) == "table" and params.obj.id) or params.id or (type(params.info) == "table" and params.info.eventId)
            end
            if evId and DIRECT_RAID_EVENT_SET[evId] and activeDirectRaidAreaId then
                local isPausedOrDead = type(params) == "table" and (params.isEventPause == true or params.isDeath == true)
                if not isPausedOrDead then
                    sessionSkippedAreas[activeDirectRaidAreaId] = true
                end
                activeDirectRaidAreaId = nil
            end
            return origComplete(selfObj, params, ...)
        end
        wrappedFnSet[wrappedComplete] = true
        reInst.complete = wrappedComplete
    end
end

ModAPI.onModule("lib.random_event.obj_list.random_event_list", function(list)
    if type(list) ~= "table" then
        return list
    end
    local targets = {
        miniloc_battle_workplace_bandit = "workplace",
        miniloc_battle_workplace_insect = "workplace",
        miniloc_battle_factory_bandit = "factory",
        miniloc_battle_factory_insect = "factory",
        miniloc_battle_zavod_bandit = "zavod",
        miniloc_battle_zavod_insect = "zavod",
    }
    local patchedCount = 0
    for _, ev in ipairs(list) do
        if type(ev) == "table" and ev.id and targets[ev.id] ~= nil then
            if patchFactoryEvent(ev, targets[ev.id]) then
                patchedCount = patchedCount + 1
            end
        end
    end
    local _, directAdded = appendUniqueById(list, {
        buildDirectRaidEvent("tagilla_direct_raid_workplace", "event_city_workshop", "workplace_tagilla_squad_saiga", "workplace_tagilla_squad_ak"),
        buildDirectRaidEvent("tagilla_direct_raid_factory", "event_city_factory", "factory_tagilla_squad_saiga", "factory_tagilla_squad_ak"),
        buildDirectRaidEvent("tagilla_direct_raid_zavod", "event_city_zavod", "zavod_tagilla_squad_saiga", "zavod_tagilla_squad_ak"),
    })
    ModAPI.log(MOD_ID .. ": patched " .. tostring(patchedCount) .. " workplace/factory/zavod location event(s), added " .. tostring(directAdded) .. " direct-raid fallback event(s)")
    return list
end)

ModAPI.onModule("lib.random_event.random_event_logic", function(reMod)
    installLocationRaidHooks(reMod)
    return reMod
end)

if ModAPI and type(ModAPI.onClass) == "function" then
    ModAPI.onClass("random_event", function(clsTbl)
        installLocationRaidHooks(clsTbl)
    end)
end

if ModAPI and ModAPI.events and type(ModAPI.events.on) == "function" then
    ModAPI.events.on("game:start:post", function()
        installLocationRaidHooks()
    end)
    ModAPI.events.on("game:load:post", function()
        installLocationRaidHooks()
    end)
end

-- ============================================================================
-- 6. Localization (English + Vietnamese + _G.strings Nested Fallback)
-- ============================================================================
if type(ModAPI.addLocalization) == "function" then
    ModAPI.addLocalization({ en = isVietnameseActive() and STRINGS_VI or STRINGS_EN })
elseif type(ModAPI.addStrings) == "function" then
    ModAPI.addStrings("en", isVietnameseActive() and STRINGS_VI or STRINGS_EN)
end

local function populateGlobalStringsNested(gs, flatMap)
    if type(gs) ~= "table" or type(flatMap) ~= "table" then
        return
    end
    for fullKey, val in pairs(flatMap) do
        local parts = {}
        for seg in string.gmatch(fullKey, "[^%.]+") do
            local num = tonumber(seg)
            parts[#parts + 1] = num or seg
        end
        local cur = gs
        for i = 1, #parts - 1 do
            local k = parts[i]
            if type(cur[k]) ~= "table" then
                cur[k] = {}
            end
            cur = cur[k]
        end
        cur[parts[#parts]] = val
    end
end

ModAPI.onGameBoot(function()
    if not (ModAPI and type(ModAPI.registerAssets) == "function") then
        installAssetOverlay()
    end
    installDualWeaponAIHooks()
    installLocationRaidHooks()
    if type(_G.strings) == "table" then
        populateGlobalStringsNested(_G.strings, isVietnameseActive() and STRINGS_VI or STRINGS_EN)
    end
    local unitList = package.loaded["lib.battle.obj_list.unit_bandit_list"]
    if type(unitList) == "table" then
        for _, u in ipairs(unitList) do
            if type(u) == "table" and u.id and UNIT_STRING_KEYS[u.id] then
                u.name = getLoc(UNIT_STRING_KEYS[u.id])
            end
        end
    end
    local squadList = package.loaded["lib.battle.obj_list.enemy_bandit_list"]
    if type(squadList) == "table" then
        for _, sq in ipairs(squadList) do
            if type(sq) == "table" and sq.id and TAGILLA_SQUAD_IDS[sq.id] then
                sq.name = getLoc("enemies.tagilla_squad.name")
            end
        end
    end
    local phraseList = package.loaded["lib.battle.obj_list.unit_phrase_list"]
    if type(phraseList) == "table" then
        for _, ph in ipairs(phraseList) do
            if type(ph) == "table" and ph.id and PHRASE_KEY_BY_ID[ph.id] then
                ph.text = getLoc(PHRASE_KEY_BY_ID[ph.id])
            end
        end
    end
    ModAPI.log(MOD_ID .. ": boot complete (Tagilla Factory Boss + Dual-Weapon AI + Voice Lines active)")
end)
