-- Wasteland Progression & Blueprint Rebalance v1.1.0
-- Standalone toggleable overhaul for 1.920.1.2+ (ModLoader v4.0, Lua 5.1).
-- Zero custom inventory item IDs (100% save-safe to enable or disable at any time).

local ModAPI = (...) or _G.ModAPI
if not ModAPI or type(ModAPI.onModule) ~= "function" then
    return
end

local MOD_ID = "wasteland_progression_rebalance"
local MOD_VERSION = "1.1.0"
local floor = math.floor
local max = math.max
local min = math.min

local function logInfo(msg)
    if ModAPI and type(ModAPI.log) == "function" then
        ModAPI.log(MOD_ID .. ": " .. tostring(msg))
    end
end

local function roundInt(x)
    return floor(x + 0.5)
end

local function cloneArray2D(rows)
    local out = {}
    for i = 1, #rows do
        local r = rows[i]
        out[i] = { r[1], r[2], r[3] }
    end
    return out
end

-- ============================================================================
-- Master Ground-Truth Configuration (Verified against dayr_patched.car 1.920.1.2)
-- Settlement currencyWorth: black_ruble = 2, iron_nut = 1, ration_card = 1
-- Trader price formula (traderBuyMult = 2):
--   * Black Ruble camps (Leningrad -> Izhevsk): price = bpWorth * 1 BR
--   * Iron Nut camps (Magnitogorsk -> Surgut):  price = bpWorth * 2 IN
--   * Ration Card camps (Omsk -> Irkutsk):      price = bpWorth * 2 RC
-- Workbench levels in 1.920.1.2: 1..21 (modded guns capped at WB 5..17)
-- ============================================================================
local CONFIG = {
    build = "1.920.1.2",
    benchUpgradeScale = 0.65, -- -35% material counts, timers & instant-upgrade Caps on vanilla Workbench & Lab
    tagillaMinLevel = 45,

    modItemGroups = {
        ak50_m21 = {
            weapons = { "ak50_m21_rifle" },
            ammos = { "ammo_50_bmg_m21" },
        },
        arsenal_9x39 = {
            weapons = { "kbp_9a91", "kbp_vsk94", "sr3m_vikhr", "as_val", "vss_9x39", "as_val_mod4" },
            ammos = { "ammo_9x39" },
        },
        ash12_127x55 = {
            weapons = { "rsh12_revolver", "ash12_rifle" },
            ammos = { "ammo_127x55_ps12b" },
        },
        nato_us_arsenal = {
            weapons = {
                "m9_beretta", "m1911a1_pistol", "fn_five_seven", "colt_python",
                "hk_mp5a3", "hk_ump45", "kriss_vector", "fn_p90",
                "mossberg_590a1", "benelli_m4",
                "m4a1_carbine", "m16a4_rifle", "hk416d_rifle", "steyr_aug_a3",
                "scar_h_rifle", "mk14_ebr", "m24_sws",
                "m249_saw", "fn_m240b", "barrett_m82a1",
                "m79_thumper", "milkor_m32_mgl",
            },
            ammos = {
                "ammo_9x19_nato", "ammo_45_acp", "ammo_357_magnum", "ammo_57x28_nato",
                "ammo_12g_nato", "ammo_556x45_nato", "ammo_762x51_nato",
                "ammo_50_bmg_m21", "ammo_40x46_he",
            },
        },
        ru_civilian_arsenal = {
            weapons = {
                "cgnl_nl545_di", "cgnl_nl545_gp", "cmmg_mk47_mutant", "cgnl_nl47",
                "sag_ak545", "rd_704_custom", "adar_2_15",
                "stm_9_gen2", "saiga_9_carbine",
                "molot_vpo_209", "molot_vpo_215", "baikal_mp155",
                "orsis_t5000m", "lobaev_dvl10",
            },
            ammos = {
                "ammo_545x39_7n40", "ammo_762x39_bp", "ammo_366_tkm_ap",
                "ammo_9x19_nato", "ammo_12g_nato", "ammo_556x45_nato", "ammo_762x51_nato",
            },
        },
        combat_stims = {
            stims = { "stim_propital", "stim_zagustin", "stim_sj6", "stim_etg_change" },
        },
        cn_pla_arsenal = {
            weapons = { "cn_qsz92", "cn_qcw05", "cn_type81", "cn_qbz95", "cn_qbz191", "cn_qbu88", "cn_qjb95" },
            ammos = { "ammo_58x42", "ammo_762x39" },
        },
        vn_z111_arsenal = {
            weapons = { "vn_k50m", "vn_sn9p", "vn_stv022", "vn_stv215", "vn_stv380", "vn_sbt12m7" },
            ammos = { "ammo_762x39", "ammo_127x108", "ammo_9x19_nato" },
        },
    },
}

-- 1. All 58 Modded Firearms: Tiered Blueprint Worth, Workbench Level, Caps Price, Recipe & Combat Stats
CONFIG.weapons = {
    -- ========================= TIER 1: NORTHERN CAMPS (Leningrad -> Tver, WB 7-8) =========================
    molot_vpo_215 = {
        wb = 7, rep = 1, bpWorth = 1000, directWorth = 2200, caps = 1800, shopWeight = 70,
        rank = 2, wLevel = 25, spendTime = 30, exp = 260,
        need = { { "metal_plate", 3, true }, { "plank", 2, true }, { "screw", 3, true }, { "weapons_parts", 1, true }, { "glue_tag", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 1, damage = { 135, 175 }, isArmorPiercing = true, damageArmorMult = 0.35, chanceCrit = 0.25, damageCrit = { 210, 270 }, range = 5, bleed = 0.25 },
        altBattle = { ap = 1, damage = { 110, 145 }, isArmorPiercing = false, damageArmorMult = nil, chanceCrit = 0.18, damageCrit = { 165, 215 }, range = 5, bleed = 0.20 },
    },
    m1911a1_pistol = {
        wb = 7, rep = 1, bpWorth = 1100, directWorth = 2400, caps = 1900, shopWeight = 71,
        rank = 2, wLevel = 26, spendTime = 30, exp = 280,
        need = { { "metal_plate", 3, true }, { "plank", 1, true }, { "screw", 3, true }, { "coil", 1, true }, { "weapons_parts", 1, true }, { "tools_tag", 1 } },
        battle = { ap = 1, damage = { 115, 150 }, chanceCrit = 0.20, damageCrit = { 175, 230 }, range = 3, bleed = 0.20 },
    },
    m9_beretta = {
        wb = 8, rep = 1, bpWorth = 1150, directWorth = 2500, caps = 2000, shopWeight = 72,
        rank = 2, wLevel = 28, spendTime = 30, exp = 300,
        need = { { "metal_plate", 3, true }, { "screw", 3, true }, { "coil", 2, true }, { "weapons_parts", 1, true }, { "glue_tag", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 1, damage = { 125, 165 }, chanceCrit = 0.15, damageCrit = { 185, 245 }, range = 3 },
    },
    saiga_9_carbine = {
        wb = 8, rep = 1, bpWorth = 1350, directWorth = 2800, caps = 2300, shopWeight = 73,
        rank = 3, wLevel = 32, spendTime = 35, exp = 340,
        need = { { "metal_plate", 4, true }, { "screw", 3, true }, { "coil", 2, true }, { "weapons_parts", 1, true }, { "glue_tag", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 260, 330 }, isArmorPiercing = true, damageArmorMult = 0.28, chanceCrit = 0.20, damageCrit = { 375, 475 }, range = 4, bleed = 0.20 },
        altBattle = { ap = 2, damage = { 215, 275 }, isArmorPiercing = false, damageArmorMult = nil, chanceCrit = 0.15, damageCrit = { 305, 390 }, range = 4, bleed = 0.16 },
    },

    -- ========================= TIER 2: CENTRAL HEARTLAND (Ryazan -> Rostov, WB 7-10) ======================
    molot_vpo_209 = {
        wb = 9, rep = 1, bpWorth = 1450, directWorth = 3000, caps = 2600, shopWeight = 74,
        rank = 3, wLevel = 36, spendTime = 35, exp = 380,
        need = { { "metal_plate", 4, true }, { "plank", 2, true }, { "screw", 4, true }, { "coil", 2, true }, { "weapons_parts", 1, true }, { "tools_tag", 1 } },
        battle = { ap = 1, damage = { 175, 225 }, isArmorPiercing = true, damageArmorMult = 0.38, chanceCrit = 0.20, damageCrit = { 260, 335 }, range = 5, bleed = 0.30 },
        altBattle = { ap = 1, damage = { 145, 190 }, isArmorPiercing = false, damageArmorMult = nil, chanceCrit = 0.15, damageCrit = { 210, 275 }, range = 4, bleed = 0.24 },
    },
    hk_mp5a3 = {
        wb = 9, rep = 1, bpWorth = 1600, directWorth = 3300, caps = 2900, shopWeight = 75,
        rank = 3, wLevel = 38, spendTime = 40, exp = 420,
        need = { { "metal_plate", 4, true }, { "screw", 4, true }, { "coil", 2, true }, { "weapons_parts", 2, true }, { "glue_tag", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 290, 370 }, chanceCrit = 0.18, damageCrit = { 420, 535 }, range = 4, bleed = 0.20 },
    },
    baikal_mp155 = {
        wb = 9, rep = 1, bpWorth = 1650, directWorth = 3400, caps = 3100, shopWeight = 76,
        rank = 3, wLevel = 40, spendTime = 40, exp = 440,
        need = { { "metal_plate", 4, true }, { "plank", 2, true }, { "screw", 4, true }, { "coil", 2, true }, { "weapons_parts", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 520, 650 }, isArmorPiercing = true, damageArmorMult = 0.38, chanceCrit = 0.24, damageCrit = { 750, 940 }, range = 3, bleed = 0.35 },
        altBattle = { ap = 2, attackChance = 0.12, damage = { 560, 700 }, isArmorPiercing = false, damageArmorMult = nil, chanceCrit = nil, damageCrit = nil, isHalfDamage = true, isTargetShotgun = true, range = 2, bleed = 0.32 },
    },
    kbp_9a91 = {
        wb = 10, rep = 2, bpWorth = 1850, directWorth = 3800, caps = 3400, shopWeight = 77,
        rank = 3, wLevel = 44, spendTime = 40, exp = 460,
        need = { { "metal_plate", 4, true }, { "aluminium", 2, true }, { "screw", 4, true }, { "coil", 2, true }, { "weapons_parts", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 1, damage = { 185, 240 }, isArmorPiercing = true, range = 4 },
    },
    mossberg_590a1 = {
        wb = 10, rep = 1, bpWorth = 1750, directWorth = 3600, caps = 3200, shopWeight = 78,
        rank = 3, wLevel = 44, spendTime = 40, exp = 460,
        need = { { "metal_plate", 4, true }, { "aluminium", 2, true }, { "screw", 4, true }, { "coil", 2, true }, { "weapons_parts", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 460, 580 }, isArmorPiercing = true, damageArmorMult = 0.45, chanceCrit = 0.25, damageCrit = { 680, 855 }, range = 4, bleed = 0.35 },
        altBattle = { ap = 2, attackChance = 0.10, damage = { 490, 615 }, isArmorPiercing = false, damageArmorMult = nil, chanceCrit = nil, damageCrit = nil, isHalfDamage = true, isTargetShotgun = true, range = 2, bleed = 0.30 },
    },
    hk_ump45 = {
        wb = 10, rep = 1, bpWorth = 1800, directWorth = 3700, caps = 3300, shopWeight = 79,
        rank = 3, wLevel = 45, spendTime = 40, exp = 470,
        need = { { "metal_plate", 4, true }, { "aluminium", 2, true }, { "screw", 4, true }, { "coil", 2, true }, { "weapons_parts", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 330, 420 }, chanceCrit = 0.18, damageCrit = { 475, 605 }, range = 4, bleed = 0.28 },
    },
    stm_9_gen2 = {
        wb = 10, rep = 1, bpWorth = 1850, directWorth = 3800, caps = 3500, shopWeight = 80,
        rank = 3, wLevel = 46, spendTime = 42, exp = 490,
        need = { { "metal_plate", 3, true }, { "aluminium", 3, true }, { "screw", 4, true }, { "coil", 2, true }, { "weapons_parts", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 350, 440 }, isArmorPiercing = true, damageArmorMult = 0.30, chanceCrit = 0.25, damageCrit = { 510, 640 }, range = 4, bleed = 0.22 },
        altBattle = { ap = 2, damage = { 290, 365 }, isArmorPiercing = false, damageArmorMult = nil, chanceCrit = 0.18, damageCrit = { 415, 520 }, range = 4, bleed = 0.18 },
    },
    adar_2_15 = {
        wb = 11, rep = 2, bpWorth = 2000, directWorth = 4100, caps = 3800, shopWeight = 81,
        rank = 3, wLevel = 48, spendTime = 45, exp = 520,
        need = { { "metal_plate", 4, true }, { "aluminium", 3, true }, { "plank", 2, true }, { "screw", 4, true }, { "coil", 2, true }, { "weapons_parts", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 1, damage = { 205, 260 }, isArmorPiercing = true, damageArmorMult = 0.35, chanceCrit = 0.20, damageCrit = { 305, 390 }, range = 6, bleed = 0.20 },
        altBattle = { ap = 1, damage = { 170, 220 }, isArmorPiercing = false, damageArmorMult = nil, chanceCrit = 0.15, damageCrit = { 245, 315 }, range = 5, bleed = 0.16 },
    },
    colt_python = {
        wb = 11, rep = 1, bpWorth = 1950, directWorth = 4000, caps = 3700, shopWeight = 82,
        rank = 4, wLevel = 50, spendTime = 42, exp = 510,
        need = { { "metal_plate", 4, true }, { "aluminium", 2, true }, { "plank", 1, true }, { "screw", 4, true }, { "coil", 2, true }, { "weapons_parts", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 1, damage = { 210, 270 }, chanceCrit = 0.30, damageCrit = { 340, 435 }, range = 3, bleed = 0.30 },
    },
    fn_five_seven = {
        wb = 11, rep = 2, bpWorth = 2050, directWorth = 4200, caps = 3900, shopWeight = 83,
        rank = 4, wLevel = 52, spendTime = 42, exp = 530,
        need = { { "metal_plate", 3, true }, { "aluminium", 3, true }, { "screw", 4, true }, { "coil", 2, true }, { "weapons_parts", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 1, damage = { 205, 265 }, isArmorPiercing = true, damageArmorMult = 0.35, chanceCrit = 0.20, damageCrit = { 305, 395 }, range = 3 },
    },
    m4a1_carbine = {
        wb = 12, rep = 2, bpWorth = 2200, directWorth = 4500, caps = 4400, shopWeight = 84,
        rank = 4, wLevel = 55, spendTime = 48, exp = 580,
        need = { { "metal_plate", 4, true }, { "aluminium", 4, true }, { "screw", 5, true }, { "coil", 3, true }, { "weapons_parts", 2, true }, { "electricity", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 460, 580 }, isArmorPiercing = true, damageArmorMult = 0.35, chanceCrit = 0.15, damageCrit = { 640, 805 }, range = 5, bleed = 0.25 },
    },
    kriss_vector = {
        wb = 12, rep = 2, bpWorth = 2250, directWorth = 4600, caps = 4500, shopWeight = 85,
        rank = 4, wLevel = 56, spendTime = 48, exp = 590,
        need = { { "metal_plate", 4, true }, { "aluminium", 4, true }, { "screw", 5, true }, { "coil", 3, true }, { "weapons_parts", 2, true }, { "electricity", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 490, 615 }, chanceCrit = 0.20, damageCrit = { 680, 855 }, range = 3, bleed = 0.32 },
    },

    -- ========================= TIER 3: VOLGA ARMS HUB (Arzamas -> Izhevsk, WB 10-12) ======================
    fn_p90 = {
        wb = 12, rep = 2, bpWorth = 2400, directWorth = 4900, caps = 4800, shopWeight = 86,
        rank = 4, wLevel = 60, spendTime = 50, exp = 630,
        need = { { "iron", 4, true }, { "aluminium", 4, true }, { "screw", 5, true }, { "coil", 3, true }, { "weapons_parts", 2, true }, { "electricity", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 480, 600 }, isArmorPiercing = true, damageArmorMult = 0.38, chanceCrit = 0.20, damageCrit = { 670, 840 }, range = 4, bleed = 0.25 },
    },
    m16a4_rifle = {
        wb = 13, rep = 2, bpWorth = 2500, directWorth = 5100, caps = 5000, shopWeight = 87,
        rank = 4, wLevel = 62, spendTime = 50, exp = 650,
        need = { { "iron", 5, true }, { "aluminium", 4, true }, { "screw", 5, true }, { "coil", 3, true }, { "weapons_parts", 2, true }, { "electricity", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 500, 625 }, isArmorPiercing = true, damageArmorMult = 0.38, chanceCrit = 0.20, damageCrit = { 700, 875 }, range = 6, bleed = 0.25 },
    },
    kbp_vsk94 = {
        wb = 12, rep = 2, bpWorth = 2600, directWorth = 5300, caps = 5200, shopWeight = 88,
        rank = 4, wLevel = 63, spendTime = 50, exp = 660,
        need = { { "iron", 5, true }, { "aluminium", 3, true }, { "screw", 4, true }, { "coil", 3, true }, { "weapons_parts", 2, true }, { "electricity", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 1, damage = { 240, 310 }, isArmorPiercing = true, chanceCrit = 0.20, damageCrit = { 360, 465 }, range = 6 },
    },
    sag_ak545 = {
        wb = 13, rep = 2, bpWorth = 2600, directWorth = 5300, caps = 5300, shopWeight = 89,
        rank = 4, wLevel = 64, spendTime = 52, exp = 680,
        need = { { "iron", 5, true }, { "aluminium", 4, true }, { "screw", 5, true }, { "coil", 3, true }, { "weapons_parts", 2, true }, { "electricity", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 520, 650 }, isArmorPiercing = true, damageArmorMult = 0.40, chanceCrit = 0.20, damageCrit = { 730, 910 }, range = 5, bleed = 0.24 },
        altBattle = { ap = 2, damage = { 445, 560 }, isArmorPiercing = false, damageArmorMult = nil, chanceCrit = 0.15, damageCrit = { 615, 775 }, range = 5, bleed = 0.20 },
    },
    rd_704_custom = {
        wb = 13, rep = 2, bpWorth = 2700, directWorth = 5500, caps = 5500, shopWeight = 90,
        rank = 4, wLevel = 65, spendTime = 52, exp = 700,
        need = { { "iron", 5, true }, { "aluminium", 4, true }, { "screw", 5, true }, { "coil", 3, true }, { "weapons_parts", 2, true }, { "electricity", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 545, 680 }, isArmorPiercing = true, damageArmorMult = 0.44, chanceCrit = 0.18, damageCrit = { 760, 950 }, range = 5, bleed = 0.30 },
        altBattle = { ap = 2, damage = { 465, 585 }, isArmorPiercing = false, damageArmorMult = nil, chanceCrit = 0.14, damageCrit = { 635, 800 }, range = 4, bleed = 0.24 },
    },
    sr3m_vikhr = {
        wb = 13, rep = 2, bpWorth = 2750, directWorth = 5600, caps = 5600, shopWeight = 91,
        rank = 4, wLevel = 66, spendTime = 52, exp = 710,
        need = { { "iron", 5, true }, { "aluminium", 4, true }, { "screw", 5, true }, { "coil", 3, true }, { "weapons_parts", 2, true }, { "electricity", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 1, damage = { 255, 330 }, isArmorPiercing = true, range = 4, bleed = 0.32 },
    },

    -- ========================= TIER 4: URALS INDUSTRIAL (Magnitogorsk -> Surgut, WB 12-14) ================
    steyr_aug_a3 = {
        wb = 14, rep = 2, bpWorth = 2200, directWorth = 5800, caps = 6200, shopWeight = 92,
        rank = 4, wLevel = 70, spendTime = 55, exp = 760,
        need = { { "steel", 3, true }, { "aluminium", 3, true }, { "screw", 5, true }, { "coil", 3, true }, { "weapons_parts", 3, true }, { "electricity", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 555, 695 }, isArmorPiercing = true, damageArmorMult = 0.40, chanceCrit = 0.18, damageCrit = { 765, 955 }, range = 6 },
    },
    benelli_m4 = {
        wb = 14, rep = 2, bpWorth = 2300, directWorth = 6000, caps = 6500, shopWeight = 93,
        rank = 4, wLevel = 72, spendTime = 55, exp = 780,
        need = { { "steel", 3, true }, { "aluminium", 3, true }, { "screw", 5, true }, { "coil", 3, true }, { "weapons_parts", 3, true }, { "electricity", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 720, 900 }, isArmorPiercing = true, damageArmorMult = 0.45, chanceCrit = 0.25, damageCrit = { 1020, 1280 }, range = 4, bleed = 0.40 },
        altBattle = { ap = 2, attackChance = 0.10, damage = { 780, 960 }, isArmorPiercing = true, damageArmorMult = 0.25, chanceCrit = nil, damageCrit = nil, isHalfDamage = true, isTargetShotgun = true, range = 2, bleed = 0.38 },
    },
    rsh12_revolver = {
        wb = 14, rep = 2, bpWorth = 2350, directWorth = 6100, caps = 6400, shopWeight = 94,
        rank = 4, wLevel = 72, spendTime = 52, exp = 770,
        need = { { "steel", 3, true }, { "aluminium", 2, true }, { "screw", 4, true }, { "coil", 2, true }, { "weapons_parts", 3, true }, { "electricity", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 1, damage = { 285, 365 }, isArmorPiercing = true, damageArmorMult = 0.48, chanceCrit = 0.20, damageCrit = { 430, 550 }, range = 3, bleed = 0.35 },
    },
    hk416d_rifle = {
        wb = 15, rep = 2, bpWorth = 2450, directWorth = 6400, caps = 6900, shopWeight = 95,
        rank = 5, wLevel = 75, spendTime = 58, exp = 820,
        need = { { "steel", 3, true }, { "aluminium", 3, true }, { "screw", 5, true }, { "coil", 3, true }, { "weapons_parts", 3, true }, { "electricity", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 585, 730 }, isArmorPiercing = true, damageArmorMult = 0.44, chanceCrit = 0.20, damageCrit = { 815, 1015 }, range = 5, bleed = 0.28 },
    },
    cgnl_nl545_di = {
        wb = 15, rep = 2, bpWorth = 2500, directWorth = 6500, caps = 7000, shopWeight = 96,
        rank = 5, wLevel = 75, spendTime = 58, exp = 830,
        need = { { "steel", 3, true }, { "aluminium", 4, true }, { "screw", 5, true }, { "coil", 3, true }, { "weapons_parts", 3, true }, { "electricity", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 580, 725 }, isArmorPiercing = true, damageArmorMult = 0.44, chanceCrit = 0.22, damageCrit = { 815, 1015 }, range = 6, bleed = 0.25 },
        altBattle = { ap = 2, damage = { 495, 620 }, isArmorPiercing = false, damageArmorMult = nil, chanceCrit = 0.16, damageCrit = { 680, 855 }, range = 5, bleed = 0.20 },
    },
    as_val = {
        wb = 15, rep = 2, bpWorth = 2600, directWorth = 6700, caps = 7200, shopWeight = 97,
        rank = 5, wLevel = 76, spendTime = 58, exp = 850,
        need = { { "steel", 3, true }, { "aluminium", 2, true }, { "screw", 5, true }, { "coil", 3, true }, { "weapons_parts", 3, true }, { "electricity", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 560, 700 }, isArmorPiercing = true, range = 5, bleed = 0.35 },
    },
    vss_9x39 = {
        wb = 15, rep = 2, bpWorth = 2600, directWorth = 6800, caps = 7400, shopWeight = 98,
        rank = 5, wLevel = 77, spendTime = 58, exp = 860,
        need = { { "steel", 3, true }, { "plank", 2, true }, { "screw", 5, true }, { "coil", 3, true }, { "weapons_parts", 3, true }, { "electricity", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 1, damage = { 290, 370 }, isArmorPiercing = true, chanceCrit = 0.22, damageCrit = { 465, 590 }, range = 7 },
    },
    m24_sws = {
        wb = 15, rep = 2, bpWorth = 2550, directWorth = 6600, caps = 7100, shopWeight = 99,
        rank = 5, wLevel = 76, spendTime = 58, exp = 840,
        need = { { "steel", 4, true }, { "aluminium", 2, true }, { "screw", 5, true }, { "coil", 3, true }, { "weapons_parts", 3, true }, { "electricity", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 520, 650 }, isArmorPiercing = true, damageArmorMult = 0.60, chanceCrit = 0.35, damageCrit = { 805, 1010 }, range = 7, bleed = 0.38 },
    },
    m79_thumper = {
        wb = 15, rep = 2, bpWorth = 2650, directWorth = 6900, caps = 7500, shopWeight = 100,
        rank = 5, wLevel = 77, spendTime = 58, exp = 850,
        need = { { "steel", 3, true }, { "aluminium", 3, true }, { "plank", 2, true }, { "screw", 4, true }, { "weapons_parts", 3, true }, { "electricity", 2, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 500, 630 }, isArmorPiercing = true, damageArmorMult = 0.40, range = 4 },
    },
    cgnl_nl545_gp = {
        wb = 15, rep = 2, bpWorth = 2650, directWorth = 6900, caps = 7400, shopWeight = 101,
        rank = 5, wLevel = 78, spendTime = 60, exp = 870,
        need = { { "steel", 4, true }, { "aluminium", 3, true }, { "screw", 5, true }, { "coil", 4, true }, { "weapons_parts", 3, true }, { "electricity", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 595, 745 }, isArmorPiercing = true, damageArmorMult = 0.46, chanceCrit = 0.20, damageCrit = { 830, 1040 }, range = 5, bleed = 0.28 },
        altBattle = { ap = 2, damage = { 510, 635 }, isArmorPiercing = false, damageArmorMult = nil, chanceCrit = 0.15, damageCrit = { 695, 870 }, range = 5, bleed = 0.22 },
    },
    scar_h_rifle = {
        wb = 16, rep = 2, bpWorth = 2750, directWorth = 7200, caps = 7900, shopWeight = 102,
        rank = 5, wLevel = 80, spendTime = 62, exp = 900,
        need = { { "steel", 4, true }, { "aluminium", 3, true }, { "screw", 5, true }, { "coil", 4, true }, { "weapons_parts", 3, true }, { "electricity", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 610, 760 }, isArmorPiercing = true, damageArmorMult = 0.50, chanceCrit = 0.22, damageCrit = { 855, 1065 }, range = 6, bleed = 0.32 },
    },
    cmmg_mk47_mutant = {
        wb = 16, rep = 2, bpWorth = 2750, directWorth = 7200, caps = 8000, shopWeight = 103,
        rank = 5, wLevel = 80, spendTime = 62, exp = 910,
        need = { { "steel", 4, true }, { "aluminium", 3, true }, { "screw", 5, true }, { "coil", 4, true }, { "weapons_parts", 3, true }, { "electricity", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 625, 780 }, isArmorPiercing = true, damageArmorMult = 0.50, chanceCrit = 0.20, damageCrit = { 875, 1090 }, range = 5, bleed = 0.32 },
        altBattle = { ap = 2, damage = { 530, 665 }, isArmorPiercing = false, damageArmorMult = nil, chanceCrit = 0.15, damageCrit = { 725, 910 }, range = 5, bleed = 0.26 },
    },
    ash12_rifle = {
        wb = 16, rep = 2, bpWorth = 2850, directWorth = 7500, caps = 8400, shopWeight = 104,
        rank = 5, wLevel = 82, spendTime = 64, exp = 940,
        need = { { "steel", 4, true }, { "titan", 1, true }, { "screw", 5, true }, { "coil", 4, true }, { "weapons_parts", 3, true }, { "electricity", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 650, 815 }, isArmorPiercing = true, damageArmorMult = 0.50, range = 4, bleed = 0.45 },
    },
    cgnl_nl47 = {
        wb = 16, rep = 2, bpWorth = 2800, directWorth = 7400, caps = 8200, shopWeight = 105,
        rank = 5, wLevel = 82, spendTime = 64, exp = 930,
        need = { { "steel", 4, true }, { "aluminium", 4, true }, { "screw", 5, true }, { "coil", 4, true }, { "weapons_parts", 3, true }, { "electricity", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 635, 795 }, isArmorPiercing = true, damageArmorMult = 0.52, chanceCrit = 0.24, damageCrit = { 900, 1125 }, range = 6, bleed = 0.32 },
        altBattle = { ap = 2, damage = { 540, 675 }, isArmorPiercing = false, damageArmorMult = nil, chanceCrit = 0.18, damageCrit = { 745, 930 }, range = 5, bleed = 0.26 },
    },
    m249_saw = {
        wb = 16, rep = 2, bpWorth = 2900, directWorth = 7800, caps = 8800, shopWeight = 106,
        rank = 5, wLevel = 83, spendTime = 66, exp = 960,
        need = { { "steel", 4, true }, { "titan", 1, true }, { "screw", 6, true }, { "coil", 4, true }, { "weapons_parts", 4, true }, { "electricity", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 3, damage = { 900, 1130 }, isArmorPiercing = true, damageArmorMult = 0.35, range = 5, bleed = 0.30 },
    },

    -- ========================= TIER 5: SIBERIA ENDGAME (Omsk -> Irkutsk, WB 15-17) ========================
    mk14_ebr = {
        wb = 17, rep = 2, bpWorth = 3100, directWorth = 8400, caps = 9500, shopWeight = 107,
        rank = 5, wLevel = 86, spendTime = 68, exp = 1040,
        need = { { "steel", 4, true }, { "titan", 1, true }, { "aluminium", 3, true }, { "screw", 6, true }, { "coil", 4, true }, { "weapons_parts", 4, true }, { "electricity", 3, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 640, 800 }, isArmorPiercing = true, damageArmorMult = 0.52, chanceCrit = 0.28, damageCrit = { 910, 1140 }, range = 7, bleed = 0.35 },
    },
    orsis_t5000m = {
        wb = 17, rep = 2, bpWorth = 3250, directWorth = 8800, caps = 10200, shopWeight = 108,
        rank = 5, wLevel = 88, spendTime = 70, exp = 1080,
        need = { { "steel", 4, true }, { "titan", 2, true }, { "aluminium", 3, true }, { "screw", 6, true }, { "coil", 4, true }, { "weapons_parts", 4, true }, { "electricity", 4, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 630, 790 }, isArmorPiercing = true, damageArmorMult = 0.68, chanceCrit = 0.40, damageCrit = { 975, 1220 }, range = 8, bleed = 0.42 },
        altBattle = { ap = 2, damage = { 535, 670 }, isArmorPiercing = true, damageArmorMult = 0.42, chanceCrit = 0.32, damageCrit = { 800, 1005 }, range = 7, bleed = 0.35 },
    },
    as_val_mod4 = {
        wb = 18, rep = 2, bpWorth = 3400, directWorth = 9200, caps = 10800, shopWeight = 109,
        rank = 5, wLevel = 90, spendTime = 70, exp = 1120,
        need = { { "steel", 4, true }, { "titan", 2, true }, { "aluminium", 3, true }, { "screw", 6, true }, { "coil", 4, true }, { "weapons_parts", 4, true }, { "electricity", 4, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 670, 840 }, isArmorPiercing = true, chanceCrit = 0.22, damageCrit = { 925, 1160 }, range = 5, bleed = 0.40 },
    },
    lobaev_dvl10 = {
        wb = 18, rep = 2, bpWorth = 3500, directWorth = 9500, caps = 11200, shopWeight = 110,
        rank = 5, wLevel = 92, spendTime = 72, exp = 1160,
        need = { { "steel", 4, true }, { "titan", 2, true }, { "aluminium", 3, true }, { "screw", 6, true }, { "coil", 4, true }, { "weapons_parts", 4, true }, { "electricity", 4, true }, { "tools_tag", 1 } },
        battle = { ap = 2, damage = { 610, 765 }, isArmorPiercing = true, damageArmorMult = 0.65, chanceCrit = 0.45, damageCrit = { 960, 1205 }, range = 8, bleed = 0.45 },
        altBattle = { ap = 2, damage = { 520, 650 }, isArmorPiercing = true, damageArmorMult = 0.40, chanceCrit = 0.35, damageCrit = { 780, 975 }, range = 7, bleed = 0.36 },
    },
    milkor_m32_mgl = {
        wb = 18, rep = 2, bpWorth = 3800, directWorth = 10500, caps = 12500, shopWeight = 111,
        rank = 5, wLevel = 94, spendTime = 75, exp = 1220,
        need = { { "steel", 4, true }, { "titan", 2, true }, { "aluminium", 4, true }, { "screw", 6, true }, { "coil", 5, true }, { "weapons_parts", 5, true }, { "electricity", 4, true }, { "tools_tag", 1 } },
        battle = { ap = 3, damage = { 800, 1000 }, isArmorPiercing = true, damageArmorMult = 0.48, range = 5 },
    },
    fn_m240b = {
        wb = 18, rep = 2, bpWorth = 3700, directWorth = 10200, caps = 12000, shopWeight = 112,
        rank = 5, wLevel = 95, spendTime = 75, exp = 1240,
        need = { { "steel", 5, true }, { "titan", 2, true }, { "screw", 6, true }, { "coil", 5, true }, { "weapons_parts", 5, true }, { "electricity", 4, true }, { "tools_tag", 1 } },
        battle = { ap = 3, damage = { 1040, 1300 }, isArmorPiercing = true, damageArmorMult = 0.48, range = 6, bleed = 0.38 },
    },
    ak50_m21_rifle = {
        wb = 19, rep = 2, bpWorth = 4000, directWorth = 11500, caps = 13500, shopWeight = 113,
        rank = 5, wLevel = 96, spendTime = 80, exp = 1320,
        need = { { "steel", 5, true }, { "titan", 3, true }, { "screw", 6, true }, { "coil", 4, true }, { "weapons_parts", 5, true }, { "electricity", 4, true }, { "tools_tag", 1 } },
        battle = { ap = 3, damage = { 460, 580 }, isArmorPiercing = true, damageArmorMult = 0.58, chanceCrit = 0.22, damageCrit = { 700, 880 }, range = 6, bleed = 0.42 },
    },
    barrett_m82a1 = {
        wb = 20, rep = 2, bpWorth = 4200, directWorth = 12200, caps = 14500, shopWeight = 114,
        rank = 5, wLevel = 98, spendTime = 85, exp = 1380,
        need = { { "steel", 5, true }, { "titan", 3, true }, { "screw", 7, true }, { "coil", 5, true }, { "weapons_parts", 5, true }, { "electricity", 5, true }, { "tools_tag", 1 } },
        battle = { ap = 3, damage = { 500, 630 }, isArmorPiercing = true, damageArmorMult = 0.62, chanceCrit = 0.25, damageCrit = { 760, 960 }, range = 7, bleed = 0.45 },
    },

    -- ========================= ASIAN EXPANSION ARSENALS (China PLA + Vietnam Z111, WB 8-20) ================
    vn_k50m    = { wb = 8,  rep = 1, bpWorth = 1500, directWorth = 3400,  caps = 390,  shopWeight = 115 },
    cn_qsz92   = { wb = 10, rep = 1, bpWorth = 1900, directWorth = 4200,  caps = 460,  shopWeight = 116 },
    vn_sn9p    = { wb = 11, rep = 1, bpWorth = 2100, directWorth = 5200,  caps = 540,  shopWeight = 117 },
    cn_qcw05   = { wb = 12, rep = 2, bpWorth = 2500, directWorth = 6800,  caps = 670,  shopWeight = 118 },
    vn_stv022  = { wb = 12, rep = 1, bpWorth = 2400, directWorth = 6000,  caps = 620,  shopWeight = 119 },
    cn_type81  = { wb = 13, rep = 1, bpWorth = 2600, directWorth = 6400,  caps = 650,  shopWeight = 120 },
    vn_stv215  = { wb = 14, rep = 2, bpWorth = 2800, directWorth = 7800,  caps = 760,  shopWeight = 121 },
    cn_qbz95   = { wb = 15, rep = 2, bpWorth = 3100, directWorth = 8800,  caps = 840,  shopWeight = 122 },
    vn_stv380  = { wb = 16, rep = 2, bpWorth = 3300, directWorth = 9400,  caps = 920,  shopWeight = 123 },
    cn_qbz191  = { wb = 17, rep = 2, bpWorth = 3500, directWorth = 10600, caps = 960,  shopWeight = 124 },
    cn_qbu88   = { wb = 17, rep = 2, bpWorth = 3400, directWorth = 9800,  caps = 890,  shopWeight = 125 },
    cn_qjb95   = { wb = 19, rep = 3, bpWorth = 3900, directWorth = 12800, caps = 1160, shopWeight = 126 },
    vn_sbt12m7 = { wb = 20, rep = 3, bpWorth = 4200, directWorth = 14200, caps = 1240, shopWeight = 127 },
}

-- 2. Modded Ammunition: Workbench Auto-Unlocks, Trader Worth/Stock, Caps Shop & World Drop Caps
CONFIG.ammos = {
    ammo_366_tkm_ap    = { wb = 7,  worth = 6,  traderQty = 200, rep = 1, caps = 60,  lootChance = 0.16, lootQty = { 4, 9 },  boxQty = 14, boxMass = 50 },
    ammo_45_acp        = { wb = 7,  worth = 6,  traderQty = 200, rep = 1, caps = 60,  lootChance = 0.16, lootQty = { 4, 9 },  boxQty = 14, boxMass = 50 },
    ammo_9x19_nato     = { wb = 8,  worth = 5,  traderQty = 240, rep = 1, caps = 55,  lootChance = 0.18, lootQty = { 5, 11 }, boxQty = 16, boxMass = 55 },
    ammo_12g_nato      = { wb = 9,  worth = 8,  traderQty = 150, rep = 1, caps = 70,  lootChance = 0.15, lootQty = { 3, 7 },  boxQty = 10, boxMass = 45 },
    ammo_9x39          = { wb = 10, worth = 11, traderQty = 160, rep = 1, caps = 95,  lootChance = 0.14, lootQty = { 3, 8 },  boxQty = 12, boxMass = 45 },
    ammo_762x39        = { wb = 10, worth = 10, traderQty = 200, rep = 1, caps = 85,  lootChance = 0.14, lootQty = { 4, 10 }, boxQty = 14, boxMass = 45 },
    ammo_357_magnum    = { wb = 11, worth = 8,  traderQty = 140, rep = 1, caps = 70,  lootChance = 0.14, lootQty = { 3, 7 },  boxQty = 12, boxMass = 45 },
    ammo_57x28_nato    = { wb = 11, worth = 8,  traderQty = 200, rep = 1, caps = 80,  lootChance = 0.14, lootQty = { 5, 12 }, boxQty = 16, boxMass = 45 },
    ammo_556x45_nato   = { wb = 11, worth = 9,  traderQty = 200, rep = 1, caps = 85,  lootChance = 0.15, lootQty = { 4, 10 }, boxQty = 14, boxMass = 48 },
    ammo_58x42         = { wb = 12, worth = 11, traderQty = 180, rep = 1, caps = 95,  lootChance = 0.13, lootQty = { 3, 9 },  boxQty = 12, boxMass = 42 },
    ammo_545x39_7n40   = { wb = 13, worth = 10, traderQty = 200, rep = 1, caps = 90,  lootChance = 0.14, lootQty = { 4, 10 }, boxQty = 14, boxMass = 45 },
    ammo_762x39_bp     = { wb = 13, worth = 11, traderQty = 180, rep = 1, caps = 95,  lootChance = 0.13, lootQty = { 3, 9 },  boxQty = 12, boxMass = 42 },
    ammo_127x55_ps12b  = { wb = 14, worth = 16, traderQty = 100, rep = 1, caps = 115, lootChance = 0.11, lootQty = { 2, 6 },  boxQty = 8,  boxMass = 36 },
    ammo_762x51_nato   = { wb = 15, worth = 14, traderQty = 140, rep = 1, caps = 110, lootChance = 0.12, lootQty = { 3, 7 },  boxQty = 10, boxMass = 38 },
    ammo_40x46_he      = { wb = 15, worth = 28, traderQty = 24,  rep = 2, caps = 160, lootChance = 0.08, lootQty = { 1, 2 },  boxQty = 3,  boxMass = 24 },
    ammo_50_bmg_m21    = { wb = 17, worth = 24, traderQty = 45,  rep = 2, caps = 150, lootChance = 0.08, lootQty = { 1, 3 },  boxQty = 4,  boxMass = 26 },
    ammo_127x108       = { wb = 17, worth = 24, traderQty = 45,  rep = 2, caps = 150, lootChance = 0.08, lootQty = { 1, 3 },  boxQty = 4,  boxMass = 26 },
}

CONFIG.ammoUnlocks = {}
for aId, aCfg in pairs(CONFIG.ammos) do
    CONFIG.ammoUnlocks[aId] = aCfg.wb
    CONFIG.ammoUnlocks[aId .. "_reload"] = aCfg.wb
end

-- 3. Combat Stimulators: Lab Levels, Trader Worth & Caps Prices
CONFIG.stims = {
    stim_propital   = { labLevel = 4, labDuration = 150, worth = 900,  traderQty = 5, rep = 1, caps = 180, lootChance = 0.07 },
    stim_zagustin   = { labLevel = 4, labDuration = 150, worth = 1100, traderQty = 4, rep = 2, caps = 210, lootChance = 0.06 },
    stim_sj6        = { labLevel = 5, labDuration = 180, worth = 1150, traderQty = 4, rep = 2, caps = 260, lootChance = 0.05 },
    stim_etg_change = { labLevel = 6, labDuration = 210, worth = 1600, traderQty = 3, rep = 2, caps = 340, lootChance = 0.04 },
}

-- 4. Curated Regional Trader Stock Across All 20 Story Settlements (trader_olonec intentionally empty of mods!)
CONFIG.traderStock = {
    -- Tier 1: Northern Starter Settlements (Black Ruble)
    trader_leningrad = {
        blueprints = { "molot_vpo_215", "m1911a1_pistol" },
        ammos = { "ammo_366_tkm_ap", "ammo_45_acp" },
        stims = {},
    },
    trader_tver = {
        blueprints = { "m9_beretta", "saiga_9_carbine" },
        ammos = { "ammo_9x19_nato", "ammo_366_tkm_ap", "ammo_45_acp" },
        stims = {},
    },

    -- Tier 2: Central & Western Heartland (Black Ruble)
    trader_ryazan = {
        blueprints = { "molot_vpo_209", "hk_mp5a3" },
        ammos = { "ammo_366_tkm_ap", "ammo_9x19_nato", "ammo_45_acp" },
        stims = {},
        asiaBlueprints = { "vn_k50m" },
        asiaAmmos = { "ammo_762x39" },
    },
    trader_tula = {
        blueprints = { "baikal_mp155", "kbp_9a91" },
        ammos = { "ammo_12g_nato", "ammo_9x39", "ammo_9x19_nato", "ammo_366_tkm_ap" },
        stims = {},
    },
    trader_briansk = {
        blueprints = { "mossberg_590a1", "hk_ump45" },
        ammos = { "ammo_12g_nato", "ammo_45_acp", "ammo_9x19_nato" },
        stims = { "stim_propital" },
    },
    trader_kiev = {
        blueprints = { "stm_9_gen2", "adar_2_15" },
        ammos = { "ammo_9x19_nato", "ammo_556x45_nato", "ammo_12g_nato", "ammo_45_acp" },
        stims = { "stim_propital", "stim_zagustin" },
    },
    trader_voronej = {
        blueprints = { "colt_python", "fn_five_seven" },
        ammos = { "ammo_357_magnum", "ammo_57x28_nato", "ammo_9x19_nato", "ammo_556x45_nato" },
        stims = { "stim_propital" },
    },
    trader_rostov = {
        blueprints = { "m4a1_carbine", "kriss_vector" },
        ammos = { "ammo_556x45_nato", "ammo_45_acp", "ammo_357_magnum", "ammo_12g_nato" },
        stims = { "stim_propital", "stim_zagustin" },
    },

    -- Tier 3: Volga Military & Arms Factories (Black Ruble)
    trader_arzamas = {
        blueprints = { "fn_p90", "m16a4_rifle", "kbp_vsk94" },
        ammos = { "ammo_57x28_nato", "ammo_556x45_nato", "ammo_9x39", "ammo_12g_nato" },
        stims = { "stim_propital", "stim_zagustin" },
    },
    trader_izhevsk = {
        blueprints = { "sag_ak545", "rd_704_custom", "sr3m_vikhr" },
        ammos = { "ammo_545x39_7n40", "ammo_762x39_bp", "ammo_9x39", "ammo_556x45_nato" },
        stims = { "stim_propital", "stim_zagustin" },
        asiaBlueprints = { "vn_sn9p" },
        asiaAmmos = { "ammo_762x39", "ammo_9x19_nato" },
    },

    -- Tier 4: Urals Industrial Belt (Iron Nut)
    trader_magnitogorsk = {
        blueprints = { "steyr_aug_a3", "benelli_m4", "rsh12_revolver" },
        ammos = { "ammo_556x45_nato", "ammo_12g_nato", "ammo_127x55_ps12b", "ammo_545x39_7n40" },
        stims = { "stim_propital", "stim_zagustin", "stim_sj6" },
        asiaBlueprints = { "vn_stv022" },
        asiaAmmos = { "ammo_762x39" },
    },
    trader_chelyabinsk = {
        blueprints = { "hk416d_rifle", "cgnl_nl545_di", "as_val" },
        ammos = { "ammo_556x45_nato", "ammo_545x39_7n40", "ammo_9x39", "ammo_762x51_nato" },
        stims = { "stim_propital", "stim_zagustin", "stim_sj6" },
        asiaBlueprints = { "cn_qsz92" },
        asiaAmmos = { "ammo_58x42" },
    },
    trader_sverdlovsk = {
        blueprints = { "vss_9x39", "m24_sws", "m79_thumper" },
        ammos = { "ammo_9x39", "ammo_762x51_nato", "ammo_40x46_he", "ammo_127x55_ps12b" },
        stims = { "stim_propital", "stim_zagustin", "stim_sj6" },
        asiaBlueprints = { "cn_qcw05" },
        asiaAmmos = { "ammo_58x42" },
    },
    trader_kurgan = {
        blueprints = { "cgnl_nl545_gp", "scar_h_rifle" },
        ammos = { "ammo_545x39_7n40", "ammo_762x51_nato", "ammo_762x39_bp", "ammo_556x45_nato" },
        stims = { "stim_propital", "stim_zagustin", "stim_sj6" },
        asiaBlueprints = { "cn_type81" },
        asiaAmmos = { "ammo_762x39" },
    },
    trader_tymen = {
        blueprints = { "cmmg_mk47_mutant", "ash12_rifle" },
        ammos = { "ammo_762x39_bp", "ammo_127x55_ps12b", "ammo_9x39", "ammo_762x51_nato" },
        stims = { "stim_propital", "stim_zagustin", "stim_sj6" },
        asiaBlueprints = { "vn_stv215" },
        asiaAmmos = { "ammo_762x39" },
    },
    trader_surgut = {
        blueprints = { "cgnl_nl47", "m249_saw" },
        ammos = { "ammo_762x39_bp", "ammo_556x45_nato", "ammo_762x51_nato", "ammo_127x55_ps12b" },
        stims = { "stim_propital", "stim_zagustin", "stim_sj6" },
    },

    -- Tier 5: Siberian Endgame Citadels (Ration Card)
    trader_omsk = {
        blueprints = { "mk14_ebr", "orsis_t5000m", "milkor_m32_mgl" },
        ammos = { "ammo_762x51_nato", "ammo_40x46_he", "ammo_127x55_ps12b", "ammo_9x39" },
        stims = { "stim_propital", "stim_zagustin", "stim_sj6", "stim_etg_change" },
        asiaBlueprints = { "cn_qbz95" },
        asiaAmmos = { "ammo_58x42" },
    },
    trader_novosibirsk = {
        blueprints = { "as_val_mod4", "lobaev_dvl10" },
        ammos = { "ammo_9x39", "ammo_762x51_nato", "ammo_545x39_7n40", "ammo_762x39_bp", "ammo_556x45_nato" },
        stims = { "stim_propital", "stim_zagustin", "stim_sj6", "stim_etg_change" },
        asiaBlueprints = { "cn_qbz191", "vn_stv380" },
        asiaAmmos = { "ammo_58x42", "ammo_762x39" },
    },
    trader_krasnoyarsk = {
        blueprints = { "fn_m240b", "ak50_m21_rifle" },
        ammos = { "ammo_762x51_nato", "ammo_50_bmg_m21", "ammo_556x45_nato", "ammo_9x39" },
        stims = { "stim_propital", "stim_zagustin", "stim_sj6", "stim_etg_change" },
        asiaBlueprints = { "cn_qbu88" },
        asiaAmmos = { "ammo_58x42" },
    },
    trader_irkutsk = {
        blueprints = { "barrett_m82a1" },
        ammos = { "ammo_50_bmg_m21", "ammo_762x51_nato", "ammo_40x46_he", "ammo_9x39", "ammo_127x55_ps12b" },
        stims = { "stim_propital", "stim_zagustin", "stim_sj6", "stim_etg_change" },
        asiaBlueprints = { "cn_qjb95", "vn_sbt12m7" },
        asiaAmmos = { "ammo_58x42", "ammo_127x108" },
    },
}

-- Vanilla surplus/buckshot ammo IDs used by dual-ammo weapons in nato_us_arsenal & ru_civilian_arsenal
local ALT_AMMO_IDS = {
    shotgun_ammo = true,
    ak74_ammo = true,
    tt_ammo = true,
    mosin_ammo = true,
}

-- Updated tooltips for items whose AP cost or buff stat changed
CONFIG.locUpdates = {
    en = {
        ["kbp_vsk94.description"] = "Suppressed 9x39mm marksman rifle. Fires economical 1-AP armor-piercing precision shots out to range 6 without triggering counterattacks.",
        ["mossberg_590a1.description"] = "Rugged US military pump-action 12-gauge shotgun (2 AP). Switch in inventory between armor-piercing 12G Rifled Slugs (range 4) and 12G Buckshot cone blasts (range 2).",
        ["saiga_9_carbine.description"] = "Civilian semi-automatic 9x19mm carbine built on the PP-19-01 Vityaz. Fires silent 3-round bursts for 2 AP out to range 4; switchable between 9x19 AP and 9mm surplus.",
        ["stm_9_gen2.description"] = "Soyuz-TM CNC billet 9x19mm competition carbine. Fires accurate 3-round bursts for 2 AP without counterattack; switchable between 9x19 AP and 9mm surplus.",
        ["molot_vpo_215.description"] = "Lightweight Russian .366 TKM bolt-action hunting rifle. Fires economical 1-AP armor-piercing shots out to range 5; switchable to standard hunting slugs.",
        ["scar_h_rifle.description"] = "Heavy 7.62x51mm NATO battle rifle. Fires hard-hitting 2-round armor-piercing bursts out to range 6 for 2 AP.",
        ["m24_sws.description"] = "US Army bolt-action 7.62x51mm Sniper Weapon System. Delivers high-crit armor-piercing shots out to range 7 for 2 AP.",
        ["orsis_t5000m.description"] = "Moscow CNC chassis precision bolt-action sniper rifle. Strikes out to range 8 for 2 AP with 40% critical hit chance and heavy armor penetration; switchable to 7.62x54R.",
        ["lobaev_dvl10.description"] = "Suppressed Lobaev Arms DVL-10 M2 precision sniper rifle. Strikes silently out to range 8 for 2 AP with 45% crit chance; switchable to 7.62x54R.",
        ["stim_sj6.description"] = "Blue performance combat stimulator. Restores 150 Energy and grants +1 starting AP, +1 AP/round, +2 combat move speed, +50 Max Energy, +4 walk speed, and +15% vehicle speed for 12 hours.",
        ["diseases.buff_stim_sj6.description"] = "+1 starting AP, +1 AP/round, +2 battle speed, +50 Max Energy, +4 walk speed, +15% travel speed.",
    },
    ru = {
        ["kbp_vsk94.description"] = "Бесшумная снайперская винтовка 9x39 мм. Одиночные бронебойные выстрелы за 1 ОД до 6 клеток без ответного огня.",
        ["mossberg_590a1.description"] = "Армейский помповый дробовик 12-го калибра (2 ОД). Переключение в инвентаре между бронебойной пулей 12к (дальность 4) и картечью.",
        ["saiga_9_carbine.description"] = "Гражданский карабин 9x19 мм на базе «Витязя». Бесшумные очереди по 3 патрона за 2 ОД; переключение 9x19 БП / патроны ТТ.",
        ["stm_9_gen2.description"] = "Спортивный карабин Союз-ТМ 9x19 мм. Точные тройки за 2 ОД без ответного огня; переключение 9x19 БП / патроны ТТ.",
        ["molot_vpo_215.description"] = "Лёгкий болтовой охотничий карабин .366 ТКМ. Экономичные бронебойные выстрелы за 1 ОД до 5 клеток; переключение на ружейные патроны.",
        ["scar_h_rifle.description"] = "Тяжёлая боевая винтовка НАТО 7,62x51 мм. Мощные бронебойные двойки до 6 клеток за 2 ОД.",
        ["m24_sws.description"] = "Снайперская винтовка армии США 7,62x51 мм. Бронебойные выстрелы до 7 клеток за 2 ОД с высоким шансом крита.",
        ["orsis_t5000m.description"] = "Высокоточная винтовка ОРСИС Т-5000М. Бьёт на 8 клеток за 2 ОД с 40% шансом крита; переключение M80A1 / 7,62x54R.",
        ["lobaev_dvl10.description"] = "Бесшумная тактическая винтовка ДВЛ-10 М2. Бьёт на 8 клеток за 2 ОД с 45% шансом крита; переключение M80A1 / 7,62x54R.",
        ["stim_sj6.description"] = "Синий боевой стимулятор. Восстанавливает 150 энергии и даёт +1 ОД в начале боя, +1 ОД/ход, +2 скорости в бою, +50 макс. энергии и +15% к скорости транспорта.",
        ["diseases.buff_stim_sj6.description"] = "+1 стартовое ОД, +1 ОД/ход, +2 скорости в бою, +50 макс. энергии, +4 пешком, +15% транспорта.",
    },
    vi = {
        ["kbp_vsk94.description"] = "Súng trường xạ thủ 9x39mm gắn giảm thanh. Bắn đơn xuyên giáp chính xác chỉ tốn 1 ĐHĐ tới tầm 6 mà không kích hoạt phản công.",
        ["mossberg_590a1.description"] = "Súng săn bơm 12-gauge bền bỉ của quân đội Mỹ (2 ĐHĐ). Đổi nhanh trong túi đồ giữa đạn xuyên giáp 12G Slug (tầm 4) và đạn hoa cải hình nón (tầm 2).",
        ["saiga_9_carbine.description"] = "Carbine bán tự động 9x19mm dựa trên PP-19-01 Vityaz. Bắn loạt 3 viên êm ái tốn 2 ĐHĐ tới tầm 4; chuyển đổi giữa đạn 9x19 AP và 9mm thường.",
        ["stm_9_gen2.description"] = "Carbine thể thao CNC 9x19mm Soyuz-TM. Bắn loạt 3 viên chính xác tốn 2 ĐHĐ không bị phản công; chuyển đổi giữa đạn 9x19 AP và 9mm thường.",
        ["molot_vpo_215.description"] = "Súng săn khóa nòng trượt .366 TKM nhẹ nhàng. Bắn phát đơn xuyên giáp tiết kiệm 1 ĐHĐ tới tầm 5; chuyển đổi sang đạn súng săn thường.",
        ["scar_h_rifle.description"] = "Súng trường chiến đấu hạng nặng 7.62x51mm NATO. Bắn loạt đúp 2 viên xuyên giáp cực mạnh tới tầm 6 với 2 ĐHĐ.",
        ["m24_sws.description"] = "Súng bắn tỉa khóa nòng trượt 7.62x51mm Quân đội Mỹ. Phát bắn xuyên giáp chí mạng cao tới tầm 7 với 2 ĐHĐ.",
        ["orsis_t5000m.description"] = "Súng bắn tỉa khung nhôm CNC ORSIS T-5000M. Bắn xa tới tầm 8 với 2 ĐHĐ, 40% chí mạng và xuyên giáp cực mạnh; đổi sang đạn 7.62x54R.",
        ["lobaev_dvl10.description"] = "Súng bắn tỉa giảm thanh Lobaev DVL-10 M2. Bắn êm ái tới tầm 8 với 2 ĐHĐ và 45% chí mạng; đổi sang đạn 7.62x54R.",
        ["stim_sj6.description"] = "Thuốc kích thích hiệu suất xanh dương. Hồi 150 Năng lượng và tăng +1 ĐHĐ khởi đầu, +1 ĐHĐ/lượt, +2 tốc độ trong trận, +50 Năng lượng tối đa, +4 đi bộ và +15% tốc độ xe trong 12 giờ.",
        ["diseases.buff_stim_sj6.description"] = "+1 ĐHĐ khởi đầu, +1 ĐHĐ/lượt, +2 tốc độ trận, +50 Năng lượng tối đa, +4 tốc độ đi bộ, +15% tốc độ di chuyển.",
    },
}

-- ============================================================================
-- Runtime Presence & Diagnostic State
-- ============================================================================
local STATE = {
    version = MOD_VERSION,
    build = CONFIG.build,
    presentWeapons = {},
    presentAmmos = {},
    presentStims = {},
    weaponRefs = {},
    battleRefs = {},
    retained = {},
    stats = {
        weaponsPatched = 0,
        battlePatched = 0,
        recipesPatched = 0,
        workbenchBlueprintsLocked = 0,
        benchLevelsScaled = 0,
        blueprintsInjected = 0,
        tradersCurated = 0,
        shopOffersScaled = 0,
        lootTablesTuned = 0,
        stimsPatched = 0,
        tagillaEventsGated = 0,
    },
}
_G.WastelandProgressionRebalance = STATE

local function seedPresenceFromLoadedMods()
    if type(ModAPI.hasMod) ~= "function" then
        return
    end
    for modId, grp in pairs(CONFIG.modItemGroups) do
        if ModAPI.hasMod(modId) then
            if grp.weapons then
                for i = 1, #grp.weapons do STATE.presentWeapons[grp.weapons[i]] = true end
            end
            if grp.ammos then
                for i = 1, #grp.ammos do STATE.presentAmmos[grp.ammos[i]] = true end
            end
            if grp.stims then
                for i = 1, #grp.stims do STATE.presentStims[grp.stims[i]] = true end
            end
        end
    end
end
seedPresenceFromLoadedMods()

local function isWeaponPresent(wId)
    seedPresenceFromLoadedMods()
    return STATE.presentWeapons[wId] == true
end

local function isAmmoPresent(aId)
    seedPresenceFromLoadedMods()
    return STATE.presentAmmos[aId] == true
end

local function isStimPresent(sId)
    seedPresenceFromLoadedMods()
    return STATE.presentStims[sId] == true
end

local function isVietnameseActive()
    local dvi = _G.DayRVietnamese
    if type(dvi) == "table" and type(dvi.isActive) == "function" then
        local okV, active = pcall(dvi.isActive)
        if okV then
            return active == true
        end
    end
    local m = _G.main
    if type(m) == "table" and type(m.setting) == "table" and type(m.setting.get) == "function" then
        local okL, lang = pcall(m.setting.get, m.setting, "language")
        if okL and type(lang) == "string" and lang ~= "" then
            return lang == "vi"
        end
    end
    local lang = (_G.main and _G.main.language) or (_G.main and _G.main.settings and _G.main.settings.language)
    if type(lang) == "string" then
        return string.sub(lang, 1, 2) == "vi"
    end
    if type(ModAPI.hasMod) == "function" and ModAPI.hasMod("vietnamese_translation") and dvi == nil then
        return true
    end
    return false
end

local function isHardcoreCalibersActive()
    if type(_G.RealisticCalibersHardcore) == "table" then
        return true
    end
    if type(ModAPI.hasMod) == "function" and ModAPI.hasMod("realistic_calibers_hardcore") then
        return true
    end
    return false
end

-- ============================================================================
-- Helper: Apply Battle Profile & Dual-Ammo Mode Preservation
-- ============================================================================
local function applyBattleSpecToEntry(bEntry, spec)
    if type(bEntry) ~= "table" or type(spec) ~= "table" then
        return
    end
    if spec.ap ~= nil then bEntry.ap = spec.ap end
    if spec.damage ~= nil then bEntry.damage = { spec.damage[1], spec.damage[2] } end
    if spec.range ~= nil then bEntry.range = spec.range end
    if spec.isArmorPiercing ~= nil then bEntry.isArmorPiercing = spec.isArmorPiercing end
    bEntry.damageArmorMult = spec.damageArmorMult
    if spec.attackChance ~= nil then bEntry.attackChance = spec.attackChance end
    if spec.isHalfDamage ~= nil then bEntry.isHalfDamage = spec.isHalfDamage end
    if spec.isTargetShotgun ~= nil then bEntry.isTargetShotgun = spec.isTargetShotgun end
    if spec.chanceCrit ~= nil then
        bEntry.chanceCrit = spec.chanceCrit
        bEntry.damageCrit = spec.damageCrit and { spec.damageCrit[1], spec.damageCrit[2] } or nil
    elseif spec.isTargetShotgun then
        bEntry.chanceCrit = nil
        bEntry.damageCrit = nil
    end
    if spec.bleed ~= nil then
        bEntry.effectList = { { id = "bleeding", chance = spec.bleed } }
    end
end

local function applyDamageAndApOnly(bEntry, spec)
    if type(bEntry) ~= "table" or type(spec) ~= "table" then
        return
    end
    if spec.ap ~= nil then bEntry.ap = spec.ap end
    if spec.damage ~= nil then bEntry.damage = { spec.damage[1], spec.damage[2] } end
    if spec.damageCrit ~= nil then bEntry.damageCrit = { spec.damageCrit[1], spec.damageCrit[2] } end
end

local function syncDualAmmoWeaponStats(wId)
    local wCfg = CONFIG.weapons[wId]
    if not wCfg or not wCfg.battle then
        return
    end
    local hcActive = isHardcoreCalibersActive()
    local liveItem = STATE.weaponRefs[wId]
    if type(_G.main) == "table" and type(_G.main.itemlist) == "table" and type(_G.main.itemlist.get) == "function" then
        local okI, gotI = pcall(_G.main.itemlist.get, _G.main.itemlist, wId)
        if okI and type(gotI) == "table" then
            liveItem = gotI
        end
    end
    local useAlt = false
    if not hcActive and type(liveItem) == "table" and type(liveItem.ammo) == "table" and ALT_AMMO_IDS[liveItem.ammo[1]] and wCfg.altBattle then
        useAlt = true
    end
    local targetSpec = useAlt and wCfg.altBattle or wCfg.battle
    local applier = hcActive and applyDamageAndApOnly or applyBattleSpecToEntry
    if STATE.battleRefs[wId] then
        applier(STATE.battleRefs[wId], targetSpec)
    end
    if type(_G.main) == "table" and type(_G.main.battle) == "table"
        and type(_G.main.battle.weapon) == "table" and type(_G.main.battle.weapon.get) == "function" then
        local okB, liveBattle = pcall(_G.main.battle.weapon.get, _G.main.battle.weapon, wId)
        if okB and type(liveBattle) == "table" then
            applier(liveBattle, targetSpec)
        end
    end
end

local function wrapDualAmmoAction(wId, itemTbl)
    if isHardcoreCalibersActive() then
        return
    end
    if type(itemTbl) ~= "table" or type(itemTbl.events) ~= "table" or type(itemTbl.events.use) ~= "table" then
        return
    end
    local curAction = itemTbl.events.use.action
    if type(curAction) ~= "function" or itemTbl.events.use._wprWrappedAction == curAction then
        return
    end
    local wrapped
    wrapped = function(...)
        local r1, r2 = curAction(...)
        syncDualAmmoWeaponStats(wId)
        wrapDualAmmoAction(wId, itemTbl)
        return r1, r2
    end
    itemTbl.events.use.action = wrapped
    itemTbl.events.use._wprWrappedAction = wrapped
end

-- ============================================================================
-- 1. Inventory Weapons, Ammo & Medicine Presence + Tier Metadata
-- ============================================================================
ModAPI.onModule("lib.items.obj_list.ammo", function(list)
    if type(list) ~= "table" then return list end
    for i = 1, #list do
        local entry = list[i]
        if type(entry) == "table" and entry.id and CONFIG.ammos[entry.id] then
            STATE.presentAmmos[entry.id] = true
        end
    end
    return list
end)

ModAPI.onModule("lib.items.obj_list.weapon", function(list)
    if type(list) ~= "table" then return list end
    local patched = 0
    for i = 1, #list do
        local entry = list[i]
        if type(entry) == "table" and entry.id then
            local wCfg = CONFIG.weapons[entry.id]
            if wCfg then
                STATE.presentWeapons[entry.id] = true
                STATE.weaponRefs[entry.id] = entry
                if wCfg.rank ~= nil then entry.rank = wCfg.rank end
                if wCfg.wLevel ~= nil then entry.level = { "weapon", wCfg.wLevel } end
                if wCfg.battle ~= nil then wrapDualAmmoAction(entry.id, entry) end
                patched = patched + 1
            elseif entry.id == "tagilla_sledgehammer" then
                entry.level = { "weapon", 55 }
                patched = patched + 1
            end
        end
    end
    STATE.stats.weaponsPatched = patched
    return list
end)

ModAPI.onModule("lib.items.obj_list.medicine", function(list)
    if type(list) ~= "table" then return list end
    for i = 1, #list do
        local entry = list[i]
        if type(entry) == "table" and entry.id and CONFIG.stims[entry.id] then
            STATE.presentStims[entry.id] = true
        end
    end
    return list
end)

ModAPI.onModule("lib.disease.obj_list.disease_list", function(list)
    if type(list) ~= "table" then return list end
    for i = 1, #list do
        local entry = list[i]
        if type(entry) == "table" and entry.id == "buff_stim_sj6" and type(entry.effect) == "table" then
            entry.effect.apStart = 1
            STATE.stats.stimsPatched = STATE.stats.stimsPatched + 1
        end
    end
    return list
end)

-- ============================================================================
-- 2. Battle Weapon Combat Balance
-- ============================================================================
ModAPI.onModule("lib.battle.obj_list.weapon_human_list", function(list)
    if type(list) ~= "table" then return list end
    local patched = 0
    for i = 1, #list do
        local entry = list[i]
        if type(entry) == "table" and entry.id then
            local wCfg = CONFIG.weapons[entry.id]
            if wCfg and wCfg.battle ~= nil then
                STATE.battleRefs[entry.id] = entry
                local wRef = STATE.weaponRefs[entry.id]
                local useAlt = type(wRef) == "table" and type(wRef.ammo) == "table"
                    and ALT_AMMO_IDS[wRef.ammo[1]] and wCfg.altBattle ~= nil
                applyBattleSpecToEntry(entry, useAlt and wCfg.altBattle or wCfg.battle)
                patched = patched + 1
            elseif entry.id == "tagilla_sledgehammer" then
                entry.damage = { 200, 265 }
                patched = patched + 1
            end
        end
    end
    STATE.stats.battlePatched = patched
    return list
end)

-- ============================================================================
-- 3. Crafting Recipes + Workbench Blueprint Locks + Vanilla -35% Grind Reduction
-- ============================================================================
ModAPI.onModule("lib.recipe.obj_list.recipe_list", function(list)
    if type(list) ~= "table" then return list end
    local patched = 0
    for i = 1, #list do
        local rec = list[i]
        if type(rec) == "table" and rec.id and type(rec.craft) == "table" then
            local wCfg = CONFIG.weapons[rec.id]
            if wCfg then
                STATE.presentWeapons[rec.id] = true
                if wCfg.need ~= nil then
                    rec.craft.need = cloneArray2D(wCfg.need)
                    rec.craft.spendTime = wCfg.spendTime
                    rec.craft.exp = wCfg.exp
                end
                patched = patched + 1
            end
        end
    end
    STATE.stats.recipesPatched = patched
    return list
end)

local function scaleVanillaBenchLevels(bench, mult)
    if type(bench) ~= "table" or bench._wprUpgradeScaled or type(bench.levelList) ~= "table" then
        return 0
    end
    bench._wprUpgradeScaled = true
    local scaledCount = 0
    for i = 1, #bench.levelList do
        local lvl = bench.levelList[i]
        if type(lvl) == "table" then
            local changed = false
            if type(lvl.duration) == "number" and lvl.duration > 0 then
                lvl.duration = max(60, roundInt((lvl.duration * mult) / 60) * 60)
                changed = true
            end
            if type(lvl.eventForInstantUpgrade) == "table" and type(lvl.eventForInstantUpgrade.needEventCurrency) == "table" then
                local curList = lvl.eventForInstantUpgrade.needEventCurrency
                for j = 1, #curList do
                    local row = curList[j]
                    if type(row) == "table" and type(row[2]) == "number" and row[2] > 25 then
                        row[2] = max(25, roundInt((row[2] * mult) / 25) * 25)
                        changed = true
                    end
                end
            end
            if type(lvl.eventForUpgrade) == "table" and type(lvl.eventForUpgrade.need) == "table" then
                local needList = lvl.eventForUpgrade.need
                for j = 1, #needList do
                    local row = needList[j]
                    if type(row) == "table" and row[3] == true and type(row[2]) == "number" and row[2] >= 2 then
                        row[2] = max(1, roundInt(row[2] * mult))
                        changed = true
                    end
                end
            end
            if changed then
                scaledCount = scaledCount + 1
            end
        end
    end
    return scaledCount
end

local function scaleForCustomBench(origLvl)
    local n = tonumber(origLvl) or 1
    return max(1, min(10, math.ceil(n / 2)))
end

local function sortRecipesAsc(recipeList)
    if type(recipeList) ~= "table" or #recipeList <= 1 then return end
    table.sort(recipeList, function(a, b)
        local la = tonumber(type(a) == "table" and a.benchLevel) or 1
        local lb = tonumber(type(b) == "table" and b.benchLevel) or 1
        if la ~= lb then return la < lb end
        return tostring(type(a) == "table" and a.id or "") < tostring(type(b) == "table" and b.id or "")
    end)
end

ModAPI.onModule("lib.camp.obj_list.camp_bench_list", function(list)
    if type(list) ~= "table" then return list end
    local lockedWeapons = 0
    local scaledLevels = 0

    for i = 1, #list do
        local bench = list[i]
        if type(bench) == "table" then
            if bench.id == "workbench" then
                scaledLevels = scaledLevels + scaleVanillaBenchLevels(bench, CONFIG.benchUpgradeScale)
                if type(bench.recipeList) == "table" then
                    for j = 1, #bench.recipeList do
                        local entry = bench.recipeList[j]
                        if type(entry) == "table" and entry.id then
                            local wCfg = CONFIG.weapons[entry.id]
                            if wCfg then
                                STATE.presentWeapons[entry.id] = true
                                entry.benchLevel = wCfg.wb
                                entry.isNeedUnlock = true
                                entry.isBuyBaseNpc = true
                                lockedWeapons = lockedWeapons + 1
                            elseif CONFIG.ammoUnlocks[entry.id] then
                                entry.benchLevel = CONFIG.ammoUnlocks[entry.id]
                                entry.isNeedUnlock = nil
                                entry.isBuyBaseNpc = nil
                            end
                        end
                    end
                end
            elseif bench.id == "firearms_bench" then
                if type(bench.recipeList) == "table" then
                    for j = 1, #bench.recipeList do
                        local entry = bench.recipeList[j]
                        if type(entry) == "table" and entry.id then
                            local wCfg = CONFIG.weapons[entry.id]
                            if wCfg then
                                STATE.presentWeapons[entry.id] = true
                                entry.benchLevel = scaleForCustomBench(wCfg.wb)
                                entry.isNeedUnlock = true
                                entry.isBuyBaseNpc = true
                                entry._fwFallback = nil
                                lockedWeapons = lockedWeapons + 1
                            end
                        end
                    end
                    sortRecipesAsc(bench.recipeList)
                end
            elseif bench.id == "ammo_bench" then
                if type(bench.recipeList) == "table" then
                    for j = 1, #bench.recipeList do
                        local entry = bench.recipeList[j]
                        if type(entry) == "table" and entry.id and CONFIG.ammoUnlocks[entry.id] then
                            entry.benchLevel = scaleForCustomBench(CONFIG.ammoUnlocks[entry.id])
                            entry.isNeedUnlock = nil
                            entry.isBuyBaseNpc = nil
                            entry._fwFallback = nil
                        end
                    end
                    sortRecipesAsc(bench.recipeList)
                end
            elseif bench.id == "laboratory_bench" then
                scaledLevels = scaledLevels + scaleVanillaBenchLevels(bench, CONFIG.benchUpgradeScale)
                if type(bench.recipeList) == "table" then
                    for j = 1, #bench.recipeList do
                        local entry = bench.recipeList[j]
                        if type(entry) == "table" and entry.id and CONFIG.stims[entry.id] then
                            local sCfg = CONFIG.stims[entry.id]
                            STATE.presentStims[entry.id] = true
                            entry.benchLevel = sCfg.labLevel
                            entry.duration = sCfg.labDuration
                        end
                    end
                end
            end
        end
    end

    STATE.stats.workbenchBlueprintsLocked = lockedWeapons
    STATE.stats.benchLevelsScaled = scaledLevels
    return list
end)

-- ============================================================================
-- 4. Settlement Repair Worth, Trader Blueprints (recipe_*) & Regional Stock
-- ============================================================================
ModAPI.onModule("lib.base_npc.obj_list.product_repair_list", function(list)
    if type(list) ~= "table" then return list end
    for i = 1, #list do
        local entry = list[i]
        if type(entry) == "table" and entry.id and CONFIG.weapons[entry.id] then
            entry.itemWorth = CONFIG.weapons[entry.id].directWorth
        end
    end
    return list
end)

ModAPI.onModule("lib.base_npc.obj_list.product_buy_list", function(list)
    if type(list) ~= "table" then return list end
    local byId = {}
    for i = 1, #list do
        local entry = list[i]
        if type(entry) == "table" and entry.id then
            byId[entry.id] = entry
            if CONFIG.weapons[entry.id] then
                STATE.presentWeapons[entry.id] = true
            elseif CONFIG.ammos[entry.id] then
                STATE.presentAmmos[entry.id] = true
            elseif CONFIG.stims[entry.id] then
                STATE.presentStims[entry.id] = true
            end
        end
    end

    local bpCount = 0
    for wId, wCfg in pairs(CONFIG.weapons) do
        if isWeaponPresent(wId) then
            local direct = byId[wId]
            if direct then
                direct.itemWorth = wCfg.directWorth
                direct.reputationLevel = wCfg.rep
                direct.traderBuyMult = 2
            end
            local bpId = "recipe_" .. wId
            local bpEntry = byId[bpId]
            if bpEntry then
                bpEntry.item = { wId, 1 }
                bpEntry.recipe = { wId }
                bpEntry.quantity = 1
                bpEntry.itemWorth = wCfg.bpWorth
                bpEntry.reputationLevel = wCfg.rep
                bpEntry.traderBuyMult = 2
            else
                bpEntry = {
                    id = bpId,
                    item = { wId, 1 },
                    recipe = { wId },
                    quantity = 1,
                    itemWorth = wCfg.bpWorth,
                    reputationLevel = wCfg.rep,
                    traderBuyMult = 2,
                }
                list[#list + 1] = bpEntry
                byId[bpId] = bpEntry
            end
            bpCount = bpCount + 1
        end
    end

    for aId, aCfg in pairs(CONFIG.ammos) do
        local entry = byId[aId]
        if entry then
            entry.itemWorth = aCfg.worth
            entry.quantity = aCfg.traderQty
            entry.reputationLevel = aCfg.rep or 1
            entry.traderBuyMult = 3
        end
    end

    for sId, sCfg in pairs(CONFIG.stims) do
        local entry = byId[sId]
        if entry then
            entry.itemWorth = sCfg.worth
            entry.quantity = sCfg.traderQty
            entry.reputationLevel = sCfg.rep
            entry.traderBuyMult = 2
        end
    end

    STATE.stats.blueprintsInjected = bpCount
    return list
end)

local MANAGED_BLUEPRINT_IDS = {}
for wId, _ in pairs(CONFIG.weapons) do
    MANAGED_BLUEPRINT_IDS["recipe_" .. wId] = wId
end

local function isStarterBannedAtOlonec(pid)
    if type(pid) ~= "string" then
        return false
    end
    if CONFIG.weapons[pid] or CONFIG.ammos[pid] or CONFIG.stims[pid] or MANAGED_BLUEPRINT_IDS[pid] then
        return true
    end
    if string.find(pid, "^ammo_") or string.find(pid, "^recipe_") or string.find(pid, "^stim_") then
        return true
    end
    return false
end

local function isAmmoAllowedByDynamicCalibers(aId)
    local rc = _G.RealisticCalibers
    if type(rc) == "table" and type(rc.isCaliberHidden) == "function" then
        local okH, hidden = pcall(rc.isCaliberHidden, aId)
        if okH and hidden == true then
            return false
        end
    end
    local hc = _G.RealisticCalibersHardcore
    if type(hc) == "table" and type(hc.isAmmoHidden) == "function" then
        local okH, hidden = pcall(hc.isAmmoHidden, aId)
        if okH and hidden == true then
            return false
        end
    end
    return true
end

local function curateTraderList(list)
    if type(list) ~= "table" then return list end
    STATE.retained.traderList = list
    local curated = 0

    -- Pass 1: Detect installed items from prior trader injections and strip flat global modded stock
    -- NOTE: Always preserve Asian expansion hubs (trader_asia_*) untouched!
    for i = 1, #list do
        local trader = list[i]
        if type(trader) == "table" and type(trader.productList) == "table" then
            local isOlonec = (trader.id == "trader_olonec")
            local isAsiaHub = (type(trader.id) == "string" and string.sub(trader.id, 1, 12) == "trader_asia_")
            local cleaned = {}
            local seen = {}
            for j = 1, #trader.productList do
                local pid = trader.productList[j]
                if CONFIG.weapons[pid] then
                    STATE.presentWeapons[pid] = true
                    if isAsiaHub then cleaned[#cleaned + 1] = pid; seen[pid] = true end
                elseif CONFIG.ammos[pid] then
                    STATE.presentAmmos[pid] = true
                    if isAsiaHub then cleaned[#cleaned + 1] = pid; seen[pid] = true end
                elseif CONFIG.stims[pid] then
                    STATE.presentStims[pid] = true
                    if isAsiaHub then cleaned[#cleaned + 1] = pid; seen[pid] = true end
                elseif MANAGED_BLUEPRINT_IDS[pid] then
                    STATE.presentWeapons[MANAGED_BLUEPRINT_IDS[pid]] = true
                    if isAsiaHub then cleaned[#cleaned + 1] = pid; seen[pid] = true end
                elseif isOlonec and isStarterBannedAtOlonec(pid) then
                    -- Keep starter Fishing Village clean of modded ammo/blueprints/stims
                elseif type(pid) == "string" and not seen[pid] then
                    cleaned[#cleaned + 1] = pid
                    seen[pid] = true
                end
            end
            if not isAsiaHub then
                trader.productList = cleaned
            end
        end
    end

    local asiaActive = (type(ModAPI.hasMod) == "function" and ModAPI.hasMod("asia_world_expansion")) or false

    -- Pass 2: Stock curated regional blueprints, calibers, and combat stims per settlement
    for i = 1, #list do
        local trader = list[i]
        if type(trader) == "table" and type(trader.productList) == "table" then
            local plan = CONFIG.traderStock[trader.id]
            if plan then
                local has = {}
                for j = 1, #trader.productList do
                    has[trader.productList[j]] = true
                end
                local function addProduct(pid)
                    if not has[pid] then
                        trader.productList[#trader.productList + 1] = pid
                        has[pid] = true
                    end
                end
                for j = 1, #plan.blueprints do
                    local wId = plan.blueprints[j]
                    if isWeaponPresent(wId) then
                        addProduct("recipe_" .. wId)
                    end
                end
                for j = 1, #plan.ammos do
                    local aId = plan.ammos[j]
                    if isAmmoPresent(aId) and isAmmoAllowedByDynamicCalibers(aId) then
                        addProduct(aId)
                    end
                end
                for j = 1, #plan.stims do
                    local sId = plan.stims[j]
                    if isStimPresent(sId) then
                        addProduct(sId)
                    end
                end
                if not asiaActive then
                    if type(plan.asiaBlueprints) == "table" then
                        for j = 1, #plan.asiaBlueprints do
                            local wId = plan.asiaBlueprints[j]
                            if isWeaponPresent(wId) then
                                addProduct("recipe_" .. wId)
                            end
                        end
                    end
                    if type(plan.asiaAmmos) == "table" then
                        for j = 1, #plan.asiaAmmos do
                            local aId = plan.asiaAmmos[j]
                            if isAmmoPresent(aId) and isAmmoAllowedByDynamicCalibers(aId) then
                                addProduct(aId)
                            end
                        end
                    end
                end
                curated = curated + 1
            end
            -- Mirror curated productList to live instantiated trader object if game is already booted
            if type(_G.main) == "table" and type(_G.main.baseNpc) == "table"
                and type(_G.main.baseNpc.trader) == "table" and type(_G.main.baseNpc.trader.get) == "function" then
                local okT, liveTr = pcall(_G.main.baseNpc.trader.get, _G.main.baseNpc.trader, trader.id)
                if okT and type(liveTr) == "table" then
                    liveTr.productList = trader.productList
                end
            end
        end
    end

    STATE.stats.tradersCurated = curated
    return list
end

ModAPI.onModule("lib.base_npc.obj_list.trader_list", function(list)
    return curateTraderList(list)
end)

ModAPI.onModule("lib.base_npc.method.trader_method", function(tm)
    if type(tm) == "table" and not tm._wprTraderMethodWrapped then
        tm._wprTraderMethodWrapped = true
        for _, fnName in ipairs({ "getProductDataList", "getProductObjList", "reset" }) do
            if type(tm[fnName]) == "function" then
                local origFn = tm[fnName]
                tm[fnName] = function(selfObj, ...)
                    if STATE.retained.traderList then
                        curateTraderList(STATE.retained.traderList)
                    end
                    return origFn(selfObj, ...)
                end
            end
        end
    end
    return tm
end)

-- ============================================================================
-- 5. Caps Shop Price Scaling & Sort Weights
-- ============================================================================
local function scaleShopList(list)
    if type(list) ~= "table" then return list end
    STATE.retained.shopList = list
    local scaled = 0
    for i = 1, #list do
        local offer = list[i]
        if type(offer) == "table" and offer.id then
            local itemId = (type(offer.item) == "table" and offer.item[1]) or offer.id
            local wCfg = CONFIG.weapons[offer.id] or CONFIG.weapons[itemId]
            local aCfg = CONFIG.ammos[offer.id] or CONFIG.ammos[itemId]
            local sCfg = CONFIG.stims[offer.id] or CONFIG.stims[itemId]
            if wCfg then
                offer.needCaps = wCfg.caps
                scaled = scaled + 1
            elseif aCfg then
                offer.needCaps = aCfg.caps
                scaled = scaled + 1
            elseif sCfg then
                offer.needCaps = sCfg.caps
                scaled = scaled + 1
            end
        end
    end
    STATE.stats.shopOffersScaled = scaled
    return list
end

ModAPI.onModule("lib.shop.obj_list.shop_list", function(list)
    return scaleShopList(list)
end)

ModAPI.onModule("lib.config.shop_config", function(cfg)
    if type(cfg) == "table" and type(cfg.shopObjectWeight) == "table" then
        for wId, wCfg in pairs(CONFIG.weapons) do
            if cfg.shopObjectWeight[wId] ~= nil then
                cfg.shopObjectWeight[wId] = wCfg.shopWeight
            end
        end
    end
    return cfg
end)

-- ============================================================================
-- 6. World Scavenge & Lootbox Drop Moderation (Prevents Early-Town Ammo Flood)
-- ============================================================================
ModAPI.onModule("lib.loot.obj_list.miniloc_loot_list", function(list)
    if type(list) ~= "table" then return list end
    local tuned = 0
    for i = 1, #list do
        local loc = list[i]
        if type(loc) == "table" and type(loc.itemList) == "table" then
            for j = 1, #loc.itemList do
                local slot = loc.itemList[j]
                if type(slot) == "table" then
                    for k = 1, #slot do
                        local drop = slot[k]
                        if type(drop) == "table" and drop.id then
                            local aCfg = CONFIG.ammos[drop.id]
                            local sCfg = CONFIG.stims[drop.id]
                            if aCfg then
                                if type(drop.chance) == "number" and drop.chance > aCfg.lootChance then
                                    drop.chance = aCfg.lootChance
                                end
                                drop.quantity = { aCfg.lootQty[1], aCfg.lootQty[2] }
                                tuned = tuned + 1
                            elseif sCfg then
                                if type(drop.chance) == "number" and drop.chance > sCfg.lootChance then
                                    drop.chance = sCfg.lootChance
                                end
                                tuned = tuned + 1
                            end
                        end
                    end
                end
            end
        end
    end
    STATE.stats.lootTablesTuned = tuned
    return list
end)

ModAPI.onModule("lib.lootbox.obj_list.lootbox_list", function(list)
    if type(list) ~= "table" then return list end
    for i = 1, #list do
        local box = list[i]
        if type(box) == "table" and type(box.itemList) == "table" then
            for j = 1, #box.itemList do
                local drop = box.itemList[j]
                if type(drop) == "table" and drop.id and CONFIG.ammos[drop.id] then
                    local aCfg = CONFIG.ammos[drop.id]
                    if drop.mass ~= nil or type(drop.quantity) == "number" then
                        drop.quantity = min(tonumber(drop.quantity) or aCfg.boxQty, aCfg.boxQty)
                        drop.mass = min(tonumber(drop.mass) or aCfg.boxMass, aCfg.boxMass)
                    else
                        if type(drop.chance) == "number" and drop.chance > aCfg.lootChance then
                            drop.chance = aCfg.lootChance
                        end
                        drop.quantity = { aCfg.lootQty[1], aCfg.lootQty[2] }
                    end
                end
            end
        end
    end
    return list
end)

-- ============================================================================
-- 7. Factory Boss Tagilla Encounter & Loot Gating
-- ============================================================================
ModAPI.onModule("lib.battle.obj_list.unit_bandit_list", function(list)
    if type(list) ~= "table" then return list end
    for i = 1, #list do
        local unit = list[i]
        if type(unit) == "table" and unit.id == "tagilla_boss_saiga" and type(unit.loot) == "table" then
            local newLoot = {}
            for j = 1, #unit.loot do
                local row = unit.loot[j]
                if type(row) == "table" and row[1] == "saiga" then
                    newLoot[#newLoot + 1] = { "toz", 1 }
                    newLoot[#newLoot + 1] = { "weapons_parts", 2 }
                else
                    newLoot[#newLoot + 1] = row
                end
            end
            unit.loot = newLoot
        end
    end
    return list
end)

ModAPI.onModule("lib.random_event.obj_list.random_event_list", function(list)
    if type(list) ~= "table" then return list end
    local targets = {
        miniloc_battle_factory_bandit = true,
        miniloc_battle_factory_insect = true,
        miniloc_battle_zavod_bandit = true,
        miniloc_battle_zavod_insect = true,
    }
    local gated = 0
    for i = 1, #list do
        local ev = list[i]
        if type(ev) == "table" and ev.id and targets[ev.id]
            and type(ev.episodeTable) == "table" and type(ev.choiceTable) == "table" then
            local tagillaEpisodes = {}
            for epIdx = 1, #ev.episodeTable do
                local ep = ev.episodeTable[epIdx]
                if type(ep) == "table" and type(ep.textId) == "table" and ep.textId[2] == "tagilla_factory_ambush" then
                    tagillaEpisodes[epIdx] = true
                end
            end
            -- Strip Tagilla from normal scavenging ambush roll (choiceTable[1].goToEpisode)
            local ch1 = ev.choiceTable[1]
            if type(ch1) == "table" and type(ch1.goToEpisode) == "table" then
                local filtered = {}
                for j = 1, #ch1.goToEpisode do
                    local dst = ch1.goToEpisode[j]
                    if not tagillaEpisodes[dst] then
                        filtered[#filtered + 1] = dst
                    end
                end
                ch1.goToEpisode = filtered
            end
            -- Gate the explicit "Raid Tagilla's Workshop" button to Level 45+ with native level badge
            for chIdx = 1, #ev.choiceTable do
                local ch = ev.choiceTable[chIdx]
                if type(ch) == "table" and type(ch.textId) == "table" and ch.textId[2] == "tagilla_factory_ambush" then
                    ch.needLevel = { CONFIG.tagillaMinLevel }
                    ch.recommendLevel = CONFIG.tagillaMinLevel
                    ch.isAlwaysVisible = true
                    gated = gated + 1
                end
            end
        end
    end
    STATE.stats.tagillaEventsGated = gated
    return list
end)

-- ============================================================================
-- 8. Localization Override Synchronization (EN / RU / VI) + Post-Boot Sync
-- ============================================================================
local function overwriteLocPairs(tbl, flatMap)
    if type(tbl) ~= "table" or type(flatMap) ~= "table" then
        return tbl
    end
    local seen = {}
    for i = 1, #tbl do
        local pair = tbl[i]
        if type(pair) == "table" and type(pair[1]) == "string" and flatMap[pair[1]] ~= nil then
            pair[2] = flatMap[pair[1]]
            seen[pair[1]] = true
        end
    end
    for k, v in pairs(flatMap) do
        if not seen[k] then
            tbl[#tbl + 1] = { k, v }
        end
    end
    return tbl
end

for _, code in ipairs({ "en", "en_v2" }) do
    ModAPI.onModule("lib.localization." .. code, function(tbl)
        local legacyViOverlay = (type(ModAPI.hasMod) == "function" and ModAPI.hasMod("vietnamese_translation") and _G.DayRVietnamese == nil)
        return overwriteLocPairs(tbl, legacyViOverlay and CONFIG.locUpdates.vi or CONFIG.locUpdates.en)
    end)
end

ModAPI.onModule("lib.localization.ru_v2", function(tbl)
    return overwriteLocPairs(tbl, CONFIG.locUpdates.ru)
end)

local function applyStringsMapToGlobal(gs, flatMap)
    if type(gs) ~= "table" or type(flatMap) ~= "table" then
        return
    end
    for fullKey, val in pairs(flatMap) do
        local dKey = string.match(fullKey, "^diseases%.([%w_]+)%.description$")
        if dKey then
            if type(gs.diseases) == "table" and type(gs.diseases[dKey]) == "table" then
                gs.diseases[dKey].description = val
            end
        else
            local itemId = string.match(fullKey, "^([%w_]+)%.description$")
            if itemId and type(gs[itemId]) == "table" then
                gs[itemId].description = val
            end
        end
    end
end

local function syncActiveStringsOnGlobal()
    local isRu = false
    if type(_G.main) == "table" and type(_G.main.setting) == "table" and type(_G.main.setting.get) == "function" then
        local okL, sLang = pcall(_G.main.setting.get, _G.main.setting, "language")
        if okL and type(sLang) == "string" and string.find(string.lower(sLang), "^ru") then
            isRu = true
        end
    end
    if not isRu and type(_G.main) == "table" and type(_G.main.language) == "table" then
        local lang = _G.main.language.lang or _G.main.language.currentLang or _G.main.language.id
        if type(lang) == "string" and string.find(string.lower(lang), "^ru") then
            isRu = true
        end
    end
    local activeLoc = isVietnameseActive() and CONFIG.locUpdates.vi or (isRu and CONFIG.locUpdates.ru or CONFIG.locUpdates.en)
    if type(_G.strings) == "table" then
        applyStringsMapToGlobal(_G.strings, activeLoc)
    end
end

if type(ModAPI.wrapMethod) == "function" then
    ModAPI.wrapMethod("lib.language_strings.language_master", "load", function(origLoad, self, ...)
        local res = origLoad(self, ...)
        syncActiveStringsOnGlobal()
        return res
    end)
end

local function reapplyEconomyCuration()
    if STATE.retained.traderList then
        curateTraderList(STATE.retained.traderList)
        if type(_G.__dayr_workbench_perf_v1) == "table"
           and type(_G.__dayr_workbench_perf_v1.invalidateBlueprintCache) == "function" then
            _G.__dayr_workbench_perf_v1.invalidateBlueprintCache()
        end
    end
    if STATE.retained.shopList then
        scaleShopList(STATE.retained.shopList)
    end
end
STATE.refresh = reapplyEconomyCuration

local function hookDynamicCaliberMods()
    local rc = _G.RealisticCalibers
    if type(rc) == "table" and type(rc.refresh) == "function" and not rc._wprRefreshWrapped then
        rc._wprRefreshWrapped = true
        local origRcRefresh = rc.refresh
        rc.refresh = function(...)
            local r = origRcRefresh(...)
            reapplyEconomyCuration()
            return r
        end
    end
    local hc = _G.RealisticCalibersHardcore
    if type(hc) == "table" then
        if type(hc.refresh) == "function" and not hc._wprRefreshWrapped then
            hc._wprRefreshWrapped = true
            local origHcRefresh = hc.refresh
            hc.refresh = function(...)
                local r = origHcRefresh(...)
                reapplyEconomyCuration()
                return r
            end
        end
        if type(hc.switchWeaponAmmo) == "function" and not hc._wprSwitchWrapped then
            hc._wprSwitchWrapped = true
            local origHcSwitch = hc.switchWeaponAmmo
            hc.switchWeaponAmmo = function(...)
                local r = origHcSwitch(...)
                reapplyEconomyCuration()
                return r
            end
        end
    end
end

if type(ModAPI.wrapClassMethod) == "function" then
    ModAPI.wrapClassMethod("item", "initAll", function(origFn, selfObj, ...)
        local r1, r2, r3 = origFn(selfObj, ...)
        hookDynamicCaliberMods()
        reapplyEconomyCuration()
        return r1, r2, r3
    end)
end

if ModAPI.events and type(ModAPI.events.on) == "function" then
    ModAPI.events.on("game:load:post", function()
        hookDynamicCaliberMods()
        reapplyEconomyCuration()
        syncActiveStringsOnGlobal()
    end)
end

local function extractCurationItemId(a, b)
    if type(b) == "string" then return b end
    if type(b) == "table" and type(b.id) == "string" then return b.id end
    if type(a) == "string" then return a end
    if type(a) == "table" and type(a.id) == "string" then return a.id end
    return nil
end

local function wrapInventoryForCuration(inv)
    if type(inv) ~= "table" then return end
    for _, fn in ipairs({ "add", "putItemTo", "addItemInfo" }) do
        if type(inv[fn]) == "function" and not inv["_wprInv_" .. fn] then
            inv["_wprInv_" .. fn] = true
            local orig = inv[fn]
            inv[fn] = function(a, b, ...)
                local r1, r2, r3 = orig(a, b, ...)
                local itemId = extractCurationItemId(a, b)
                if itemId == nil or CONFIG.weapons[itemId] ~= nil then
                    reapplyEconomyCuration()
                end
                return r1, r2, r3
            end
        end
    end
end

ModAPI.onModule("lib.inventory", function(invMod)
    wrapInventoryForCuration(invMod)
    if type(_G.main) == "table" and type(_G.main.inventory) == "table" then
        wrapInventoryForCuration(_G.main.inventory)
    end
    return invMod
end)

ModAPI.onGameBoot(function()
    syncActiveStringsOnGlobal()
    hookDynamicCaliberMods()
    if type(_G.main) == "table" and type(_G.main.inventory) == "table" then
        wrapInventoryForCuration(_G.main.inventory)
    end
    reapplyEconomyCuration()

    -- Re-sync all modded firearms & dual-ammo mode wrappers after companion mods finish their boot hooks
    for wId, wCfg in pairs(CONFIG.weapons) do
        if isWeaponPresent(wId) then
            syncDualAmmoWeaponStats(wId)
            if type(_G.main) == "table" and type(_G.main.itemlist) == "table" and type(_G.main.itemlist.get) == "function" then
                local okI, liveItem = pcall(_G.main.itemlist.get, _G.main.itemlist, wId)
                if okI and type(liveItem) == "table" then
                    if wCfg.rank ~= nil then liveItem.rank = wCfg.rank end
                    if wCfg.wLevel ~= nil then liveItem.level = { "weapon", wCfg.wLevel } end
                    if wCfg.battle ~= nil then wrapDualAmmoAction(wId, liveItem) end
                end
            end
        end
    end

    if timer and type(timer.performWithDelay) == "function" then
        timer.performWithDelay(240, function()
            hookDynamicCaliberMods()
            reapplyEconomyCuration()
            syncActiveStringsOnGlobal()
        end)
        timer.performWithDelay(700, function()
            hookDynamicCaliberMods()
            reapplyEconomyCuration()
            syncActiveStringsOnGlobal()
        end)
    end

    logInfo(string.format(
        "ready (weapons=%d, blueprints=%d, traders=%d, benchLevelsScaled=%d, shop=%d, tagilla=%d)",
        STATE.stats.weaponsPatched,
        STATE.stats.blueprintsInjected,
        STATE.stats.tradersCurated,
        STATE.stats.benchLevelsScaled,
        STATE.stats.shopOffersScaled,
        STATE.stats.tagillaEventsGated
    ))
end)
