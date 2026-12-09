-- Asian Motorbikes, Trucks & Rivercraft v1.0.0
-- Compatible with Day R Survival 1.920.1.2+ (Windows PC & Android Geiger Offline, ModLoader v4.0, Lua 5.1)
local ModAPI = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

local unpack = table.unpack or unpack
local MOD_ID = "asia_regional_vehicles"
local ALL_VEHICLES = { "asia_veh_super_cub", "asia_veh_bagac", "asia_veh_tuktuk", "asia_veh_volai_sampan", "asia_veh_bj212", "asia_veh_dongfeng_eq240" }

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
    ["image/items/asia_veh_super_cub.png"] = "mods/asia_regional_vehicles/assets/asia_veh_super_cub.png",
    ["image/items/asia_veh_bagac.png"] = "mods/asia_regional_vehicles/assets/asia_veh_bagac.png",
    ["image/items/asia_veh_tuktuk.png"] = "mods/asia_regional_vehicles/assets/asia_veh_tuktuk.png",
    ["image/items/asia_veh_volai_sampan.png"] = "mods/asia_regional_vehicles/assets/asia_veh_volai_sampan.png",
    ["image/items/asia_veh_bj212.png"] = "mods/asia_regional_vehicles/assets/asia_veh_bj212.png",
    ["image/items/asia_veh_dongfeng_eq240.png"] = "mods/asia_regional_vehicles/assets/asia_veh_dongfeng_eq240.png",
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

local TRANSPORT_ENTRIES = {
    {
        id = "asia_veh_super_cub",
        template = "moto",
        rank = 2,
        level = { "transport", 18 },
        playerConfigId = "moto",
        soundMove = "moto",
        isTagIcon = true,
        weight = 85000,
        durabilityMax = 6000,
        addTags = { "two_leged", "motor_transport", "fire_immune", "passenger_transport", "wheel_transport_gas_tag" },
        events = {
            speedTransport = { value = 38 },
            workload = { value = 180000 },
            graphicLight = { value = 1 },
            oneKmTransport = {
                depreciation = 1,
                need = {
                    { "gas", 25, true, spendPart = true },
                },
            },
            repair = {
                depreciation = -1500,
                need = {
                    { "moto_part", 1, true },
                    { "screw", 4, true },
                    { "oil", 100, true },
                    { "tools_tag", 1 },
                },
                spendTime = 45,
            },
            broke = {
                give = {
                    { "asia_veh_super_cub_damaged", 1 },
                },
            },
        },
    },
    {
        id = "asia_veh_super_cub_damaged",
        imageFile = "asia_veh_super_cub",
        template = "moto_damaged",
        comboImageFile = "combo/icon_repair",
        comboImageSize = 0.3,
        comboImageX = -0.3,
        comboImageY = -0.35,
        rank = 2,
        level = { "transport", 18 },
        playerConfigId = "moto",
        soundMove = "moto",
        weight = 85000,
        addTags = { "two_leged", "motor_transport", "fire_immune" },
        events = {
            speedTransport = { value = 18 },
            workload = { value = 180000 },
            graphicLight = { value = 1 },
            oneKmTransport = {
                need = {
                    { "gas", 35, true, spendPart = true },
                },
            },
            repair = false,
            craft = {
                name = "<strings.events.repair>",
                give = {
                    { "asia_veh_super_cub", 1, 4500 },
                },
                need = {
                    { "moto_part", 1, true },
                    { "screw", 4, true },
                    { "oil", 100, true },
                    { "tools_tag", 1 },
                },
                quantity = -1,
                sound = "craft",
                spendTime = 60,
            },
        },
    },
    {
        id = "asia_veh_bagac",
        template = "moto",
        rank = 2,
        level = { "transport", 25 },
        playerConfigId = "motocart",
        soundMove = "moto",
        isTagIcon = true,
        weight = 145000,
        durabilityMax = 5500,
        addTags = { "two_leged", "motor_transport", "fire_immune", "passenger_transport", "wheel_transport_gas_tag" },
        events = {
            speedTransport = { value = 32 },
            workload = { value = 650000 },
            graphicLight = { value = 1 },
            oneKmTransport = {
                depreciation = 1,
                need = {
                    { "gas", 45, true, spendPart = true },
                },
            },
            repair = {
                depreciation = -1400,
                need = {
                    { "moto_part", 1, true },
                    { "tire", 1, true },
                    { "screw", 6, true },
                    { "oil", 120, true },
                    { "tools_tag", 1 },
                },
                spendTime = 45,
            },
            broke = {
                give = {
                    { "asia_veh_bagac_damaged", 1 },
                },
            },
        },
    },
    {
        id = "asia_veh_bagac_damaged",
        imageFile = "asia_veh_bagac",
        template = "moto_damaged",
        comboImageFile = "combo/icon_repair",
        comboImageSize = 0.3,
        comboImageX = -0.3,
        comboImageY = -0.35,
        rank = 2,
        level = { "transport", 25 },
        playerConfigId = "motocart",
        soundMove = "moto",
        weight = 145000,
        addTags = { "two_leged", "motor_transport", "fire_immune" },
        events = {
            speedTransport = { value = 15 },
            workload = { value = 650000 },
            graphicLight = { value = 1 },
            oneKmTransport = {
                need = {
                    { "gas", 58, true, spendPart = true },
                },
            },
            repair = false,
            craft = {
                name = "<strings.events.repair>",
                give = {
                    { "asia_veh_bagac", 1, 4000 },
                },
                need = {
                    { "moto_part", 1, true },
                    { "tire", 1, true },
                    { "screw", 6, true },
                    { "oil", 120, true },
                    { "tools_tag", 1 },
                },
                quantity = -1,
                sound = "craft",
                spendTime = 60,
            },
        },
    },
    {
        id = "asia_veh_tuktuk",
        template = "moto",
        rank = 3,
        level = { "transport", 30 },
        playerConfigId = "motocart",
        soundMove = "moto",
        isTagIcon = true,
        weight = 210000,
        durabilityMax = 7000,
        addTags = { "two_leged", "motor_transport", "fire_immune", "passenger_transport", "wheel_transport_gas_tag" },
        events = {
            speedTransport = { value = 42 },
            workload = { value = 800000 },
            graphicLight = { value = 1 },
            oneKmTransport = {
                depreciation = 1,
                need = {
                    { "gas", 55, true, spendPart = true },
                },
            },
            repair = {
                depreciation = -1750,
                need = {
                    { "moto_part", 2, true },
                    { "screw", 6, true },
                    { "oil", 150, true },
                    { "tools_tag", 1 },
                },
                spendTime = 45,
            },
            broke = {
                give = {
                    { "asia_veh_tuktuk_damaged", 1 },
                },
            },
        },
    },
    {
        id = "asia_veh_tuktuk_damaged",
        imageFile = "asia_veh_tuktuk",
        template = "moto_damaged",
        comboImageFile = "combo/icon_repair",
        comboImageSize = 0.3,
        comboImageX = -0.3,
        comboImageY = -0.35,
        rank = 3,
        level = { "transport", 30 },
        playerConfigId = "motocart",
        soundMove = "moto",
        weight = 210000,
        addTags = { "two_leged", "motor_transport", "fire_immune" },
        events = {
            speedTransport = { value = 20 },
            workload = { value = 800000 },
            graphicLight = { value = 1 },
            oneKmTransport = {
                need = {
                    { "gas", 68, true, spendPart = true },
                },
            },
            repair = false,
            craft = {
                name = "<strings.events.repair>",
                give = {
                    { "asia_veh_tuktuk", 1, 5200 },
                },
                need = {
                    { "moto_part", 2, true },
                    { "screw", 6, true },
                    { "oil", 150, true },
                    { "tools_tag", 1 },
                },
                quantity = -1,
                sound = "craft",
                spendTime = 60,
            },
        },
    },
    {
        id = "asia_veh_volai_sampan",
        template = "transport",
        rank = 3,
        playerConfigId = "motorboat",
        soundMove = "boat",
        weight = 95000,
        addTags = { "raft_tag", "not_package" },
        biomeTravelTypeList = { "water" },
        biomeTerrain = { coast = 0, land_tag = 90, swamp_tag = 0, water = 0 },
        events = {
            craft = false,
            repair = false,
            oneKmTransport = {
                need = {
                    { "gas", 40, true, spendPart = true },
                },
            },
            speedTransport = {
                value = 48,
                needBiome = { 3, 4, 5, 8 },
                needWeather = {
                    { "winter_tag", isInvert = true },
                },
            },
            speedTransportNoFuel = {
                value = 7,
                needBiome = { 3, 4, 5, 8 },
                needWeather = {
                    { "winter_tag", isInvert = true },
                },
            },
            workloadTransport = {
                value = 900000,
                notNeedFuel = true,
                needBiome = { 3, 4, 5, 8 },
                needWeather = {
                    { "winter_tag", isInvert = true },
                },
            },
        },
    },
    {
        id = "asia_veh_bj212",
        template = "truck",
        rank = 3,
        level = { "transport", 55 },
        playerConfigId = "uaz",
        weight = 1530000,
        durabilityMax = 13500,
        addTags = { "wheel_transport_gas_tag" },
        events = {
            speedTransport = { value = 68 },
            workloadTransport = { value = 2600000 },
            oneKmTransport = {
                depreciation = 1,
                need = {
                    { "gas", 95, true, spendPart = true },
                },
            },
            repair = {
                depreciation = -3400,
                need = {
                    { "auto_part", 2, true },
                    { "screw", 7, true },
                    { "oil", 220, true },
                    { "tools_tag", 1 },
                },
                spendTime = 35,
            },
            broke = {
                give = {
                    { "asia_veh_bj212_damaged", 1 },
                },
            },
        },
    },
    {
        id = "asia_veh_bj212_damaged",
        imageFile = "asia_veh_bj212",
        template = "vehicle",
        comboImageFile = "combo/icon_repair",
        comboImageSize = 0.3,
        comboImageX = -0.3,
        comboImageY = -0.35,
        rank = 3,
        level = { "transport", 55 },
        playerConfigId = "uaz",
        weight = 1530000,
        events = {
            speedTransport = { value = 32 },
            workloadTransport = { value = 2600000 },
            oneKmTransport = {
                need = {
                    { "gas", 110, true, spendPart = true },
                },
            },
            repair = false,
            craft = {
                name = "<strings.events.repair>",
                give = {
                    { "asia_veh_bj212", 1, 10000 },
                },
                need = {
                    { "auto_part", 2, true },
                    { "screw", 7, true },
                    { "oil", 220, true },
                    { "tools_tag", 1 },
                },
                quantity = -1,
                sound = "craft",
                spendTime = 60,
            },
        },
    },
    {
        id = "asia_veh_dongfeng_eq240",
        template = "truck",
        rank = 4,
        level = { "transport", 70 },
        playerConfigId = "gaz66",
        weight = 3650000,
        durabilityMax = 20000,
        addTags = { "wheel_transport_disel_tag" },
        events = {
            speedTransport = { value = 54 },
            workloadTransport = { value = 9500000 },
            oneKmTransport = {
                depreciation = 1,
                need = {
                    { "diesel", 220, true, spendPart = true },
                },
            },
            repair = {
                depreciation = -5000,
                need = {
                    { "auto_part", 3, true },
                    { "screw", 8, true },
                    { "oil", 280, true },
                    { "tools_tag", 1 },
                },
                spendTime = 35,
            },
            broke = {
                give = {
                    { "asia_veh_dongfeng_eq240_damaged", 1 },
                },
            },
        },
        biomeTerrain = { forest_tag = 0, mountain = 0, wasteland_tag = 0 },
    },
    {
        id = "asia_veh_dongfeng_eq240_damaged",
        imageFile = "asia_veh_dongfeng_eq240",
        template = "vehicle",
        comboImageFile = "combo/icon_repair",
        comboImageSize = 0.3,
        comboImageX = -0.3,
        comboImageY = -0.35,
        rank = 4,
        level = { "transport", 70 },
        playerConfigId = "gaz66",
        weight = 3650000,
        events = {
            speedTransport = { value = 26 },
            workloadTransport = { value = 9500000 },
            oneKmTransport = {
                need = {
                    { "diesel", 250, true, spendPart = true },
                },
            },
            repair = false,
            craft = {
                name = "<strings.events.repair>",
                give = {
                    { "asia_veh_dongfeng_eq240", 1, 15000 },
                },
                need = {
                    { "auto_part", 3, true },
                    { "screw", 8, true },
                    { "oil", 280, true },
                    { "tools_tag", 1 },
                },
                quantity = -1,
                sound = "craft",
                spendTime = 60,
            },
        },
    },
}

local RECIPE_ENTRIES = {
    {
        id = "asia_veh_super_cub",
        tagList = { "armor", "workbench_tag" },
        craft = {
            name = "<strings.events.assemble>",
            exp = 95,
            spendTime = 60,
            sound = "carbuild",
            give = {
                { "asia_veh_super_cub", 1, 0 },
            },
            need = {
                { "moto_part", 10, true },
                { "scrap_metal", 35, true },
                { "tire", 2, true },
                { "spark_plug", 1, true },
                { "screw", 8, true },
                { "oil", 1200, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "asia_veh_bagac",
        tagList = { "armor", "workbench_tag" },
        craft = {
            name = "<strings.events.assemble>",
            exp = 120,
            spendTime = 60,
            sound = "carbuild",
            give = {
                { "asia_veh_bagac", 1, 0 },
            },
            need = {
                { "moto_part", 14, true },
                { "scrap_metal", 55, true },
                { "tire", 3, true },
                { "rubber_part", 3, true },
                { "spark_plug", 1, true },
                { "screw", 12, true },
                { "oil", 1800, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "asia_veh_tuktuk",
        tagList = { "armor", "workbench_tag" },
        craft = {
            name = "<strings.events.assemble>",
            exp = 180,
            spendTime = 60,
            sound = "carbuild",
            give = {
                { "asia_veh_tuktuk", 1, 0 },
            },
            need = {
                { "moto_part", 18, true },
                { "scrap_metal", 75, true },
                { "tire", 3, true },
                { "bresent", 4, true },
                { "spark_plug", 2, true },
                { "screw", 14, true },
                { "oil", 2400, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "asia_veh_volai_sampan",
        tagList = { "armor", "workbench_tag" },
        craft = {
            name = "<strings.events.assemble>",
            exp = 260,
            spendTime = 60,
            sound = "carbuild",
            give = {
                { "asia_veh_volai_sampan", 1, 0 },
            },
            need = {
                { "moto_part", 16, true },
                { "plank", 18, true },
                { "scrap_metal", 40, true },
                { "rubber_part", 4, true },
                { "rope", 8, true },
                { "screw", 16, true },
                { "oil", 2000, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "asia_veh_bj212",
        tagList = { "armor", "workbench_tag" },
        craft = {
            name = "<strings.events.assemble>",
            exp = 850,
            spendTime = 60,
            sound = "carbuild",
            give = {
                { "asia_veh_bj212", 1, 0 },
            },
            need = {
                { "car_engine_gas", 1, true },
                { "accumulator", 1, true },
                { "tire", 4, true },
                { "auto_part", 18, true },
                { "steel", 12, true },
                { "bresent", 6, true },
                { "oil", 2500, true },
                { "tools_tag", 1 },
            },
        },
    },
    {
        id = "asia_veh_dongfeng_eq240",
        tagList = { "armor", "workbench_tag" },
        craft = {
            name = "<strings.events.assemble>",
            exp = 3200,
            spendTime = 60,
            sound = "carbuild",
            give = {
                { "asia_veh_dongfeng_eq240", 1, 0 },
            },
            need = {
                { "car_engine_diesel", 1, true },
                { "accumulator", 2, true },
                { "tire", 6, true },
                { "auto_part", 36, true },
                { "steel", 30, true },
                { "bresent", 18, true },
                { "oil", 5500, true },
                { "electricity", 10, true },
                { "tools_tag", 1 },
            },
        },
    },
}

local WORKBENCH_UNLOCKS = {
    { id = "asia_veh_super_cub", benchLevel = 2 },
    { id = "asia_veh_bagac", benchLevel = 2 },
    { id = "asia_veh_tuktuk", benchLevel = 3 },
    { id = "asia_veh_volai_sampan", benchLevel = 3 },
    { id = "asia_veh_bj212", benchLevel = 4 },
    { id = "asia_veh_dongfeng_eq240", benchLevel = 5 },
}

local REPAIR_ENTRIES = {
    { id = "asia_veh_super_cub", itemWorth = 1800 },
    { id = "asia_veh_bagac", itemWorth = 2400 },
    { id = "asia_veh_tuktuk", itemWorth = 3100 },
    { id = "asia_veh_bj212", itemWorth = 6800 },
    { id = "asia_veh_dongfeng_eq240", itemWorth = 11500 },
}

local TRADER_BUY_ENTRIES = {
    {
        id = "asia_veh_super_cub",
        quantity = 1,
        itemWorth = 1400,
        reputationLevel = 1,
        traderBuyMult = 2,
    },
    {
        id = "asia_veh_bagac",
        quantity = 1,
        itemWorth = 1850,
        reputationLevel = 1,
        traderBuyMult = 2,
    },
    {
        id = "asia_veh_tuktuk",
        quantity = 1,
        itemWorth = 2400,
        reputationLevel = 2,
        traderBuyMult = 2,
    },
    {
        id = "asia_veh_volai_sampan",
        quantity = 1,
        itemWorth = 2800,
        reputationLevel = 2,
        traderBuyMult = 2,
    },
    {
        id = "asia_veh_bj212",
        quantity = 1,
        itemWorth = 5200,
        reputationLevel = 3,
        traderBuyMult = 2,
    },
    {
        id = "asia_veh_dongfeng_eq240",
        quantity = 1,
        itemWorth = 8900,
        reputationLevel = 4,
        traderBuyMult = 2,
    },
}

local SHOP_ENTRIES = {
    {
        id = "asia_veh_super_cub",
        itemList = {
            { "asia_veh_super_cub", 1 },
        },
        nameId = { "asia_veh_super_cub", "name" },
        textId = { "asia_veh_super_cub", "description" },
        needCaps = 650,
        onlyOne = true,
    },
    {
        id = "asia_veh_bagac",
        itemList = {
            { "asia_veh_bagac", 1 },
        },
        nameId = { "asia_veh_bagac", "name" },
        textId = { "asia_veh_bagac", "description" },
        needCaps = 850,
        onlyOne = true,
    },
    {
        id = "asia_veh_tuktuk",
        itemList = {
            { "asia_veh_tuktuk", 1 },
        },
        nameId = { "asia_veh_tuktuk", "name" },
        textId = { "asia_veh_tuktuk", "description" },
        needCaps = 1150,
        onlyOne = true,
    },
    {
        id = "asia_veh_volai_sampan",
        itemList = {
            { "asia_veh_volai_sampan", 1 },
        },
        nameId = { "asia_veh_volai_sampan", "name" },
        textId = { "asia_veh_volai_sampan", "description" },
        needCaps = 1350,
        onlyOne = true,
    },
    {
        id = "asia_veh_bj212",
        itemList = {
            { "asia_veh_bj212", 1 },
        },
        nameId = { "asia_veh_bj212", "name" },
        textId = { "asia_veh_bj212", "description" },
        needCaps = 2700,
        onlyOne = true,
    },
    {
        id = "asia_veh_dongfeng_eq240",
        itemList = {
            { "asia_veh_dongfeng_eq240", 1 },
        },
        nameId = { "asia_veh_dongfeng_eq240", "name" },
        textId = { "asia_veh_dongfeng_eq240", "description" },
        needCaps = 4200,
        onlyOne = true,
    },
}

local SHOP_WEIGHTS = {
    asia_veh_super_cub = 120,
    asia_veh_bagac = 121,
    asia_veh_tuktuk = 122,
    asia_veh_volai_sampan = 123,
    asia_veh_bj212 = 124,
    asia_veh_dongfeng_eq240 = 125,
}

local ITEMS_LOC = {
    {
        id = "asia_veh_super_cub",
        en_name = "Honda Super Cub 81",
        en_desc = "Iconic 50cc step-through commuter prized across Vietnam and Indochina for indestructible engineering and ultra-low 0.25 L/10km fuel burn.",
        vi_name = "Xe Máy Honda Super Cub 81",
        vi_desc = "Mẫu xe máy kim vàng giọt lệ huyền thoại khắp Việt Nam và Đông Dương. Bền bỉ vượt thời gian, chở 180 kg với mức tiêu hao xăng cực thấp.",
        ru_name = "Мопед Honda Super Cub 81",
        ru_desc = "Легендарный сверхэкономичный мопед дорог Юго-Восточной Азии: минимальный расход бензина (25/км) и грузоподъёмность 180 кг.",
    },
    {
        id = "asia_veh_super_cub_damaged",
        en_name = "Honda Super Cub 81 (Damaged)",
        en_desc = "Iconic 50cc step-through commuter prized across Vietnam and Indochina for indestructible engineering and ultra-low 0.25 L/10km fuel burn. Damaged and in urgent need of repair.",
        vi_name = "Xe Máy Honda Super Cub 81 (Hỏng)",
        vi_desc = "Mẫu xe máy kim vàng giọt lệ huyền thoại khắp Việt Nam và Đông Dương. Bền bỉ vượt thời gian, chở 180 kg với mức tiêu hao xăng cực thấp. Đang hư hỏng, cần sửa chữa.",
        ru_name = "Мопед Honda Super Cub 81 (Сломан)",
        ru_desc = "Легендарный сверхэкономичный мопед дорог Юго-Восточной Азии: минимальный расход бензина (25/км) и грузоподъёмность 180 кг. Повреждён и требует ремонта.",
    },
    {
        id = "asia_veh_bagac",
        en_name = "Ba Gac Cargo Trike",
        en_desc = "Welded Vietnamese three-wheeled flatbed utility trike. Slow on rough trails, yet hauls 650 kg of salvage and crates through tight urban ruins.",
        vi_name = "Xe Ba Gác Máy Chở Hàng",
        vi_desc = "Xe ba bánh thùng sắt chở hàng đặc trưng phố chợ Việt Nam. Chạy đầm, dễ sửa chữa và tải tới 650 kg nhu yếu phẩm.",
        ru_name = "Грузовой трицикл Ба Гак",
        ru_desc = "Вьетнамский трёхколёсный грузовой мотороллер со стальным кузовом. Берёт на борт 650 кг груза и легко чинится в полевых условиях.",
    },
    {
        id = "asia_veh_bagac_damaged",
        en_name = "Ba Gac Cargo Trike (Damaged)",
        en_desc = "Welded Vietnamese three-wheeled flatbed utility trike. Slow on rough trails, yet hauls 650 kg of salvage and crates through tight urban ruins. Damaged and in urgent need of repair.",
        vi_name = "Xe Ba Gác Máy Chở Hàng (Hỏng)",
        vi_desc = "Xe ba bánh thùng sắt chở hàng đặc trưng phố chợ Việt Nam. Chạy đầm, dễ sửa chữa và tải tới 650 kg nhu yếu phẩm. Đang hư hỏng, cần sửa chữa.",
        ru_name = "Грузовой трицикл Ба Гак (Сломан)",
        ru_desc = "Вьетнамский трёхколёсный грузовой мотороллер со стальным кузовом. Берёт на борт 650 кг груза и легко чинится в полевых условиях. Повреждён и требует ремонта.",
    },
    {
        id = "asia_veh_tuktuk",
        en_name = "Bangkok Auto-Tuk-Tuk",
        en_desc = "Sturdy steel-framed Thai three-wheeler with a canvas awning. Outpaces standard carts while hauling 800 kg along Southeast Asian highways.",
        vi_name = "Xe Tuk-Tuk Thái Lan",
        vi_desc = "Xe ba bánh mui bạt Thái Lan khung thép chắc chắn. Tốc độ cao trên đường nhựa và sức chở lên tới 800 kg.",
        ru_name = "Тайский авто-тук-тук",
        ru_desc = "Юркий трёхколёсный кэб с тентом из Бангкока. Уверенно держит 42 км/ч на шоссе и перевозит 800 кг припасов.",
    },
    {
        id = "asia_veh_tuktuk_damaged",
        en_name = "Bangkok Auto-Tuk-Tuk (Damaged)",
        en_desc = "Sturdy steel-framed Thai three-wheeler with a canvas awning. Outpaces standard carts while hauling 800 kg along Southeast Asian highways. Damaged and in urgent need of repair.",
        vi_name = "Xe Tuk-Tuk Thái Lan (Hỏng)",
        vi_desc = "Xe ba bánh mui bạt Thái Lan khung thép chắc chắn. Tốc độ cao trên đường nhựa và sức chở lên tới 800 kg. Đang hư hỏng, cần sửa chữa.",
        ru_name = "Тайский авто-тук-тук (Сломан)",
        ru_desc = "Юркий трёхколёсный кэб с тентом из Бангкока. Уверенно держит 42 км/ч на шоссе и перевозит 800 кг припасов. Повреждён и требует ремонта.",
    },
    {
        id = "asia_veh_volai_sampan",
        en_name = "Mekong Vo Lai Sampan",
        en_desc = "Sleek fiberglass-and-timber longtail boat engineered for the Mekong Delta, Red River, and Yangtze. Skims open water and swamp channels at 48 km/h hauling 900 kg.",
        vi_name = "Vỏ Lãi Máy Đuôi Tôm",
        vi_desc = "Xuồng vỏ lãi thon dài gắn máy đuôi tôm vùng sông nước Cửu Long. Lướt sông, đầm lầy tới 48 km/h với tải trọng 900 kg.",
        ru_name = "Речной сампан Во Лай",
        ru_desc = "Быстроходная длиннохвостая моторная лодка дельты Меконга и Янцзы. Легко идёт по рекам и болотам со скоростью 48 км/ч и грузом 900 кг.",
    },
    {
        id = "asia_veh_bj212",
        en_name = "Beijing BJ212 4x4 Jeep",
        en_desc = "Classic PLA olive-drab 4x4 command jeep with folding canvas top. Slightly lighter and more frugal than the UAZ-469 while carrying 2.6 tonnes.",
        vi_name = "Xe Jeep Quân Sự Bắc Kinh BJ212",
        vi_desc = "Xe địa hình dã chiến 2 cầu gài số kinh điển, nhẹ và tiết kiệm xăng hơn UAZ-469 nhưng vẫn tải được 2,6 tấn hàng.",
        ru_name = "Армейский джип Beijing BJ212",
        ru_desc = "Классический внедорожник НОАК 4x4 с брезентовым верхом. Быстрее и экономичнее УАЗ-469 при грузоподъёмности 2,6 тонны.",
    },
    {
        id = "asia_veh_bj212_damaged",
        en_name = "Beijing BJ212 4x4 Jeep (Damaged)",
        en_desc = "Classic PLA olive-drab 4x4 command jeep with folding canvas top. Slightly lighter and more frugal than the UAZ-469 while carrying 2.6 tonnes. Damaged and in urgent need of repair.",
        vi_name = "Xe Jeep Quân Sự Bắc Kinh BJ212 (Hỏng)",
        vi_desc = "Xe địa hình dã chiến 2 cầu gài số kinh điển, nhẹ và tiết kiệm xăng hơn UAZ-469 nhưng vẫn tải được 2,6 tấn hàng. Đang hư hỏng, cần sửa chữa.",
        ru_name = "Армейский джип Beijing BJ212 (Сломан)",
        ru_desc = "Классический внедорожник НОАК 4x4 с брезентовым верхом. Быстрее и экономичнее УАЗ-469 при грузоподъёмности 2,6 тонны. Повреждён и требует ремонта.",
    },
    {
        id = "asia_veh_dongfeng_eq240",
        en_name = "Dongfeng EQ240 6x6 Truck",
        en_desc = "Heavy PLA all-wheel-drive 6x6 cross-country diesel truck. Hauls 9.5 tonnes smoothly across forests, wasteland, and mountain passes without speed penalty.",
        vi_name = "Xe Tải Quân Sự Dongfeng EQ240 6x6",
        vi_desc = "Xe tải quân sự 3 cầu chạy dầu Diesel hạng nặng. Băng rừng, vượt đồi núi không giảm tốc độ với tải trọng lên đến 9,5 tấn.",
        ru_name = "Грузовик Dongfeng EQ240 6x6",
        ru_desc = "Тяжёлый армейский полноприводный дизельный грузовик 6x6. Без штрафов проходит леса и горы, перевозя 9,5 тонн груза.",
    },
    {
        id = "asia_veh_dongfeng_eq240_damaged",
        en_name = "Dongfeng EQ240 6x6 Truck (Damaged)",
        en_desc = "Heavy PLA all-wheel-drive 6x6 cross-country diesel truck. Hauls 9.5 tonnes smoothly across forests, wasteland, and mountain passes without speed penalty. Damaged and in urgent need of repair.",
        vi_name = "Xe Tải Quân Sự Dongfeng EQ240 6x6 (Hỏng)",
        vi_desc = "Xe tải quân sự 3 cầu chạy dầu Diesel hạng nặng. Băng rừng, vượt đồi núi không giảm tốc độ với tải trọng lên đến 9,5 tấn. Đang hư hỏng, cần sửa chữa.",
        ru_name = "Грузовик Dongfeng EQ240 6x6 (Сломан)",
        ru_desc = "Тяжёлый армейский полноприводный дизельный грузовик 6x6. Без штрафов проходит леса и горы, перевозя 9,5 тонн груза. Повреждён и требует ремонта.",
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

ModAPI.onModule("lib.items.obj_list.transport", function(list)
    local out, n = appendUniqueById(list, TRANSPORT_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " vehicle entry(s)")
    return out
end)

ModAPI.onModule("lib.recipe.obj_list.recipe_list", function(list)
    local out, n = appendUniqueById(list, RECIPE_ENTRIES)
    ModAPI.log(MOD_ID .. ": registered " .. n .. " workbench blueprint(s)")
    return out
end)

ModAPI.onModule("lib.camp.obj_list.camp_bench_list", function(list)
    if type(list) ~= "table" then return list end
    for _, bench in ipairs(list) do
        if type(bench) == "table" and bench.id == "workbench" and type(bench.recipeList) == "table" then
            local _, n = appendUniqueById(bench.recipeList, WORKBENCH_UNLOCKS)
            ModAPI.log(MOD_ID .. ": unlocked " .. n .. " vehicle blueprint(s) on workbench")
            break
        end
    end
    return list
end)

ModAPI.onModule("lib.base_npc.obj_list.product_repair_list", function(list)
    local out = appendUniqueById(list, REPAIR_ENTRIES)
    return out
end)

ModAPI.onModule("lib.base_npc.obj_list.product_buy_list", function(list)
    local out = appendUniqueById(list, TRADER_BUY_ENTRIES)
    return out
end)

ModAPI.onModule("lib.shop.obj_list.shop_list", function(list)
    local out = appendUniqueById(list, SHOP_ENTRIES)
    return out
end)

ModAPI.onModule("lib.config.shop_config", function(cfg)
    if type(cfg) ~= "table" then return cfg end
    if type(cfg.cardTemplatesForObject) == "table" then
        for _, vId in ipairs(ALL_VEHICLES) do
            if cfg.cardTemplatesForObject[vId] == nil then
                cfg.cardTemplatesForObject[vId] = { cardId = "ui_shop_medium_card" }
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
                for _, id in ipairs(ALL_VEHICLES) do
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

-- Standalone vanilla progression: stock Irkutsk eastern frontier trader when asia_world_expansion is absent
ModAPI.onModule("lib.base_npc.obj_list.trader_list", function(list)
    if type(list) ~= "table" then return list end
    if isAsiaExpansionActive() then
        ModAPI.log(MOD_ID .. ": asia_world_expansion active -> deferring vehicle trade stock to Asian survivor bases")
        return list
    end
    local stocked = 0
    for _, trader in ipairs(list) do
        if type(trader) == "table" and trader.id == "trader_irkutsk" and type(trader.productList) == "table" then
            local hasId = {}
            for _, pid in ipairs(trader.productList) do hasId[pid] = true end
            local changed = false
            for _, vId in ipairs(ALL_VEHICLES) do
                if not hasId[vId] then
                    trader.productList[#trader.productList + 1] = vId
                    hasId[vId] = true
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

ModAPI.log(MOD_ID .. ": initialized " .. #ALL_VEHICLES .. " regional vehicle(s)")
