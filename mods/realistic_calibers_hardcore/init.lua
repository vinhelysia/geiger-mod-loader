-- =============================================================================
-- Realistic Calibers: Hardcore Ammo Tiers & Ballistics (`realistic_calibers_hardcore` v1.1.0)
-- Add-on for `realistic_calibers` (>= 1.1.0) on 1.920.1.2+ (Windows PC & Geiger Offline, ModLoader v4.0, Lua 5.1)
-- Author: VinhElysia
-- =============================================================================

local ModAPI = (...) or _G.ModAPI
if not ModAPI then
    return
end

local unpack = table.unpack or unpack
local floor = math.floor
local max = math.max
local min = math.min

local MOD_ID = "realistic_calibers_hardcore"
local MOD_VERSION = "1.1.0"

-- =============================================================================
-- 1. REAL-WORLD & EFT-VERIFIED TIERED AMMUNITION DEFINITIONS (53 New Cartridges)
-- =============================================================================
-- Strict Historical & Physical Rule:
--   * Zero fictional High-Tier AP for .22 LR, 7.62x38R Nagant, 7.63x25 Mauser, .32 ACP,
--     .357 Magnum, .50 AE, 10.75x58R Berdan, or 4.73x33 Caseless.
--   * Zero fictional Low-Tier civilian HP for 5.8x42 PLA (uses military Subsonic DBX95),
--     12.7x108 Heavy (uses BZT-44M / 7N34 / B-32), or 4.73x33 Caseless.
--   * Shotguns (12x70mm & 23x75mmR) use tactical role shells (Buckshot, RIP Slug, Flechette,
--     Poleva-6u, AP-20, Dragon's Breath, Shrapnel-25, Barrikada, Zvezda Flashbang).

local NEW_AMMO_DEFS = {
    -- [1] 9x18mm Makarov: Low (SP7) + High (PBM 7N25)
    {
        id = "ammo_9x18_sp7", family = "9x18", shellId = "pm_shell", tier = "low", short = "9x18 SP7",
        pen = 0.8, flesh = 1.42, shred = 0.45, blunt = 0.03, bleed = 0.50, wear = 0.95,
        rank = 2, weight = 10, worth = 7, anchor = "tt_ammo",
        batch = { qty = 12, lead = 14, gp = 6, cap = 12, mat = "scrap_metal", matQty = 1, bench = 1, exp = 4, time = 7 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 1 },
        loot = { 0.34, 6, 16, 24, 95 }, shop = { 60, 30, 20 }, trader = { 420, 2 },
        en = { "9x18mm PM SP7 gzh (JHP)", "Soviet/Russian plastic-plug expanding hollow-point 9x18mm load. Inflicts severe flesh trauma (+42% HP damage, 50% bleed) on unarmored targets, but flattens harmlessly on armor vests." },
        ru = { "Патрон 9x18 мм ПМ СП7 гж", "Экспансивный патрон 9x18 мм с пластиковой пробкой. Огромный урон по незащищённым целям (+42% ОЗ), но не пробивает бронежилеты." },
        vi = { "Đạn 9x18mm PM SP7 gzh (Nở sát thương thịt)", "Đạn đầu rỗng nút nhựa 9x18mm chuyên phá mô mềm (+42% sát thương máu, 50% chảy máu) lên mục tiêu không giáp, nhưng bị chặn đứng bởi áo giáp." },
    },
    {
        id = "ammo_9x18_pbm", family = "9x18", shellId = "pm_shell", tier = "high", short = "9x18 PBM",
        pen = 2.8, flesh = 0.86, shred = 1.15, blunt = 0.04, bleed = 0.18, wear = 1.25,
        rank = 3, weight = 9, worth = 16, anchor = "tt_ammo",
        batch = { qty = 10, lead = 8, gp = 9, cap = 10, mat = "steel", matQty = 1, bench = 3, exp = 8, time = 10 },
        reload = { lead = 1, gp = 1, cap = 1, mat = "steel", matQty = 1, bench = 3 },
        loot = { 0.16, 4, 10, 16, 55 }, shop = { 45, 50, 21 }, trader = { 220, 3 },
        en = { "9x18mm PM PBM gzh (7N25 AP)", "High-velocity overpressure Russian 9x18mm armor-piercing round with an exposed hardened-steel sub-caliber core. Defeats GOST Class 2-3 vests; over-penetrates unarmored flesh." },
        ru = { "Патрон 9x18 мм ПМ ПБМ гж (7Н25 БП)", "Высокоскоростной бронебойный патрон 9x18 мм с открытым стальным сердечником. Пробивает броню 2-3 класса." },
        vi = { "Đạn 9x18mm PM PBM gzh (7N25 Xuyên giáp)", "Đạn 9x18mm tăng áp lõi thép tôi lộ đầu của Nga. Xuyên thủng giáp mềm cấp 2-3, giảm sát thương trên mục tiêu không giáp." },
    },

    -- [2] 7.62x25mm Tokarev: Low (LRNPC) + Mid (FMJ43, PT gzh) [tt_ammo = High Pst gzh Class 2-3]
    {
        id = "ammo_762x25_lrnpc", family = "762x25", shellId = "tt_shell", tier = "low", short = "7.62 LRNPC",
        pen = 0.9, flesh = 1.36, shred = 0.50, blunt = 0.04, bleed = 0.44, wear = 0.90,
        rank = 2, weight = 11, worth = 8, anchor = "tt_ammo",
        batch = { qty = 12, lead = 15, gp = 7, cap = 12, mat = "scrap_metal", matQty = 1, bench = 1, exp = 4, time = 7 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 1 },
        loot = { 0.30, 6, 16, 24, 90 }, shop = { 60, 32, 20 }, trader = { 400, 2 },
        en = { "7.62x25mm TT LRNPC", "Polymer-coated soft lead round-nose 7.62x25mm Tokarev load. Deforms heavily on unarmored flesh (+36% HP damage) with minimal barrel wear, but fails against body armor." },
        ru = { "Патрон 7,62x25 мм ТТ LRNPC", "Свинцовая пуля с полимерным покрытием 7,62x25 мм. Высокий урон по плоти (+36%), слабая бронепробиваемость." },
        vi = { "Đạn 7.62x25mm TT LRNPC (Đầu chì)", "Đạn Tokarev đầu chì phủ polymer biến dạng mạnh trên mục tiêu không giáp (+36% sát thương máu, ít mòn nòng), kém hiệu quả trước áo giáp." },
    },
    {
        id = "ammo_762x25_fmj43", family = "762x25", shellId = "tt_shell", tier = "mid", short = "7.62 FMJ43",
        pen = 1.7, flesh = 1.08, shred = 0.85, blunt = 0.04, bleed = 0.24, wear = 1.00,
        rank = 2, weight = 11, worth = 9, anchor = "tt_ammo",
        batch = { qty = 10, lead = 13, gp = 8, cap = 10, mat = "scrap_metal", matQty = 2, bench = 2, exp = 5, time = 8 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 2 },
        loot = { 0.28, 5, 14, 22, 85 }, shop = { 55, 36, 20 }, trader = { 360, 2 },
        en = { "7.62x25mm TT FMJ43", "Standard lead-core copper-jacketed 7.62x25mm ball cartridge. Balanced flesh transfer and Class 1-2 penetration for TT-33, PPS-43, and PPSh-41." },
        ru = { "Патрон 7,62x25 мм ТТ FMJ43", "Оболочечный патрон 7,62x25 мм со свинцовым сердечником. Сбалансированный урон и пробитие 1-2 класса." },
        vi = { "Đạn 7.62x25mm TT FMJ43", "Đạn bọc đồng lõi chì tiêu chuẩn 7.62x25mm cho TT-33, PPS-43 và PPSh-41, cân bằng sát thương và xuyên giáp nhẹ cấp 1-2." },
    },
    {
        id = "ammo_762x25_pt", family = "762x25", shellId = "tt_shell", tier = "mid", short = "7.62 PT gzh",
        pen = 2.1, flesh = 1.02, shred = 0.95, blunt = 0.04, bleed = 0.22, wear = 1.05,
        rank = 2, weight = 11, worth = 10, anchor = "tt_ammo",
        batch = { qty = 10, lead = 12, gp = 9, cap = 10, mat = "scrap_metal", matQty = 2, bench = 2, exp = 5, time = 8 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 2 },
        loot = { 0.24, 5, 14, 20, 75 }, shop = { 50, 38, 20 }, trader = { 320, 2 },
        en = { "7.62x25mm TT PT gzh (Tracer)", "Green-tipped Soviet 7.62x25mm Tokarev tracer cartridge for K-50M, PPSh-41, and TT-33 bursts. Improves target tracking and bridges FMJ43 and hardened Pst gzh penetration." },
        ru = { "Патрон 7,62x25 мм ТТ ПТ гж (трассирующий)", "Советский трассирующий патрон 7,62x25 мм ТТ с зелёной головкой для очередей из ППШ-41, К-50М и ТТ-33." },
        vi = { "Đạn 7.62x25mm TT PT gzh (Vạch đường)", "Đạn vạch đường chóp xanh 7.62x25mm của Liên Xô dùng cho K-50M, PPSh-41 và TT-33, giúp chỉnh đường đạn liên thanh và tăng xuyên phá." },
    },

    -- [3] 7.62x38mmR Nagant: Low (V-1 Target Lead) [No High AP in reality!]
    {
        id = "ammo_762x38r_lead", family = "762x38r", shellId = "nagant_shell", tier = "low", short = "7.62R Lead",
        pen = 0.5, flesh = 1.32, shred = 0.40, blunt = 0.03, bleed = 0.38, wear = 0.90,
        rank = 1, weight = 12, worth = 7, anchor = "tt_ammo",
        batch = { qty = 10, lead = 14, gp = 5, cap = 10, mat = "scrap_metal", matQty = 1, bench = 1, exp = 3, time = 7 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 1 },
        loot = { 0.28, 5, 14, 20, 85 }, shop = { 55, 30, 21 }, trader = { 360, 2 },
        en = { "7.62x38mmR V-1 Target Lead", "Unjacketed flat-nose Soviet target wadcutter seated flush inside the Nagant brass case. Punches clean, painful wounds in unarmored prey (+32% flesh damage), stopped by any vest." },
        ru = { "Патрон 7,62x38 мм Р В-1 (свинцовый)", "Безоболочечный спортивный целевой патрон с плоской свинцовой пулей для револьвера Нагана (+32% урона по плоти)." },
        vi = { "Đạn 7.62x38mmR V-1 Đầu chì phẳng", "Đạn chì trần đầu phẳng bắn bia của Liên Xô cho súng ổ quay Nagant (+32% sát thương thịt lên thú/kẻ không giáp)." },
    },

    -- [4] 7.63x25mm Mauser: Low (JHP) [No High AP in reality!]
    {
        id = "ammo_763x25_jhp", family = "763x25", shellId = "shell_763x25_mauser", tier = "low", short = "7.63 JHP",
        pen = 0.9, flesh = 1.38, shred = 0.50, blunt = 0.04, bleed = 0.45, wear = 0.95,
        rank = 2, weight = 11, worth = 10, anchor = "tt_ammo",
        batch = { qty = 10, lead = 13, gp = 7, cap = 10, mat = "scrap_metal", matQty = 1, bench = 2, exp = 5, time = 8 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 2 },
        loot = { 0.20, 4, 12, 18, 65 }, shop = { 50, 36, 22 }, trader = { 260, 2 },
        en = { "7.63x25mm Mauser JHP", "Commercial jacketed hollow-point 7.63x25mm load for the Mauser C96. High-velocity expansion inflicts +38% flesh damage and 45% bleed on unarmored targets." },
        ru = { "Патрон 7,63x25 мм Маузер JHP", "Экспансивный полуоболочечный патрон 7,63x25 мм для Mauser C96 (+38% урона по плоти)." },
        vi = { "Đạn 7.63x25mm Mauser JHP (Đầu rỗng)", "Đạn thương mại đầu rỗng nở mạnh dành cho Mauser C96 (+38% sát thương máu và 45% chảy máu trên mục tiêu không giáp)." },
    },

    -- [5] .32 ACP: Low (JHP) [No High AP in reality!]
    {
        id = "ammo_32_acp_jhp", family = "32acp", shellId = "shell_32_acp", tier = "low", short = ".32 JHP",
        pen = 0.6, flesh = 1.35, shred = 0.42, blunt = 0.02, bleed = 0.42, wear = 0.95,
        rank = 2, weight = 8, worth = 8, anchor = "tt_ammo",
        batch = { qty = 14, lead = 12, gp = 6, cap = 14, mat = "scrap_metal", matQty = 1, bench = 2, exp = 4, time = 7 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 2 },
        loot = { 0.24, 6, 16, 24, 70 }, shop = { 60, 32, 22 }, trader = { 320, 2 },
        en = { ".32 ACP Jacketed Hollow Point", "Expanding 7.65x17mmSR hollow-point round. Turns Skorpion vz. 61 bursts into a close-range unarmored shredder (+35% flesh damage), though ineffective against body armor." },
        ru = { "Патрон 7,65x17 мм (.32 ACP) JHP", "Экспансивный патрон .32 ACP для Škorpion vz. 61 (+35% урона по незащищённым целям)." },
        vi = { "Đạn .32 ACP JHP (Đầu rỗng)", "Đạn .32 ACP đầu rỗng giúp loạt liên thanh Skorpion vz. 61 xé toạc mục tiêu không giáp (+35% sát thương máu)." },
    },

    -- [6] 9x19mm Parabellum: Low (RIP) + Mid (M882 FMJ) + High (AP 6.3) [ammo_9x19_nato = High+ 7N31]
    {
        id = "ammo_9x19_rip", family = "9x19", shellId = "shell_9x19_nato", tier = "low", short = "9x19 RIP",
        pen = 0.3, flesh = 1.55, shred = 0.35, blunt = 0.02, bleed = 0.65, wear = 0.95,
        rank = 3, weight = 11, worth = 14, anchor = "ammo_9x19_nato", fallbackAnchor = "tt_ammo",
        batch = { qty = 10, lead = 12, gp = 8, cap = 10, mat = "metal_plate", matQty = 1, bench = 2, exp = 6, time = 9 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 2 },
        loot = { 0.20, 5, 14, 20, 65 }, shop = { 50, 42, 22 }, trader = { 280, 2 },
        en = { "9x19mm RIP (Radically Invasive)", "Machined solid-copper trocar-petal 9x19mm hollow point. Devastating +55% unarmored flesh damage and 65% heavy bleed chance, but 0% penetration against ballistic vests." },
        ru = { "Патрон 9x19 мм RIP", "Медная экспансивная пуля RIP с лепестками-троакарами (+55% урона по плоти, 65% кровотечение, не пробивает броню)." },
        vi = { "Đạn 9x19mm RIP (Hoa đồng xé thịt)", "Đạn đồng nguyên khối xẻ cánh sắc nhọn 9x19mm (+55% sát thương máu và 65% chảy máu lên mục tiêu không giáp, hoàn toàn bật khỏi giáp cứng)." },
    },
    {
        id = "ammo_9x19_m882", family = "9x19", shellId = "shell_9x19_nato", tier = "mid", short = "9x19 M882",
        pen = 2.0, flesh = 1.00, shred = 0.95, blunt = 0.04, bleed = 0.22, wear = 1.00,
        rank = 2, weight = 12, worth = 10, anchor = "ammo_9x19_nato", fallbackAnchor = "tt_ammo",
        batch = { qty = 12, lead = 14, gp = 8, cap = 12, mat = "scrap_metal", matQty = 2, bench = 2, exp = 5, time = 8 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 2 },
        loot = { 0.32, 6, 16, 25, 85 }, shop = { 65, 34, 22 }, trader = { 380, 2 },
        en = { "9x19mm M882 / Pst Ball (FMJ)", "Standard military 124-grain full-metal-jacket 9x19mm Parabellum service load. Reliable baseline damage and GOST Class 2 penetration." },
        ru = { "Патрон 9x19 мм M882 / Пст (FMJ)", "Стандартный армейский оболочечный патрон 9x19 мм Парабеллум (пробитие 2 класса)." },
        vi = { "Đạn 9x19mm M882 / Pst (FMJ)", "Đạn quân dụng bọc đồng tiêu chuẩn 9x19mm Parabellum, sát thương ổn định và xuyên giáp nhẹ cấp 2." },
    },
    {
        id = "ammo_9x19_ap63", family = "9x19", shellId = "shell_9x19_nato", tier = "high", short = "9x19 AP 6.3",
        pen = 3.0, flesh = 0.94, shred = 1.12, blunt = 0.04, bleed = 0.20, wear = 1.15,
        rank = 3, weight = 12, worth = 16, anchor = "ammo_9x19_nato", fallbackAnchor = "tt_ammo",
        batch = { qty = 10, lead = 10, gp = 10, cap = 10, mat = "steel", matQty = 1, bench = 3, exp = 8, time = 10 },
        reload = { lead = 1, gp = 1, cap = 1, mat = "steel", matQty = 1, bench = 3 },
        loot = { 0.18, 5, 12, 18, 58 }, shop = { 45, 48, 23 }, trader = { 220, 3 },
        en = { "9x19mm AP 6.3 (Black-Tip AP)", "Two-piece copper-sabot 9x19mm armor-piercing round with a hardened steel penetrator. Defeats GOST Class 3 vests in Z111 SN9P, MP5A3, and Beretta M9 without extreme 7N31 barrel wear." },
        ru = { "Патрон 9x19 мм AP 6.3 (БП)", "Бронебойный патрон 9x19 мм с закалённым стальным сердечником в латунной оболочке (пробивает 3 класс без износа уровня 7Н31)." },
        vi = { "Đạn 9x19mm AP 6.3 (Đầu đen xuyên giáp)", "Đạn xuyên giáp 9x19mm lõi thép tôi mũi đen xuyên thủng giáp cấp 3 hiệu quả trên SN9P, MP5A3 và Beretta M9 với độ mòn nòng vừa phải." },
    },

    -- [7] .45 ACP: Low (RIP) + Mid (Match FMJ) [ammo_45_acp = High .45 ACP AP]
    {
        id = "ammo_45_acp_rip", family = "45acp", shellId = "shell_45_acp", tier = "low", short = ".45 RIP",
        pen = 0.4, flesh = 1.60, shred = 0.38, blunt = 0.03, bleed = 0.70, wear = 0.95,
        rank = 3, weight = 18, worth = 16, anchor = "tt_ammo",
        batch = { qty = 10, lead = 16, gp = 9, cap = 10, mat = "metal_plate", matQty = 1, bench = 2, exp = 7, time = 9 },
        reload = { lead = 2, gp = 1, cap = 1, bench = 2 },
        loot = { 0.18, 4, 12, 18, 60 }, shop = { 45, 45, 23 }, trader = { 240, 2 },
        en = { ".45 ACP RIP (Radically Invasive)", "Massive .45-caliber copper petal fragmentation round. Delivers +60% flesh damage and 70% bleed against unarmored targets and mutants; bounces off armor plates." },
        ru = { "Патрон .45 ACP RIP", "Тяжёлый экспансивный патрон .45 ACP RIP (+60% урона по плоти и 70% кровотечение против безбронных целей)." },
        vi = { "Đạn .45 ACP RIP (Siêu sát thương thịt)", "Đạn đồng xẻ cánh cỡ lớn .45 ACP gây +60% sát thương máu và 70% chảy máu lên quái/mục tiêu không giáp; vô dụng trước giáp tấm." },
    },
    {
        id = "ammo_45_acp_fmj", family = "45acp", shellId = "shell_45_acp", tier = "mid", short = ".45 FMJ",
        pen = 1.9, flesh = 1.06, shred = 0.95, blunt = 0.05, bleed = 0.25, wear = 1.00,
        rank = 2, weight = 20, worth = 12, anchor = "tt_ammo",
        batch = { qty = 10, lead = 18, gp = 9, cap = 10, mat = "scrap_metal", matQty = 2, bench = 2, exp = 6, time = 8 },
        reload = { lead = 2, gp = 1, cap = 1, bench = 2 },
        loot = { 0.26, 5, 14, 22, 75 }, shop = { 55, 38, 23 }, trader = { 320, 2 },
        en = { ".45 ACP Match FMJ (230gr Ball)", "Classic 230-grain subsonic full-metal-jacket .45 ACP ball load for the M1911A1, UMP-45, KRISS Vector, and Thompson." },
        ru = { "Патрон .45 ACP Match FMJ", "Классический оболочечный патрон .45 ACP (230 гран) для M1911A1, UMP-45, Vector и Thompson." },
        vi = { "Đạn .45 ACP Match FMJ (Tiêu chuẩn)", "Đạn bọc đồng 230-grain cận âm tiêu chuẩn cho M1911A1, UMP-45, KRISS Vector và Thompson." },
    },

    -- [8] .357 Magnum: Mid (FMJ) [ammo_357_magnum = Low JHP; NO High AP in reality/EFT!]
    {
        id = "ammo_357_fmj", family = "357mag", shellId = "shell_357_magnum", tier = "mid", short = ".357 FMJ",
        pen = 2.9, flesh = 1.05, shred = 1.15, blunt = 0.06, bleed = 0.26, wear = 1.00,
        rank = 3, weight = 16, worth = 15, anchor = "tt_ammo",
        batch = { qty = 8, lead = 14, gp = 11, cap = 8, mat = "metal_plate", matQty = 1, bench = 2, exp = 6, time = 9 },
        reload = { lead = 2, gp = 1, cap = 1, bench = 2 },
        loot = { 0.20, 4, 10, 16, 65 }, shop = { 45, 44, 23 }, trader = { 240, 2 },
        en = { ".357 Magnum Flat-Nose FMJ", "Solid copper-jacketed flat-meplat .357 Magnum load. Trades JHP expansion for GOST Class 2-3 penetration and heavy blunt impact." },
        ru = { "Патрон .357 Magnum FMJ", "Оболочечный патрон .357 Magnum с плоской вершинкой (пробитие 2-3 класса)." },
        vi = { "Đạn .357 Magnum FMJ (Đầu bằng)", "Đạn ổ quay .357 Magnum bọc đồng đầu phẳng xuyên giáp cấp 2-3 và gây chấn động mạnh." },
    },

    -- [9] .50 Action Express: Mid (Copper Solid) [ammo_50_ae = Low 300gr JHP; NO High AP in reality/EFT!]
    {
        id = "ammo_50_ae_copper", family = "50ae", shellId = "shell_50_ae", tier = "mid", short = ".50 Copper",
        pen = 3.4, flesh = 1.10, shred = 1.35, blunt = 0.08, bleed = 0.30, wear = 1.15,
        rank = 4, weight = 28, worth = 22, anchor = "ak74_ammo",
        batch = { qty = 6, lead = 12, gp = 14, cap = 6, mat = "metal_plate", matQty = 2, bench = 3, exp = 9, time = 10 },
        reload = { lead = 2, gp = 2, cap = 1, bench = 3 },
        loot = { 0.14, 3, 8, 12, 50 }, shop = { 35, 58, 25 }, trader = { 160, 3 },
        en = { ".50 AE Monolithic Copper Solid", "CNC-turned solid copper .50 Action Express hunting projectile. Crushes through GOST Class 3 vests with heavy blunt shock; no true rifle-grade AP exists for .50 AE." },
        ru = { "Патрон .50 AE Copper Solid", "Цельномедная точёная пуля .50 AE для Desert Eagle. Проламывает броню 3 класса мощным запреградным ударом." },
        vi = { "Đạn .50 AE Đồng nguyên khối (Copper Solid)", "Đạn tiện đồng nguyên khối cho Desert Eagle, đấm xuyên giáp cấp 3 nhờ động năng cực lớn." },
    },

    -- [10] 5.7x28mm FN: Low (R37.F) + Mid (SS197SR) [ammo_57x28_nato = High SS190 AP]
    {
        id = "ammo_57x28_r37f", family = "57x28", shellId = "shell_57x28_nato", tier = "low", short = "5.7 R37.F",
        pen = 0.9, flesh = 1.45, shred = 0.45, blunt = 0.02, bleed = 0.50, wear = 0.95,
        rank = 3, weight = 6, worth = 13, anchor = "ak74_ammo",
        batch = { qty = 15, lead = 10, gp = 9, cap = 15, mat = "scrap_metal", matQty = 2, bench = 3, exp = 7, time = 9 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 3 },
        loot = { 0.18, 6, 18, 25, 55 }, shop = { 60, 42, 23 }, trader = { 280, 2 },
        en = { "5.7x28mm R37.F (Hollow Point)", "High-velocity frangible hollow-point 5.7x28mm load. Dumps 100% energy into unarmored targets (+45% flesh damage) with zero over-penetration." },
        ru = { "Патрон 5,7x28 мм R37.F", "Высокоскоростной экспансивный патрон 5,7x28 мм (+45% урона по незащищённым целям)." },
        vi = { "Đạn 5.7x28mm R37.F (Đầu rỗng)", "Đạn 5.7x28mm đầu rỗng vỡ mảnh truyền toàn bộ động năng vào mục tiêu không giáp (+45% sát thương máu)." },
    },
    {
        id = "ammo_57x28_ss197", family = "57x28", shellId = "shell_57x28_nato", tier = "mid", short = "5.7 SS197",
        pen = 2.2, flesh = 1.12, shred = 0.90, blunt = 0.03, bleed = 0.28, wear = 1.00,
        rank = 3, weight = 6, worth = 14, anchor = "ak74_ammo",
        batch = { qty = 15, lead = 11, gp = 10, cap = 15, mat = "metal_plate", matQty = 1, bench = 3, exp = 7, time = 9 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 3 },
        loot = { 0.22, 6, 18, 25, 65 }, shop = { 60, 46, 23 }, trader = { 300, 2 },
        en = { "5.7x28mm SS197SR (Blue V-Max)", "Hornady V-Max blue polymer-tip sporting 5.7x28mm cartridge. Balanced Class 2 penetration and lively expansion for FN Five-seveN and P90." },
        ru = { "Патрон 5,7x28 мм SS197SR", "Патрон 5,7x28 мм с синим полимерным наконечником V-Max (баланс урона и пробития 2 класса)." },
        vi = { "Đạn 5.7x28mm SS197SR (Mũi xanh V-Max)", "Đạn 5.7x28mm mũi polymer xanh cân bằng sát thương và xuyên giáp cấp 2 cho Five-seveN và P90." },
    },

    -- [11] 12x70mm (12-Gauge): 4 New Shells (+ existing Magnum Buckshot & AP-20 = ALL 6 TACTICAL SHELLS!)
    {
        id = "ammo_12g_rip", family = "12g", shellId = "shotgun_shell", tier = "low", short = "12G RIP",
        pen = 0.2, flesh = 1.65, shred = 0.30, blunt = 0.03, bleed = 0.75, wear = 1.00,
        cone = false, rangeOverride = 3, cripple = true,
        rank = 3, weight = 44, worth = 18, anchor = "shotgun_ammo",
        batch = { qty = 6, lead = 16, gp = 12, cap = 6, mat = "metal_plate", matQty = 1, bench = 2, exp = 7, time = 9 },
        reload = { lead = 2, gp = 2, cap = 1, bench = 2 },
        loot = { 0.20, 3, 8, 12, 65 }, shop = { 35, 44, 23 }, trader = { 200, 2 },
        en = { "12/70 RIP Expanding Slug", "Single-projectile segmented hollow-point 12-gauge slug (Range 3). Obliterates unarmored mutants & bosses (+65% flesh damage, 75% bleed, cripples movement), useless vs armor plates." },
        ru = { "Патрон 12/70 RIP (экспансивная пуля)", "Фрагментирующаяся пуля 12 калибра (дальность 3). +65% урона по плоти, кровотечение и замедление безбронных врагов." },
        vi = { "Đạn 12/70 RIP Slug (Đạn đơn xé thịt)", "Đạn slug xẻ cánh 12G tầm 3 ô: +65% sát thương máu, 75% chảy máu và làm què chân quái/mục tiêu không giáp; bị chặn đứng bởi giáp tấm." },
    },
    {
        id = "ammo_12g_flechette", family = "12g", shellId = "shotgun_shell", tier = "mid", short = "12G Flech.",
        pen = 3.1, flesh = 0.92, shred = 2.25, blunt = 0.05, bleed = 0.65, wear = 1.25,
        cone = true, rangeOverride = 3, multiBleed = true,
        rank = 4, weight = 44, worth = 22, anchor = "shotgun_ammo",
        batch = { qty = 6, lead = 6, gp = 14, cap = 6, mat = "steel", matQty = 2, bench = 3, exp = 9, time = 11 },
        reload = { lead = 1, gp = 2, cap = 1, mat = "steel", matQty = 1, bench = 3 },
        loot = { 0.16, 3, 8, 12, 55 }, shop = { 30, 52, 24 }, trader = { 160, 3 },
        en = { "12/70 Flechette (Steel Darts)", "Packed with fin-stabilized hardened steel darts (Range 3 Cone). Shreds enemy armor durability at 2.25x speed and inflicts severe multi-wound bleeding." },
        ru = { "Патрон 12/70 Флешетта", "Стальные стрелки 12 калибра (конус 3 клетки). Разрывает прочность брони в 2,25 раза быстрее и вызывает сильное кровотечение." },
        vi = { "Đạn 12/70 Flechette (Mũi tiêu thép phá giáp)", "Chùm mũi tên thép 12G bắn hình nón tầm 3 ô: bào nát độ bền giáp địch gấp 2.25 lần và gây đa chấn thương chảy máu." },
    },
    {
        id = "ammo_12g_poleva", family = "12g", shellId = "shotgun_shell", tier = "mid", short = "12G Poleva",
        pen = 2.5, flesh = 1.12, shred = 1.05, blunt = 0.06, bleed = 0.32, wear = 1.00,
        cone = false, rangeOverride = 4,
        rank = 2, weight = 42, worth = 14, anchor = "shotgun_ammo",
        batch = { qty = 8, lead = 16, gp = 12, cap = 8, mat = "scrap_metal", matQty = 2, bench = 2, exp = 6, time = 8 },
        reload = { lead = 2, gp = 2, cap = 1, bench = 2 },
        loot = { 0.26, 4, 10, 15, 75 }, shop = { 40, 38, 22 }, trader = { 260, 2 },
        en = { "12/70 Poleva-6u Hunting Slug", "Classic Soviet fin-stabilized lead hunting slug in a blue plastic hull. Extends 12-gauge shotgun accuracy out to Range 4 with solid Class 2-3 punch." },
        ru = { "Патрон 12/70 Пуля Полева-6у", "Советская подкалиберная охотничья пуля 12 калибра. Бьёт одиночной целью на 4 клетки (2-3 класс брони)." },
        vi = { "Đạn 12/70 Poleva-6u (Đạn săn tầm xa)", "Đạn chì có cánh ổn định của Liên Xô giúp súng shotgun 12G bắn đơn mục tiêu chính xác tới 4 ô, xuyên giáp cấp 2-3." },
    },
    {
        id = "ammo_12g_dragons_breath", family = "12g", shellId = "shotgun_shell", tier = "low", short = "12G Dragon",
        pen = 0.3, flesh = 0.85, shred = 0.60, blunt = 0.02, bleed = 0.15, wear = 1.40,
        cone = true, rangeOverride = 2, ignite = true,
        rank = 4, weight = 45, worth = 24, anchor = "shotgun_ammo",
        batch = { qty = 5, lead = 6, gp = 18, cap = 5, mat = "aluminium", matQty = 2, bench = 3, exp = 10, time = 11 },
        reload = { lead = 1, gp = 3, cap = 1, bench = 3 },
        loot = { 0.12, 2, 6, 10, 45 }, shop = { 25, 56, 25 }, trader = { 130, 3 },
        en = { "12/70 Dragon's Breath (Incendiary)", "Zirconium-magnesium pyrotechnic 12-gauge shell. Unleashes a 2-tile cone of 1,600°C sparks that ignites enemies (burning + accuracy panic) and lights up night raids." },
        ru = { "Патрон 12/70 «Дыхание дракона»", "Пиротехнический циркониево-магниевый заряд 12 калибра. Поджигает врагов конусом искр, снижает их меткость и освещает бой ночью." },
        vi = { "Đạn 12/70 Dragon's Breath (Rồng Lửa)", "Đạn pháo hoa nhiệt nhôm-zirconium 12G phun chùm lửa 1.600°C thiêu đốt mục tiêu, gây hoảng loạn giảm chính xác và soi sáng trận đánh ban đêm." },
    },

    -- [12] 23x75mmR KS-23: Barrikada AP Slug + Zvezda Flashbang (+ existing Shrapnel-25 = ALL 3 KS-23 SHELLS!)
    {
        id = "ammo_23x75r_barrikada", family = "23x75r", shellId = "shell_23x75r", tier = "high", short = "23mm Barrik.",
        pen = 5.2, flesh = 1.05, shred = 1.55, blunt = 0.10, bleed = 0.45, wear = 1.35,
        cone = false, rangeOverride = 4, breakCover = true, critBonus = 0.15,
        rank = 5, weight = 84, worth = 38, anchor = "shotgun_ammo",
        batch = { qty = 4, lead = 8, gp = 20, cap = 4, mat = "steel", matQty = 3, bench = 4, exp = 14, time = 13 },
        reload = { lead = 1, gp = 3, cap = 1, mat = "steel", matQty = 1, bench = 4 },
        loot = { 0.10, 2, 5, 8, 40 }, shop = { 20, 75, 27 }, trader = { 90, 3 },
        en = { "23x75mmR 'Barrikada' Steel Slug", "Pointed solid machined-steel MVD projectile built to crack cast-iron engine blocks at 100m. Range 4 single slug: pierces GOST Class 5 armor and shatters battlefield cover!" },
        ru = { "Патрон 23x75 мм «Баррикада»", "Остроконечная стальная пуля КС-23 для остановки автотранспорта. Дальность 4, пробивает 5 класс брони и разрушает укрытия!" },
        vi = { "Đạn 23x75mmR 'Barrikada' (Lõi thép phá lốc máy)", "Đạn thép đặc tiện nhọn của MVD chuyên bắn vỡ lốc máy xe ở 100m cho KS-23: tầm 4 ô, đục thủng giáp nặng cấp 5 và bắn sập vật chắn!" },
    },
    {
        id = "ammo_23x75r_zvezda", family = "23x75r", shellId = "shell_23x75r", tier = "low", short = "23mm Zvezda",
        pen = 0.1, flesh = 0.18, shred = 0.10, blunt = 0.02, bleed = 0.0, wear = 1.05,
        cone = true, rangeOverride = 3, flashStun = true,
        rank = 4, weight = 70, worth = 30, anchor = "shotgun_ammo",
        batch = { qty = 4, lead = 2, gp = 16, cap = 4, mat = "aluminium", matQty = 2, bench = 4, exp = 11, time = 11 },
        reload = { lead = 1, gp = 2, cap = 1, bench = 4 },
        loot = { 0.10, 2, 5, 8, 40 }, shop = { 20, 65, 26 }, trader = { 100, 3 },
        en = { "23x75mmR 'Zvezda' Flashbang", "Spetsnaz blinding stun-flash cartridge for the KS-23. Deals minimal damage across a 3-tile cone while stripping -2 AP and blinding enemy accuracy!" },
        ru = { "Патрон 23x75 мм «Звезда» (светошумовой)", "Специальный светошумовой выстрел КС-23. Ослепляет и оглушает врагов в конусе 3 клеток (-2 ОД и штраф к меткости)." },
        vi = { "Đạn 23x75mmR 'Zvezda' (Choáng mù Spetsnaz)", "Đạn choáng ánh sáng-âm thanh đặc nhiệm cho KS-23: sát thương thấp nhưng làm mù & choáng địch (-2 ĐHĐ và giảm mạnh chính xác) trong nón 3 ô!" },
    },

    -- [13] .366 TKM: Low (Geksa) + Mid (FMJ) [ammo_366_tkm_ap = High AP-M]
    {
        id = "ammo_366_geksa", family = "366tkm", shellId = "shell_366_tkm_ap", tier = "low", short = ".366 Geksa",
        pen = 1.4, flesh = 1.42, shred = 0.65, blunt = 0.05, bleed = 0.48, wear = 0.95,
        rank = 2, weight = 21, worth = 12, anchor = "shotgun_ammo",
        batch = { qty = 10, lead = 16, gp = 12, cap = 10, mat = "scrap_metal", matQty = 2, bench = 2, exp = 6, time = 9 },
        reload = { lead = 2, gp = 1, cap = 1, bench = 2 },
        loot = { 0.24, 5, 14, 20, 70 }, shop = { 45, 34, 22 }, trader = { 280, 2 },
        en = { ".366 TKM Geksa (Expanding SP)", "Tekhkrim 6-groove expanding soft-point hunting cartridge for VPO-209 and VPO-215. Hits unarmored game and scavs for +42% flesh damage." },
        ru = { "Патрон .366 ТКМ «Гекса»", "Охотничий полуоболочечный патрон .366 ТКМ повышенной экспансивности (+42% урона по плоти)." },
        vi = { "Đạn .366 TKM Geksa (Đầu chì nở)", "Đạn săn bán bọc đồng 6 rãnh nở mạnh cho VPO-209 và VPO-215 (+42% sát thương máu lên thú và địch không giáp)." },
    },
    {
        id = "ammo_366_fmj", family = "366tkm", shellId = "shell_366_tkm_ap", tier = "mid", short = ".366 FMJ",
        pen = 2.4, flesh = 1.05, shred = 0.95, blunt = 0.05, bleed = 0.25, wear = 1.00,
        rank = 2, weight = 20, worth = 13, anchor = "shotgun_ammo",
        batch = { qty = 10, lead = 15, gp = 12, cap = 10, mat = "metal_plate", matQty = 1, bench = 2, exp = 6, time = 9 },
        reload = { lead = 2, gp = 1, cap = 1, bench = 2 },
        loot = { 0.26, 5, 14, 20, 75 }, shop = { 45, 36, 22 }, trader = { 300, 2 },
        en = { ".366 TKM FMJ", "Standard jacketed .366 TKM Paradox-bore ball cartridge. Reliable Class 2-3 penetration without AP-M's heavy barrel wear." },
        ru = { "Патрон .366 ТКМ FMJ", "Стандартный оболочечный патрон .366 ТКМ для ВПО-209 и ВПО-215 (2-3 класс брони без износа ствола)." },
        vi = { "Đạn .366 TKM FMJ (Tiêu chuẩn)", "Đạn bọc đồng tiêu chuẩn .366 TKM xuyên giáp cấp 2-3 ổn định, không gây hại nòng như AP-M." },
    },

    -- [14] 5.45x39mm: Low (HP) [ak74_ammo = Mid PS; ammo_545x39_7n40 = High 7N40/BS]
    {
        id = "ammo_545x39_hp", family = "545x39", shellId = "ak74_shell", tier = "low", short = "5.45 HP",
        pen = 1.1, flesh = 1.38, shred = 0.50, blunt = 0.03, bleed = 0.46, wear = 0.95,
        rank = 2, weight = 11, worth = 10, anchor = "ak74_ammo",
        batch = { qty = 12, lead = 14, gp = 10, cap = 12, mat = "scrap_metal", matQty = 2, bench = 2, exp = 6, time = 8 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 2 },
        loot = { 0.28, 6, 18, 26, 80 }, shop = { 60, 36, 22 }, trader = { 360, 2 },
        en = { "5.45x39mm HP (Hollow Point)", "Barnaul civilian open-tip hollow-point 5.45x39mm load. Tears through unarmored mutants & scavs (+38% flesh damage, 46% bleed), stopped by military plates." },
        ru = { "Патрон 5,45x39 мм HP (экспансивный)", "Гражданский экспансивный патрон 5,45x39 мм (+38% урона по плоти против мутантов и безбронных целей)." },
        vi = { "Đạn 5.45x39mm HP (Đầu rỗng săn bắn)", "Đạn 5.45x39mm đầu rỗng dân sự gây +38% sát thương máu và 46% chảy máu lên quái/kẻ không giáp, kém trước giáp quân sự." },
    },

    -- [15] 5.56x45mm NATO: Low (Warmageddon) + Mid (M855) [ammo_556x45_nato = High M855A1/M995]
    {
        id = "ammo_556x45_warmageddon", family = "556x45", shellId = "shell_556x45_nato", tier = "low", short = "5.56 Warmag.",
        pen = 1.2, flesh = 1.46, shred = 0.48, blunt = 0.03, bleed = 0.52, wear = 0.95,
        rank = 3, weight = 12, worth = 15, anchor = "ak74_ammo",
        batch = { qty = 10, lead = 12, gp = 12, cap = 10, mat = "scrap_metal", matQty = 2, bench = 3, exp = 7, time = 9 },
        reload = { lead = 1, gp = 2, cap = 1, bench = 3 },
        loot = { 0.20, 5, 15, 22, 65 }, shop = { 50, 42, 23 }, trader = { 260, 2 },
        en = { "5.56x45mm Nosler Warmageddon", "Orange polymer-tip thin-jacket 5.56x45mm varmint cartridge. Explosive fragmentation deals +46% unarmored flesh damage with minimal armor penetration." },
        ru = { "Патрон 5,56x45 мм Warmageddon", "Экспансивный патрон 5,56x45 мм с оранжевым полимерным наконечником (+46% урона по плоти)." },
        vi = { "Đạn 5.56x45mm Warmageddon (Mũi cam nổ mô mềm)", "Đạn 5.56x45mm mũi polymer cam vỡ mảnh dữ dội khi trúng thịt (+46% sát thương máu, 52% chảy máu), rất yếu trước giáp." },
    },
    {
        id = "ammo_556x45_m855", family = "556x45", shellId = "shell_556x45_nato", tier = "mid", short = "5.56 M855",
        pen = 3.0, flesh = 1.00, shred = 1.00, blunt = 0.04, bleed = 0.24, wear = 1.00,
        rank = 3, weight = 12, worth = 15, anchor = "ak74_ammo",
        batch = { qty = 10, lead = 12, gp = 13, cap = 10, mat = "metal_plate", matQty = 1, bench = 3, exp = 8, time = 9 },
        reload = { lead = 1, gp = 2, cap = 1, bench = 3 },
        loot = { 0.26, 5, 16, 24, 75 }, shop = { 55, 44, 23 }, trader = { 300, 2 },
        en = { "5.56x45mm NATO M855 (Green Tip)", "Standard NATO 62-grain SS109/M855 ball round with a mild steel tip penetrator. Reliable GOST Class 3 performance across all 5.56mm firearms." },
        ru = { "Патрон 5,56x45 мм M855 (зелёный носик)", "Стандартный армейский патрон НАТО 5,56x45 мм SS109/M855 (пробитие 3 класса)." },
        vi = { "Đạn 5.56x45mm NATO M855 (Mũi xanh)", "Đạn quân dụng chuẩn NATO 5.56x45mm đầu xanh xuyên giáp cấp 3 ổn định cho mọi súng 5.56mm." },
    },

    -- [16] 5.8x42mm PLA: Subsonic (DBX95) + Ball (DBP191) + AP-T (DVX12) + Heavy AP (DVC12) [ammo_58x42 = DBP87]
    {
        id = "ammo_58x42_dbx95", family = "58x42", shellId = "shell_58x42", tier = "low", short = "5.8 DBX95",
        pen = 2.4, flesh = 1.18, shred = 0.88, blunt = 0.04, bleed = 0.34, wear = 0.90,
        rank = 3, weight = 14, worth = 18, anchor = "ammo_58x42", fallbackAnchor = "ak74_ammo",
        batch = { qty = 10, lead = 15, gp = 9, cap = 10, mat = "scrap_metal", matQty = 2, bench = 3, exp = 7, time = 9 },
        reload = { lead = 2, gp = 1, cap = 1, bench = 3 },
        loot = { 0.22, 5, 14, 20, 62 }, shop = { 50, 44, 24 }, trader = { 240, 2 },
        en = { "5.8x42mm PLA DBX95 (Subsonic)", "Heavy-projectile subsonic 5.8x42mm special load built for the QCW-05 integrally suppressed SMG and suppressed QBZ carbines. Low flash, low wear (-10%), and strong soft-tissue transfer (+18%)." },
        ru = { "Патрон 5,8x42 мм DBX95 (дозвуковой)", "Дозвуковой патрон НОАК 5,8x42 мм с тяжёлой пулей для бесшумного ПП QCW-05 и QBZ (+18% урона по плоти, минимальный износ)." },
        vi = { "Đạn 5.8x42mm DBX95 (Cận âm)", "Đạn cận âm đầu nặng 5.8x42mm thiết kế cho tiểu liên giảm thanh QCW-05 và dòng QBZ (+18% sát thương thịt, giảm 10% mòn nòng)." },
    },
    {
        id = "ammo_58x42_dbp191", family = "58x42", shellId = "shell_58x42", tier = "mid", short = "5.8 DBP191",
        pen = 3.9, flesh = 1.04, shred = 1.12, blunt = 0.05, bleed = 0.28, wear = 1.05,
        rank = 4, weight = 13, worth = 23, anchor = "ammo_58x42", fallbackAnchor = "ak74_ammo",
        batch = { qty = 10, lead = 13, gp = 13, cap = 10, mat = "steel", matQty = 1, bench = 3, exp = 9, time = 10 },
        reload = { lead = 1, gp = 2, cap = 1, bench = 3 },
        loot = { 0.20, 5, 14, 18, 58 }, shop = { 48, 52, 25 }, trader = { 220, 3 },
        en = { "5.8x42mm PLA DBP191 (QBZ-191 Service Ball)", "Next-generation boat-tail steel-core 5.8x42mm service cartridge paired with the QBZ-191 assault rifle. Bridges legacy DBP87/DBP10 and heavy AP to penetrate GOST Class 4 armor cleanly." },
        ru = { "Патрон 5,8x42 мм DBP191 (штатный QBZ-191)", "Модернизированный штатный патрон НОАК 5,8x42 мм для автомата QBZ-191 (уверенно пробивает 4 класс защиты)." },
        vi = { "Đạn 5.8x42mm DBP191 (Tiêu chuẩn QBZ-191)", "Đạn chiến đấu thế hệ mới 5.8x42mm đi kèm súng trường QBZ-191, nâng cao độ xuyên giáp lên cấp 4 và giữ độ bền nòng tối ưu." },
    },
    {
        id = "ammo_58x42_dvx12", family = "58x42", shellId = "shell_58x42", tier = "high", short = "5.8 DVX12",
        pen = 4.5, flesh = 0.94, shred = 1.20, blunt = 0.05, bleed = 0.24, wear = 1.18,
        rank = 4, weight = 13, worth = 25, anchor = "ammo_58x42", fallbackAnchor = "ak74_ammo",
        batch = { qty = 10, lead = 11, gp = 14, cap = 10, mat = "steel", matQty = 2, bench = 4, exp = 10, time = 11 },
        reload = { lead = 1, gp = 2, cap = 1, mat = "steel", matQty = 1, bench = 4 },
        loot = { 0.16, 4, 12, 16, 52 }, shop = { 42, 58, 25 }, trader = { 180, 3 },
        en = { "5.8x42mm PLA DVX12 (AP-Tracer)", "Violet/red-tipped PLA 5.8x42mm armor-piercing tracer round with hardened penetrator for QJB-95-1 LMG bursts and QBZ-191. Punches Class 4-5 plates while tracing fall of shot." },
        ru = { "Патрон 5,8x42 мм DVX12 (БЗТ)", "Бронебойно-трассирующий патрон НОАК 5,8x42 мм для пулемёта QJB-95-1 и автомата QBZ-191 (пробивает 4-5 класс)." },
        vi = { "Đạn 5.8x42mm DVX12 (Xuyên giáp vạch đường)", "Đạn xuyên giáp vạch đường 5.8x42mm cho trung liên QJB-95-1 và QBZ-191, xuyên giáp cấp 4-5 kèm vệt lửa dẫn đường." },
    },
    {
        id = "ammo_58x42_dvc12", family = "58x42", shellId = "shell_58x42", tier = "high", short = "5.8 DVC12",
        pen = 5.2, flesh = 0.88, shred = 1.25, blunt = 0.05, bleed = 0.22, wear = 1.30,
        rank = 5, weight = 13, worth = 26, anchor = "ammo_58x42", fallbackAnchor = "ak74_ammo",
        batch = { qty = 10, lead = 10, gp = 16, cap = 10, mat = "steel", matQty = 2, bench = 4, exp = 12, time = 12 },
        reload = { lead = 1, gp = 2, cap = 1, mat = "steel", matQty = 1, bench = 4 },
        loot = { 0.14, 4, 12, 16, 48 }, shop = { 40, 62, 26 }, trader = { 160, 3 },
        en = { "5.8x42mm PLA DVC12 Heavy AP", "Heavy hardened-core Chinese 5.8x42mm sniper/MG armor-piercing round for QBZ-191, QBZ-95, QJB-95, and QBU-88. Punches cleanly through GOST Class 5 plates." },
        ru = { "Патрон 5,8x42 мм DVC12 (тяжёлый БП)", "Тяжёлый бронебойный патрон НОАК 5,8x42 мм для QBZ-191, QBZ-95, QJB-95 и QBU-88 (пробивает 5 класс)." },
        vi = { "Đạn 5.8x42mm DVC12 (Xuyên giáp hạng nặng)", "Đạn bắn tỉa/trung liên xuyên giáp lõi cứng 5.8x42mm cho QBZ-191, QBZ-95, QJB-95 và QBU-88, đục thủng giáp cấp 5." },
    },

    -- [17] 7.62x39mm Soviet: Low (HP, US Subsonic) + Mid (PS, PP) + High (BP, MAI AP)
    {
        id = "ammo_762x39_hp", family = "762x39", shellId = "shell_762x39", tier = "low", short = "7.62x39 HP",
        pen = 1.5, flesh = 1.42, shred = 0.55, blunt = 0.04, bleed = 0.52, wear = 0.95,
        rank = 2, weight = 16, worth = 12, anchor = "ammo_762x39", fallbackAnchor = "ak74_ammo",
        batch = { qty = 10, lead = 16, gp = 11, cap = 10, mat = "scrap_metal", matQty = 2, bench = 2, exp = 6, time = 8 },
        reload = { lead = 2, gp = 1, cap = 1, bench = 2 },
        loot = { 0.28, 5, 15, 22, 78 }, shop = { 55, 38, 23 }, trader = { 340, 2 },
        en = { "7.62x39mm Hunting HP", "Lead-core open-tip hollow-point 7.62x39mm hunting round. Hits unarmored beasts and bandits for +42% flesh damage and 52% bleed; deflected by Class 3+ plates." },
        ru = { "Патрон 7,62x39 мм HP (охотничий)", "Охотничий экспансивный патрон 7,62x39 мм для АКМ и СКС (+42% урона по плоти, 52% кровотечение)." },
        vi = { "Đạn 7.62x39mm HP (Đầu rỗng săn bắn)", "Đạn 7.62x39mm đầu rỗng dùng cho AKM, STV và SKS: +42% sát thương máu và 52% chảy máu lên mục tiêu không giáp." },
    },
    {
        id = "ammo_762x39_us", family = "762x39", shellId = "shell_762x39", tier = "low", short = "7.62x39 US",
        pen = 2.9, flesh = 1.14, shred = 0.92, blunt = 0.05, bleed = 0.32, wear = 0.85,
        rank = 3, weight = 19, worth = 15, anchor = "ammo_762x39", fallbackAnchor = "ak74_ammo",
        batch = { qty = 10, lead = 20, gp = 8, cap = 10, mat = "scrap_metal", matQty = 2, bench = 2, exp = 7, time = 9 },
        reload = { lead = 2, gp = 1, cap = 1, bench = 2 },
        loot = { 0.24, 5, 14, 20, 70 }, shop = { 55, 42, 23 }, trader = { 300, 2 },
        en = { "7.62x39mm US gzh (57-N-231U Subsonic)", "Green-black-tipped heavy 12.6g subsonic 7.62x39mm special load. Cuts barrel wear by 15% with boosted flesh shock (+14%) while piercing Class 3 armor." },
        ru = { "Патрон 7,62x39 мм УС гж (дозвуковой)", "Тяжёлый дозвуковой патрон 7,62x39 мм (снижает износ ствола на 15%, +14% по плоти, пробивает 3 класс)." },
        vi = { "Đạn 7.62x39mm US gzh (Cận âm)", "Đạn cận âm đầu nặng 57-N-231U của Liên Xô giúp giảm 15% độ mòn nòng, tăng 14% sát thương thịt và xuyên giáp cấp 3." },
    },
    {
        id = "ammo_762x39_pp", family = "762x39", shellId = "shell_762x39", tier = "mid", short = "7.62x39 PP",
        pen = 4.1, flesh = 0.96, shred = 1.18, blunt = 0.05, bleed = 0.26, wear = 1.12,
        rank = 4, weight = 16, worth = 20, anchor = "ammo_762x39", fallbackAnchor = "ak74_ammo",
        batch = { qty = 10, lead = 14, gp = 12, cap = 10, mat = "steel", matQty = 1, bench = 3, exp = 9, time = 10 },
        reload = { lead = 1, gp = 2, cap = 1, mat = "steel", matQty = 1, bench = 3 },
        loot = { 0.20, 5, 14, 18, 62 }, shop = { 48, 50, 24 }, trader = { 240, 3 },
        en = { "7.62x39mm PP gzh (7N27 Enhanced)", "Enhanced-penetration hardened steel-core 7.62x39mm cartridge. Overmatches GOST Class 4 plates reliably in STV-215/380, Type 81, and AKM rifles." },
        ru = { "Патрон 7,62x39 мм ПП гж (7Н27)", "Патрон повышенной пробиваемости 7,62x39 мм 7Н27 для STV-215/380, Type 81 и АКМ (пробивает 4 класс)." },
        vi = { "Đạn 7.62x39mm PP gzh (7N27 Xuyên tăng cường)", "Đạn lõi thép tôi cường lực 7N27 cỡ 7.62x39mm cho STV-215/380, Type 81 và AKM, xuyên thủng giáp cấp 4 ổn định." },
    },
    {
        id = "ammo_762x39_mai_ap", family = "762x39", shellId = "shell_762x39", tier = "high", short = "7.62 MAI AP",
        pen = 5.8, flesh = 0.84, shred = 1.42, blunt = 0.05, bleed = 0.22, wear = 1.45,
        rank = 5, weight = 16, worth = 34, anchor = "ammo_762x39", fallbackAnchor = "ak74_ammo",
        batch = { qty = 8, lead = 10, gp = 16, cap = 8, mat = "steel", matQty = 2, bench = 5, exp = 14, time = 13 },
        reload = { lead = 1, gp = 2, cap = 1, mat = "steel", matQty = 1, bench = 5 },
        loot = { 0.08, 3, 8, 12, 34 }, shop = { 32, 74, 26 }, trader = { 110, 3 },
        en = { "7.62x39mm MAI AP (Tungsten-Carbide)", "Experimental alloy tungsten-carbide armor-piercing 7.62x39mm cartridge with crimson/black sabot tip. Defeats GOST Class 5-6 plates with brutal armor shred and elevated barrel wear." },
        ru = { "Патрон 7,62x39 мм MAI AP (вольфрамовый)", "Бронебойный патрон 7,62x39 мм с сердечником из карбида вольфрама (пробивает 5-6 класс брони)." },
        vi = { "Đạn 7.62x39mm MAI AP (Lõi hợp kim vonfram)", "Đạn xuyên giáp tối thượng 7.62x39mm lõi vonfram-cacbua đâm xuyên cả giáp cấp 5-6 nhưng làm mòn nòng rất nhanh." },
    },

    -- [18] 9x39mm Subsonic: Low (KSO-9 FMJ) + Mid (SP-5 7N8) [ammo_9x39 = High SP-6 7N9]
    {
        id = "ammo_9x39_fmj", family = "9x39", shellId = "shell_9x39", tier = "low", short = "9x39 FMJ",
        pen = 1.8, flesh = 1.28, shred = 0.75, blunt = 0.05, bleed = 0.40, wear = 0.95,
        rank = 3, weight = 23, worth = 16, anchor = "ak74_ammo",
        batch = { qty = 10, lead = 18, gp = 9, cap = 10, mat = "scrap_metal", matQty = 2, bench = 3, exp = 7, time = 9 },
        reload = { lead = 2, gp = 1, cap = 1, bench = 3 },
        loot = { 0.20, 4, 12, 18, 60 }, shop = { 45, 44, 24 }, trader = { 240, 2 },
        en = { "9x39mm KSO-9 Lead FMJ", "Civilian lead-core subsonic 9x39mm cartridge. Economical suppressed round with +28% unarmored flesh transfer and lower barrel wear than SP-6." },
        ru = { "Патрон 9x39 мм КСО-9 FMJ", "Гражданский дозвуковой патрон 9x39 мм со свинцовым сердечником (+28% урона по плоти, бережёт ресурс глушителя)." },
        vi = { "Đạn 9x39mm FMJ (Lõi chì dân sự)", "Đạn cận âm 9x39mm lõi chì tiết kiệm cho VSS và AS Val (+28% sát thương máu, ít mòn nòng giảm thanh hơn SP-6)." },
    },
    {
        id = "ammo_9x39_sp5", family = "9x39", shellId = "shell_9x39", tier = "mid", short = "9x39 SP-5",
        pen = 3.6, flesh = 1.04, shred = 1.05, blunt = 0.05, bleed = 0.28, wear = 1.00, critBonus = 0.06,
        rank = 4, weight = 23, worth = 20, anchor = "ak74_ammo",
        batch = { qty = 10, lead = 16, gp = 10, cap = 10, mat = "metal_plate", matQty = 1, bench = 3, exp = 9, time = 10 },
        reload = { lead = 2, gp = 1, cap = 1, bench = 3 },
        loot = { 0.18, 4, 12, 18, 58 }, shop = { 45, 52, 25 }, trader = { 220, 3 },
        en = { "9x39mm SP-5 (7N8 Sniper Ball)", "Match-grade subsonic 9x39mm sniper cartridge developed for the VSS Vintorez (+6% crit chance, GOST Class 4 penetration)." },
        ru = { "Патрон 9x39 мм СП-5 (7Н8 снайперский)", "Дозвуковой снайперский патрон 9x39 мм для ВСС «Винторез» (+6% шанс крита, пробитие 4 класса)." },
        vi = { "Đạn 9x39mm SP-5 (7N8 Bắn tỉa)", "Đạn cận âm bắn tỉa chính xác cao cho VSS Vintorez (+6% chí mạng, xuyên giáp cấp 4)." },
    },

    -- [19] 7.62x51mm NATO: Low (Ultra Nosler) + Mid (M80) [ammo_762x51_nato = High M61 / M80A1]
    {
        id = "ammo_762x51_nosler", family = "762x51", shellId = "shell_762x51_nato", tier = "low", short = ".308 Nosler",
        pen = 1.6, flesh = 1.48, shred = 0.60, blunt = 0.06, bleed = 0.58, wear = 0.95,
        rank = 3, weight = 24, worth = 20, anchor = "mosin_ammo",
        batch = { qty = 8, lead = 16, gp = 14, cap = 8, mat = "scrap_metal", matQty = 2, bench = 3, exp = 8, time = 10 },
        reload = { lead = 2, gp = 2, cap = 1, bench = 3 },
        loot = { 0.18, 3, 10, 15, 58 }, shop = { 35, 48, 25 }, trader = { 200, 2 },
        en = { "7.62x51mm (.308) Ultra Nosler", "Polymer-tipped expanding .308 Winchester big-game hunting cartridge. Massive +48% flesh damage and 58% bleed against unarmored targets." },
        ru = { "Патрон 7,62x51 мм (.308) Ultra Nosler", "Охотничий экспансивный патрон .308 Win с полимерным наконечником (+48% урона по плоти, 58% кровотечение)." },
        vi = { "Đạn 7.62x51mm (.308) Ultra Nosler (Săn thú lớn)", "Đạn săn .308 Win mũi polymer nở cực mạnh (+48% sát thương máu và 58% chảy máu lên mục tiêu không giáp)." },
    },
    {
        id = "ammo_762x51_m80", family = "762x51", shellId = "shell_762x51_nato", tier = "mid", short = "7.62 M80",
        pen = 4.0, flesh = 1.02, shred = 1.10, blunt = 0.06, bleed = 0.30, wear = 1.00,
        rank = 4, weight = 25, worth = 22, anchor = "mosin_ammo",
        batch = { qty = 8, lead = 15, gp = 15, cap = 8, mat = "metal_plate", matQty = 1, bench = 3, exp = 9, time = 10 },
        reload = { lead = 2, gp = 2, cap = 1, bench = 3 },
        loot = { 0.22, 4, 10, 16, 65 }, shop = { 40, 52, 25 }, trader = { 220, 3 },
        en = { "7.62x51mm NATO M80 Ball", "Standard 147-grain NATO full-power rifle & GPMG ball cartridge. Solid GOST Class 4 penetration and balanced stopping power." },
        ru = { "Патрон 7,62x51 мм НАТО M80", "Стандартный винтовочно-пулемётный оболочечный патрон НАТО 7,62x51 мм (пробитие 4 класса)." },
        vi = { "Đạn 7.62x51mm NATO M80 (Tiêu chuẩn)", "Đạn súng trường/đại liên toàn lực chuẩn NATO xuyên giáp cấp 4 ổn định." },
    },

    -- [20] 7.62x54mmR Russian: Low (SP BT) + High (BS 7N37) [mosin_ammo = Mid LPS gzh]
    {
        id = "ammo_762x54r_spbt", family = "762x54r", shellId = "mosin_shell", tier = "low", short = "54R SP BT",
        pen = 1.9, flesh = 1.45, shred = 0.65, blunt = 0.06, bleed = 0.56, wear = 0.95,
        rank = 2, weight = 24, worth = 15, anchor = "mosin_ammo",
        batch = { qty = 8, lead = 16, gp = 13, cap = 8, mat = "scrap_metal", matQty = 2, bench = 2, exp = 7, time = 9 },
        reload = { lead = 2, gp = 2, cap = 1, bench = 2 },
        loot = { 0.24, 4, 12, 18, 70 }, shop = { 45, 42, 24 }, trader = { 280, 2 },
        en = { "7.62x54mmR SP BT (Hunting Soft-Point)", "Exposed-lead boat-tail hunting 7.62x54mmR round for Mosin, SVT-40, and SVD. Deals +45% flesh damage and heavy bleeding on unarmored beasts." },
        ru = { "Патрон 7,62x54 мм R SP BT (полуоболочка)", "Охотничий полуоболочечный патрон 7,62x54 мм R (+45% урона по плоти для охоты на крупного зверя и мутантов)." },
        vi = { "Đạn 7.62x54mmR SP BT (Đầu chì mềm săn thú)", "Đạn săn 7.62x54mmR đầu chì hở cho Mosin, SVT-40 và SVD (+45% sát thương máu lên gấu, quái và kẻ không giáp)." },
    },
    {
        id = "ammo_762x54r_7n37", family = "762x54r", shellId = "mosin_shell", tier = "high", short = "54R 7N37 BS",
        pen = 6.3, flesh = 0.85, shred = 1.35, blunt = 0.07, bleed = 0.25, wear = 1.40,
        rank = 5, weight = 25, worth = 34, anchor = "mosin_ammo",
        batch = { qty = 6, lead = 8, gp = 18, cap = 6, mat = "titan", matQty = 1, bench = 5, exp = 15, time = 14 },
        reload = { lead = 1, gp = 3, cap = 1, mat = "steel", matQty = 1, bench = 5 },
        loot = { 0.12, 3, 8, 12, 42 }, shop = { 25, 72, 27 }, trader = { 120, 3 },
        en = { "7.62x54mmR BS gzh (7N37 Tungsten AP)", "Modern Russian tungsten-carbide core sniper/MG armor-piercing round. Punches straight through GOST Class 6 assault plates into vital HP!" },
        ru = { "Патрон 7,62x54 мм R БС гж (7Н37)", "Снайперский бронебойный патрон 7,62x54 мм R с вольфрамовым сердечником. Насквозь пробивает штурмовую броню 6 класса!" },
        vi = { "Đạn 7.62x54mmR BS 7N37 (Lõi Vonfram xuyên giáp cấp 6)", "Đạn bắn tỉa/đại liên lõi hợp kim vonfram tối tân của Nga, đục xuyên thẳng qua giáp hạng nặng cấp 6 trừ trực tiếp vào máu!" },
    },

    -- [21] 12.7x55mm STs-130: Low (PS12A Aluminum) + Mid (PS12) [ammo_127x55_ps12b = High PS12B AP]
    {
        id = "ammo_127x55_ps12a", family = "127x55", shellId = "shell_127x55", tier = "low", short = "12.7 PS12A",
        pen = 0.8, flesh = 1.62, shred = 0.40, blunt = 0.04, bleed = 0.68, wear = 0.90,
        rank = 4, weight = 26, worth = 24, anchor = "mosin_ammo",
        batch = { qty = 8, lead = 6, gp = 12, cap = 8, mat = "aluminium", matQty = 2, bench = 4, exp = 10, time = 10 },
        reload = { lead = 1, gp = 2, cap = 1, bench = 4 },
        loot = { 0.14, 3, 8, 12, 48 }, shop = { 30, 56, 26 }, trader = { 140, 3 },
        en = { "12.7x55mm PS12A (Aluminum Core)", "Lightweight 7-gram aluminum-core FSB close-quarters load for RSh-12 and ASh-12. Massive +62% unarmored flesh shockwave; stops dead on Class 2+ vests." },
        ru = { "Патрон 12,7x55 мм ПС12А (алюминиевый)", "Лёгкая алюминиевая пуля ЦСН ФСБ для РШ-12 и АШ-12 (+62% урона по незащищённым целям, почти не пробивает броню)." },
        vi = { "Đạn 12.7x55mm PS12A (Lõi nhôm siêu sát thương thịt)", "Đạn lõi nhôm 7g đặc nhiệm FSB cho RSh-12 và ASh-12: gây +62% sát thương máu khủng khiếp lên mục tiêu không giáp, dừng hẳn trên giáp." },
    },
    {
        id = "ammo_127x55_ps12", family = "127x55", shellId = "shell_127x55", tier = "mid", short = "12.7 PS12",
        pen = 2.9, flesh = 1.15, shred = 1.10, blunt = 0.08, bleed = 0.42, wear = 1.00,
        rank = 4, weight = 46, worth = 26, anchor = "mosin_ammo",
        batch = { qty = 8, lead = 20, gp = 12, cap = 8, mat = "metal_plate", matQty = 1, bench = 4, exp = 11, time = 11 },
        reload = { lead = 3, gp = 2, cap = 1, bench = 4 },
        loot = { 0.16, 3, 8, 12, 52 }, shop = { 30, 60, 26 }, trader = { 150, 3 },
        en = { "12.7x55mm PS12 (33g Heavy Subsonic)", "Heavy 33-gram lead-core subsonic 12.7x55mm cartridge. Hits hard with Class 3 penetration and heavy blunt force." },
        ru = { "Патрон 12,7x55 мм ПС12 (тяжёлый дозвуковой)", "Тяжёлая 33-граммовая дозвуковая пуля 12,7x55 мм (пробитие 3 класса и мощный удар)." },
        vi = { "Đạn 12.7x55mm PS12 (Đầu chì nặng 33g cận âm)", "Đạn cận âm đầu chì nặng 33g cho RSh-12 và ASh-12, xuyên giáp cấp 3 kèm chấn động mạnh." },
    },

    -- [22] .338 Lapua Magnum: Low (TAC-X) + High (AP Tungsten) [ammo_338_lapua = Mid FMJ]
    {
        id = "ammo_338_tacx", family = "338lapua", shellId = "shell_338_lapua", tier = "low", short = ".338 TAC-X",
        pen = 1.8, flesh = 1.65, shred = 0.70, blunt = 0.08, bleed = 0.72, wear = 1.00,
        rank = 5, weight = 43, worth = 38, anchor = "mosin_ammo",
        batch = { qty = 5, lead = 12, gp = 18, cap = 5, mat = "metal_plate", matQty = 2, bench = 4, exp = 13, time = 12 },
        reload = { lead = 2, gp = 3, cap = 1, bench = 4 },
        loot = { 0.10, 2, 6, 8, 38 }, shop = { 20, 72, 27 }, trader = { 90, 3 },
        en = { ".338 Lapua Magnum TAC-X", "Barnes TAC-X monolithic expanding copper hollow-point .338 Lapua load. Catastrophic +65% flesh damage capable of one-shotting unarmored bosses and giant mutants." },
        ru = { "Патрон .338 Lapua Magnum TAC-X", "Медная экспансивная охотничья пуля .338 Lapua Magnum (+65% урона по плоти — сокрушает боссов без брони)." },
        vi = { "Đạn .338 Lapua Magnum TAC-X (Đồng nở săn trùm)", "Đạn săn đồng nguyên khối nở 4 cánh .338 Lapua gây +65% sát thương máu, hạ gục trùm không giáp và quái khổng lồ cực lẹ." },
    },
    {
        id = "ammo_338_ap", family = "338lapua", shellId = "shell_338_lapua", tier = "high", short = ".338 AP",
        pen = 6.6, flesh = 0.90, shred = 1.50, blunt = 0.10, bleed = 0.35, wear = 1.45,
        rank = 5, weight = 46, worth = 52, anchor = "mosin_ammo",
        batch = { qty = 5, lead = 8, gp = 22, cap = 5, mat = "titan", matQty = 2, bench = 5, exp = 18, time = 15 },
        reload = { lead = 1, gp = 4, cap = 1, mat = "titan", matQty = 1, bench = 5 },
        loot = { 0.07, 2, 5, 6, 30 }, shop = { 15, 95, 28 }, trader = { 60, 3 },
        en = { ".338 Lapua Magnum Tungsten AP", "Military tungsten-carbide core 8.6x70mm sniper round. Obliterates GOST Class 6 heavy assault armor on the first shot!" },
        ru = { "Патрон .338 Lapua Magnum AP (вольфрам)", "Военный бронебойный патрон 8,6x70 мм с вольфрамовым сердечником. Прошивает 6 класс брони с первого выстрела!" },
        vi = { "Đạn .338 Lapua Magnum AP (Lõi Vonfram tối thượng)", "Đạn bắn tỉa quân dụng lõi vonfram 8.6x70mm xuyên thủng hoàn toàn giáp hạng nặng cấp 6 ngay phát đầu tiên!" },
    },

    -- [23] .50 BMG (12.7x99mm): Low (BHP / A-MAX) + Mid (M33 Ball) [ammo_50_bmg_m21 = High M903 SLAP / M21]
    {
        id = "ammo_50_bmg_hp", family = "50bmg", shellId = "shell_50_bmg_m21", tier = "low", short = ".50 BHP",
        pen = 3.2, flesh = 1.45, shred = 1.10, blunt = 0.10, bleed = 0.65, wear = 1.00,
        rank = 5, weight = 112, worth = 42, anchor = "mosin_ammo",
        batch = { qty = 4, lead = 18, gp = 22, cap = 4, mat = "metal_plate", matQty = 2, bench = 4, exp = 14, time = 13 },
        reload = { lead = 4, gp = 4, cap = 1, bench = 4 },
        loot = { 0.08, 2, 5, 6, 32 }, shop = { 15, 80, 28 }, trader = { 70, 3 },
        en = { ".50 BMG Match BHP / A-MAX", "750-grain match polymer-tip/hollow-point .50 BMG anti-personnel sniper load (+45% unarmored flesh damage for M82A1 and AK-50)." },
        ru = { "Патрон .50 BMG BHP / A-MAX", "Целевой экспансивный снайперский патрон 12,7x99 мм (+45% урона по живой силе для M82A1 и AK-50)." },
        vi = { "Đạn .50 BMG BHP / A-MAX (Bắn tỉa sát thương thịt)", "Đạn bắn tỉa 750-grain đầu nở .50 BMG gây +45% sát thương máu cực đại cho M82A1 và AK-50." },
    },
    {
        id = "ammo_50_bmg_m33", family = "50bmg", shellId = "shell_50_bmg_m21", tier = "mid", short = ".50 M33",
        pen = 4.9, flesh = 1.05, shred = 1.35, blunt = 0.10, bleed = 0.42, wear = 1.05,
        rank = 5, weight = 114, worth = 46, anchor = "mosin_ammo",
        batch = { qty = 4, lead = 16, gp = 24, cap = 4, mat = "steel", matQty = 2, bench = 5, exp = 15, time = 14 },
        reload = { lead = 3, gp = 4, cap = 1, mat = "steel", matQty = 1, bench = 5 },
        loot = { 0.09, 2, 5, 6, 35 }, shop = { 15, 88, 28 }, trader = { 75, 3 },
        en = { ".50 BMG M33 Ball", "Standard US military 660-grain FMJ .50 BMG heavy machine gun & anti-materiel ball load (GOST Class 5 penetration)." },
        ru = { "Патрон .50 BMG M33 Ball", "Стандартный армейский оболочечный патрон 12,7x99 мм (.50 BMG) — пробитие 5 класса брони." },
        vi = { "Đạn .50 BMG M33 Ball (Quân dụng tiêu chuẩn)", "Đạn bọc đồng tiêu chuẩn quân đội Mỹ 12.7x99mm xuyên giáp cấp 5 ổn định." },
    },

    -- [24] 12.7x108mm Soviet Heavy: Mid (BZT-44M API-T) + Sniper (7N34) [ammo_127x108 = High B-32 API; NO civilian HP in reality!]
    {
        id = "ammo_127x108_bzt", family = "127x108", shellId = "shell_127x108", tier = "mid", short = "12.7 BZT-44",
        pen = 5.2, flesh = 1.05, shred = 1.35, blunt = 0.10, bleed = 0.38, wear = 1.25, ignite = true,
        rank = 5, weight = 128, worth = 46, anchor = "ammo_127x108", fallbackAnchor = "mosin_ammo",
        batch = { qty = 4, lead = 14, gp = 26, cap = 4, mat = "steel", matQty = 2, bench = 5, exp = 15, time = 14 },
        reload = { lead = 3, gp = 4, cap = 1, mat = "steel", matQty = 1, bench = 5 },
        loot = { 0.08, 2, 5, 6, 32 }, shop = { 15, 88, 28 }, trader = { 70, 3 },
        en = { "12.7x108mm BZT-44M (API-T)", "Soviet Armor-Piercing Incendiary Tracer heavy cartridge for SBT-12M7, KSVK/ASVK, and QBU-10. Pierces GOST Class 5 armor and ignites targets on impact." },
        ru = { "Патрон 12,7x108 мм БЗТ-44М (БЗТ)", "Бронебойно-зажигательно-трассирующий патрон 12,7x108 мм. Пробивает 5 класс брони и поджигает цель." },
        vi = { "Đạn 12.7x108mm BZT-44M (Xuyên giáp cháy vạch đường)", "Đạn trọng liên xuyên giáp gây cháy vạch đường cho SBT-12M7, KSVK và QBU-10: xuyên giáp cấp 5 và đốt cháy mục tiêu." },
    },
    {
        id = "ammo_127x108_7n34", family = "127x108", shellId = "shell_127x108", tier = "high", short = "12.7 7N34",
        pen = 6.1, flesh = 1.14, shred = 1.50, blunt = 0.11, bleed = 0.45, wear = 1.20, critBonus = 0.12,
        rank = 5, weight = 134, worth = 58, anchor = "ammo_127x108", fallbackAnchor = "mosin_ammo",
        batch = { qty = 4, lead = 18, gp = 24, cap = 4, mat = "steel", matQty = 2, bench = 5, exp = 16, time = 15 },
        reload = { lead = 4, gp = 4, cap = 1, mat = "steel", matQty = 1, bench = 5 },
        loot = { 0.07, 2, 5, 6, 28 }, shop = { 15, 92, 28 }, trader = { 60, 3 },
        en = { "12.7x108mm 7N34 Sniper (Match AP)", "Precision 59g 7N34 anti-materiel sniper match cartridge built for long-range rifles like the SBT-12M7 and KSVK (+12% crit, GOST Class 6 AP)." },
        ru = { "Патрон 12,7x108 мм 7Н34 Снайперский", "Снайперский бронебойный патрон повышенной точности 12,7x108 мм 7Н34 для SBT-12M7 и КСВК (+12% крит, пробивает 6 класс)." },
        vi = { "Đạn 12.7x108mm 7N34 Sniper (Bắn tỉa công phá)", "Đạn bắn tỉa hạng nặng độ chính xác cao 7N34 cỡ 12.7x108mm dành riêng cho súng công phá SBT-12M7 và KSVK (+12% chí mạng, xuyên giáp cấp 6)." },
    },

    -- [25] 40x46mm LV Grenade: M406 HE Frag + M576 MP-APERS Buckshot [ammo_40x46_he = M433 HEDP]
    {
        id = "ammo_40x46_m406", family = "40x46", shellId = "shell_40x46_he", tier = "low", short = "40mm M406 HE",
        pen = 2.0, flesh = 1.28, shred = 1.00, blunt = 0.12, bleed = 0.55, wear = 1.00,
        rank = 4, weight = 230, worth = 45, anchor = "rpg7_ammo",
        batch = { qty = 3, lead = 12, gp = 24, cap = 3, mat = "aluminium", matQty = 2, bench = 4, exp = 14, time = 14 },
        reload = { lead = 3, gp = 6, cap = 1, bench = 4 },
        loot = { 0.09, 1, 3, 4, 30 }, shop = { 12, 80, 27 }, trader = { 55, 3 },
        en = { "40x46mm M406 HE Frag", "Gold-domed 40x46mm high-explosive fragmentation round with a notched steel wire coil (+28% anti-personnel blast lethality across groups)." },
        ru = { "Выстрел 40x46 мм M406 ОФ", "Осколочно-фугасная граната 40x46 мм с золотым куполом (+28% осколочного урона по пехоте и мутантам)." },
        vi = { "Đạn phóng lựu 40x46mm M406 HE (Nổ mảnh)", "Đạn phóng lựu 40mm chóp vàng văng mảnh thép sát thương diện rộng (+28% sát thương máu lên đám đông)." },
    },
    {
        id = "ammo_40x46_m576", family = "40x46", shellId = "shell_40x46_he", tier = "mid", short = "40mm M576 Buck",
        pen = 1.4, flesh = 1.45, shred = 0.85, blunt = 0.08, bleed = 0.65, wear = 0.95,
        cone = true, rangeOverride = 3, disableExplosion = true,
        rank = 4, weight = 215, worth = 40, anchor = "rpg7_ammo",
        batch = { qty = 3, lead = 20, gp = 16, cap = 3, mat = "aluminium", matQty = 2, bench = 4, exp = 12, time = 12 },
        reload = { lead = 5, gp = 4, cap = 1, bench = 4 },
        loot = { 0.09, 1, 3, 4, 30 }, shop = { 12, 72, 27 }, trader = { 60, 3 },
        en = { "40x46mm M576 MP-APERS Buckshot", "Close-quarters 40mm canister shell packed with twenty heavy pellets. Turns the M79 and Milkor M32 into a devastating 3-tile super-shotgun with zero self-splash!" },
        ru = { "Выстрел 40x46 мм M576 (картечный)", "Картечный 40-мм выстрел ближнего боя для M79 и M32. Накрывает конус 3 клеток без риска подорвать себя в упор!" },
        vi = { "Đạn phóng lựu 40x46mm M576 (Chùm bi ghém cận chiến)", "Đạn ống ghém 40mm biến súng phóng lựu M79 và M32 thành siêu shotgun quét nón 3 ô cực mạnh mà không lo nổ lan trúng bản thân!" },
    },

    -- [26] .22 LR: Low+ (CCI Stinger CPHP) [Capped at Low Tier — zero AP exists in reality!]
    {
        id = "ammo_22_lr_stinger", family = "22lr", shellId = "shell_22_lr", tier = "low", short = ".22 Stinger",
        pen = 0.2, flesh = 1.35, shred = 0.25, blunt = 0.01, bleed = 0.35, wear = 1.00, critBonus = 0.10,
        rank = 1, weight = 4, worth = 5, anchor = "tt_ammo",
        batch = { qty = 20, lead = 10, gp = 6, cap = 20, mat = "scrap_metal", matQty = 1, bench = 1, exp = 3, time = 6 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 1 },
        loot = { 0.20, 10, 25, 35, 70 }, shop = { 90, 28, 19 }, trader = { 500, 2 },
        en = { ".22 LR CCI Stinger (Hyper-Velocity HP)", "Nickel-cased hyper-velocity copper-plated hollow-point .22 LR load (+35% flesh damage, +10% crit on small game & unarmored heads; zero armor penetration)." },
        ru = { "Патрон .22 LR CCI Stinger (экспансивный)", "Высокоскоростной мелкокалиберный патрон .22 LR (+35% урона по плоти, +10% шанс крита, не пробивает броню)." },
        vi = { "Đạn .22 LR CCI Stinger (Đầu rỗng siêu tốc)", "Đạn lửa vành .22 LR vỏ niken đầu rỗng tốc độ cao (+35% sát thương máu, +10% chí mạng lên thú nhỏ & đầu không đội mũ)." },
    },
}

-- Ballistic profiles for the 31 base ammo IDs already registered in `realistic_calibers`
local EXISTING_BALLISTICS = {
    pm_ammo               = { family = "9x18",     shellId = "pm_shell",            tier = "mid",  short = "9x18 Pst",     pen = 1.6, flesh = 1.00, shred = 0.90, blunt = 0.03, bleed = 0.20, wear = 1.00 },
    tt_ammo               = { family = "762x25",   shellId = "tt_shell",            tier = "high", short = "7.62 Pst",     pen = 2.5, flesh = 0.96, shred = 1.05, blunt = 0.04, bleed = 0.20, wear = 1.05 },
    nagant_ammo           = { family = "762x38r",  shellId = "nagant_shell",        tier = "mid",  short = "7.62R FMJ",    pen = 1.3, flesh = 1.00, shred = 0.80, blunt = 0.03, bleed = 0.18, wear = 1.00 },
    ammo_763x25_mauser    = { family = "763x25",   shellId = "shell_763x25_mauser", tier = "mid",  short = "7.63 FMJ",     pen = 1.8, flesh = 1.00, shred = 0.90, blunt = 0.04, bleed = 0.22, wear = 1.00 },
    ammo_32_acp           = { family = "32acp",    shellId = "shell_32_acp",        tier = "mid",  short = ".32 FMJ",      pen = 1.3, flesh = 1.00, shred = 0.80, blunt = 0.02, bleed = 0.18, wear = 1.00 },
    ammo_9x19_nato        = { family = "9x19",     shellId = "shell_9x19_nato",     tier = "high", short = "9x19 7N31",    pen = 3.8, flesh = 0.88, shred = 1.20, blunt = 0.04, bleed = 0.20, wear = 1.30 },
    ammo_45_acp           = { family = "45acp",    shellId = "shell_45_acp",        tier = "high", short = ".45 AP",       pen = 3.4, flesh = 0.90, shred = 1.20, blunt = 0.05, bleed = 0.22, wear = 1.25 },
    ammo_357_magnum       = { family = "357mag",   shellId = "shell_357_magnum",    tier = "low",  short = ".357 JHP",     pen = 1.4, flesh = 1.42, shred = 0.60, blunt = 0.05, bleed = 0.50, wear = 0.95 },
    ammo_50_ae            = { family = "50ae",     shellId = "shell_50_ae",         tier = "low",  short = ".50 AE JHP",   pen = 1.8, flesh = 1.48, shred = 0.70, blunt = 0.06, bleed = 0.58, wear = 1.00 },
    ammo_57x28_nato       = { family = "57x28",    shellId = "shell_57x28_nato",    tier = "high", short = "5.7 SS190",    pen = 3.8, flesh = 0.88, shred = 1.15, blunt = 0.03, bleed = 0.20, wear = 1.15 },
    shotgun_ammo          = { family = "12g",      shellId = "shotgun_shell",       tier = "low",  short = "12G Buck",     pen = 1.0, flesh = 1.28, shred = 0.75, blunt = 0.04, bleed = 0.45, wear = 1.00, cone = true,  rangeOverride = 2 },
    ammo_12g_nato         = { family = "12g",      shellId = "shell_12g_nato",      tier = "high", short = "12G AP-20",    pen = 4.2, flesh = 0.98, shred = 1.40, blunt = 0.07, bleed = 0.35, wear = 1.20, cone = false, rangeOverride = 4, critBonus = 0.12 },
    ammo_23x75r           = { family = "23x75r",   shellId = "shell_23x75r",        tier = "mid",  short = "23mm Shrap25", pen = 1.6, flesh = 1.35, shred = 0.95, blunt = 0.06, bleed = 0.55, wear = 1.00, cone = true,  rangeOverride = 3 },
    ammo_366_tkm_ap       = { family = "366tkm",   shellId = "shell_366_tkm_ap",    tier = "high", short = ".366 AP-M",    pen = 4.2, flesh = 0.95, shred = 1.35, blunt = 0.06, bleed = 0.30, wear = 1.45 },
    ak74_ammo             = { family = "545x39",   shellId = "ak74_shell",          tier = "mid",  short = "5.45 PS",      pen = 2.8, flesh = 1.00, shred = 1.00, blunt = 0.04, bleed = 0.22, wear = 1.00 },
    ammo_545x39_7n40      = { family = "545x39",   shellId = "shell_545x39_7n40",   tier = "high", short = "5.45 7N40",    pen = 5.1, flesh = 0.85, shred = 1.30, blunt = 0.04, bleed = 0.20, wear = 1.30 },
    ammo_556x45_nato      = { family = "556x45",   shellId = "shell_556x45_nato",   tier = "high", short = "5.56 M995",    pen = 5.2, flesh = 0.84, shred = 1.30, blunt = 0.04, bleed = 0.20, wear = 1.35 },
    ammo_58x42            = { family = "58x42",    shellId = "shell_58x42",         tier = "mid",  short = "5.8 DBP87",    pen = 3.3, flesh = 1.00, shred = 1.05, blunt = 0.04, bleed = 0.24, wear = 1.00 },
    ammo_762x39           = { family = "762x39",   shellId = "shell_762x39",        tier = "mid",  short = "7.62x39 PS",   pen = 3.3, flesh = 1.00, shred = 1.05, blunt = 0.05, bleed = 0.28, wear = 1.00 },
    ammo_762x39_bp        = { family = "762x39",   shellId = "shell_762x39_bp",     tier = "high", short = "7.62x39 BP",   pen = 4.8, flesh = 0.88, shred = 1.35, blunt = 0.05, bleed = 0.24, wear = 1.35 },
    ammo_9x39             = { family = "9x39",     shellId = "shell_9x39",          tier = "high", short = "9x39 SP-6",    pen = 5.0, flesh = 0.88, shred = 1.35, blunt = 0.05, bleed = 0.26, wear = 1.30 },
    ammo_762x51_nato      = { family = "762x51",   shellId = "shell_762x51_nato",   tier = "high", short = "7.62 M61",     pen = 6.1, flesh = 0.86, shred = 1.40, blunt = 0.07, bleed = 0.25, wear = 1.35 },
    mosin_ammo            = { family = "762x54r",  shellId = "mosin_shell",         tier = "mid",  short = "54R LPS",      pen = 4.1, flesh = 1.00, shred = 1.15, blunt = 0.06, bleed = 0.30, wear = 1.00 },
    ammo_1075x58r         = { family = "1075x58r", shellId = "shell_1075x58r",      tier = "low",  short = "10.75 Lead",   pen = 1.2, flesh = 1.45, shred = 0.55, blunt = 0.08, bleed = 0.55, wear = 1.00 },
    ammo_127x55_ps12b     = { family = "127x55",   shellId = "shell_127x55",        tier = "high", short = "12.7 PS12B",   pen = 4.8, flesh = 0.92, shred = 1.35, blunt = 0.08, bleed = 0.32, wear = 1.30 },
    ammo_338_lapua        = { family = "338lapua", shellId = "shell_338_lapua",     tier = "mid",  short = ".338 FMJ",     pen = 4.6, flesh = 1.05, shred = 1.25, blunt = 0.08, bleed = 0.40, wear = 1.05 },
    ammo_50_bmg_m21       = { family = "50bmg",    shellId = "shell_50_bmg_m21",    tier = "high", short = ".50 SLAP/M21", pen = 6.8, flesh = 0.92, shred = 1.65, blunt = 0.12, bleed = 0.40, wear = 1.45, breakCover = true },
    ammo_127x108          = { family = "127x108",  shellId = "shell_127x108",       tier = "high", short = "12.7 B-32",    pen = 6.7, flesh = 0.94, shred = 1.65, blunt = 0.12, bleed = 0.42, wear = 1.45, breakCover = true, ignite = true },
    ammo_40x46_he         = { family = "40x46",    shellId = "shell_40x46_he",      tier = "high", short = "40mm M433",    pen = 4.8, flesh = 1.05, shred = 1.50, blunt = 0.12, bleed = 0.45, wear = 1.10, breakCover = true },
    ammo_22_lr            = { family = "22lr",     shellId = "shell_22_lr",         tier = "low",  short = ".22 LRN",      pen = 0.4, flesh = 1.05, shred = 0.30, blunt = 0.01, bleed = 0.18, wear = 0.90 },
    ammo_473x33_caseless  = { family = "473x33",   shellId = nil,                   tier = "mid",  short = "4.73 DM11",    pen = 3.4, flesh = 1.00, shred = 1.05, blunt = 0.04, bleed = 0.24, wear = 1.00 },
}

-- Ordered cycle lists for every Caliber Family (Low -> Mid -> High, or tactical shell lineup)
local FAMILY_ORDERS = {
    ["9x18"]     = { "ammo_9x18_sp7", "pm_ammo", "ammo_9x18_pbm" },
    ["762x25"]   = { "ammo_762x25_lrnpc", "ammo_762x25_fmj43", "ammo_762x25_pt", "tt_ammo" },
    ["762x38r"]  = { "ammo_762x38r_lead", "nagant_ammo" },
    ["763x25"]   = { "ammo_763x25_jhp", "ammo_763x25_mauser" },
    ["32acp"]    = { "ammo_32_acp_jhp", "ammo_32_acp" },
    ["9x19"]     = { "ammo_9x19_rip", "ammo_9x19_m882", "ammo_9x19_ap63", "ammo_9x19_nato" },
    ["45acp"]    = { "ammo_45_acp_rip", "ammo_45_acp_fmj", "ammo_45_acp" },
    ["357mag"]   = { "ammo_357_magnum", "ammo_357_fmj" },
    ["50ae"]     = { "ammo_50_ae", "ammo_50_ae_copper" },
    ["57x28"]    = { "ammo_57x28_r37f", "ammo_57x28_ss197", "ammo_57x28_nato" },
    ["12g"]      = { "shotgun_ammo", "ammo_12g_rip", "ammo_12g_flechette", "ammo_12g_poleva", "ammo_12g_nato", "ammo_12g_dragons_breath" },
    ["23x75r"]   = { "ammo_23x75r", "ammo_23x75r_barrikada", "ammo_23x75r_zvezda" },
    ["366tkm"]   = { "ammo_366_geksa", "ammo_366_fmj", "ammo_366_tkm_ap" },
    ["545x39"]   = { "ammo_545x39_hp", "ak74_ammo", "ammo_545x39_7n40" },
    ["556x45"]   = { "ammo_556x45_warmageddon", "ammo_556x45_m855", "ammo_556x45_nato" },
    ["58x42"]    = { "ammo_58x42_dbx95", "ammo_58x42", "ammo_58x42_dbp191", "ammo_58x42_dvx12", "ammo_58x42_dvc12" },
    ["762x39"]   = { "ammo_762x39_hp", "ammo_762x39_us", "ammo_762x39", "ammo_762x39_pp", "ammo_762x39_bp", "ammo_762x39_mai_ap" },
    ["9x39"]     = { "ammo_9x39_fmj", "ammo_9x39_sp5", "ammo_9x39" },
    ["762x51"]   = { "ammo_762x51_nosler", "ammo_762x51_m80", "ammo_762x51_nato" },
    ["762x54r"]  = { "ammo_762x54r_spbt", "mosin_ammo", "ammo_762x54r_7n37" },
    ["1075x58r"] = { "ammo_1075x58r" },
    ["127x55"]   = { "ammo_127x55_ps12a", "ammo_127x55_ps12", "ammo_127x55_ps12b" },
    ["338lapua"] = { "ammo_338_tacx", "ammo_338_lapua", "ammo_338_ap" },
    ["50bmg"]    = { "ammo_50_bmg_hp", "ammo_50_bmg_m33", "ammo_50_bmg_m21" },
    ["127x108"]  = { "ammo_127x108_bzt", "ammo_127x108_7n34", "ammo_127x108" },
    ["40x46"]    = { "ammo_40x46_m406", "ammo_40x46_he", "ammo_40x46_m576" },
    ["22lr"]     = { "ammo_22_lr", "ammo_22_lr_stinger" },
    ["473x33"]   = { "ammo_473x33_caseless" },
}

local BALLISTICS = {}
local NEW_BY_ID = {}
local RECIPE_TO_AMMO = {}
local AMMO_TO_FAMILY = {}

for id, b in pairs(EXISTING_BALLISTICS) do
    BALLISTICS[id] = b
    AMMO_TO_FAMILY[id] = b.family
end
for _, d in ipairs(NEW_AMMO_DEFS) do
    NEW_BY_ID[d.id] = d
    AMMO_TO_FAMILY[d.id] = d.family
    RECIPE_TO_AMMO[d.id] = d.id
    RECIPE_TO_AMMO[d.id .. "_reload"] = d.id
    BALLISTICS[d.id] = {
        family = d.family, shellId = d.shellId, tier = d.tier, short = d.short,
        pen = d.pen, flesh = d.flesh, shred = d.shred, blunt = d.blunt,
        bleed = d.bleed, wear = d.wear, cone = d.cone, rangeOverride = d.rangeOverride,
        critBonus = d.critBonus, cripple = d.cripple, multiBleed = d.multiBleed,
        ignite = d.ignite, breakCover = d.breakCover, flashStun = d.flashStun,
        disableExplosion = d.disableExplosion,
    }
end

local HC = {
    retained = {},
    weaponBase = {},
    weaponAmmoChoice = {},
    activeFamilies = {},
    activeAmmoIds = {},
    hiddenAmmoIds = {},
    shotCtx = nil,
    stats = { penetrations = 0, stopped = 0, fleshHits = 0, switches = 0, battleSwitches = 0 },
}

-- =============================================================================
-- 2. CROSS-PLATFORM CUSTOM ASSET OVERLAY (44 x 170x167 RGBA PNGs)
-- =============================================================================
do
    local ASSET_MAP = {
        ["sound/android/weapon/rc_ammo_load.ogg"] = "mods/realistic_calibers_hardcore/sounds/rc_ammo_load.ogg",
    }
    for _, d in ipairs(NEW_AMMO_DEFS) do
        ASSET_MAP["image/items/" .. d.id .. ".png"] = "mods/" .. MOD_ID .. "/assets/" .. d.id .. ".png"
    end

    local function normPath(p)
        if type(p) ~= "string" then return nil end
        return (p:gsub("\\", "/"):gsub("^/+", ""))
    end

    local origPFF = (type(system) == "table" and type(system.pathForFile) == "function") and system.pathForFile or nil

    local function readable(absP)
        if type(absP) ~= "string" or absP == "" then return false end
        local fh = io.open(absP, "rb")
        if fh then fh:close() return true end
        return false
    end

    local function resolve(vp)
        if not origPFF or type(system) ~= "table" then return nil, nil, nil end
        local rel = ASSET_MAP[normPath(vp) or ""]
        if not rel then return nil, nil, nil end
        local dirs = {}
        if system.DocumentsDirectory ~= nil then dirs[#dirs + 1] = system.DocumentsDirectory end
        if system.ResourceDirectory ~= nil then dirs[#dirs + 1] = system.ResourceDirectory end
        for i = 1, #dirs do
            local full = origPFF(rel, dirs[i])
            if readable(full) then return rel, dirs[i], full end
        end
        return nil, nil, nil
    end

    local function installAudioOverlay()
        if _G["__" .. MOD_ID .. "_audio_overlay"] then return end
        if type(audio) ~= "table" or not origPFF then return end
        _G["__" .. MOD_ID .. "_audio_overlay"] = true
        if type(audio.loadSound) == "function" then
            local origLoadSound = audio.loadSound
            audio.loadSound = function(filename, baseDir)
                local rel, dir = resolve(filename)
                if rel then return origLoadSound(rel, dir) end
                return origLoadSound(filename, baseDir)
            end
        end
        if type(audio.loadStream) == "function" then
            local origLoadStream = audio.loadStream
            audio.loadStream = function(filename, baseDir)
                local rel, dir = resolve(filename)
                if rel then return origLoadStream(rel, dir) end
                return origLoadStream(filename, baseDir)
            end
        end
    end

    local function installOverlay()
        if _G["__" .. MOD_ID .. "_overlay"] then return end
        if type(system) ~= "table" or not origPFF then return end
        _G["__" .. MOD_ID .. "_overlay"] = true

        local function isDirTok(v)
            return v ~= nil and (
                v == system.ResourceDirectory or v == system.DocumentsDirectory
                or v == system.TemporaryDirectory or v == system.CachesDirectory
                or type(v) == "userdata"
            )
        end

        local function wrapDisp(origFn, ...)
            local n = select("#", ...)
            local args = { ... }
            local idx = type(args[1]) == "string" and 1 or (n >= 2 and type(args[2]) == "string" and 2 or nil)
            if idx then
                local rel, dir = resolve(args[idx])
                if rel then
                    args[idx] = rel
                    local dIdx = idx + 1
                    if isDirTok(args[dIdx]) then
                        args[dIdx] = dir
                    else
                        for i = n, dIdx, -1 do args[i + 1] = args[i] end
                        args[dIdx] = dir
                        n = n + 1
                    end
                end
            end
            return origFn(unpack(args, 1, n))
        end

        system.pathForFile = function(fn, bd)
            if type(fn) == "string" then
                local _, _, full = resolve(fn)
                if full then return full end
            end
            return origPFF(fn, bd)
        end
        if type(display) == "table" then
            if type(display.newImage) == "function" then
                local o = display.newImage
                display.newImage = function(...) return wrapDisp(o, ...) end
            end
            if type(display.newImageRect) == "function" then
                local o = display.newImageRect
                display.newImageRect = function(...) return wrapDisp(o, ...) end
            end
        end
        if type(graphics) == "table" and type(graphics.newTexture) == "function" then
            local o = graphics.newTexture
            graphics.newTexture = function(opts)
                if type(opts) == "table" and type(opts.filename) == "string" then
                    local rel, dir = resolve(opts.filename)
                    if rel then
                        local cp = {}
                        for k, v in pairs(opts) do cp[k] = v end
                        cp.filename, cp.baseDir = rel, dir
                        return o(cp)
                    end
                end
                return o(opts)
            end
        end
    end

    if type(ModAPI.registerAssets) == "function" then
        ModAPI.registerAssets(MOD_ID, ASSET_MAP)
    else
        installOverlay()
    end
    installAudioOverlay()
end

-- =============================================================================
-- 3. LANGUAGE DETECTION, ITEM COUNTING & FAMILY-AWARE DYNAMIC VISIBILITY
-- =============================================================================
local isRussianActive, isVietnameseActive, getOwnedAmmoCount, reconcileHardcoreVisibility
local switchWeaponAmmo, installWeaponSwitchButtons, syncAllSavedWeaponModes, nextAmmoInFamily

do
    local function isAsiaExpansionActive()
        return (type(ModAPI.hasMod) == "function" and ModAPI.hasMod("asia_world_expansion"))
            or (type(ModAPI.modMeta) == "table" and ModAPI.modMeta["asia_world_expansion"] ~= nil)
    end

    isRussianActive = function()
        local lang = (_G.main and _G.main.language and (_G.main.language.lang or _G.main.language.currentLang or _G.main.language.id))
        return type(lang) == "string" and string.sub(string.lower(lang), 1, 2) == "ru"
    end

    isVietnameseActive = function()
        local lang = (_G.main and _G.main.language and (_G.main.language.lang or _G.main.language.currentLang))
        if type(lang) == "string" then
            local low = string.lower(string.sub(lang, 1, 2))
            if low == "vi" then return true end
            if low == "en" or low == "ru" then return false end
        end
        if _G.main and _G.main.setting and type(_G.main.setting.get) == "function" then
            local okS, sv = pcall(_G.main.setting.get, _G.main.setting, "language")
            if okS and type(sv) == "string" then
                local low = string.lower(string.sub(sv, 1, 2))
                if low == "vi" then return true end
                if low == "en" or low == "ru" then return false end
            end
        end
        if _G.__vi_translation_font_hooked then return true end
        if type(ModAPI.modMeta) == "table" and ModAPI.modMeta["vietnamese_translation"] ~= nil then return true end
        return false
    end

    getOwnedAmmoCount = function(ammoId)
        if type(ammoId) ~= "string" or ammoId == "" then return 0 end
        local m = _G.main
        local inv = type(m) == "table" and m.inventory or nil
        if type(inv) ~= "table" then return 0 end
        local best = 0
        if type(inv.getItemCount) == "function" then
            local ok2, c2 = pcall(inv.getItemCount, inv, ammoId)
            if ok2 and type(c2) == "number" and c2 > best then best = c2 end
            if best <= 0 then
                local ok1, c1 = pcall(inv.getItemCount, ammoId)
                if ok1 and type(c1) == "number" and c1 > best then best = c1 end
            end
        end
        if best <= 0 and type(inv.getItemCountAll) == "function" then
            local ok3, c3 = pcall(inv.getItemCountAll, inv, ammoId)
            if ok3 and type(c3) == "number" and c3 > best then best = c3 end
        end
        return best
    end

    local function appendUniqueById(list, entries)
        if type(list) ~= "table" then return list, 0 end
        local seen = {}
        for i = 1, #list do
            local it = list[i]
            if type(it) == "table" and it.id then seen[it.id] = true end
        end
        local added = 0
        for i = 1, #entries do
            local e = entries[i]
            if e and e.id and not seen[e.id] then
                list[#list + 1] = e
                seen[e.id] = true
                added = added + 1
            end
        end
        return list, added
    end

    local function computeActiveFamiliesAndAmmos()
        local famActive = {}
        local rc = _G.RealisticCalibers
        if type(rc) == "table" and type(rc.getActiveCalibers) == "function" then
            local ok, list = pcall(rc.getActiveCalibers)
            if ok and type(list) == "table" then
                for i = 1, #list do
                    local aid = list[i]
                    local fam = AMMO_TO_FAMILY[aid]
                    if fam then famActive[fam] = true end
                end
            end
        end
        -- Also scan live main.itemlist firearms (if a seasonal/modded gun was switched to a new tier!)
        local m = _G.main
        if type(m) == "table" and type(m.itemlist) == "table" then
            local all = (type(m.itemlist.getAll) == "function" and m.itemlist:getAll()) or m.itemlist.table
            if type(all) == "table" then
                for _, obj in pairs(all) do
                    if type(obj) == "table" and type(obj.ammo) == "table" and type(obj.ammo[1]) == "string" then
                        local fam = AMMO_TO_FAMILY[obj.ammo[1]]
                        if fam then
                            local isSeasonal = type(obj.tagTable) == "table" and obj.tagTable.season_event == true
                            if not isSeasonal then
                                famActive[fam] = true
                            else
                                local owned = getOwnedAmmoCount(obj.id)
                                if owned <= 0 and type(obj.getProtectQuantity) == "function" then
                                    local okP, pq = pcall(obj.getProtectQuantity, obj)
                                    if okP and type(pq) == "number" then owned = owned + pq end
                                end
                                if owned > 0 then famActive[fam] = true end
                            end
                        end
                    end
                end
            end
        end

        local ammoActive = {}
        local shellActive = {}
        for fam, members in pairs(FAMILY_ORDERS) do
            if famActive[fam] then
                for i = 1, #members do
                    local aid = members[i]
                    ammoActive[aid] = true
                    local b = BALLISTICS[aid]
                    if b and b.shellId then shellActive[b.shellId] = true end
                end
            end
        end
        return famActive, ammoActive, shellActive
    end

    local function buildHardcoreSyncSignature(ammoActive, shellActive)
        local keys = {}
        for _, d in ipairs(NEW_AMMO_DEFS) do
            if ammoActive[d.id] then keys[#keys + 1] = d.id end
        end
        for sid, v in pairs(shellActive) do
            if v then keys[#keys + 1] = "s:" .. tostring(sid) end
        end
        table.sort(keys)
        local r = HC.retained
        local m = _G.main
        local mask = table.concat({
            r.ammoList and "1" or "0",
            r.recipeList and "1" or "0",
            r.benchList and "1" or "0",
            r.traderList and "1" or "0",
            r.shopList and "1" or "0",
            r.minilocLootList and "1" or "0",
            r.lootboxList and "1" or "0",
            (type(m) == "table" and type(m.itemlist) == "table") and "1" or "0",
            (type(m) == "table" and type(m.recipe) == "table") and "1" or "0",
            (type(m) == "table" and type(m.camp) == "table") and "1" or "0",
        })
        return table.concat(keys, ","), mask
    end

    reconcileHardcoreVisibility = function(reason)
        local famActive, ammoActive, shellActive = computeActiveFamiliesAndAmmos()
        local activeSig, retainedSig = buildHardcoreSyncSignature(ammoActive, shellActive)
        if reason ~= "manual" and HC.lastActiveSig == activeSig and HC.lastRetainedSig == retainedSig then
            return
        end
        HC.activeFamilies = famActive
        HC.activeAmmoIds = ammoActive
        HC.activeShellIds = shellActive
        HC.lastActiveSig = activeSig
        HC.lastRetainedSig = retainedSig
        local hidden = {}

        -- 1. Retained ammo table
        local ammoList = HC.retained.ammoList
        if type(ammoList) == "table" then
            for i = 1, #ammoList do
                local e = ammoList[i]
                if type(e) == "table" and type(e.id) == "string" and AMMO_TO_FAMILY[e.id] then
                    if ammoActive[e.id] then
                        e.isHideUI = nil
                    else
                        e.isHideUI = true
                        hidden[e.id] = true
                    end
                end
            end
        end

        -- 2. Live main.itemlist ammo & shells
        local m = _G.main
        if type(m) == "table" and type(m.itemlist) == "table" then
            local all = (type(m.itemlist.getAll) == "function" and m.itemlist:getAll()) or m.itemlist.table
            if type(all) == "table" then
                for _, obj in pairs(all) do
                    if type(obj) == "table" and type(obj.id) == "string" then
                        if AMMO_TO_FAMILY[obj.id] then
                            if ammoActive[obj.id] then
                                obj.isHideUI = nil
                            else
                                obj.isHideUI = true
                                hidden[obj.id] = true
                            end
                        elseif obj.template == "shell" and shellActive[obj.id] then
                            obj.isHideUI = nil
                        end
                    end
                end
            end
        end
        HC.hiddenAmmoIds = hidden

        -- 3. Recipes & Workbench unlocks
        local recList = HC.retained.recipeList
        if type(recList) == "table" then
            for i = 1, #recList do
                local r = recList[i]
                local aid = type(r) == "table" and RECIPE_TO_AMMO[r.id or ""] or nil
                if aid then
                    r.notVisible = ammoActive[aid] and nil or true
                end
            end
        end
        if type(m) == "table" and type(m.recipe) == "table" then
            local allR = (type(m.recipe.getAll) == "function" and m.recipe:getAll()) or m.recipe.table or m.recipe.objList
            if type(allR) == "table" then
                for _, ro in pairs(allR) do
                    local aid = type(ro) == "table" and RECIPE_TO_AMMO[ro.id or ""] or nil
                    if aid then
                        ro.notVisible = ammoActive[aid] and nil or true
                    end
                end
            end
        end

        local function syncWb(wbRecipes)
            if type(wbRecipes) ~= "table" then return end
            for i = #wbRecipes, 1, -1 do
                local s = wbRecipes[i]
                local aid = type(s) == "table" and RECIPE_TO_AMMO[s.id or ""] or nil
                if aid and not ammoActive[aid] then
                    table.remove(wbRecipes, i)
                end
            end
            local present = {}
            for i = 1, #wbRecipes do
                local s = wbRecipes[i]
                if type(s) == "table" and s.id then present[s.id] = true end
            end
            for _, d in ipairs(NEW_AMMO_DEFS) do
                if ammoActive[d.id] then
                    if d.batch and not present[d.id] then
                        wbRecipes[#wbRecipes + 1] = { id = d.id, benchLevel = d.batch.bench or 1 }
                        present[d.id] = true
                    end
                    if d.reload and d.shellId and not present[d.id .. "_reload"] then
                        wbRecipes[#wbRecipes + 1] = { id = d.id .. "_reload", benchLevel = d.reload.bench or 1 }
                        present[d.id .. "_reload"] = true
                    end
                end
            end
        end
        local bList = HC.retained.benchList
        if type(bList) == "table" then
            for i = 1, #bList do
                local b = bList[i]
                if type(b) == "table" and b.id == "workbench" then syncWb(b.recipeList) end
            end
        end
        if type(m) == "table" and type(m.camp) == "table" and type(m.camp.bench) == "table" and type(m.camp.bench.get) == "function" then
            local okW, wb = pcall(m.camp.bench.get, m.camp.bench, "workbench")
            if okW and type(wb) == "table" then syncWb(wb.recipeList) end
        end

        -- 4. Traders, Caps Shop, World Loot & Lootboxes (add active, prune inactive!)
        local hasAsia = isAsiaExpansionActive()
        local trList = HC.retained.traderList
        if type(trList) == "table" then
            for i = 1, #trList do
                local tr = trList[i]
                local pl = type(tr) == "table" and tr.productList or nil
                if type(pl) == "table" then
                    for j = #pl, 1, -1 do
                        local pid = pl[j]
                        if NEW_BY_ID[pid] and not ammoActive[pid] then table.remove(pl, j) end
                    end
                    local has = {}
                    for j = 1, #pl do has[pl[j]] = true end
                    for _, d in ipairs(NEW_AMMO_DEFS) do
                        local anchored = has[d.anchor] or (not hasAsia and d.fallbackAnchor and has[d.fallbackAnchor])
                        if ammoActive[d.id] and d.trader and anchored and not has[d.id] then
                            pl[#pl + 1] = d.id
                            has[d.id] = true
                        end
                    end
                end
            end
        end

        local shList = HC.retained.shopList
        if type(shList) == "table" then
            for i = #shList, 1, -1 do
                local s = shList[i]
                if type(s) == "table" and NEW_BY_ID[s.id or ""] and not ammoActive[s.id] then
                    table.remove(shList, i)
                end
            end
            local hasS = {}
            for i = 1, #shList do
                if type(shList[i]) == "table" and shList[i].id then hasS[shList[i].id] = true end
            end
            for _, d in ipairs(NEW_AMMO_DEFS) do
                if ammoActive[d.id] and d.shop and not hasS[d.id] then
                    shList[#shList + 1] = {
                        id = d.id, item = { d.id, d.shop[1] }, textId = { d.id, "description" }, needCaps = d.shop[2],
                    }
                    hasS[d.id] = true
                end
            end
        end

        local mlList = HC.retained.minilocLootList
        if type(mlList) == "table" then
            for i = 1, #mlList do
                local loc = mlList[i]
                local il = type(loc) == "table" and loc.itemList or nil
                if type(il) == "table" then
                    local anchors, seen = {}, {}
                    for s = #il, 1, -1 do
                        local slot = il[s]
                        if type(slot) == "table" then
                            for k = #slot, 1, -1 do
                                local dr = slot[k]
                                local did = type(dr) == "table" and dr.id or nil
                                if did then
                                    if NEW_BY_ID[did] and not ammoActive[did] then
                                        table.remove(slot, k)
                                    else
                                        seen[did] = true
                                        anchors[did] = true
                                    end
                                end
                            end
                            if #slot == 0 then table.remove(il, s) end
                        end
                    end
                    for _, d in ipairs(NEW_AMMO_DEFS) do
                        local anchored = anchors[d.anchor] or (not hasAsia and d.fallbackAnchor and anchors[d.fallbackAnchor])
                        if ammoActive[d.id] and d.loot and anchored and not seen[d.id] then
                            il[#il + 1] = { { id = d.id, chance = d.loot[1], quantity = { d.loot[2], d.loot[3] } } }
                            seen[d.id] = true
                        end
                    end
                end
            end
        end

        local lbList = HC.retained.lootboxList
        if type(lbList) == "table" then
            for i = 1, #lbList do
                local box = lbList[i]
                local il = type(box) == "table" and box.itemList or nil
                if type(il) == "table" then
                    local anchors, seen, isMass = {}, {}, false
                    for k = #il, 1, -1 do
                        local dr = il[k]
                        if type(dr) == "table" then
                            if dr.mass ~= nil or type(dr.quantity) == "number" then isMass = true end
                            local did = dr.id
                            if did then
                                if NEW_BY_ID[did] and not ammoActive[did] then
                                    table.remove(il, k)
                                else
                                    seen[did] = true
                                    anchors[did] = true
                                end
                            end
                        end
                    end
                    for _, d in ipairs(NEW_AMMO_DEFS) do
                        local anchored = anchors[d.anchor] or (not hasAsia and d.fallbackAnchor and anchors[d.fallbackAnchor])
                        if ammoActive[d.id] and d.loot and anchored and not seen[d.id] then
                            if isMass then
                                il[#il + 1] = { id = d.id, quantity = d.loot[4], chanceText = 0.06, mass = d.loot[5] }
                            else
                                il[#il + 1] = { id = d.id, chance = d.loot[1], quantity = { d.loot[2], d.loot[3] } }
                            end
                            seen[d.id] = true
                        end
                    end
                end
            end
        end

        if type(_G.__dayr_workbench_perf_v1) == "table"
           and type(_G.__dayr_workbench_perf_v1.invalidateBlueprintCache) == "function" then
            _G.__dayr_workbench_perf_v1.invalidateBlueprintCache()
        end

        if reason then
            local actCnt, hidCnt = 0, 0
            for _, d in ipairs(NEW_AMMO_DEFS) do
                if ammoActive[d.id] then actCnt = actCnt + 1 else hidCnt = hidCnt + 1 end
            end
            ModAPI.log(string.format("%s: synced tiers [%s] -> %d new tiers active, %d hidden", MOD_ID, tostring(reason), actCnt, hidCnt))
        end
    end

    -- Module Hooks for New Cartridges, Recipes, Shop, Traders & Loot
    ModAPI.onModule("lib.audio.obj_list.sound_list", function(list)
        if type(list) ~= "table" then return list end
        appendUniqueById(list, { { id = "rc_ammo_load", pathFile = "sound/android/weapon/rc_ammo_load.ogg" } })
        return list
    end)

    ModAPI.onModule("lib.items.obj_list.ammo", function(list)
        if type(list) ~= "table" then return list end
        HC.retained.ammoList = list
        local toAdd = {}
        for _, d in ipairs(NEW_AMMO_DEFS) do
            toAdd[#toAdd + 1] = {
                id = d.id,
                template = "ammo",
                imageFile = d.id,
                rank = d.rank or 3,
                weight = d.weight or 12,
                costAfterDeath = max(2, floor((d.worth or 12) * 0.25)),
                events = {
                    craft = {
                        give = { { "gunpowder", 1 }, { "capsule", 1 } },
                        need = { { d.id, 1, true } },
                    },
                },
            }
        end
        local _, n = appendUniqueById(list, toAdd)
        reconcileHardcoreVisibility("ammo_module +" .. tostring(n))
        return list
    end)

    ModAPI.onModule("lib.recipe.obj_list.recipe_list", function(list)
        if type(list) ~= "table" then return list end
        HC.retained.recipeList = list
        local toAdd = {}
        for _, d in ipairs(NEW_AMMO_DEFS) do
            if d.batch then
                local b = d.batch
                local need = { { "lead", b.lead, true }, { "gunpowder", b.gp, true }, { "capsule", b.cap, true } }
                if b.mat and b.matQty then need[#need + 1] = { b.mat, b.matQty, true } end
                need[#need + 1] = { "tools_tag", 1 }
                toAdd[#toAdd + 1] = {
                    id = d.id,
                    tagList = { "weapon", "workbench_tag" },
                    craft = { exp = b.exp or 6, sound = "craft", spendTime = b.time or 9, give = { { d.id, b.qty, 0 } }, need = need },
                }
            end
            if d.reload and d.shellId then
                local r = d.reload
                local need = { { d.shellId, 1, true }, { "lead", r.lead, true }, { "gunpowder", r.gp, true }, { "capsule", r.cap, true } }
                if r.mat and r.matQty then need[#need + 1] = { r.mat, r.matQty, true } end
                need[#need + 1] = { "tools_tag", 1 }
                toAdd[#toAdd + 1] = {
                    id = d.id .. "_reload",
                    tagList = { "weapon", "workbench_tag" },
                    craft = { exp = 2, sound = "craft", spendTime = 4, give = { { d.id, 1, 0 } }, need = need },
                }
            end
        end
        appendUniqueById(list, toAdd)
        reconcileHardcoreVisibility(nil)
        return list
    end)

    ModAPI.onModule("lib.camp.obj_list.camp_bench_list", function(list)
        HC.retained.benchList = list
        reconcileHardcoreVisibility("workbench_module")
        return list
    end)

    ModAPI.onModule("lib.base_npc.obj_list.product_buy_list", function(list)
        if type(list) ~= "table" then return list end
        local entries = {}
        for _, d in ipairs(NEW_AMMO_DEFS) do
            if d.trader then
                entries[#entries + 1] = { id = d.id, quantity = d.trader[1], traderBuyMult = d.trader[2] or 2 }
            end
        end
        appendUniqueById(list, entries)
        return list
    end)

    ModAPI.onModule("lib.base_npc.obj_list.trader_list", function(list)
        HC.retained.traderList = list
        reconcileHardcoreVisibility("trader_module")
        return list
    end)

    ModAPI.onModule("lib.shop.obj_list.shop_list", function(list)
        HC.retained.shopList = list
        reconcileHardcoreVisibility("shop_module")
        return list
    end)

    ModAPI.onModule("lib.config.shop_config", function(cfg)
        if type(cfg) ~= "table" then return cfg end
        if type(cfg.cardTemplatesForObject) == "table" then
            for _, d in ipairs(NEW_AMMO_DEFS) do
                cfg.cardTemplatesForObject[d.id] = cfg.cardTemplatesForObject[d.id] or { cardId = "ui_shop_small_card" }
            end
        end
        if type(cfg.shopObjectWeight) == "table" then
            for _, d in ipairs(NEW_AMMO_DEFS) do
                if d.shop and cfg.shopObjectWeight[d.id] == nil then cfg.shopObjectWeight[d.id] = d.shop[3] or 24 end
            end
        end
        if type(cfg.categoryTable) == "table" then
            for _, catName in ipairs({ "battle", "battle2" }) do
                local catTbl = cfg.categoryTable[catName]
                if type(catTbl) == "table" then
                    local existing, maxK = {}, 0
                    for k, slot in pairs(catTbl) do
                        if type(k) == "number" and k > maxK then maxK = k end
                        if type(slot) == "table" then
                            for _, sid in ipairs(slot) do existing[sid] = true end
                        end
                    end
                    for _, d in ipairs(NEW_AMMO_DEFS) do
                        if not existing[d.id] then
                            maxK = maxK + 1
                            catTbl[maxK] = { d.id }
                            existing[d.id] = true
                        end
                    end
                end
            end
        end
        return cfg
    end)

    ModAPI.onModule("lib.loot.obj_list.miniloc_loot_list", function(list)
        HC.retained.minilocLootList = list
        reconcileHardcoreVisibility("loot_module")
        return list
    end)

    ModAPI.onModule("lib.lootbox.obj_list.lootbox_list", function(list)
        HC.retained.lootboxList = list
        reconcileHardcoreVisibility("lootbox_module")
        return list
    end)

    ModAPI.onModule("lib.item_worth_list", function(list)
        if type(list) ~= "table" then return list end
        local seen = {}
        for i = 1, #list do
            if type(list[i]) == "table" and list[i][1] then seen[list[i][1]] = true end
        end
        for _, d in ipairs(NEW_AMMO_DEFS) do
            if not seen[d.id] then
                list[#list + 1] = { d.id, d.worth or 15 }
                seen[d.id] = true
            end
        end
        return list
    end)

    ModAPI.onModule("lib.chest.obj_list.item_chest_list", function(list)
        if type(list) ~= "table" then return list end
        local entries = {}
        for _, d in ipairs(NEW_AMMO_DEFS) do
            entries[#entries + 1] = { id = d.id, quantity = 1, rare = 1 }
        end
        appendUniqueById(list, entries)
        return list
    end)
end

-- =============================================================================
-- 4. UNIVERSAL INVENTORY + 1-AP IN-BATTLE AMMO SWITCHER (ALL FIREARMS!)
-- =============================================================================
do
    local function getModesFilePath()
        if type(system) == "table" and type(system.pathForFile) == "function" and system.DocumentsDirectory ~= nil then
            local ok, p = pcall(system.pathForFile, MOD_ID .. "_modes.cfg", system.DocumentsDirectory)
            if ok and type(p) == "string" and p ~= "" then return p end
        end
        return nil
    end

    local function loadSavedChoices()
        local p = getModesFilePath()
        if not p then return end
        local fh = io.open(p, "r")
        if not fh then return end
        for line in fh:lines() do
            local wid, aid = line:match("^%s*([%w_]+)%s*=%s*([%w_]+)%s*$")
            if wid and aid and BALLISTICS[aid] then
                HC.weaponAmmoChoice[wid] = aid
            end
        end
        fh:close()
    end

    local function saveChoices()
        local p = getModesFilePath()
        if not p then return end
        local fh = io.open(p, "w")
        if not fh then return end
        for wid, aid in pairs(HC.weaponAmmoChoice) do
            if type(wid) == "string" and type(aid) == "string" then
                fh:write(wid .. "=" .. aid .. "\n")
            end
        end
        fh:close()
    end

    local function captureBattleWeaponBaseline(bw)
        if type(bw) ~= "table" or type(bw.id) ~= "string" then return nil end
        local base = HC.weaponBase[bw.id]
        if not base then
            base = {
                range = tonumber(bw.range) or 2,
                isTargetShotgun = bw.isTargetShotgun == true,
                isHalfDamage = bw.isHalfDamage == true,
                isTargetExplosion = bw.isTargetExplosion == true,
                isExplosion = bw.isExplosion == true,
                chanceCrit = bw.chanceCrit,
                isArmorPiercing = bw.isArmorPiercing == true,
                animId = (type(bw.animTable) == "table" and type(bw.animTable.onAttack) == "table") and bw.animTable.onAttack.id or nil,
            }
            HC.weaponBase[bw.id] = base
        end
        return base
    end

    local function formatSwitchLabel(nextAmmoId)
        local b = BALLISTICS[nextAmmoId]
        local shortName = b and b.short or nextAmmoId
        local qty = getOwnedAmmoCount(nextAmmoId)
        if isRussianActive() then
            return string.format("Патрон: %s (%d)", shortName, qty)
        elseif isVietnameseActive() then
            return string.format("Đổi đạn: %s (%d)", shortName, qty)
        end
        return string.format("Load: %s (%d)", shortName, qty)
    end

    nextAmmoInFamily = function(curAmmoId, preferOwned)
        local fam = AMMO_TO_FAMILY[curAmmoId]
        local order = fam and FAMILY_ORDERS[fam] or nil
        if not order or #order <= 1 then return nil end
        local curIdx = 1
        for i = 1, #order do
            if order[i] == curAmmoId then curIdx = i break end
        end
        if preferOwned then
            for step = 1, #order - 1 do
                local cand = order[((curIdx - 1 + step) % #order) + 1]
                if getOwnedAmmoCount(cand) > 0 then
                    return cand
                end
            end
        end
        return order[(curIdx % #order) + 1]
    end

    local function applyBattleProfileForAmmo(wId, ammoId)
        local prof = BALLISTICS[ammoId]
        if not prof then return end
        local function patchBw(bw)
            if type(bw) ~= "table" then return end
            local base = captureBattleWeaponBaseline(bw)
            if not base then return end
            if prof.cone ~= nil then
                bw.isTargetShotgun = prof.cone == true
                bw.isHalfDamage = prof.cone == true
                if type(bw.animTable) == "table" and type(bw.animTable.onAttack) == "table" then
                    bw.animTable.onAttack.id = prof.cone and "shotgun_attack" or "projectile_attack"
                end
            else
                bw.isTargetShotgun = base.isTargetShotgun
                bw.isHalfDamage = base.isHalfDamage
                if base.animId and type(bw.animTable) == "table" and type(bw.animTable.onAttack) == "table" then
                    bw.animTable.onAttack.id = base.animId
                end
            end
            if prof.disableExplosion then
                bw.isTargetExplosion = false
                bw.isExplosion = false
            else
                bw.isTargetExplosion = base.isTargetExplosion
                bw.isExplosion = base.isExplosion
            end
            bw.range = prof.rangeOverride or base.range
            if prof.critBonus or base.chanceCrit then
                bw.chanceCrit = min(0.85, (tonumber(base.chanceCrit) or 0.10) + (tonumber(prof.critBonus) or 0))
            else
                bw.chanceCrit = base.chanceCrit
            end
            -- Fix Berdan II 1870 soft-lead black-powder round having vanilla `isArmorPiercing = true`
            if wId == "berdan" then
                bw.isArmorPiercing = false
            end
        end

        local list = HC.retained.battleWeaponList
        if type(list) == "table" then
            for i = 1, #list do
                if type(list[i]) == "table" and list[i].id == wId then
                    patchBw(list[i])
                    break
                end
            end
        end
        local m = _G.main
        if type(m) == "table" and type(m.battle) == "table" and type(m.battle.weapon) == "table" and type(m.battle.weapon.get) == "function" then
            local okB, liveBw = pcall(m.battle.weapon.get, m.battle.weapon, wId)
            if okB and type(liveBw) == "table" then patchBw(liveBw) end
        end
    end

    switchWeaponAmmo = function(wId, explicitAmmoId, preferOwned)
        local m = _G.main
        local il = type(m) == "table" and m.itemlist or nil
        local obj = nil
        if type(il) == "table" and type(il.get) == "function" then
            local ok, r = pcall(il.get, il, wId)
            if ok and type(r) == "table" then obj = r end
        end
        if not obj and type(HC.retained.weaponList) == "table" then
            for i = 1, #HC.retained.weaponList do
                local e = HC.retained.weaponList[i]
                if type(e) == "table" and e.id == wId then obj = e break end
            end
        end
        if type(obj) ~= "table" or type(obj.ammo) ~= "table" or type(obj.ammo[1]) ~= "string" then
            return nil
        end

        local curAmmo = obj.ammo[1]
        local fam = AMMO_TO_FAMILY[curAmmo]
        if not fam then return nil end

        local targetAmmo = explicitAmmoId
        if not targetAmmo or AMMO_TO_FAMILY[targetAmmo] ~= fam then
            targetAmmo = nextAmmoInFamily(curAmmo, preferOwned)
        end
        if not targetAmmo then return curAmmo end

        local shots = tonumber(obj.ammo[2]) or 1
        local prof = BALLISTICS[targetAmmo]
        obj.ammo = { targetAmmo, shots }

        -- Also sync retained raw weapon entry if present
        if type(HC.retained.weaponList) == "table" then
            for i = 1, #HC.retained.weaponList do
                local rw = HC.retained.weaponList[i]
                if type(rw) == "table" and rw.id == wId then
                    rw.ammo = { targetAmmo, shots }
                    break
                end
            end
        end

        obj.events = type(obj.events) == "table" and obj.events or {}
        if type(obj.events.usedInBattle) == "table" then
            local wearMult = (prof and prof.wear) or 1.0
            local baseDep = obj._rcBaseDep or tonumber(obj.events.usedInBattle.depreciation) or 1
            obj._rcBaseDep = baseDep
            obj.events.usedInBattle.depreciation = max(1, floor(baseDep * wearMult + 0.49))
            if prof and prof.shellId then
                obj.events.usedInBattle.give = { { prof.shellId, { 0, shots } } }
            elseif prof and prof.shellId == nil then
                obj.events.usedInBattle.give = nil
            end
        end

        local nxt = nextAmmoInFamily(targetAmmo, false)
        if nxt then
            obj.events.use = {
                name = formatSwitchLabel(nxt),
                sound = "rc_ammo_load",
                spendTime = 0,
                action = function()
                    local switched = switchWeaponAmmo(wId, nil, false)
                    if switched then
                        HC.stats.switches = HC.stats.switches + 1
                        saveChoices()
                        reconcileHardcoreVisibility(nil)
                    end
                    if type(_G.main) == "table" and type(_G.main.interface) == "table" then
                        pcall(function()
                            local pop = _G.main.interface.item_obj_info
                            if type(pop) == "table" and type(pop.closeAction) == "function" then pop.closeAction() end
                        end)
                    end
                end,
            }
        end

        applyBattleProfileForAmmo(wId, targetAmmo)
        HC.weaponAmmoChoice[wId] = targetAmmo
        return targetAmmo
    end

    installWeaponSwitchButtons = function()
        local m = _G.main
        if type(m) ~= "table" or type(m.itemlist) ~= "table" then return end
        local all = (type(m.itemlist.getAll) == "function" and m.itemlist:getAll()) or m.itemlist.table
        if type(all) ~= "table" then return end
        for _, obj in pairs(all) do
            if type(obj) == "table" and type(obj.id) == "string" and type(obj.ammo) == "table" and type(obj.ammo[1]) == "string" then
                local fam = AMMO_TO_FAMILY[obj.ammo[1]]
                local order = fam and FAMILY_ORDERS[fam] or nil
                if order then
                    local saved = HC.weaponAmmoChoice[obj.id]
                    local desired = (saved and AMMO_TO_FAMILY[saved] == fam) and saved or obj.ammo[1]
                    switchWeaponAmmo(obj.id, desired, false)
                end
            end
        end
    end

    syncAllSavedWeaponModes = function()
        loadSavedChoices()
        installWeaponSwitchButtons()
    end

    ModAPI.onModule("lib.items.obj_list.weapon", function(list)
        HC.retained.weaponList = list
        return list
    end)

    ModAPI.onModule("lib.battle.obj_list.weapon_human_list", function(list)
        if type(list) == "table" then
            HC.retained.battleWeaponList = list
            for i = 1, #list do
                local bw = list[i]
                if type(bw) == "table" and type(bw.id) == "string" then
                    captureBattleWeaponBaseline(bw)
                    if bw.id == "berdan" then
                        bw.isArmorPiercing = false
                    end
                end
            end
        end
        return list
    end)
end

-- =============================================================================
-- 5. GOST CLASS 0-6 BALLISTIC PENETRATION ENGINE & TACTICAL MUNITION EFFECTS
-- =============================================================================
do
    local function isPlayerUnit(u)
        return type(u) == "table" and (u.isHero == true or u.factionId == "player" or u.factionId == "ally" or u.isAlly == true)
    end

    local function computeArmorClass(curArmor, maxArmor)
        if curArmor <= 0 then return 0.0 end
        local ref = max(curArmor, maxArmor or curArmor)
        local baseClass
        if ref <= 110 then baseClass = 1.0
        elseif ref <= 340 then baseClass = 2.0
        elseif ref <= 700 then baseClass = 3.0
        elseif ref <= 1550 then baseClass = 4.0
        elseif ref <= 2600 then baseClass = 5.0
        else baseClass = 6.0 end
        local cond = curArmor / max(1.0, ref)
        return baseClass * (0.65 + 0.35 * cond)
    end

    local function resolveShotProfile(attacker, bw)
        if type(bw) ~= "table" or bw.isMelee == true then return nil, nil end
        local wid = bw.itemId or bw.id
        if type(wid) ~= "string" then return nil, nil end

        if isPlayerUnit(attacker) then
            local m = _G.main
            if type(m) == "table" and type(m.itemlist) == "table" and type(m.itemlist.get) == "function" then
                local ok, itemObj = pcall(m.itemlist.get, m.itemlist, wid)
                if ok and type(itemObj) == "table" and type(itemObj.ammo) == "table" and type(itemObj.ammo[1]) == "string" then
                    local aid = itemObj.ammo[1]
                    return BALLISTICS[aid], aid
                end
            end
        else
            -- Enemy AI units fire authentic tiered ammo matching their rank/armor!
            local m = _G.main
            local baseAmmo = nil
            if type(m) == "table" and type(m.itemlist) == "table" and type(m.itemlist.get) == "function" then
                local ok, itemObj = pcall(m.itemlist.get, m.itemlist, wid)
                if ok and type(itemObj) == "table" and type(itemObj.ammo) == "table" then
                    baseAmmo = itemObj.ammo[1]
                end
            end
            local fam = baseAmmo and AMMO_TO_FAMILY[baseAmmo] or nil
            local order = fam and FAMILY_ORDERS[fam] or nil
            if order and #order >= 1 then
                local enemyArmor = tonumber(attacker and (attacker.armorMax or attacker._rcMaxArmor or attacker.armor)) or 0
                local chosen = order[1]
                if enemyArmor > 1400 then
                    chosen = order[#order]
                elseif enemyArmor > 250 and #order >= 2 then
                    chosen = order[min(#order, 2)]
                end
                return BALLISTICS[chosen], chosen
            end
        end
        return nil, nil
    end

    -- Pure function: compute (damageHp, damageArmor, outcomeTag) given rawDmg, target armor, and ballistic profile!
    local function computeGostSplit(rawDmg, curArmor, maxArmor, prof)
        rawDmg = max(0, tonumber(rawDmg) or 0)
        if rawDmg <= 0 or type(prof) ~= "table" then
            return nil, nil, nil
        end
        local fleshM = tonumber(prof.flesh) or 1.0
        local shredM = tonumber(prof.shred) or 1.0
        local bluntM = tonumber(prof.blunt) or 0.03

        if curArmor <= 0 then
            local hpDmg = max(1, floor(rawDmg * fleshM + 0.5))
            return hpDmg, 0, "flesh"
        end

        local effClass = computeArmorClass(curArmor, maxArmor)
        local delta = (tonumber(prof.pen) or 1.5) - effClass

        local hpDmg, armDmg, tag
        if delta <= -1.2 then
            -- Stopped cold by armor plate!
            armDmg = rawDmg * 0.25 * shredM
            hpDmg = rawDmg * bluntM
            tag = "stopped"
        elseif delta < 0.0 then
            -- Marginal / plate-deforming hit
            local t = (delta + 1.2) / 1.2
            armDmg = rawDmg * (0.55 + 0.65 * t) * shredM
            hpDmg = rawDmg * fleshM * (0.04 + 0.28 * t * t)
            tag = "deform"
        else
            -- Clean ballistic penetration straight through armor into vitals!
            local over = min(1.0, delta / 2.0)
            local bypassFrac = 0.48 + 0.34 * over
            hpDmg = rawDmg * fleshM * bypassFrac
            armDmg = rawDmg * (0.85 - 0.25 * over) * shredM
            tag = "penetrated"
        end

        -- Overflow excess armor damage into flesh HP if plate shatters on this hit!
        if armDmg > curArmor then
            local excess = armDmg - curArmor
            armDmg = curArmor
            hpDmg = hpDmg + excess * fleshM * 0.65
        end
        return max(0, floor(hpDmg + 0.5)), max(0, floor(armDmg + 0.5)), tag
    end

    HC.computeGostSplit = computeGostSplit

    local function showFloatingTag(unitObj, text, r, g, bCol)
        local tb = _G.__tacticalBattlefield
        if type(tb) == "table" and type(tb.popupCell) == "function" and type(unitObj) == "table" then
            pcall(tb.popupCell, unitObj, text, r, g, bCol)
        end
    end

    local function patchUnitMethodTable(um)
        if type(um) ~= "table" or um.__rc_hc_patched then return end
        um.__rc_hc_patched = true
        if type(um.getPartDamage) == "function" then
            local origGPD = um.getPartDamage
            um.getPartDamage = function(selfObj, params, ...)
                local ctx = HC.shotCtx
                if ctx and ctx.prof and type(selfObj) == "table" and type(params) == "table" then
                    local curA = max(0, tonumber(selfObj.armor) or 0)
                    if curA > (tonumber(selfObj._rcMaxArmor) or 0) then
                        selfObj._rcMaxArmor = curA
                    end
                    local maxA = max(curA, tonumber(selfObj.armorMax) or tonumber(selfObj._rcMaxArmor) or curA)
                    local rawD = tonumber(params.damage)
                    if rawD and rawD > 0 then
                        local hpD, armD, tag = computeGostSplit(rawD, curA, maxA, ctx.prof)
                        if hpD ~= nil then
                            ctx.lastTag = tag
                            ctx.lastTarget = selfObj
                            if tag == "penetrated" then HC.stats.penetrations = HC.stats.penetrations + 1
                            elseif tag == "stopped" then HC.stats.stopped = HC.stats.stopped + 1
                            elseif tag == "flesh" then HC.stats.fleshHits = HC.stats.fleshHits + 1 end
                            return hpD, armD
                        end
                    end
                end
                return origGPD(selfObj, params, ...)
            end
        end
    end

    local function applyPostHitMunitionEffects(battle, ctx, targetUnit, targetCell)
        if type(ctx) ~= "table" or type(ctx.prof) ~= "table" then return end
        local prof = ctx.prof

        -- Break destructible cover on Barrikada / .50 SLAP / 12.7 B-32 / 40mm M433 HEDP!
        if prof.breakCover and type(targetCell) == "table" then
            local tb = _G.__tacticalBattlefield
            if type(tb) == "table" and type(tb.Cover) == "table" and type(tb.Cover.chipBetween) == "function" then
                pcall(tb.Cover.chipBetween, battle, ctx.attacker and ctx.attacker.getCell and ctx.attacker:getCell() or targetCell, targetCell, ctx.weapon, true, ctx.attacker)
            end
            if battle and type(battle.unit) == "table" and type(battle.unit.destroyCell) == "function" and targetCell.isCover then
                pcall(battle.unit.destroyCell, battle.unit, targetCell)
            end
        end

        local function applyToTarget(u)
            if type(u) ~= "table" or u.isDead then return end
            local penetratedOrUnarmored = (tonumber(u.armor) or 0) <= 0 or (ctx.lastTag == "penetrated") or (ctx.lastTag == "deform")

            -- Bleed rolls (Flechette & RIP can stack even harder!)
            if penetratedOrUnarmored or prof.multiBleed then
                local ch = tonumber(prof.bleed) or 0
                if ch > 0 and math.random() < ch and type(u.addEffect) == "function" then
                    pcall(u.addEffect, u, { id = "bleeding" })
                    if prof.multiBleed and math.random() < 0.55 then
                        pcall(u.addEffect, u, { id = "bleeding" })
                    end
                end
            end

            -- 12/70 RIP Cripple (-1 Speed on unarmored hit)
            if prof.cripple and penetratedOrUnarmored then
                u.speed = max(1, (tonumber(u.speed) or 2) - 1)
                showFloatingTag(u, isVietnameseActive() and "QUÈ CHÂN!" or "CRIPPLED!", 0.96, 0.30, 0.24)
            end

            -- 12/70 Dragon's Breath & 12.7 BZT-44M Incendiary
            if prof.ignite and type(u.addEffect) == "function" then
                pcall(u.addEffect, u, { id = "burning" })
                pcall(u.addEffect, u, { id = "firing" })
                u._tbfLit = true
                showFloatingTag(u, isVietnameseActive() and "BỐC CHÁY!" or "IGNITED!", 1.0, 0.52, 0.14)
            end

            -- 23x75mmR Zvezda Spetsnaz Flashbang Stun
            if prof.flashStun then
                u.ap = max(0, (tonumber(u.ap) or 0) - 2)
                if type(u.addEffect) == "function" then
                    pcall(u.addEffect, u, { id = "firing" })
                end
                showFloatingTag(u, isVietnameseActive() and "CHOÁNG MÙ! -2 ĐHĐ" or "FLASH-STUN! -2 AP", 1.0, 0.94, 0.42)
            end
        end

        if type(targetUnit) == "table" then
            applyToTarget(targetUnit)
            if ctx.lastTag == "penetrated" and (tonumber(targetUnit.armor) or 0) >= 300 then
                showFloatingTag(targetUnit, isVietnameseActive() and "XUYÊN GIÁP!" or "PENETRATED!", 0.98, 0.38, 0.24)
            elseif ctx.lastTag == "stopped" then
                showFloatingTag(targetUnit, isVietnameseActive() and "CHẶN ĐỨNG!" or "ARMOR STOPPED", 0.68, 0.78, 0.88)
            end
        elseif (prof.cone or prof.flashStun or prof.ignite) and battle and type(targetCell) == "table" then
            -- Cone shotgun / Zvezda / Dragon's Breath aimed at cell
            local ut = type(battle.get) == "function" and battle:get("unitTable") or (battle.unit and battle.unit.table)
            if type(ut) == "table" then
                for _, cand in pairs(ut) do
                    if type(cand) == "table" and not cand.isDead and cand ~= ctx.attacker and cand.x and cand.y then
                        local dx = cand.x - targetCell.x
                        local dy = cand.y - targetCell.y
                        if (dx * dx + dy * dy) <= 2.25 then
                            applyToTarget(cand)
                        end
                    end
                end
            end
        end
    end

    local function installCombatHooks()
        local um = package.loaded["lib.battle.method.unit_method"]
        if type(um) == "table" then patchUnitMethodTable(um) end

        local m = _G.main
        local battle = type(m) == "table" and m.battle or nil
        local uMgr = type(battle) == "table" and battle.unit or nil
        if type(uMgr) ~= "table" then return end

        for _, fnName in ipairs({ "newObj", "newHeroObj", "newHeroDopplerObj" }) do
            if type(uMgr[fnName]) == "function" and not uMgr["__rc_hc_wrap_" .. fnName] then
                uMgr["__rc_hc_wrap_" .. fnName] = true
                local origNew = uMgr[fnName]
                uMgr[fnName] = function(selfObj, ...)
                    local unit = origNew(selfObj, ...)
                    if type(unit) == "table" then
                        unit._rcMaxArmor = tonumber(unit.armor) or 0
                        local mt = getmetatable(unit)
                        if type(mt) == "table" and type(mt.__index) == "table" then
                            patchUnitMethodTable(mt.__index)
                        end
                    end
                    return unit
                end
            end
        end

        if type(uMgr.attack) == "function" and not uMgr.__rc_hc_wrap_attack then
            uMgr.__rc_hc_wrap_attack = true
            local origAttack = uMgr.attack
            uMgr.attack = function(selfObj, params, ...)
                if type(params) ~= "table" then
                    return origAttack(selfObj, params, ...)
                end
                local u1 = params.unit1
                local e1 = params.enemy1
                local w1 = params.weapon1 or (type(u1) == "table" and type(u1.getWeapon) == "function" and u1:getWeapon())
                local c2 = params.cell2 or (type(e1) == "table" and type(e1.getCell) == "function" and e1:getCell())
                local prof, ammoId = resolveShotProfile(u1, w1)
                if prof then
                    HC.shotCtx = { attacker = u1, target = e1, weapon = w1, prof = prof, ammoId = ammoId }
                end
                local ok, r1, r2 = pcall(origAttack, selfObj, params, ...)
                local finishedCtx = HC.shotCtx
                HC.shotCtx = nil
                if not ok then error(r1) end
                if finishedCtx then
                    pcall(applyPostHitMunitionEffects, battle, finishedCtx, e1, c2)
                end
                if HC.refreshBattleHud then pcall(HC.refreshBattleHud) end
                return r1, r2
            end
        end
    end

    for _, modName in ipairs({
        "lib.battle.method.unit_method",
        "lib.battle.unit.unit_logic",
        "lib.battle.unit.unit_attack",
        "lib.battle.battle_master",
    }) do
        ModAPI.onModule(modName, function(mod)
            if modName == "lib.battle.method.unit_method" then patchUnitMethodTable(mod) end
            pcall(installCombatHooks)
            return mod
        end)
    end
    HC.installCombatHooks = installCombatHooks
end

-- =============================================================================
-- 6. IN-BATTLE 1-AP STAMPED VANILLA HUD AMMO SWITCHER (`[6] AMMO: ...`)
-- =============================================================================
do
    local hudGroup = nil
    local hudLabel = nil
    local keyListenerInstalled = false

    local function findActiveHeroAndWeapon()
        local m = _G.main
        local b = type(m) == "table" and m.battle or nil
        if type(b) ~= "table" then return nil, nil, nil end
        local ut = (type(b.get) == "function" and b:get("unitTable")) or (b.unit and b.unit.table)
        local hero = nil
        if type(ut) == "table" then
            for _, u in pairs(ut) do
                if type(u) == "table" and u.isHero and not u.isDead then
                    hero = u
                    break
                end
            end
        end
        if not hero then return nil, nil, nil end
        local bw = type(hero.getWeapon) == "function" and hero:getWeapon() or hero.weapon
        if type(bw) ~= "table" or bw.isMelee then
            local wList = type(hero.getWeaponList) == "function" and hero:getWeaponList() or hero.weaponList
            if type(wList) == "table" then
                for i = 1, #wList do
                    local cand = wList[i]
                    if type(cand) == "table" and not cand.isMelee and AMMO_TO_FAMILY[(m.itemlist and m.itemlist:get(cand.itemId or cand.id) or {}).ammo and (m.itemlist:get(cand.itemId or cand.id).ammo[1]) or ""] then
                        bw = cand
                        break
                    end
                end
            end
        end
        if type(bw) ~= "table" then return hero, nil, nil end
        local wid = bw.itemId or bw.id
        local itemObj = (m.itemlist and type(m.itemlist.get) == "function" and wid) and m.itemlist:get(wid) or nil
        return hero, bw, itemObj
    end

    local function destroyHud()
        if hudGroup then
            pcall(function() hudGroup:removeSelf() end)
            hudGroup = nil
            hudLabel = nil
        end
    end

    local function cycleHeroBattleAmmo()
        local hero, bw, itemObj = findActiveHeroAndWeapon()
        if not hero or not bw or not itemObj or type(itemObj.ammo) ~= "table" then return false end
        local curAmmo = itemObj.ammo[1]
        local fam = AMMO_TO_FAMILY[curAmmo]
        local order = fam and FAMILY_ORDERS[fam] or nil
        if not order or #order <= 1 then return false end

        local heroAp = tonumber(hero.ap) or 0
        if heroAp < 1 then
            local tb = _G.__tacticalBattlefield
            if type(tb) == "table" and type(tb.popupCell) == "function" then
                pcall(tb.popupCell, hero, isVietnameseActive() and "CẦN 1 ĐHĐ ĐỂ ĐỔI ĐẠN!" or "NEED 1 AP TO SWAP AMMO", 0.96, 0.32, 0.22)
            end
            return false
        end

        local nextOwned = nextAmmoInFamily(curAmmo, true)
        if not nextOwned or nextOwned == curAmmo or getOwnedAmmoCount(nextOwned) <= 0 then
            local tb = _G.__tacticalBattlefield
            if type(tb) == "table" and type(tb.popupCell) == "function" then
                pcall(tb.popupCell, hero, isVietnameseActive() and "KHÔNG CÓ CỠ ĐẠN KHÁC TRONG TÚI" or "NO OTHER TIER IN INVENTORY", 0.92, 0.76, 0.34)
            end
            return false
        end

        local switched = switchWeaponAmmo(itemObj.id, nextOwned, true)
        if not switched then return false end
        hero.ap = max(0, heroAp - 1)
        HC.stats.battleSwitches = HC.stats.battleSwitches + 1

        -- Sync live hero battle weapon instance immediately!
        local prof = BALLISTICS[switched]
        if prof then
            if prof.cone ~= nil then
                bw.isTargetShotgun = prof.cone == true
                bw.isHalfDamage = prof.cone == true
            end
            if prof.rangeOverride then bw.range = prof.rangeOverride end
        end
        if type(hero.updateHeroWeaponList) == "function" then pcall(hero.updateHeroWeaponList, hero) end
        if type(_G.main) == "table" and type(_G.main.sound) == "table" and type(_G.main.sound.play) == "function" then
            pcall(_G.main.sound.play, _G.main.sound, "rc_ammo_load")
        end
        local tb = _G.__tacticalBattlefield
        if type(tb) == "table" then
            if type(tb.popupCell) == "function" then
                pcall(tb.popupCell, hero, (isVietnameseActive() and "NẠP: " or "LOADED: ") .. (prof and prof.short or switched), 0.72, 0.94, 0.44)
            end
            if type(tb.refreshVisuals) == "function" then pcall(tb.refreshVisuals) end
        end
        if HC.refreshBattleHud then pcall(HC.refreshBattleHud) end
        return true
    end

    HC.cycleHeroBattleAmmo = cycleHeroBattleAmmo

    local hudParentRef = nil
    local hudLastSig = nil

    local function refreshBattleHud()
        if type(display) ~= "table" or type(display.newGroup) ~= "function" then return end
        local m = _G.main
        local battle = m and m.battle
        local parentGrp = (type(battle) == "table" and battle.graphic and battle.graphic.layer and battle.graphic.layer.int)
            or (m and m.interface and m.interface.ui_battle and m.interface.ui_battle.group)
            or nil
        if not parentGrp or parentGrp.removeSelf == nil then
            destroyHud()
            hudParentRef = nil
            hudLastSig = nil
            return
        end

        local hero, _, itemObj = findActiveHeroAndWeapon()
        if not hero or not itemObj or type(itemObj.ammo) ~= "table" then
            if hudGroup then hudGroup.isVisible = false end
            return
        end
        local aid = itemObj.ammo[1]
        local prof = BALLISTICS[aid]
        local fam = AMMO_TO_FAMILY[aid]
        if not prof or not fam or #(FAMILY_ORDERS[fam] or {}) <= 1 then
            if hudGroup then hudGroup.isVisible = false end
            return
        end

        local ox = tonumber(display.screenOriginX) or 0
        local oy = tonumber(display.screenOriginY) or 0
        local sw = tonumber(display.actualContentWidth) or tonumber(_G.SW) or tonumber(display.contentWidth) or 1280
        local sh = tonumber(display.actualContentHeight) or tonumber(_G.SH) or tonumber(display.contentHeight) or 720
        local topIn, leftIn, botIn, rightIn = 0, 0, 0, 0
        if type(display.getSafeAreaInsets) == "function" then
            local okI, tI, lI, bI, rI = pcall(display.getSafeAreaInsets)
            if okI then
                topIn = (type(tI) == "number" and tI > 0) and tI or 0
                leftIn = (type(lI) == "number" and lI > 0) and lI or 0
                botIn = (type(bI) == "number" and bI > 0) and bI or 0
                rightIn = (type(rI) == "number" and rI > 0) and rI or 0
            end
        end
        local safeW = max(300, sw - leftIn - rightIn)
        local safeH = max(220, sh - topIn - botIn)
        local U = max(0.48, min(1.20, min(safeW, safeH) / 900.0))

        local bipodOff = 0
        local bUi = m and m.interface and m.interface.obj and m.interface.obj["battle_ui"]
        local bHud = type(bUi) == "table" and bUi._bipod50Hud or nil
        if type(bHud) == "table" and bHud.group and bHud.group.isVisible == true then
            bipodOff = (tonumber(bHud.btnH) or floor(min(safeW, safeH) * 0.084)) + 8
        end

        local bwPx = max(168, min(floor(safeW * 0.44), floor(380 * U)))
        local bhPx = max(26, floor(42 * U))
        local screenCx = ox + leftIn + safeW * 0.5
        local screenCy = oy + sh - botIn - floor(bhPx * 0.62) - 6 - bipodOff
        local cx, cy = screenCx, screenCy
        if type(parentGrp.contentToLocal) == "function" then
            local okLoc, lx, ly = pcall(parentGrp.contentToLocal, parentGrp, screenCx, screenCy)
            if okLoc and type(lx) == "number" and type(ly) == "number" then
                cx, cy = lx, ly
            end
        end
        local curSig = string.format("%d:%d:%d:%d", floor(sw), floor(sh), floor(botIn), floor(bipodOff))

        if not hudGroup or hudGroup.removeSelf == nil or hudParentRef ~= parentGrp or hudLastSig ~= curSig then
            destroyHud()
            hudParentRef = parentGrp
            hudLastSig = curSig
            hudGroup = display.newGroup()
            parentGrp:insert(hudGroup)

            local okImg, plate = pcall(display.newImageRect, hudGroup, "image/interface/buttons/button_gray2.png", system and system.ResourceDirectory, bwPx, bhPx)
            if not (okImg and plate) then
                okImg, plate = pcall(display.newImageRect, hudGroup, "image/interface/buttons/button_gray2.png", bwPx, bhPx)
            end
            if okImg and plate then
                plate.x, plate.y = cx, cy
                pcall(function() plate:setFillColor(1.0, 0.85, 0.58, 0.98) end)
            elseif type(display.newRoundedRect) == "function" then
                plate = display.newRoundedRect(hudGroup, cx, cy, bwPx, bhPx, 6)
                pcall(function() plate:setFillColor(0.86, 0.72, 0.46, 0.96) end)
            end

            local fontUse = isVietnameseActive() and "freemono_bold.ttf" or "russo_one.ttf"
            local okTxt, lbl = pcall(display.newText, {
                parent = hudGroup, text = "", x = cx, y = cy - 1, width = bwPx - 14, align = "center",
                font = fontUse, fontSize = max(9, floor(14.5 * U)),
            })
            if okTxt and lbl then
                pcall(function() lbl:setFillColor(0.12, 0.08, 0.04, 1.0) end)
                hudLabel = lbl
            end

            if plate and type(plate.addEventListener) == "function" then
                plate:addEventListener("tap", function()
                    cycleHeroBattleAmmo()
                    return true
                end)
            end
        end

        hudGroup.isVisible = true
        if hudLabel then
            local qty = getOwnedAmmoCount(aid)
            local tierUp = string.upper(prof.tier or "MID")
            local prefix = isVietnameseActive() and "[6] ĐẠN: " or (isRussianActive() and "[6] ПАТР: " or "[6] AMMO: ")
            hudLabel.text = string.format("%s%s [%s | x%d]", prefix, prof.short or aid, tierUp, qty)
        end
    end

    HC.refreshBattleHud = refreshBattleHud

    local function installUiBattleHooks()
        if not keyListenerInstalled and type(Runtime) == "table" and type(Runtime.addEventListener) == "function" then
            keyListenerInstalled = true
            Runtime:addEventListener("key", function(ev)
                if type(ev) == "table" and ev.phase == "down" and ev.keyName == "6" then
                    if hudGroup and hudGroup.isVisible then
                        cycleHeroBattleAmmo()
                    end
                end
                return false
            end)
            Runtime:addEventListener("resize", function()
                destroyHud()
                hudParentRef = nil
                hudLastSig = nil
                pcall(refreshBattleHud)
            end)
        end
        local b = _G.main and _G.main.battle
        if type(b) == "table" then
            if type(b.graphic) == "table" and type(b.graphic.init) == "function" and not b.graphic.__rc_hc_ginit then
                b.graphic.__rc_hc_ginit = true
                local origGInit = b.graphic.init
                b.graphic.init = function(...)
                    local r1, r2 = origGInit(...)
                    if timer and type(timer.performWithDelay) == "function" then
                        timer.performWithDelay(60, function() pcall(refreshBattleHud) end)
                    else
                        pcall(refreshBattleHud)
                    end
                    return r1, r2
                end
            end
            if type(b.close) == "function" and not b.__rc_hc_close then
                b.__rc_hc_close = true
                local origClose = b.close
                b.close = function(...)
                    destroyHud()
                    hudParentRef = nil
                    return origClose(...)
                end
            end
            if type(b.unit) == "table" then
                for _, fnName in ipairs({ "chooseWeapon", "beginRound" }) do
                    if type(b.unit[fnName]) == "function" and not b.unit["__rc_hc_hud_" .. fnName] then
                        b.unit["__rc_hc_hud_" .. fnName] = true
                        local origU = b.unit[fnName]
                        b.unit[fnName] = function(...)
                            local r1, r2 = origU(...)
                            pcall(refreshBattleHud)
                            return r1, r2
                        end
                    end
                end
            end
        end
        local uib = package.loaded["lib.interface.battle.ui_battle"] or (_G.main and _G.main.interface and _G.main.interface.ui_battle)
        if type(uib) == "table" and not uib.__rc_hc_ui_hooked then
            uib.__rc_hc_ui_hooked = true
            for _, fnName in ipairs({ "create", "createAll", "afterChangeProfile", "updateTick10" }) do
                if type(uib[fnName]) == "function" then
                    local orig = uib[fnName]
                    uib[fnName] = function(...)
                        local r1, r2 = orig(...)
                        pcall(refreshBattleHud)
                        return r1, r2
                    end
                end
            end
            for _, fnName in ipairs({ "remove", "closeAll" }) do
                if type(uib[fnName]) == "function" then
                    local orig = uib[fnName]
                    uib[fnName] = function(...)
                        destroyHud()
                        hudParentRef = nil
                        return orig(...)
                    end
                end
            end
        end
    end

    for _, modName in ipairs({ "lib.interface.battle.ui_battle", "lib.battle.graphic._graphic_master", "lib.battle.battle_master" }) do
        ModAPI.onModule(modName, function(mod)
            pcall(installUiBattleHooks)
            return mod
        end)
    end
    HC.installUiBattleHooks = installUiBattleHooks
end

-- =============================================================================
-- 7. TRILINGUAL LOCALIZATION (EN + RU + VI) & BOOT / REFRESH BRIDGES
-- =============================================================================
do
    local STR_EN, STR_RU, STR_VI = {}, {}, {}

    local function fillLang(out, key, reloadFmt)
        for _, d in ipairs(NEW_AMMO_DEFS) do
            local t = d[key] or d.en
            out[#out + 1] = { d.id .. ".name", t[1] }
            out[#out + 1] = { d.id .. ".description", t[2] }
            if d.reload and d.shellId then
                out[#out + 1] = { d.id .. "_reload.name", string.format(reloadFmt, t[1]) }
                out[#out + 1] = { d.id .. "_reload.description", t[2] }
            end
        end
    end

    fillLang(STR_EN, "en", "%s (Reload)")
    fillLang(STR_RU, "ru", "%s (переснаряжение)")
    fillLang(STR_VI, "vi", "%s (Nhồi lại vỏ)")

    local function applyPairs(tbl, pairsList)
        if type(tbl) ~= "table" then return tbl end
        local idx = {}
        for i = 1, #tbl do
            local r = tbl[i]
            if type(r) == "table" and type(r[1]) == "string" then idx[r[1]] = i end
        end
        for i = 1, #pairsList do
            local p = pairsList[i]
            local ex = idx[p[1]]
            if ex then tbl[ex][2] = p[2] else tbl[#tbl + 1] = { p[1], p[2] }; idx[p[1]] = #tbl end
        end
        return tbl
    end

    local LOCALES = {
        "en", "en_v2", "br", "br_v2", "ch", "ch_v2", "ch_tr", "ch_tr_v2",
        "de", "de_v2", "es", "es_v2", "fr", "fr_v2", "id", "id_v2",
        "it", "it_v2", "ja", "ja_v2", "ko", "ko_v2",
    }
    for _, code in ipairs(LOCALES) do
        ModAPI.onModule("lib.localization." .. code, function(tbl)
            local chosen = ((code == "en" or code == "en_v2") and isVietnameseActive()) and STR_VI or STR_EN
            return applyPairs(tbl, chosen)
        end)
    end
    ModAPI.onModule("lib.localization.ru_v2", function(tbl)
        return applyPairs(tbl, STR_RU)
    end)

    local function syncLiveStrings()
        local activePairs = isRussianActive() and STR_RU or (isVietnameseActive() and STR_VI or STR_EN)
        local gs = _G.strings
        if type(gs) == "table" then
            for i = 1, #activePairs do
                local fullKey, val = activePairs[i][1], activePairs[i][2]
                local dot = string.find(fullKey, ".", 1, true)
                if dot then
                    local id = string.sub(fullKey, 1, dot - 1)
                    local field = string.sub(fullKey, dot + 1)
                    if type(gs[id]) == "table" then gs[id][field] = val
                    elseif gs[id] == nil then gs[id] = { [field] = val } end
                else
                    gs[fullKey] = val
                end
            end
        end
        local m = _G.main
        if type(m) == "table" and type(m.itemlist) == "table" and type(m.itemlist.get) == "function" then
            local lk = isRussianActive() and "ru" or (isVietnameseActive() and "vi" or "en")
            for _, d in ipairs(NEW_AMMO_DEFS) do
                local ok, obj = pcall(m.itemlist.get, m.itemlist, d.id)
                if ok and type(obj) == "table" then
                    local loc = d[lk] or d.en
                    obj.name = loc[1]
                    obj.description = loc[2]
                end
            end
        end
        pcall(installWeaponSwitchButtons)
    end
    _G.__rc_hc_sync_lang = syncLiveStrings

    local function hookBaseRealisticCalibers()
        local rc = _G.RealisticCalibers
        if type(rc) == "table" and type(rc.refresh) == "function" and not rc.__hc_wrapped then
            rc.__hc_wrapped = true
            local origRefresh = rc.refresh
            rc.refresh = function(reason)
                local r = origRefresh(reason)
                reconcileHardcoreVisibility(reason and ("rc:" .. tostring(reason)) or nil)
                return r
            end
        end
    end

    if type(ModAPI.wrapClassMethod) == "function" then
        ModAPI.wrapClassMethod("item", "initAll", function(origFn, selfObj, ...)
            local r1, r2, r3 = origFn(selfObj, ...)
            hookBaseRealisticCalibers()
            syncAllSavedWeaponModes()
            reconcileHardcoreVisibility("itemlist_initAll")
            return r1, r2, r3
        end)
    end

    if ModAPI.events and type(ModAPI.events.on) == "function" then
        ModAPI.events.on("game:load:post", function()
            syncAllSavedWeaponModes()
            reconcileHardcoreVisibility("save_loaded")
            syncLiveStrings()
        end)
    end

    local function extractMutatedItemId(a, b)
        if type(b) == "string" then return b end
        if type(b) == "table" and type(b.id) == "string" then return b.id end
        if type(a) == "string" then return a end
        if type(a) == "table" and type(a.id) == "string" then return a.id end
        return nil
    end

    local function shouldReconcileForItem(itemId)
        if type(itemId) ~= "string" or itemId == "" then
            return true
        end
        if AMMO_TO_FAMILY[itemId] then
            return not (HC.activeAmmoIds and HC.activeAmmoIds[itemId])
        end
        if string.find(itemId, "^shell_") or string.find(itemId, "_shell$") then
            return not (HC.activeShellIds and HC.activeShellIds[itemId])
        end
        local m = _G.main
        if type(m) == "table" and type(m.itemlist) == "table" and type(m.itemlist.get) == "function" then
            local ok, obj = pcall(m.itemlist.get, m.itemlist, itemId)
            if ok and type(obj) == "table" and obj.ammo ~= nil then
                return true
            end
        end
        return false
    end

    local function wrapInvTable(inv)
        if type(inv) ~= "table" then return end
        for _, fn in ipairs({ "add", "putItemTo", "addItemInfo" }) do
            if type(inv[fn]) == "function" and not inv["__rc_hc_inv_" .. fn] then
                inv["__rc_hc_inv_" .. fn] = true
                local orig = inv[fn]
                inv[fn] = function(a, b, ...)
                    local r1, r2, r3 = orig(a, b, ...)
                    local itemId = extractMutatedItemId(a, b)
                    if shouldReconcileForItem(itemId) then
                        reconcileHardcoreVisibility(nil)
                    end
                    return r1, r2, r3
                end
            end
        end
    end

    local function wrapItemMethodTable(im)
        if type(im) ~= "table" then return end
        for _, fn in ipairs({ "addProtectQuantity", "setProtectQuantity" }) do
            if type(im[fn]) == "function" and not im["__rc_hc_im_" .. fn] then
                im["__rc_hc_im_" .. fn] = true
                local orig = im[fn]
                im[fn] = function(selfObj, ...)
                    local r1, r2, r3 = orig(selfObj, ...)
                    local itemId = type(selfObj) == "table" and selfObj.id or nil
                    if shouldReconcileForItem(itemId) then
                        reconcileHardcoreVisibility(nil)
                    end
                    return r1, r2, r3
                end
            end
        end
    end

    ModAPI.onModule("lib.inventory", function(invMod)
        wrapInvTable(invMod)
        if type(_G.main) == "table" and type(_G.main.inventory) == "table" then
            wrapInvTable(_G.main.inventory)
        end
        return invMod
    end)

    ModAPI.onModule("lib.items.method.item_method", function(itemMethod)
        wrapItemMethodTable(itemMethod)
        return itemMethod
    end)

    local function installLiveInventorySync()
        if type(_G.main) == "table" and type(_G.main.inventory) == "table" then
            wrapInvTable(_G.main.inventory)
        end
        wrapItemMethodTable(package.loaded["lib.items.method.item_method"])
    end

    ModAPI.onGameBoot(function()
        hookBaseRealisticCalibers()
        syncAllSavedWeaponModes()
        reconcileHardcoreVisibility("game_boot")
        syncLiveStrings()
        installLiveInventorySync()
        pcall(HC.installCombatHooks)
        pcall(HC.installUiBattleHooks)

        if timer and type(timer.performWithDelay) == "function" then
            timer.performWithDelay(180, function()
                hookBaseRealisticCalibers()
                installWeaponSwitchButtons()
                reconcileHardcoreVisibility(nil)
                syncLiveStrings()
            end)
            timer.performWithDelay(620, function()
                reconcileHardcoreVisibility(nil)
                syncLiveStrings()
            end)
        end
    end)
end

-- Public API for cross-mod & live test verification
_G.RealisticCalibersHardcore = {
    version = MOD_VERSION,
    getBallistics = function(ammoId) return BALLISTICS[ammoId] end,
    getFamily = function(ammoId) return AMMO_TO_FAMILY[ammoId] end,
    getFamilyOrder = function(family) return FAMILY_ORDERS[family] end,
    isAmmoActive = function(ammoId) return HC.activeAmmoIds[ammoId] == true end,
    isAmmoHidden = function(ammoId) return HC.hiddenAmmoIds[ammoId] == true end,
    switchWeaponAmmo = function(wId, ammoId, preferOwned) return switchWeaponAmmo(wId, ammoId, preferOwned) end,
    cycleBattleAmmo = function() return HC.cycleHeroBattleAmmo and HC.cycleHeroBattleAmmo() or false end,
    refreshBattleHud = function() return HC.refreshBattleHud and HC.refreshBattleHud() end,
    computeGostSplit = HC.computeGostSplit,
    refresh = function(reason) return reconcileHardcoreVisibility(reason or "manual") end,
    stats = HC.stats,
}
