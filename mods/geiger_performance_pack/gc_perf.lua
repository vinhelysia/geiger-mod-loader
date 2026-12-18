-- Battle-start GC deferral for the Geiger Performance Suite.
-- lib.battle.battle_master installs main.battle.start from its main chunk
-- (function <?:502,555> at bytecode 00BCAC18, build 1.922.3.5). Bytecode 45-47
-- calls collectgarbage("collect") synchronously during battle load, which
-- blocks the main thread for ~90-185 ms. Only that call is converted into an
-- incremental Lua 5.1 "step" cycle: up to 4 ms inline, then <= 1.5 ms per
-- enterFrame until the cycle completes, with the listener removed afterwards.
-- All other collectgarbage calls (other modes, non-battle callers, boot-time
-- collects) pass through to the original function unchanged.

return function(ModAPI, logPerf, suite)
    if type(suite) ~= "table" then
        return nil, "no_suite"
    end
    if rawget(_G, "__geigerGcCollectWrapped") == true and type(suite._origCollectGarbage) == "function" then
        return "already_active"
    end
    local orig = _G.collectgarbage
    if type(orig) ~= "function" then
        return nil, "no_collectgarbage"
    end
    if type(debug) ~= "table" or type(debug.getinfo) ~= "function" then
        return nil, "no_debug_getinfo"
    end
    if type(system) ~= "table" or type(system.getTimer) ~= "function" then
        return nil, "no_system_timer"
    end

    -- Solar2D loads CAR chunks with debug source "=?", so the battle_master
    -- chunk is identified by that source plus the line span of the function
    -- that issues the collect (main.battle.start). Outer wrappers (the perf
    -- probe, other instrumentation) push the caller frame deeper, so walk the
    -- stack within a small bound and match any frame.
    local BATTLE_MASTER_SOURCE = "=?"
    local BATTLE_MASTER_LINEDEF = 502
    local BATTLE_MASTER_LASTLINE = 555
    local MAX_CALLER_DEPTH = 10

    local function isBattleMasterCaller()
        for level = 2, MAX_CALLER_DEPTH do
            local info = debug.getinfo(level, "S")
            if not info then
                return false
            end
            if info.source == BATTLE_MASTER_SOURCE
                and info.linedefined == BATTLE_MASTER_LINEDEF
                and info.lastlinedefined == BATTLE_MASTER_LASTLINE
            then
                return true
            end
        end
        return false
    end

    local INLINE_BUDGET_MS = 4
    local FRAME_BUDGET_MS = 1.5
    local platformTag = "unknown"
    do
        local okP, plat = pcall(system.getInfo, "platform")
        if okP and type(plat) == "string" and plat ~= "" then
            platformTag = string.lower(plat)
        end
        if platformTag ~= "android" then
            local okN, pname = pcall(system.getInfo, "platformName")
            if okN and type(pname) == "string" and string.lower(pname) == "android" then
                platformTag = "android"
            end
        end
    end
    if platformTag == "android" then
        -- Phone CPUs are several times slower than the PC test host, and automatic
        -- GC stays paused between slices until the cycle ends. A doubled slice keeps
        -- the deferred cycle close to the PC wall time (about 1-2 s measured there).
        FRAME_BUDGET_MS = 3
    end
    local FULL_COLLECT_KB = 1400 * 1024
    local STEP_UNITS = 1
    -- Lua 5.1 luaB_collectgarbage returns number 0 for "collect" and no-arg collect.
    local COLLECT_RETURN = 0

    local stats = {
        intercepted = 0,
        deferred = 0,
        fullCollects = 0,
        steps = 0,
        frameSlices = 0,
        platform = platformTag,
        frameBudgetMs = FRAME_BUDGET_MS,
        lastCycleFrames = 0,
        lastCycleWallMs = 0,
        lastCycleWorkMs = 0,
    }
    suite.gcCollectStats = stats

    -- Per deferred cycle, reported once when the cycle completes.
    local cycleStartMs = 0
    local cycleFrames = 0
    local cycleWorkMs = 0

    local function reportCycle()
        stats.lastCycleFrames = cycleFrames
        stats.lastCycleWallMs = system.getTimer() - cycleStartMs
        stats.lastCycleWorkMs = cycleWorkMs
        if type(logPerf) == "function" then
            pcall(logPerf, string.format(
                "gc_collect: deferred cycle done in %d frames, %.0f ms wall, %.1f ms GC work (%s, %.1f ms/frame)",
                cycleFrames, stats.lastCycleWallMs, cycleWorkMs, platformTag, FRAME_BUDGET_MS))
        end
    end

    local stepperInstalled = false
    local onStepFrame

    local function cancelStepper()
        if not stepperInstalled then
            return
        end
        stepperInstalled = false
        local Runtime = rawget(_G, "Runtime")
        if type(Runtime) == "table" and type(Runtime.removeEventListener) == "function" then
            pcall(Runtime.removeEventListener, Runtime, "enterFrame", onStepFrame)
        end
    end

    local function runSlice(budgetMs)
        local deadline = system.getTimer() + budgetMs
        local done = orig("step", STEP_UNITS)
        stats.steps = stats.steps + 1
        if done then
            return true
        end
        while system.getTimer() < deadline do
            done = orig("step", STEP_UNITS)
            stats.steps = stats.steps + 1
            if done then
                return true
            end
        end
        return false
    end

    onStepFrame = function()
        stats.frameSlices = stats.frameSlices + 1
        cycleFrames = cycleFrames + 1
        local t0 = system.getTimer()
        local ok, done = pcall(runSlice, FRAME_BUDGET_MS)
        cycleWorkMs = cycleWorkMs + (system.getTimer() - t0)
        if not ok then
            cancelStepper()
            pcall(orig, "collect")
            return
        end
        if done then
            cancelStepper()
            reportCycle()
            return
        end
        -- Keep automatic GC from finishing or restarting the cycle between slices.
        orig("stop")
    end

    local function ensureStepper()
        if stepperInstalled then
            return true
        end
        local Runtime = rawget(_G, "Runtime")
        if type(Runtime) ~= "table" or type(Runtime.addEventListener) ~= "function" then
            return false
        end
        stepperInstalled = true
        Runtime:addEventListener("enterFrame", onStepFrame)
        return true
    end

    local function runCollect()
        stats.intercepted = stats.intercepted + 1
        local countKb = orig("count")
        if type(countKb) == "number" and countKb > FULL_COLLECT_KB then
            if stepperInstalled then
                cancelStepper()
            end
            stats.fullCollects = stats.fullCollects + 1
            orig("collect")
            return COLLECT_RETURN
        end
        local t0 = system.getTimer()
        local done = runSlice(INLINE_BUDGET_MS)
        local inlineMs = system.getTimer() - t0
        if done then
            if stepperInstalled then
                cancelStepper()
            end
            return COLLECT_RETURN
        end
        orig("stop")
        stats.deferred = stats.deferred + 1
        if not stepperInstalled then
            cycleStartMs = t0
            cycleFrames = 0
            cycleWorkMs = 0
        end
        cycleWorkMs = cycleWorkMs + inlineMs
        if not ensureStepper() then
            stats.fullCollects = stats.fullCollects + 1
            orig("collect")
        end
        return COLLECT_RETURN
    end

    suite._origCollectGarbage = orig
    rawset(_G, "__geigerGcCollectWrapped", true)
    _G.collectgarbage = function(...)
        local mode = ...
        if mode == nil or mode == "collect" then
            if isBattleMasterCaller() then
                return runCollect()
            end
            if stepperInstalled then
                -- A full collect elsewhere finishes the pending cycle and resets GC state.
                cancelStepper()
            end
        end
        return orig(...)
    end

    return string.format("active (%s, %.1f ms/frame)", platformTag, FRAME_BUDGET_MS)
end
