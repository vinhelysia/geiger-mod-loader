-- Opt-in runtime probe for the Geiger Performance Suite.
-- Off unless _G.GEIGER_PERF_PROBE == true, env DAYR_GEIGER_PERF_PROBE=1, or Documents/geiger_perf_probe.flag exists.
-- Records frame percentiles, GC collect cost/callers, map tile updates, quest arrow
-- list calls and save durations, writing one JSON summary every 10 s and on exit.

local function probeFlagFileExists()
    if type(system) ~= "table" or type(system.pathForFile) ~= "function" or system.DocumentsDirectory == nil then
        return false
    end
    local ok, path = pcall(system.pathForFile, "geiger_perf_probe.flag", system.DocumentsDirectory)
    if not ok or type(path) ~= "string" or path == "" then
        return false
    end
    local fh = io.open(path, "rb")
    if fh then
        fh:close()
        return true
    end
    return false
end

local function probeEnvEnabled()
    if type(os) ~= "table" or type(os.getenv) ~= "function" then
        return false
    end
    local ok, value = pcall(os.getenv, "DAYR_GEIGER_PERF_PROBE")
    return ok and value == "1"
end

local function probeEnabled()
    return rawget(_G, "GEIGER_PERF_PROBE") == true or probeEnvEnabled() or probeFlagFileExists()
end

local function jsonString(value)
    local s = tostring(value)
    s = s:gsub("\\", "\\\\")
    s = s:gsub('"', '\\"')
    s = s:gsub("\r", "\\r")
    s = s:gsub("\n", "\\n")
    s = s:gsub("\t", "\\t")
    return '"' .. s .. '"'
end

local function fmt(value)
    if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
        return "0"
    end
    return string.format("%.2f", value)
end

local function histPercentile(hist, total, fraction)
    if total <= 0 then
        return 0
    end
    local target = math.ceil(total * fraction - 1e-9)
    if target < 1 then
        target = 1
    end
    local running = 0
    for ms = 0, 1000 do
        local count = hist[ms]
        if count and count > 0 then
            running = running + count
            if running >= target then
                return ms
            end
        end
    end
    return 1000
end

return function(ModAPI, logPerf, suite)
    if type(suite) ~= "table" then
        return "off"
    end
    if type(suite.enablePerfProbe) == "function" then
        return suite.status and suite.status.probe or "off"
    end

    local installed = false

    local function installProbe()
        local Runtime = rawget(_G, "Runtime")
        if type(Runtime) ~= "table" or type(Runtime.addEventListener) ~= "function" then
            return false, "no_runtime"
        end
        local rawCollectGarbage = _G.collectgarbage
        if type(rawCollectGarbage) ~= "function" then
            return false, "no_collectgarbage"
        end
        local rawGetInfo = type(debug) == "table" and debug.getinfo or nil
        local rawGetUpvalue = type(debug) == "table" and debug.getupvalue or nil
        local pathForFile = type(system) == "table" and system.pathForFile or nil
        local docsDir = type(system) == "table" and system.DocumentsDirectory or nil

        local startMs = system.getTimer()
        local lastFrameMs = nil
        local lastHeapMs = startMs
        local lastReportMs = startMs

        local winHist, totalHist = {}, {}
        for ms = 0, 1000 do
            winHist[ms] = 0
            totalHist[ms] = 0
        end

        local winFrames, winWorstMs, winOver33Ms = 0, 0, 0
        local totalFrames, totalWorstMs, totalOver33Ms = 0, 0, 0

        local lastHeapKB = 0
        local winHeapMin, winHeapMax, winHeapSum, winHeapCount = nil, nil, 0, 0
        local totalHeapMin, totalHeapMax, totalHeapSum, totalHeapCount = nil, nil, 0, 0

        local winGcCalls, winGcMs, winGcMaxMs = 0, 0, 0
        local totalGcCalls, totalGcMs, totalGcMaxMs = 0, 0, 0
        local gcBySource = {}

        local winQuadCalls, winQuadRebuilds = 0, 0
        local totalQuadCalls, totalQuadRebuilds = 0, 0

        local winArrowCalls, winArrowFrames, winArrowMaxPerFrame = 0, 0, 0
        local totalArrowCalls, totalArrowMaxPerFrame, arrowFrameCalls = 0, 0, 0
        local winArrowMs, winArrowMaxCallMs, winArrowMaxFrameMs, arrowFrameMs = 0, 0, 0, 0
        local totalArrowMs, totalArrowMaxCallMs, totalArrowMaxFrameMs = 0, 0, 0
        local arrowTimerFn = system.getTimer
        local function arrowFinish(t0, ...)
            local dt = arrowTimerFn() - t0
            winArrowMs = winArrowMs + dt
            totalArrowMs = totalArrowMs + dt
            arrowFrameMs = arrowFrameMs + dt
            if dt > winArrowMaxCallMs then winArrowMaxCallMs = dt end
            if dt > totalArrowMaxCallMs then totalArrowMaxCallMs = dt end
            return ...
        end

        local function newCallStats()
            return {
                winCalls = 0, winMs = 0, winMaxMs = 0, winLastMs = 0,
                calls = 0, totalMs = 0, maxMs = 0,
            }
        end
        local saveStats = newCallStats()
        local savePlayerStats = newCallStats()

        -- Wrap collectgarbage so every full "collect" (or default no-arg collect) is timed.
        if not rawget(_G, "__geigerProbeCollectWrapped") then
            rawset(_G, "__geigerProbeCollectWrapped", true)
            _G.collectgarbage = function(...)
                local mode = ...
                if mode == "collect" or mode == nil then
                    local t0 = system.getTimer()
                    local result = rawCollectGarbage(...)
                    local dt = system.getTimer() - t0
                    winGcCalls = winGcCalls + 1
                    winGcMs = winGcMs + dt
                    if dt > winGcMaxMs then winGcMaxMs = dt end
                    totalGcCalls = totalGcCalls + 1
                    totalGcMs = totalGcMs + dt
                    if dt > totalGcMaxMs then totalGcMaxMs = dt end
                    local source = "?"
                    if rawGetInfo then
                        local info = rawGetInfo(2, "S")
                        if info and type(info.source) == "string" then
                            source = info.source
                        end
                    end
                    local entry = gcBySource[source]
                    if not entry then
                        entry = { calls = 0, ms = 0, maxMs = 0 }
                        gcBySource[source] = entry
                    end
                    entry.calls = entry.calls + 1
                    entry.ms = entry.ms + dt
                    if dt > entry.maxMs then entry.maxMs = dt end
                    return result
                end
                return rawCollectGarbage(...)
            end
        end

        local savedSaveFn, savedSavePlayerFn, savedQuestFn = nil, nil, nil
        local hookedQuadPriv = nil

        local function tryWrapMapPriv(tbl)
            if type(tbl) ~= "table" or type(rawGetUpvalue) ~= "function" then
                return false
            end
            local updateTiles = tbl.updateTiles
            if type(updateTiles) ~= "function" then
                return false
            end
            local ok, _, priv = pcall(rawGetUpvalue, updateTiles, 1)
            if not ok or type(priv) ~= "table" or type(priv.updateQuadPart) ~= "function" then
                return false
            end
            if priv == hookedQuadPriv then
                return true
            end
            local orig = priv.updateQuadPart
            priv.updateQuadPart = function(tile, quad, qx, qy, partIdx, ...)
                winQuadCalls = winQuadCalls + 1
                totalQuadCalls = totalQuadCalls + 1
                local part = type(quad) == "table" and type(quad.partList) == "table" and quad.partList[partIdx] or nil
                local oldFill = type(part) == "table" and type(part.bg) == "table" and part.bg.fill or nil
                local result = orig(tile, quad, qx, qy, partIdx, ...)
                local newFill = type(part) == "table" and type(part.bg) == "table" and part.bg.fill or nil
                if newFill ~= oldFill then
                    winQuadRebuilds = winQuadRebuilds + 1
                    totalQuadRebuilds = totalQuadRebuilds + 1
                end
                return result
            end
            hookedQuadPriv = priv
            return true
        end

        local function ensureHooks()
            local gMain = rawget(_G, "main")
            if type(gMain) ~= "table" then
                return false
            end
            local game = gMain.game
            if type(game) == "table" then
                local saveFn = game.save
                if type(saveFn) == "function" and saveFn ~= savedSaveFn then
                    local orig = saveFn
                    local stats = saveStats
                    local wrapped = function(selfObj, ...)
                        local t0 = system.getTimer()
                        local result = orig(selfObj, ...)
                        local dt = system.getTimer() - t0
                        stats.winCalls = stats.winCalls + 1
                        stats.winMs = stats.winMs + dt
                        stats.winLastMs = dt
                        if dt > stats.winMaxMs then stats.winMaxMs = dt end
                        stats.calls = stats.calls + 1
                        stats.totalMs = stats.totalMs + dt
                        if dt > stats.maxMs then stats.maxMs = dt end
                        return result
                    end
                    game.save = wrapped
                    savedSaveFn = wrapped
                end
                local savePlayerFn = game.savePlayerFile
                if type(savePlayerFn) == "function" and savePlayerFn ~= savedSavePlayerFn then
                    local orig = savePlayerFn
                    local stats = savePlayerStats
                    local wrapped = function(selfObj, ...)
                        local t0 = system.getTimer()
                        local result = orig(selfObj, ...)
                        local dt = system.getTimer() - t0
                        stats.winCalls = stats.winCalls + 1
                        stats.winMs = stats.winMs + dt
                        stats.winLastMs = dt
                        if dt > stats.winMaxMs then stats.winMaxMs = dt end
                        stats.calls = stats.calls + 1
                        stats.totalMs = stats.totalMs + dt
                        if dt > stats.maxMs then stats.maxMs = dt end
                        return result
                    end
                    game.savePlayerFile = wrapped
                    savedSavePlayerFn = wrapped
                end
            end
            local quest = gMain.quest
            if type(quest) == "table" then
                local arrowFn = quest.getArrowDataList
                if type(arrowFn) == "function" and arrowFn ~= savedQuestFn then
                    local orig = arrowFn
                    local wrapped = function(selfObj, ...)
                        arrowFrameCalls = arrowFrameCalls + 1
                        totalArrowCalls = totalArrowCalls + 1
                        local t0 = arrowTimerFn()
                        return arrowFinish(t0, orig(selfObj, ...))
                    end
                    quest.getArrowDataList = wrapped
                    savedQuestFn = wrapped
                end
            end
            local mapTbl = gMain.map
            if type(mapTbl) == "table" then
                tryWrapMapPriv(mapTbl)
            end
            return savedSaveFn ~= nil and savedQuestFn ~= nil and hookedQuadPriv ~= nil
        end

        local function statsJson(stats)
            local avgMs = stats.winCalls > 0 and (stats.winMs / stats.winCalls) or 0
            return string.format(
                '{"calls":%d,"totalMs":%s,"maxMs":%s,"lastMs":%s,"avgMs":%s,"allCalls":%d,"allTotalMs":%s,"allMaxMs":%s}',
                stats.winCalls, fmt(stats.winMs), fmt(stats.winMaxMs), fmt(stats.winLastMs), fmt(avgMs),
                stats.calls, fmt(stats.totalMs), fmt(stats.maxMs))
        end

        local function report(now, isFinal)
            local windowMs = now - lastReportMs
            lastReportMs = now
            if windowMs < 1 then windowMs = 1 end
            local windowSec = windowMs / 1000
            local elapsedSec = (now - startMs) / 1000

            if arrowFrameCalls > 0 then
                winArrowCalls = winArrowCalls + arrowFrameCalls
                if arrowFrameCalls > winArrowMaxPerFrame then winArrowMaxPerFrame = arrowFrameCalls end
                if arrowFrameCalls > totalArrowMaxPerFrame then totalArrowMaxPerFrame = arrowFrameCalls end
                arrowFrameCalls = 0
            end
            if arrowFrameMs > winArrowMaxFrameMs then winArrowMaxFrameMs = arrowFrameMs end
            if arrowFrameMs > totalArrowMaxFrameMs then totalArrowMaxFrameMs = arrowFrameMs end
            arrowFrameMs = 0

            local winWinHeapAvg = winHeapCount > 0 and (winHeapSum / winHeapCount) or lastHeapKB
            local totalHeapAvg = totalHeapCount > 0 and (totalHeapSum / totalHeapCount) or lastHeapKB
            local winArrowAvg = winArrowFrames > 0 and (winArrowCalls / winArrowFrames) or 0
            local gcAvgMs = totalGcCalls > 0 and (totalGcMs / totalGcCalls) or 0

            local parts = {}
            parts[#parts + 1] = '{"t":' .. fmt(elapsedSec)
            parts[#parts + 1] = ',"elapsedSec":' .. fmt(elapsedSec)
            parts[#parts + 1] = ',"windowSec":' .. fmt(windowSec)
            parts[#parts + 1] = ',"final":' .. (isFinal and "true" or "false")
            parts[#parts + 1] = ',"frames":{"count":' .. winFrames
                .. ',"p50Ms":' .. histPercentile(winHist, winFrames, 0.50)
                .. ',"p95Ms":' .. histPercentile(winHist, winFrames, 0.95)
                .. ',"p99Ms":' .. histPercentile(winHist, winFrames, 0.99)
                .. ',"worstMs":' .. fmt(winWorstMs)
                .. ',"over33Ms":' .. winOver33Ms .. '}'
            parts[#parts + 1] = ',"framesTotal":{"count":' .. totalFrames
                .. ',"p50Ms":' .. histPercentile(totalHist, totalFrames, 0.50)
                .. ',"p95Ms":' .. histPercentile(totalHist, totalFrames, 0.95)
                .. ',"p99Ms":' .. histPercentile(totalHist, totalFrames, 0.99)
                .. ',"worstMs":' .. fmt(totalWorstMs)
                .. ',"over33Ms":' .. totalOver33Ms .. '}'
            parts[#parts + 1] = ',"heapKB":{"last":' .. fmt(lastHeapKB)
                .. ',"min":' .. fmt(winHeapMin or lastHeapKB)
                .. ',"max":' .. fmt(winHeapMax or lastHeapKB)
                .. ',"avg":' .. fmt(winWinHeapAvg)
                .. ',"allMin":' .. fmt(totalHeapMin or lastHeapKB)
                .. ',"allMax":' .. fmt(totalHeapMax or lastHeapKB)
                .. ',"allAvg":' .. fmt(totalHeapAvg) .. '}'
            parts[#parts + 1] = ',"gc":{"calls":' .. winGcCalls
                .. ',"totalMs":' .. fmt(winGcMs)
                .. ',"maxMs":' .. fmt(winGcMaxMs)
                .. ',"allCalls":' .. totalGcCalls
                .. ',"allTotalMs":' .. fmt(totalGcMs)
                .. ',"allMaxMs":' .. fmt(totalGcMaxMs)
                .. ',"allAvgMs":' .. fmt(gcAvgMs)
                .. ',"bySource":{'
            local first = true
            for source, entry in pairs(gcBySource) do
                if not first then
                    parts[#parts + 1] = ","
                end
                first = false
                parts[#parts + 1] = jsonString(source) .. ':{"calls":' .. entry.calls
                    .. ',"totalMs":' .. fmt(entry.ms)
                    .. ',"maxMs":' .. fmt(entry.maxMs) .. "}"
            end
            parts[#parts + 1] = '}}'
            parts[#parts + 1] = ',"quad":{"calls":' .. winQuadCalls
                .. ',"rebuilds":' .. winQuadRebuilds
                .. ',"callsPerSec":' .. fmt(winQuadCalls / windowSec)
                .. ',"rebuildsPerSec":' .. fmt(winQuadRebuilds / windowSec)
                .. ',"allCalls":' .. totalQuadCalls
                .. ',"allRebuilds":' .. totalQuadRebuilds .. '}'
            local mapMemoStats = type(suite.mapMemoStats) == "table" and suite.mapMemoStats or nil
            parts[#parts + 1] = ',"mapMemo":{"hits":' .. (mapMemoStats and mapMemoStats.hits or 0)
                .. ',"misses":' .. (mapMemoStats and mapMemoStats.misses or 0)
                .. ',"wraps":' .. (mapMemoStats and mapMemoStats.wraps or 0) .. '}'
            parts[#parts + 1] = ',"arrow":{"calls":' .. winArrowCalls
                .. ',"frames":' .. winArrowFrames
                .. ',"callsPerFrame":' .. fmt(winArrowAvg)
                .. ',"maxCallsPerFrame":' .. winArrowMaxPerFrame
                .. ',"allCalls":' .. totalArrowCalls
                .. ',"allMaxCallsPerFrame":' .. totalArrowMaxPerFrame
                .. ',"totalMs":' .. fmt(winArrowMs)
                .. ',"msPerFrame":' .. fmt(winArrowFrames > 0 and (winArrowMs / winArrowFrames) or 0)
                .. ',"maxCallMs":' .. fmt(winArrowMaxCallMs)
                .. ',"maxFrameMs":' .. fmt(winArrowMaxFrameMs)
                .. ',"allTotalMs":' .. fmt(totalArrowMs)
                .. ',"allMaxCallMs":' .. fmt(totalArrowMaxCallMs)
                .. ',"allMaxFrameMs":' .. fmt(totalArrowMaxFrameMs) .. '}'
            local aesStats = type(suite.aesStats) == "table" and suite.aesStats or nil
            parts[#parts + 1] = ',"aes":{"status":"' .. (suite.status and suite.status.aes or "none")
                .. '","enc":' .. (aesStats and aesStats.enc or 0)
                .. ',"encMs":' .. fmt(aesStats and aesStats.encMs or 0)
                .. ',"native":"' .. (aesStats and tostring(aesStats.native) or "none")
                .. '","nativeEnc":' .. (aesStats and aesStats.nativeEnc or 0)
                .. ',"dec":' .. (aesStats and aesStats.dec or 0)
                .. ',"decMs":' .. fmt(aesStats and aesStats.decMs or 0)
                .. ',"fallbacks":' .. (aesStats and aesStats.fallbacks or 0) .. '}'
            parts[#parts + 1] = ',"save":' .. statsJson(saveStats)
            parts[#parts + 1] = ',"savePlayerFile":' .. statsJson(savePlayerStats)
            parts[#parts + 1] = '}'
            local json = table.concat(parts)

            if type(pathForFile) == "function" and docsDir ~= nil then
                local okPath, path = pcall(pathForFile, "geiger_perf_probe.json", docsDir)
                if okPath and type(path) == "string" and path ~= "" then
                    local fh = io.open(path, "w")
                    if fh then
                        fh:write(json)
                        fh:close()
                    end
                end
            end
            if type(logPerf) == "function" then
                pcall(logPerf, "probe: " .. json)
            end

            for ms = 0, 1000 do
                winHist[ms] = 0
            end
            winFrames, winWorstMs, winOver33Ms = 0, 0, 0
            winHeapMin, winHeapMax, winHeapSum, winHeapCount = nil, nil, 0, 0
            winGcCalls, winGcMs, winGcMaxMs = 0, 0, 0
            winQuadCalls, winQuadRebuilds = 0, 0
            winArrowCalls, winArrowFrames, winArrowMaxPerFrame = 0, 0, 0
            winArrowMs, winArrowMaxCallMs, winArrowMaxFrameMs = 0, 0, 0
            for _, stats in ipairs({ saveStats, savePlayerStats }) do
                stats.winCalls, stats.winMs, stats.winMaxMs, stats.winLastMs = 0, 0, 0, 0
            end
        end

        local hooksReady = false
        local function onFrame(event)
            local now = system.getTimer()
            if lastFrameMs ~= nil then
                local dt = now - lastFrameMs
                if dt < 0 then
                    dt = 0
                end
                winFrames = winFrames + 1
                totalFrames = totalFrames + 1
                if dt > 33 then
                    winOver33Ms = winOver33Ms + 1
                    totalOver33Ms = totalOver33Ms + 1
                end
                if dt > winWorstMs then winWorstMs = dt end
                if dt > totalWorstMs then totalWorstMs = dt end
                local bucket = math.ceil(dt)
                if bucket < 0 then
                    bucket = 0
                elseif bucket > 1000 then
                    bucket = 1000
                end
                winHist[bucket] = winHist[bucket] + 1
                totalHist[bucket] = totalHist[bucket] + 1
            end
            lastFrameMs = now

            winArrowCalls = winArrowCalls + arrowFrameCalls
            if arrowFrameCalls > winArrowMaxPerFrame then winArrowMaxPerFrame = arrowFrameCalls end
            if arrowFrameCalls > totalArrowMaxPerFrame then totalArrowMaxPerFrame = arrowFrameCalls end
            arrowFrameCalls = 0
            if arrowFrameMs > winArrowMaxFrameMs then winArrowMaxFrameMs = arrowFrameMs end
            if arrowFrameMs > totalArrowMaxFrameMs then totalArrowMaxFrameMs = arrowFrameMs end
            arrowFrameMs = 0
            winArrowFrames = winArrowFrames + 1

            if now - lastHeapMs >= 1000 then
                lastHeapMs = now
                local kb = rawCollectGarbage("count")
                if type(kb) ~= "number" then
                    kb = 0
                end
                lastHeapKB = kb
                if winHeapMin == nil or kb < winHeapMin then winHeapMin = kb end
                if winHeapMax == nil or kb > winHeapMax then winHeapMax = kb end
                winHeapSum = winHeapSum + kb
                winHeapCount = winHeapCount + 1
                if totalHeapMin == nil or kb < totalHeapMin then totalHeapMin = kb end
                if totalHeapMax == nil or kb > totalHeapMax then totalHeapMax = kb end
                totalHeapSum = totalHeapSum + kb
                totalHeapCount = totalHeapCount + 1
            end

            if now - lastReportMs >= 10000 then
                pcall(report, now, false)
            end

            if not hooksReady then
                hooksReady = ensureHooks()
            end
        end

        hooksReady = ensureHooks()
        Runtime:addEventListener("enterFrame", onFrame)
        Runtime:addEventListener("applicationExit", function()
            pcall(report, system.getTimer(), true)
        end)
        if type(ModAPI) == "table" and type(ModAPI.onGameBoot) == "function" then
            ModAPI.onGameBoot(function()
                hooksReady = ensureHooks()
            end)
        end
        if type(ModAPI) == "table" and type(ModAPI.onModule) == "function" then
            ModAPI.onModule("lib.map.map", function(tbl)
                pcall(tryWrapMapPriv, tbl)
                local gMain = rawget(_G, "main")
                if type(gMain) == "table" and type(gMain.map) == "table" then
                    pcall(tryWrapMapPriv, gMain.map)
                end
                return tbl
            end)
        end
        return true
    end

    local function enablePerfProbe()
        if installed then
            return true
        end
        if not probeEnabled() then
            return false
        end
        local ok, result, reason = pcall(installProbe)
        if not ok then
            suite.status.probe = "error:" .. tostring(result)
            return false
        end
        if not result then
            suite.status.probe = "error:" .. tostring(reason or "install_failed")
            return false
        end
        installed = true
        suite.status.probe = "on"
        return true
    end

    suite.enablePerfProbe = enablePerfProbe
    if enablePerfProbe() then
        return "on"
    end
    return suite.status.probe or "off"
end
