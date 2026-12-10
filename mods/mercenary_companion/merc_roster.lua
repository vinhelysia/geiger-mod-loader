-- Mercenary Roster, Settlement Recruitment, Progression & Save-Safe Gear Transfers
-- Day R Survival 1.920.1.2+ | ModLoader v4.0 ("Forge Core") | Lua 5.1

local M = {}

local floor = math.floor
local ceil = math.ceil
local max = math.max
local min = math.min
local abs = math.abs
local sformat = string.format
local slower = string.lower

M.MOD_ID = "mercenary_companion"
M.MAX_ROSTER = 4
M.MAX_AMMO_SLOTS = 10
M.MAX_MED_SLOTS = 6
M.MAX_LEVEL = 50

-- Bilingual live localization helper (English + Vietnamese parity with vietnamese_translation)
function M.isVietnamese()
    local mainTbl = _G.main
    if type(mainTbl) == "table" then
        if type(mainTbl.language) == "table" and type(mainTbl.language.getLanguage) == "function" then
            local ok, lang = pcall(mainTbl.language.getLanguage, mainTbl.language)
            if ok and (lang == "vi" or lang == "vi_v2") then return true end
        end
        if type(mainTbl.setting) == "table" and type(mainTbl.setting.get) == "function" then
            local ok2, lang2 = pcall(mainTbl.setting.get, mainTbl.setting, "language")
            if ok2 and (lang2 == "vi" or lang2 == "vi_v2") then return true end
        end
    end
    if _G.CURRENT_LANGUAGE == "vi" or _G.CURRENT_LANGUAGE == "vi_v2" then
        return true
    end
    return false
end

function M.tr(enText, viText)
    if M.isVietnamese() and type(viText) == "string" and viText ~= "" then
        return viText
    end
    return tostring(enText or "")
end

-- Verified 21 Day R 1.920.1.2 story settlements + currencies (from lib.base_npc.obj_list.base_npc_list & lib.location.obj_list.base_npc_list)
M.SETTLEMENTS = {
    { baseId = "base_olonec",       locId = "olonec_base",       nameEn = "Olonets",       nameVi = "Olonets",       currency = "black_ruble", cost = 280,  caps = 60,  tier = 1, minLvl = 1,  x = 2.61, y = 3.79 },
    { baseId = "base_leningrad",    locId = "leningrad_base",    nameEn = "Leningrad",     nameVi = "Leningrad",     currency = "black_ruble", cost = 360,  caps = 75,  tier = 1, minLvl = 2,  x = 2.41, y = 4.02 },
    { baseId = "base_tver",         locId = "tver_base",         nameEn = "Tver",          nameVi = "Tver",          currency = "black_ruble", cost = 440,  caps = 85,  tier = 1, minLvl = 4,  x = 2.66, y = 4.61 },
    { baseId = "base_ryazan",       locId = "ryazan_base",       nameEn = "Ryazan",        nameVi = "Ryazan",        currency = "black_ruble", cost = 520,  caps = 95,  tier = 1, minLvl = 5,  x = 2.86, y = 5.02 },
    { baseId = "base_tula",         locId = "tula_base",         nameEn = "Tula",          nameVi = "Tula",          currency = "black_ruble", cost = 600,  caps = 105, tier = 2, minLvl = 6,  x = 2.72, y = 5.10 },
    { baseId = "base_briansk",      locId = "briansk_base",      nameEn = "Bryansk",       nameVi = "Bryansk",       currency = "black_ruble", cost = 680,  caps = 115, tier = 2, minLvl = 7,  x = 2.48, y = 5.25 },
    { baseId = "base_gorenichi",    locId = "kiev_base",         nameEn = "Kiev",          nameVi = "Kiev",          currency = "black_ruble", cost = 750,  caps = 125, tier = 2, minLvl = 8,  x = 2.24, y = 5.62 },
    { baseId = "base_voronej",      locId = "voronej_base",      nameEn = "Voronezh",      nameVi = "Voronezh",      currency = "black_ruble", cost = 820,  caps = 135, tier = 2, minLvl = 9,  x = 2.79, y = 5.58 },
    { baseId = "base_rostov",       locId = "rostov_base",       nameEn = "Rostov",        nameVi = "Rostov",        currency = "black_ruble", cost = 900,  caps = 145, tier = 2, minLvl = 10, x = 2.77, y = 6.18 },
    { baseId = "base_arzamas",      locId = "arzamas_base",      nameEn = "Arzamas",       nameVi = "Arzamas",       currency = "black_ruble", cost = 980,  caps = 155, tier = 2, minLvl = 11, x = 3.16, y = 5.05 },
    { baseId = "base_izhevsk",      locId = "izhevsk_base",      nameEn = "Izhevsk",       nameVi = "Izhevsk",       currency = "black_ruble", cost = 1100, caps = 170, tier = 2, minLvl = 12, x = 3.77, y = 5.18 },
    { baseId = "base_magnitogorsk", locId = "base2",             nameEn = "Magnitogorsk",  nameVi = "Magnitogorsk",  currency = "iron_nut",    cost = 950,  caps = 190, tier = 3, minLvl = 14, x = 3.94, y = 6.03 },
    { baseId = "base_chelyabinsk",  locId = "chelyabinsk_base",  nameEn = "Chelyabinsk",   nameVi = "Chelyabinsk",   currency = "iron_nut",    cost = 1150, caps = 210, tier = 3, minLvl = 15, x = 4.35, y = 5.91 },
    { baseId = "base_sverdlovsk",   locId = "base4",             nameEn = "Sverdlovsk",    nameVi = "Sverdlovsk",    currency = "iron_nut",    cost = 1250, caps = 225, tier = 3, minLvl = 16, x = 4.45, y = 5.55 },
    { baseId = "base_kurgan",       locId = "kurgan_base",       nameEn = "Kurgan",        nameVi = "Kurgan",        currency = "iron_nut",    cost = 1350, caps = 240, tier = 3, minLvl = 17, x = 4.74, y = 5.96 },
    { baseId = "base_tymen",        locId = "tymen_base",        nameEn = "Tyumen",        nameVi = "Tyumen",        currency = "iron_nut",    cost = 1500, caps = 260, tier = 3, minLvl = 18, x = 5.03, y = 5.75 },
    { baseId = "base_surgut",       locId = "surgut_base",       nameEn = "Surgut",        nameVi = "Surgut",        currency = "iron_nut",    cost = 1650, caps = 280, tier = 3, minLvl = 20, x = 5.55, y = 5.01 },
    { baseId = "base_omsk",         locId = "omsk_base",         nameEn = "Omsk",          nameVi = "Omsk",          currency = "ration_card", cost = 1200, caps = 310, tier = 4, minLvl = 22, x = 5.64, y = 6.66 },
    { baseId = "base_novosibirsk",  locId = "novosibirsk_base",  nameEn = "Novosibirsk",   nameVi = "Novosibirsk",   currency = "ration_card", cost = 1450, caps = 340, tier = 4, minLvl = 24, x = 6.79, y = 6.97 },
    { baseId = "base_krasnoyarsk",  locId = "krasnoyarsk_base",  nameEn = "Krasnoyarsk",   nameVi = "Krasnoyarsk",   currency = "ration_card", cost = 1700, caps = 375, tier = 4, minLvl = 26, x = 7.94, y = 6.98 },
    { baseId = "base_irkutsk",      locId = "irkutsk_base",      nameEn = "Irkutsk",       nameVi = "Irkutsk",       currency = "ration_card", cost = 2000, caps = 420, tier = 4, minLvl = 28, x = 9.39, y = 7.81 },
}

M.CURRENCY_NAMES = {
    black_ruble = { en = "Black Rubles", vi = "Rúp Đen" },
    iron_nut    = { en = "Iron Nuts",    vi = "Đai Ốc Sắt" },
    ration_card = { en = "Ration Cards", vi = "Phiếu Khẩu Phần" },
    caps        = { en = "Caps",         vi = "Nắp Chai" },
}

-- 4 Human Squadmate Archetypes with 20 Verified Vanilla Day R Unit Portrait Variants (5 per role)
M.ROLES = {
    breacher = {
        id = "breacher",
        order = 1,
        titleEn = "Breacher / Pointman",
        titleVi = "Xung Kích / Mở Đường",
        shortEn = "BREACHER",
        shortVi = "XUNG KÍCH",
        portraitAsset = "image/battle/unit_icon/bandit/a5.png",
        variants = {
            { path = "image/battle/unit_icon/bandit/a5.png",       en = "Assault Helmet",     vi = "Mũ Sắt Xung Kích" },
            { path = "image/battle/unit_icon/ally9.png",           en = "Scarred Pointman",   vi = "Trinh Sát Mặt Thẹo" },
            { path = "image/battle/unit_icon/ally4.png",           en = "Respirator Raider",  vi = "Mặt Nạ Phòng Độc" },
            { path = "image/battle/unit_icon/stepnoj_soldier.png", en = "Garrison Rifleman",  vi = "Lính Đồn Trú" },
            { path = "image/battle/unit_icon/ryazan_rozman.png",   en = "Veteran Mercenary",  vi = "Lính Đánh Thuê Cựu Binh" },
        },
        baseHp = 130,
        hpPerLevel = 3.2,
        speed = 3,
        apStart = 4,
        apRegen = 4,
        apMax = 9,
        dodgeChance = 0.08,
        bonusArmor = 20,
        workloadGrams = 12000,
        searchSpeed = 0.06,
        graphicLight = 0,
        cqbDamageMult = 0.15,
        summaryEn = "+30 HP, +15% CQB/Shotgun/SMG/Melee dmg, +12 kg carry",
        summaryVi = "+30 Máu, +15% sát thương Cận chiến/Shotgun/SMG, +12 kg tải",
        perks = {
            { lvl = 5,  en = "Pointman Conditioning (+20 Max HP)",        vi = "Thể Lực Xung Kích (+20 Máu tối đa)" },
            { lvl = 15, en = "Breach Stride (+1 Move Tile Speed)",        vi = "Bước Tiến Phá Cửa (+1 Ô di chuyển)" },
            { lvl = 25, en = "Evasive Footwork (+10% Dodge Chance)",      vi = "Bộ Pháp Né Đạn (+10% Né tránh)" },
            { lvl = 35, en = "Adrenaline Surge (+1 AP Regen / Turn)",     vi = "Bùng Nổ Adrenaline (+1 Hồi AP / Lượt)" },
            { lvl = 50, en = "Shock Assault (+20% All Close-Range Dmg)",  vi = "Đột Kích Thép (+20% Sát thương tầm gần)" },
        },
    },
    marksman = {
        id = "marksman",
        order = 2,
        titleEn = "Marksman / Recon Scout",
        titleVi = "Xạ Thủ / Trinh Sát",
        shortEn = "MARKSMAN",
        shortVi = "XẠ THỦ",
        portraitAsset = "image/battle/unit_icon/ally10.png",
        variants = {
            { path = "image/battle/unit_icon/ally10.png",             en = "Stalker Hood",       vi = "Mũ Trùm Stalker" },
            { path = "image/battle/unit_icon/emba/huntress_ally.png", en = "Recon Sharpshooter", vi = "Nữ Xạ Thủ Trinh Sát" },
            { path = "image/battle/unit_icon/ally5.png",              en = "GP-5 Recon Scout",   vi = "Trinh Sát Mặt Nạ GP-5" },
            { path = "image/battle/unit_icon/Ryazan_Viktor.png",      en = "Wasteland Ranger",   vi = "Thợ Săn Hoang Mạc" },
            { path = "image/battle/unit_icon/bandit/rcamo.png",       en = "Ghillie Sniper",     vi = "Xạ Thủ Ngụy Trang" },
        },
        baseHp = 105,
        hpPerLevel = 2.4,
        speed = 3,
        apStart = 5,
        apRegen = 4,
        apMax = 9,
        dodgeChance = 0.12,
        bonusArmor = 0,
        workloadGrams = 10000,
        searchSpeed = 0.15,
        graphicLight = 1,
        rifleRangeBonus = 1,
        critBonus = 0.12,
        summaryEn = "+1 Rifle Range, +12% Crit, +15% Search Speed & +1 Light",
        summaryVi = "+1 Tầm bắn Súng trường, +12% Chí mạng, +15% Tốc độ lục soát",
        perks = {
            { lvl = 5,  en = "Calibrated Optics (+8% Crit Chance)",       vi = "Kính Ngắm Chuẩn (+8% Tỷ lệ chí mạng)" },
            { lvl = 15, en = "Stalker Endurance (+15 Max HP)",            vi = "Sức Bền Trinh Sát (+15 Máu tối đa)" },
            { lvl = 25, en = "Long-Barrel Mastery (+1 Extra Rifle Range)",vi = "Bậc Thầy Bắn Tỉa (+1 Tầm bắn Súng trường)" },
            { lvl = 35, en = "Patient Overwatch (+1 Max AP)",             vi = "Đón Lõng Điềm Tĩnh (+1 AP tối đa)" },
            { lvl = 50, en = "Deadeye Execution (+20% Crit Damage)",      vi = "Phát Bắn Tử Huyệt (+20% Sát thương chí mạng)" },
        },
    },
    corpsman = {
        id = "corpsman",
        order = 3,
        titleEn = "Field Medic / Stalker",
        titleVi = "Quân Y / Stalker",
        shortEn = "MEDIC",
        shortVi = "QUÂN Y",
        portraitAsset = "image/battle/unit_icon/ally6.png",
        variants = {
            { path = "image/battle/unit_icon/ally6.png",        en = "Hazmat Corpsman",   vi = "Quân Y Phòng Hóa" },
            { path = "image/battle/unit_icon/ally8.png",        en = "Tactical Medic",    vi = "Nữ Quân Y Chiến Thuật" },
            { path = "image/battle/unit_icon/ryazan_belov.png", en = "Field Surgeon",     vi = "Bác Sĩ Dã Chiến" },
            { path = "image/battle/unit_icon/ally1.png",        en = "Survivor Medic",    vi = "Y Tá Sinh Tồn" },
            { path = "image/battle/unit_icon/ally_courier.png", en = "Trauma Runner",     vi = "Cứu Thương Chiến Tuyến" },
        },
        baseHp = 115,
        hpPerLevel = 2.8,
        speed = 3,
        apStart = 4,
        apRegen = 4,
        apMax = 9,
        dodgeChance = 0.10,
        bonusArmor = 10,
        workloadGrams = 16000,
        searchSpeed = 0.12,
        graphicLight = 1,
        healMult = 0.50,
        triagePostBattle = 15,
        summaryEn = "+50% Med Healing, +15 Post-Battle Triage, +16 kg carry",
        summaryVi = "+50% Hiệu quả Y tế, +15 Máu sơ cứu sau trận, +16 kg tải",
        perks = {
            { lvl = 5,  en = "Combat Triage (+20 Post-Battle Stabilize)", vi = "Sơ Cứu Chiến Trường (+20 Hồi máu sau trận)" },
            { lvl = 15, en = "Hazmat Training (+20 Max HP & Rad Resist)", vi = "Huấn Luyện Phòng Hóa (+20 Máu & Kháng xạ)" },
            { lvl = 25, en = "Surgeon Hands (+25% Extra Med Efficiency)", vi = "Bàn Tay Phẫu Thuật (+25% Hiệu quả thuốc)" },
            { lvl = 35, en = "Rapid Responder (+1 Move Tile Speed)",      vi = "Cấp Cứu Thần Tốc (+1 Ô di chuyển)" },
            { lvl = 50, en = "Miracle Trauma Kit (+1 AP Regen / Turn)",   vi = "Hồi Sinh Chiến Tuyến (+1 Hồi AP / Lượt)" },
        },
    },
    heavy = {
        id = "heavy",
        order = 4,
        titleEn = "Heavy Gunner / Mule",
        titleVi = "Hỏa Lực Hạng Nặng",
        shortEn = "HEAVY",
        shortVi = "HẠNG NẶNG",
        portraitAsset = "image/battle/unit_icon/bandit/mg3.png",
        variants = {
            { path = "image/battle/unit_icon/bandit/mg3.png", en = "Fur-Cap Gunner",     vi = "Xạ Thủ Đại Liên Mũ Lông" },
            { path = "image/battle/unit_icon/ally7.png",      en = "Siberian Sapper",    vi = "Công Binh Siberia" },
            { path = "image/battle/unit_icon/ally3.png",      en = "VDV Veteran",        vi = "Cựu Binh Dù VDV" },
            { path = "image/battle/unit_icon/ally2.png",      en = "Ushanka Veteran",    vi = "Cựu Binh Mũ Ushanka" },
            { path = "image/battle/unit_icon/yuriy.png",      en = "Squad Commander",    vi = "Chỉ Huy Hỏa Lực" },
        },
        baseHp = 145,
        hpPerLevel = 3.6,
        speed = 2,
        apStart = 5,
        apRegen = 4,
        apMax = 10,
        dodgeChance = 0.04,
        bonusArmor = 45,
        workloadGrams = 25000,
        searchSpeed = 0.05,
        graphicLight = 0,
        armorDamageMult = 0.20,
        summaryEn = "+25 kg Carry Capacity, +45 Base Armor, +20% Armor Shred",
        summaryVi = "+25 kg Sức mang vác, +45 Giáp nền, +20% Phá giáp",
        perks = {
            { lvl = 5,  en = "Pack Frame Harness (+10 kg Carry Bonus)",   vi = "Khung Ba Lô Thép (+10 kg Sức mang vác)" },
            { lvl = 15, en = "Ballistic Rigging (+35 Bonus Battle Armor)",vi = "Giáp Gia Cường (+35 Giáp chiến đấu)" },
            { lvl = 25, en = "Conditioned March (+1 Move Tile Speed)",    vi = "Hành Quân Bền Bỉ (+1 Ô di chuyển)" },
            { lvl = 35, en = "Sustained Volley (+1 Start AP)",            vi = "Loạt Đạn Áp Chế (+1 AP khởi đầu)" },
            { lvl = 50, en = "Juggernaut (+15 kg Carry & +35 HP)",        vi = "Pháo Đài Di Động (+15 kg Tải & +35 Máu)" },
        },
    },
}

M.ROLE_ORDER = { "breacher", "marksman", "corpsman", "heavy" }

M.CALLSIGNS = {
    breacher = { "Vityaz", "Kedr", "Berkut", "bars", "Grom", "Taiga", "Zubr", "Buran" },
    marksman = { "Sokol", "Korshun", "Yastreb", "Sever", "Tuman", "Leshy", "Volk", "Sneg" },
    corpsman = { "Doc", "Znakhar", "Bint", "Skalpel", "Puls", "Krest", "Iskra", "shmel" },
    heavy    = { "Molot", "Granit", "Ural", "titan", "Bulat", "Kovalsky", "Medved", "Bastion" },
}

-- Recognized food / ration items from CAR for feeding companions
M.FOOD_NUTRITION = {
    beef_can = 45, porridge_can = 40, rich_soup = 50, hearty_soup = 45, simple_soup = 32,
    sausage = 35, salo = 38, drymeat = 35, dryFish = 30, fried_tough_meat = 30,
    fried_fat_meat = 38, fried_chopmeat = 35, fried_fish = 28, boiled_buckwheat = 30,
    boiled_rice = 30, boiled_pasta = 32, rusk = 22, condensed_milk = 40, cheese = 32,
    bread = 28, bottled_water = 15, clean_water = 12, tea = 18, coffee = 20,
    pepsicola = 20, jam = 30, honey = 32, apple = 15, corn = 18,
}

-- Recognized medical / trauma recovery items from CAR + combat_stims
M.MED_HEAL_VALUES = {
    bint = { hp = 20, cureWound = false },
    sterile_bandage = { hp = 35, cureWound = true },
    medicine1 = { hp = 45, cureWound = true },     -- painkillers / basic med
    medicine3 = { hp = 50, cureWound = true },
    medicine7 = { hp = 65, cureWound = true },
    medicine9 = { hp = 85, cureWound = true },
    healing_salve = { hp = 30, cureWound = true },
    bryocarm = { hp = 60, cureWound = true },
    propital_injector = { hp = 75, cureWound = true },
    etg_change_injector = { hp = 120, cureWound = true },
    zagustin_injector = { hp = 45, cureWound = true },
    sj6_injector = { hp = 30, cureWound = false },
}

function M.defaultSaveTable()
    return {
        version = 2,
        nextUid = 1,
        selectedIdx = 1,
        starterGrantClaimed = false,
        roster = {},
        companyFine = {
            active = false,
            currency = "black_ruble",
            amount = 0,
            baseRubleEquiv = 0,
            capsAmount = 0,
            kiaCount = 0,
            lastKiaCallsign = "",
            lastKiaRole = "breacher",
            lastKiaLevel = 1,
            lostStacks = 0,
        },
        totalKiaCount = 0,
        kiaHistory = {},
        settings = {
            maxActiveInBattle = 1,
            shareHeroAmmoFallback = false,
            allowFieldRadioHire = false,
            calloutBubbles = true,
            hudVisible = true,
            hudNormX = 0.18,
            hudNormY = 0.08,
        },
        lastToast = "",
    }
end

-- Regional currency parity weights so fines remain payable if the player travels to a new settlement tier
M.CURRENCY_WEIGHT = {
    black_ruble = 1.00,
    iron_nut    = 1.35,
    ration_card = 1.75,
}

local function clampVariant(v, lo, hi)
    local n = floor(tonumber(v) or lo)
    if n < lo then return lo end
    if n > hi then return hi end
    return n
end

function M.sanitizeSaveTable(tbl)
    local def = M.defaultSaveTable()
    if type(tbl) ~= "table" then return def end
    tbl.version = 2
    tbl.nextUid = max(1, floor(tonumber(tbl.nextUid) or 1))
    tbl.selectedIdx = max(1, floor(tonumber(tbl.selectedIdx) or 1))
    tbl.starterGrantClaimed = (tbl.starterGrantClaimed == true)
    tbl.totalKiaCount = max(0, floor(tonumber(tbl.totalKiaCount) or 0))
    if type(tbl.kiaHistory) ~= "table" then tbl.kiaHistory = {} end
    if type(tbl.roster) ~= "table" then tbl.roster = {} end
    if type(tbl.settings) ~= "table" then tbl.settings = {} end
    for k, v in pairs(def.settings) do
        if tbl.settings[k] == nil then
            tbl.settings[k] = v
        end
    end
    tbl.settings.maxActiveInBattle = (tonumber(tbl.settings.maxActiveInBattle) == 2) and 2 or 1

    if type(tbl.companyFine) ~= "table" then
        tbl.companyFine = def.companyFine
    else
        local cf = tbl.companyFine
        cf.active = (cf.active == true)
        cf.currency = (type(cf.currency) == "string" and M.CURRENCY_WEIGHT[cf.currency]) and cf.currency or "black_ruble"
        cf.amount = max(0, floor(tonumber(cf.amount) or 0))
        cf.baseRubleEquiv = max(0, floor(tonumber(cf.baseRubleEquiv) or floor(cf.amount * (M.CURRENCY_WEIGHT[cf.currency] or 1.0))))
        cf.capsAmount = max(0, floor(tonumber(cf.capsAmount) or 0))
        cf.kiaCount = max(0, floor(tonumber(cf.kiaCount) or (cf.active and 1 or 0)))
        cf.lastKiaCallsign = tostring(cf.lastKiaCallsign or "")
        cf.lastKiaRole = (type(cf.lastKiaRole) == "string" and M.ROLES[cf.lastKiaRole]) and cf.lastKiaRole or "breacher"
        cf.lastKiaLevel = max(1, floor(tonumber(cf.lastKiaLevel) or 1))
        cf.lostStacks = max(0, floor(tonumber(cf.lostStacks) or 0))
        if cf.baseRubleEquiv <= 0 or cf.amount <= 0 then
            cf.active = false
        end
    end

    local cleanRoster = {}
    for i = 1, #tbl.roster do
        local op = tbl.roster[i]
        if type(op) == "table" and type(op.role) == "string" and M.ROLES[op.role] then
            op.uid = floor(tonumber(op.uid) or i)
            if op.uid >= tbl.nextUid then tbl.nextUid = op.uid + 1 end
            op.callsign = tostring(op.callsign or "Contractor")
            op.level = max(1, min(M.MAX_LEVEL, floor(tonumber(op.level) or 1)))
            op.xp = max(0, floor(tonumber(op.xp) or 0))
            op.kills = max(0, floor(tonumber(op.kills) or 0))
            op.battles = max(0, floor(tonumber(op.battles) or 0))
            op.ration = max(0, min(100, floor(tonumber(op.ration) or 85)))
            op.isWounded = (op.isWounded == true)
            op.activeDeploy = (op.activeDeploy ~= false)
            op.controlMode = (op.controlMode == "ai") and "ai" or "direct"
            op.contractCurrency = (type(op.contractCurrency) == "string" and M.CURRENCY_WEIGHT[op.contractCurrency])
                and op.contractCurrency or "black_ruble"
            op.contractBaseCost = max(280, floor(tonumber(op.contractBaseCost) or 320))
            op.contractBaseCaps = max(60, floor(tonumber(op.contractBaseCaps) or 65))
            op.contractOriginEn = tostring(op.contractOriginEn or "PMC Syndicate")
            op.contractOriginVi = tostring(op.contractOriginVi or "Công Ty PMC")
            local roleVars = M.ROLES[op.role].variants or {}
            local varCount = max(1, #roleVars)
            op.variantIdx = clampVariant(op.variantIdx, 1, varCount)
            op.iconMode = max(0, min(varCount, floor(tonumber(op.iconMode) or 0)))
            if type(op.weaponSlots) ~= "table" then op.weaponSlots = {} end
            if type(op.ammoPouch) ~= "table" then op.ammoPouch = {} end
            if type(op.medPouch) ~= "table" then op.medPouch = {} end
            local maxHp = M.computeMaxHp(op)
            op.hpMax = maxHp
            op.hp = max(1, min(maxHp, floor(tonumber(op.hp) or maxHp)))
            cleanRoster[#cleanRoster + 1] = op
        end
    end
    tbl.roster = cleanRoster
    M.enforceActiveDeployCap(tbl)
    if tbl.selectedIdx > max(1, #tbl.roster) then
        tbl.selectedIdx = max(1, #tbl.roster)
    end
    return tbl
end

function M.enforceActiveDeployCap(saveTbl)
    if type(saveTbl) ~= "table" or type(saveTbl.roster) ~= "table" then return end
    local cap = (saveTbl.settings and tonumber(saveTbl.settings.maxActiveInBattle) == 2) and 2 or 1
    local count = 0
    for i = 1, #saveTbl.roster do
        local op = saveTbl.roster[i]
        if op.activeDeploy then
            if count < cap then
                count = count + 1
            else
                op.activeDeploy = false
            end
        end
    end
end

function M.xpRequiredForNext(level)
    local lv = max(1, floor(tonumber(level) or 1))
    if lv >= M.MAX_LEVEL then return 0 end
    return floor(80 + (lv * lv * 14) + (lv * 35))
end

function M.computeMaxHp(op)
    local r = M.ROLES[op and op.role or "breacher"] or M.ROLES.breacher
    local lv = max(1, min(M.MAX_LEVEL, floor(tonumber(op and op.level) or 1)))
    local hp = r.baseHp + floor((lv - 1) * r.hpPerLevel)
    if r.id == "breacher" and lv >= 5 then hp = hp + 20 end
    if r.id == "marksman" and lv >= 15 then hp = hp + 15 end
    if r.id == "corpsman" and lv >= 15 then hp = hp + 20 end
    if r.id == "heavy" and lv >= 50 then hp = hp + 35 end
    return max(50, hp)
end

local function getWorkloadGrams(role, level)
    local grams = role.workloadGrams
    if role.id == "heavy" then
        if level >= 5 then grams = grams + 10000 end
        if level >= 50 then grams = grams + 15000 end
    end
    return grams
end

function M.getWorldBonuses(op)
    local role = M.ROLES[op and op.role or "breacher"] or M.ROLES.breacher
    local level = max(1, min(M.MAX_LEVEL, floor(tonumber(op and op.level) or 1)))
    return getWorkloadGrams(role, level), role.searchSpeed, role.graphicLight or 0
end

function M.computeCombatStats(op)
    local r = M.ROLES[op and op.role or "breacher"] or M.ROLES.breacher
    local lv = max(1, min(M.MAX_LEVEL, floor(tonumber(op and op.level) or 1)))
    local hpMax = M.computeMaxHp(op)
    local speed = r.speed
    local apStart = r.apStart
    local apRegen = r.apRegen
    local apMax = r.apMax
    local dodge = r.dodgeChance
    local bonusArmor = r.bonusArmor + floor((lv - 1) * 1.5)
    local rifleRange = r.rifleRangeBonus or 0
    local critBonus = r.critBonus or 0
    local critDmgMult = 0
    local cqbMult = r.cqbDamageMult or 0
    local armorDmgMult = r.armorDamageMult or 0
    local healMult = 1.0 + (r.healMult or 0)

    if r.id == "breacher" then
        if lv >= 15 then speed = speed + 1 end
        if lv >= 25 then dodge = dodge + 0.10 end
        if lv >= 35 then apRegen = apRegen + 1 end
        if lv >= 50 then cqbMult = cqbMult + 0.20 end
    elseif r.id == "marksman" then
        if lv >= 5 then critBonus = critBonus + 0.08 end
        if lv >= 25 then rifleRange = rifleRange + 1 end
        if lv >= 35 then apMax = apMax + 1 end
        if lv >= 50 then critDmgMult = critDmgMult + 0.20 end
    elseif r.id == "corpsman" then
        if lv >= 25 then healMult = healMult + 0.25 end
        if lv >= 35 then speed = speed + 1 end
        if lv >= 50 then apRegen = apRegen + 1 end
    elseif r.id == "heavy" then
        if lv >= 15 then bonusArmor = bonusArmor + 35 end
        if lv >= 25 then speed = speed + 1 end
        if lv >= 35 then apStart = apStart + 1 end
    end

    -- Calculate equipped armor protection & speed penalty
    local armorVal, armorMaxVal = bonusArmor, bonusArmor
    if type(op) == "table" and type(op.armorSlot) == "table" and type(op.armorSlot.id) == "string" then
        local aObj = M.resolveItemObj(op.armorSlot.id)
        if type(aObj) == "table" then
            local rawMax = tonumber(aObj.armor) or 0
            local aLoss = tonumber(aObj.armorLoss) or 0.1
            if aLoss <= 0 then aLoss = 0.1 end
            local dep = max(0, min(100, tonumber(op.armorSlot.dep) or 0))
            local curA = max(0, ceil((rawMax * aLoss) * ((1.0 / aLoss) - dep * 0.01)))
            armorMaxVal = bonusArmor + rawMax
            armorVal = bonusArmor + curA
        end
    end

    return {
        hpMax = hpMax,
        hp = max(1, min(hpMax, floor(tonumber(op and op.hp) or hpMax))),
        armor = armorVal,
        armorMax = max(armorVal, armorMaxVal),
        speed = speed,
        apStart = apStart,
        apRegen = apRegen,
        apMax = apMax,
        dodgeChance = dodge,
        rifleRangeBonus = rifleRange,
        critBonus = critBonus,
        critDmgMult = critDmgMult,
        cqbMult = cqbMult,
        armorDmgMult = armorDmgMult,
        healMult = healMult,
        workloadGrams = getWorkloadGrams(r, lv),
        searchSpeed = r.searchSpeed,
        graphicLight = r.graphicLight or 0,
    }
end

function M.awardOperatorXp(op, addXp, addKills)
    if type(op) ~= "table" then return false end
    local gain = max(0, floor(tonumber(addXp) or 0))
    op.kills = max(0, floor(tonumber(op.kills) or 0) + max(0, floor(tonumber(addKills) or 0)))
    if op.level >= M.MAX_LEVEL or gain <= 0 then return false end
    op.xp = max(0, floor(tonumber(op.xp) or 0) + gain)
    local leveled = false
    while op.level < M.MAX_LEVEL do
        local req = M.xpRequiredForNext(op.level)
        if req <= 0 or op.xp < req then break end
        op.xp = op.xp - req
        op.level = op.level + 1
        leveled = true
    end
    local newMax = M.computeMaxHp(op)
    local deltaHp = max(0, newMax - (tonumber(op.hpMax) or newMax))
    op.hpMax = newMax
    if leveled then
        op.hp = min(newMax, (tonumber(op.hp) or newMax) + deltaHp + 15)
    end
    return leveled
end

-- ============================================================================
-- Day R Live Game / Item / Inventory / Settlement Helpers
-- ============================================================================

function M.isInGameWorld()
    local mainTbl = _G.main
    if type(mainTbl) ~= "table" or type(mainTbl.character) ~= "table" or type(mainTbl.inventory) ~= "table" then
        return false
    end
    if type(mainTbl.character.get) == "function" then
        local ok, hp = pcall(mainTbl.character.get, mainTbl.character, "hp")
        if ok and tonumber(hp) ~= nil then
            return true
        end
    end
    return false
end

function M.isInActiveBattle()
    local mainTbl = _G.main
    if type(mainTbl) == "table" and type(mainTbl.cache) == "table" and type(mainTbl.cache.get) == "function" then
        local ok, b = pcall(mainTbl.cache.get, mainTbl.cache, "isBattle")
        if ok and b == true then
            return true
        end
    end
    return false
end

function M.getGameSeconds()
    local mainTbl = _G.main
    if type(mainTbl) == "table" and type(mainTbl.character) == "table" and type(mainTbl.character.get) == "function" then
        local ok, sec = pcall(mainTbl.character.get, mainTbl.character, "seconds")
        if ok and tonumber(sec) then return floor(tonumber(sec)) end
    end
    return os.time()
end

function M.resolveItemObj(itemId)
    if type(itemId) ~= "string" or itemId == "" then return nil end
    local mainTbl = _G.main
    if type(mainTbl) == "table" and type(mainTbl.itemlist) == "table" then
        if type(mainTbl.itemlist.getObj) == "function" then
            local ok, obj = pcall(mainTbl.itemlist.getObj, mainTbl.itemlist, itemId)
            if ok and type(obj) == "table" then return obj end
        end
        if type(mainTbl.itemlist.get) == "function" then
            local ok2, obj2 = pcall(mainTbl.itemlist.get, mainTbl.itemlist, itemId)
            if ok2 and type(obj2) == "table" then return obj2 end
        end
        if type(mainTbl.itemlist.list) == "table" and type(mainTbl.itemlist.list[itemId]) == "table" then
            return mainTbl.itemlist.list[itemId]
        end
    end
    return nil
end

function M.resolveItemName(itemId)
    if type(itemId) ~= "string" or itemId == "" then return "" end
    if M.CURRENCY_NAMES[itemId] and M.isVietnamese() then
        return M.CURRENCY_NAMES[itemId].vi
    end
    local obj = M.resolveItemObj(itemId)
    if type(obj) == "table" then
        if type(obj.getName) == "function" then
            local ok, nm = pcall(obj.getName, obj)
            if ok and type(nm) == "string" and nm ~= "" and not string.find(nm, "^<strings%.") then
                return nm
            end
        end
        if type(obj.name) == "string" and obj.name ~= "" and not string.find(obj.name, "^<strings%.") then
            return obj.name
        end
    end
    local strTbl = _G.strings
    if type(strTbl) == "table" then
        local entry = strTbl[itemId]
        if type(entry) == "table" and type(entry.name) == "string" and entry.name ~= "" then
            return entry.name
        elseif type(strTbl[itemId .. ".name"]) == "string" then
            return strTbl[itemId .. ".name"]
        end
    end
    if M.CURRENCY_NAMES[itemId] then
        return M.tr(M.CURRENCY_NAMES[itemId].en, M.CURRENCY_NAMES[itemId].vi)
    end
    return itemId
end

function M.resolveItemImagePath(itemId)
    local obj = M.resolveItemObj(itemId)
    if type(obj) == "table" then
        if type(obj.getImage) == "function" then
            local ok, p = pcall(obj.getImage, obj)
            if ok and type(p) == "string" and p ~= "" then return p end
        end
        if type(obj.image) == "string" and obj.image ~= "" then
            return obj.image
        end
        if type(obj.imageFile) == "string" and obj.imageFile ~= "" then
            return "image/items/" .. obj.imageFile .. ".png"
        end
        if type(obj.armorImageFile) == "string" and obj.armorImageFile ~= "" then
            return "image/items/" .. obj.armorImageFile .. ".png"
        end
    end
    return "image/items/" .. tostring(itemId) .. ".png"
end

function M.resolveArmorBattleIcon(armorId, fallbackPortrait)
    local defaultIcon = fallbackPortrait or "image/battle/unit_icon/player/naked.png"
    if type(armorId) ~= "string" or armorId == "" then
        return defaultIcon
    end
    local itemObj = M.resolveItemObj(armorId)
    if type(itemObj) ~= "table" then
        return defaultIcon
    end
    if type(itemObj.getArmorIcon) == "function" then
        local ok, ic = pcall(itemObj.getArmorIcon, itemObj, { playerInfo = {} })
        if ok and type(ic) == "string" and ic ~= "" then
            return ic
        end
    end
    if type(itemObj.unitIcon) == "string" and itemObj.unitIcon ~= "" then
        return itemObj.unitIcon
    end
    if type(itemObj.armorImageFile) == "string" and itemObj.armorImageFile ~= "" then
        return "image/battle/unit_icon/player/" .. itemObj.armorImageFile .. ".png"
    end
    return defaultIcon
end

function M.resolveOperatorBasePortrait(op)
    local role = M.ROLES[op and op.role or "breacher"] or M.ROLES.breacher
    local vars = role.variants or {}
    local idx = clampVariant(op and op.variantIdx or 1, 1, max(1, #vars))
    if vars[idx] and type(vars[idx].path) == "string" then
        return vars[idx].path, vars[idx], idx
    end
    return role.portraitAsset, nil, 1
end

function M.resolveOperatorPortrait(op)
    if type(op) ~= "table" then
        return "image/battle/unit_icon/ally3.png"
    end
    local role = M.ROLES[op.role] or M.ROLES.breacher
    local vars = role.variants or {}
    local mode = floor(tonumber(op.iconMode) or 0)
    if mode >= 1 and mode <= #vars and vars[mode] then
        return vars[mode].path
    end
    local basePath = M.resolveOperatorBasePortrait(op)
    local armorId = (type(op.armorSlot) == "table" and type(op.armorSlot.id) == "string") and op.armorSlot.id or nil
    if armorId then
        return M.resolveArmorBattleIcon(armorId, basePath)
    end
    return basePath
end

function M.getOperatorIconModeLabel(op)
    if type(op) ~= "table" then return "" end
    local role = M.ROLES[op.role] or M.ROLES.breacher
    local vars = role.variants or {}
    local mode = floor(tonumber(op.iconMode) or 0)
    if mode >= 1 and mode <= #vars and vars[mode] then
        return sformat("%s (%d/%d): %s",
            M.tr("ICON", "HÌNH"), mode, #vars, M.tr(vars[mode].en, vars[mode].vi))
    end
    local armorId = (type(op.armorSlot) == "table" and type(op.armorSlot.id) == "string") and op.armorSlot.id or nil
    if armorId then
        return M.tr("ICON: AUTO (ARMOR)", "HÌNH: TỰ ĐỘNG (THEO GIÁP)")
    end
    local _, vSpec, vIdx = M.resolveOperatorBasePortrait(op)
    if vSpec then
        return sformat("%s: %s (%d/%d)", M.tr("ICON: AUTO", "HÌNH: MẶC ĐỊNH"), M.tr(vSpec.en, vSpec.vi), vIdx, #vars)
    end
    return M.tr("ICON: AUTO", "HÌNH: TỰ ĐỘNG")
end

function M.cycleOperatorIconVariant(op)
    if type(op) ~= "table" then return "" end
    local role = M.ROLES[op.role] or M.ROLES.breacher
    local vars = role.variants or {}
    local count = #vars
    if count <= 0 then return "" end
    local nextMode = (floor(tonumber(op.iconMode) or 0) + 1) % (count + 1)
    op.iconMode = nextMode
    if nextMode >= 1 then
        op.variantIdx = nextMode
    end
    return M.getOperatorIconModeLabel(op)
end

function M.getInventoryCount(itemId)
    if type(itemId) ~= "string" or itemId == "" then return 0 end
    local mainTbl = _G.main
    local inv = type(mainTbl) == "table" and mainTbl.inventory or nil
    if type(inv) ~= "table" or type(inv.getItemCount) ~= "function" then return 0 end
    local ok1, q1 = pcall(inv.getItemCount, itemId)
    if ok1 and type(q1) == "number" then return max(0, floor(q1)) end
    local ok2, q2 = pcall(inv.getItemCount, inv, itemId)
    if ok2 and type(q2) == "number" then return max(0, floor(q2)) end
    return 0
end

function M.getItemDepreciation(itemId)
    local mainTbl = _G.main
    local inv = type(mainTbl) == "table" and mainTbl.inventory or nil
    if type(inv) ~= "table" then return 0 end
    if type(inv.getItemDepreciation) == "function" then
        local ok1, d1 = pcall(inv.getItemDepreciation, itemId)
        if ok1 and type(d1) == "number" then return max(0, min(100, d1)) end
        local ok2, d2 = pcall(inv.getItemDepreciation, inv, itemId)
        if ok2 and type(d2) == "number" then return max(0, min(100, d2)) end
    end
    if type(inv.getItem) == "function" then
        local okR, row = pcall(inv.getItem, itemId)
        if not okR or type(row) ~= "table" then
            okR, row = pcall(inv.getItem, inv, itemId)
        end
        if okR and type(row) == "table" and type(row[4]) == "table" and tonumber(row[4][1]) then
            return max(0, min(100, tonumber(row[4][1])))
        end
    end
    return 0
end

function M.isItemEquippedOnHero(itemId)
    local obj = M.resolveItemObj(itemId)
    if type(obj) ~= "table" then return false end
    local mainTbl = _G.main
    local eq = type(mainTbl) == "table" and mainTbl.equipment or nil
    if type(eq) ~= "table" then return false end
    if type(obj.getEquipSlotId) == "function" and type(eq.getSlotItemId) == "function" then
        local okS, slotId = pcall(obj.getEquipSlotId, obj)
        if okS and type(slotId) == "string" and slotId ~= "" then
            local okE, curId = pcall(eq.getSlotItemId, eq, slotId)
            if okE and curId == itemId then return true end
        end
    end
    if type(eq.checkWearWeapon) == "function" then
        local okW, worn = pcall(eq.checkWearWeapon, eq, itemId)
        if okW and worn == true then return true end
    end
    return false
end

function M.refreshGameInventoryUi()
    local mainTbl = _G.main
    if type(mainTbl) ~= "table" then return end
    if type(mainTbl.calculate) == "table" and type(mainTbl.calculate.updateAll) == "function" then
        pcall(mainTbl.calculate.updateAll, mainTbl.calculate)
    end
    if type(mainTbl.interface) == "table" and type(mainTbl.interface.update) == "function" then
        for _, uiId in ipairs({ "inventory", "droplist", "game_top", "game_bottom", "equipment" }) do
            pcall(mainTbl.interface.update, mainTbl.interface, uiId)
        end
    end
end

function M.deductHeroItem(itemId, qty)
    qty = floor(tonumber(qty) or 0)
    if type(itemId) ~= "string" or itemId == "" or qty < 1 then
        return false, M.tr("Invalid item", "Vật phẩm không hợp lệ"), 0
    end
    if not M.isInGameWorld() then
        return false, M.tr("Load a save first", "Hãy vào màn chơi trước"), 0
    end
    local before = M.getInventoryCount(itemId)
    if before < qty then
        return false, sformat(M.tr("Need %d %s", "Cần %d %s"), qty, M.resolveItemName(itemId)), 0
    end
    if M.isItemEquippedOnHero(itemId) and (before - qty) < 1 then
        return false, M.tr("Unequip this item from Hero first", "Hãy tháo vật phẩm này khỏi Nhân vật chính trước"), 0
    end
    local depSnap = M.getItemDepreciation(itemId)
    local inv = _G.main.inventory

    if type(inv.spendItemInfo) == "function" then
        pcall(inv.spendItemInfo, inv, { info = { itemId, qty } })
    end
    if M.getInventoryCount(itemId) == before then
        local remQty = before - qty
        if remQty <= 0 and type(inv.removeItem) == "function" then
            pcall(inv.removeItem, inv, itemId)
        elseif remQty > 0 and type(inv.setItemQuantity) == "function" then
            pcall(inv.setItemQuantity, inv, itemId, remQty)
        end
        if type(inv.afterAction) == "function" then
            pcall(inv.afterAction)
        end
    end

    local after = M.getInventoryCount(itemId)
    if after ~= (before - qty) then
        if after < before and type(inv.add) == "function" then
            pcall(inv.add, { id = itemId, quantity = (before - after), depreciation = depSnap })
        end
        return false, M.tr("Could not transfer item", "Không thể chuyển vật phẩm"), 0
    end
    M.refreshGameInventoryUi()
    return true, nil, depSnap
end

function M.grantHeroItem(itemId, qty, dep)
    qty = floor(tonumber(qty) or 0)
    if type(itemId) ~= "string" or itemId == "" or qty < 1 then return false end
    if not M.resolveItemObj(itemId) then return false end
    local mainTbl = _G.main
    local inv = type(mainTbl) == "table" and mainTbl.inventory or nil
    if type(inv) ~= "table" then return false end
    local depVal = max(0, min(100, tonumber(dep) or 0))
    local before = M.getInventoryCount(itemId)
    local placed = false

    if type(inv.add) == "function" then
        local okA = pcall(inv.add, { id = itemId, quantity = qty, depreciation = depVal })
        if okA and M.getInventoryCount(itemId) >= (before + qty) then
            placed = true
        end
    end
    if not placed and type(inv.putItemTo) == "function" then
        local okP = pcall(inv.putItemTo, {
            camp = true,
            id = itemId,
            quantity = qty,
            depList = (depVal > 0) and { depVal } or nil,
        })
        if okP then placed = true end
    end
    M.refreshGameInventoryUi()
    return placed
end

-- Caps wallet reader/spender compatible with vanilla & wasteland_caps
function M.getHeroCaps()
    local mainTbl = _G.main
    if type(mainTbl) == "table" and type(mainTbl.profile) == "table" and type(mainTbl.profile.getCaps) == "function" then
        local ok, c = pcall(mainTbl.profile.getCaps, mainTbl.profile)
        if ok and tonumber(c) then return max(0, floor(tonumber(c))) end
    end
    return M.getInventoryCount("caps")
end

function M.spendHeroCaps(amount)
    amount = max(0, floor(tonumber(amount) or 0))
    if amount <= 0 then return true end
    if M.getHeroCaps() < amount then return false end
    local invCaps = M.getInventoryCount("caps")
    if invCaps >= amount then
        local ok = M.deductHeroItem("caps", amount)
        if ok then return true end
    end
    local mainTbl = _G.main
    if type(mainTbl) == "table" and type(mainTbl.profile) == "table" and type(mainTbl.profile.spendCaps) == "function" then
        local okS = pcall(mainTbl.profile.spendCaps, mainTbl.profile, amount)
        if okS then
            M.refreshGameInventoryUi()
            return true
        end
    end
    return false
end

-- Enumerates all player inventory items safely (including encrypted character.table.inventory rows)
function M.snapshotHeroInventory()
    local out = {}
    if not M.isInGameWorld() then return out end
    local mainTbl = _G.main
    local seen = {}
    local function collectRows(tbl)
        if type(tbl) ~= "table" then return end
        for k, row in pairs(tbl) do
            local iid = nil
            if type(row) == "table" then
                iid = (type(row[1]) == "string" and row[1]) or (type(row.id) == "string" and row.id) or nil
            elseif type(k) == "string" then
                iid = k
            end
            if iid and iid ~= "" then seen[iid] = true end
        end
    end
    if type(mainTbl.character) == "table" then
        if type(mainTbl.character.get) == "function" then
            local okI, rawInv = pcall(mainTbl.character.get, mainTbl.character, "inventory")
            if okI and type(rawInv) == "table" then collectRows(rawInv) end
        end
        if type(mainTbl.character.table) == "table" and type(mainTbl.character.table.inventory) == "table" then
            collectRows(mainTbl.character.table.inventory)
        end
    end
    if type(mainTbl.inventory.getListAll) == "function" then
        local okL, list = pcall(mainTbl.inventory.getListAll, mainTbl.inventory, {})
        if okL and type(list) == "table" then collectRows(list) end
    end

    for iid in pairs(seen) do
        local q = M.getInventoryCount(iid)
        if q > 0 then
            local obj = M.resolveItemObj(iid)
            if type(obj) == "table" then
                out[#out + 1] = {
                    id = iid,
                    qty = q,
                    dep = M.getItemDepreciation(iid),
                    name = M.resolveItemName(iid),
                    rank = tonumber(obj.rank) or tonumber(obj.rare) or 1,
                    obj = obj,
                    equippedOnHero = M.isItemEquippedOnHero(iid),
                }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.rank ~= b.rank then return a.rank > b.rank end
        return slower(a.name) < slower(b.name)
    end)
    return out
end

-- ============================================================================
-- Item Classification & Loadout Transfer Operations
-- ============================================================================

function M.hasItemTag(obj, targetTag)
    if type(obj) ~= "table" then return false end
    for _, key in ipairs({ "tagList", "addTags" }) do
        local list = obj[key]
        if type(list) == "table" then
            for i = 1, #list do
                if list[i] == targetTag then return true end
            end
        end
    end
    if type(obj.tagTable) == "table" and obj.tagTable[targetTag] then
        return true
    end
    return false
end

function M.classifyItem(itemId)
    local obj = M.resolveItemObj(itemId)
    if type(obj) ~= "table" then return "other" end
    if obj.template == "armor" or tonumber(obj.armor) ~= nil or obj.armorImageFile ~= nil then
        return "armor"
    end
    local mainTbl = _G.main
    local bwId = obj.weaponId or obj.id
    if obj.template == "firearm_template" or obj.ammo ~= nil or M.hasItemTag(obj, "weapon") or M.hasItemTag(obj, "firearm_tag") then
        return "weapon"
    end
    if type(mainTbl) == "table" and mainTbl.battle and mainTbl.battle.weapon and type(mainTbl.battle.weapon.get) == "function" then
        local okW, bw = pcall(mainTbl.battle.weapon.get, mainTbl.battle.weapon, bwId)
        if okW and type(bw) == "table" and bw.id and not bw.isFood and obj.template ~= "ammo" then
            if M.MED_HEAL_VALUES[itemId] then return "med" end
            return "weapon"
        end
    end
    if obj.template == "ammo" or M.hasItemTag(obj, "ammo_tag") or string.find(itemId, "ammo", 1, true) then
        return "ammo"
    end
    if M.MED_HEAL_VALUES[itemId] or M.FOOD_NUTRITION[itemId] or obj.template == "medicine" or obj.template == "food" then
        return "med"
    end
    return "other"
end

function M.maxWeaponSlots()
    if _G.__tacticalBattlefield ~= nil then
        return 5
    end
    return 3
end

local function canMutateOperatorGear(op)
    if type(op) ~= "table" then
        return false, "No operator"
    end
    if op._isKia == true then
        return false, M.tr("Fallen PMC equipment cannot be looted or recovered!", "Không thể thu hồi hay nhặt trang bị của PMC đã tử trận!")
    end
    if M.isInActiveBattle() then
        return false, M.tr("Cannot transfer PMC equipment during active combat!", "Không thể chuyển/tháo trang bị PMC khi đang giao chiến!")
    end
    return true, nil
end

function M.equipArmorFromHero(op, itemId)
    local okMut, errMut = canMutateOperatorGear(op)
    if not okMut then return false, errMut end
    if M.classifyItem(itemId) ~= "armor" then
        return false, M.tr("Item is not body armor", "Vật phẩm không phải áo giáp")
    end
    local ok, err, dep = M.deductHeroItem(itemId, 1)
    if not ok then return false, err end
    if type(op.armorSlot) == "table" and type(op.armorSlot.id) == "string" then
        M.grantHeroItem(op.armorSlot.id, 1, op.armorSlot.dep)
    end
    op.armorSlot = { id = itemId, dep = dep }
    return true, sformat(M.tr("Equipped %s", "Đã trang bị %s"), M.resolveItemName(itemId))
end

function M.unequipArmorToHero(op)
    local okMut = canMutateOperatorGear(op)
    if not okMut or type(op.armorSlot) ~= "table" then return false end
    local old = op.armorSlot
    op.armorSlot = nil
    M.grantHeroItem(old.id, 1, old.dep)
    return true
end

function M.equipWeaponFromHero(op, itemId, targetSlot)
    local okMut, errMut = canMutateOperatorGear(op)
    if not okMut then return false, errMut end
    if M.classifyItem(itemId) ~= "weapon" then
        return false, M.tr("Item is not a combat weapon", "Không phải vũ khí chiến đấu")
    end
    local maxSlots = M.maxWeaponSlots()
    local slot = tonumber(targetSlot)
    if not slot or slot < 1 or slot > maxSlots then
        slot = nil
        for s = 1, maxSlots do
            if type(op.weaponSlots[s]) ~= "table" then
                slot = s
                break
            end
        end
        slot = slot or 1
    end
    local ok, err, dep = M.deductHeroItem(itemId, 1)
    if not ok then return false, err end
    if type(op.weaponSlots[slot]) == "table" and type(op.weaponSlots[slot].id) == "string" then
        M.grantHeroItem(op.weaponSlots[slot].id, 1, op.weaponSlots[slot].dep)
    end
    op.weaponSlots[slot] = { id = itemId, dep = dep }
    return true, sformat(M.tr("Equipped %s (Slot %d)", "Đã gắn %s (Ô %d)"), M.resolveItemName(itemId), slot)
end

function M.unequipWeaponToHero(op, slot)
    local okMut = canMutateOperatorGear(op)
    if not okMut or type(op.weaponSlots) ~= "table" then return false end
    local entry = op.weaponSlots[slot]
    if type(entry) ~= "table" or type(entry.id) ~= "string" then return false end
    op.weaponSlots[slot] = nil
    M.grantHeroItem(entry.id, 1, entry.dep)
    return true
end

local function addStackToPouch(pouch, maxSlots, itemId, qty)
    for i = 1, #pouch do
        if pouch[i].id == itemId then
            pouch[i].qty = pouch[i].qty + qty
            return true
        end
    end
    if #pouch >= maxSlots then return false end
    pouch[#pouch + 1] = { id = itemId, qty = qty }
    return true
end

function M.loadPouchFromHero(op, pouchKind, itemId, qty)
    local okMut, errMut = canMutateOperatorGear(op)
    if not okMut then return false, errMut end
    local pouch = (pouchKind == "ammo") and op.ammoPouch or op.medPouch
    local cap = (pouchKind == "ammo") and M.MAX_AMMO_SLOTS or M.MAX_MED_SLOTS
    local have = M.getInventoryCount(itemId)
    local take = min(have, max(1, floor(tonumber(qty) or 1)))
    if take < 1 then
        return false, M.tr("None in Hero inventory", "Không có trong túi đồ")
    end
    local exists = false
    for i = 1, #pouch do
        if pouch[i].id == itemId then exists = true; break end
    end
    if not exists and #pouch >= cap then
        return false, M.tr("Pouch slots full", "Túi phụ trợ đã đầy")
    end
    local ok, err = M.deductHeroItem(itemId, take)
    if not ok then return false, err end
    addStackToPouch(pouch, cap, itemId, take)
    return true, sformat("+%d %s", take, M.resolveItemName(itemId))
end

function M.unloadPouchToHero(op, pouchKind, idx, qty)
    local okMut = canMutateOperatorGear(op)
    if not okMut then return false end
    local pouch = (pouchKind == "ammo") and op.ammoPouch or op.medPouch
    local row = pouch and pouch[idx]
    if type(row) ~= "table" or (tonumber(row.qty) or 0) < 1 then return false end
    local ret = min(row.qty, max(1, floor(tonumber(qty) or row.qty)))
    row.qty = row.qty - ret
    if row.qty <= 0 then
        table.remove(pouch, idx)
    end
    M.grantHeroItem(row.id, ret, 0)
    return true
end

function M.getAmmoCountInPouch(op, ammoId)
    if type(op) ~= "table" or type(op.ammoPouch) ~= "table" or type(ammoId) ~= "string" then return 0 end
    local total = 0
    for i = 1, #op.ammoPouch do
        if op.ammoPouch[i].id == ammoId then
            total = total + max(0, floor(tonumber(op.ammoPouch[i].qty) or 0))
        end
    end
    return total
end

function M.consumeAmmoFromPouch(op, ammoId, count)
    count = max(0, floor(tonumber(count) or 0))
    if count <= 0 then return true end
    if M.getAmmoCountInPouch(op, ammoId) < count then return false end
    local rem = count
    local i = 1
    while i <= #op.ammoPouch and rem > 0 do
        local row = op.ammoPouch[i]
        if row.id == ammoId then
            local take = min(row.qty, rem)
            row.qty = row.qty - take
            rem = rem - take
            if row.qty <= 0 then
                table.remove(op.ammoPouch, i)
            else
                i = i + 1
            end
        else
            i = i + 1
        end
    end
    return rem == 0
end

-- Pulls matching ammo from Hero inventory for every equipped firearm on this operator
function M.topUpMatchedAmmo(op, roundsPerGun)
    if type(op) ~= "table" then return false, "No operator" end
    local batch = max(10, floor(tonumber(roundsPerGun) or 60))
    local movedTotal = 0
    local maxSlots = M.maxWeaponSlots()
    for s = 1, maxSlots do
        local wSlot = op.weaponSlots[s]
        if type(wSlot) == "table" and type(wSlot.id) == "string" then
            local wObj = M.resolveItemObj(wSlot.id)
            local ammoId = (type(wObj) == "table" and type(wObj.ammo) == "table" and type(wObj.ammo[1]) == "string") and wObj.ammo[1] or nil
            if ammoId and M.getInventoryCount(ammoId) > 0 then
                local pull = min(batch, M.getInventoryCount(ammoId))
                local ok = M.loadPouchFromHero(op, "ammo", ammoId, pull)
                if ok then movedTotal = movedTotal + pull end
            end
        end
    end
    if movedTotal > 0 then
        return true, sformat(M.tr("Loaded +%d matched rounds into Ammo Pouch", "Đã nạp +%d viên đạn khớp cỡ vào Túi Đạn"), movedTotal)
    end
    return false, M.tr("No matching ammo found in Hero inventory", "Không tìm thấy đạn khớp súng trong túi Nhân vật")
end

function M.recallAllOperatorGear(op)
    local okMut = canMutateOperatorGear(op)
    if not okMut then return 0 end
    local moved = 0
    if type(op.armorSlot) == "table" and M.unequipArmorToHero(op) then
        moved = moved + 1
    end
    for s = 1, 5 do
        if type(op.weaponSlots[s]) == "table" and M.unequipWeaponToHero(op, s) then
            moved = moved + 1
        end
    end
    while #op.ammoPouch > 0 do
        if not M.unloadPouchToHero(op, "ammo", 1, op.ammoPouch[1].qty) then break end
        moved = moved + 1
    end
    while #op.medPouch > 0 do
        if not M.unloadPouchToHero(op, "med", 1, op.medPouch[1].qty) then break end
        moved = moved + 1
    end
    return moved
end

-- Counts carried stacks and permanently destroys ALL gear on a KIA PMC (cannot loot dead companions)
function M.countEquippedStacks(op)
    if type(op) ~= "table" then return 0 end
    local cnt = 0
    if type(op.armorSlot) == "table" and type(op.armorSlot.id) == "string" then
        cnt = cnt + 1
    end
    if type(op.weaponSlots) == "table" then
        for s = 1, 5 do
            if type(op.weaponSlots[s]) == "table" and type(op.weaponSlots[s].id) == "string" then
                cnt = cnt + 1
            end
        end
    end
    if type(op.ammoPouch) == "table" then
        cnt = cnt + #op.ammoPouch
    end
    if type(op.medPouch) == "table" then
        cnt = cnt + #op.medPouch
    end
    return cnt
end

function M.wipeKiaOperatorGear(op)
    if type(op) ~= "table" then return 0 end
    local lostStacks = M.countEquippedStacks(op)
    op._isKia = true
    op.armorSlot = nil
    op.weaponSlots = {}
    op.ammoPouch = {}
    op.medPouch = {}
    return lostStacks
end

-- ============================================================================
-- PMC Syndicate Casualty Indemnity (Large Company Fine & Hiring Blacklist)
-- ============================================================================

function M.computeKiaCompanyFine(op)
    local cur = (type(op) == "table" and type(op.contractCurrency) == "string" and M.CURRENCY_WEIGHT[op.contractCurrency])
        and op.contractCurrency or "black_ruble"
    local baseCost = max(350, floor(tonumber(op and op.contractBaseCost) or 350))
    local baseCaps = max(75, floor(tonumber(op and op.contractBaseCaps) or 75))
    local lvl = max(1, floor(tonumber(op and op.level) or 1))

    -- Large Syndicate Indemnity: 4x full contract fee + veteran rank surcharge (minimum 1,500 currency / 300 Caps)
    local fineCurAmt = max(1500, floor(baseCost * 4.0) + (lvl - 1) * 150)
    local fineCapsAmt = max(300, floor(baseCaps * 4.0) + (lvl - 1) * 30)
    local rubleEquiv = max(1500, floor(fineCurAmt * (M.CURRENCY_WEIGHT[cur] or 1.0)))
    return cur, fineCurAmt, rubleEquiv, fineCapsAmt
end

function M.hasUnpaidCompanyFine(saveTbl)
    if type(saveTbl) ~= "table" or type(saveTbl.companyFine) ~= "table" then return false end
    local cf = saveTbl.companyFine
    return (cf.active == true) and ((tonumber(cf.baseRubleEquiv) or 0) > 0) and ((tonumber(cf.amount) or 0) > 0)
end

function M.getPayableFineQuote(saveTbl, settlement)
    if not M.hasUnpaidCompanyFine(saveTbl) then
        return "black_ruble", 0, 0
    end
    local cf = saveTbl.companyFine
    local origCur = (type(cf.currency) == "string" and M.CURRENCY_WEIGHT[cf.currency]) and cf.currency or "black_ruble"
    local origAmt = max(1, floor(tonumber(cf.amount) or 1500))
    local rubleEq = max(1, floor(tonumber(cf.baseRubleEquiv) or floor(origAmt * (M.CURRENCY_WEIGHT[origCur] or 1.0))))
    local capsAmt = max(1, floor(tonumber(cf.capsAmount) or 300))

    -- If player is at a settlement with a different regional currency and lacks original currency, convert fairly
    if type(settlement) == "table" and type(settlement.currency) == "string"
        and M.CURRENCY_WEIGHT[settlement.currency] and settlement.currency ~= origCur then
        if M.getInventoryCount(origCur) < origAmt then
            local localCur = settlement.currency
            local localAmt = max(1200, ceil(rubleEq / M.CURRENCY_WEIGHT[localCur]))
            return localCur, localAmt, capsAmt
        end
    end
    return origCur, origAmt, capsAmt
end

function M.recordOperatorKia(saveTbl, op)
    if type(saveTbl) ~= "table" or type(op) ~= "table" then return nil end
    local lostStacks = M.wipeKiaOperatorGear(op)
    local cur, fineCurAmt, rubleEquiv, fineCapsAmt = M.computeKiaCompanyFine(op)

    if type(saveTbl.companyFine) ~= "table" then
        saveTbl.companyFine = M.defaultSaveTable().companyFine
    end
    local cf = saveTbl.companyFine
    if cf.active and (tonumber(cf.baseRubleEquiv) or 0) > 0 then
        cf.baseRubleEquiv = floor((tonumber(cf.baseRubleEquiv) or 0) + rubleEquiv)
        cf.currency = cur
        cf.amount = max(1500, ceil(cf.baseRubleEquiv / (M.CURRENCY_WEIGHT[cur] or 1.0)))
        cf.capsAmount = floor((tonumber(cf.capsAmount) or 0) + fineCapsAmt)
        cf.kiaCount = floor((tonumber(cf.kiaCount) or 1) + 1)
        cf.lostStacks = floor((tonumber(cf.lostStacks) or 0) + lostStacks)
    else
        cf.active = true
        cf.currency = cur
        cf.amount = fineCurAmt
        cf.baseRubleEquiv = rubleEquiv
        cf.capsAmount = fineCapsAmt
        cf.kiaCount = 1
        cf.lostStacks = lostStacks
    end
    cf.lastKiaCallsign = tostring(op.callsign or "Contractor")
    cf.lastKiaRole = (type(op.role) == "string" and M.ROLES[op.role]) and op.role or "breacher"
    cf.lastKiaLevel = max(1, floor(tonumber(op.level) or 1))

    saveTbl.totalKiaCount = max(0, floor(tonumber(saveTbl.totalKiaCount) or 0)) + 1
    if type(saveTbl.kiaHistory) ~= "table" then saveTbl.kiaHistory = {} end
    table.insert(saveTbl.kiaHistory, 1, {
        callsign = cf.lastKiaCallsign,
        role = cf.lastKiaRole,
        level = cf.lastKiaLevel,
        lostStacks = lostStacks,
        fineAmount = fineCurAmt,
        currency = cur,
        capsAmount = fineCapsAmt,
    })
    while #saveTbl.kiaHistory > 10 do
        table.remove(saveTbl.kiaHistory)
    end

    return {
        callsign = cf.lastKiaCallsign,
        level = cf.lastKiaLevel,
        lostStacks = lostStacks,
        currency = cf.currency,
        fineAmount = cf.amount,
        capsAmount = cf.capsAmount,
    }
end

function M.payCompanyFine(saveTbl, payWithCaps)
    if not M.hasUnpaidCompanyFine(saveTbl) then
        return false, M.tr("No outstanding PMC Company Fine", "Không có khoản nợ phạt Công Ty PMC nào")
    end
    if M.isInActiveBattle() then
        return false, M.tr("Cannot wire Syndicate payments during combat", "Không thể nộp phạt khi đang giao chiến")
    end
    local settlement = M.detectCurrentSettlement(saveTbl)
    if not settlement then
        return false, M.tr("Enter any Survivor Settlement (or enable Field Radio) to pay the PMC Company Fine!",
            "Hãy vào Khu Định Cư bất kỳ (hoặc bật Bộ Đàm Dã Chiến) để nộp Tiền Phạt Công Ty PMC!")
    end

    local payCur, payAmt, payCaps = M.getPayableFineQuote(saveTbl, settlement)
    if payWithCaps then
        if not M.spendHeroCaps(payCaps) then
            return false, sformat(M.tr("Need %d Caps to clear PMC Company Fine", "Cần %d Nắp Chai để nộp phạt Công Ty PMC"), payCaps)
        end
    else
        local ok, err = M.deductHeroItem(payCur, payAmt)
        if not ok then
            return false, err or sformat(M.tr("Need %d %s to clear PMC Company Fine", "Cần %d %s để nộp phạt Công Ty PMC"),
                payAmt, M.resolveItemName(payCur))
        end
    end

    local clearedName = tostring(saveTbl.companyFine.lastKiaCallsign or "PMC")
    saveTbl.companyFine = M.defaultSaveTable().companyFine
    return true, sformat(
        M.tr("Company Casualty Fine paid in full (%s cleared) — PMC recruitment unlocked!",
             "Đã nộp đủ Tiền Phạt Tử Trận (xóa án phạt vụ %s) — Đã mở khóa thuê PMC mới!"),
        clearedName)
end

-- Feed & Medical Treatment using Pouch or Hero Inventory
function M.feedOperator(op)
    if type(op) ~= "table" then return false, "No operator" end
    if (tonumber(op.ration) or 0) >= 98 then
        return false, M.tr("Operator is already well-fed", "Đồng đội đã no bụng")
    end
    for i = 1, #op.medPouch do
        local row = op.medPouch[i]
        local nut = M.FOOD_NUTRITION[row.id]
        if nut and row.qty > 0 then
            row.qty = row.qty - 1
            if row.qty <= 0 then table.remove(op.medPouch, i) end
            op.ration = min(100, (tonumber(op.ration) or 0) + nut)
            return true, sformat(M.tr("Fed %s (+%d Ration)", "Đã ăn %s (+%d Khẩu phần)"), M.resolveItemName(row.id), nut)
        end
    end
    for itemId, nut in pairs(M.FOOD_NUTRITION) do
        if M.getInventoryCount(itemId) > 0 and not M.isItemEquippedOnHero(itemId) then
            local ok = M.deductHeroItem(itemId, 1)
            if ok then
                op.ration = min(100, (tonumber(op.ration) or 0) + nut)
                return true, sformat(M.tr("Fed %s (+%d Ration)", "Đã ăn %s (+%d Khẩu phần)"), M.resolveItemName(itemId), nut)
            end
        end
    end
    return false, M.tr("No rations/food in Pouch or Hero inventory", "Không có lương thực trong Túi hoặc Kho đồ")
end

function M.healOperator(op)
    if type(op) ~= "table" then return false, "No operator" end
    local stats = M.computeCombatStats(op)
    if not op.isWounded and op.hp >= stats.hpMax then
        return false, M.tr("Operator is at full health", "Đồng đội đã đầy máu")
    end
    local order = {
        "etg_change_injector", "medicine9", "propital_injector", "medicine7",
        "bryocarm", "medicine3", "medicine1", "zagustin_injector",
        "sterile_bandage", "healing_salve", "bint",
    }
    for _, medId in ipairs(order) do
        local spec = M.MED_HEAL_VALUES[medId]
        if spec and (not op.isWounded or spec.cureWound or medId == "bint") then
            for i = 1, #op.medPouch do
                if op.medPouch[i].id == medId and op.medPouch[i].qty > 0 then
                    op.medPouch[i].qty = op.medPouch[i].qty - 1
                    if op.medPouch[i].qty <= 0 then table.remove(op.medPouch, i) end
                    local gain = ceil(spec.hp * stats.healMult)
                    op.hp = min(stats.hpMax, op.hp + gain)
                    op.hpMax = stats.hpMax
                    if spec.cureWound or op.hp >= floor(stats.hpMax * 0.5) then
                        op.isWounded = false
                    end
                    return true, sformat(M.tr("Treated with %s (+%d HP)", "Đã băng bó bằng %s (+%d Máu)"), M.resolveItemName(medId), gain)
                end
            end
        end
    end
    for _, medId in ipairs(order) do
        local spec = M.MED_HEAL_VALUES[medId]
        if spec and M.getInventoryCount(medId) > 0 then
            local ok = M.deductHeroItem(medId, 1)
            if ok then
                local gain = ceil(spec.hp * stats.healMult)
                op.hp = min(stats.hpMax, op.hp + gain)
                op.hpMax = stats.hpMax
                if spec.cureWound or op.hp >= floor(stats.hpMax * 0.5) then
                    op.isWounded = false
                end
                return true, sformat(M.tr("Treated with %s (+%d HP)", "Đã băng bó bằng %s (+%d Máu)"), M.resolveItemName(medId), gain)
            end
        end
    end
    return false, M.tr("Need bandages or medkits to treat wounds", "Cần băng gạc hoặc hộp cứu thương")
end

-- ============================================================================
-- Settlement Detection & Deterministic Candidate Generation
-- ============================================================================

function M.detectCurrentSettlement(saveTbl)
    local mainTbl = _G.main
    if type(mainTbl) ~= "table" then return nil end

    local areaId, baseId = nil, nil
    if type(mainTbl.cache) == "table" and type(mainTbl.cache.get) == "function" then
        local okA, a = pcall(mainTbl.cache.get, mainTbl.cache, "area")
        if okA and type(a) == "table" then
            areaId = tostring(a.id or "")
            baseId = tostring(a.baseId or "")
        end
    end

    for i = 1, #M.SETTLEMENTS do
        local s = M.SETTLEMENTS[i]
        if (areaId and (areaId == s.locId or areaId == s.baseId))
            or (baseId and baseId ~= "" and baseId == s.baseId) then
            return s
        end
    end

    -- Coordinate proximity check (within ~0.045 map units of any settlement)
    if type(mainTbl.character) == "table" and type(mainTbl.character.get) == "function" then
        local okX, px = pcall(mainTbl.character.get, mainTbl.character, "x")
        local okY, py = pcall(mainTbl.character.get, mainTbl.character, "y")
        if okX and okY and tonumber(px) and tonumber(py) then
            local x, y = tonumber(px), tonumber(py)
            for i = 1, #M.SETTLEMENTS do
                local s = M.SETTLEMENTS[i]
                local dx, dy = x - s.x, y - s.y
                if (dx * dx + dy * dy) <= (0.048 * 0.048) then
                    return s
                end
            end
        end
    end

    -- Sandbox or Field Radio Hire fallback
    local ModAPI = _G.ModAPI
    local isSandbox = (type(ModAPI) == "table" and type(ModAPI.isSandboxMode) == "function" and ModAPI.isSandboxMode())
    local radioAllowed = (type(saveTbl) == "table" and type(saveTbl.settings) == "table" and saveTbl.settings.allowFieldRadioHire == true)
    if isSandbox or radioAllowed then
        return {
            baseId = "field_radio",
            locId = "field_radio",
            nameEn = isSandbox and "Sandbox Command Post" or "Field Radio Channel",
            nameVi = isSandbox and "Trạm Chỉ Huy Sandbox" or "Kênh Bộ Đàm Dã Chiến",
            currency = "black_ruble",
            cost = 300,
            caps = 60,
            tier = 2,
            minLvl = 3,
            isRadio = true,
        }
    end
    return nil
end

local function hashSeed(str)
    local h = 5381
    for i = 1, #str do
        h = ((h * 33) + string.byte(str, i)) % 2147483647
    end
    return h
end

function M.getSettlementRecruits(settlement, saveTbl)
    if type(settlement) ~= "table" then return {} end
    local weekBucket = floor(M.getGameSeconds() / (86400 * 7))
    local list = {}
    local hasFine = M.hasUnpaidCompanyFine(saveTbl)
    local isFirstFree = (type(saveTbl) == "table"
        and not saveTbl.starterGrantClaimed
        and #saveTbl.roster == 0
        and (tonumber(saveTbl.totalKiaCount) or 0) == 0
        and not hasFine)

    for idx = 1, 4 do
        local roleKey = M.ROLE_ORDER[idx]
        local role = M.ROLES[roleKey]
        local h = hashSeed(tostring(settlement.baseId) .. ":" .. roleKey .. ":" .. tostring(weekBucket))
        local names = M.CALLSIGNS[roleKey]
        local callsign = names[(h % #names) + 1]
        local vars = role.variants or {}
        local vIdx = (#vars > 0) and ((floor(h / 7) % #vars) + 1) or 1
        local vSpec = vars[vIdx]
        local startLvl = max(1, settlement.minLvl + (h % 3))
        local costMult = 0.85 + (idx * 0.08)
        local baseCurCost = max(280, floor(settlement.cost * costMult))
        local baseCapsCost = max(60, floor(settlement.caps * costMult))
        local curCost = isFirstFree and 0 or baseCurCost
        local capsCost = isFirstFree and 0 or baseCapsCost

        list[#list + 1] = {
            role = roleKey,
            callsign = callsign,
            variantIdx = vIdx,
            portraitPath = (vSpec and vSpec.path) or role.portraitAsset,
            variantNameEn = (vSpec and vSpec.en) or "",
            variantNameVi = (vSpec and vSpec.vi) or "",
            level = startLvl,
            currency = settlement.currency,
            baseCost = baseCurCost,
            baseCaps = baseCapsCost,
            cost = curCost,
            caps = capsCost,
            isStarterFree = isFirstFree,
            settlementName = M.tr(settlement.nameEn, settlement.nameVi),
            settlementNameEn = settlement.nameEn,
            settlementNameVi = settlement.nameVi,
        }
    end
    return list
end

function M.hireCandidate(saveTbl, cand, payWithCaps)
    if type(saveTbl) ~= "table" or type(cand) ~= "table" then
        return false, "Invalid candidate"
    end
    if M.hasUnpaidCompanyFine(saveTbl) then
        local fineCur, fineAmt, fineCaps = M.getPayableFineQuote(saveTbl, M.detectCurrentSettlement(saveTbl))
        return false, sformat(
            M.tr("COMPANY BLACKLISTED: Pay Casualty Fine (%d %s or %d Caps) before hiring another PMC!",
                 "ĐÌNH CHỈ HỢP ĐỒNG: Phải nộp Phạt Tử Trận (%d %s hoặc %d Nắp Chai) mới được thuê PMC khác!"),
            fineAmt, M.resolveItemName(fineCur), fineCaps)
    end
    if #saveTbl.roster >= M.MAX_ROSTER then
        return false, sformat(M.tr("Squad roster full (%d/%d)", "Đội hình đã tối đa (%d/%d)"), #saveTbl.roster, M.MAX_ROSTER)
    end
    if not cand.isStarterFree then
        if payWithCaps then
            if not M.spendHeroCaps(cand.caps) then
                return false, sformat(M.tr("Need %d Caps", "Cần %d Nắp Chai"), cand.caps)
            end
        else
            local ok, err = M.deductHeroItem(cand.currency, cand.cost)
            if not ok then return false, err end
        end
    else
        saveTbl.starterGrantClaimed = true
    end

    local uid = saveTbl.nextUid
    saveTbl.nextUid = uid + 1
    local roleVars = (M.ROLES[cand.role] and M.ROLES[cand.role].variants) or {}
    local op = {
        uid = uid,
        callsign = cand.callsign,
        role = cand.role,
        variantIdx = clampVariant(cand.variantIdx or 1, 1, max(1, #roleVars)),
        iconMode = 0,
        level = max(1, floor(tonumber(cand.level) or 1)),
        xp = 0,
        kills = 0,
        battles = 0,
        ration = 100,
        isWounded = false,
        activeDeploy = true,
        controlMode = "direct",
        contractCurrency = tostring(cand.currency or "black_ruble"),
        contractBaseCost = max(280, floor(tonumber(cand.baseCost) or tonumber(cand.cost) or 320)),
        contractBaseCaps = max(60, floor(tonumber(cand.baseCaps) or tonumber(cand.caps) or 65)),
        contractOriginEn = tostring(cand.settlementNameEn or "PMC Syndicate"),
        contractOriginVi = tostring(cand.settlementNameVi or "Công Ty PMC"),
        armorSlot = nil,
        weaponSlots = {},
        ammoPouch = {},
        medPouch = {},
        order = nil,
    }
    op.hpMax = M.computeMaxHp(op)
    op.hp = op.hpMax

    saveTbl.roster[#saveTbl.roster + 1] = op
    M.enforceActiveDeployCap(saveTbl)
    saveTbl.selectedIdx = #saveTbl.roster
    return true, sformat(M.tr("Contracted PMC %s (%s Lv.%d)", "Đã ký hợp đồng PMC %s (%s Cấp %d)"),
        op.callsign, M.tr(M.ROLES[op.role].shortEn, M.ROLES[op.role].shortVi), op.level)
end

function M.dismissOperator(saveTbl, rosterIdx)
    if type(saveTbl) ~= "table" or type(saveTbl.roster) ~= "table" then return false, "Invalid roster" end
    if M.isInActiveBattle() then
        return false, M.tr("Cannot terminate PMC contract during combat!", "Không thể chấm dứt hợp đồng PMC khi đang giao chiến!")
    end
    local op = saveTbl.roster[rosterIdx]
    if type(op) ~= "table" then return false, "No operator" end
    local returned = M.recallAllOperatorGear(op)
    local name = op.callsign
    table.remove(saveTbl.roster, rosterIdx)
    if saveTbl.selectedIdx > max(1, #saveTbl.roster) then
        saveTbl.selectedIdx = max(1, #saveTbl.roster)
    end
    return true, sformat(M.tr("Terminated contract with %s (returned %d gear stacks)", "Đã thanh lý hợp đồng với %s (thu hồi %d trang bị)"), name, returned)
end

return M
