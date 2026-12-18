-- wpo_data.lua: 4 Specialization Trees, Rank-4 Keystone template, Level 150 prestige
-- cap, 36 custom Pack A/B perks + 18 linked battle perks, weapon tag pass, and
-- EN/VI localization. Strict Lua 5.1 (<= 120 locals per function).

local Data = {}

Data.MOD_ID = "wasteland_perk_overhaul"
Data.VERSION = "1.2.2"
Data.MAX_LEVEL = 150

Data.RETIRED_IDS = {}

Data.TREES = {
    {
        id = "firearms",
        icon = "image/interface/icon/icon_target.png",
        name = { en = "Firearms & Ballistics", vi = "Hỏa Lực & Đạn Đạo" },
        sub = { en = "Gunplay, Crit & Armor Piercing", vi = "Xạ kích, Chí mạng & Xuyên giáp" },
    },
    {
        id = "tactics",
        icon = "image/interface/icon/icon_fight.png",
        name = { en = "Tactical Command", vi = "Chỉ Huy Chiến Thuật" },
        sub = { en = "AP Economy, Cover & Overwatch", vi = "Điểm AP, Che chắn & Phản kích" },
    },
    {
        id = "survival",
        icon = "image/interface/icon/icon_healing.png",
        name = { en = "Survival & Medicine", vi = "Sinh Tồn & Y Tế" },
        sub = { en = "Metabolism, Stealth & Bio-Shield", vi = "Trao đổi chất, Ẩn thân & Sinh học" },
    },
    {
        id = "industry",
        icon = "image/interface/icon/icon_lab.png",
        name = { en = "Industry & Logistics", vi = "Công Nghiệp & Hậu Cần" },
        sub = { en = "Crafting, Salvage & Heavy Convoy", vi = "Chế tạo, Nhặt đồ & Vận tải" },
    },
}

Data.ASSET_MAP = {
    ["mods/wasteland_perk_overhaul/assets/ui/wpo_hex_t1.png"] = "mods/wasteland_perk_overhaul/assets/ui/wpo_hex_t1.png",
    ["mods/wasteland_perk_overhaul/assets/ui/wpo_hex_t2.png"] = "mods/wasteland_perk_overhaul/assets/ui/wpo_hex_t2.png",
    ["mods/wasteland_perk_overhaul/assets/ui/wpo_hex_t3.png"] = "mods/wasteland_perk_overhaul/assets/ui/wpo_hex_t3.png",
    ["mods/wasteland_perk_overhaul/assets/ui/wpo_hex_t4.png"] = "mods/wasteland_perk_overhaul/assets/ui/wpo_hex_t4.png",
    ["mods/wasteland_perk_overhaul/assets/ui/wpo_hex_core.png"] = "mods/wasteland_perk_overhaul/assets/ui/wpo_hex_core.png",
    ["image/perks/wpo_smg_expert.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_smg_expert.png",
    ["image/perks/wpo_cqb_pointman.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_cqb_pointman.png",
    ["image/perks/wpo_armor_piercer.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_armor_piercer.png",
    ["image/perks/wpo_ambush_marksman.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_ambush_marksman.png",
    ["image/perks/wpo_keystone_gunfighter.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_keystone_gunfighter.png",
    ["image/perks/wpo_fortified_stance.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_fortified_stance.png",
    ["image/perks/wpo_overwatch_reflex.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_overwatch_reflex.png",
    ["image/perks/wpo_keystone_tactical_rig.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_keystone_tactical_rig.png",
    ["image/perks/wpo_keystone_blitz.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_keystone_blitz.png",
    ["image/perks/wpo_ghost_recon.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_ghost_recon.png",
    ["image/perks/wpo_combat_chemist.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_combat_chemist.png",
    ["image/perks/wpo_keystone_bio_shield.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_keystone_bio_shield.png",
    ["image/perks/wpo_keystone_field_surgeon.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_keystone_field_surgeon.png",
    ["image/perks/wpo_ammo_scavenger.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_ammo_scavenger.png",
    ["image/perks/wpo_salvage_engineer.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_salvage_engineer.png",
    ["image/perks/wpo_keystone_convoy_master.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_keystone_convoy_master.png",
    ["image/perks/wpo_keystone_master_armorer.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_keystone_master_armorer.png",
    ["image/perks/wpo_demolitions_sapper.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_demolitions_sapper.png",
    ["image/perks/wpo_suppressive_volley.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_suppressive_volley.png",
    ["image/perks/wpo_silent_stalker.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_silent_stalker.png",
    ["image/perks/wpo_shock_trooper.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_shock_trooper.png",
    ["image/perks/wpo_juggernaut_plating.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_juggernaut_plating.png",
    ["image/perks/wpo_pack_leader.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_pack_leader.png",
    ["image/perks/wpo_apex_hunter.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_apex_hunter.png",
    ["image/perks/wpo_second_wind.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_second_wind.png",
    ["image/perks/wpo_night_polar_ranger.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_night_polar_ranger.png",
    ["image/perks/wpo_assembly_line.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_assembly_line.png",
    ["image/perks/wpo_fuel_alchemist.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_fuel_alchemist.png",
    ["image/perks/wpo_master_botanist.png"] = "mods/wasteland_perk_overhaul/assets/perks/wpo_master_botanist.png",
    ["image/perks/default_image.png"] = "mods/wasteland_perk_overhaul/assets/perks/default_image.png",
    ["image/perks/ny_speed_winter.png"] = "mods/wasteland_perk_overhaul/assets/perks/ny_speed_winter.png",
    ["image/interface/perk/default_image.png"] = "mods/wasteland_perk_overhaul/assets/ui/default_image.png",
    ["image/interface/perk/wpo_map_backdrop.jpg"] = "mods/wasteland_perk_overhaul/assets/ui/wpo_map_backdrop.jpg",
    ["image/interface/perk/wpo_medal_keystone.png"] = "mods/wasteland_perk_overhaul/assets/ui/wpo_medal_keystone.png",
    ["image/interface/perk/wpo_medal_keystone1.png"] = "mods/wasteland_perk_overhaul/assets/ui/wpo_medal_keystone1.png",
    ["image/interface/perk/wpo_border_keystone1.png"] = "mods/wasteland_perk_overhaul/assets/ui/wpo_border_keystone1.png",
    ["image/interface/perk/wpo_border_keystone2.png"] = "mods/wasteland_perk_overhaul/assets/ui/wpo_border_keystone2.png",
}

local function appendNode(nodes, n)
    n.iconPath = n.iconPath or ("image/perks/" .. n.id .. ".png")
    n.cost = n.cost or ((n.tier == 4) and 2 or 1)
    n.isCustom = (n.isCustom == true)
    nodes[#nodes + 1] = n
end

local function addFirearmsNodes(nodes)
    -- Tier 1 (8)
    appendNode(nodes, {
        id = "expert_pistol", tree = "firearms", tier = 1, col = 1, levelList = { 2, 10, 20, 32, 46 },
        name = { en = "Pistol Expert", vi = "Chuyên Gia Súng Ngắn" },
        summary = {
            en = { "+5% Pistol Damage", "+10% Pistol Damage", "+15% Pistol Damage", "+20% Pistol Damage", "+25% Pistol Damage" },
            vi = { "+5% Sát thương Súng ngắn", "+10% Sát thương Súng ngắn", "+15% Sát thương Súng ngắn", "+20% Sát thương Súng ngắn", "+25% Sát thương Súng ngắn" },
        },
    })
    appendNode(nodes, {
        id = "expert_crossbow", tree = "firearms", tier = 1, col = 2, levelList = { 2, 10, 20, 32, 46 },
        name = { en = "Crossbow Expert", vi = "Chuyên Gia Nỏ" },
        summary = {
            en = { "+5% Crossbow Damage", "+10% Crossbow Damage", "+15% Crossbow Damage", "+20% Crossbow Damage", "+25% Crossbow Damage" },
            vi = { "+5% Sát thương Nỏ", "+10% Sát thương Nỏ", "+15% Sát thương Nỏ", "+20% Sát thương Nỏ", "+25% Sát thương Nỏ" },
        },
    })
    appendNode(nodes, {
        id = "wpo_smg_expert", isCustom = true, tree = "firearms", tier = 1, col = 3, levelList = { 6, 18, 32 },
        name = { en = "SMG Specialist", vi = "Chuyên Gia Tiểu Liên" },
        summary = {
            en = { "+10% SMG Damage, +5% Hit Chance", "+20% SMG Damage, +10% Hit Chance", "+30% SMG Damage, +15% Hit Chance" },
            vi = { "+10% Sát thương Tiểu liên, +5% Chính xác", "+20% Sát thương Tiểu liên, +10% Chính xác", "+30% Sát thương Tiểu liên, +15% Chính xác" },
        },
        synergyNote = {
            en = "Tags PPSh/PPS/MP40/MP5/QCW/K-50M with submachine_gun_tag (activates Tactical Battlefield SMG suppression).",
            vi = "Gắn nhãn submachine_gun_tag cho PPSh/PPS/MP40/MP5/QCW/K-50M (kích hoạt áp chế tiểu liên Tactical Battlefield).",
        },
    })
    appendNode(nodes, {
        id = "expert_shotgun", tree = "firearms", tier = 1, col = 4, levelList = { 6, 16, 26, 38, 50 },
        name = { en = "Shotgun Expert", vi = "Chuyên Gia Shotgun" },
        summary = {
            en = { "+1% Shotgun Damage, +1 Range", "+7% Shotgun Damage, +1 Range", "+13% Shotgun Damage, +1 Range", "+19% Shotgun Damage, +1 Range", "+25% Shotgun Damage, +1 Range" },
            vi = { "+1% Sát thương Shotgun, +1 Tầm bắn", "+7% Sát thương Shotgun, +1 Tầm bắn", "+13% Sát thương Shotgun, +1 Tầm bắn", "+19% Sát thương Shotgun, +1 Tầm bắn", "+25% Sát thương Shotgun, +1 Tầm bắn" },
        },
    })
    appendNode(nodes, {
        id = "expert_assault_rifle", tree = "firearms", tier = 1, col = 5, levelList = { 8, 18, 28, 40, 52 },
        name = { en = "Assault Rifle Expert", vi = "Chuyên Gia Súng Trường" },
        summary = {
            en = { "+5% Assault Rifle Damage", "+10% Assault Rifle Damage", "+15% Assault Rifle Damage", "+20% Assault Rifle Damage", "+25% Assault Rifle Damage" },
            vi = { "+5% Sát thương Súng trường tấn công", "+10% Sát thương Súng trường tấn công", "+15% Sát thương Súng trường tấn công", "+20% Sát thương Súng trường tấn công", "+25% Sát thương Súng trường tấn công" },
        },
    })
    appendNode(nodes, {
        id = "expert_rifle", tree = "firearms", tier = 1, col = 6, levelList = { 8, 18, 28, 40, 52 },
        name = { en = "Rifle Expert", vi = "Chuyên Gia Súng Bắn Tỉa" },
        summary = {
            en = { "+5% Rifle Damage", "+10% Rifle Damage", "+15% Rifle Damage", "+20% Rifle Damage", "+25% Rifle Damage" },
            vi = { "+5% Sát thương Súng trường", "+10% Sát thương Súng trường", "+15% Sát thương Súng trường", "+20% Sát thương Súng trường", "+25% Sát thương Súng trường" },
        },
    })
    appendNode(nodes, {
        id = "expert_explosive", tree = "firearms", tier = 1, col = 7, levelList = { 12, 24, 36, 48, 60 },
        name = { en = "Explosive Expert", vi = "Chuyên Gia Chất Nổ" },
        summary = {
            en = { "+5% Explosive Damage", "+10% Explosive Damage", "+15% Explosive Damage", "+20% Explosive Damage", "+25% Explosive Damage" },
            vi = { "+5% Sát thương Nổ", "+10% Sát thương Nổ", "+15% Sát thương Nổ", "+20% Sát thương Nổ", "+25% Sát thương Nổ" },
        },
    })
    appendNode(nodes, {
        id = "expert_machine_gun", tree = "firearms", tier = 1, col = 8, levelList = { 28, 38, 48, 58, 68 },
        name = { en = "Machine Gun Expert", vi = "Chuyên Gia Súng Máy" },
        summary = {
            en = { "+5% Machine Gun Damage", "+10% Machine Gun Damage", "+15% Machine Gun Damage", "+20% Machine Gun Damage", "+25% Machine Gun Damage" },
            vi = { "+5% Sát thương Súng máy", "+10% Sát thương Súng máy", "+15% Sát thương Súng máy", "+20% Sát thương Súng máy", "+25% Sát thương Súng máy" },
        },
    })
    -- Tier 2 (8)
    appendNode(nodes, {
        id = "range_pistol", tree = "firearms", tier = 2, col = 1, levelList = { 14 },
        prereqMode = "all", prereqs = { { id = "expert_pistol", rank = 1 } },
        name = { en = "Pistol Range", vi = "Tầm Bắn Súng Ngắn" },
        summary = { en = { "+1 Pistol Range" }, vi = { "+1 Tầm bắn Súng ngắn" } },
    })
    appendNode(nodes, {
        id = "range_crossbow", tree = "firearms", tier = 2, col = 2, levelList = { 10 },
        prereqMode = "all", prereqs = { { id = "expert_crossbow", rank = 1 } },
        name = { en = "Crossbow Range", vi = "Tầm Bắn Nỏ" },
        summary = { en = { "+1 Crossbow Range" }, vi = { "+1 Tầm bắn Nỏ" } },
    })
    appendNode(nodes, {
        id = "wpo_cqb_pointman", isCustom = true, tree = "firearms", tier = 2, col = 3, levelList = { 16, 34 },
        prereqMode = "any", prereqs = { { id = "wpo_smg_expert", rank = 1 }, { id = "expert_shotgun", rank = 1 }, { id = "expert_pistol", rank = 1 } },
        name = { en = "CQB Pointman", vi = "Xung Kích Cận Chiến" },
        summary = {
            en = { "+10% CQB Accuracy, +15% Finisher vs <50% HP", "+20% CQB Accuracy, +30% Finisher, +1 Pushback" },
            vi = { "+10% Chính xác CQB, +15% Kết liễu (<50% HP)", "+20% Chính xác CQB, +30% Kết liễu, +1 Đẩy lùi" },
        },
        synergyNote = {
            en = "Applies to SMG, Shotgun, and Pistol weapons via wpo_cqb_tag.",
            vi = "Áp dụng cho Tiểu liên, Shotgun và Súng ngắn qua wpo_cqb_tag.",
        },
    })
    appendNode(nodes, {
        id = "point_blank_shooting", tree = "firearms", tier = 2, col = 4, levelList = { 26 },
        prereqMode = "all", prereqs = { { id = "expert_assault_rifle", rank = 1 } },
        name = { en = "Point-Blank Range", vi = "Bắn Cận Cự Ly" },
        summary = { en = { "+25% Assault Rifle Damage, -1 Range" }, vi = { "+25% Sát thương Súng trường tấn công, -1 Tầm bắn" } },
    })
    appendNode(nodes, {
        id = "wpo_armor_piercer", isCustom = true, tree = "firearms", tier = 2, col = 5, levelList = { 18, 36, 54 },
        prereqMode = "any", prereqs = { { id = "expert_assault_rifle", rank = 1 }, { id = "expert_rifle", rank = 1 }, { id = "wpo_smg_expert", rank = 1 } },
        name = { en = "Armor Piercer", vi = "Đạn Xuyên Giáp" },
        summary = {
            en = { "+15% Firearm Damage to Enemy Armor", "+30% Firearm Damage to Enemy Armor", "+45% Firearm Damage to Enemy Armor" },
            vi = { "+15% Sát thương Giáp (Súng)", "+30% Sát thương Giáp (Súng)", "+45% Sát thương Giáp (Súng)" },
        },
        synergyNote = {
            en = "Pairs with Realistic Calibers Hardcore AP ammo against armored raiders and Tagilla.",
            vi = "Kết hợp đạn xuyên giáp Realistic Calibers Hardcore để phá giáp lính và Tagilla.",
        },
    })
    appendNode(nodes, {
        id = "sniper", tree = "firearms", tier = 2, col = 6, levelList = { 25, 45, 65 },
        prereqMode = "all", prereqs = { { id = "expert_rifle", rank = 1 } },
        name = { en = "Sniper", vi = "Xạ Thủ Bắn Tỉa" },
        summary = {
            en = { "+15% Rifle Damage, +10% Accuracy (+1 AP)", "+25% Rifle Damage, +15% Accuracy (+1 AP)", "+40% Rifle Damage, +20% Accuracy (+1 AP)" },
            vi = { "+15% Sát thương Súng trường, +10% Chính xác (+1 AP)", "+25% Sát thương Súng trường, +15% Chính xác (+1 AP)", "+40% Sát thương Súng trường, +20% Chính xác (+1 AP)" },
        },
    })
    appendNode(nodes, {
        id = "grenadier", tree = "firearms", tier = 2, col = 7, levelList = { 22 },
        prereqMode = "all", prereqs = { { id = "expert_explosive", rank = 1 } },
        name = { en = "Grenadier", vi = "Lính Ném Lựu" },
        summary = { en = { "+1 Grenade Throw Range" }, vi = { "+1 Tầm ném Lựu đạn" } },
    })
    appendNode(nodes, {
        id = "range_launcher", tree = "firearms", tier = 2, col = 8, levelList = { 42 },
        prereqMode = "all", prereqs = { { id = "expert_explosive", rank = 2 } },
        name = { en = "Launcher Range", vi = "Tầm Bắn Phóng Lựu" },
        summary = { en = { "+1 Launcher Range (Unlocked at Lv.42)" }, vi = { "+1 Tầm bắn Súng phóng lựu (Mở ở Lv.42)" } },
    })
    -- Tier 3 (7)
    appendNode(nodes, {
        id = "avenger", tree = "firearms", tier = 3, col = 1, levelList = { 25 },
        prereqMode = "all", prereqs = { { id = "range_pistol", rank = 1 } },
        name = { en = "Avenger", vi = "Kẻ Báo Thù" },
        summary = { en = { "Return fire with a pistol once per turn" }, vi = { "Bắn trả bằng Súng ngắn một lần mỗi lượt" } },
    })
    appendNode(nodes, {
        id = "dual_wield", tree = "firearms", tier = 3, col = 2, levelList = { 25 },
        prereqMode = "all", prereqs = { { id = "expert_pistol", rank = 2 } },
        name = { en = "Dual Wielding", vi = "Song Thủ Súng Ngắn" },
        summary = { en = { "Craft and wield dual pistols" }, vi = { "Chế tạo và sử dụng súng ngắn đôi" } },
    })
    appendNode(nodes, {
        id = "poisoner", tree = "firearms", tier = 3, col = 3, levelList = { 14 },
        prereqMode = "all", prereqs = { { id = "expert_crossbow", rank = 1 } },
        name = { en = "Poisoner", vi = "Tẩm Độc Tên Nỏ" },
        summary = { en = { "Craft poisoned bolts for crossbows" }, vi = { "Cho phép tẩm độc cho tên nỏ" } },
    })
    appendNode(nodes, {
        id = "nobody_leaves", tree = "firearms", tier = 3, col = 4, levelList = { 30, 45, 60 },
        prereqMode = "all", prereqs = { { id = "expert_rifle", rank = 2 } },
        name = { en = "Nobody Leaves", vi = "Không Ai Thoát" },
        summary = {
            en = { "1 Free Rifle Opportunity Shot (30% miss)", "1 Free Rifle Opportunity Shot (20% miss)", "1 Free Rifle Opportunity Shot (10% miss)" },
            vi = { "1 Phát bắn chặn miễn phí (30% trượt)", "1 Phát bắn chặn miễn phí (20% trượt)", "1 Phát bắn chặn miễn phí (10% trượt)" },
        },
    })
    appendNode(nodes, {
        id = "wpo_ambush_marksman", isCustom = true, tree = "firearms", tier = 3, col = 5, levelList = { 24, 44, 64 },
        prereqMode = "any", prereqs = { { id = "expert_rifle", rank = 2 }, { id = "expert_crossbow", rank = 2 } },
        name = { en = "Ambush Marksman", vi = "Xạ Thủ Phục Kích" },
        summary = {
            en = { "+20% First-Strike vs Full HP/Armor, +8% Crit", "+35% First-Strike vs Full HP/Armor, +14% Crit", "+50% First-Strike vs Full HP/Armor, +20% Crit" },
            vi = { "+20% Đòn đầu vào địch đầy máu, +8% Chí mạng", "+35% Đòn đầu vào địch đầy máu, +14% Chí mạng", "+50% Đòn đầu vào địch đầy máu, +20% Chí mạng" },
        },
    })
    appendNode(nodes, {
        id = "plumbum_rain", tree = "firearms", tier = 3, col = 6, levelList = { 42, 56, 70 },
        prereqMode = "all", prereqs = { { id = "expert_machine_gun", rank = 1 } },
        name = { en = "Hail of Lead", vi = "Mưa Đạn Chì" },
        summary = {
            en = { "+30% Machine Gun Damage (+100% Ammo)", "+40% Machine Gun Damage (+100% Ammo)", "+50% Machine Gun Damage (+100% Ammo)" },
            vi = { "+30% Sát thương Súng máy (+100% Đạn)", "+40% Sát thương Súng máy (+100% Đạn)", "+50% Sát thương Súng máy (+100% Đạn)" },
        },
    })
    appendNode(nodes, {
        id = "artilleryman", tree = "firearms", tier = 3, col = 7, levelList = { 55 },
        prereqMode = "all", prereqs = { { id = "range_launcher", rank = 1 } },
        name = { en = "Gunner", vi = "Pháo Thủ" },
        summary = {
            en = { "-1 AP Launcher Cost, +15% Launcher Damage (Fixed Lv.55)" },
            vi = { "-1 AP Súng phóng lựu, +15% Sát thương (Mở ở Lv.55)" },
        },
    })
    -- Tier 4 Keystones (2)
    appendNode(nodes, {
        id = "wpo_keystone_deadeye", isCustom = true, tree = "firearms", tier = 4, col = 1, cost = 2, levelList = { 45, 75 },
        prereqMode = "any", prereqs = { { id = "wpo_ambush_marksman", rank = 2 }, { id = "sniper", rank = 2 } },
        iconPath = "image/perks/22.png",
        name = { en = "Deadeye Keystone", vi = "Tuyệt Kỹ Thiện Xạ" },
        summary = {
            en = { "+12% Crit Chance, +35% Crit Damage (All Ranged)", "+22% Crit Chance, +70% Crit Damage, +1 Ranged Range" },
            vi = { "+12% Tỉ lệ Chí mạng, +35% Sát thương Chí mạng", "+22% Chí mạng, +70% Sát thương Chí mạng, +1 Tầm bắn" },
        },
    })
    appendNode(nodes, {
        id = "wpo_keystone_gunfighter", isCustom = true, tree = "firearms", tier = 4, col = 2, cost = 2, levelList = { 60 },
        prereqMode = "all", prereqs = { { id = "wpo_armor_piercer", rank = 2 } },
        name = { en = "Gunfighter Keystone", vi = "Tuyệt Kỹ Xạ Thủ" },
        summary = {
            en = { "-1 AP Fire Cost, +12% Accuracy (All Firearms)" },
            vi = { "-1 AP bắn, +12% Chính xác cho toàn bộ Súng" },
        },
    })
end

local function addTacticsNodes(nodes)
    -- Tier 1 (4)
    appendNode(nodes, {
        id = "expert_melee", tree = "tactics", tier = 1, col = 1, levelList = { 2, 10, 20, 32, 46 },
        name = { en = "Melee Expert", vi = "Chuyên Gia Cận Chiến" },
        summary = {
            en = { "+5% Melee Damage", "+10% Melee Damage", "+15% Melee Damage", "+20% Melee Damage", "+25% Melee Damage" },
            vi = { "+5% Sát thương Cận chiến", "+10% Sát thương Cận chiến", "+15% Sát thương Cận chiến", "+20% Sát thương Cận chiến", "+25% Sát thương Cận chiến" },
        },
    })
    appendNode(nodes, {
        id = "wpo_light_step", isCustom = true, tree = "tactics", tier = 1, col = 2, levelList = { 6, 24 },
        iconPath = "image/perks/light_step.png",
        name = { en = "Light Step", vi = "Bước Chân Nhẹ" },
        summary = {
            en = { "+1 Free Combat Move per turn", "+2 Free Combat Moves per turn" },
            vi = { "+1 Ô di chuyển miễn phí mỗi lượt", "+2 Ô di chuyển miễn phí mỗi lượt" },
        },
    })
    appendNode(nodes, {
        id = "hunter_human", tree = "tactics", tier = 1, col = 3, levelList = { 8, 20, 34 },
        name = { en = "Headhunter", vi = "Thợ Săn Người" },
        summary = {
            en = { "+10% Damage vs Human Enemies", "+20% Damage vs Human Enemies", "+30% Damage vs Human Enemies" },
            vi = { "+10% Sát thương lên Kẻ địch Người", "+20% Sát thương lên Kẻ địch Người", "+30% Sát thương lên Kẻ địch Người" },
        },
    })
    appendNode(nodes, {
        id = "hunter_mutant", tree = "tactics", tier = 1, col = 4, levelList = { 12, 26, 42 },
        name = { en = "Monster Hunter", vi = "Thợ Săn Dị Biến" },
        summary = {
            en = { "+10% Damage vs Mutants", "+20% Damage vs Mutants", "+30% Damage vs Mutants" },
            vi = { "+10% Sát thương lên Quái dị biến", "+20% Sát thương lên Quái dị biến", "+30% Sát thương lên Quái dị biến" },
        },
    })
    -- Tier 2 (6)
    appendNode(nodes, {
        id = "armadillo", tree = "tactics", tier = 2, col = 1, levelList = { 4, 14, 26, 40 },
        name = { en = "Armadillo", vi = "Áo Giáp Thép" },
        summary = {
            en = { "+5% Total Armor", "+10% Total Armor", "+15% Total Armor", "+20% Total Armor" },
            vi = { "+5% Tổng Giáp", "+10% Tổng Giáp", "+15% Tổng Giáp", "+20% Tổng Giáp" },
        },
    })
    appendNode(nodes, {
        id = "wpo_fortified_stance", isCustom = true, tree = "tactics", tier = 2, col = 2, levelList = { 16, 34, 52 },
        prereqMode = "all", prereqs = { { id = "armadillo", rank = 1 } },
        name = { en = "Fortified Stance", vi = "Thế Cố Thủ" },
        summary = {
            en = { "Hold position 1+ turns: -12% Taken Dmg, +8% Hit", "Hold 1+ turns: -20% Taken Dmg, +14% Hit", "Hold 1+ turns: -28% Taken Dmg, +20% Hit" },
            vi = { "Giữ vị trí 1+ lượt: -12% Sát thương nhận, +8% Chính xác", "Giữ vị trí 1+ lượt: -20% Sát thương nhận, +14% Chính xác", "Giữ vị trí 1+ lượt: -28% Sát thương nhận, +20% Chính xác" },
        },
    })
    appendNode(nodes, {
        id = "accurate_eae", tree = "tactics", tier = 2, col = 3, levelList = { 4, 12, 22, 34, 46 },
        name = { en = "Sharp Eye", vi = "Mắt Sắc" },
        summary = {
            en = { "+5% Hit Chance", "+10% Hit Chance", "+15% Hit Chance", "+20% Hit Chance", "+25% Hit Chance" },
            vi = { "+5% Chính xác", "+10% Chính xác", "+15% Chính xác", "+20% Chính xác", "+25% Chính xác" },
        },
    })
    appendNode(nodes, {
        id = "wpo_overwatch_reflex", isCustom = true, tree = "tactics", tier = 2, col = 4, levelList = { 22, 46 },
        prereqMode = "all", prereqs = { { id = "accurate_eae", rank = 2 } },
        name = { en = "Overwatch Reflex", vi = "Phản Xạ Cảnh Giới" },
        summary = {
            en = { "+1 Max Counter-Attack/turn, +15% Reaction Accuracy", "+2 Max Counter-Attacks/turn, +30% Reaction Accuracy" },
            vi = { "+1 Lượt phản kích tối đa, +15% Chính xác phản kích", "+2 Lượt phản kích tối đa, +30% Chính xác phản kích" },
        },
    })
    appendNode(nodes, {
        id = "nimble", tree = "tactics", tier = 2, col = 5, levelList = { 8, 18, 28, 38, 50 },
        name = { en = "Jack Be Nimble", vi = "Nhanh Nhẹn" },
        summary = {
            en = { "+5% Dodge Chance", "+10% Dodge Chance", "+15% Dodge Chance", "+20% Dodge Chance", "+25% Dodge Chance" },
            vi = { "+5% Né tránh", "+10% Né tránh", "+15% Né tránh", "+20% Né tránh", "+25% Né tránh" },
        },
    })
    appendNode(nodes, {
        id = "walker", tree = "tactics", tier = 2, col = 6, levelList = { 24 },
        prereqMode = "all", prereqs = { { id = "wpo_light_step", rank = 1 } },
        name = { en = "Speed Walker", vi = "Di Chuyển Thần Tốc" },
        summary = { en = { "+1 Battle Movement Range" }, vi = { "+1 Tầm di chuyển trong trận" } },
    })
    -- Tier 3 (8)
    appendNode(nodes, {
        id = "training", tree = "tactics", tier = 3, col = 1, levelList = { 10, 45, 80 },
        name = { en = "Training", vi = "Rèn Luyện AP" },
        summary = {
            en = { "+1 Starting AP", "+2 Starting AP", "+3 Starting AP" },
            vi = { "+1 AP khởi đầu", "+2 AP khởi đầu", "+3 AP khởi đầu" },
        },
    })
    appendNode(nodes, {
        id = "tactic", tree = "tactics", tier = 3, col = 2, levelList = { 20, 55 },
        prereqMode = "all", prereqs = { { id = "training", rank = 1 } },
        name = { en = "Tactic", vi = "Chiến Thuật" },
        summary = { en = { "+1 AP Recovery/turn", "+2 AP Recovery/turn" }, vi = { "+1 Hồi AP mỗi lượt", "+2 Hồi AP mỗi lượt" } },
    })
    appendNode(nodes, {
        id = "strategy", tree = "tactics", tier = 3, col = 3, levelList = { 35, 70 },
        prereqMode = "all", prereqs = { { id = "tactic", rank = 1 } },
        name = { en = "Strategy", vi = "Chiến Lược" },
        summary = { en = { "+1 Max AP", "+2 Max AP" }, vi = { "+1 AP tối đa", "+2 AP tối đa" } },
    })
    appendNode(nodes, {
        id = "wpo_berserk_fury", isCustom = true, tree = "tactics", tier = 3, col = 4, levelList = { 28, 48, 68 },
        prereqMode = "all", prereqs = { { id = "wpo_light_step", rank = 1 } },
        iconPath = "image/perks/berserk.png",
        name = { en = "Berserk Fury", vi = "Cuồng Nộ Sinh Tử" },
        summary = {
            en = { "After hit: up to +35% Damage by missing HP, +5% Lifesteal", "After hit: up to +55% Damage by missing HP, +10% Lifesteal", "After hit: up to +75% Damage by missing HP, +15% Lifesteal" },
            vi = { "Khi bị đánh: tối đa +35% Sát thương theo máu mất, +5% Hút máu", "Khi bị đánh: tối đa +55% Sát thương theo máu mất, +10% Hút máu", "Khi bị đánh: tối đa +75% Sát thương theo máu mất, +15% Hút máu" },
        },
    })
    appendNode(nodes, {
        id = "dodger", tree = "tactics", tier = 3, col = 5, levelList = { 20, 36, 52 },
        prereqMode = "all", prereqs = { { id = "nimble", rank = 2 } },
        name = { en = "Trickster", vi = "Bậc Thầy Né Đòn" },
        summary = {
            en = { "+10% Dodge after moving", "+15% Dodge after moving", "+20% Dodge after moving" },
            vi = { "+10% Né tránh sau khi di chuyển", "+15% Né tránh sau khi di chuyển", "+20% Né tránh sau khi di chuyển" },
        },
    })
    appendNode(nodes, {
        id = "executioner", tree = "tactics", tier = 3, col = 6, levelList = { 55 },
        prereqMode = "all", prereqs = { { id = "training", rank = 1 } },
        name = { en = "Executioner", vi = "Đao Phủ" },
        summary = { en = { "Killing an enemy restores 1 AP" }, vi = { "Hạ gục kẻ địch hồi lại 1 AP" } },
    })
    appendNode(nodes, {
        id = "friendly_fire", tree = "tactics", tier = 3, col = 7, levelList = { 25 },
        name = { en = "Friendly Fire", vi = "Miễn Sát Thương Vùng" },
        summary = { en = { "Your own area attacks deal no damage to you" }, vi = { "Đòn đánh diện rộng của bạn không gây hại cho bản thân" } },
    })
    appendNode(nodes, {
        id = "lucky", tree = "tactics", tier = 3, col = 8, levelList = { 25 },
        name = { en = "Lucky Devil", vi = "Số Đỏ" },
        summary = { en = { "Second-chance survival trigger in battle" }, vi = { "Cơ hội sống sót trước đòn chí mạng trong trận" } },
    })
    -- Tier 4 Keystones (2)
    appendNode(nodes, {
        id = "wpo_keystone_tactical_rig", isCustom = true, tree = "tactics", tier = 4, col = 1, cost = 2, levelList = { 35, 65 },
        prereqMode = "any", prereqs = { { id = "tactic", rank = 1 }, { id = "training", rank = 1 } },
        name = { en = "Tactical Rig Keystone", vi = "Tuyệt Kỹ Trang Bị Tác Chiến" },
        summary = {
            en = { "+1 Combat Belt Slot, +15% Damage with Allies", "+1 Combat Belt Slot, +1 Ally Limit, +30% Damage with Allies" },
            vi = { "+1 Ô thắt lưng chiến đấu, +15% Sát thương khi có đồng minh", "+1 Ô thắt lưng, +1 Giới hạn đồng minh, +30% Sát thương cùng đồng minh" },
        },
        synergyNote = {
            en = "Stacks cleanly with Tactical Battlefield (5 -> 6 slots) and Mercenary Companion squad cap.",
            vi = "Cộng dồn với Tactical Battlefield (5 -> 6 ô) và giới hạn lính đánh thuê Mercenary Companion.",
        },
    })
    appendNode(nodes, {
        id = "wpo_keystone_blitz", isCustom = true, tree = "tactics", tier = 4, col = 2, cost = 2, levelList = { 70 },
        prereqMode = "all", prereqs = { { id = "strategy", rank = 1 }, { id = "tactic", rank = 1 } },
        name = { en = "Blitzkrieg Keystone", vi = "Tuyệt Kỹ Thần Tốc" },
        summary = {
            en = { "+1 AP Regen, +2 Max AP, +1 Battle Speed, -10% Incoming Damage" },
            vi = { "+1 Hồi AP, +2 AP tối đa, +1 Tốc độ trận, -10% Sát thương nhận vào" },
        },
    })
end

local function addSurvivalNodes(nodes)
    -- Tier 1 (6)
    appendNode(nodes, {
        id = "wpo_iron_metabolism", isCustom = true, tree = "survival", tier = 1, col = 1, levelList = { 4, 16, 30 },
        iconPath = "image/perks/fast_metabolism.png",
        name = { en = "Iron Metabolism", vi = "Chuyển Hóa Thép" },
        summary = {
            en = { "-10% Food/Water, -8% Energy Drain, +20% Fridge Spoilage", "-20% Food/Water, -16% Energy Drain, +45% Fridge Spoilage", "-30% Food/Water, -25% Energy Drain, +75% Fridge Spoilage" },
            vi = { "-10% Hao Đói/Khát, -8% Năng lượng, +20% Bảo quản đồ ăn", "-20% Hao Đói/Khát, -16% Năng lượng, +45% Bảo quản", "-30% Hao Đói/Khát, -25% Năng lượng, +75% Bảo quản" },
        },
    })
    appendNode(nodes, {
        id = "wpo_ghost_recon", isCustom = true, tree = "survival", tier = 1, col = 2, levelList = { 6, 20, 38 },
        name = { en = "Ghost Recon", vi = "Trinh Sát Bóng Đêm" },
        summary = {
            en = { "-15% Travel Ambush, -10 Search Alarm, +8% Walk Speed", "-30% Travel Ambush, -20 Search Alarm, +15% Walk Speed", "-45% Travel Ambush, -30 Search Alarm, +22% Walk Speed" },
            vi = { "-15% Báo động di chuyển, -10 Báo động tìm kiếm, +8% Tốc độ bộ", "-30% Báo động di chuyển, -20 Tìm kiếm, +15% Tốc độ bộ", "-45% Báo động di chuyển, -30 Tìm kiếm, +22% Tốc độ bộ" },
        },
    })
    appendNode(nodes, {
        id = "immunity", tree = "survival", tier = 1, col = 3, levelList = { 4, 14, 26 },
        name = { en = "Strong Immune System", vi = "Miễn Dịch Mạnh" },
        summary = {
            en = { "-10% Debuff Duration", "-20% Debuff Duration", "-30% Debuff Duration" },
            vi = { "-10% Thời gian Bất lợi", "-20% Thời gian Bất lợi", "-30% Thời gian Bất lợi" },
        },
    })
    appendNode(nodes, {
        id = "immunity2", tree = "survival", tier = 1, col = 4, levelList = { 6, 16, 26, 38, 50 },
        name = { en = "Lasting Effect", vi = "Hiệu Lực Bền Bỉ" },
        summary = {
            en = { "+10% Buff Duration", "+20% Buff Duration", "+30% Buff Duration", "+40% Buff Duration", "+50% Buff Duration" },
            vi = { "+10% Thời gian Buff", "+20% Thời gian Buff", "+30% Thời gian Buff", "+40% Thời gian Buff", "+50% Thời gian Buff" },
        },
    })
    appendNode(nodes, {
        id = "marathon", tree = "survival", tier = 1, col = 5, levelList = { 2, 12, 22 },
        name = { en = "Marathon Runner", vi = "Chạy Đường Trường" },
        summary = {
            en = { "+3 Walk Speed", "+5 Walk Speed", "+7 Walk Speed" },
            vi = { "+3 Tốc độ đi bộ", "+5 Tốc độ đi bộ", "+7 Tốc độ đi bộ" },
        },
    })
    appendNode(nodes, {
        id = "herbalist", tree = "survival", tier = 1, col = 6, levelList = { 3, 12, 24 },
        name = { en = "Herbalist", vi = "Thầy Thảo Dược" },
        summary = {
            en = { "+50% Herbs & Berries Found", "+100% Herbs & Berries Found", "+150% Herbs & Berries Found" },
            vi = { "+50% Thảo mộc & Quả hái được", "+100% Thảo mộc & Quả hái được", "+150% Thảo mộc & Quả hái được" },
        },
    })
    -- Tier 2 (7)
    appendNode(nodes, {
        id = "fisher", tree = "survival", tier = 2, col = 1, levelList = { 4, 14, 26 },
        name = { en = "Angler", vi = "Cần Thủ" },
        summary = {
            en = { "+50% Fish Caught", "+100% Fish Caught", "+150% Fish Caught" },
            vi = { "+50% Sản lượng Cá", "+100% Sản lượng Cá", "+150% Sản lượng Cá" },
        },
    })
    appendNode(nodes, {
        id = "hunter_animal", tree = "survival", tier = 2, col = 2, levelList = { 5, 16, 28 },
        name = { en = "Hunter", vi = "Thợ Săn Thú" },
        summary = {
            en = { "+10% Damage vs Animals", "+20% Damage vs Animals", "+30% Damage vs Animals" },
            vi = { "+10% Sát thương lên Thú hoang", "+20% Sát thương lên Thú hoang", "+30% Sát thương lên Thú hoang" },
        },
    })
    appendNode(nodes, {
        id = "healthy", tree = "survival", tier = 2, col = 3, levelList = { 4, 14, 26, 38, 52 },
        name = { en = "Strapping Lad", vi = "Tráng Kiện" },
        summary = {
            en = { "+10 Max HP", "+25 Max HP", "+45 Max HP", "+70 Max HP", "+100 Max HP" },
            vi = { "+10 Máu tối đa", "+25 Máu tối đa", "+45 Máu tối đa", "+70 Máu tối đa", "+100 Máu tối đa" },
        },
    })
    appendNode(nodes, {
        id = "wpo_veteran_instinct", isCustom = true, tree = "survival", tier = 2, col = 4, levelList = { 12, 28, 44 },
        iconPath = "image/perks/life_exp.png",
        name = { en = "Veteran Instinct", vi = "Bản Năng Lão Luyện" },
        summary = {
            en = { "+15% Combat XP (All Factions), +15% Sleep Recovery", "+30% Combat XP, +30% Sleep Recovery", "+45% Combat XP, +50% Sleep Recovery" },
            vi = { "+15% Kinh nghiệm chiến đấu, +15% Hồi phục khi ngủ", "+30% Kinh nghiệm, +30% Hồi phục khi ngủ", "+45% Kinh nghiệm, +50% Hồi phục khi ngủ" },
        },
    })
    appendNode(nodes, {
        id = "wpo_combat_chemist", isCustom = true, tree = "survival", tier = 2, col = 5, levelList = { 18, 36, 54 },
        prereqMode = "any", prereqs = { { id = "immunity", rank = 1 }, { id = "immunity2", rank = 1 } },
        name = { en = "Combat Chemist", vi = "Dược Sĩ Chiến Trường" },
        summary = {
            en = { "+20% Buff Dur & HP Regen, -15% Debuffs, -12% Lab Time", "+40% Buff Dur & HP Regen, -25% Debuffs, -22% Lab Time", "+60% Buff Dur & HP Regen, -35% Debuffs, -32% Lab Time" },
            vi = { "+20% Buff & Hồi máu, -15% Bất lợi, -12% Thời gian Lab", "+40% Buff & Hồi máu, -25% Bất lợi, -22% Thời gian Lab", "+60% Buff & Hồi máu, -35% Bất lợi, -32% Thời gian Lab" },
        },
        synergyNote = {
            en = "Extends Combat Stims buffs (Propital/SJ6/Zagustin/eTG-change) and speeds lab crafting.",
            vi = "Kéo dài hiệu lực thuốc kích thích Combat Stims và rút ngắn thời gian chế thuốc Lab.",
        },
    })
    appendNode(nodes, {
        id = "camel", tree = "survival", tier = 2, col = 6, levelList = { 10, 22 },
        name = { en = "Camel", vi = "Lạc Đà" },
        summary = { en = { "+25 Max Water", "+50 Max Water" }, vi = { "+25 Nước tối đa", "+50 Nước tối đa" } },
    })
    appendNode(nodes, {
        id = "night_vision", tree = "survival", tier = 2, col = 7, levelList = { 8 },
        name = { en = "Night Vision", vi = "Thị Lực Ban Đêm" },
        summary = { en = { "+75% Night Search Light, +10% Search Bonus" }, vi = { "+75% Ánh sáng tìm đêm, +10% Tỉ lệ tìm kiếm" } },
    })
    -- Tier 3 (6)
    appendNode(nodes, {
        id = "wellfed", tree = "survival", tier = 3, col = 1, levelList = { 12, 26 },
        name = { en = "Well Fed", vi = "No Đủ" },
        summary = { en = { "+25 Max Food", "+50 Max Food" }, vi = { "+25 Thức ăn tối đa", "+50 Thức ăn tối đa" } },
    })
    appendNode(nodes, {
        id = "energetic", tree = "survival", tier = 3, col = 2, levelList = { 12, 26 },
        name = { en = "Energetic", vi = "Tràn Đầy Sinh Lực" },
        summary = { en = { "+25 Max Energy", "+50 Max Energy" }, vi = { "+25 Năng lượng tối đa", "+50 Năng lượng tối đa" } },
    })
    appendNode(nodes, {
        id = "raw_eater", tree = "survival", tier = 3, col = 3, levelList = { 12 },
        prereqMode = "all", prereqs = { { id = "wpo_iron_metabolism", rank = 1 } },
        name = { en = "Raw Diet", vi = "Ăn Sống" },
        summary = {
            en = { "Food poison & parasite immunity, -15% Food Drain (-10 Max HP)" },
            vi = { "Miễn nhiễm ngộ độc & ký sinh trùng, -15% Hao đồ ăn (-10 Máu tối đa)" },
        },
    })
    appendNode(nodes, {
        id = "plumbum_skin", tree = "survival", tier = 3, col = 4, levelList = { 20, 35, 50, 65, 80 },
        name = { en = "Lead Skin", vi = "Da Chì" },
        summary = {
            en = { "+1.5 Radiation Resist", "+3.0 Radiation Resist", "+4.5 Radiation Resist", "+6.0 Radiation Resist", "+8.0 Radiation Resist" },
            vi = { "+1.5 Kháng phóng xạ", "+3.0 Kháng phóng xạ", "+4.5 Kháng phóng xạ", "+6.0 Kháng phóng xạ", "+8.0 Kháng phóng xạ" },
        },
    })
    appendNode(nodes, {
        id = "smoker", tree = "survival", tier = 3, col = 5, levelList = { 10 },
        name = { en = "Chain Smoker", vi = "Nghiện Thuốc Lá" },
        summary = {
            en = { "Cigarettes have no negative effects, permanent smoking addiction" },
            vi = { "Thuốc lá không gây hại, nhưng nghiện thuốc vĩnh viễn" },
        },
    })
    appendNode(nodes, {
        id = "alcoholic", tree = "survival", tier = 3, col = 6, levelList = { 10 },
        name = { en = "Raging Alcoholic", vi = "Bợm Nhậu" },
        summary = {
            en = { "Alcohol has no negative effects, permanent alcohol addiction" },
            vi = { "Rượu không gây say xấu, nhưng nghiện rượu vĩnh viễn" },
        },
    })
    -- Tier 4 Keystones (2)
    appendNode(nodes, {
        id = "wpo_keystone_bio_shield", isCustom = true, tree = "survival", tier = 4, col = 1, cost = 2, levelList = { 40, 70 },
        prereqMode = "any", prereqs = { { id = "wpo_combat_chemist", rank = 2 }, { id = "plumbum_skin", rank = 2 } },
        name = { en = "Bio-Shield Keystone", vi = "Tuyệt Kỹ Lá Chắn Sinh Học" },
        summary = {
            en = { "+40 Max HP, +3 Rad Resist, +12% Mutant Prot, +15 HP/turn", "+80 Max HP, +6 Rad Resist, +22% Mutant Prot, +30 HP/turn" },
            vi = { "+40 Máu tối đa, +3 Kháng xạ, +12% Chống Dị biến, +15 HP/lượt", "+80 Máu tối đa, +6 Kháng xạ, +22% Chống Dị biến, +30 HP/lượt" },
        },
    })
    appendNode(nodes, {
        id = "wpo_keystone_field_surgeon", isCustom = true, tree = "survival", tier = 4, col = 2, cost = 2, levelList = { 55 },
        prereqMode = "all", prereqs = { { id = "wpo_combat_chemist", rank = 2 } },
        name = { en = "Field Surgeon Keystone", vi = "Tuyệt Kỹ Quân Y Dã Chiến" },
        summary = {
            en = { "-15% HP Damage Taken, +40 Max Energy, 50% Bleed/Poison/Acid & 35% Fire Resist" },
            vi = { "-15% Sát thương vào Máu, +40 Năng lượng, 50% Kháng Chảy máu/Độc/Axit & 35% Lửa" },
        },
    })
end

local function addIndustryNodes(nodes)
    -- Tier 1 (5)
    appendNode(nodes, {
        id = "marauder", tree = "industry", tier = 1, col = 1, levelList = { 2, 10, 20 },
        name = { en = "Veteran Looter", vi = "Thợ Săn Chiến Lợi Phẩm" },
        summary = {
            en = { "+10% Search Speed", "+20% Search Speed", "+30% Search Speed" },
            vi = { "+10% Tốc độ tìm kiếm", "+20% Tốc độ tìm kiếm", "+30% Tốc độ tìm kiếm" },
        },
    })
    appendNode(nodes, {
        id = "mule", tree = "industry", tier = 1, col = 2, levelList = { 2, 10, 20 },
        name = { en = "Mule", vi = "Lừa Thồ" },
        summary = {
            en = { "+15 kg Walking Carry Limit", "+30 kg Walking Carry Limit", "+50 kg Walking Carry Limit" },
            vi = { "+15 kg Tải trọng đi bộ", "+30 kg Tải trọng đi bộ", "+50 kg Tải trọng đi bộ" },
        },
    })
    appendNode(nodes, {
        id = "woodcutter", tree = "industry", tier = 1, col = 3, levelList = { 2, 12, 24 },
        name = { en = "Lumberjack", vi = "Tiều Phu" },
        summary = {
            en = { "+50% Wood Found", "+100% Wood Found", "+150% Wood Found" },
            vi = { "+50% Gỗ khai thác", "+100% Gỗ khai thác", "+150% Gỗ khai thác" },
        },
    })
    appendNode(nodes, {
        id = "wpo_field_toolsmith", isCustom = true, tree = "industry", tier = 1, col = 4, levelList = { 4, 16, 30 },
        iconPath = "image/perks/anvil.png",
        name = { en = "Field Toolsmith", vi = "Thợ Rèn Công Cụ" },
        summary = {
            en = { "+25% All Tools/Axes/Crowbars/Filters, +20% Homemade Gun Durability", "+50% Tools/Axes/Crowbars/Filters, +40% Homemade Gun", "+80% Tools/Axes/Crowbars/Filters, +60% Homemade Gun" },
            vi = { "+25% Độ bền Dụng cụ/Rìu/Xà beng/Lọc nước, +20% Súng tự chế", "+50% Dụng cụ & Lọc nước, +40% Súng tự chế", "+80% Dụng cụ & Lọc nước, +60% Súng tự chế" },
        },
    })
    appendNode(nodes, {
        id = "wpo_ammo_scavenger", isCustom = true, tree = "industry", tier = 1, col = 5, levelList = { 8, 22, 38 },
        prereqMode = "all", prereqs = { { id = "marauder", rank = 1 } },
        name = { en = "Ammo Scavenger", vi = "Thu Gom Đạn Dược" },
        summary = {
            en = { "+20% Ammo Loot, +25% Sulfur/Saltpeter", "+40% Ammo Loot, +50% Sulfur/Saltpeter", "+65% Ammo Loot, +75% Sulfur/Saltpeter" },
            vi = { "+20% Đạn nhặt được, +25% Lưu huỳnh/Diêm tiêu", "+40% Đạn nhặt được, +50% Lưu huỳnh/Diêm tiêu", "+65% Đạn nhặt được, +75% Lưu huỳnh/Diêm tiêu" },
        },
        synergyNote = {
            en = "Boosts Realistic Calibers ammo drops and Firearms Workbenches powder components.",
            vi = "Tăng sản lượng đạn Realistic Calibers và nguyên liệu thuốc súng cho Bàn chế tạo vũ khí.",
        },
    })
    -- Tier 2 (6)
    appendNode(nodes, {
        id = "thrift_weapon", tree = "industry", tier = 2, col = 1, levelList = { 10, 26, 44 },
        name = { en = "Weapon Preservation", vi = "Bảo Quản Vũ Khí" },
        summary = {
            en = { "+20% Crafted Weapon Durability", "+40% Crafted Weapon Durability", "+60% Crafted Weapon Durability" },
            vi = { "+20% Độ bền Vũ khí chế tạo", "+40% Độ bền Vũ khí chế tạo", "+60% Độ bền Vũ khí chế tạo" },
        },
    })
    appendNode(nodes, {
        id = "thrift_armor", tree = "industry", tier = 2, col = 2, levelList = { 10, 26, 44 },
        name = { en = "Armor Preservation", vi = "Bảo Quản Áo Giáp" },
        summary = {
            en = { "+20% Crafted Armor Durability", "+40% Crafted Armor Durability", "+60% Crafted Armor Durability" },
            vi = { "+20% Độ bền Giáp chế tạo", "+40% Độ bền Giáp chế tạo", "+60% Độ bền Giáp chế tạo" },
        },
    })
    appendNode(nodes, {
        id = "butcher", tree = "industry", tier = 2, col = 3, levelList = { 6, 18, 32 },
        name = { en = "Butcher", vi = "Đồ Tể" },
        summary = {
            en = { "+25% Animal Carcass Resources", "+50% Animal Carcass Resources", "+100% Animal Carcass Resources" },
            vi = { "+25% Tài nguyên mổ xác thú", "+50% Tài nguyên mổ xác thú", "+100% Tài nguyên mổ xác thú" },
        },
    })
    appendNode(nodes, {
        id = "need_speed", tree = "industry", tier = 2, col = 4, levelList = { 8, 20, 34 },
        name = { en = "Need for Speed", vi = "Đam Mê Tốc Độ" },
        summary = {
            en = { "+10% Vehicle Speed", "+20% Vehicle Speed", "+30% Vehicle Speed" },
            vi = { "+10% Tốc độ Xe cộ", "+20% Tốc độ Xe cộ", "+30% Tốc độ Xe cộ" },
        },
    })
    appendNode(nodes, {
        id = "wpo_salvage_engineer", isCustom = true, tree = "industry", tier = 2, col = 5, levelList = { 14, 30, 46 },
        prereqMode = "all", prereqs = { { id = "marauder", rank = 1 } },
        name = { en = "Salvage Engineer", vi = "Kỹ Sư Phế Liệu" },
        summary = {
            en = { "+20% Salvage Parts & +15% Sellables, +10% Search Bonus", "+40% Parts & +30% Sellables, +20% Search Bonus", "+60% Parts & +50% Sellables, +30% Search Bonus" },
            vi = { "+20% Linh kiện & +15% Đồ bán, +10% Tỉ lệ tìm", "+40% Linh kiện & +30% Đồ bán, +20% Tỉ lệ tìm", "+60% Linh kiện & +50% Đồ bán, +30% Tỉ lệ tìm" },
        },
    })
    appendNode(nodes, {
        id = "wpo_industrial_metallurgist", isCustom = true, tree = "industry", tier = 2, col = 6, levelList = { 20, 38, 56 },
        prereqMode = "all", prereqs = { { id = "wpo_field_toolsmith", rank = 1 } },
        iconPath = "image/perks/steelmaker.png",
        name = { en = "Industrial Metallurgist", vi = "Luyện Kim Công Nghiệp" },
        summary = {
            en = { "-10% All Camp Bench Time (-22% Furnace/Tannery/Still), +30% Craft Speed", "-20% Camp Bench (-42% Furnace/Tannery/Still), +60% Craft", "-30% Camp Bench (-62% Furnace/Tannery/Still), +100% Craft" },
            vi = { "-10% Thời gian Trạm trại (-22% Lò/Thuộc da/Chưng cất), +30% Chế tay", "-20% Trạm trại (-42% Lò/Da/Rượu), +60% Chế tay", "-30% Trạm trại (-62% Lò/Da/Rượu), +100% Chế tay" },
        },
    })
    -- Tier 3 (5)
    appendNode(nodes, {
        id = "thrift_motor", tree = "industry", tier = 3, col = 1, levelList = { 14, 32, 50 },
        name = { en = "Motor Preservation", vi = "Bảo Dưỡng Động Cơ" },
        summary = {
            en = { "+20% Crafted Vehicle Durability", "+40% Crafted Vehicle Durability", "+60% Crafted Vehicle Durability" },
            vi = { "+20% Độ bền Động cơ xe", "+40% Độ bền Động cơ xe", "+60% Độ bền Động cơ xe" },
        },
    })
    appendNode(nodes, {
        id = "thrift_gasmask", tree = "industry", tier = 3, col = 2, levelList = { 14, 32, 50 },
        name = { en = "Filter Preservation", vi = "Tiết Kiệm Phin Lọc" },
        summary = {
            en = { "+20% Gas Mask Filter Durability", "+40% Gas Mask Filter Durability", "+60% Gas Mask Filter Durability" },
            vi = { "+20% Độ bền Mặt nạ phòng độc", "+40% Độ bền Mặt nạ phòng độc", "+60% Độ bền Mặt nạ phòng độc" },
        },
    })
    appendNode(nodes, {
        id = "need_fuel", tree = "industry", tier = 3, col = 3, levelList = { 24, 36, 48, 60, 72 },
        name = { en = "Thirsty for Fuel", vi = "Khát Nhiên Liệu" },
        summary = {
            en = { "+5% Fuel Found & Crafted", "+10% Fuel Found & Crafted", "+15% Fuel Found & Crafted", "+20% Fuel Found & Crafted", "+25% Fuel Found & Crafted" },
            vi = { "+5% Xăng Dầu nhặt & chế tạo", "+10% Xăng Dầu nhặt & chế tạo", "+15% Xăng Dầu nhặt & chế tạo", "+20% Xăng Dầu nhặt & chế tạo", "+25% Xăng Dầu nhặt & chế tạo" },
        },
    })
    appendNode(nodes, {
        id = "farmer", tree = "industry", tier = 3, col = 4, levelList = { 18, 36, 54 },
        name = { en = "Farmer", vi = "Nông Dân" },
        summary = {
            en = { "+30% Greenhouse Crop Yield", "+60% Greenhouse Crop Yield", "+100% Greenhouse Crop Yield" },
            vi = { "+30% Thu hoạch Nhà kính", "+60% Thu hoạch Nhà kính", "+100% Thu hoạch Nhà kính" },
        },
        synergyNote = {
            en = "Multiplies Expanded Crops & Orchards harvest yields as well.",
            vi = "Nhân sản lượng thu hoạch cho cả mod Expanded Crops & Orchards.",
        },
    })
    appendNode(nodes, {
        id = "truck", tree = "industry", tier = 3, col = 5, levelList = { 26, 42, 58 },
        prereqMode = "all", prereqs = { { id = "need_speed", rank = 1 } },
        name = { en = "Truck", vi = "Xe Tải Hạng Nặng" },
        summary = {
            en = { "+5% Vehicle Carry Capacity", "+10% Vehicle Carry Capacity", "+15% Vehicle Carry Capacity" },
            vi = { "+5% Tải trọng Xe cộ", "+10% Tải trọng Xe cộ", "+15% Tải trọng Xe cộ" },
        },
    })
    -- Tier 4 Keystones (2)
    appendNode(nodes, {
        id = "wpo_keystone_convoy_master", isCustom = true, tree = "industry", tier = 4, col = 1, cost = 2, levelList = { 35, 65 },
        prereqMode = "any", prereqs = { { id = "truck", rank = 2 }, { id = "need_fuel", rank = 2 } },
        name = { en = "Convoy Master Keystone", vi = "Tuyệt Kỹ Vận Tải Trưởng" },
        summary = {
            en = { "+20% Vehicle Cargo, +15% Speed (+25% Winter), +25 kg Walk", "+40% Vehicle Cargo, +30% Speed (+50% Winter), +50 kg Walk" },
            vi = { "+20% Tải xe, +15% Tốc độ (+25% Mùa đông), +25 kg Đi bộ", "+40% Tải xe, +30% Tốc độ (+50% Mùa đông), +50 kg Đi bộ" },
        },
    })
    appendNode(nodes, {
        id = "wpo_keystone_master_armorer", isCustom = true, tree = "industry", tier = 4, col = 2, cost = 2, levelList = { 55 },
        prereqMode = "all", prereqs = { { id = "thrift_weapon", rank = 2 }, { id = "thrift_armor", rank = 2 } },
        name = { en = "Master Armorer Keystone", vi = "Tuyệt Kỹ Quân Giới Sư" },
        summary = {
            en = { "+40% Weapon/Armor/Motor/Mask Craft Durability, +35% Ammo, +25% Fuel Loot" },
            vi = { "+40% Độ bền Vũ khí/Giáp/Động cơ/Lọc khí chế tạo, +35% Đạn, +25% Xăng dầu" },
        },
    })
end

local function addRestoredNodes(nodes)
    appendNode(nodes, { id="thrift_axe", tree="industry", tier=2, cost=1, levelList={8, 24, 42}, prereqs={{id="woodcutter", rank=1}},
        name={en="Axe Care", vi="Bảo dưỡng rìu"}, summary={en={"Improved axe durability: +20%", "Improved axe durability: +40%", "Improved axe durability: +60%"}, vi={"Độ bền rìu: +20%", "Độ bền rìu: +40%", "Độ bền rìu: +60%"}} })
    appendNode(nodes, { id="thrift_crowbar", tree="industry", tier=2, cost=1, levelList={10, 26, 44}, prereqs={{id="marauder", rank=1}},
        name={en="Crowbar Care", vi="Bảo dưỡng xà beng"}, summary={en={"Improved crowbar durability: +20%", "Improved crowbar durability: +40%", "Improved crowbar durability: +60%"}, vi={"Độ bền xà beng: +20%", "Độ bền xà beng: +40%", "Độ bền xà beng: +60%"}} })
    appendNode(nodes, { id="thrift_hacksaw", tree="industry", tier=2, cost=1, levelList={12, 28, 46}, prereqs={{id="wpo_field_toolsmith", rank=1}},
        name={en="Hacksaw Care", vi="Bảo dưỡng cưa"}, summary={en={"Improved hacksaw durability: +20%", "Improved hacksaw durability: +40%", "Improved hacksaw durability: +60%"}, vi={"Độ bền cưa: +20%", "Độ bền cưa: +40%", "Độ bền cưa: +60%"}} })
    appendNode(nodes, { id="thrift_water_filter", tree="survival", tier=2, cost=1, levelList={12, 28, 46}, prereqs={{id="camel", rank=1}},
        name={en="Filter Care", vi="Bảo dưỡng bộ lọc"}, summary={en={"Improved water filter durability: +20%", "Improved water filter durability: +40%", "Improved water filter durability: +60%"}, vi={"Độ bền bộ lọc nước: +20%", "Độ bền bộ lọc nước: +40%", "Độ bền bộ lọc nước: +60%"}} })
    appendNode(nodes, { id="lover_sausage", tree="survival", tier=1, cost=1, levelList={10}, prereqs={{id="wpo_iron_metabolism", rank=1}},
        name={en="Sausage Enthusiast", vi="Mê xúc xích"}, summary={en={"Sausages restore more food."}, vi={"Xúc xích hồi thêm độ no."}} })
    appendNode(nodes, { id="lover_water", tree="survival", tier=1, cost=1, levelList={10}, prereqs={{id="marathon", rank=1}},
        name={en="Clean Water Enthusiast", vi="Mê nước sạch"}, summary={en={"Clean water restores more hydration."}, vi={"Nước sạch giải khát tốt hơn."}} })
    appendNode(nodes, { id="scavenger", tree="industry", tier=2, cost=1, levelList={10, 26}, prereqs={{id="marauder", rank=1}},
        name={en="Scavenger", vi="Người nhặt phế liệu"}, summary={en={"More components found: +25%", "More components found: +50%"}, vi={"Linh kiện tìm được: +25%", "Linh kiện tìm được: +50%"}} })
    appendNode(nodes, { id="moonshiner", tree="industry", tier=3, cost=1, levelList={24, 42, 60}, prereqs={{id="butcher", rank=1}},
        name={en="Moonshiner", vi="Thợ nấu rượu"}, summary={en={"Alcohol yield from barrels: +10%", "Alcohol yield from barrels: +20%", "Alcohol yield from barrels: +30%"}, vi={"Rượu thu được từ thùng: +10%", "Rượu thu được từ thùng: +20%", "Rượu thu được từ thùng: +30%"}} })
    appendNode(nodes, { id="skillful_fingers", tree="industry", tier=2, cost=1, levelList={10, 22, 34, 46, 58}, prereqs={{id="wpo_field_toolsmith", rank=1}},
        name={en="Magic Touch", vi="Bàn tay khéo léo"}, summary={en={"Crafting duration bonus: +25%", "Crafting duration bonus: +50%", "Crafting duration bonus: +75%", "Crafting duration bonus: +100%", "Crafting duration bonus: +150%"}, vi={"Thưởng tốc độ chế tạo: +25%", "Thưởng tốc độ chế tạo: +50%", "Thưởng tốc độ chế tạo: +75%", "Thưởng tốc độ chế tạo: +100%", "Thưởng tốc độ chế tạo: +150%"}} })
    appendNode(nodes, { id="ny_speed_winter", tree="industry", tier=2, cost=1, levelList={15}, prereqs={{id="need_speed", rank=1}},
        name={en="Winter Race", vi="Đua trên tuyết"}, summary={en={"Winter transport speed +100%."}, vi={"Tốc độ phương tiện mùa đông +100%."}} })
    appendNode(nodes, { id="hw_perk1", tree="firearms", tier=2, cost=1, levelList={15}, prereqs={{id="expert_pistol", rank=1}},
        name={en="Demon's Fury", vi="Cuồng nộ ác quỷ"}, summary={en={"Damage against monsters +10%."}, vi={"Sát thương lên quái vật +10%."}} })
    appendNode(nodes, { id="hw_perk5", tree="firearms", tier=3, cost=1, levelList={35}, prereqs={{id="wpo_smg_expert", rank=1}},
        name={en="Demon's Vigilance", vi="Ác quỷ cảnh giác"}, summary={en={"Halloween weapon hit chance +15%."}, vi={"Chính xác vũ khí Halloween +15%."}} })
    appendNode(nodes, { id="hw_perk9", tree="firearms", tier=3, cost=1, levelList={55}, prereqs={{id="hw_perk5", rank=1}},
        name={en="Black Magic", vi="Hắc thuật"}, summary={en={"Halloween scroll range +1."}, vi={"Tầm cuộn phép Halloween +1."}} })
    appendNode(nodes, { id="ny_perk1", tree="firearms", tier=2, cost=1, levelList={20}, prereqs={{id="expert_crossbow", rank=1}},
        name={en="Santa's Rage", vi="Cơn giận ông già Noel"}, summary={en={"Damage against Iceheads +10%."}, vi={"Sát thương lên Quái Băng +10%."}} })
    appendNode(nodes, { id="ny_perk5", tree="firearms", tier=3, cost=1, levelList={45}, prereqs={{id="ny_perk1", rank=1}},
        name={en="Santa's Vigilance", vi="Noel cảnh giác"}, summary={en={"New Year weapon hit chance +15%."}, vi={"Chính xác vũ khí Năm Mới +15%."}} })
    appendNode(nodes, { id="hw_perk3", tree="tactics", tier=2, cost=1, levelList={20}, prereqs={{id="armadillo", rank=1}},
        name={en="Demon's Resilience", vi="Ác quỷ kiên cường"}, summary={en={"Protection against monsters +10%."}, vi={"Phòng thủ trước quái vật +10%."}} })
    appendNode(nodes, { id="hw_perk4", tree="tactics", tier=3, cost=1, levelList={30}, prereqs={{id="nimble", rank=1}},
        name={en="Wickedness", vi="Tà tâm"}, summary={en={"Poisoned Flask restores more energy."}, vi={"Bình độc hồi thêm năng lượng."}} })
    appendNode(nodes, { id="hw_perk7", tree="tactics", tier=3, cost=1, levelList={50}, prereqs={{id="hunter_mutant", rank=1}},
        name={en="Demon's Wisdom", vi="Trí tuệ ác quỷ"}, summary={en={"Monster experience +20%."}, vi={"Kinh nghiệm từ quái vật +20%."}} })
    appendNode(nodes, { id="ny_perk3", tree="tactics", tier=2, cost=1, levelList={25}, prereqs={{id="hunter_human", rank=1}},
        name={en="Santa's Resilience", vi="Noel kiên cường"}, summary={en={"Protection against Iceheads +10%."}, vi={"Phòng thủ trước Quái Băng +10%."}} })
    appendNode(nodes, { id="ny_perk9", tree="tactics", tier=3, cost=1, levelList={55}, prereqs={{id="ny_perk3", rank=1}},
        name={en="Jolly Pyrotechnician", vi="Thợ pháo hoa"}, summary={en={"Fireworks scatter confetti on the battlefield."}, vi={"Pháo hoa rải hoa giấy trên chiến trường."}} })
    appendNode(nodes, { id="hw_perk6", tree="survival", tier=2, cost=1, levelList={20}, prereqs={{id="lover_sausage", rank=1}},
        name={en="Sweet Sin", vi="Tội lỗi ngọt ngào"}, summary={en={"Improves the effect of treats."}, vi={"Tăng tác dụng của bánh kẹo."}} })
    appendNode(nodes, { id="hw_perk8", tree="survival", tier=3, cost=1, levelList={40}, prereqs={{id="hw_perk6", rank=1}},
        name={en="Fear Devourer", vi="Kẻ nuốt nỗi sợ"}, summary={en={"Allows you to absorb Fear."}, vi={"Cho phép hấp thụ Nỗi Sợ."}} })
    appendNode(nodes, { id="hw_perk10", tree="survival", tier=3, cost=1, levelList={65}, prereqs={{id="hw_perk8", rank=1}},
        name={en="Demon's Wings", vi="Cánh ác quỷ"}, summary={en={"Craft wings from Fear."}, vi={"Chế tạo cánh từ Nỗi Sợ."}} })
    appendNode(nodes, { id="ny_perk6", tree="survival", tier=2, cost=1, levelList={25}, prereqs={{id="lover_water", rank=1}},
        name={en="Delight from the Ice", vi="Niềm vui băng giá"}, summary={en={"Improves the effect of ice cream."}, vi={"Tăng tác dụng của kem."}} })
    appendNode(nodes, { id="ny_perk8", tree="survival", tier=3, cost=1, levelList={50}, prereqs={{id="ny_perk6", rank=1}},
        name={en="Boomerang of Kindness", vi="Vòng quay thiện ý"}, summary={en={"Use Joy to clear radiation."}, vi={"Dùng Niềm Vui để khử phóng xạ."}} })
    appendNode(nodes, { id="hw_perk2", tree="industry", tier=2, cost=1, levelList={20}, prereqs={{id="woodcutter", rank=1}},
        name={en="Terrifying", vi="Kinh hoàng"}, summary={en={"Fear crafting yield +20%."}, vi={"Chế tạo Nỗi Sợ +20%."}} })
    appendNode(nodes, { id="ny_perk2", tree="industry", tier=2, cost=1, levelList={25}, prereqs={{id="scavenger", rank=1}},
        name={en="Born to Give", vi="Sinh ra để sẻ chia"}, summary={en={"Joy crafting yield +20%."}, vi={"Chế tạo Niềm Vui +20%."}} })
    appendNode(nodes, { id="ny_perk4", tree="industry", tier=3, cost=1, levelList={40}, prereqs={{id="ny_perk2", rank=1}},
        name={en="Drumming Dance", vi="Vũ điệu trống"}, summary={en={"Unlocks new weather for Santa's Tambourine."}, vi={"Mở thời tiết mới cho trống lắc Noel."}} })
    appendNode(nodes, { id="ny_perk7", tree="industry", tier=3, cost=1, levelList={50}, prereqs={{id="ny_speed_winter", rank=1}},
        name={en="Santa's Wisdom", vi="Trí tuệ Noel"}, summary={en={"Icehead experience +20%."}, vi={"Kinh nghiệm từ Quái Băng +20%."}} })
    appendNode(nodes, { id="ny_perk10", tree="industry", tier=3, cost=1, levelList={65}, prereqs={{id="ny_perk4", rank=1}},
        name={en="Santa's Secret", vi="Bí mật của Noel"}, summary={en={"A charge of Joy transports you to the nearest settlement."}, vi={"Dùng Niềm Vui để đến khu định cư gần nhất."}} })
end

local function addPackBNodes(nodes)
    -- Firearms & Ballistics (+3)
    appendNode(nodes, {
        id = "wpo_demolitions_sapper", isCustom = true, tree = "firearms", tier = 2, cost = 1, levelList = { 34, 62, 92 },
        prereqMode = "all", prereqs = { { id = "expert_explosive", rank = 1 } },
        name = { en = "Demolitions Sapper", vi = "Công Binh Phá Hủy" },
        summary = {
            en = {
                "+15% Explosive Damage, +15% Explosive Protection, +10% Fire Protection",
                "+30% Explosive Damage, +1 Pushback, +30% Explosive Protection, +20% Fire Protection",
                "+45% Explosive Damage, +1 Pushback, +45% Explosive Protection, +30% Fire Protection",
            },
            vi = {
                "+15% Sát thương Nổ, +15% Giáp chống Nổ, +10% Giáp chống Lửa",
                "+30% Sát thương Nổ, +1 Đẩy lùi, +30% Giáp chống Nổ, +20% Giáp chống Lửa",
                "+45% Sát thương Nổ, +1 Đẩy lùi, +45% Giáp chống Nổ, +30% Giáp chống Lửa",
            },
        },
    })
    appendNode(nodes, {
        id = "wpo_suppressive_volley", isCustom = true, tree = "firearms", tier = 3, cost = 1, levelList = { 78, 114 },
        prereqMode = "all", prereqs = { { id = "expert_machine_gun", rank = 1 } },
        name = { en = "Suppressive Volley", vi = "Hỏa Lực Áp Chế" },
        summary = {
            en = {
                "+20% Non-Crit Damage, -15% Ammo Use (MG/SMG)",
                "+40% Non-Crit Damage, -25% Ammo Use (MG/SMG)",
            },
            vi = {
                "+20% Sát thương Không chí mạng, -15% Tiêu hao Đạn (Súng máy/SMG)",
                "+40% Sát thương Không chí mạng, -25% Tiêu hao Đạn (Súng máy/SMG)",
            },
        },
    })
    appendNode(nodes, {
        id = "wpo_silent_stalker", isCustom = true, tree = "firearms", tier = 2, cost = 1, levelList = { 28, 56, 86 },
        prereqMode = "all", prereqs = { { id = "expert_crossbow", rank = 1 } },
        name = { en = "Silent Stalker", vi = "Thợ Săn Thầm Lặng" },
        summary = {
            en = {
                "+8% Crit Chance & +25% Crit Damage with Crossbows, -8% Movement Noise",
                "+16% Crit Chance & +50% Crit Damage with Crossbows, -16% Movement Noise",
                "+24% Crit Chance & +75% Crit Damage with Crossbows, -25% Movement Noise",
            },
            vi = {
                "+8% Tỷ lệ Chí mạng & +25% Sát thương Chí mạng với Nỏ, -8% Tiếng động di chuyển",
                "+16% Tỷ lệ Chí mạng & +50% Sát thương Chí mạng với Nỏ, -16% Tiếng động di chuyển",
                "+24% Tỷ lệ Chí mạng & +75% Sát thương Chí mạng với Nỏ, -25% Tiếng động di chuyển",
            },
        },
    })

    -- Tactical Command (+3)
    appendNode(nodes, {
        id = "wpo_shock_trooper", isCustom = true, tree = "tactics", tier = 2, cost = 1, levelList = { 24, 52, 82 },
        prereqMode = "all", prereqs = { { id = "expert_melee", rank = 1 } },
        name = { en = "Shock Trooper", vi = "Xung Kích Cận Chiến" },
        summary = {
            en = {
                "+10% Melee Damage, +20% Armor-Piercing Melee, +1 Pushback, +10% Melee Resist",
                "+20% Melee Damage, +35% Armor-Piercing Melee, +1 Pushback, +20% Melee Resist",
                "+30% Melee Damage, +50% Armor-Piercing Melee, +2 Pushback, +30% Melee Resist",
            },
            vi = {
                "+10% Sát thương Cận chiến, +20% Xuyên giáp Cận chiến, +1 Đẩy lùi, +10% Kháng Cận chiến",
                "+20% Sát thương Cận chiến, +35% Xuyên giáp Cận chiến, +1 Đẩy lùi, +20% Kháng Cận chiến",
                "+30% Sát thương Cận chiến, +50% Xuyên giáp Cận chiến, +2 Đẩy lùi, +30% Kháng Cận chiến",
            },
        },
    })
    appendNode(nodes, {
        id = "wpo_juggernaut_plating", isCustom = true, tree = "tactics", tier = 3, cost = 1, levelList = { 66, 98, 128 },
        prereqMode = "all", prereqs = { { id = "wpo_fortified_stance", rank = 1 } },
        name = { en = "Juggernaut Plating", vi = "Giáp Hạng Nặng" },
        summary = {
            en = {
                "+10% Armor Effectiveness, -10% Armor Damage Taken",
                "+20% Armor Effectiveness, -20% Armor Damage Taken",
                "+30% Armor Effectiveness, -30% Armor Damage Taken",
            },
            vi = {
                "+10% Hiệu quả Giáp, -10% Sát thương lên Giáp",
                "+20% Hiệu quả Giáp, -20% Sát thương lên Giáp",
                "+30% Hiệu quả Giáp, -30% Sát thương lên Giáp",
            },
        },
    })
    appendNode(nodes, {
        id = "wpo_pack_leader", isCustom = true, tree = "tactics", tier = 3, cost = 1, levelList = { 74, 118 },
        prereqMode = "all", prereqs = { { id = "strategy", rank = 1 } },
        name = { en = "Pack Leader", vi = "Thủ Lĩnh Bầy Đàn" },
        summary = {
            en = {
                "With an Ally or Pet: +12% Damage, +8% Dodge",
                "With an Ally or Pet: +24% Damage, +16% Dodge",
            },
            vi = {
                "Khi có Đồng minh hoặc Thú nuôi: +12% Sát thương, +8% Né tránh",
                "Khi có Đồng minh hoặc Thú nuôi: +24% Sát thương, +16% Né tránh",
            },
        },
        synergyNote = { en = "Stacks with Wolf/Raven pets and mercenary_companion.", vi = "Cộng hưởng với Thú đồng hành Sói/Quạ và mercenary_companion." },
    })

    -- Survival & Medicine (+3)
    appendNode(nodes, {
        id = "wpo_apex_hunter", isCustom = true, tree = "survival", tier = 3, cost = 1, levelList = { 70, 106, 134 },
        prereqMode = "all", prereqs = { { id = "hunter_animal", rank = 1 } },
        name = { en = "Apex Hunter", vi = "Thợ Săn Thượng Thừa" },
        summary = {
            en = {
                "+15% Damage & +10% Protection vs Big Creatures and Biomutants",
                "+30% Damage & +20% Protection vs Big Creatures and Biomutants",
                "+45% Damage & +30% Protection vs Big Creatures and Biomutants",
            },
            vi = {
                "+15% Sát thương & +10% Phòng thủ trước Sinh vật lớn và Dị biến",
                "+30% Sát thương & +20% Phòng thủ trước Sinh vật lớn và Dị biến",
                "+45% Sát thương & +30% Phòng thủ trước Sinh vật lớn và Dị biến",
            },
        },
    })
    appendNode(nodes, {
        id = "wpo_second_wind", isCustom = true, tree = "survival", tier = 3, cost = 1, levelList = { 84, 124 },
        prereqMode = "all", prereqs = { { id = "healthy", rank = 1 } },
        name = { en = "Second Wind", vi = "Hồi Sinh Chiến Trận" },
        summary = {
            en = {
                "Below 35% HP: Restore 25 HP and +10% Dodge per Round",
                "Below 35% HP: Restore 40 HP and +18% Dodge per Round",
            },
            vi = {
                "Dưới 35% Máu: Hồi 25 Máu và +10% Né tránh mỗi Vòng",
                "Dưới 35% Máu: Hồi 40 Máu và +18% Né tránh mỗi Vòng",
            },
        },
    })
    appendNode(nodes, {
        id = "wpo_night_polar_ranger", isCustom = true, tree = "survival", tier = 2, cost = 1, levelList = { 30, 60, 94 },
        prereqMode = "all", prereqs = { { id = "night_vision", rank = 1 } },
        name = { en = "Night & Polar Ranger", vi = "Tuần Tra Đêm & Băng" },
        summary = {
            en = {
                "+25% Hero Light, +15% Winter Transport Speed, +8% Protection vs Iceheads",
                "+45% Hero Light, +30% Winter Transport Speed, +16% Protection vs Iceheads",
                "+70% Hero Light, +50% Winter Transport Speed, +25% Protection vs Iceheads",
            },
            vi = {
                "+25% Ánh sáng Nhân vật, +15% Tốc độ Vận tải Mùa đông, +8% Kháng Quái Băng",
                "+45% Ánh sáng Nhân vật, +30% Tốc độ Vận tải Mùa đông, +16% Kháng Quái Băng",
                "+70% Ánh sáng Nhân vật, +50% Tốc độ Vận tải Mùa đông, +25% Kháng Quái Băng",
            },
        },
    })

    -- Industry & Logistics (+3)
    appendNode(nodes, {
        id = "wpo_assembly_line", isCustom = true, tree = "industry", tier = 2, cost = 1, levelList = { 36, 72, 108 },
        prereqMode = "all", prereqs = { { id = "wpo_industrial_metallurgist", rank = 1 } },
        name = { en = "Assembly Line", vi = "Dây Chuyền Lắp Ráp" },
        summary = {
            en = {
                "+25% Hand-Craft Speed, -8% All Camp Time (-10% Furnace/Still/Lab/Tannery)",
                "+50% Hand-Craft Speed, -16% All Camp Time (-20% Furnace/Still/Lab/Tannery)",
                "+75% Hand-Craft Speed, -24% All Camp Time (-30% Furnace/Still/Lab/Tannery)",
            },
            vi = {
                "+25% Tốc độ Chế tạo tay, -8% Thời gian Trạm trại (-10% Lò/Chưng cất/Phòng thí nghiệm/Thuộc da)",
                "+50% Tốc độ Chế tạo tay, -16% Thời gian Trạm trại (-20% Lò/Chưng cất/Phòng thí nghiệm/Thuộc da)",
                "+75% Tốc độ Chế tạo tay, -24% Thời gian Trạm trại (-30% Lò/Chưng cất/Phòng thí nghiệm/Thuộc da)",
            },
        },
    })
    appendNode(nodes, {
        id = "wpo_fuel_alchemist", isCustom = true, tree = "industry", tier = 3, cost = 1, levelList = { 88, 126 },
        prereqMode = "all", prereqs = { { id = "need_fuel", rank = 1 } },
        name = { en = "Fuel Alchemist", vi = "Kỹ Sư Nhiên Liệu" },
        summary = {
            en = {
                "+20% Fuel Loot & Craft Yield, +20% Motor Durability",
                "+40% Fuel Loot & Craft Yield, +40% Motor Durability",
            },
            vi = {
                "+20% Xăng dầu Nhặt & Chế tạo, +20% Độ bền Động cơ",
                "+40% Xăng dầu Nhặt & Chế tạo, +40% Độ bền Động cơ",
            },
        },
    })
    appendNode(nodes, {
        id = "wpo_master_botanist", isCustom = true, tree = "industry", tier = 2, cost = 1, levelList = { 32, 68, 110 },
        prereqMode = "all", prereqs = { { id = "farmer", rank = 1 } },
        name = { en = "Master Botanist & Distiller", vi = "Bậc Thầy Thảo Dược" },
        summary = {
            en = {
                "+25% Vegetable & +15% Alcohol Craft Yield, +30% Herb Loot",
                "+50% Vegetable & +30% Alcohol Craft Yield, +60% Herb Loot",
                "+75% Vegetable & +45% Alcohol Craft Yield, +100% Herb Loot",
            },
            vi = {
                "+25% Nông sản & +15% Rượu Chế tạo, +30% Thảo dược Nhặt được",
                "+50% Nông sản & +30% Rượu Chế tạo, +60% Thảo dược Nhặt được",
                "+75% Nông sản & +45% Rượu Chế tạo, +100% Thảo dược Nhặt được",
            },
        },
        synergyNote = { en = "Pairs with expanded_crops for even more produce.", vi = "Kết hợp với expanded_crops để tăng thêm nông sản." },
    })
end

Data.NODES = {}
addFirearmsNodes(Data.NODES)
addTacticsNodes(Data.NODES)
addSurvivalNodes(Data.NODES)
addIndustryNodes(Data.NODES)
addRestoredNodes(Data.NODES)
addPackBNodes(Data.NODES)

Data.NODE_BY_ID = {}
for i = 1, #Data.NODES do
    local nd = Data.NODES[i]
    Data.NODE_BY_ID[nd.id] = nd
end


-- Authored (gx, gy, radial column) layout, relative to the non-spendable core.
local RADIAL = {
    ["expert_pistol"] = {-120, -104, 1},
    ["expert_crossbow"] = {-256, -116, 2},
    ["range_pistol"] = {-256, -217, 2},
    ["wpo_smg_expert"] = {-256, -318, 2},
    ["dual_wield"] = {-392, -104, 3},
    ["expert_rifle"] = {-392, -205, 3},
    ["hw_perk1"] = {-392, -306, 3},
    ["expert_assault_rifle"] = {-392, -407, 3},
    ["expert_shotgun"] = {-392, -508, 3},
    ["poisoner"] = {-528, -116, 4},
    ["ny_perk1"] = {-528, -217, 4},
    ["range_crossbow"] = {-528, -318, 4},
    ["avenger"] = {-528, -419, 4},
    ["hw_perk5"] = {-528, -520, 4},
    ["sniper"] = {-664, -104, 5},
    ["wpo_ambush_marksman"] = {-664, -205, 5},
    ["expert_explosive"] = {-664, -306, 5},
    ["wpo_armor_piercer"] = {-664, -407, 5},
    ["wpo_cqb_pointman"] = {-664, -508, 5},
    ["nobody_leaves"] = {-800, -116, 6},
    ["expert_machine_gun"] = {-800, -217, 6},
    ["ny_perk5"] = {-800, -318, 6},
    ["point_blank_shooting"] = {-800, -419, 6},
    ["hw_perk9"] = {-800, -520, 6},
    ["wpo_keystone_deadeye"] = {-936, -104, 7},
    ["plumbum_rain"] = {-936, -205, 7},
    ["range_launcher"] = {-936, -306, 7},
    ["wpo_keystone_gunfighter"] = {-936, -407, 7},
    ["grenadier"] = {-936, -508, 7},
    ["artilleryman"] = {-1072, -164, 8},
    ["expert_melee"] = {120, -104, 1},
    ["accurate_eae"] = {256, -116, 2},
    ["armadillo"] = {256, -217, 2},
    ["wpo_light_step"] = {256, -318, 2},
    ["hunter_human"] = {392, -104, 3},
    ["hw_perk3"] = {392, -205, 3},
    ["training"] = {392, -306, 3},
    ["wpo_fortified_stance"] = {392, -407, 3},
    ["nimble"] = {392, -508, 3},
    ["hunter_mutant"] = {528, -116, 4},
    ["wpo_overwatch_reflex"] = {528, -217, 4},
    ["walker"] = {528, -318, 4},
    ["wpo_berserk_fury"] = {528, -419, 4},
    ["dodger"] = {528, -520, 4},
    ["friendly_fire"] = {664, -104, 5},
    ["ny_perk3"] = {664, -205, 5},
    ["executioner"] = {664, -306, 5},
    ["tactic"] = {664, -407, 5},
    ["hw_perk4"] = {664, -508, 5},
    ["hw_perk7"] = {800, -116, 6},
    ["ny_perk9"] = {800, -217, 6},
    ["lucky"] = {800, -318, 6},
    ["strategy"] = {800, -419, 6},
    ["wpo_keystone_tactical_rig"] = {800, -520, 6},
    ["wpo_keystone_blitz"] = {936, -152, 7},
    ["marathon"] = {-120, 104, 1},
    ["herbalist"] = {-256, 116, 2},
    ["hunter_animal"] = {-256, 217, 2},
    ["immunity"] = {-256, 318, 2},
    ["fisher"] = {-392, 104, 3},
    ["wpo_iron_metabolism"] = {-392, 205, 3},
    ["camel"] = {-392, 306, 3},
    ["lover_water"] = {-392, 407, 3},
    ["wpo_ghost_recon"] = {-392, 508, 3},
    ["healthy"] = {-528, 116, 4},
    ["lover_sausage"] = {-528, 217, 4},
    ["wellfed"] = {-528, 318, 4},
    ["immunity2"] = {-528, 419, 4},
    ["night_vision"] = {-528, 520, 4},
    ["raw_eater"] = {-664, 104, 5},
    ["thrift_water_filter"] = {-664, 205, 5},
    ["ny_perk6"] = {-664, 306, 5},
    ["smoker"] = {-664, 407, 5},
    ["wpo_veteran_instinct"] = {-664, 508, 5},
    ["energetic"] = {-800, 116, 6},
    ["hw_perk6"] = {-800, 217, 6},
    ["ny_perk8"] = {-800, 318, 6},
    ["wpo_combat_chemist"] = {-800, 419, 6},
    ["alcoholic"] = {-800, 520, 6},
    ["hw_perk8"] = {-936, 104, 7},
    ["plumbum_skin"] = {-936, 205, 7},
    ["wpo_keystone_field_surgeon"] = {-936, 306, 7},
    ["hw_perk10"] = {-1072, 140, 8},
    ["wpo_keystone_bio_shield"] = {-1072, 241, 8},
    ["marauder"] = {120, 104, 1},
    ["mule"] = {256, 116, 2},
    ["woodcutter"] = {256, 217, 2},
    ["wpo_ammo_scavenger"] = {256, 318, 2},
    ["butcher"] = {392, 104, 3},
    ["thrift_crowbar"] = {392, 205, 3},
    ["scavenger"] = {392, 306, 3},
    ["wpo_field_toolsmith"] = {392, 407, 3},
    ["wpo_salvage_engineer"] = {392, 508, 3},
    ["hw_perk2"] = {528, 116, 4},
    ["need_speed"] = {528, 217, 4},
    ["thrift_axe"] = {528, 318, 4},
    ["skillful_fingers"] = {528, 419, 4},
    ["thrift_armor"] = {528, 520, 4},
    ["farmer"] = {664, 104, 5},
    ["moonshiner"] = {664, 205, 5},
    ["thrift_hacksaw"] = {664, 306, 5},
    ["thrift_weapon"] = {664, 407, 5},
    ["wpo_industrial_metallurgist"] = {664, 508, 5},
    ["ny_speed_winter"] = {800, 116, 6},
    ["need_fuel"] = {800, 217, 6},
    ["truck"] = {800, 318, 6},
    ["ny_perk2"] = {800, 419, 6},
    ["thrift_gasmask"] = {800, 520, 6},
    ["ny_perk7"] = {936, 104, 7},
    ["wpo_keystone_convoy_master"] = {936, 205, 7},
    ["ny_perk4"] = {936, 306, 7},
    ["wpo_keystone_master_armorer"] = {936, 407, 7},
    ["thrift_motor"] = {936, 508, 7},
    ["ny_perk10"] = {1072, 164, 8},
    ["wpo_demolitions_sapper"] = {-1072, -520, 8},
    ["wpo_silent_stalker"] = {-1208, -217, 9},
    ["wpo_suppressive_volley"] = {-1208, -419, 9},
    ["wpo_shock_trooper"] = {1072, -419, 8},
    ["wpo_pack_leader"] = {1072, -520, 8},
    ["wpo_juggernaut_plating"] = {1208, -318, 9},
    ["wpo_apex_hunter"] = {-1072, 407, 8},
    ["wpo_night_polar_ranger"] = {-1072, 508, 8},
    ["wpo_second_wind"] = {-1208, 306, 9},
    ["wpo_fuel_alchemist"] = {1072, 306, 8},
    ["wpo_master_botanist"] = {1072, 508, 8},
    ["wpo_assembly_line"] = {1208, 508, 9},
}
-- These are real rank-1 fork gates. Existing multi-parent/rank/any rules remain intact.
local FORKS = {
    armadillo = "expert_melee",
    accurate_eae = "expert_melee",
    nimble = "wpo_light_step",
    training = "armadillo",
    friendly_fire = "wpo_overwatch_reflex",
    lucky = "wpo_overwatch_reflex",
    fisher = "herbalist",
    hunter_animal = "marathon",
    healthy = "wpo_iron_metabolism",
    wpo_veteran_instinct = "wpo_ghost_recon",
    camel = "marathon",
    night_vision = "wpo_ghost_recon",
    wellfed = "hunter_animal",
    energetic = "healthy",
    plumbum_skin = "wpo_combat_chemist",
    smoker = "night_vision",
    alcoholic = "wpo_veteran_instinct",
    thrift_weapon = "wpo_field_toolsmith",
    thrift_armor = "wpo_field_toolsmith",
    butcher = "woodcutter",
    need_speed = "mule",
    thrift_motor = "wpo_industrial_metallurgist",
    thrift_gasmask = "thrift_armor",
    need_fuel = "need_speed",
    farmer = "butcher",
    expert_crossbow = "expert_pistol",
    wpo_smg_expert = "expert_pistol",
    expert_shotgun = "wpo_smg_expert",
    expert_assault_rifle = "wpo_smg_expert",
    expert_rifle = "expert_crossbow",
    expert_explosive = "expert_shotgun",
    expert_machine_gun = "expert_assault_rifle",
    wpo_light_step = "expert_melee",
    hunter_human = "expert_melee",
    hunter_mutant = "hunter_human",
    herbalist = "marathon",
    immunity = "marathon",
    wpo_iron_metabolism = "herbalist",
    immunity2 = "immunity",
    wpo_ghost_recon = "marathon",
    mule = "marauder",
    woodcutter = "marauder",
    wpo_field_toolsmith = "woodcutter",
}
local LANES = {
    { "firearms", -1, -1, {0.55, 0.16, 0.13, 1} },
    { "tactics", 1, -1, {0.31, 0.39, 0.16, 1} },
    { "survival", -1, 1, {0.16, 0.39, 0.28, 1} },
    { "industry", 1, 1, {0.56, 0.34, 0.12, 1} },
}
local function buildGraph()
    local origin={id="origin",x=0,y=0,gx=0,gy=0,parents={},tier=0}
    local g={origin=origin,byId={origin=origin},edges={},lanes={},laneById={},minX=0,maxX=0,minY=0,maxY=0}
    for i, spec in ipairs(LANES) do
        local lane={id=spec[1],index=i,name=Data.TREES[i].name,signX=spec[2],signY=spec[3],
            tint=spec[4],rgb=spec[4],minX=math.huge,maxX=-math.huge,minY=math.huge,maxY=-math.huge,clusters={}}
        g.lanes[i]=lane
        g.laneById[lane.id]=lane
    end
    for _,n in ipairs(Data.NODES) do
        local xy=assert(RADIAL[n.id],n.id)
        n.gx,n.gy=xy[1],xy[2]
        if FORKS[n.id] then n.prereqs={{id=FORKS[n.id],rank=1}} end
        local p={id=n.id,tier=n.tier,tree=n.tree,x=n.gx,y=n.gy,gx=n.gx,gy=n.gy,col=xy[3],parents={}}
        g.byId[n.id]=p
        local l=g.laneById[n.tree]
        l.minX,l.maxX=math.min(l.minX,p.x-55),math.max(l.maxX,p.x+55)
        l.minY,l.maxY=math.min(l.minY,p.y-67),math.max(l.maxY,p.y+68)
    end
    for _,l in ipairs(g.lanes) do
        l.x,l.y=(l.minX+l.maxX)/2,(l.minY+l.maxY)/2
        g.minX,g.maxX=math.min(g.minX,l.minX),math.max(g.maxX,l.maxX)
        g.minY,g.maxY=math.min(g.minY,l.minY),math.max(g.maxY,l.maxY)
    end
    for _,n in ipairs(Data.NODES) do
        local p=g.byId[n.id]
        local req=n.prereqs or {}
        if #req==0 then req={{id="origin"}} end
        for _,r in ipairs(req) do
            assert(g.byId[r.id],r.id)
            local edge={from=r.id,to=n.id,rank=r.rank,kind=r.id=="origin" and "origin" or "prerequisite"}
            p.parents[#p.parents+1]=edge
            g.edges[#g.edges+1]=edge
        end
    end
    return g
end
Data.GRAPH = buildGraph()

function Data.getTotalMaxPoints()
    local total=0
    for _,n in ipairs(Data.NODES) do total=total + #n.levelList*(n.cost or 1) end
    return total
end

function Data.getPointsForLevel(lv)
    if type(lv) ~= "number" or lv < 2 or lv > Data.MAX_LEVEL or lv ~= math.floor(lv) then return 0 end
    local target = Data.getTotalMaxPoints()
    local span = Data.MAX_LEVEL - 1
    local base = math.floor(target / span)
    local rem = target % span
    local extra = (lv > Data.MAX_LEVEL - rem) and 1 or 0
    return base + extra
end

function Data.getCumulativePointsForLevel(lv)
    local n = tonumber(lv)
    if not n or n ~= n then n = 1 end
    n = math.max(1, math.min(Data.MAX_LEVEL, math.floor(n)))
    local total = 0
    for i = 2, n do total = total + Data.getPointsForLevel(i) end
    return total
end

local VANILLA_PATCHES = {
    thrift_water_filter = { craftItemDurability = { water_filter_tag = {0.20,0.40,0.60} } },
    thrift_hacksaw = { craftItemDurability = { hacksaw_tag = {0.20,0.40,0.60} } },
    thrift_crowbar = { craftItemDurability = { crowbar_tag = {0.20,0.40,0.60} } },
    thrift_axe = { craftItemDurability = { axe_tag = {0.20,0.40,0.60} } },
    artilleryman = { levelList = { 55 }, effectWeapon = { ap = -1, damageMult = 0.15 } },
    range_launcher = { levelList = { 42 } },
    sniper = { levelList = { 25, 45, 65 }, effectWeapon = { ap = 1, damageMult = { 1.15, 1.25, 1.40 }, accuracy = { 0.10, 0.15, 0.20 } } },
    raw_eater = { levelList = { 12 }, effect = { hpMax = -10, foodDecayMult = -0.15 } },
    night_vision = { levelList = { 8 }, effect = { heroLight = 0.75, searchBonus = 0.10 } },
    plumbum_skin = { levelList = { 20, 35, 50, 65, 80 }, effect = { radiationResist = { 1.5, 3.0, 4.5, 6.0, 8.0 } } },
    farmer = { levelList = { 18, 36, 54 }, craftItemQuantity = { vegetable_tag = { 0.30, 0.60, 1.00 } } },
    expert_machine_gun = { levelList = { 28, 38, 48, 58, 68 } },
    plumbum_rain = { levelList = { 42, 56, 70 } },
    thrift_weapon = { levelList = { 10, 26, 44 }, craftItemDurability = { weapon = { 0.20, 0.40, 0.60 } } },
    thrift_armor = { levelList = { 10, 26, 44 }, craftItemDurability = { armor = { 0.20, 0.40, 0.60 } } },
    thrift_motor = { levelList = { 14, 32, 50 }, craftItemDurability = { motor_transport = { 0.20, 0.40, 0.60 } } },
    thrift_gasmask = { levelList = { 14, 32, 50 }, craftItemDurability = { gasmask_tag = { 0.20, 0.40, 0.60 } } },
    marathon = { levelList = { 2, 12, 22 } },
    mule = { levelList = { 2, 10, 20 } },
    marauder = { levelList = { 2, 10, 20 } },
    woodcutter = { levelList = { 2, 12, 24 } },
    herbalist = { levelList = { 3, 12, 24 } },
    fisher = { levelList = { 4, 14, 26 } },
    expert_melee = { levelList = { 2, 10, 20, 32, 46 } },
    expert_crossbow = { levelList = { 2, 10, 20, 32, 46 } },
    expert_pistol = { levelList = { 2, 10, 20, 32, 46 } },
    expert_shotgun = { levelList = { 6, 16, 26, 38, 50 } },
    expert_assault_rifle = { levelList = { 8, 18, 28, 40, 52 } },
    expert_rifle = { levelList = { 8, 18, 28, 40, 52 } },
    expert_explosive = { levelList = { 12, 24, 36, 48, 60 } },
    hunter_animal = { levelList = { 5, 16, 28 } },
    hunter_human = { levelList = { 8, 20, 34 } },
    hunter_mutant = { levelList = { 12, 26, 42 } },
    healthy = { levelList = { 4, 14, 26, 38, 52 } },
    accurate_eae = { levelList = { 4, 12, 22, 34, 46 } },
    nimble = { levelList = { 8, 18, 28, 38, 50 } },
    immunity = { levelList = { 4, 14, 26 } },
    immunity2 = { levelList = { 6, 16, 26, 38, 50 } },
    butcher = { levelList = { 6, 18, 32 } },
    armadillo = { levelList = { 4, 14, 26, 40 } },
    need_speed = { levelList = { 8, 20, 34 } },
    need_fuel = { levelList = { 24, 36, 48, 60, 72 } },
    truck = { levelList = { 26, 42, 58 } },
    training = { levelList = { 10, 45, 80 } },
    tactic = { levelList = { 20, 55 } },
    strategy = { levelList = { 35, 70 } },
    executioner = { levelList = { 55 } },
    dodger = { levelList = { 20, 36, 52 } },
    nobody_leaves = { levelList = { 30, 45, 60 } },
    friendly_fire = { levelList = { 25 } },
    lucky = { levelList = { 25 } },
    walker = { levelList = { 24 } },
    grenadier = { levelList = { 22 } },
    range_pistol = { levelList = { 14 } },
    point_blank_shooting = { levelList = { 26 } },
    poisoner = { levelList = { 14 } },
    camel = { levelList = { 10, 22 } },
    wellfed = { levelList = { 12, 26 } },
    energetic = { levelList = { 12, 26 } },
}

local function buildCustomPerkEntries()
    return {
        { id = "wpo_smg_expert", type = "battle", rank = 1, template = "rank1", cost = 1, levelList = { 6, 18, 32 },
          need = { { "weapon", "tagList", "submachine_gun_tag" } },
          effectWeapon = { damageMult = { 0.10, 0.20, 0.30 }, attackChance = { 0.05, 0.10, 0.15 } }, isOnlyText = true },
        { id = "wpo_cqb_pointman", type = "battle", rank = 2, template = "rank2", cost = 1, levelList = { 16, 34 },
          need = { { "weapon", "tagList", "wpo_cqb_tag" } },
          effectWeapon = { accuracy = { 0.10, 0.20 }, damageHalfHpMult = { 0.15, 0.30 }, pushbackForce = { 0, 1 } }, isOnlyText = true },
        { id = "wpo_armor_piercer", type = "battle", rank = 2, template = "rank2", cost = 1, levelList = { 18, 36, 54 },
          need = { { "weapon", "tagList", "firearm_tag" } },
          effectWeapon = { damageArmorMult = { 0.15, 0.30, 0.45 } }, isOnlyText = true },
        { id = "wpo_ambush_marksman", type = "battle", rank = 3, template = "rank3", cost = 1, levelList = { 24, 44, 64 },
          need = { { "weapon", "tagList", "wpo_precision_tag" } },
          effectWeapon = { damageFullHpArmorMult = { 0.20, 0.35, 0.50 }, chanceCrit = { 0.08, 0.14, 0.20 } }, isOnlyText = true },
        { id = "wpo_keystone_deadeye", type = "battle", rank = 4, template = "rank4", cost = 2, levelList = { 45, 75 },
          iconFile = "22", need = { { "weapon", "tagList", "range_tag" } },
          effectWeapon = { chanceCrit = { 0.12, 0.22 }, damageCritMult = { 0.35, 0.70 }, range = { 0, 1 } }, isOnlyText = true },
        { id = "wpo_keystone_gunfighter", type = "battle", rank = 4, template = "rank4", cost = 2, levelList = { 60 },
          need = { { "weapon", "tagList", "firearm_tag" } },
          effectWeapon = { ap = -1, accuracy = 0.12 }, isOnlyText = true },
        { id = "wpo_light_step", type = "battle", rank = 1, template = "rank1", cost = 1, levelList = { 6, 24 },
          iconFile = "light_step", effect = { maxFreeMove = { 1, 2 } }, isOnlyText = true },
        { id = "wpo_fortified_stance", type = "battle", rank = 2, template = "rank2", cost = 1, levelList = { 16, 34, 52 },
          battlePerkId = { "wpo_bp_entrenched1", "wpo_bp_entrenched2", "wpo_bp_entrenched3" }, isOnlyText = true },
        { id = "wpo_overwatch_reflex", type = "battle", rank = 2, template = "rank2", cost = 1, levelList = { 22, 46 },
          effect = { maxCounterAttack = { 1, 2 } },
          effectWeapon = { accuracyCounterAttack = { 0.15, 0.30 }, accuracyFreeAttack = { 0.15, 0.30 } }, isOnlyText = true },
        { id = "wpo_berserk_fury", type = "battle", rank = 3, template = "rank3", cost = 1, levelList = { 28, 48, 68 },
          iconFile = "berserk", battlePerkId = { "wpo_bp_berserk1", "wpo_bp_berserk2", "wpo_bp_berserk3" }, isOnlyText = true },
        { id = "wpo_keystone_tactical_rig", type = "battle", rank = 4, template = "rank4", cost = 2, levelList = { 35, 65 },
          effect = { weaponLimit = { 1, 1 }, allyLimit = { 0, 1 } },
          battlePerkId = { "wpo_bp_rig1", "wpo_bp_rig2" }, isOnlyText = true },
        { id = "wpo_keystone_blitz", type = "battle", rank = 4, template = "rank4", cost = 2, levelList = { 70 },
          effect = { apRegen = 1, apMax = 2, unitSpeed = 1, selfDamageMult = -0.10 }, isOnlyText = true },
        { id = "wpo_iron_metabolism", type = "peace", rank = 1, template = "rank1", cost = 1, levelList = { 4, 16, 30 },
          iconFile = "fast_metabolism",
          effect = { foodDecayMult = { -0.10, -0.20, -0.30 }, waterDecayMult = { -0.10, -0.20, -0.30 }, energyDecayMult = { -0.08, -0.16, -0.25 }, fridgeBonusInventory = { 0.20, 0.45, 0.75 } },
          isOnlyText = true },
        { id = "wpo_ghost_recon", type = "peace", rank = 1, template = "rank1", cost = 1, levelList = { 6, 20, 38 },
          effect = { moveAlarmLevelMult = { -0.15, -0.30, -0.45 }, searchAreaAlarmLevel = { -10, -20, -30 }, speedWalkMult = { 0.08, 0.15, 0.22 } },
          isOnlyText = true },
        { id = "wpo_veteran_instinct", type = "peace", rank = 2, template = "rank2", cost = 1, levelList = { 12, 28, 44 },
          iconFile = "life_exp",
          effect = { humanExpBonus = { 0.15, 0.30, 0.45 }, animalExpBonus = { 0.15, 0.30, 0.45 }, mutantExpBonus = { 0.15, 0.30, 0.45 }, embaMonsterExpBonus = { 0.15, 0.30, 0.45 }, sleepBonus = { 0.15, 0.30, 0.50 } },
          isOnlyText = true },
        { id = "wpo_combat_chemist", type = "peace", rank = 2, template = "rank2", cost = 1, levelList = { 18, 36, 54 },
          effect = { durationBuffMult = { 0.20, 0.40, 0.60 }, durationDebuffMult = { -0.15, -0.25, -0.35 }, hpRegenMult = { 0.20, 0.40, 0.60 } },
          campRecipeDuration = { laboratory_tag = { -0.12, -0.22, -0.32 } }, isOnlyText = true },
        { id = "wpo_keystone_bio_shield", type = "peace", rank = 4, template = "rank4", cost = 2, levelList = { 40, 70 },
          effect = { hpMax = { 40, 80 }, radiationResist = { 3, 6 }, protectionMutant = { 0.12, 0.22 } },
          isSeekStateLimit = true, battlePerkId = { "wpo_bp_regen1", "wpo_bp_regen2" }, isOnlyText = true },
        { id = "wpo_keystone_field_surgeon", type = "peace", rank = 4, template = "rank4", cost = 2, levelList = { 55 },
          effect = { selfDamageHpMult = -0.15, energyMax = 40 },
          isSeekStateLimit = true, battlePerkId = "wpo_bp_hazmat", isOnlyText = true },
        { id = "wpo_field_toolsmith", type = "peace", rank = 1, template = "rank1", cost = 1, levelList = { 4, 16, 30 },
          iconFile = "anvil",
          craftItemDurability = {
              tools_tag = { 0.25, 0.50, 0.80 }, iron_tools_tag = { 0.25, 0.50, 0.80 }, steel_tools_tag = { 0.25, 0.50, 0.80 },
              axe_tag = { 0.25, 0.50, 0.80 }, crowbar_tag = { 0.25, 0.50, 0.80 }, hacksaw_tag = { 0.25, 0.50, 0.80 },
              water_filter_tag = { 0.25, 0.50, 0.80 }, custom_gun_tag = { 0.20, 0.40, 0.60 },
          },
          isOnlyText = true },
        { id = "wpo_ammo_scavenger", type = "peace", rank = 1, template = "rank1", cost = 1, levelList = { 8, 22, 38 },
          findItemQuantity = { ammo_loot_tag = { 0.20, 0.40, 0.65 }, sulfur = { 0.25, 0.50, 0.75 }, saltpeter = { 0.25, 0.50, 0.75 } },
          isOnlyText = true },
        { id = "wpo_salvage_engineer", type = "peace", rank = 2, template = "rank2", cost = 1, levelList = { 14, 30, 46 },
          findItemQuantity = { scavenger_tag = { 0.20, 0.40, 0.60 }, scavenger_parts_tag = { 0.20, 0.40, 0.60 }, item_for_sell_tag = { 0.15, 0.30, 0.50 } },
          effect = { searchBonus = { 0.10, 0.20, 0.30 } }, isOnlyText = true },
        { id = "wpo_industrial_metallurgist", type = "peace", rank = 2, template = "rank2", cost = 1, levelList = { 20, 38, 56 },
          iconPath = nil, iconFile = "steelmaker",
          campRecipeDuration = { all = { -0.10, -0.20, -0.30 }, furnace_tag = { -0.12, -0.22, -0.32 }, tannery_tag = { -0.12, -0.22, -0.32 }, distillery_tag = { -0.12, -0.22, -0.32 } },
          effect = { craftDuration = { 0.30, 0.60, 1.00 } }, isOnlyText = true },
        { id = "wpo_keystone_convoy_master", type = "peace", rank = 4, template = "rank4", cost = 2, levelList = { 35, 65 },
          effect = { workloadTransportMult = { 0.20, 0.40 }, speedTransportMult = { 0.15, 0.30 }, speedTransportWinterMult = { 0.25, 0.50 }, workloadWalk = { 25000, 50000 } },
          isOnlyText = true },
        { id = "wpo_keystone_master_armorer", type = "peace", rank = 4, template = "rank4", cost = 2, levelList = { 55 },
          craftItemDurability = { weapon = 0.40, armor = 0.40, motor_transport = 0.40, gasmask_tag = 0.40 },
          findItemQuantity = { ammo_loot_tag = 0.35, fuel_tag = 0.25 }, isOnlyText = true },
        { id = "wpo_demolitions_sapper", type = "battle", rank = 2, template = "rank2", cost = 1, levelList = { 34, 62, 92 },
          need = { { "weapon", "tagList", "explosive_tag" } },
          effectWeapon = { damageMult = { 0.15, 0.30, 0.45 }, pushbackForce = { 0, 1, 1 } },
          effect = { protectionExplosive = { 0.15, 0.30, 0.45 }, protectionFire = { 0.10, 0.20, 0.30 } }, isOnlyText = true },
        { id = "wpo_suppressive_volley", type = "battle", rank = 3, template = "rank3", cost = 1, levelList = { 78, 114 },
          need = { { "weapon", "tagList", "wpo_volley_tag" } },
          effectWeapon = { damageNotCritMult = { 0.20, 0.40 }, ammoMult = { -0.15, -0.25 } }, isOnlyText = true },
        { id = "wpo_silent_stalker", type = "battle", rank = 2, template = "rank2", cost = 1, levelList = { 28, 56, 86 },
          need = { { "weapon", "tagList", "crossbow_tag" } },
          effectWeapon = { chanceCrit = { 0.08, 0.16, 0.24 }, damageCritMult = { 0.25, 0.50, 0.75 } },
          effect = { moveAlarmLevelMult = { -0.08, -0.16, -0.25 } }, isOnlyText = true },
        { id = "wpo_shock_trooper", type = "battle", rank = 2, template = "rank2", cost = 1, levelList = { 24, 52, 82 },
          need = { { "weapon", "tagList", "melee_tag" } },
          effectWeapon = { damageMult = { 0.10, 0.20, 0.30 }, damageArmorMult = { 0.20, 0.35, 0.50 }, pushbackForce = { 1, 1, 2 } },
          battlePerkId = { "wpo_bp_shock_trooper1", "wpo_bp_shock_trooper2", "wpo_bp_shock_trooper3" }, isOnlyText = true },
        { id = "wpo_juggernaut_plating", type = "peace", rank = 3, template = "rank3", cost = 1, levelList = { 66, 98, 128 },
          effect = { armorMult = { 0.10, 0.20, 0.30 }, selfDamageArmorMult = { -0.10, -0.20, -0.30 } }, isOnlyText = true },
        { id = "wpo_pack_leader", type = "battle", rank = 3, template = "rank3", cost = 1, levelList = { 74, 118 },
          battlePerkId = { "wpo_bp_pack_leader1", "wpo_bp_pack_leader2" }, isOnlyText = true },
        { id = "wpo_apex_hunter", type = "peace", rank = 3, template = "rank3", cost = 1, levelList = { 70, 106, 134 },
          effect = { damageBigCreature = { 0.15, 0.30, 0.45 }, protectionBigCreature = { 0.10, 0.20, 0.30 }, damageBiomutant = { 0.15, 0.30, 0.45 }, protectionBiomutant = { 0.10, 0.20, 0.30 } }, isOnlyText = true },
        { id = "wpo_second_wind", type = "peace", rank = 3, template = "rank3", cost = 1, levelList = { 84, 124 },
          battlePerkId = { "wpo_bp_second_wind1", "wpo_bp_second_wind2" }, isOnlyText = true },
        { id = "wpo_night_polar_ranger", type = "peace", rank = 2, template = "rank2", cost = 1, levelList = { 30, 60, 94 },
          effect = { heroLight = { 0.25, 0.45, 0.70 }, speedTransportWinterMult = { 0.15, 0.30, 0.50 }, protectionIcehead = { 0.08, 0.16, 0.25 } }, isOnlyText = true },
        { id = "wpo_assembly_line", type = "peace", rank = 2, template = "rank2", cost = 1, levelList = { 36, 72, 108 },
          effect = { craftDuration = { 0.25, 0.50, 0.75 } },
          campRecipeDuration = { all = { -0.08, -0.16, -0.24 }, furnace_tag = { -0.10, -0.20, -0.30 }, distillery_tag = { -0.10, -0.20, -0.30 }, laboratory_tag = { -0.10, -0.20, -0.30 }, tannery_tag = { -0.10, -0.20, -0.30 } }, isOnlyText = true },
        { id = "wpo_fuel_alchemist", type = "peace", rank = 3, template = "rank3", cost = 1, levelList = { 88, 126 },
          findItemQuantity = { fuel_tag = { 0.20, 0.40 } }, craftItemQuantity = { fuel_tag = { 0.20, 0.40 } },
          craftItemDurability = { motor_transport = { 0.20, 0.40 } }, isOnlyText = true },
        { id = "wpo_master_botanist", type = "peace", rank = 2, template = "rank2", cost = 1, levelList = { 32, 68, 110 },
          craftItemQuantity = { vegetable_tag = { 0.25, 0.50, 0.75 }, perk_alcohol_tag = { 0.15, 0.30, 0.45 } },
          findItemQuantity = { herb_tag = { 0.30, 0.60, 1.00 } }, isOnlyText = true },
    }
end

local function buildBattlePerkEntries()
    return {
        { id = "wpo_bp_entrenched1", name = "<strings.perkTable.wpo_fortified_stance.name>", text = "<strings.perkTable.wpo_fortified_stance.text>",
          need = { { "unit", "countRoundStay", 1, ">=" } }, effect = { selfDamageMult = -0.12, attackChance = 0.08 } },
        { id = "wpo_bp_entrenched2", name = "<strings.perkTable.wpo_fortified_stance.name>", text = "<strings.perkTable.wpo_fortified_stance.text>",
          need = { { "unit", "countRoundStay", 1, ">=" } }, effect = { selfDamageMult = -0.20, attackChance = 0.14 } },
        { id = "wpo_bp_entrenched3", name = "<strings.perkTable.wpo_fortified_stance.name>", text = "<strings.perkTable.wpo_fortified_stance.text>",
          need = { { "unit", "countRoundStay", 1, ">=" } }, effect = { selfDamageMult = -0.28, attackChance = 0.20 } },
        { id = "wpo_bp_berserk1", name = "<strings.perkTable.wpo_berserk_fury.name>", text = "<strings.perkTable.wpo_berserk_fury.text>",
          isMultHpLast = true, need = { { "unit", { "statistics", "countAttackMe" }, 0, ">" } }, effect = { damageMult = { 0, 0.35 }, vampirism = 0.05 } },
        { id = "wpo_bp_berserk2", name = "<strings.perkTable.wpo_berserk_fury.name>", text = "<strings.perkTable.wpo_berserk_fury.text>",
          isMultHpLast = true, need = { { "unit", { "statistics", "countAttackMe" }, 0, ">" } }, effect = { damageMult = { 0, 0.55 }, vampirism = 0.10 } },
        { id = "wpo_bp_berserk3", name = "<strings.perkTable.wpo_berserk_fury.name>", text = "<strings.perkTable.wpo_berserk_fury.text>",
          isMultHpLast = true, need = { { "unit", { "statistics", "countAttackMe" }, 0, ">" } }, effect = { damageMult = { 0, 0.75 }, vampirism = 0.15 } },
        { id = "wpo_bp_rig1", name = "<strings.perkTable.wpo_keystone_tactical_rig.name>", text = "<strings.perkTable.wpo_keystone_tactical_rig.text>",
          need = { { "needAllies", "all", 0, ">" } }, effect = { damageMult = 0.15 } },
        { id = "wpo_bp_rig2", name = "<strings.perkTable.wpo_keystone_tactical_rig.name>", text = "<strings.perkTable.wpo_keystone_tactical_rig.text>",
          need = { { "needAllies", "all", 0, ">" } }, effect = { damageMult = 0.30 } },
        { id = "wpo_bp_regen1", name = "<strings.perkTable.wpo_keystone_bio_shield.name>", text = "<strings.perkTable.wpo_keystone_bio_shield.text>",
          healing = 15 },
        { id = "wpo_bp_regen2", name = "<strings.perkTable.wpo_keystone_bio_shield.name>", text = "<strings.perkTable.wpo_keystone_bio_shield.text>",
          healing = 30 },
        { id = "wpo_bp_hazmat", name = "<strings.perkTable.wpo_keystone_field_surgeon.name>", text = "<strings.perkTable.wpo_keystone_field_surgeon.text>",
          resistTable = { bleeding_damage_tag = 0.50, poison_damage_tag = 0.50, acid_damage_tag = 0.50, fire_tag = 0.35 } },
        { id = "wpo_bp_shock_trooper1", name = "<strings.perkTable.wpo_shock_trooper.name>", text = "<strings.perkTable.wpo_shock_trooper.text>",
          resistTable = { melee_tag = 0.10 } },
        { id = "wpo_bp_shock_trooper2", name = "<strings.perkTable.wpo_shock_trooper.name>", text = "<strings.perkTable.wpo_shock_trooper.text>",
          resistTable = { melee_tag = 0.20 } },
        { id = "wpo_bp_shock_trooper3", name = "<strings.perkTable.wpo_shock_trooper.name>", text = "<strings.perkTable.wpo_shock_trooper.text>",
          resistTable = { melee_tag = 0.30 } },
        { id = "wpo_bp_pack_leader1", name = "<strings.perkTable.wpo_pack_leader.name>", text = "<strings.perkTable.wpo_pack_leader.text>",
          need = { { "needAllies", "all", 0, ">" } }, effect = { damageMult = 0.12, dodgeChance = 0.08 } },
        { id = "wpo_bp_pack_leader2", name = "<strings.perkTable.wpo_pack_leader.name>", text = "<strings.perkTable.wpo_pack_leader.text>",
          need = { { "needAllies", "all", 0, ">" } }, effect = { damageMult = 0.24, dodgeChance = 0.16 } },
        { id = "wpo_bp_second_wind1", name = "<strings.perkTable.wpo_second_wind.name>", text = "<strings.perkTable.wpo_second_wind.text>",
          needStatePercent = { { "hp", 0.35, "<=" } }, healing = 25, effect = { dodgeChance = 0.10 } },
        { id = "wpo_bp_second_wind2", name = "<strings.perkTable.wpo_second_wind.name>", text = "<strings.perkTable.wpo_second_wind.text>",
          needStatePercent = { { "hp", 0.35, "<=" } }, healing = 40, effect = { dodgeChance = 0.18 } },
    }
end

local SMG_ID_PATTERNS = {
    "pps", "ppsh", "mp40", "fwl26_smg", "mp5", "mp7", "ump", "p90", "uzi",
    "mac10", "qcw", "k50m", "sn9p", "sr3m", "9a91", "vityaz", "pp19", "kedr",
    "bizon", "kriss",
}

local function hasTag(tagList, tagName)
    if type(tagList) ~= "table" then return false end
    for i = 1, #tagList do
        if tagList[i] == tagName then return true end
    end
    return false
end

local function addTagUnique(tagList, tagName)
    if not hasTag(tagList, tagName) then
        tagList[#tagList + 1] = tagName
    end
end

local function isSmgWeaponId(idStr)
    local low = string.lower(tostring(idStr or ""))
    if low == "" then return false end
    for i = 1, #SMG_ID_PATTERNS do
        if string.find(low, SMG_ID_PATTERNS[i], 1, true) then
            return true
        end
    end
    return false
end

local function buildLocalizationMaps()
    local en, vi, ru = {}, {}, {}
    for i = 1, #Data.NODES do
        local nd = Data.NODES[i]
        if nd.isCustom then
            local kName = "perkTable." .. nd.id .. ".name"
            local kText = "perkTable." .. nd.id .. ".text"
            en[kName] = nd.name.en
            vi[kName] = nd.name.vi
            ru[kName] = nd.name.en
            local enDesc = table.concat(nd.summary.en, " / ")
            local viDesc = table.concat(nd.summary.vi, " / ")
            en[kText] = enDesc
            vi[kText] = viDesc
            ru[kText] = enDesc
        end
    end
    en["perkNeedLevel"] = "Perks will be available at level 2"
    vi["perkNeedLevel"] = "Kỹ năng sẽ mở khóa từ cấp 2"
    ru["perkNeedLevel"] = "Перки станут доступны на 2 уровне"
    return { en = en, ru_v2 = ru }, vi
end

local function appendUniqueEntries(listTbl, entries)
    local seen = {}
    for i = 1, #listTbl do
        local e = listTbl[i]
        if type(e) == "table" and type(e.id) == "string" then
            seen[e.id] = i
        end
    end
    for i = 1, #entries do
        local e = entries[i]
        if not seen[e.id] then
            listTbl[#listTbl + 1] = e
            seen[e.id] = #listTbl
        end
    end
end

local function extendLevelList(tbl)
    if #tbl >= Data.MAX_LEVEL then return tbl end
    local start = #tbl + 1
    if start < 101 then start = 101 end
    local prevRow = tbl[start - 1]
    local prevExp = (type(prevRow) == "table" and type(prevRow.exp) == "number") and prevRow.exp or 7829044
    for lv = start, Data.MAX_LEVEL do
        local step = 620000 + (lv - 101) * 10000
        prevExp = prevExp + step
        tbl[lv] = { exp = prevExp }
    end
    return tbl
end

local function extendPrestigeColors(cfg)
    local list = cfg.levelColor
    if type(list) ~= "table" then return cfg end
    for i = 1, #list do
        local item = list[i]
        if type(item) == "table" and item.level == 101 then return cfg end
    end
    list[#list + 1] = { level = 101, color = { 0.85, 0.72, 1.0 } }
    return cfg
end

function Data.registerAll(ModAPI)
    if type(ModAPI) ~= "table" then return end

    if type(ModAPI.registerAssets) == "function" then
        ModAPI.registerAssets(Data.MOD_ID, Data.ASSET_MAP)
    end
    local locMaps, viMap = buildLocalizationMaps()
    if type(ModAPI.addLocalization) == "function" then
        ModAPI.addLocalization(locMaps)
    end
    if type(ModAPI.hasMod) == "function" and ModAPI.hasMod("vietnamese_translation") and type(ModAPI.addStrings) == "function" then
        ModAPI.addStrings("vi_v2", viMap)
    end

    ModAPI.onModule("lib.level.obj_list.level_list", function(tbl)
        if type(tbl) ~= "table" then return tbl end
        extendLevelList(tbl)
        return tbl
    end)

    ModAPI.onModule("lib.config.game_config", function(cfg)
        if type(cfg) ~= "table" then return cfg end
        extendPrestigeColors(cfg)
        return cfg
    end)

    ModAPI.onModule("lib.perk.obj_list.perk_template_list", function(tbl)
        if type(tbl) ~= "table" then return tbl end
        appendUniqueEntries(tbl, {
            {
                id = "rank4",
                rank = 4,
                imageFile = "wpo_medal_keystone",
                miniImageFile = "wpo_medal_keystone1",
                borderImageList = { "wpo_border_keystone1", "wpo_border_keystone2" },
                flagColor = { 0.42, 0.08, 0.12 },
                flagTexture = "cloth_red",
                perkColor = { 1.0, 0.78, 0.68 },
            },
        })
        return tbl
    end)

    ModAPI.onModule("lib.battle.obj_list.weapon_human_list", function(tbl)
        if type(tbl) ~= "table" then return tbl end
        for i = 1, #tbl do
            local w = tbl[i]
            if type(w) == "table" and type(w.id) == "string" then
                if type(w.tagList) ~= "table" then w.tagList = {} end
                if isSmgWeaponId(w.id) then
                    addTagUnique(w.tagList, "submachine_gun_tag")
                end
                if hasTag(w.tagList, "machine_gun_tag") or hasTag(w.tagList, "submachine_gun_tag") then
                    addTagUnique(w.tagList, "wpo_volley_tag")
                end
                if hasTag(w.tagList, "submachine_gun_tag") or hasTag(w.tagList, "shotgun_tag") or hasTag(w.tagList, "pistol_tag") then
                    addTagUnique(w.tagList, "wpo_cqb_tag")
                end
                if hasTag(w.tagList, "rifle_tag") or hasTag(w.tagList, "crossbow_tag") then
                    addTagUnique(w.tagList, "wpo_precision_tag")
                end
            end
        end
        return tbl
    end)

    ModAPI.onModule("lib.battle.obj_list.perk_list", function(tbl)
        if type(tbl) ~= "table" then return tbl end
        appendUniqueEntries(tbl, buildBattlePerkEntries())
        return tbl
    end)

    ModAPI.onModule("lib.perk.obj_list.perk_list", function(tbl)
        if type(tbl) ~= "table" then return tbl end
        for i = 1, #tbl do
            local p = tbl[i]
            local patch = (type(p) == "table" and type(p.id) == "string") and VANILLA_PATCHES[p.id] or nil
            if patch then
                for k, v in pairs(patch) do
                    p[k] = v
                end
            end
            local n = type(p)=="table" and Data.NODE_BY_ID[p.id]
            if n and not n.isCustom then
                p.levelList=n.levelList
                if p.id:match("^hw_perk%d+$") or p.id:match("^ny_perk%d+$") then
                    if type(p.cost)=="string" then
                        local m = _G.main
                        local codec = _G.math2 or (m and m.math2)
                        if codec and type(codec.numToCode2)=="function" then p.cost=codec.numToCode2(1) end
                    else
                        p.cost=1
                    end
                    p.notActionCancel=nil
                end
            end
        end
        appendUniqueEntries(tbl, buildCustomPerkEntries())
        return tbl
    end)

    ModAPI.onModule("lib.config.perk_config", function(cfg)
        if type(cfg) ~= "table" then return cfg end
        cfg.refundPerkList = {}
        if type(cfg.playerPerkList)=="table" then
            local seen={}
            for _,id in ipairs(cfg.playerPerkList) do seen[id]=true end
            for _,n in ipairs(Data.NODES) do
                if not seen[n.id] then cfg.playerPerkList[#cfg.playerPerkList+1]=n.id; seen[n.id]=true end
            end
        end
        return cfg
    end)
end

return Data
