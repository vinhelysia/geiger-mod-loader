-- Geiger Performance Suite. This mod is the release source for portable runtime optimizations.

local ModAPI = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

local MOD_ID = "geiger_performance_pack"
local MOD_VERSION = "1.4.1"
local MOD_BIOME_VER = 5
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
    local partsPerSide = tileWidth / partWidth
    local segmentsPerPartRow = tileWidth
    local floor = math.floor
    local digitPowers, repeatedDigits = {}, { [0] = 0 }
    for width = 1, groupWidth do
        digitPowers[width - 1] = 10 ^ (width - 1)
        repeatedDigits[width] = repeatedDigits[width - 1] + digitPowers[width - 1]
    end

    local function decodeBiomeRuns(runs)
        if type(runs) ~= "table" then return nil end
        local packed, parts = {}, {}
        for x = 1, partsPerSide do
            parts[x] = {}
            for y = 1, partsPerSide do parts[x][y] = {} end
        end
        local packedCount, group, used, pixel, index = 0, 0, 0, 0, 1
        local length = #runs
        local part, boundary = parts[1][1], partWidth
        while index <= length do
            local biome = runs[index]
            if type(biome) ~= "number" then return nil end
            local count = 1
            if biome > 10 then
                count = biome - 10
                if count ~= floor(count) then return nil end
                index = index + 1
                biome = runs[index]
                if type(biome) ~= "number" or biome > 10 then return nil end
            end
            local endPixel = pixel + count
            if biome < 0 or biome ~= floor(biome) or endPixel > tilePixels then
                return nil
            end
            local head = groupWidth - used
            if head > count then head = count end
            group = group + biome * repeatedDigits[head] * digitPowers[used]
            used = used + head
            if used == groupWidth then
                packedCount = packedCount + 1
                packed[packedCount] = group
                used, group = 0, 0
                local remaining = count - head
                if remaining >= groupWidth then
                    local wholeGroups = floor(remaining / groupWidth)
                    local repeated = biome * repeatedDigits[groupWidth]
                    for offset = 1, wholeGroups do packed[packedCount + offset] = repeated end
                    packedCount = packedCount + wholeGroups
                    remaining = remaining - wholeGroups * groupWidth
                end
                used = remaining
                group = biome * repeatedDigits[used]
            end

            -- Most runs share a 32-pixel segment with their predecessor.
            -- Advance the cursor only at a boundary, including an exact end.
            if part[biome] == nil then part[biome] = pixel + 1 end
            while boundary <= endPixel and boundary < tilePixels do
                local segment = boundary / partWidth
                part = parts[segment % partsPerSide + 1][floor(segment / segmentsPerPartRow) + 1]
                if boundary < endPixel and part[biome] == nil then part[biome] = boundary + 1 end
                boundary = boundary + partWidth
            end
            pixel = endPixel
            index = index + 1
        end
        if pixel == tilePixels then return packed, parts end
    end

    suite.decodeBiomeRuns = decodeBiomeRuns

    local nativeDecodeFn = nil
    local nativeDecodeChecked = false
    local function getNativeDecodePacked()
        if not nativeDecodeChecked then
            nativeDecodeChecked = true
            local ok, plugin = pcall(require, "plugin.geiger_native")
            if ok and type(plugin) == "table" and type(plugin.decode_biome_packed) == "function" then
                nativeDecodeFn = plugin.decode_biome_packed
            end
        end
        return nativeDecodeFn
    end

    local KNOWN_BIOME_BUILDS = {
        ["1.920.1.2"] = true,
        ["1.922.3.5"] = true,
        ["1.923.1.1"] = true,
    }

    local function isBiomeV5Compatible(origFn)
        local gVer = _G.CURRENT_VERSION or (type(ModAPI) == "table" and ModAPI.gameVersion) or nil
        if type(gVer) == "string" and KNOWN_BIOME_BUILDS[gVer] then
            return true
        end
        if type(string.dump) == "function" and type(origFn) == "function" then
            local okD, dumped = pcall(string.dump, origFn)
            if okD and type(dumped) == "string" then
                return string.find(dumped, "map_biome_v5_", 1, true) ~= nil
                    and string.find(dumped, "partBiomeTable", 1, true) ~= nil
                    and string.find(dumped, "isDecode", 1, true) ~= nil
            end
        end
        return false
    end

    local function installFastBiomeModule(biome)
        if type(biome) ~= "table" or type(biome.decode) ~= "function" then
            return biome
        end
        local curVer = rawget(biome, "_geigerFastDecodeVer")
        if type(curVer) == "number" and curVer >= MOD_BIOME_VER then
            suite.status.biome = getNativeDecodePacked() and "native_v2" or ("lua_v" .. tostring(curVer))
            return biome
        end
        -- Preserve raw pre-patch decoder across future hot-upgrades
        if type(rawget(biome, "_geigerOrigDecode")) ~= "function" then
            biome._geigerOrigDecode = biome.decode
        end
        local baseDecode = biome._geigerOrigDecode
        local cachedCompat = nil
        local jsonMod = nil
        local function getJson()
            if jsonMod ~= nil then return jsonMod end
            local okJ, j = pcall(require, "json")
            if okJ and type(j) == "table" and type(j.decode) == "function" then
                jsonMod = j
            end
            return jsonMod
        end
        biome.decode = function(self, tile, ...)
            if cachedCompat == nil then
                cachedCompat = isBiomeV5Compatible(baseDecode)
            end
            local gMain = _G.main
            if not cachedCompat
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
        suite.status.biome = getNativeDecodePacked() and "native_v2" or "lua_v4"
        return biome
    end

    if type(ModAPI) == "table" and type(ModAPI.onModule) == "function" then
        ModAPI.onModule("lib.biome.biome_logic", installFastBiomeModule)
    end
    local loadedBiome = package.loaded["lib.biome.biome_logic"]
    if type(loadedBiome) == "table" then
        installFastBiomeModule(loadedBiome)
    end
end

-- ============================================================================
-- 2. Virtualized Workbench & Caps Shop v2 Engines (Skip if Built-In Present)
-- ============================================================================
local function installUiEngine(filename, builtIn, version)
    if type(builtIn) == "table" and type(builtIn.version) == "number" and builtIn.version >= version then
        return "builtin_active"
    end
    local install, loadErr = loadModChunk(filename)
    if type(install) ~= "function" then
        return "load_error:" .. tostring(loadErr)
    end
    local ok, engineOrError, mode = pcall(install, ModAPI, logPerf)
    if not ok then return "error:" .. tostring(engineOrError) end
    return mode or "mod_installed"
end

-- Kill switch for the AES optimisation: set _G.GEIGER_PERF_DISABLE = { aes = true }
-- from any earlier-loading mod or the console to keep the vanilla path.
local function perfDisabled(name)
    local d = rawget(_G, "GEIGER_PERF_DISABLE")
    return type(d) == "table" and d[name] == true
end

suite.status.workbench = installUiEngine("wb_perf.lua", _G.__dayr_workbench_perf_v1, 1)
suite.status.shop = installUiEngine("shop_perf.lua", _G.__dayr_shop_v2_perf_v1, 2)

-- ============================================================================
-- 2b. Table-driven AES-256-CBC for the PC plugin.openssl shim (autosave hitch)
-- ============================================================================
-- Every autosave encrypts the whole save through the PC runtime's pure-Lua AES shim
-- (~4 ms per KB). With a heavy mod set the save is ~34 KB, so each autosave froze the
-- main thread for ~140 ms. aes_perf.lua produces byte-identical output (self-tested
-- against the shim at install) and leaves Android's native plugin untouched.
if perfDisabled("aes") then
    suite.status.aes = "disabled_by_flag"
else
    local install, loadErr = loadModChunk("aes_perf.lua")
    if type(install) ~= "function" then
        suite.status.aes = "load_error:" .. tostring(loadErr)
    else
        local ok, mode, detail, stats = pcall(install, ModAPI, logPerf)
        if not ok then
            suite.status.aes = "error:" .. tostring(mode)
        elseif mode == nil then
            suite.status.aes = "skipped:" .. tostring(detail)
        else
            suite.status.aes = tostring(mode)
            suite.aesStats = stats
        end
    end
end
logPerf("aes: " .. tostring(suite.status.aes))

-- ============================================================================
-- 2c. Battle-start full collect deferral (main.battle.start -> gc_perf.lua)
-- ============================================================================
if perfDisabled("gc_collect") then
    suite.status.gcCollect = "disabled_by_flag"
else
    local install, loadErr = loadModChunk("gc_perf.lua")
    if type(install) ~= "function" then
        suite.status.gcCollect = "load_error:" .. tostring(loadErr)
    else
        local ok, mode, detail = pcall(install, ModAPI, logPerf, suite)
        if not ok then
            suite.status.gcCollect = "error:" .. tostring(mode)
        elseif mode == nil then
            suite.status.gcCollect = "skipped:" .. tostring(detail)
        else
            suite.status.gcCollect = tostring(mode)
        end
    end
end
logPerf("gc_collect: " .. tostring(suite.status.gcCollect))

-- ============================================================================
-- 2d. Map tile update memoization (lib.map.map priv.updateQuadPart -> map_perf.lua)
-- ============================================================================
if perfDisabled("map_memo") then
    suite.status.mapMemo = "disabled_by_flag"
else
    local install, loadErr = loadModChunk("map_perf.lua")
    if type(install) ~= "function" then
        suite.status.mapMemo = "load_error:" .. tostring(loadErr)
    else
        local ok, mode, detail = pcall(install, ModAPI, logPerf, suite)
        if not ok then
            suite.status.mapMemo = "error:" .. tostring(mode)
        elseif mode == nil then
            suite.status.mapMemo = "skipped:" .. tostring(detail)
        else
            suite.status.mapMemo = tostring(mode)
        end
    end
end
logPerf("map_memo: " .. tostring(suite.status.mapMemo))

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
        local luaMiB = (collectgarbage("count") or 0) / 1024
        local texBytes = (type(system) == "table" and type(system.getInfo) == "function") and tonumber(system.getInfo("textureMemoryUsed")) or 0
        logPerf(string.format("boot_summary: biome=%s aes=%s gc=%s workbench=%s shop=%s lua=%.1fMiB tex=%.1fMiB",
            tostring(suite.status.biome),
            tostring(suite.status.aes),
            tostring(suite.status.gcProfile),
            tostring(suite.status.workbench),
            tostring(suite.status.shop),
            luaMiB,
            (texBytes or 0) / 1048576))
    end)
else
    applyGcAndCacheGuards()
end

-- ============================================================================
-- 4. Opt-in Performance Probe (off unless _G.GEIGER_PERF_PROBE or flag file)
-- ============================================================================
do
    local probeChunk, probeErr = loadModChunk("perf_probe.lua")
    if type(probeChunk) == "function" then
        local ok, probeMode = pcall(probeChunk, ModAPI, logPerf, suite)
        if ok then
            suite.status.probe = tostring(probeMode)
        else
            suite.status.probe = "error:" .. tostring(probeMode)
        end
    else
        suite.status.probe = "load_error:" .. tostring(probeErr)
    end
    if suite.status.probe == "on" then
        logPerf("perf probe enabled")
    end
end

logPerf("loaded v" .. MOD_VERSION .. " (wb=" .. tostring(suite.status.workbench) .. ", shop=" .. tostring(suite.status.shop) .. ")")
