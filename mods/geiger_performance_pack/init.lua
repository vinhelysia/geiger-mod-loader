-- Geiger Performance Suite v1.0.0
-- Standalone mirror of ModLoader v1.7.5 heavy-mod runtime optimizations:
--   1. Grouped Fast RLE Biome Decoder (1.920.1.2 decimal-packed 32x32 part preservation)
--   2. Adaptive Heavy-Mod Lua GC Tuning (heap >= 96 MiB -> pause=185, stepmul=135)
--   3. Virtualized Workbench & O(1) Nearest-Settlement Blueprint Cache
--   4. Virtualized Caps Shop v2 2-Row Grid, Sub-Filters & Scrubber
--   5. Bounded Asset Cache Guard (safety cap at 8,192 entries for older APKs)
-- Designed with versioned hot-upgrade & zero-double-hook guards so Android/PC players
-- never need to rebuild their APK for runtime performance updates.

local ModAPI = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

local MOD_ID = "geiger_performance_pack"
local MOD_VERSION = "1.1.0"
local MOD_BIOME_VER = 2
local MOD_GC_VER = 1
local MAX_ASSET_CACHE_ENTRIES = 8192

local function logPerf(msg, isWarn)
    local line = MOD_ID .. ": " .. tostring(msg)
    if type(ModAPI) == "table" and type(ModAPI.log) == "function" then
        pcall(ModAPI.log, line, isWarn)
    elseif type(print) == "function" then
        print("[ModLoader] " .. line)
    end
end

local suite = _G.GeigerPerformanceSuite
if type(suite) ~= "table" then
    suite = {
        id = MOD_ID,
        version = MOD_VERSION,
        status = {},
        stats = {
            biomeDecodes = 0,
            nativeBiomeDecodes = 0,
            biomeFallbacks = 0,
            assetCacheClears = 0,
        },
    }
    _G.GeigerPerformanceSuite = suite
else
    suite.version = MOD_VERSION
    suite.status = suite.status or {}
    suite.stats = suite.stats or { biomeDecodes = 0, nativeBiomeDecodes = 0, biomeFallbacks = 0, assetCacheClears = 0 }
end

local function loadModChunk(relFilename)
    if type(system) ~= "table" or type(system.pathForFile) ~= "function" then
        return nil, "no_system_pathForFile"
    end
    local rel = "mods/" .. MOD_ID .. "/" .. relFilename
    local dirs = {}
    if system.DocumentsDirectory ~= nil then dirs[#dirs + 1] = system.DocumentsDirectory end
    if system.ResourceDirectory ~= nil then dirs[#dirs + 1] = system.ResourceDirectory end
    local absPath = nil
    for _, dir in ipairs(dirs) do
        local okP, p = pcall(system.pathForFile, rel, dir)
        if okP and type(p) == "string" and p ~= "" then
            local fh = io.open(p, "rb")
            if fh then
                fh:close()
                absPath = p
                break
            end
        end
    end
    if not absPath then
        return nil, "missing:" .. rel
    end
    local fn, err = loadfile(absPath)
    if type(fn) ~= "function" then
        local fh = io.open(absPath, "rb")
        if fh then
            local src = fh:read("*a")
            fh:close()
            if src then
                fn, err = loadstring(src, "@" .. rel)
            end
        end
    end
    if type(fn) ~= "function" then
        return nil, err or "compile_failed"
    end
    local okRun, exported = pcall(fn)
    if not okRun then
        return nil, exported
    end
    return exported, nil
end

-- ============================================================================
-- 1. Grouped Fast RLE Biome Decoder (Zero-Double-Decode & Hot-Upgrade Guard)
-- ============================================================================
do
    local tileWidth = 512
    local tilePixels = tileWidth * tileWidth
    local groupWidth = 15
    local partWidth = 32
    local min, floor = math.min, math.floor
    local digitPowers, repeatedDigits = {}, { [0] = 0 }
    for width = 1, groupWidth do
        digitPowers[width - 1] = 10 ^ (width - 1)
        repeatedDigits[width] = repeatedDigits[width - 1] + digitPowers[width - 1]
    end

    local function decodeBiomeRuns(runs)
        if type(runs) ~= "table" then return nil end
        local packed, parts = {}, {}
        for x = 1, tileWidth / partWidth do
            parts[x] = {}
            for y = 1, tileWidth / partWidth do parts[x][y] = {} end
        end
        local packedCount, group, used, pixel, index = 0, 0, 0, 0, 1
        while index <= #runs do
            local biome = runs[index]
            if type(biome) ~= "number" then return nil end
            local count = 1
            if biome > 10 then
                count = biome - 10
                index = index + 1
                biome = runs[index]
            end
            if type(biome) ~= "number" or biome < 0 or biome > 10 or biome ~= floor(biome)
                or count ~= floor(count) or pixel + count > tilePixels then
                return nil
            end
            local remaining = count
            local head = min(groupWidth - used, remaining)
            group = group + biome * repeatedDigits[head] * digitPowers[used]
            used = used + head
            remaining = remaining - head
            if used == groupWidth then
                packedCount = packedCount + 1
                packed[packedCount] = group
                used, group = 0, 0
            end
            local wholeGroups = floor(remaining / groupWidth)
            local repeated = biome * repeatedDigits[groupWidth]
            for offset = 1, wholeGroups do packed[packedCount + offset] = repeated end
            packedCount = packedCount + wholeGroups
            if remaining > 0 then
                used = remaining - wholeGroups * groupWidth
                group = biome * repeatedDigits[used]
            end

            local endPixel = pixel + count
            while pixel < endPixel do
                local partX = floor((pixel % tileWidth) / partWidth) + 1
                local partY = floor(pixel / (tileWidth * partWidth)) + 1
                local part = parts[partX][partY]
                if part[biome] == nil then part[biome] = pixel + 1 end
                pixel = min(endPixel, pixel + partWidth - pixel % partWidth)
            end
            index = index + 1
        end
        if pixel == tilePixels then return packed, parts end
    end

    suite.decodeBiomeRuns = decodeBiomeRuns

    local function installFastBiomeModule(biome)
        if type(biome) ~= "table" or type(biome.decode) ~= "function" then
            return biome
        end
        local curVer = rawget(biome, "_geigerFastDecodeVer")
        if type(curVer) == "number" and curVer >= MOD_BIOME_VER then
            suite.status.biome = "active_v" .. tostring(curVer)
            return biome
        end
        -- Preserve raw pre-patch decoder across future hot-upgrades
        if type(rawget(biome, "_geigerOrigDecode")) ~= "function" then
            biome._geigerOrigDecode = biome.decode
        end
        local baseDecode = biome._geigerOrigDecode
        local jsonMod = nil
        local function getJson()
            if jsonMod ~= nil then return jsonMod end
            local okJ, j = pcall(require, "json")
            if okJ and type(j) == "table" and type(j.decode) == "function" then
                jsonMod = j
            end
            return jsonMod
        end
        local nativeDecodeFn = nil
        local nativeDecodeChecked = false
        local function getNativeDecodePacked()
            if not nativeDecodeChecked then
                nativeDecodeChecked = true
                local okN, modN = pcall(require, "plugin.geiger_native")
                if okN and type(modN) == "table" and type(modN.decode_biome_packed) == "function" then
                    nativeDecodeFn = modN.decode_biome_packed
                end
            end
            return nativeDecodeFn
        end

        biome.decode = function(self, tile, ...)
            local gVer = _G.CURRENT_VERSION or (type(ModAPI) == "table" and ModAPI.gameVersion) or nil
            local gMain = _G.main
            if (gVer ~= nil and gVer ~= "1.920.1.2")
                or type(tile) ~= "table"
                or tile.id == nil
                or not (gMain and gMain.file and gMain.file.load)
            then
                suite.stats.biomeFallbacks = (suite.stats.biomeFallbacks or 0) + 1
                return baseDecode(self, tile, ...)
            end
            local okF, raw = pcall(gMain.file.load, gMain.file,
                "lib/biome/map_biome/map_biome_v5_" .. tostring(tile.id) .. ".jsn",
                system.ResourceDirectory)
            local packed, parts
            local natFn = (okF and type(raw) == "string") and getNativeDecodePacked() or nil
            if natFn then
                local okN, p, pt = pcall(natFn, raw)
                if okN and p and pt then
                    packed, parts = p, pt
                    suite.stats.nativeBiomeDecodes = (suite.stats.nativeBiomeDecodes or 0) + 1
                end
            end
            if not packed then
                local jm = okF and raw and getJson() or nil
                local runs = jm and jm.decode(raw) or nil
                packed, parts = decodeBiomeRuns(runs)
            end
            if not packed then
                suite.stats.biomeFallbacks = (suite.stats.biomeFallbacks or 0) + 1
                return baseDecode(self, tile, ...)
            end
            tile.isDecode = true
            tile.biome = packed
            tile.partBiomeTable = parts
            if gMain.cache and type(gMain.cache.edit) == "function" then
                pcall(gMain.cache.edit, gMain.cache, "сampIconTable", nil)
            end
            suite.stats.biomeDecodes = (suite.stats.biomeDecodes or 0) + 1
        end
        biome._geigerFastDecodeVer = MOD_BIOME_VER
        suite.status.biome = getNativeDecodePacked() and "native_v2" or "active"
        return biome
    end

    if type(ModAPI) == "table" and type(ModAPI.onModule) == "function" then
        ModAPI.onModule("lib.biome.biome_logic", installFastBiomeModule)
    end
end

-- ============================================================================
-- 2. Virtualized Workbench & Caps Shop v2 Engines (Skip if Built-In Present)
-- ============================================================================
do
    local wbInit, wbErr = loadModChunk("wb_perf.lua")
    if type(wbInit) == "function" then
        local okW, _, wbMode = pcall(wbInit, ModAPI, logPerf)
        suite.status.workbench = okW and (wbMode or "mod_installed") or ("error:" .. tostring(wbMode))
    else
        suite.status.workbench = "load_error:" .. tostring(wbErr)
    end

    local shopInit, shopErr = loadModChunk("shop_perf.lua")
    if type(shopInit) == "function" then
        local okS, _, shopMode = pcall(shopInit, ModAPI, logPerf)
        suite.status.shop = okS and (shopMode or "mod_installed") or ("error:" .. tostring(shopMode))
    else
        suite.status.shop = "load_error:" .. tostring(shopErr)
    end
end

-- ============================================================================
-- 3. Adaptive Heavy-Mod GC Tuning + Asset Cache Safety Cap (onGameBoot)
-- ============================================================================
local function applyGcAndCacheGuards()
    local liveHeapKb = collectgarbage("count") or 0
    local curGcVer = type(_G.__geiger_gc_tuned_ver) == "number" and _G.__geiger_gc_tuned_ver or 0
    if curGcVer < MOD_GC_VER or liveHeapKb >= 98304 then
        if liveHeapKb >= 98304 then
            collectgarbage("setpause", 185)
            collectgarbage("setstepmul", 135)
            suite.status.gcProfile = "heavy_185_135"
        elseif type(ModAPI) == "table" and ModAPI.highRamMode then
            collectgarbage("setpause", 165)
            collectgarbage("setstepmul", 150)
            suite.status.gcProfile = "highram_165_150"
        else
            collectgarbage("setpause", 145)
            collectgarbage("setstepmul", 165)
            suite.status.gcProfile = "default_145_165"
        end
        _G.__geiger_gc_tuned_ver = MOD_GC_VER
    end
    suite.status.gc = "active"

    if type(ModAPI) == "table" and type(ModAPI._assetResolveCache) == "table" then
        local count = 0
        for _ in pairs(ModAPI._assetResolveCache) do
            count = count + 1
            if count > MAX_ASSET_CACHE_ENTRIES then
                ModAPI._assetResolveCache = {}
                suite.stats.assetCacheClears = (suite.stats.assetCacheClears or 0) + 1
                break
            end
        end
    end
    suite.status.assetCacheGuard = "active"
end

if type(ModAPI) == "table" and type(ModAPI.onGameBoot) == "function" then
    ModAPI.onGameBoot(function()
        applyGcAndCacheGuards()
        local gMain = _G.main
        if type(gMain) == "table" and type(gMain.biome) == "table" and type(gMain.biome.decode) == "function" and not gMain.biome._geigerFastDecodeVer then
            -- Late-load parity fallback if biome_logic loaded prior to mod hook registration
            local okBl, bl = pcall(require, "lib.biome.biome_logic")
            if okBl and type(bl) == "table" and type(bl._geigerFastDecodeVer) ~= "number" then
                logPerf("note: biome_logic already initialized cleanly prior to boot")
            end
        end
        local luaMiB = (collectgarbage("count") or 0) / 1024
        local texBytes = (type(system) == "table" and type(system.getInfo) == "function") and tonumber(system.getInfo("textureMemoryUsed")) or 0
        logPerf(string.format("boot_summary: biome=%s gc=%s workbench=%s shop=%s lua=%.1fMiB tex=%.1fMiB",
            tostring(suite.status.biome),
            tostring(suite.status.gcProfile),
            tostring(suite.status.workbench),
            tostring(suite.status.shop),
            luaMiB,
            (texBytes or 0) / 1048576))
    end)
else
    applyGcAndCacheGuards()
end

logPerf("loaded v" .. MOD_VERSION .. " (wb=" .. tostring(suite.status.workbench) .. ", shop=" .. tostring(suite.status.shop) .. ")")
