-- Expanded Crops & Orchards v1.0.0
-- Compatible with Day R Survival 1.920.1.2+ (Windows PC & Android Offline, ModLoader v4.0, Lua 5.1)
local ModAPI = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

local unpack = table.unpack or unpack
local MOD_ID = "expanded_crops"

local GREENHOUSE_DECAY_PER_HOUR = 0.049603174603175 -- 84 in-game days (matches vanilla greenhouse_*_grow)

local CROPS = {
    {
        id = "banana",
        rank = 2,
        weight = 180,
        worth = 35,
        costAfterDeath = 4,
        cookingFoodValue = 20,
        eat = { food = 14, energy = 10, water = 2 },
        combo = "combo/icon_energy",
        tags = { "cooking_tag", "vegetable_tag", "fruit_tag" },
        spice = true,
        decay = 0.29761904761905,
        harvest = { 50, 75 },
        traders = { "trader_rostov", "trader_krasnoyarsk", "trader_novosibirsk" },
        en_name = "Banana",
        en_desc = "Sweet, energy-dense tropical fruit grown inside a heated greenhouse. Restores +14 Food, +10 Energy, and +2 Water.",
        vi_name = "Chuối",
        vi_desc = "Trái cây nhiệt đới giàu năng lượng được trồng trong nhà kính. Hồi +14 Thức ăn, +10 Thể lực và +2 Nước.",
        ru_name = "Банан",
        ru_desc = "Сладкий питательный плод, выращенный в отапливаемой теплице. Восстанавливает +14 сытости, +10 энергии и +2 воды.",
    },
    {
        id = "papaya",
        rank = 2,
        weight = 450,
        worth = 50,
        costAfterDeath = 5,
        cookingFoodValue = 30,
        eat = { food = 20, water = 12, hp = 3 },
        combo = "combo/food",
        tags = { "cooking_tag", "vegetable_tag", "fruit_tag" },
        spice = true,
        decay = 0.29761904761905,
        harvest = { 25, 45 },
        traders = { "trader_rostov", "trader_krasnoyarsk", "trader_chelyabinsk" },
        en_name = "Papaya",
        en_desc = "Soft orange-fleshed fruit rich in vitamins and moisture. Restores +20 Food, +12 Water, and +3 HP.",
        vi_name = "Đu đủ",
        vi_desc = "Quả đu đủ chín ruột cam mềm ngọt, giàu vitamin và nước. Hồi +20 Thức ăn, +12 Nước và +3 Máu.",
        ru_name = "Папайя",
        ru_desc = "Сочный плод с оранжевой мякотью, богатый витаминами. Восстанавливает +20 сытости, +12 воды и +3 ОЗ.",
    },
    {
        id = "mint",
        rank = 2,
        weight = 40,
        worth = 30,
        costAfterDeath = 3,
        cookingFoodValue = 10,
        eat = { food = 3, water = 5, energy = 8, radiation = -2 },
        combo = "combo/icon_rad",
        tags = { "cooking_tag", "vegetable_tag", "herb_tag" },
        spice = true,
        decay = 0.29761904761905,
        harvest = { 75, 110 },
        traders = { "trader_tver", "trader_arzamas", "trader_kiev", "trader_krasnoyarsk" },
        en_name = "Mint",
        en_desc = "Aromatic cooling herb found in forests and coastal clearings or cultivated in greenhouses. Restores +8 Energy, +5 Water, +3 Food, and eases -2 Radiation.",
        vi_name = "Bạc hà",
        vi_desc = "Thảo mộc thơm mát có thể hái ngoài rừng hoặc trồng trong nhà kính. Hồi +8 Thể lực, +5 Nước, +3 Thức ăn và giảm -2 Phóng xạ.",
        ru_name = "Мята",
        ru_desc = "Ароматная освежающая трава, растущая в дикой природе и теплицах. Даёт +8 энергии, +5 воды, +3 сытости и -2 радиации.",
    },
    {
        id = "carrot",
        rank = 2,
        weight = 150,
        worth = 25,
        costAfterDeath = 3,
        cookingFoodValue = 18,
        eat = { food = 12, water = 4, hp = 2 },
        combo = "combo/food",
        tags = { "cooking_tag", "vegetable_tag" },
        spice = false,
        decay = 0.14880952380952,
        harvest = { 70, 105 },
        traders = { "trader_kiev", "trader_rostov", "trader_izhevsk", "trader_omsk", "trader_krasnoyarsk" },
        en_name = "Carrot",
        en_desc = "Hardy sweet root vegetable that keeps well in storage and enriches any stew. Restores +12 Food, +4 Water, and +2 HP.",
        vi_name = "Cà rốt",
        vi_desc = "Củ cà rốt ngọt giòn dễ bảo quản, dùng nấu súp và nhiều món ăn. Hồi +12 Thức ăn, +4 Nước và +2 Máu.",
        ru_name = "Морковь",
        ru_desc = "Крепкий сладковатый корнеплод, который хорошо хранится и подходит для готовки. Восстанавливает +12 сытости, +4 воды и +2 ОЗ.",
    },
    {
        id = "onion",
        rank = 2,
        weight = 160,
        worth = 25,
        costAfterDeath = 3,
        cookingFoodValue = 18,
        eat = { food = 9, water = 3, hp = 2, radiation = -1 },
        combo = "combo/food",
        tags = { "cooking_tag", "vegetable_tag" },
        spice = true,
        decay = 0.14880952380952,
        harvest = { 70, 100 },
        traders = { "trader_kiev", "trader_rostov", "trader_magnitogorsk", "trader_chelyabinsk", "trader_krasnoyarsk" },
        en_name = "Onion",
        en_desc = "Pungent golden bulb prized for long shelf life and wasteland cooking. Restores +9 Food, +3 Water, +2 HP, and -1 Radiation.",
        vi_name = "Hành tây",
        vi_desc = "Củ hành tây vàng bảo quản được lâu, gia vị thiết yếu khi nấu nướng. Hồi +9 Thức ăn, +3 Nước, +2 Máu và giảm -1 Phóng xạ.",
        ru_name = "Репчатый лук",
        ru_desc = "Острый золотистый лук, незаменимый в походной кухне и долго хранящийся. Даёт +9 сытости, +3 воды, +2 ОЗ и -1 радиации.",
    },
    {
        id = "shallot",
        rank = 2,
        weight = 120,
        worth = 30,
        costAfterDeath = 3,
        cookingFoodValue = 20,
        eat = { food = 8, water = 3, hp = 3, radiation = -2 },
        combo = "combo/food",
        tags = { "cooking_tag", "vegetable_tag" },
        spice = true,
        decay = 0.14880952380952,
        harvest = { 65, 95 },
        traders = { "trader_kiev", "trader_rostov", "trader_chelyabinsk", "trader_kurgan", "trader_krasnoyarsk" },
        en_name = "Shallot",
        en_desc = "Fragrant purple-skinned shallot bulbs valued for mild seasoning and folk remedies. Restores +8 Food, +3 Water, +3 HP, and -2 Radiation.",
        vi_name = "Hành tím",
        vi_desc = "Củ hành tím thơm nồng, vừa làm gia vị nấu ăn vừa giúp giải độc nhẹ. Hồi +8 Thức ăn, +3 Nước, +3 Máu và giảm -2 Phóng xạ.",
        ru_name = "Лук-шалот",
        ru_desc = "Ароматный фиолетовый шалот с нежным вкусом и антисептическими свойствами. Даёт +8 сытости, +3 воды, +3 ОЗ и -2 радиации.",
    },
    {
        id = "grape",
        rank = 2,
        weight = 180,
        worth = 40,
        costAfterDeath = 4,
        cookingFoodValue = 20,
        eat = { food = 10, water = 8, energy = 6 },
        combo = "combo/food",
        tags = { "cooking_tag", "vegetable_tag", "fruit_tag" },
        spice = true,
        decay = 0.29761904761905,
        harvest = { 50, 80 },
        traders = { "trader_rostov", "trader_kiev", "trader_novosibirsk", "trader_krasnoyarsk" },
        en_name = "Grapes",
        en_desc = "Sweet cluster of dark greenhouse grapes that refresh thirst and fatigue. Restores +10 Food, +8 Water, and +6 Energy.",
        vi_name = "Nho",
        vi_desc = "Chùm nho tím chín mọng ngọt dịu, giải khát và hồi sức nhanh. Hồi +10 Thức ăn, +8 Nước và +6 Thể lực.",
        ru_name = "Виноград",
        ru_desc = "Сочная гроздь тёмного винограда из теплицы. Восстанавливает +10 сытости, +8 воды и +6 энергии.",
    },
    {
        id = "pear",
        rank = 2,
        weight = 200,
        worth = 30,
        costAfterDeath = 3,
        cookingFoodValue = 16,
        eat = { food = 8, water = 6, energy = 4 },
        combo = "combo/food",
        tags = { "cooking_tag", "vegetable_tag", "fruit_tag" },
        spice = true,
        decay = 0.29761904761905,
        harvest = { 65, 90 },
        traders = { "trader_arzamas", "trader_rostov", "trader_novosibirsk", "trader_krasnoyarsk" },
        en_name = "Pear",
        en_desc = "Juicy orchard pear with sweet speckled skin. Restores +8 Food, +6 Water, and +4 Energy.",
        vi_name = "Lê",
        vi_desc = "Quả lê thơm ngọt nhiều nước trồng trong nhà kính. Hồi +8 Thức ăn, +6 Nước và +4 Thể lực.",
        ru_name = "Груша",
        ru_desc = "Спелая сочная груша со сладкой мякотью. Восстанавливает +8 сытости, +6 воды и +4 энергии.",
    },
    {
        id = "plum",
        rank = 2,
        weight = 120,
        worth = 30,
        costAfterDeath = 3,
        cookingFoodValue = 16,
        eat = { food = 8, water = 6, energy = 4, radiation = -1 },
        combo = "combo/food",
        tags = { "cooking_tag", "vegetable_tag", "fruit_tag" },
        spice = true,
        decay = 0.29761904761905,
        harvest = { 65, 95 },
        traders = { "trader_arzamas", "trader_kiev", "trader_rostov", "trader_krasnoyarsk" },
        en_name = "Plum",
        en_desc = "Tart-sweet purple orchard plums rich in antioxidants. Restores +8 Food, +6 Water, +4 Energy, and -1 Radiation.",
        vi_name = "Mận",
        vi_desc = "Những trái mận chín tím đậm vị chua ngọt thanh mát. Hồi +8 Thức ăn, +6 Nước, +4 Thể lực và giảm -1 Phóng xạ.",
        ru_name = "Слива",
        ru_desc = "Спелая тёмно-лиловая слива с кисло-сладким вкусом. Восстанавливает +8 сытости, +6 воды, +4 энергии и -1 радиации.",
    },
    {
        id = "guava",
        rank = 2,
        weight = 220,
        worth = 40,
        costAfterDeath = 4,
        cookingFoodValue = 22,
        eat = { food = 12, water = 8, hp = 4, energy = 3 },
        combo = "combo/food",
        tags = { "cooking_tag", "vegetable_tag", "fruit_tag" },
        spice = true,
        decay = 0.29761904761905,
        harvest = { 45, 70 },
        traders = { "trader_rostov", "trader_kurgan", "trader_krasnoyarsk" },
        en_name = "Guava",
        en_desc = "Fragrant pink-fleshed tropical guava packed with vitamin C. Restores +12 Food, +8 Water, +4 HP, and +3 Energy.",
        vi_name = "Ổi",
        vi_desc = "Quả ổi ruột hồng thơm giòn, giàu dưỡng chất giúp mau lành vết thương. Hồi +12 Thức ăn, +8 Nước, +4 Máu và +3 Thể lực.",
        ru_name = "Гуава",
        ru_desc = "Ароматная тропическая гуава с розовой мякотью, богатая витамином C. Восстанавливает +12 сытости, +8 воды, +4 ОЗ и +3 энергии.",
    },
    {
        id = "date_fruit",
        rank = 3,
        weight = 120,
        worth = 55,
        costAfterDeath = 5,
        cookingFoodValue = 28,
        eat = { food = 22, energy = 15, hp = 2 },
        combo = "combo/icon_energy",
        tags = { "cooking_tag", "vegetable_tag", "fruit_tag" },
        spice = true,
        decay = 0.13440860215054,
        harvest = { 35, 55 },
        traders = { "trader_rostov", "trader_chelyabinsk", "trader_krasnoyarsk", "trader_novosibirsk" },
        en_name = "Dates",
        en_desc = "Naturally concentrated dried-sweet palm dates that resist spoilage and fuel long marches. Restores +22 Food, +15 Energy, and +2 HP.",
        vi_name = "Chà là",
        vi_desc = "Trái chà là ngọt đậm giàu năng lượng và rất lâu hỏng, cực hợp cho những chuyến đi xa. Hồi +22 Thức ăn, +15 Thể lực và +2 Máu.",
        ru_name = "Финики",
        ru_desc = "Сладкие питательные финики, которые долго не портятся и быстро восполняют силы. Дают +22 сытости, +15 энергии и +2 ОЗ.",
    },
    {
        id = "watermelon",
        rank = 3,
        weight = 1200,
        worth = 95,
        costAfterDeath = 6,
        cookingFoodValue = 45,
        eat = { food = 25, water = 45, energy = 8, hp = 3 },
        combo = "combo/water",
        tags = { "cooking_tag", "vegetable_tag", "fruit_tag" },
        spice = false,
        decay = 0.14880952380952,
        harvest = { 12, 28 },
        traders = { "trader_rostov", "trader_kiev", "trader_omsk", "trader_krasnoyarsk" },
        en_name = "Watermelon",
        en_desc = "Heavy striped melon bursting with sweet crimson juice — a lifesaver when clean water is scarce. Restores +25 Food, +45 Water, +8 Energy, and +3 HP.",
        vi_name = "Dưa hấu",
        vi_desc = "Trái dưa hấu to nặng vỏ xanh sọc, ruột đỏ mọng nước giải khát cực mạnh. Hồi +25 Thức ăn, +45 Nước, +8 Thể lực và +3 Máu.",
        ru_name = "Арбуз",
        ru_desc = "Крупный полосатый арбуз с сочной красной мякотью — отлично утоляет жажду. Восстанавливает +25 сытости, +45 воды, +8 энергии и +3 ОЗ.",
    },
}

local ASSET_MAP = {}
for _, crop in ipairs(CROPS) do
    ASSET_MAP["image/items/" .. crop.id .. ".png"] = "mods/" .. MOD_ID .. "/assets/" .. crop.id .. ".png"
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
end

if not (type(ModAPI) == "table" and type(ModAPI.registerAssets) == "function") then
    installAssetOverlay()
end

local function detectLang()
    if _G.__vi_translation_font_hooked then
        return "vi"
    end
    if type(ModAPI) == "table" and type(ModAPI.hasMod) == "function" and ModAPI.hasMod("vietnamese_translation") then
        return "vi"
    end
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
    if type(_G.strings) == "table" and tostring(_G.strings) ~= "<main>" and _G.strings.asia_language_tag == "vi" then
        return "vi"
    end
    return "en"
end

local function liveStr(dotPath, fallback)
    local gs = _G.strings
    if type(gs) ~= "table" or tostring(gs) == "<main>" then
        return fallback
    end
    local cur = gs
    for seg in string.gmatch(dotPath, "[^%.]+") do
        if type(cur) ~= "table" then
            return fallback
        end
        cur = cur[seg]
    end
    if type(cur) == "string" and cur ~= "" and string.sub(cur, 1, 1) ~= "<" then
        return cur
    end
    return fallback
end

local function buildStringTables()
    local en, vi, ru = {}, {}, {}
    local function push(k, vEn, vVi, vRu)
        en[#en + 1] = { k, vEn }
        vi[#vi + 1] = { k, vVi }
        ru[#ru + 1] = { k, vRu }
    end

    for _, c in ipairs(CROPS) do
        push(c.id .. ".name", c.en_name, c.vi_name, c.ru_name)
        push(c.id .. ".description", c.en_desc, c.vi_desc, c.ru_desc)

        push("seed_" .. c.id .. ".name",
            "Seeds (" .. c.en_name .. ")",
            "Hạt giống (" .. c.vi_name .. ")",
            "Семена (" .. c.ru_name .. ")")
        push("seed_" .. c.id .. ".description",
            "Seeds for growing " .. c.en_name .. " in a greenhouse.",
            "Hạt giống dùng để trồng " .. c.vi_name .. " trong nhà kính.",
            "Семена для выращивания культуры «" .. c.ru_name .. "» в теплице.")

        push("events.crop_" .. c.id,
            "Plant (" .. c.en_name .. ")",
            "Trồng (" .. c.vi_name .. ")",
            "Посадить (" .. c.ru_name .. ")")

        push("greenhouse_" .. c.id .. "_grow.name",
            "Greenhouse (" .. c.en_name .. ")",
            "Nhà kính (" .. c.vi_name .. ")",
            "Теплица (" .. c.ru_name .. ")")
        push("greenhouse_" .. c.id .. "_grow.description",
            "A greenhouse cultivating " .. c.en_name .. ".",
            "Nhà kính đang trồng " .. c.vi_name .. ".",
            "Теплица, в которой растёт культура «" .. c.ru_name .. "».")

        push("greenhouse_" .. c.id .. "_done.name",
            "Greenhouse (" .. c.en_name .. ") (ripe)",
            "Nhà kính (" .. c.vi_name .. ") (chín)",
            "Теплица (" .. c.ru_name .. ") (созрело)")
        push("greenhouse_" .. c.id .. "_done.description",
            "Ripe " .. c.en_name .. " ready for harvest.",
            c.vi_name .. " đã chín, sẵn sàng thu hoạch.",
            "Урожай «" .. c.ru_name .. "» созрел и готов к сбору.")
    end

    push("searchBiome.9001",
        "Wild peppermint bushes grow in the damp shade.",
        "Những bụi bạc hà dại mọc xanh tươi dưới bóng râm ẩm ướt.",
        "В тенистом влажном месте растут кусты дикой мяты.")

    push("crop_pack_garden.name",
        "Vegetable & Herb Seed Crate",
        "Gói Hạt Giống Rau & Thảo Mộc",
        "Набор семян овощей и трав")
    push("crop_pack_garden.description",
        "Contains 10 seeds each of Carrot, Onion, Shallot, Mint, Banana, and Papaya for greenhouse farming.",
        "Gồm 10 hạt mỗi loại: Cà rốt, Hành tây, Hành tím, Bạc hà, Chuối và Đu đủ để trồng trong nhà kính.",
        "Содержит по 10 семян моркови, лука, шалота, мяты, банана и папайи для теплицы.")

    push("crop_pack_orchard.name",
        "Orchard & Melon Seed Crate",
        "Gói Hạt Giống Cây Ăn Quả",
        "Набор семян фруктов и бахчевых")
    push("crop_pack_orchard.description",
        "Contains 10 seeds each of Grape, Pear, Plum, Guava, Dates, and Watermelon for greenhouse farming.",
        "Gồm 10 hạt mỗi loại: Nho, Lê, Mận, Ổi, Chà là và Dưa hấu để trồng trong nhà kính.",
        "Содержит по 10 семян винограда, груши, сливы, гуавы, фиников и арбуза для теплицы.")

    return en, vi, ru
end

local STR_EN, STR_VI, STR_RU = buildStringTables()

local function setNestedString(root, dotPath, val)
    if type(root) ~= "table" then return end
    local segs = {}
    for part in string.gmatch(dotPath, "[^%.]+") do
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
    local leaf = segs[#segs]
    cur[leaf] = val
    local numLeaf = tonumber(leaf)
    if numLeaf then
        cur[numLeaf] = val
    end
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
    for _, pair in ipairs(pairsList) do
        setNestedString(tbl, pair[1], pair[2])
    end
    return tbl
end

local function activePairs()
    local lang = detectLang()
    if lang == "vi" then return STR_VI end
    if lang == "ru" then return STR_RU end
    return STR_EN
end

local function syncLiveStrings()
    local gs = _G.strings
    if type(gs) ~= "table" or tostring(gs) == "<main>" then
        return 0
    end
    local pairsList = activePairs()
    for _, pair in ipairs(pairsList) do
        setNestedString(gs, pair[1], pair[2])
    end
    return #pairsList
end

local function appendUniqueById(list, entries)
    if type(list) ~= "table" then return list, 0 end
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

local function insertAfterAnchor(arr, anchorId, newIds)
    if type(arr) ~= "table" then return 0 end
    local has = {}
    local anchorIdx = nil
    for i = 1, #arr do
        has[arr[i]] = true
        if arr[i] == anchorId then
            anchorIdx = i
        end
    end
    local toAdd = {}
    for _, id in ipairs(newIds) do
        if not has[id] then
            toAdd[#toAdd + 1] = id
            has[id] = true
        end
    end
    if #toAdd == 0 then return 0 end
    local pos = anchorIdx and (anchorIdx + 1) or (#arr + 1)
    for idx = 1, #toAdd do
        table.insert(arr, pos + idx - 1, toAdd[idx])
    end
    return #toAdd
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

ModAPI.onModule("lib.items.obj_list.food", function(list)
    syncLiveStrings()
    local lang = detectLang()
    local fallbackGetSeed = (lang == "vi" and "Lấy hạt giống") or (lang == "ru" and "Получить семена") or "Get seeds"
    local getSeedStr = liveStr("events.getseed", fallbackGetSeed)
    local entries = {}
    for _, c in ipairs(CROPS) do
        local eatCopy = {}
        for k, v in pairs(c.eat) do eatCopy[k] = v end
        local tagsCopy = {}
        for i, t in ipairs(c.tags) do tagsCopy[i] = t end

        entries[#entries + 1] = {
            id = c.id,
            template = "vegetable",
            imageFile = c.id,
            rank = c.rank,
            weight = c.weight,
            costAfterDeath = c.costAfterDeath,
            cookingFoodValue = c.cookingFoodValue,
            isCookingBasis = true,
            isCookingSpice = c.spice or nil,
            comboImageFile = c.combo,
            comboImageSize = 0.38,
            comboImageX = -0.43,
            comboImageY = -0.43,
            addTags = tagsCopy,
            events = {
                craft3 = {
                    name = getSeedStr,
                    isCraftMult = true,
                    need = { { c.id, 1, true } },
                    give = { { "seed_" .. c.id, 1 } },
                    spendTime = 15,
                },
                eat = {
                    character = eatCopy,
                },
                onehourpassed = {
                    depreciation = c.decay,
                },
            },
        }
    end
    local out, n = appendUniqueById(list, entries)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " crop food item(s)")
    return out
end)

ModAPI.onModule("lib.items.obj_list.component", function(list)
    syncLiveStrings()
    local lang = detectLang()
    local entries = {}
    for _, c in ipairs(CROPS) do
        local verb = (lang == "vi" and ("Trồng (" .. c.vi_name .. ")"))
            or (lang == "ru" and ("Посадить (" .. c.ru_name .. ")"))
            or ("Plant (" .. c.en_name .. ")")
        local plantStr = liveStr("events.crop_" .. c.id, verb)
        entries[#entries + 1] = {
            id = "seed_" .. c.id,
            imageFile = "seedbag",
            comboImageAlpha = 1,
            comboImageFile = c.id,
            comboImageSize = 0.5,
            comboImageX = -0.25,
            comboImageY = 0.25,
            tagList = { "category_component" },
            weight = 5,
            events = {
                craft = {
                    name = plantStr,
                    isCraftMult = true,
                    need = {
                        { "greenhouse", 1, true },
                        { "seed_" .. c.id, 10, true },
                        { "saltpeter", 500, true },
                        { "bottled_water", 20, true },
                        { "coal", 10, true },
                        { "shovel_tag", 1 },
                    },
                    give = { { "greenhouse_" .. c.id .. "_grow", 1, 0 } },
                    spendTime = 180,
                },
            },
        }
    end
    local out, n = appendUniqueById(list, entries)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " seed item(s)")
    return out
end)

ModAPI.onModule("lib.items.obj_list.building", function(list)
    syncLiveStrings()
    local lang = detectLang()
    local ripeStr = liveStr("ripe", (lang == "vi" and "Chín") or (lang == "ru" and "Созрело") or "Ripe")
    local speedupStr = liveStr("speedup", (lang == "vi" and "Tăng tốc") or (lang == "ru" and "Ускорить") or "Speed Up")
    local resetStr = liveStr("reset", (lang == "vi" and "Dọn vườn") or (lang == "ru" and "Очистить") or "Reset")
    local harvestStr = liveStr("events.harvest", (lang == "vi" and "Thu hoạch") or (lang == "ru" and "Собрать урожай") or "Harvest")

    local entries = {}
    for _, c in ipairs(CROPS) do
        local growId = "greenhouse_" .. c.id .. "_grow"
        local doneId = "greenhouse_" .. c.id .. "_done"
        local doneFallback = (lang == "vi" and ("Nhà kính (" .. c.vi_name .. ") (chín)"))
            or (lang == "ru" and ("Теплица (" .. c.ru_name .. ") (созрело)"))
            or ("Greenhouse (" .. c.en_name .. ") (ripe)")
        local doneName = liveStr(doneId .. ".name", doneFallback)

        entries[#entries + 1] = {
            id = growId,
            template = "greenhouse",
            comboImageFile = c.id,
            rank = 3,
            tagList = { "building_tag" },
            events = {
                broke = {
                    name = ripeStr,
                    give = { { doneId, 1, 0 } },
                },
                craft = {
                    name = speedupStr,
                    isCraftMult = true,
                    need = {
                        { growId, 1, true },
                        { "growfast", 1, true },
                    },
                    give = { { doneId, 1, 0 } },
                    spendTime = 60,
                },
                craft1 = {
                    name = resetStr,
                    isCraftMult = true,
                    need = { { growId, 1, true } },
                    give = { { "greenhouse", 1, 0 } },
                    spendTime = 120,
                },
                onehourpassed = {
                    depreciation = GREENHOUSE_DECAY_PER_HOUR,
                },
            },
        }

        entries[#entries + 1] = {
            id = doneId,
            name = doneName,
            template = "greenhouse",
            comboImageFile = c.id,
            comboImageSize = 0.55,
            rank = 3,
            tagList = { "building_tag" },
            events = {
                craft = {
                    name = harvestStr,
                    isCraftMult = true,
                    isPerkEffect = true,
                    itemExplosion = true,
                    need = {
                        { doneId, 1, true },
                        { "shovel_tag", 1 },
                    },
                    give = {
                        { c.id, { c.harvest[1], c.harvest[2] }, 0 },
                        { "greenhouse", 1, 0 },
                    },
                    spendTime = 180,
                },
            },
        }
    end
    local out, n = appendUniqueById(list, entries)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " greenhouse crop state(s)")
    return out
end)

ModAPI.onModule("lib.items._sort_array", function(arr)
    if type(arr) ~= "table" then return arr end
    local cropIds, seedIds, ghIds = {}, {}, {}
    for _, c in ipairs(CROPS) do
        cropIds[#cropIds + 1] = c.id
        seedIds[#seedIds + 1] = "seed_" .. c.id
        ghIds[#ghIds + 1] = "greenhouse_" .. c.id .. "_grow"
        ghIds[#ghIds + 1] = "greenhouse_" .. c.id .. "_done"
    end
    insertAfterAnchor(arr, "mandarin", cropIds)
    insertAfterAnchor(arr, "seed_easter_fruit", seedIds)
    insertAfterAnchor(arr, "greenhouse_easter_fruit_done", ghIds)
    return arr
end)

ModAPI.onModule("lib.item_worth_list", function(list)
    if type(list) ~= "table" then return list end
    local has = {}
    for _, row in ipairs(list) do
        if type(row) == "table" and type(row[1]) == "string" then
            has[row[1]] = true
        end
    end
    for _, c in ipairs(CROPS) do
        if not has[c.id] then
            list[#list + 1] = { c.id, c.worth }
            has[c.id] = true
        end
        local sid = "seed_" .. c.id
        if not has[sid] then
            list[#list + 1] = { sid, c.worth }
            has[sid] = true
        end
    end
    return list
end)

ModAPI.onModule("lib.base_npc.obj_list.product_buy_list", function(list)
    local entries = {}
    for _, c in ipairs(CROPS) do
        entries[#entries + 1] = {
            id = c.id,
            itemWorth = c.worth,
            quantity = 100,
            traderBuyMult = 1,
        }
        entries[#entries + 1] = {
            id = "seed_" .. c.id,
            itemWorth = c.worth,
            quantity = 50,
            traderBuyMult = 1,
        }
    end
    return appendUniqueById(list, entries)
end)

ModAPI.onModule("lib.base_npc.obj_list.product_sell_list", function(list)
    local entries = {}
    for _, c in ipairs(CROPS) do
        entries[#entries + 1] = {
            id = c.id,
            buyerSellMult = 1,
        }
    end
    return appendUniqueById(list, entries)
end)

ModAPI.onModule("lib.base_npc.obj_list.trader_list", function(list)
    if type(list) ~= "table" then return list end
    local byTrader = {}
    for _, c in ipairs(CROPS) do
        for _, tid in ipairs(c.traders) do
            if not byTrader[tid] then byTrader[tid] = {} end
            byTrader[tid][#byTrader[tid] + 1] = c.id
            byTrader[tid][#byTrader[tid] + 1] = "seed_" .. c.id
        end
    end
    local stocked = 0
    for _, trader in ipairs(list) do
        if type(trader) == "table" and type(trader.id) == "string" and type(trader.productList) == "table" then
            local addList = byTrader[trader.id]
            if addList then
                local has = {}
                for _, pid in ipairs(trader.productList) do has[pid] = true end
                local changed = false
                for _, pid in ipairs(addList) do
                    if not has[pid] then
                        trader.productList[#trader.productList + 1] = pid
                        has[pid] = true
                        changed = true
                    end
                end
                if changed then stocked = stocked + 1 end
            end
        end
    end
    ModAPI.log(MOD_ID .. ": stocked crops/seeds at " .. stocked .. " settlement trader(s)")
    return list
end)

ModAPI.onModule("lib.loot.obj_list.miniloc_loot_list", function(list)
    if type(list) ~= "table" then return list end
    local slotMap = {
        emba_greenhouse = {
            { slot = 2, drops = { { id = "banana", chance = 0.6, quantity = { 3, 6 } }, { id = "papaya", chance = 0.5, quantity = { 2, 4 } }, { id = "grape", chance = 0.6, quantity = { 3, 6 } }, { id = "pear", chance = 0.6, quantity = { 3, 6 } }, { id = "guava", chance = 0.5, quantity = { 2, 5 } }, { id = "date_fruit", chance = 0.45, quantity = { 2, 4 } } } },
            { slot = 3, drops = { { id = "carrot", chance = 0.7, quantity = { 4, 8 } }, { id = "onion", chance = 0.7, quantity = { 4, 8 } }, { id = "shallot", chance = 0.65, quantity = { 4, 8 } }, { id = "plum", chance = 0.6, quantity = { 3, 6 } }, { id = "watermelon", chance = 0.5, quantity = { 1, 3 } }, { id = "mint", chance = 0.65, quantity = { 4, 8 } } } },
        },
        emba_greenhouse_lock = {
            { slot = 3, drops = { { id = "carrot", chance = 0.75, quantity = { 5, 10 } }, { id = "onion", chance = 0.75, quantity = { 5, 10 } }, { id = "shallot", chance = 0.7, quantity = { 5, 9 } }, { id = "watermelon", chance = 0.6, quantity = { 2, 4 } } } },
            { slot = 6, drops = { { id = "banana", chance = 0.7, quantity = { 4, 8 } }, { id = "papaya", chance = 0.6, quantity = { 3, 5 } }, { id = "grape", chance = 0.7, quantity = { 4, 8 } }, { id = "pear", chance = 0.7, quantity = { 4, 8 } }, { id = "plum", chance = 0.7, quantity = { 4, 8 } }, { id = "guava", chance = 0.65, quantity = { 3, 6 } }, { id = "date_fruit", chance = 0.55, quantity = { 3, 5 } }, { id = "mint", chance = 0.7, quantity = { 5, 9 } } } },
        },
    }
    local updated = 0
    for _, entry in ipairs(list) do
        if type(entry) == "table" and slotMap[entry.id] and type(entry.itemList) == "table" then
            local existing = {}
            for _, slot in ipairs(entry.itemList) do
                if type(slot) == "table" then
                    for _, drop in ipairs(slot) do
                        if type(drop) == "table" and drop.id then existing[drop.id] = true end
                    end
                end
            end
            for _, spec in ipairs(slotMap[entry.id]) do
                local targetSlot = entry.itemList[spec.slot] or entry.itemList[1]
                if type(targetSlot) == "table" then
                    for _, drop in ipairs(spec.drops) do
                        if not existing[drop.id] then
                            targetSlot[#targetSlot + 1] = drop
                            existing[drop.id] = true
                        end
                    end
                end
            end
            updated = updated + 1
        end
    end
    ModAPI.log(MOD_ID .. ": added crop drops to " .. updated .. " EMBA greenhouse loot table(s)")
    return list
end)

ModAPI.onModule("lib.biome.obj_list.search_biome_list", function(list)
    if type(list) ~= "table" then return list end
    local hasMint = {}
    for _, entry in ipairs(list) do
        if type(entry) == "table" and type(entry.loot) == "table" and type(entry.loot[1]) == "table" and entry.loot[1][1] == "mint" then
            hasMint[entry.biomeId] = true
        end
    end
    local mintBiomes = {
        { biomeId = 6, mass = 6, spendTime = 15, loot = { { "mint", { 2, 4 } } }, textId = 9001 },
        { biomeId = 3, mass = 5, spendTime = 15, loot = { { "mint", { 2, 4 } } }, textId = 9001 },
        { biomeId = 0, energy = 5, mass = 3, spendTime = 12, loot = { { "mint", { 1, 3 } } }, textId = 9001 },
    }
    for _, row in ipairs(mintBiomes) do
        if not hasMint[row.biomeId] then
            list[#list + 1] = row
        end
    end
    return list
end)

local SHOP_PACKS = {
    {
        id = "crop_pack_garden",
        imageFile = "seedbag",
        itemList = {
            { "seed_carrot", 10 },
            { "seed_onion", 10 },
            { "seed_shallot", 10 },
            { "seed_mint", 10 },
            { "seed_banana", 10 },
            { "seed_papaya", 10 },
        },
        nameId = { "crop_pack_garden", "name" },
        textId = { "crop_pack_garden", "description" },
        needCaps = 120,
    },
    {
        id = "crop_pack_orchard",
        imageFile = "seedbag",
        itemList = {
            { "seed_grape", 10 },
            { "seed_pear", 10 },
            { "seed_plum", 10 },
            { "seed_guava", 10 },
            { "seed_date_fruit", 10 },
            { "seed_watermelon", 10 },
        },
        nameId = { "crop_pack_orchard", "name" },
        textId = { "crop_pack_orchard", "description" },
        needCaps = 120,
    },
}

ModAPI.onModule("lib.shop.obj_list.shop_list", function(list)
    return appendUniqueById(list, SHOP_PACKS)
end)

ModAPI.onModule("lib.config.shop_config", function(cfg)
    if type(cfg) ~= "table" then return cfg end
    local packIds = { "crop_pack_garden", "crop_pack_orchard" }
    if type(cfg.cardTemplatesForObject) == "table" then
        for _, id in ipairs(packIds) do
            if cfg.cardTemplatesForObject[id] == nil then
                cfg.cardTemplatesForObject[id] = { cardId = "ui_shop_small_card" }
            end
        end
    end
    if type(cfg.shopObjectWeight) == "table" then
        if cfg.shopObjectWeight.crop_pack_garden == nil then cfg.shopObjectWeight.crop_pack_garden = 92 end
        if cfg.shopObjectWeight.crop_pack_orchard == nil then cfg.shopObjectWeight.crop_pack_orchard = 93 end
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
                for _, id in ipairs(packIds) do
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

ModAPI.onGameBoot(function()
    local function syncForActiveLang()
        syncLiveStrings()
    end
    syncForActiveLang()
    if timer and type(timer.performWithDelay) == "function" then
        timer.performWithDelay(150, syncForActiveLang)
    end
    _G["__" .. MOD_ID .. "_sync_lang"] = syncForActiveLang
end)

ModAPI.log(MOD_ID .. ": initialized " .. #CROPS .. " expanded crops")
