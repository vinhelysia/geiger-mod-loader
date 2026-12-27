-- sb_data.lua: every number, list and text of the bunker. No game calls, so it can be checked outside the game.
local D = {}

D.ID = "sealed_bunker"
D.PACK_SHOTS = 28          -- shots per weapon that fit in the ammo pack
D.MAX_WEAPONS = 3
D.LIFT_EVERY = 3
D.SECTORS_PER_FLOOR = 2
D.STREAK_STEP = 0.10
D.STREAK_MAX = 1.0
D.ALARM_DOOR_DROP = 25

-- Entrances on the map, between the endgame cities: danger zones 8 to 10, open dry ground, a dry route to the next
-- town, and far enough from every settlement for the world map badge to stay visible.
D.SITES = {
    { id = "sb_granite", x = 5.3613, y = 6.1759, en = "Object Granite", vi = "Vật thể Granit", from = "Tyumen", to = "Omsk" },
    { id = "sb_basalt", x = 5.7280, y = 5.5200, en = "Object Basalt", vi = "Vật thể Bazan", from = "Tyumen", to = "Surgut" },
    { id = "sb_quartz", x = 6.2041, y = 6.7887, en = "Object Quartz", vi = "Vật thể Thạch Anh", from = "Omsk", to = "Novosibirsk" },
    { id = "sb_malachite", x = 7.3636, y = 6.6405, en = "Object Malachite", vi = "Vật thể Malachit", from = "Novosibirsk", to = "Krasnoyarsk" },
    { id = "sb_cobalt", x = 7.7650, y = 4.3560, en = "Object Cobalt", vi = "Vật thể Coban", from = "Norilsk", to = "Igarka" },
    { id = "sb_nephrite", x = 8.8027, y = 7.3146, en = "Object Nephrite", vi = "Vật thể Ngọc Bích", from = "Krasnoyarsk", to = "Irkutsk" },
    { id = "sb_obsidian", x = 11.4900, y = 7.6539, en = "Object Obsidian", vi = "Vật thể Hắc Diện", from = "Irkutsk", to = "Khabarovsk" },
    { id = "sb_diamond", x = 11.9200, y = 4.9278, en = "Object Diamond", vi = "Vật thể Kim Cương", from = "Yakutsk", to = "Khandyga" },
    { id = "sb_amber", x = 13.7575, y = 7.8311, en = "Object Amber", vi = "Vật thể Hổ Phách", from = "Khabarovsk", to = "Vladivostok" },
}
D.site = D.SITES[1]
function D.siteAt(x, y) -- the entrance the hero is standing at
    local best, dist
    for _, s in ipairs(D.SITES) do
        local d = (s.x - x) ^ 2 + (s.y - y) ^ 2
        if not dist or d < dist then best, dist = s, d end
    end
    return best
end

-- Text ---------------------------------------------------------------------------------------------------------
local EN = {
    place_sub = "Sealed bunker between %s and %s",
    prep_rules = "Armor, weapons, ammo and one companion go down. Medicine stays up here. Half of lost armor stays lost until a workshop.",
    weapons = "WEAPONS", companion = "COMPANION", start = "ENTRY FLOOR", none = "Alone", descend = "DESCEND",
    leave = "LEAVE", best = "Deepest floor cleared: B%d", best0 = "Nobody has come back up yet.",
    no_weapon = "Pick at least one weapon.", no_ammo = "no ammo", rounds = "%d rounds", melee = "no ammo needed",
    hurt = "Too weak", weapons_empty = "You carry no weapons.", floor = "B%d", sector = "Sector %d", lift = "Lift station",
    crate = "Crate", alarm = "Alarm", streak = "Bonus +%d%%", abandon = "Abandon", hostile = "Hostiles: %d",
    abandon_q = "Abandon the run? The crate stays below. Your gear comes back with you.", yes = "Abandon it", no = "Keep going",
    clear = "Sector clear. Search it, then pick a door.", free = "Free move", view = "View", lift_clear = "Station clear. The lift is waiting.",
    lift_locked = "The lift has no power while anyone is alive.", door_locked = "The door is locked while anyone is alive.",
    empty = "Nothing left here.", too_far = "No way to reach that.", wave = "ALARM! Reinforcements are at the doors.",
    dark = "Lights out. Restart the generator to aim.", lights = "Lights are back on.",
    dark_seen = "They can see in the dark. You cannot.", got = "Found: %s", ammo_got = "Ammo pack: +%d",
    healed = "Patched up: +%d health", heal_full = "Health is full. Medicine goes into the crate.",
    repaired = "Armor patched: +%d", repair_full = "Armor is fine. Parts go into the crate.",
    extract = "EXTRACT", deeper = "GO DEEPER", lift_title = "Lift station B%d",
    lift_text = "Ride up and keep the crate, or take it deeper and risk it.", next_floor = "Next: B%d, %s",
    bonus_line = "Crate bonus on extraction: +%d%%", banked = "Crate delivered", lost = "Crate lost",
    banked_text = "You made it up from B%d.", lost_text = "You were dragged out from B%d. The crate stayed below.",
    abandon_text = "You left B%d without the crate.", lost_items = "%d items left behind", ok = "BACK TO THE SURFACE",
    crate_empty = "The crate is empty.", unlocked = "New entry floor: B%d", loading = "Moving on",
    entry_note = "Deeper entries start without a bonus.",
    stunned = "Flashbang! You lose this turn.", dazzled = "Flashbang! You can barely see.",
    frag_out = "M67! Cover does not stop it.",
    gas_out = "Tear gas! Get out of the cloud.", gas_gone = "The gas has thinned out.", gas_safe = "Your gas mask holds.",
    gas_eyes = "Your eyes burn: less AP, shorter range.", gas_full = "You are choking! You need a gas mask.",
    fx_sb_stunned = "Stunned", fx_sb_dazzled = "Dazzled", fx_sb_gas_eyes = "Burning eyes", fx_sb_gas_full = "Choking on tear gas",
    face0 = "No mask. Tear gas will hurt you.", face1 = "%s: lungs covered, eyes are not. Tear gas will slow you.",
    face2 = "%s: tear gas cannot touch you.",
    gun_quiet = "Taken from an Unknown Operative. Suppressed: the target cannot strike back. Each attack fires %d x %s.",
    gun_loud = "Taken from an Unknown Operative. Not suppressed. Each attack fires %d x %s.",
    need_kit = "The sealed bunker needs Geiger UI Framework 2.2.0 or newer.",
    k_barracks = "Barracks", k_armory = "Armory", k_medical = "Medical bay", k_workshop = "Workshop", k_storage = "Storage",
    k_unknown = "Unknown", k_lift = "Lift",
    d_barracks = "more guards, better crate", d_armory = "ammunition", d_medical = "healing", d_workshop = "armor repair",
    d_storage = "mixed loot", d_unknown = "anything at all", d_lift = "commander, way out",
    s1 = "Raiders", s2 = "Raider veterans", s3 = "Infected ward", s4 = "Unknown Operatives",
}
local VI = {
    place_sub = "Hầm ngầm niêm phong giữa %s và %s",
    prep_rules = "Chỉ mang giáp, vũ khí, đạn và một bạn đồng hành. Thuốc men để lại trên này. Giáp hỏng chỉ hồi một nửa, tìm xưởng để vá.",
    weapons = "VŨ KHÍ", companion = "ĐỒNG HÀNH", start = "TẦNG BẮT ĐẦU", none = "Đi một mình", descend = "XUỐNG HẦM",
    leave = "RỜI ĐI", best = "Tầng sâu nhất đã dọn: B%d", best0 = "Chưa ai trở lên được.",
    no_weapon = "Hãy chọn ít nhất một vũ khí.", no_ammo = "hết đạn", rounds = "%d viên", melee = "không cần đạn",
    hurt = "Quá yếu", weapons_empty = "Bạn không mang vũ khí nào.", floor = "B%d", sector = "Khu %d", lift = "Trạm thang máy",
    crate = "Thùng đồ", alarm = "Báo động", streak = "Thưởng +%d%%", abandon = "Bỏ cuộc", hostile = "Kẻ địch: %d",
    abandon_q = "Bỏ chuyến này? Thùng đồ ở lại dưới hầm. Trang bị vẫn về cùng bạn.", yes = "Bỏ cuộc", no = "Đi tiếp",
    clear = "Khu đã sạch. Lục soát rồi chọn cửa.", free = "Đi tự do", view = "Xem", lift_clear = "Trạm đã sạch. Thang máy đang chờ.",
    lift_locked = "Thang máy không có điện khi còn kẻ địch.", door_locked = "Cửa khóa khi còn kẻ địch.",
    empty = "Không còn gì ở đây.", too_far = "Không có đường tới đó.", wave = "BÁO ĐỘNG! Quân tiếp viện đang ở cửa.",
    dark = "Mất điện. Khởi động máy phát để ngắm bắn chuẩn.", lights = "Đã có điện trở lại.",
    dark_seen = "Chúng nhìn được trong bóng tối. Bạn thì không.", got = "Tìm thấy: %s", ammo_got = "Túi đạn: +%d",
    healed = "Băng bó: +%d máu", heal_full = "Máu đã đầy. Thuốc được cho vào thùng.",
    repaired = "Vá giáp: +%d", repair_full = "Giáp còn tốt. Linh kiện cho vào thùng.",
    extract = "ĐI LÊN", deeper = "XUỐNG SÂU HƠN", lift_title = "Trạm thang máy B%d",
    lift_text = "Đi lên và giữ thùng đồ, hoặc mang nó xuống sâu hơn.", next_floor = "Tiếp theo: B%d, %s",
    bonus_line = "Thưởng khi đi lên: +%d%%", banked = "Đã đưa thùng lên", lost = "Mất thùng đồ",
    banked_text = "Bạn đã trở lên từ B%d.", lost_text = "Bạn được kéo ra từ B%d. Thùng đồ ở lại.",
    abandon_text = "Bạn rời B%d mà không có thùng đồ.", lost_items = "%d món bị bỏ lại", ok = "TRỞ LÊN MẶT ĐẤT",
    crate_empty = "Thùng trống.", unlocked = "Mở tầng bắt đầu: B%d", loading = "Đang di chuyển",
    entry_note = "Bắt đầu ở tầng sâu thì không có thưởng sẵn.",
    stunned = "Lựu đạn choáng! Bạn mất lượt này.", dazzled = "Lựu đạn choáng! Bạn gần như không thấy gì.",
    frag_out = "M67! Vật cản không đỡ được.",
    gas_out = "Hơi cay! Ra khỏi đám khói ngay.", gas_gone = "Hơi cay đã tan.", gas_safe = "Mặt nạ phòng độc vẫn kín.",
    gas_eyes = "Mắt cay xè: ít AP hơn, tầm bắn ngắn hơn.", gas_full = "Bạn đang ngạt thở! Cần mặt nạ phòng độc.",
    fx_sb_stunned = "Choáng", fx_sb_dazzled = "Lóa mắt", fx_sb_gas_eyes = "Cay mắt", fx_sb_gas_full = "Ngạt hơi cay",
    face0 = "Không có mặt nạ. Hơi cay sẽ gây sát thương.", face1 = "%s: che được phổi, không che mắt. Hơi cay sẽ làm bạn chậm lại.",
    face2 = "%s: hơi cay không làm gì được bạn.",
    gun_quiet = "Lấy từ Đặc vụ Vô danh. Có giảm thanh: mục tiêu không phản công được. Mỗi lần bắn tốn %d viên %s.",
    gun_loud = "Lấy từ Đặc vụ Vô danh. Không giảm thanh. Mỗi lần bắn tốn %d viên %s.",
    need_kit = "Hầm ngầm niêm phong cần Geiger UI Framework 2.2.0 trở lên.",
    k_barracks = "Trại lính", k_armory = "Kho vũ khí", k_medical = "Phòng y tế", k_workshop = "Xưởng", k_storage = "Kho",
    k_unknown = "Không rõ", k_lift = "Thang máy",
    d_barracks = "nhiều lính, đồ tốt hơn", d_armory = "đạn dược", d_medical = "hồi máu", d_workshop = "sửa giáp",
    d_storage = "đồ hỗn hợp", d_unknown = "bất cứ thứ gì", d_lift = "chỉ huy, lối ra",
    s1 = "Kẻ cướp", s2 = "Kẻ cướp kỳ cựu", s3 = "Khu nhiễm bệnh", s4 = "Đặc vụ Vô danh",
}
D.EN, D.VI = EN, VI
D.lang = "en"
function D.T(key, ...)
    local s = (D.lang == "vi" and VI[key]) or EN[key] or key
    if select("#", ...) > 0 then return string.format(s, ...) end
    return s
end
function D.siteName() return D.lang == "vi" and D.site.vi or D.site.en end

D.unitNames = {
    raider = "Raider", raider_shot = "Raider: shotgunner", raider_rifle = "Raider: rifleman", raider_fire = "Raider: firebug", raider_boss = "Raider: boss",
    guard = "Raider: trooper", guard_ar = "Raider: veteran", guard_mg = "Raider: gunner", guard_dmr = "Raider: marksman", guard_gren = "Raider: sapper", guard_boss = "Raider: warlord",
    mut = "Ward crawler", mut_run = "Ward runner", mut_spit = "Ward spitter", mut_dog = "Ward hound", mut_boss = "Ward brute",
    op_rifle = "Unknown Operative", op_cqb = "Unknown Operative: gunner", op_heavy = "Unknown Operative: breacher",
    op_marksman = "Unknown Operative: marksman", op_medic = "Unknown Operative: medic", op_commander = "Unknown Operative: commander",
}

-- Guns of the Unknown Operatives. A suppressed shot leaves the target no counterattack; a loud one does. ---------
D.guns = {
    { id = "mk16", name = "Mk 16", dmg = 1.10, range = 5, shots = 3, type = "assaultRifle", crit = 0.10 },
    { id = "hk416a5", name = "HK 416A5", dmg = 1.05, range = 5, shots = 4, type = "assaultRifle", crit = 0.10 },
    { id = "type20", name = "Type 20", dmg = 1.00, range = 5, shots = 3, type = "assaultRifle", crit = 0.12 },
    { id = "aug_a3", name = "AUG A3", dmg = 0.98, range = 6, shots = 3, type = "assaultRifle", crit = 0.10 },
    { id = "m4a1", name = "M4A1", dmg = 1.00, range = 5, shots = 4, type = "assaultRifle", crit = 0.08 },
    { id = "mcx", name = "MCX", dmg = 1.05, range = 5, shots = 3, type = "assaultRifle", crit = 0.14 },
    { id = "mp9n", name = "MP9-N", dmg = 0.80, range = 3, shots = 6, type = "smg", crit = 0.10 },
    { id = "mp5", name = "MP5", dmg = 0.82, range = 4, shots = 5, type = "smg", crit = 0.12 },
    { id = "mpx", name = "MPX", dmg = 0.84, range = 4, shots = 5, type = "smg", crit = 0.10 },
    { id = "ump45", name = "UMP 45", dmg = 0.92, range = 4, shots = 3, type = "smg", crit = 0.10 },
    { id = "mp7a1", name = "MP7A1", dmg = 0.86, range = 4, shots = 5, type = "smg", crit = 0.12, ap = true },
    { id = "p90", name = "P90", dmg = 0.94, range = 4, shots = 7, type = "smg", crit = 0.10, ap = true },
    { id = "sr25", name = "SR-25", dmg = 1.10, range = 7, shots = 1, type = "rifle", crit = 0.18 },
    { id = "rsass", name = "RSASS", dmg = 1.20, range = 7, shots = 1, type = "rifle", crit = 0.16, loud = true },
    { id = "m1a", name = "M1A", dmg = 1.14, range = 7, shots = 1, type = "rifle", crit = 0.14 },
    { id = "m60e6", name = "M60E6", dmg = 1.12, range = 5, shots = 6, type = "machineGun", crit = 0.06, loud = true },
}
local gunTag = { smg = "pistol_tag", assaultRifle = "assault_rifle_tag", rifle = "rifle_tag", machineGun = "machine_gun_tag" }

-- Sounds of the Unknown Operatives: several takes per gun, and the number of lines per event for three voices
-- (1 and 2 are operators, 3 is the commander). -------------------------------------------------------------------
D.SHOT_TAKES = 4
D.voiceLines = {
    contact = { 5, 5, 5 }, attack = { 8, 8, 11 }, push = { 5, 6, 5 }, hit = { 4, 4, 5 }, pain = { 6, 6, 6 }, death = { 5, 5, 5 },
    mandown = { 6, 6, 5 }, reload = { 3, 4, 4 }, grenade = { 3, 3, 3 }, kill = { 4, 4, 4 }, wave = { 4, 4, 4 },
    flash = { 1, 1, 2 }, gas = { 1, 1, 5 }, frag = { 2, 2, 5 },
}
function D.shotId(gun, take) return "sb_shot_" .. gun .. (take and take > 1 and "_" .. take or "") end
function D.voiceId(who, event, i) return "sb_v" .. who .. "_" .. event .. "_" .. i end
D.shotGun = {} -- "sb_shot_mk16" -> "mk16"
for _, g in ipairs(D.guns) do D.shotGun[D.shotId(g.id)] = g.id end
D.burst = { sb_fx_bang = true, sb_fx_gas = true, sb_fx_frag = true } -- the sounds of a grenade going off
D.fx = { "pin", "bang", "frag", "ring", "gas", "cough_1", "cough_2", "cough_3" }
local function eachSound(fn) -- fn(sound id, file name)
    for _, n in ipairs(D.fx) do fn("sb_fx_" .. n, "fx_" .. n .. ".ogg") end
    for _, g in ipairs(D.guns) do
        for i = 1, D.SHOT_TAKES do fn(D.shotId(g.id, i), "shot_" .. g.id .. "_" .. i .. ".ogg") end
    end
    for event, count in pairs(D.voiceLines) do
        for who = 1, #count do
            for i = 1, count[who] do fn(D.voiceId(who, event, i), "v" .. who .. "_" .. event .. "_" .. i .. ".ogg") end
        end
    end
end
function D.newSounds()
    local out = {}
    eachSound(function(id, file) out[#out + 1] = { id = id, pathFile = "sound/android/sb/" .. file } end)
    return out
end

-- Grenades of the Unknown Operatives. Turns are the hero's turns; distances are cells. ---------------------------
D.nade = {
    RANGE = 5, FIRST_TURN = 2, GAP = 2, BRACED = 3, CHANCE = 60, CLOUD_TURNS = 3, COUGHS = 3,
    roles = { -- who throws what
        rifle = { flash = true, gas = true, frag = true }, cqb = { flash = true, gas = true, frag = true },
        heavy = { flash = true, gas = true, frag = true }, commander = { flash = true, gas = true, frag = true },
        marksman = { frag = true },
    },
    stock = { [10] = { 1, 1, 1 }, [11] = { 2, 1, 1 }, [12] = { 2, 2, 2 } }, -- flashbangs, canisters, M67s
    frag = { id = "sb_m67", dmg = 1.25, onTarget = 60 }, -- against a rifle shot of that floor; half of it one cell away
    flash = { id = "sb_m7290", near = 65 }, -- lands within one cell of the hero in 65 of 100 throws
    gas = {
        id = "sb_cs8230",
        [0] = { effect = "sb_gas_full", ap = 2, damage = 0.08 }, -- nothing over the face
        [1] = { effect = "sb_gas_eyes", ap = 1 }, -- a respirator: lungs safe, eyes open
    },
    effects = { sb_stunned = 1, sb_dazzled = 2, sb_gas_eyes = 1, sb_gas_full = 2 }, -- how many turns each one lasts
}
function D.newEffects()
    local ranged = { { "weapon", "tagList", "range_tag" } }
    local last = D.nade.effects
    return {
        -- heroes are immune to the game's own "stuned"; the tag still lets items and perks that block stuns do so
        { id = "sb_stunned", name = EN.fx_sb_stunned, iconFile = "stuned", durationInRound = last.sb_stunned, effect = { isStun = true }, tagList = { "debuff", "stun_tag" } },
        { id = "sb_dazzled", name = EN.fx_sb_dazzled, iconFile = "blindness", durationInRound = last.sb_dazzled, effect = { missChance = 0.35 }, tagList = { "debuff" } },
        { id = "sb_gas_eyes", name = EN.fx_sb_gas_eyes, iconFile = "blindness", durationInRound = last.sb_gas_eyes, effect = { missChance = 0.15, apMax = -1 }, effectWeapon = { range = -1 }, need = ranged, tagList = { "debuff" } },
        { id = "sb_gas_full", name = EN.fx_sb_gas_full, iconFile = "poison", durationInRound = last.sb_gas_full, effect = { missChance = 0.30, apMax = -2 }, effectWeapon = { range = -2 }, need = ranged, tagList = { "debuff" } },
    }
end

-- Enemy roles. hp / ar / dmg are multipliers on the floor curve. ------------------------------------------------
D.kinds = {
    { id = "raider", s = 1, icon = "bandit/a2", gun = "pps", hp = 1, ar = 1, dmg = 1, traits = { "coward", "sniper" } },
    { id = "raider_shot", s = 1, icon = "bandit/a1", gun = "homemade_rifle", hp = 1.2, ar = 0.8, dmg = 1.15, traits = { "coward", "sniper", "saboteur" } },
    { id = "raider_rifle", s = 1, icon = "bandit/r2", gun = "mosin", hp = 0.8, ar = 1.1, dmg = 1.1, traits = { "coward", "sniper" } },
    { id = "raider_fire", s = 1, icon = "bandit/g1", gun = "cocktail_molotov", hp = 0.8, ar = 0.7, dmg = 0.6, traits = { "coward", "saboteur" } },
    { id = "raider_boss", s = 1, boss = true, icon = "bandit/boss1", gun = "pk", hp = 2.6, ar = 2.4, dmg = 1.25, traits = { "coward", "sniper" } },

    { id = "guard", s = 2, icon = "bandit/a4", gun = "aks74u", hp = 1, ar = 1, dmg = 1, traits = { "coward", "sniper" } },
    { id = "guard_ar", s = 2, icon = "bandit/a5", gun = "ak74", hp = 1, ar = 1.1, dmg = 1.15, traits = { "coward", "sniper" } },
    { id = "guard_mg", s = 2, icon = "bandit/mg2", gun = "dp", hp = 1.2, ar = 1.35, dmg = 1.25, traits = { "coward", "sniper" } },
    { id = "guard_dmr", s = 2, icon = "bandit/r3", gun = "svt", hp = 0.8, ar = 0.85, dmg = 1.2, traits = { "coward", "sniper" } },
    { id = "guard_gren", s = 2, icon = "bandit/g2", gun = "gunpowder_grenade", hp = 0.9, ar = 0.9, dmg = 0.6, traits = { "coward", "saboteur" } },
    { id = "guard_boss", s = 2, boss = true, icon = "bandit/boss2", gun = "pk", hp = 2.4, ar = 2.3, dmg = 1.35, traits = { "coward", "sniper" } },

    { id = "mut", s = 3, icon = "emba/snyten_bugai", gun = "bio_claw", hp = 1, ar = 1, dmg = 1 },
    { id = "mut_run", s = 3, icon = "emba/snyten_bouncer", gun = "bio_claw", hp = 0.75, ar = 0.4, dmg = 0.85, speed = 3 },
    { id = "mut_spit", s = 3, icon = "emba/snyten_stervec", gun = "spore_shotgun", hp = 0.8, ar = 0.8, dmg = 0.8 },
    { id = "mut_dog", s = 3, icon = "emba/trupoyed_dog", gun = "bio_claw_jaw", hp = 0.9, ar = 0, dmg = 1.05, speed = 3 },
    { id = "mut_boss", s = 3, boss = true, icon = "emba/trupoyed_bear", gun = "bio_claw_cut", hp = 3.2, ar = 1.5, dmg = 1.6 },
}
local function op(id, icon, guns, t)
    for i = 1, #guns do
        local k = { id = id .. "_" .. guns[i], name = id, s = 4, icon = "sb/" .. icon, gun = "sb_" .. guns[i], gunMult = guns[i], op = true, traits = { "coward", "sniper" } }
        for n, v in pairs(t) do k[n] = v end
        D.kinds[#D.kinds + 1] = k
    end
end
op("op_rifle", "op_rifle", { "mk16", "hk416a5", "type20", "aug_a3", "m4a1" }, { hp = 1, ar = 1, dmg = 1 })
op("op_cqb", "op_cqb", { "mp9n", "mp5", "mpx", "mp7a1" }, { hp = 1, ar = 0.9, dmg = 1, speed = 3 })
op("op_heavy", "op_heavy", { "p90", "m60e6" }, { hp = 1.3, ar = 1.6, dmg = 1 })
op("op_marksman", "op_marksman", { "mcx", "sr25", "rsass", "m1a" }, { hp = 0.8, ar = 0.8, dmg = 1.2, range = 7 })
op("op_medic", "op_medic", { "ump45" }, { hp = 1, ar = 0.85, dmg = 0.85, heal = true, archetype = "bandit_healer" })
op("op_commander", "op_commander", { "mk16" }, { hp = 2.2, ar = 2.3, dmg = 1.3, boss = true })

-- Floor curve: fixed per floor, never tied to the hero's level. ------------------------------------------------
D.curve = {
    { hp = 120, ar = 320, dmg = 42 }, { hp = 135, ar = 430, dmg = 50 }, { hp = 150, ar = 560, dmg = 58 },
    { hp = 140, ar = 1100, dmg = 85 }, { hp = 150, ar = 1350, dmg = 100 }, { hp = 160, ar = 1600, dmg = 115 },
    { hp = 640, ar = 260, dmg = 120 }, { hp = 820, ar = 340, dmg = 145 }, { hp = 1020, ar = 420, dmg = 170 },
    { hp = 200, ar = 2500, dmg = 215 }, { hp = 215, ar = 2900, dmg = 245 }, { hp = 230, ar = 3300, dmg = 275 },
}
D.BASE_FLOORS = #D.curve
function D.stratum(floor) return math.floor(((floor - 1) % D.BASE_FLOORS) / 3) + 1 end
function D.baseFloor(floor) return ((floor - 1) % D.BASE_FLOORS) + 1 end
function D.loopMult(floor) -- floors past B12 repeat the bunker, stronger than B12 every time
    if floor <= D.BASE_FLOORS then return nil end
    local target, base = D.curve[D.BASE_FLOORS], D.curve[D.baseFloor(floor)]
    local grow = 1.10 ^ (floor - D.BASE_FLOORS)
    local tough = (target.hp + target.ar) / (base.hp + base.ar) * grow
    return { hp = tough, armor = tough, damage = target.dmg / base.dmg * grow }
end
function D.unitId(kindId, floor) return "sb_" .. kindId .. "_" .. D.baseFloor(floor) end

D.power = {} -- how hard a unit hits next to the plain damage of its floor
function D.newUnits()
    local out, gunById = {}, {}
    for _, g in ipairs(D.guns) do gunById[g.id] = g end
    for _, k in ipairs(D.kinds) do
        for i = 1, 3 do
            local f = (k.s - 1) * 3 + i
            local c = D.curve[f]
            local g = k.gunMult and gunById[k.gunMult]
            local d = c.dmg * k.dmg * (g and g.dmg or 1)
            local weapon = { id = k.gun, damage = { math.floor(d * 0.9), math.ceil(d * 1.1) }, tagList = { k.s == 3 and "biomutant_tag" or "human_tag" } }
            if k.gun == "mosin" or k.gun == "svt" then weapon.isArmorPiercing = false end
            if k.range then weapon.range = k.range end
            local u = {
                id = "sb_" .. k.id .. "_" .. f, template = k.s == 3 and "biomutant" or "bandit",
                name = D.unitNames[k.name or k.id],
                hp = math.floor(c.hp * k.hp), armor = math.floor(c.ar * k.ar), speed = k.speed or 2, maxMove = 1,
                exp = math.floor((6 + f * 5) * (k.boss and 4 or 1)), iconLayer = { imageFile = k.icon },
                weaponList = { weapon }, loot = {}, tagList = { "sb_unit" },
            }
            D.power[u.id] = d / c.dmg
            if k.traits then
                u.traitList = {}
                for t = 1, #k.traits do u.traitList[t] = k.traits[t] end
            end
            if k.archetype then u.archetypeId = k.archetype end
            if k.heal then
                local h = c.ar * 0.10
                u.weaponList[2] = { id = "witch_heal", healing = { math.floor(h * 0.9), math.ceil(h * 1.1) }, tagList = { "human_tag" } }
            end
            if (u.armor or 0) <= 0 then u.armor = nil end
            out[#out + 1] = u
        end
    end
    return out
end

function D.newGuns()
    local out = {}
    for _, g in ipairs(D.guns) do
        out[#out + 1] = {
            id = "sb_" .. g.id, name = g.name, ap = 1, range = g.range, damage = { 100, 120 }, chanceCrit = g.crit,
            destroyDurability = 2, isIgnoreCounterAttack = not g.loud or nil, isArmorPiercing = g.ap or nil, traumaGroupId = "firearm",
            iconFile = "sb_" .. g.id, imageFile = "sb_" .. g.id,
            tagList = { "range_tag", "firearm_tag", gunTag[g.type] },
            animTable = { onAttack = { id = "projectile_attack", shotNum = g.shots, type = g.type, soundId = D.shotId(g.id) } },
        }
    end
    local function nade(id, name, file, anim, more)
        anim.id, anim.imagePath, anim.grenadeSize, anim.soundId = "grenade_attack", "image/battle/sb/" .. file .. ".png", 0.8, "sb_fx_pin"
        local w = {
            id = id, name = name, ap = 1, range = D.nade.RANGE, damage = { 1, 1 }, explosionForce = 1, isTargetExplosion = true, isIgnoreWall = true,
            iconFile = "sb_mk16", imageFile = "sb_mk16", tagList = { "grenade_tag" }, animTable = { onAttack = anim },
        }
        for key, value in pairs(more or {}) do w[key] = value end
        out[#out + 1] = w
    end
    nade(D.nade.flash.id, "M7290", "nade_flash", { type = "flash", explosionSoundId = "sb_fx_bang" })
    nade(D.nade.gas.id, "8230 CS", "nade_gas", { type = "ch_grenade_cloud", explosionSoundId = "sb_fx_gas" })
    nade(D.nade.frag.id, "M67", "nade_m67", { type = "f_1", explosionSoundId = "sb_fx_frag" },
        { isHalfDamage = true, destroyDurability = 3, destroyDurabilityAOE = 3, traumaGroupId = "firearm", tagList = { "explosive_tag", "grenade_tag" } })
    return out
end

-- Terrain ------------------------------------------------------------------------------------------------------
D.containers = {
    ammo = { noise = 20 }, med = { noise = 15 }, locker = { noise = 20 }, crates = { noise = 25 }, bench = { noise = 30 }, safe = { noise = 45 },
    drop = { noise = 5 }, -- the gear of a fallen operative
}
function D.boxOf(id) -- "sb_crates_3" -> "crates"; nil for a searched container and for anything else
    local box = type(id) == "string" and not id:find("_used$") and id:match("^sb_(%a+)")
    return box and D.containers[box] and box or nil
end
local props = { -- id, sprite, sprite after use, width
    { "ammo", "ammo", "ammo_open", 0.84 }, { "med", "med", "med_open", 0.82 }, { "locker", "locker", "locker_open", 0.90 },
    { "safe", "safe", "safe_open", 0.84 }, { "bench", "bench", nil, 0.94 }, { "door", "door", "door_open", 1.0 },
    { "lift", "lift", "lift_open", 1.0 }, { "generator", "generator", nil, 0.92 },
}
for s = 1, 4 do props[#props + 1] = { "crates_" .. s, "crates_" .. s, "crates_" .. s .. "_open", 0.92 } end
D.furniture = { { "@couch", "@table" }, { "bed_2", "@desk" }, { "bed_3", "@laboratory_table2" }, { "bed_4", "gear_4" } }
D.marks = { -- litter per depth, the game's own pictures
    { "garbage_bottles", "garbage_newspapers", "remains_of_stones" }, { "garbage_newspapers", "puddle_bitume", "remains_of_stones" },
    { "bug_blood1", "blood3", "bug_blood3" }, { "blood1", "puddle_bitume", "trace" },
}
D.lamps = { -- bulbs in each room picture: grid x, strength, colour. The first one flickers.
    { { 6, 1.0, { 1, 0.80, 0.46 } }, { 10, 0.8, { 1, 0.80, 0.46 } } }, { { 14, 0.7, { 0.88, 0.95, 0.84 } }, { 6, 0.6, { 0.88, 0.95, 0.84 } } },
    { { 14, 1.0, { 0.76, 0.92, 0.58 } }, { 6, 0.8, { 0.76, 0.92, 0.58 } } }, { { 14, 0.7, { 0.86, 0.91, 1 } }, { 6, 0.6, { 0.86, 0.91, 1 } } },
    lift = { { 6.5, 1.0, { 1, 0.72, 0.34 } }, { 9.5, 1.0, { 1, 0.72, 0.34 } } },
}
function D.newTerrain(floorId)
    local out = {}
    local function img(name, w) -- "@couch" is the game's own picture, read from the game's files
        local file = name:sub(1, 1) == "@" and name:sub(2) or "sb_" .. name
        return { [2] = { id = "img", image = "image/battle/terrain/" .. file .. ".png", width = w } }
    end
    for _, p in ipairs(props) do
        out[#out + 1] = { id = "sb_" .. p[1], isImpassable = true, isBarrier = true, destroyToTerrain = "sb_" .. p[1] .. "_used", layerList = img(p[2], p[4]) }
        out[#out + 1] = { id = "sb_" .. p[1] .. "_used", isImpassable = true, isBarrier = true, destroyToTerrain = floorId, layerList = img(p[3] or p[2], p[4]) }
    end
    out[#out + 1] = { id = "sb_wall", isImpassable = true, isBarrier = true, destroyToTerrain = floorId, layerList = img("blank", 0.5) }
    for s = 1, 4 do -- every depth has its own cover and furniture
        out[#out + 1] = { id = "sb_part_" .. s, isImpassable = true, isBarrier = true, destroyToTerrain = floorId, layerList = img("part_" .. s, 1.0) }
        out[#out + 1] = { id = "sb_cap_" .. s, isImpassable = true, isBarrier = true, destroyToTerrain = floorId, layerList = img("cap_" .. s, 1.0) }
        out[#out + 1] = { id = "sb_tall_" .. s, isImpassable = true, isBarrier = true, destroyToTerrain = floorId, layerList = img("tall_" .. s, 0.98) }
        out[#out + 1] = { id = "sb_low_" .. s, isCover = true, missChance = 0.5, durability = 3, destroyToTerrain = floorId, soundDestroy = "terrain_wood", layerList = img("low_" .. s, 0.96) }
        out[#out + 1] = { id = "sb_bed_" .. s, isImpassable = true, durability = 4, destroyToTerrain = floorId, soundDestroy = "terrain_metal", layerList = img(D.furniture[s][1], 0.98) }
        out[#out + 1] = { id = "sb_gear_" .. s, isImpassable = true, durability = 4, destroyToTerrain = floorId, soundDestroy = "terrain_metal", layerList = img(D.furniture[s][2], 0.96) }
    end
    return out
end

-- Rooms: 15 wide, 12 deep. The top row is the back wall with the doors in it, the hero starts at the bottom. ------
-- # wall  . floor  W inner wall  P tall cover  B low cover  K furniture  G generator  c container  1 2 3 doors  L lift  H hero  A companion  e enemy
D.COLS, D.ROWS = 15, 12
D.layouts = {
    { "###1###2###3###", "c...e.....e...c", ".P..P.....P..P.", "...B...e...B...", "K.e...BBB...e.K", ".P..P.....P..P.",
      "...B...e...B...", "c.....B.B.....c", ".P..P.....P..P.", "K..B.......B..K", "G.............c", "c.....H.A.....c" },
    { "###1###2###3###", "c...W..e..W...c", "....W.....W...c", "e...W.B.B.W...e", "...............", "WW.WW..P..WW.WW",
      "....B.....B....", "..e....e....e..", "PP..B.....B..PP", "...............", "W.WWW.B.B.WWW.W", "c.G...AH....K.c" },
    { "###1###2###3###", "c...e.....e...c", "..B.........B..", "....WWW.WWW....", ".e..W.....W..e.", "....W..c..W....",
      "P...W..e..W...P", "....WWW.WWW....", "..B....B....B..", "K..P..e.e..P..K", "G.............c", "c....A.H......c" },
    { "###1###2###3###", "c..e.......e..c", "WWW....B....WWW", ".....P...P.....", ".e.B.......B.e.", "WWW....e....WWW",
      "c....P...P....c", "...B.......B...", "WWW....B....WWW", "K.....e.e.....K", "...P.......P..G", "c......H.A....c" },
    { "###1###2###3###", "c.....e....e..c", "...B.......B...", "..e..P...P.....", "WWWWWW...WWWW..", "K....B.e......c",
      ".......P....B..", "..WWWW...WWWWWW", ".e...B.....e..K", "...P...e...P...", ".B...........B.", "c.G...A.H.....c" },
    { "###1###2###3###", "c..e.......e..c", "K......W......K", "..B.P..W..P.B..", "...e...W...e...", "e.....e.e.....e",
      "WWW.WW.B.WW.WWW", ".......W.......", "..B.P..W..P.B..", "c......W......c", "G..............", "c....A..H.....c" },
    { "###1###2###3###", "c.....e.e.....c", ".PP.PP...PP.PP.", ".e...........e.", ".BB.PP...PP.BB.", "K......e......K",
      ".PP.BB.B.BB.PP.", "...............", ".PP.PP...PP.PP.", "c...e.....e...c", ".BB...B.B...BB.", "G.....H.A.....c" },
    { "###1###2###3###", "....e.....e...c", "...B.......B...", "WWWW.WW.P....P.", "c.....W....B...", ".e....W..e...e.",
      "c...B.W........", "WWWWWWW.B..PP..", "K.............K", "..P..e...B..e..", ".B....B.......c", "c.G....H.A....c" },
}
D.liftLayouts = {
    { "#######L#######", "c...e.....e...c", "..P..B...B..P..", "...............", "BB..e.P.P.e..BB", "K.............K",
      "....P..e..P....", "BB...........BB", "...e..B.B..e...", "..P.........P..", "G.............c", "c.....H.A.....c" },
    { "#######L#######", "c..e.......e..c", "....WW...WW....", ".B..W..e..W..B.", "....W.....W....", "P..e..B.B..e..P",
      "...............", "WWW..P...P..WWW", "c......e......c", "..B..B...B..B..", "K.............G", "c....A..H.....c" },
}
D.TILE = { ["#"] = "sb_wall", P = "sb_tall_", B = "sb_low_", K = { "sb_bed_", "sb_gear_" }, L = "sb_lift" } -- a trailing _ takes the depth

-- What stands in each kind of sector, and how many enemies come with it. ----------------------------------------
D.sectors = {
    barracks = { boxes = { "locker", "safe", "locker", "crates" }, extra = 2, weight = 3 },
    armory = { boxes = { "ammo", "ammo", "safe" }, extra = 0, weight = 3 },
    medical = { boxes = { "med", "med", "locker" }, extra = 0, weight = 3 },
    workshop = { boxes = { "bench", "crates", "locker" }, extra = 0, weight = 2 },
    storage = { boxes = { "crates", "crates", "safe", "locker" }, extra = 1, weight = 2 },
    unknown = { boxes = { "safe", "ammo", "med", "safe" }, extra = 1, weight = 2, from = 4 },
    lift = { boxes = { "ammo", "med", "bench", "safe" }, extra = 0 },
}
D.sectorOrder = { "armory", "medical", "barracks", "workshop", "storage", "unknown" }
D.liftBoss = { "raider_boss", "guard_boss", "mut_boss", "op_commander_mk16" }

-- Crate items by stratum: { item id, least, most, weight } ------------------------------------------------------
D.loot = {
    locker = {
        { { "simple_part", 2, 5, 4 }, { "scrap_metal", 3, 8, 4 }, { "tape", 1, 3, 3 }, { "gunpowder", 20, 60, 3 }, { "batteryaaa", 1, 3, 2 }, { "gasmask_filter", 1, 1, 1 } },
        { { "simple_part", 4, 8, 3 }, { "complex_part", 1, 2, 4 }, { "gunpowder", 40, 90, 3 }, { "gasmask_filter", 1, 2, 2 }, { "weapons_parts", 1, 2, 3 }, { "watch", 1, 1, 1 } },
        { { "complex_part", 1, 3, 3 }, { "antirad", 1, 2, 4 }, { "gasmask_filter", 1, 3, 3 }, { "penicillin", 1, 1, 3 }, { "stimulant", 1, 1, 2 }, { "acid_gland", 1, 3, 2 } },
        { { "complex_part", 2, 4, 3 }, { "advanced_part", 1, 1, 2 }, { "armortile", 1, 2, 4 }, { "assault_rifle_parts", 1, 1, 3 }, { "electronic_part", 2, 4, 3 }, { "stimulant", 1, 2, 2 } },
    },
    crates = {
        { { "scrap_metal", 6, 14, 4 }, { "nail", 10, 25, 3 }, { "steel", 1, 2, 2 }, { "scrap_copper", 2, 5, 3 }, { "simple_part", 3, 6, 3 }, { "cable", 1, 2, 2 } },
        { { "steel", 2, 4, 4 }, { "aluminium", 1, 3, 3 }, { "complex_part", 1, 2, 3 }, { "electro_motor", 1, 1, 2 }, { "weapons_parts", 1, 3, 3 }, { "gunpowder", 60, 120, 2 } },
        { { "sulfuric_acid", 1, 2, 3 }, { "titan", 1, 1, 2 }, { "electronic_part", 2, 4, 3 }, { "capacitor", 1, 3, 3 }, { "antirad", 1, 2, 3 }, { "steel", 3, 5, 2 } },
        { { "titan", 1, 3, 4 }, { "armortile", 1, 3, 4 }, { "advanced_part", 1, 2, 2 }, { "machine_gun_parts", 1, 1, 2 }, { "plastic_explosives", 1, 2, 3 }, { "capacitor", 2, 4, 2 } },
    },
    safe = {
        { { "jewelry", 1, 2, 3 }, { "gold", 1, 1, 1 }, { "pistol_parts", 1, 1, 3 }, { "watch", 1, 1, 3 }, { "weapons_parts", 1, 2, 3 } },
        { { "gold", 1, 2, 2 }, { "rifle_parts", 1, 1, 3 }, { "assault_rifle_parts", 1, 1, 3 }, { "watch_rare", 1, 1, 2 }, { "plastic_explosives", 1, 1, 2 } },
        { { "surgery_kit", 1, 1, 3 }, { "gold", 1, 2, 2 }, { "stimulant", 1, 3, 3 }, { "nuclear_battery", 1, 1, 1 }, { "titan", 1, 2, 3 } },
        { { "advanced_part", 1, 2, 4 }, { "nuclear_battery", 1, 1, 2 }, { "gold", 2, 3, 3 }, { "machine_gun_parts", 1, 2, 3 }, { "assault_rifle_parts", 1, 2, 4 }, { "armortile", 2, 4, 3 } },
    },
    med = { { { "medicine4", 1, 1, 1 } }, { { "medicine4", 1, 2, 2 }, { "penicillin", 1, 1, 1 } }, { { "penicillin", 1, 1, 2 }, { "antirad", 1, 2, 2 } }, { { "surgery_kit", 1, 1, 1 }, { "stimulant", 1, 1, 2 } } },
    bench = { { { "simple_part", 2, 4, 1 } }, { { "complex_part", 1, 2, 1 } }, { { "complex_part", 2, 3, 1 } }, { { "armortile", 1, 1, 1 } } },
}
D.rolls = { locker = 1, crates = 2, safe = 2, med = 1, bench = 1 }
D.bossChest = { "miniboss_chest_2", "miniboss_chest_3", "miniboss_chest_4", "miniboss_chest_5" }

function D.assets()
    local a = {}
    for _, n in ipairs({ "ammo", "ammo_open", "med", "med_open", "locker", "locker_open", "safe", "safe_open", "bench", "door", "door_open", "lift", "lift_open", "generator", "blank" }) do
        a["image/battle/terrain/sb_" .. n .. ".png"] = "assets/prop_" .. n .. ".png"
    end
    for s = 1, 4 do
        for _, n in ipairs({ "part_" .. s, "cap_" .. s, "tall_" .. s, "low_" .. s, "crates_" .. s, "crates_" .. s .. "_open" }) do
            a["image/battle/terrain/sb_" .. n .. ".png"] = "assets/prop_" .. n .. ".png"
        end
        for _, n in ipairs(D.furniture[s]) do
            if n:sub(1, 1) ~= "@" then a["image/battle/terrain/sb_" .. n .. ".png"] = "assets/prop_" .. n .. ".png" end
        end
        a["image/battle/sb/room_" .. s .. ".jpg"] = "assets/room_" .. s .. ".jpg"
    end
    a["image/battle/sb/room_lift.jpg"] = "assets/room_lift.jpg"
    a["image/battle/sb/glow.png"] = "assets/glow.png"
    for _, g in ipairs(D.guns) do
        a["image/battle/weapon_icon/sb_" .. g.id .. ".png"] = "assets/sil_" .. g.id .. ".png"
        a["image/items/sb_" .. g.id .. ".png"] = "assets/gun_" .. g.id .. ".png"
    end
    for _, n in ipairs({ "rifle", "cqb", "heavy", "marksman", "medic", "commander" }) do
        a["image/battle/unit_icon/sb/op_" .. n .. ".png"] = "assets/op_" .. n .. ".png"
    end
    for _, n in ipairs({ "barracks", "armory", "medical", "workshop", "storage", "lift", "alarm", "door", "nvg", "unknown", "stairs", "crate" }) do
        a["image/battle/sb/ic_" .. n .. ".png"] = "assets/ic_" .. n .. ".png"
    end
    for _, n in ipairs({ "nade_flash", "nade_gas", "nade_m67", "gas_1", "gas_2", "gas_3" }) do a["image/battle/sb/" .. n .. ".png"] = "assets/" .. n .. ".png" end
    a["image/battle/sb/lift_station.png"] = "assets/lift_station.png"
    a["image/location/sb_entrance.png"] = "assets/entrance.png"
    a["image/location/sb_map_badge.png"] = "assets/map_badge.png"
    eachSound(function(_, file) a["sound/android/sb/" .. file] = "sounds/" .. file end)
    return a
end
function D.icon(name) return "image/battle/sb/ic_" .. name .. ".png" end

return D
