-- Cao Sao Vang & Vietnamese Field Medicine v1.0.0
-- Compatible with Day R Survival 1.920.1.2+ (Windows PC & Android Geiger Offline, ModLoader v4.0, Lua 5.1)
local ModAPI = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

local unpack = table.unpack or unpack
local MOD_ID = "vn_medical_and_rations"
local ALL_ITEMS = { "vn_med_cao_sao_vang", "vn_med_berberin", "vn_med_xuyen_tam_lien", "vn_med_ruou_thuoc", "vn_med_field_kit", "vn_rat_banh_chung", "vn_rat_luong_kho", "vn_rat_tra_da_chanh" }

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

local function isAsiaExpansionActive()
    return type(ModAPI) == "table" and type(ModAPI.hasMod) == "function" and ModAPI.hasMod("asia_world_expansion")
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

local function applyLocalizationPairs(tbl, pairsList)
    if type(tbl) ~= "table" then
        return tbl
    end
    if #tbl > 0 or type(tbl[1]) == "table" then
        local idxByKey = {}
        for i = 1, #tbl do
            local row = tbl[i]
            if type(row) == "table" and type(row[1]) == "string" then
                idxByKey[row[1]] = i
            end
        end
        for _, pair in ipairs(pairsList) do
            local pos = idxByKey[pair[1]]
            if pos then
                tbl[pos][2] = pair[2]
            else
                tbl[#tbl + 1] = { pair[1], pair[2] }
                idxByKey[pair[1]] = #tbl
            end
        end
        return tbl
    end
    local function setDotPath(root, path, val)
        local segs = {}
        for part in string.gmatch(path, "[^%.]+") do
            segs[#segs + 1] = part
        end
        if #segs == 0 then return end
        local cur = root
        for i = 1, #segs - 1 do
            local k = segs[i]
            if type(cur[k]) ~= "table" then
                cur[k] = {}
            end
            cur = cur[k]
        end
        cur[segs[#segs]] = val
    end
    for _, pair in ipairs(pairsList) do
        setDotPath(tbl, pair[1], pair[2])
    end
    return tbl
end

local ASSET_MAP = {
    ["image/items/vn_med_cao_sao_vang.png"] = "mods/vn_medical_and_rations/assets/vn_med_cao_sao_vang.png",
    ["image/items/vn_med_berberin.png"] = "mods/vn_medical_and_rations/assets/vn_med_berberin.png",
    ["image/items/vn_med_xuyen_tam_lien.png"] = "mods/vn_medical_and_rations/assets/vn_med_xuyen_tam_lien.png",
    ["image/items/vn_med_ruou_thuoc.png"] = "mods/vn_medical_and_rations/assets/vn_med_ruou_thuoc.png",
    ["image/items/vn_med_field_kit.png"] = "mods/vn_medical_and_rations/assets/vn_med_field_kit.png",
    ["image/items/vn_rat_banh_chung.png"] = "mods/vn_medical_and_rations/assets/vn_rat_banh_chung.png",
    ["image/items/vn_rat_luong_kho.png"] = "mods/vn_medical_and_rations/assets/vn_rat_luong_kho.png",
    ["image/items/vn_rat_tra_da_chanh.png"] = "mods/vn_medical_and_rations/assets/vn_rat_tra_da_chanh.png",
}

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
end

if not (type(ModAPI) == "table" and type(ModAPI.registerAssets) == "function") then
    installAssetOverlay()
end

local MEDICINE_ENTRIES = {
    {
        id = "vn_med_cao_sao_vang",
        template = "medicine",
        rank = 3,
        weight = 50,
        costAfterDeath = 15,
        comboImageFile = "combo/icon_energy",
        comboImageSize = 0.38,
        comboImageX = -0.43,
        comboImageY = -0.43,
        events = {
            use = {
                name = "<strings.events.use2>",
                isHotBar = true,
                isEatParam = true,
                quantity = -1,
                spendTime = 1,
                character = { hp = 15, energy = 35, radiation = -10 },
            },
        },
    },
    {
        id = "vn_med_berberin",
        template = "medicine",
        rank = 2,
        weight = 80,
        costAfterDeath = 12,
        comboImageFile = "combo/hp",
        comboImageSize = 0.38,
        comboImageX = -0.43,
        comboImageY = -0.43,
        events = {
            use = {
                name = "<strings.events.use2>",
                isHotBar = true,
                isEatParam = true,
                quantity = -1,
                spendTime = 1,
                character = { hp = 12, radiation = -15 },
            },
        },
    },
    {
        id = "vn_med_xuyen_tam_lien",
        template = "medicine",
        rank = 3,
        weight = 90,
        costAfterDeath = 18,
        comboImageFile = "combo/hp",
        comboImageSize = 0.38,
        comboImageX = -0.43,
        comboImageY = -0.43,
        events = {
            use = {
                name = "<strings.events.use2>",
                isHotBar = true,
                isEatParam = true,
                quantity = -1,
                spendTime = 1,
                character = { hp = 25, radiation = -20 },
            },
        },
    },
    {
        id = "vn_med_ruou_thuoc",
        template = "medicine",
        rank = 3,
        weight = 380,
        costAfterDeath = 25,
        comboImageFile = "combo/icon_rad",
        comboImageSize = 0.38,
        comboImageX = -0.43,
        comboImageY = -0.43,
        events = {
            use = {
                name = "<strings.events.use2>",
                isHotBar = true,
                isEatParam = true,
                quantity = -1,
                spendTime = 1,
                character = { hp = 32, energy = 25, radiation = -30 },
            },
        },
    },
    {
        id = "vn_med_field_kit",
        template = "medicine",
        rank = 4,
        weight = 450,
        costAfterDeath = 40,
        comboImageFile = "combo/hp",
        comboImageSize = 0.38,
        comboImageX = -0.43,
        comboImageY = -0.43,
        events = {
            use = {
                name = "<strings.events.use2>",
                isHotBar = true,
                isEatParam = true,
                quantity = -1,
                spendTime = 1,
                character = { hp = 70, energy = 15, radiation = -25 },
            },
        },
    },
}

local FOOD_ENTRIES = {
    {
        id = "vn_rat_banh_chung",
        template = "imperishable",
        rank = 3,
        weight = 650,
        costAfterDeath = 15,
        comboImageFile = "combo/food",
        comboImageSize = 0.38,
        comboImageX = -0.43,
        comboImageY = -0.43,
        events = { eat = { isHotBar = true, quantity = -1, sound = "food", character = { food = 85, energy = 15, hp = 8 } } },
    },
    {
        id = "vn_rat_luong_kho",
        template = "imperishable",
        rank = 3,
        weight = 220,
        costAfterDeath = 14,
        comboImageFile = "combo/food",
        comboImageSize = 0.38,
        comboImageX = -0.43,
        comboImageY = -0.43,
        events = { eat = { isHotBar = true, quantity = -1, sound = "food", character = { food = 55, energy = 20 } } },
    },
}

local DRINK_ENTRIES = {
    {
        id = "vn_rat_tra_da_chanh",
        template = "drink",
        rank = 2,
        weight = 320,
        costAfterDeath = 10,
        comboImageFile = "combo/water",
        comboImageSize = 0.38,
        comboImageX = -0.43,
        comboImageY = -0.43,
        events = {
            eat = {
                isHotBar = true,
                isEatParam = true,
                quantity = -1,
                sound = "drink",
                character = { water = 55, energy = 15, radiation = -10 },
            },
        },
    },
}

local RECIPE_ENTRIES = {
    {
        id = "vn_med_cao_sao_vang",
        tagList = { "medicine", "laboratory_tag" },
        craft = {
            name = "<strings.events.make>",
            exp = 8,
            spendTime = 25,
            sound = "chemistry",
            give = {
                { "vn_med_cao_sao_vang", 1, 0 },
            },
            need = {
                { "dandelion", 3, true },
                { "fat", 20, true },
                { "alcohol", 20, true },
                { "x_can", 1, true },
                { "fire", 1, true },
            },
        },
    },
    {
        id = "vn_med_berberin",
        tagList = { "medicine", "laboratory_tag" },
        craft = {
            name = "<strings.events.make>",
            exp = 6,
            spendTime = 25,
            sound = "chemistry",
            give = {
                { "vn_med_berberin", 1, 0 },
            },
            need = {
                { "fleawort", 4, true },
                { "activated_carbon", 2, true },
                { "bottled_water", 1, true },
                { "fire", 1, true },
            },
        },
    },
    {
        id = "vn_med_xuyen_tam_lien",
        tagList = { "medicine", "laboratory_tag" },
        craft = {
            name = "<strings.events.make>",
            exp = 12,
            spendTime = 25,
            sound = "chemistry",
            give = {
                { "vn_med_xuyen_tam_lien", 1, 0 },
            },
            need = {
                { "fleawort", 5, true },
                { "teethgrass", 3, true },
                { "alcohol", 40, true },
                { "sugar", 2, true },
            },
        },
    },
    {
        id = "vn_med_ruou_thuoc",
        tagList = { "medicine", "laboratory_tag" },
        craft = {
            name = "<strings.events.make>",
            exp = 20,
            spendTime = 25,
            sound = "chemistry",
            give = {
                { "vn_med_ruou_thuoc", 1, 0 },
            },
            need = {
                { "vodka", 1, true },
                { "teethgrass", 4, true },
                { "fleawort", 4, true },
                { "honey", 2, true },
            },
        },
    },
    {
        id = "vn_med_field_kit",
        tagList = { "medicine", "laboratory_tag" },
        craft = {
            name = "<strings.events.make>",
            exp = 32,
            spendTime = 25,
            sound = "clotch",
            give = {
                { "vn_med_field_kit", 1, 0 },
            },
            need = {
                { "bint", 3, true },
                { "medicine1", 1, true },
                { "alcohol", 80, true },
                { "trapie", 2, true },
            },
        },
    },
    {
        id = "vn_rat_banh_chung",
        tagList = { "medicine", "food" },
        craft = {
            name = "<strings.events.cook>",
            exp = 14,
            spendTime = 20,
            sound = "cookery",
            give = {
                { "vn_rat_banh_chung", 1, 0 },
            },
            need = {
                { "rice", 4, true },
                { "stewed_meat", 1, true },
                { "salt", 1, true },
                { "bottled_water", 1, true },
                { "fire", 1, true },
            },
        },
    },
    {
        id = "vn_rat_luong_kho",
        tagList = { "medicine", "food" },
        craft = {
            name = "<strings.events.cook>",
            exp = 10,
            spendTime = 20,
            sound = "cookery",
            give = {
                { "vn_rat_luong_kho", 1, 0 },
            },
            need = {
                { "flour", 3, true },
                { "sugar", 2, true },
                { "fat", 25, true },
                { "salt", 1, true },
                { "fire", 1, true },
            },
        },
    },
    {
        id = "vn_rat_tra_da_chanh",
        tagList = { "medicine", "food" },
        craft = {
            name = "<strings.events.boil3>",
            exp = 5,
            spendTime = 12,
            sound = "cookery",
            give = {
                { "vn_rat_tra_da_chanh", 1, 0 },
            },
            need = {
                { "bottled_water", 1, true },
                { "dandelion", 2, true },
                { "sugar", 1, true },
                { "fire", 1, true },
            },
        },
    },
}

local LAB_UNLOCKS = {
    { id = "vn_med_cao_sao_vang", benchLevel = 1, duration = 180 },
    { id = "vn_med_berberin", benchLevel = 1, duration = 150 },
    { id = "vn_med_xuyen_tam_lien", benchLevel = 2, duration = 240 },
    { id = "vn_med_ruou_thuoc", benchLevel = 3, duration = 360 },
    { id = "vn_med_field_kit", benchLevel = 4, duration = 480 },
}

local KITCHEN_UNLOCKS = {
    { id = "vn_rat_banh_chung", benchLevel = 2 },
    { id = "vn_rat_luong_kho", benchLevel = 1 },
    { id = "vn_rat_tra_da_chanh", benchLevel = 1 },
}

local TRADER_BUY_ENTRIES = {
    {
        id = "vn_med_cao_sao_vang",
        quantity = 12,
        itemWorth = 140,
        reputationLevel = 1,
        traderBuyMult = 2,
    },
    {
        id = "vn_med_berberin",
        quantity = 15,
        itemWorth = 110,
        reputationLevel = 1,
        traderBuyMult = 2,
    },
    {
        id = "vn_med_xuyen_tam_lien",
        quantity = 10,
        itemWorth = 190,
        reputationLevel = 1,
        traderBuyMult = 2,
    },
    {
        id = "vn_med_ruou_thuoc",
        quantity = 8,
        itemWorth = 280,
        reputationLevel = 2,
        traderBuyMult = 2,
    },
    {
        id = "vn_med_field_kit",
        quantity = 5,
        itemWorth = 520,
        reputationLevel = 3,
        traderBuyMult = 2,
    },
    {
        id = "vn_rat_banh_chung",
        quantity = 10,
        itemWorth = 165,
        reputationLevel = 1,
        traderBuyMult = 2,
    },
    {
        id = "vn_rat_luong_kho",
        quantity = 18,
        itemWorth = 120,
        reputationLevel = 1,
        traderBuyMult = 2,
    },
    {
        id = "vn_rat_tra_da_chanh",
        quantity = 20,
        itemWorth = 75,
        reputationLevel = 1,
        traderBuyMult = 2,
    },
}

local BUYER_SELL_ENTRIES = {
    { id = "vn_med_cao_sao_vang", itemWorth = 140, buyerSellMult = 1 },
    { id = "vn_med_berberin", itemWorth = 110, buyerSellMult = 1 },
    { id = "vn_med_xuyen_tam_lien", itemWorth = 190, buyerSellMult = 1 },
    { id = "vn_med_ruou_thuoc", itemWorth = 280, buyerSellMult = 1 },
    { id = "vn_med_field_kit", itemWorth = 520, buyerSellMult = 1 },
    { id = "vn_rat_banh_chung", itemWorth = 165, buyerSellMult = 1 },
    { id = "vn_rat_luong_kho", itemWorth = 120, buyerSellMult = 1 },
    { id = "vn_rat_tra_da_chanh", itemWorth = 75, buyerSellMult = 1 },
}

local SHOP_ENTRIES = {
    {
        id = "vn_med_cao_sao_vang",
        itemList = {
            { "vn_med_cao_sao_vang", 5 },
        },
        nameId = { "vn_med_cao_sao_vang", "name" },
        textId = { "vn_med_cao_sao_vang", "description" },
        needCaps = 45,
    },
    {
        id = "vn_med_berberin",
        itemList = {
            { "vn_med_berberin", 5 },
        },
        nameId = { "vn_med_berberin", "name" },
        textId = { "vn_med_berberin", "description" },
        needCaps = 35,
    },
    {
        id = "vn_med_xuyen_tam_lien",
        itemList = {
            { "vn_med_xuyen_tam_lien", 4 },
        },
        nameId = { "vn_med_xuyen_tam_lien", "name" },
        textId = { "vn_med_xuyen_tam_lien", "description" },
        needCaps = 60,
    },
    {
        id = "vn_med_ruou_thuoc",
        itemList = {
            { "vn_med_ruou_thuoc", 3 },
        },
        nameId = { "vn_med_ruou_thuoc", "name" },
        textId = { "vn_med_ruou_thuoc", "description" },
        needCaps = 85,
    },
    {
        id = "vn_med_field_kit",
        itemList = {
            { "vn_med_field_kit", 2 },
        },
        nameId = { "vn_med_field_kit", "name" },
        textId = { "vn_med_field_kit", "description" },
        needCaps = 140,
    },
    {
        id = "vn_rat_banh_chung",
        itemList = {
            { "vn_rat_banh_chung", 4 },
        },
        nameId = { "vn_rat_banh_chung", "name" },
        textId = { "vn_rat_banh_chung", "description" },
        needCaps = 55,
    },
    {
        id = "vn_rat_luong_kho",
        itemList = {
            { "vn_rat_luong_kho", 6 },
        },
        nameId = { "vn_rat_luong_kho", "name" },
        textId = { "vn_rat_luong_kho", "description" },
        needCaps = 40,
    },
    {
        id = "vn_rat_tra_da_chanh",
        itemList = {
            { "vn_rat_tra_da_chanh", 6 },
        },
        nameId = { "vn_rat_tra_da_chanh", "name" },
        textId = { "vn_rat_tra_da_chanh", "description" },
        needCaps = 30,
    },
}

local SHOP_WEIGHTS = {
    vn_med_cao_sao_vang = 90,
    vn_med_berberin = 91,
    vn_med_xuyen_tam_lien = 92,
    vn_med_ruou_thuoc = 93,
    vn_med_field_kit = 94,
    vn_rat_banh_chung = 95,
    vn_rat_luong_kho = 96,
    vn_rat_tra_da_chanh = 97,
}

local ITEMS_LOC = {
    {
        id = "vn_med_cao_sao_vang",
        en_name = "Golden Star Balm (Cao Sao Vang)",
        en_desc = "Iconic red Vietnamese tin of aromatic menthol-camphor balm, widely treasured from Hanoi to Soviet pharmacies. Restores 15 HP, +35 Energy, and eases -10 Radiation.",
        vi_name = "Cao Sao Vàng",
        vi_desc = "Hộp thiếc đỏ huyền thoại sản xuất tại Việt Nam, nổi tiếng khắp Liên Xô cũ. Hồi 15 Máu, +35 Thể lực và giảm -10 Phóng xạ.",
        ru_name = "Бальзам «Золотая звезда»",
        ru_desc = "Легендарная красная вьетнамская звёздочка, знакомая каждой советской аптеке. Восстанавливает +15 ОЗ, +35 энергии и снижает радиацию на 10.",
    },
    {
        id = "vn_med_berberin",
        en_name = "Berberin Herbal Tablets",
        en_desc = "Concentrated yellow bitterroot tablets in amber glass. Settles wasteland stomach cramps while recovering +12 HP and clearing -15 Radiation.",
        vi_name = "Viên Uống Berberin",
        vi_desc = "Lọ thủy tinh nâu chứa viên thảo dược vàng đặc trị đường ruột vùng hậu tận thế. Hồi +12 Máu và giảm -15 Phóng xạ.",
        ru_name = "Таблетки Берберин",
        ru_desc = "Тёмный флакон горьких растительных таблеток от отравлений и недомогания. Даёт +12 ОЗ и -15 радиации.",
    },
    {
        id = "vn_med_xuyen_tam_lien",
        en_name = "Xuyen Tam Lien Extract",
        en_desc = "Field blister pack of deep-green Andrographis fever capsules issued across Vietnam. Restores +25 HP and purges -20 Radiation.",
        vi_name = "Viên Nang Xuyên Tâm Liên",
        vi_desc = "Vỉ thuốc thảo dược xanh thẫm kháng viêm và giải nhiệt nổi tiếng thời kỳ khó khăn. Hồi +25 Máu và giải -20 Phóng xạ.",
        ru_name = "Капсулы Сюен Там Лиен",
        ru_desc = "Блистер зелёных фитокапсул андрографиса против жара и инфекций. Восстанавливает +25 ОЗ и снимает -20 радиации.",
    },
    {
        id = "vn_med_ruou_thuoc",
        en_name = "Herbal Ginseng Spirits (Ruou Thuoc)",
        en_desc = "Amber glass apothecary bottle steeped with mountain ginseng root and forest herbs. Recovers +32 HP, +25 Energy, and flushes -30 Radiation.",
        vi_name = "Rượu Thuốc Sâm Núi",
        vi_desc = "Chai rượu ngâm nhân sâm và thảo mộc rừng sâu gia truyền. Bồi bổ +32 Máu, +25 Thể lực và tẩy -30 Phóng xạ.",
        ru_name = "Женьшеневая настойка Жыоу Тхуок",
        ru_desc = "Аптечная бутылка спиртового настоя горного женьшеня и трав. Даёт +32 ОЗ, +25 энергии и -30 радиации.",
    },
    {
        id = "vn_med_field_kit",
        en_name = "Truong Son Jungle Trauma Kit",
        en_desc = "Rugged olive-canvas medical pouch packed with sterile dressings, herbal balm, and field vials. Restores +70 HP, +15 Energy, and -25 Radiation.",
        vi_name = "Túi Quân Y Trường Sơn",
        vi_desc = "Túi cứu thương vải bạt dã chiến đầy đủ băng gạc, cao xoa và thuốc sát trùng. Hồi +70 Máu, +15 Thể lực và -25 Phóng xạ.",
        ru_name = "Полевой медкомплект Чыонгшон",
        ru_desc = "Прочный брезентовый подсумок со стерильными бинтами и травяными препаратами. Восстанавливает +70 ОЗ, +15 энергии и -25 радиации.",
    },
    {
        id = "vn_rat_banh_chung",
        en_name = "Banh Chung (Sticky Rice Cake)",
        en_desc = "Tightly bound square glutinous rice cake stuffed with mung bean and savory pork inside boiled dong leaves. Restores +85 Food, +15 Energy, and +8 HP.",
        vi_name = "Bánh Chưng",
        vi_desc = "Bánh chưng vuông gói lá dong xanh nhân đậu xanh thịt mỡ đậm đà, no lâu bền sức. Hồi +85 Thức ăn, +15 Thể lực và +8 Máu.",
        ru_name = "Баньтьынг (рисовый пирог)",
        ru_desc = "Плотно завёрнутый в листья квадратный пирог из клейкого риса с бобами и свининой. Восстанавливает +85 сытости, +15 энергии и +8 ОЗ.",
    },
    {
        id = "vn_rat_luong_kho",
        en_name = "Hai Chau Military Ration Bar",
        en_desc = "Vacuum-sealed olive foil bar of dense roasted cereal, peanut oil, and glucose biscuit. Imperishable emergency fuel restoring +55 Food and +20 Energy.",
        vi_name = "Lương Khô Hải Châu",
        vi_desc = "Phong lương khô bọc bạc quân đội siêu đặc, giữ nguyên dưỡng chất qua nhiều năm. Hồi +55 Thức ăn và +20 Thể lực.",
        ru_name = "Армейский паёк Лыонг Кхо",
        ru_desc = "Герметичный фольгированный брикет высококалорийного армейского печенья. Не портится и даёт +55 сытости и +20 энергии.",
    },
    {
        id = "vn_rat_tra_da_chanh",
        en_name = "Saigon Iced Lime Tea",
        en_desc = "Stoppered apothecary flask of chilled amber jasmine tea infused with fresh lime slices. Quenches +55 Water, boosts +15 Energy, and trims -10 Radiation.",
        vi_name = "Trà Đá Chanh Đường",
        vi_desc = "Chai trà chanh giải nhiệt đường phố miền Nam mát lạnh thanh lọc. Bù +55 Nước, +15 Thể lực và giảm -10 Phóng xạ.",
        ru_name = "Сайгонский холодный чай с лаймом",
        ru_desc = "Охлаждённый травяной чай с дольками лайма в стеклянной фляге. Утоляет +55 жажды, бодрит (+15 энергии) и выводит -10 радиации.",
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

ModAPI.onModule("lib.items.obj_list.medicine", function(list)
    local out, n = appendUniqueById(list, MEDICINE_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " Vietnamese medicine(s)")
    return out
end)

ModAPI.onModule("lib.items.obj_list.food", function(list)
    local out, n = appendUniqueById(list, FOOD_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " Vietnamese ration food(s)")
    return out
end)

ModAPI.onModule("lib.items.obj_list.drink", function(list)
    local out, n = appendUniqueById(list, DRINK_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " Vietnamese drink(s)")
    return out
end)

ModAPI.onModule("lib.recipe.obj_list.recipe_list", function(list)
    local out, n = appendUniqueById(list, RECIPE_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " medical/ration recipe(s)")
    return out
end)

ModAPI.onModule("lib.camp.obj_list.camp_bench_list", function(list)
    if type(list) ~= "table" then return list end
    for _, bench in ipairs(list) do
        if type(bench) == "table" and type(bench.recipeList) == "table" then
            if bench.id == "laboratory_bench" then
                appendUniqueById(bench.recipeList, LAB_UNLOCKS)
            elseif bench.id == "kitchen_bench" then
                appendUniqueById(bench.recipeList, KITCHEN_UNLOCKS)
            end
        end
    end
    return list
end)

ModAPI.onModule("lib.base_npc.obj_list.product_buy_list", function(list)
    local out = appendUniqueById(list, TRADER_BUY_ENTRIES)
    return out
end)

ModAPI.onModule("lib.base_npc.obj_list.product_sell_list", function(list)
    local out = appendUniqueById(list, BUYER_SELL_ENTRIES)
    return out
end)

ModAPI.onModule("lib.shop.obj_list.shop_list", function(list)
    local out = appendUniqueById(list, SHOP_ENTRIES)
    return out
end)

ModAPI.onModule("lib.config.shop_config", function(cfg)
    if type(cfg) ~= "table" then return cfg end
    if type(cfg.cardTemplatesForObject) == "table" then
        for _, id in ipairs(ALL_ITEMS) do
            if cfg.cardTemplatesForObject[id] == nil then
                cfg.cardTemplatesForObject[id] = { cardId = "ui_shop_small_card" }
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
        for _, catName in ipairs({ "survival", "survival2" }) do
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
                for _, id in ipairs(ALL_ITEMS) do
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

-- Permanent Soviet-import Golden Star Balm (Cao Sao Vang) scavenge drops across vanilla pharmacies/clinics/hospitals
ModAPI.onModule("lib.loot.obj_list.miniloc_loot_list", function(list)
    if type(list) ~= "table" then return list end
    local injected = 0
    for _, entry in ipairs(list) do
        if type(entry) == "table" and type(entry.id) == "string" and type(entry.itemList) == "table" then
            local lid = entry.id
            local dropChance = nil
            if lid == "pharmacy" or lid == "pharmacy_lock" then
                dropChance = 0.14
            elseif string.sub(lid, 1, 6) == "clinic" or string.sub(lid, 1, 8) == "hospital" then
                dropChance = 0.18
            end
            if dropChance then
                local seen = false
                for _, slot in ipairs(entry.itemList) do
                    if type(slot) == "table" then
                        for _, drop in ipairs(slot) do
                            if type(drop) == "table" and drop.id == "vn_med_cao_sao_vang" then
                                seen = true
                            end
                        end
                    end
                end
                if not seen then
                    local dropSpec = { id = "vn_med_cao_sao_vang", chance = dropChance, quantity = { 1, 2 } }
                    if #entry.itemList < 8 then
                        entry.itemList[#entry.itemList + 1] = { dropSpec }
                    else
                        -- Keep standalone miniloc search grids at <= 8 cards by sharing a non-skeleton slot
                        local targetSlot = entry.itemList[math.max(1, #entry.itemList - 1)]
                        if type(targetSlot) == "table" then
                            targetSlot[#targetSlot + 1] = dropSpec
                        else
                            entry.itemList[#entry.itemList + 1] = { dropSpec }
                        end
                    end
                    injected = injected + 1
                end
            end
        end
    end
    ModAPI.log(MOD_ID .. ": injected Soviet-import vn_med_cao_sao_vang into " .. injected .. " pharmacy/hospital loot table(s)")
    return list
end)

-- Standalone mode: stock Irkutsk eastern trader with all Vietnamese consumables; defer when asia_world_expansion handles VN bases
ModAPI.onModule("lib.base_npc.obj_list.trader_list", function(list)
    if type(list) ~= "table" then return list end
    if isAsiaExpansionActive() then
        ModAPI.log(MOD_ID .. ": asia_world_expansion active -> deferring bulk medical crates to Hanoi / Da Nang / Saigon")
        return list
    end
    local stocked = 0
    for _, trader in ipairs(list) do
        if type(trader) == "table" and trader.id == "trader_irkutsk" and type(trader.productList) == "table" then
            local hasId = {}
            for _, pid in ipairs(trader.productList) do hasId[pid] = true end
            local changed = false
            for _, iId in ipairs(ALL_ITEMS) do
                if not hasId[iId] then
                    trader.productList[#trader.productList + 1] = iId
                    hasId[iId] = true
                    changed = true
                end
            end
            if changed then stocked = stocked + 1 end
        end
    end
    ModAPI.log(MOD_ID .. ": standalone mode -> stocked " .. stocked .. " frontier trader(s)")
    return list
end)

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
    end
    syncStringsForLang()
    _G["__" .. MOD_ID .. "_sync_lang"] = syncStringsForLang
end)

ModAPI.log(MOD_ID .. ": initialized " .. #ALL_ITEMS .. " Vietnamese medicine & ration item(s)")
