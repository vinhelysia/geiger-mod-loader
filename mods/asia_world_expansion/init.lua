-- East & Southeast Asia Continuous 16x18 World Expansion (ModLoader v4.0, Lua 5.1)
local ModAPI, modMeta = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end
local unpack = table.unpack or unpack

local MOD_ID = "asia_world_expansion"
local WORLD_W = 16
local WORLD_H = 18

-- Cross-platform & stripped-bytecode-safe sibling loader (ModAPI.compileLuaFile -> system.pathForFile -> modMeta/debug)
local function loadSibling(fname)
    local relModPath = "mods/" .. MOD_ID .. "/" .. fname
    if ModAPI and type(ModAPI.compileLuaFile) == "function" then
        local cachedFn = ModAPI.compileLuaFile(relModPath)
        if type(cachedFn) == "function" then
            local okRun, res = pcall(cachedFn)
            if okRun and res ~= nil then
                return res
            end
        end
    end

    local candidates = {}
    local seen = {}
    local function addCand(p)
        if type(p) == "string" and p ~= "" and not seen[p] then
            seen[p] = true
            candidates[#candidates + 1] = p
        end
    end

    if type(system) == "table" and type(system.pathForFile) == "function" then
        if system.DocumentsDirectory ~= nil then
            addCand(system.pathForFile(relModPath, system.DocumentsDirectory))
        end
        if system.ResourceDirectory ~= nil then
            addCand(system.pathForFile(relModPath, system.ResourceDirectory))
        end
    end

    if type(modMeta) == "table" then
        local d = modMeta.dir or modMeta.path or modMeta.root
        if type(d) == "string" and d ~= "" then
            addCand(string.gsub(d, "[/\\]+$", "") .. "/" .. fname)
        end
    end

    if debug and type(debug.getinfo) == "function" then
        local info = debug.getinfo(1, "S")
        local src = info and info.source
        if type(src) == "string" and string.sub(src, 1, 1) == "@" then
            local selfPath = string.gsub(string.sub(src, 2), "\\", "/")
            local dir = string.match(selfPath, "^(.*)/[^/]+$")
            if dir and dir ~= "" then
                addCand(dir .. "/" .. fname)
            end
        end
    end

    addCand(relModPath)
    addCand("dev_mods/" .. MOD_ID .. "/" .. fname)

    local lastErr = "file not found"
    for i = 1, #candidates do
        local path = candidates[i]
        local fh = io.open(path, "rb")
        if fh then
            local code = fh:read("*a")
            fh:close()
            if type(code) == "string" then
                if string.sub(code, 1, 3) == "\239\187\191" then
                    code = string.sub(code, 4)
                end
                local fn, err = loadstring(code, "@" .. path)
                if type(fn) == "function" then
                    local okRun, res = pcall(fn)
                    if okRun then
                        return res
                    end
                    lastErr = tostring(res)
                else
                    lastErr = tostring(err)
                end
            end
        end
    end

    if ModAPI and ModAPI.log then
        ModAPI.log("[" .. MOD_ID .. "] Failed to load " .. tostring(fname) .. " (tried " .. tostring(#candidates) .. " paths): " .. tostring(lastErr), true)
    end
    return nil
end

local TILE_DATA = loadSibling("asia_tiles.lua") or { tiles = {}, landTiles = {} }
local BASE_DATA = loadSibling("asia_bases.lua") or { bases = {}, parentCitySet = {}, traderProducts = {}, trainMapLayout = {} }
local CONTENT_DATA = loadSibling("asia_content.lua") or { itemIds = {}, items = {}, workshopRecipes = {}, baseTraders = {}, baseWorkshops = {}, biomeScenes = {}, enemies = {}, buildingLootPools = {} }
local LANDMARK_DATA = loadSibling("asia_landmarks.lua") or { landmarks = {}, cityToLandmarkId = {}, lootTables = {}, stringsEn = {}, stringsVi = {} }
local EVENT_DATA = loadSibling("asia_events.lua") or { bridges = {}, checkpoints = {}, marauderCamps = {}, enemyForts = {}, hives = {}, wildLairs = {}, storyEncounters = {}, randomEvents = {}, stringsEn = {}, stringsVi = {}, eventLangEn = {}, eventLangVi = {} }
local CITY_CHUNKS = {
    loadSibling("asia_cities_1.lua") or {},
    loadSibling("asia_cities_2.lua") or {},
    loadSibling("asia_cities_3.lua") or {},
}

-- Opt 1: Single-pass extraction into flat ID/name arrays + lootScale map so raw 10-tuple CITY_CHUNKS can be GC-released
local CITY_IDS = {}
local CITY_NAMES_EN = {}
local CITY_NAMES_VI = {}
local ASIA_CITY_LOOT_SCALE = {}
do
    local k = 0
    for ci = 1, #CITY_CHUNKS do
        local chunk = CITY_CHUNKS[ci]
        for i = 1, #chunk do
            local c = chunk[i]
            if type(c) == "table" and c[1] then
                k = k + 1
                CITY_IDS[k] = c[1]
                CITY_NAMES_EN[k] = c[8]
                CITY_NAMES_VI[k] = c[9]
                ASIA_CITY_LOOT_SCALE[c[1]] = tonumber(c[10]) or 1.0
            end
        end
    end
end
local CITY_COUNT = #CITY_IDS

local function releaseCityChunksIfReady()
    if CITY_CHUNKS ~= nil then
        CITY_CHUNKS = nil
        if type(collectgarbage) == "function" then
            pcall(collectgarbage, "step", 256)
        end
    end
end
_G.__ASIA_ARE_CITY_CHUNKS_FREED = function()
    return CITY_CHUNKS == nil
end

local PROJ_LON_AXIS = 99.97700401581166
local PROJ_N = 0.852000299556364
local PROJ_S = 0.21644552701592876
local PROJ_R0 = 20.191603459487972
local PROJ_X0 = 8.831962042564264
local PROJ_Y0 = -1.0463132792406034

local function asiaInverseLonLat(wx, wy)
    local dx = (tonumber(wx) or 10.5) - PROJ_X0
    local dy = (tonumber(wy) or 14.5) - PROJ_Y0
    local rho = math.sqrt(dx * dx + dy * dy)
    local theta = math.atan2(dx, dy)
    local lat = (PROJ_R0 - rho) / PROJ_S
    local lon = PROJ_LON_AXIS + ((theta / PROJ_N) * 180.0 / math.pi)
    return lon, lat
end

local function asiaProjectionAreaScale(wx, wy)
    local _, lat = asiaInverseLonLat(wx, wy)
    local kmLat = math.pi * 6371.0088 / 180.0
    local h = (512.0 * PROJ_S) / kmLat
    local rho = PROJ_R0 - PROJ_S * lat
    local clampedLat = math.max(-80.0, math.min(80.0, lat))
    local k = (512.0 * rho * PROJ_N * (math.pi / 180.0)) / (kmLat * math.cos(math.rad(clampedLat)))
    return h * k
end

_G.__ASIA_GET_AREA_SCALE = asiaProjectionAreaScale
_G.__ASIA_GET_CITY_LOOT_SCALE = function(cityId)
    return ASIA_CITY_LOOT_SCALE[cityId]
end

-- ============================================================================
-- Top-Level Asset Registration (MUST execute at load time so ModLoader captures mod root)
-- ============================================================================
do
    local assets = {}
    assets["image/interface/npc_base/train_map.jpg"] = "assets/ui/train_map_asia.jpg"
    local itemIds = CONTENT_DATA.itemIds or {}
    for ii = 1, #itemIds do
        local iid = itemIds[ii]
        assets["image/items/" .. iid .. ".png"] = "assets/items/" .. iid .. ".png"
    end
    local lms = LANDMARK_DATA.landmarks or {}
    for li = 1, #lms do
        local lm = lms[li]
        local rel = "assets/landmarks/" .. lm.tplId .. ".png"
        assets["image/miniloc_128/" .. lm.tplId .. ".png"] = rel
        assets["image/miniloc/" .. lm.tplId .. ".png"] = rel
        assets["miniloc/" .. lm.tplId .. ".png"] = rel
    end
    for q = 5, 8 do
        local rel = "assets/global_map/map" .. q .. "_1024.jpg"
        assets["image/global_map/map" .. q .. "_1024.jpg"] = rel
        assets["global_map/map" .. q .. ".png"] = rel
        assets["image/global_map/map" .. q .. ".png"] = rel
    end
    -- Every tile (water included) maps to its own file. graphics.newTexture() returns ONE shared userdata per
    -- resolved file, and map.removeQuad() calls textureObj:releaseSelf(); aliasing the 17 water tiles onto a single
    -- ocean file made the first release kill the texture for every other quad part, which threw inside Corona timer
    -- listeners and silently stopped ALL timers (the "lag" when sailing west of the Andaman Islands).
    for tid = 145, 288 do
        assets["lib/biome/map_biome/map_biome_v5_" .. tid .. ".jsn"] = "assets/biome/map_biome_v5_" .. tid .. ".jsn"
        assets["image/tile_mask/" .. tid .. ".jpg"] = "assets/tile_mask/" .. tid .. ".jpg"
        for r = 1, 4 do
            for c = 1, 4 do
                local fn = tid .. "_" .. r .. "x" .. c .. ".png"
                assets["image/tile_biome/" .. fn] = "assets/tile_biome/" .. fn
            end
        end
    end
    ModAPI.registerAssets(MOD_ID, assets)
end

-- Helper: apply EN or VI city names to _G.strings.city
local activeLangOverride = nil
local function detectLanguage()
    if type(activeLangOverride) == "string" and activeLangOverride ~= "" then
        return activeLangOverride
    end
    if type(_G.main) == "table" and type(_G.main.setting) == "table" and type(_G.main.setting.get) == "function" then
        local ok, lang = pcall(_G.main.setting.get, _G.main.setting, "language")
        if ok and type(lang) == "string" and lang ~= "" then
            return string.lower(lang)
        end
    end
    return "en"
end

local lastAppliedStringsRef = nil
local lastAppliedUseVi = nil
local lastAppliedLocReady = false
local lastAppliedBaseReady = false
local lastAppliedItemReady = false
local lastAppliedSearchReady = false
local lastAppliedEnemyReady = false
local lastAppliedQuestReady = false
local lastAppliedMinilocReady = false
local lastAppliedEventReady = false
local lastAppliedCount = 0

local _cachedAsiaSearchObjs = nil
local _cachedAsiaLandmarkObjs = nil

local function buildAsiaSceneTextLookup()
    local map = {}
    local bScenes = CONTENT_DATA.biomeScenes or {}
    for i = 1, #bScenes do
        local sc = bScenes[i]
        map[sc.textId] = sc
    end
    return map
end

local function applyCityStrings(targetStrings, langOverride, forceRefresh)
    if type(targetStrings) ~= "table" then
        return 0
    end
    if type(targetStrings.city) ~= "table" then
        targetStrings.city = {}
    end
    local lang = string.lower(tostring(langOverride or detectLanguage()))
    local useVi = (lang == "vi" or lang == "vn" or string.sub(lang, 1, 2) == "vi")

    local m = _G.main
    local locTbl = (m and m.location and type(m.location.table) == "table") and m.location.table or nil
    local locReady = locTbl ~= nil
    local baseReady = (type(m) == "table" and type(m.baseNpc) == "table" and type(m.baseNpc.get) == "function")
    local itemReady = (type(m) == "table" and type(m.itemlist) == "table" and type(m.itemlist.get) == "function")
    local searchReady = (type(m) == "table" and type(m.searchBiome) == "table" and type(m.searchBiome.table) == "table")
    local enemyReady = (type(m) == "table" and type(m.battle) == "table" and type(m.battle.enemy) == "table"
        and type(m.battle.enemy.template) == "table" and type(m.battle.enemy.template.get) == "function")
    local questReady = (type(m) == "table" and type(m.quest) == "table" and type(m.quest.get) == "function")
    local minilocReady = (type(m) == "table" and type(m.miniloc) == "table" and type(m.miniloc.table) == "table")
    local eventReady = (type(m) == "table" and type(m.randomEvent) == "table" and type(m.randomEvent.table) == "table")

    -- Opt 1: O(1) dirty-flag fast exit when targetStrings, language, and runtime managers are unchanged
    if (not forceRefresh)
       and targetStrings == lastAppliedStringsRef
       and useVi == lastAppliedUseVi
       and locReady == lastAppliedLocReady
       and baseReady == lastAppliedBaseReady
       and itemReady == lastAppliedItemReady
       and searchReady == lastAppliedSearchReady
       and enemyReady == lastAppliedEnemyReady
       and questReady == lastAppliedQuestReady
       and minilocReady == lastAppliedMinilocReady
       and eventReady == lastAppliedEventReady then
        return lastAppliedCount
    end

    local namesArr = useVi and CITY_NAMES_VI or CITY_NAMES_EN
    local count = CITY_COUNT
    local strCity = targetStrings.city
    if locTbl then
        for i = 1, CITY_COUNT do
            local cid = CITY_IDS[i]
            local nm = namesArr[i]
            strCity[cid] = nm
            local locObj = locTbl[cid]
            if type(locObj) == "table" and rawget(locObj, "name") ~= nil then
                locObj.name = nm
            end
        end
    else
        for i = 1, CITY_COUNT do
            strCity[CITY_IDS[i]] = namesArr[i]
        end
    end

    local bases = BASE_DATA.bases or {}
    for i = 1, #bases do
        local b = bases[i]
        local nm = useVi and b.vi or b.en
        strCity[b.areaId] = nm
        targetStrings[b.areaId] = nm
        if locTbl and type(locTbl[b.areaId]) == "table" and rawget(locTbl[b.areaId], "name") ~= nil then
            locTbl[b.areaId].name = nm
        end
        if baseReady then
            local okB, bObj = pcall(m.baseNpc.get, m.baseNpc, b.baseId)
            if okB and type(bObj) == "table" then
                bObj.name = nm
            end
        end
        count = count + 1
    end

    local cItems = CONTENT_DATA.items or {}
    for i = 1, #cItems do
        local it = cItems[i]
        local nm = useVi and it.vi_name or it.en_name
        local ds = useVi and it.vi_desc or it.en_desc
        targetStrings[it.id] = { name = nm, description = ds }
        if itemReady then
            local okI, iObj = pcall(m.itemlist.get, m.itemlist, it.id)
            if okI and type(iObj) == "table" then
                iObj.name = nm
                iObj.description = ds
            end
        end
    end

    if type(targetStrings.searchBiome) ~= "table" then
        targetStrings.searchBiome = {}
    end
    local bScenes = CONTENT_DATA.biomeScenes or {}
    for i = 1, #bScenes do
        local sc = bScenes[i]
        targetStrings.searchBiome[sc.textId] = useVi and sc.vi or sc.en
    end
    if searchReady then
        if not _cachedAsiaSearchObjs then
            local sceneMap = buildAsiaSceneTextLookup()
            _cachedAsiaSearchObjs = {}
            for _, sObj in pairs(m.searchBiome.table) do
                if type(sObj) == "table" and sObj.textId and sceneMap[sObj.textId] then
                    _cachedAsiaSearchObjs[#_cachedAsiaSearchObjs + 1] = { obj = sObj, sc = sceneMap[sObj.textId] }
                end
            end
        end
        for i = 1, #_cachedAsiaSearchObjs do
            local rec = _cachedAsiaSearchObjs[i]
            rec.obj.text = useVi and rec.sc.vi or rec.sc.en
        end
    end

    if type(targetStrings.enemies) ~= "table" then
        targetStrings.enemies = {}
    end
    local cEnemies = CONTENT_DATA.enemies or {}
    for i = 1, #cEnemies do
        local en = cEnemies[i]
        local nm = useVi and en.vi or en.en
        targetStrings.enemies[en.id] = nm
        targetStrings[en.id] = nm
        if enemyReady then
            local okT, tObj = pcall(m.battle.enemy.template.get, m.battle.enemy.template, en.id)
            if okT and type(tObj) == "table" then
                tObj.name = nm
            end
        end
    end

    local eq = CONTENT_DATA.expeditionQuest
    if type(eq) == "table" and eq.id then
        if type(targetStrings.quests) ~= "table" then
            targetStrings.quests = {}
        end
        local qStr = targetStrings.quests[eq.id]
        if type(qStr) ~= "table" then
            qStr = {}
            targetStrings.quests[eq.id] = qStr
        end
        local qName = useVi and eq.name_vi or eq.name_en
        qStr.name = qName
        for si = 1, #(eq.steps or {}) do
            local st = eq.steps[si]
            local sKey = tostring(st.step)
            local sTxt = useVi and st.vi_text or st.en_text
            qStr[st.step] = sTxt
            qStr[sKey] = sTxt
            if st.en_hint or st.vi_hint then
                qStr["hint" .. sKey] = useVi and st.vi_hint or st.en_hint
            end
        end
        if questReady then
            local okQ, qObj = pcall(m.quest.get, m.quest, eq.id)
            if okQ and type(qObj) == "table" then
                qObj.name = qName
                if type(qObj.stepList) == "table" then
                    for si = 1, #(eq.steps or {}) do
                        local st = eq.steps[si]
                        local stepObj = qObj.stepList[st.step]
                        if type(stepObj) == "table" then
                            stepObj.text = useVi and st.vi_text or st.en_text
                            if st.en_hint or st.vi_hint then
                                stepObj.hint = useVi and st.vi_hint or st.en_hint
                            end
                        end
                    end
                end
            end
        end
        if type(m) == "table" and type(m.character) == "table" and type(m.character.getObj) == "function" then
            local okQI, qInst = pcall(m.character.getObj, m.character, "questList", eq.id)
            if okQI and type(qInst) == "table" and rawget(qInst, "name") ~= nil then
                qInst.name = qName
            end
        end
    end

    local lmStrMap = useVi and LANDMARK_DATA.stringsVi or LANDMARK_DATA.stringsEn
    if type(lmStrMap) == "table" then
        for lk, lval in pairs(lmStrMap) do
            strCity[lk] = lval
        end
        if minilocReady then
            if not _cachedAsiaLandmarkObjs then
                _cachedAsiaLandmarkObjs = {}
                for _, mObj in pairs(m.miniloc.table) do
                    if type(mObj) == "table" then
                        if type(mObj.nameId) == "string" and lmStrMap[mObj.nameId] then
                            _cachedAsiaLandmarkObjs[#_cachedAsiaLandmarkObjs + 1] = mObj
                        end
                        if type(mObj.partTable) == "table" then
                            for _, pObj in pairs(mObj.partTable) do
                                if type(pObj) == "table" and type(pObj.nameId) == "string" and lmStrMap[pObj.nameId] then
                                    _cachedAsiaLandmarkObjs[#_cachedAsiaLandmarkObjs + 1] = pObj
                                end
                            end
                        end
                    end
                end
            end
            for i = 1, #_cachedAsiaLandmarkObjs do
                local lmObj = _cachedAsiaLandmarkObjs[i]
                if lmStrMap[lmObj.nameId] then
                    lmObj.name = lmStrMap[lmObj.nameId]
                end
            end
        end
    end

    -- Sync v1.4.0 Special Buildings (Checkpoints, Enemy Forts, 24 World Encounters) + randomEvent strings
    local evStrMap = useVi and EVENT_DATA.stringsVi or EVENT_DATA.stringsEn
    if type(evStrMap) == "table" then
        for ek, eval in pairs(evStrMap) do
            strCity[ek] = eval
            targetStrings[ek] = eval
            if locTbl and type(locTbl[ek]) == "table" and rawget(locTbl[ek], "name") ~= nil then
                locTbl[ek].name = eval
            end
            count = count + 1
        end
    end
    local evLangMap = useVi and EVENT_DATA.eventLangVi or EVENT_DATA.eventLangEn
    if type(evLangMap) == "table" then
        if type(targetStrings.randomEvent) ~= "table" then
            targetStrings.randomEvent = {}
        end
        for evId, langEntry in pairs(evLangMap) do
            local dst = targetStrings.randomEvent[evId]
            if type(dst) ~= "table" then
                dst = { episode = {}, choice = {} }
                targetStrings.randomEvent[evId] = dst
            end
            if type(dst.episode) ~= "table" then dst.episode = {} end
            if type(dst.choice) ~= "table" then dst.choice = {} end
            for epId, epTxt in pairs(langEntry.episode or {}) do
                dst.episode[epId] = epTxt
                dst.episode[tostring(epId)] = epTxt
            end
            for chId, chTxt in pairs(langEntry.choice or {}) do
                dst.choice[chId] = chTxt
                dst.choice[tostring(chId)] = chTxt
            end
            if eventReady then
                local evObj = m.randomEvent.table[evId]
                if type(evObj) == "table" then
                    if type(evObj.episodeTable) == "table" then
                        for epId, epTxt in pairs(langEntry.episode or {}) do
                            local epObj = evObj.episodeTable[epId] or evObj.episodeTable[tostring(epId)]
                            if type(epObj) == "table" then
                                epObj.text = epTxt
                            end
                        end
                    end
                    if type(evObj.choiceTable) == "table" then
                        for chId, chTxt in pairs(langEntry.choice or {}) do
                            local chObj = evObj.choiceTable[chId] or evObj.choiceTable[tostring(chId)]
                            if type(chObj) == "table" then
                                chObj.text = chTxt
                            end
                        end
                    end
                end
            end
        end
    end

    lastAppliedStringsRef = targetStrings
    lastAppliedUseVi = useVi
    lastAppliedLocReady = locReady
    lastAppliedBaseReady = baseReady
    lastAppliedItemReady = itemReady
    lastAppliedSearchReady = searchReady
    lastAppliedEnemyReady = enemyReady
    lastAppliedQuestReady = questReady
    lastAppliedMinilocReady = minilocReady
    lastAppliedEventReady = eventReady
    lastAppliedCount = count
    return count
end

_G.__ASIA_APPLY_CITY_STRINGS = applyCityStrings

_G.__ASIA_EXPANSION_APPLY_LANG = function(lang, force)
    local normLang = (type(lang) == "string" and lang ~= "") and string.lower(lang) or nil
    if (not force) and normLang and normLang == activeLangOverride and lastAppliedCount > 0 then
        return lastAppliedCount
    end
    if normLang then
        activeLangOverride = normLang
    end
    local n = applyCityStrings(_G.strings, lang, true)
    if type(_G.__vn_z111_arsenal_sync_lang) == "function" then
        pcall(_G.__vn_z111_arsenal_sync_lang)
    end
    if type(_G.__cn_pla_arsenal_sync_lang) == "function" then
        pcall(_G.__cn_pla_arsenal_sync_lang)
    end
    if type(_G.__rc_sync_lang) == "function" then
        pcall(_G.__rc_sync_lang)
    end
    if type(_G.__rc_hc_sync_lang) == "function" then
        pcall(_G.__rc_hc_sync_lang)
    end
    if type(_G.__asia_regional_vehicles_sync_lang) == "function" then
        pcall(_G.__asia_regional_vehicles_sync_lang)
    end
    if type(_G.__vn_medical_and_rations_sync_lang) == "function" then
        pcall(_G.__vn_medical_and_rations_sync_lang)
    end
    local okMg, mg = pcall(require, "lib.map.map_global")
    if okMg and type(mg) == "table" and mg.checkOpen and mg:checkOpen() then
        pcall(function()
            if mg.obj and type(mg.obj.imageObj) == "table" then
                for id, icon in pairs(mg.obj.imageObj) do
                    if icon and icon.removeSelf then icon:removeSelf() end
                    mg.obj.imageObj[id] = nil
                end
            end
            mg:update()
        end)
    end
    return n
end

-- ============================================================================
-- Hook 1: lib.config.map_config (mapHeight = 18, 4-step zoomGlobalList, zoneList)
-- ============================================================================
ModAPI.onModule("lib.config.map_config", function(mc)
    if type(mc) ~= "table" then
        return mc
    end
    mc.mapWidth = WORLD_W
    mc.mapHeight = WORLD_H
    mc.zoomGlobalList = { 0.05, 0.15, 0.30, 0.50 }

    if type(mc.zoneList) == "table" then
        local seen = {}
        for z = 1, #mc.zoneList do
            if type(mc.zoneList[z]) == "table" then
                for i = 1, #mc.zoneList[z] do
                    seen[mc.zoneList[z][i]] = true
                end
            end
        end
        local tiles = TILE_DATA.tiles or {}
        for tid = 145, 288 do
            if not seen[tid] then
                local info = tiles[tid]
                local z = (info and info.zone) or 10
                if type(mc.zoneList[z]) ~= "table" then
                    mc.zoneList[z] = {}
                end
                mc.zoneList[z][#mc.zoneList[z] + 1] = tid
                seen[tid] = true
            end
        end
    end
    return mc
end)

-- ============================================================================
-- Hook 2: lib.location.obj_list.tile_list & zone_tile_list (tiles 145..288)
-- ============================================================================
ModAPI.onModule("lib.location.obj_list.tile_list", function(tl)
    if type(tl) ~= "table" then
        return tl
    end
    local tiles = TILE_DATA.tiles or {}
    for tid = 145, 288 do
        local info = tiles[tid]
        tl[tid] = {
            defaultBiome = (info and info.defaultBiome) or 4,
            layer = { water = 1, mountain = 1, forest = 1 },
        }
    end
    if type(_G.RealisticCalibers) == "table" and type(_G.RealisticCalibers.refresh) == "function" then
        pcall(_G.RealisticCalibers.refresh, "asia_trader_list")
    end
    if type(_G.RealisticCalibersHardcore) == "table" and type(_G.RealisticCalibersHardcore.refresh) == "function" then
        pcall(_G.RealisticCalibersHardcore.refresh, "asia_trader_list")
    end
    return tl
end)

ModAPI.onModule("lib.location.obj_list.zone_tile_list", function(ztl)
    if type(ztl) ~= "table" then
        return ztl
    end
    local tiles = TILE_DATA.tiles or {}
    for tid = 145, 288 do
        local info = tiles[tid]
        ztl[tid] = (info and info.zone) or 10
    end
    return ztl
end)

-- ============================================================================
-- Hook 3: lib.interface.image_sheet_list (tile_mask_145 .. tile_mask_288)
-- ============================================================================
ModAPI.onModule("lib.interface.image_sheet_list", function(isl)
    if type(isl) ~= "table" then
        return isl
    end
    local frames16 = nil
    local seen = {}
    for i = 1, #isl do
        local e = isl[i]
        if type(e) == "table" and e.id then
            seen[e.id] = true
            if e.id == "tile_mask_1" and type(e.frames) == "table" then
                frames16 = e.frames
            end
        end
    end
    if not frames16 then
        frames16 = {}
        for r = 0, 3 do
            for c = 0, 3 do
                frames16[#frames16 + 1] = { x = c * 128, y = r * 128, width = 128, height = 128 }
            end
        end
    end
    for tid = 145, 288 do
        local id = "tile_mask_" .. tid
        if not seen[id] then
            isl[#isl + 1] = {
                id = id,
                pathFile = "image/tile_mask/" .. tid .. ".jpg",
                sheetContentWidth = 512,
                sheetContentHeight = 512,
                frames = frames16,
            }
            seen[id] = true
        end
    end
    return isl
end)

-- ============================================================================
-- Hook 4: lib.interface.image_list (global_map5..8 & global_map5_1024..8_1024)
-- ============================================================================
ModAPI.onModule("lib.interface.image_list", function(il)
    if type(il) ~= "table" then
        return il
    end
    local seen = {}
    for i = 1, #il do
        local e = il[i]
        if type(e) == "table" and e.id then
            seen[e.id] = true
        end
    end
    if not seen["asia_train_map"] then
        il[#il + 1] = {
            id = "asia_train_map",
            pathFile = "image/interface/npc_base/train_map.jpg",
            width = 2940,
            height = 1400,
        }
        seen["asia_train_map"] = true
    end
    local lms = LANDMARK_DATA.landmarks or {}
    for li = 1, #lms do
        local lm = lms[li]
        local id128 = lm.tplId .. "_128"
        if not seen[id128] then
            il[#il + 1] = {
                id = id128,
                pathFile = "image/miniloc_128/" .. lm.tplId .. ".png",
                width = lm.width,
                height = lm.height,
            }
            seen[id128] = true
        end
        if not seen[lm.tplId] then
            il[#il + 1] = {
                id = lm.tplId,
                serverFile = "miniloc/" .. lm.tplId .. ".png",
                replacementObjId = id128,
                width = lm.width,
                height = lm.height,
            }
            seen[lm.tplId] = true
        end
    end
    for q = 5, 8 do
        local id1024 = "global_map" .. q .. "_1024"
        if not seen[id1024] then
            il[#il + 1] = {
                id = id1024,
                pathFile = "image/global_map/map" .. q .. "_1024.jpg",
                width = 1024,
                height = 576,
            }
            seen[id1024] = true
        end
        local idHi = "global_map" .. q
        if not seen[idHi] then
            il[#il + 1] = {
                id = idHi,
                serverFile = "global_map/map" .. q .. ".png",
                replacementObjId = id1024,
                width = 2048,
                height = 1152,
            }
            seen[idHi] = true
        end
    end
    return il
end)

-- ============================================================================
-- Hook 5: city_list (4,737 settlements) & Localization (en, ru_v2, language_strings)
-- ============================================================================
ModAPI.onModule("lib.location.obj_list.city_list", function(cl)
    if type(cl) ~= "table" then
        return cl
    end
    local parentSet = BASE_DATA.parentCitySet or {}
    local seen = {}
    for i = 1, #cl do
        local e = cl[i]
        if type(e) == "table" and e.id then
            seen[e.id] = true
            if e.id == "cityyt88a" then
                e.miniCount = 22
                e.cityTypeId = 3
            end
            if parentSet[e.id] then
                e.isAlwaysMapDraw = true
                e.isNearBaseNpc = true
                e.isTitleTop = true
            end
        end
    end
    local chunks = CITY_CHUNKS
    if not chunks then
        chunks = {
            loadSibling("asia_cities_1.lua") or {},
            loadSibling("asia_cities_2.lua") or {},
            loadSibling("asia_cities_3.lua") or {},
        }
    end
    for ci = 1, #chunks do
        local chunk = chunks[ci]
        for i = 1, #chunk do
            local c = chunk[i]
            if not seen[c[1]] then
                local sc = tonumber(c[10]) or ASIA_CITY_LOOT_SCALE[c[1]] or 1.0
                ASIA_CITY_LOOT_SCALE[c[1]] = sc
                local entry = {
                    id = c[1],
                    x = c[2],
                    y = c[3],
                    cityTypeId = c[4],
                    miniCount = c[5],
                    radiation = c[6],
                    asiaLootScale = sc,
                }
                if c[7] and not parentSet[c[1]] then
                    entry.isGlobalMap = true
                end
                if parentSet[c[1]] then
                    entry.isAlwaysMapDraw = true
                    entry.isNearBaseNpc = true
                    entry.isTitleTop = true
                end
                cl[#cl + 1] = entry
                seen[c[1]] = true
            end
        end
    end
    releaseCityChunksIfReady()
    return cl
end)

-- ============================================================================
-- Hook 5b: 13 Asian Survivor Bases, Reputation Services, Traders, Buyers, Workshops & Trans-Asian Railway
-- ============================================================================
ModAPI.onModule("lib.location.obj_list.base_npc_list", function(bl)
    if type(bl) ~= "table" then
        return bl
    end
    local seen = {}
    for i = 1, #bl do
        local e = bl[i]
        if type(e) == "table" and e.id then
            seen[e.id] = true
        end
    end
    local bases = BASE_DATA.bases or {}
    for i = 1, #bases do
        local b = bases[i]
        if not seen[b.areaId] then
            bl[#bl + 1] = {
                id = b.areaId,
                baseId = b.baseId,
                analyticId = b.baseId,
                bannerFile = b.style,
                x = b.x,
                y = b.y,
            }
            seen[b.areaId] = true
        end
    end
    return bl
end)

ModAPI.onModule("lib.items.obj_list.service", function(sl)
    if type(sl) ~= "table" then
        return sl
    end
    local seen = {}
    local repName = "Reputation"
    for i = 1, #sl do
        local e = sl[i]
        if type(e) == "table" and e.id then
            seen[e.id] = true
            if e.id == "rep_irkutsk" and type(e.name) == "string" then
                repName = e.name
            end
        end
    end
    local bases = BASE_DATA.bases or {}
    for i = 1, #bases do
        local b = bases[i]
        if not seen[b.repItemId] then
            sl[#sl + 1] = {
                id = b.repItemId,
                name = repName,
                image = "image/base_icon/base_rep_bg.png",
                comboImage = "image/base_icon/" .. b.style .. ".png",
                comboImageSize = 0.85,
                comboImageY = -0.07,
                addTags = { "not_package", "service_tag" },
            }
            seen[b.repItemId] = true
        end
    end
    return sl
end)

ModAPI.onModule("lib.base_npc.obj_list.trader_list", function(tl)
    if type(tl) ~= "table" then
        return tl
    end
    local seen = {}
    for i = 1, #tl do
        local e = tl[i]
        if type(e) == "table" and e.id then
            seen[e.id] = true
        end
    end
    local fallbackProds = BASE_DATA.traderProducts or {}
    local perBaseTraders = CONTENT_DATA.baseTraders or {}
    local bases = BASE_DATA.bases or {}
    for i = 1, #bases do
        local b = bases[i]
        if not seen[b.traderId] then
            local src = perBaseTraders[b.slug] or fallbackProds
            local plist = {}
            for pi = 1, #src do
                plist[pi] = src[pi]
            end
            tl[#tl + 1] = {
                id = b.traderId,
                productList = plist,
            }
            seen[b.traderId] = true
        end
    end
    if type(_G.RealisticCalibers) == "table" and type(_G.RealisticCalibers.refresh) == "function" then
        pcall(_G.RealisticCalibers.refresh, "asia_trader_list")
    end
    if type(_G.RealisticCalibersHardcore) == "table" and type(_G.RealisticCalibersHardcore.refresh) == "function" then
        pcall(_G.RealisticCalibersHardcore.refresh, "asia_trader_list")
    end
    return tl
end)

ModAPI.onModule("lib.base_npc.obj_list.buyer_list", function(bl)
    if type(bl) ~= "table" then
        return bl
    end
    local seen = {}
    for i = 1, #bl do
        local e = bl[i]
        if type(e) == "table" and e.id then
            seen[e.id] = true
        end
    end
    local bases = BASE_DATA.bases or {}
    for i = 1, #bases do
        local b = bases[i]
        if not seen[b.buyerId] then
            bl[#bl + 1] = {
                id = b.buyerId,
                currency = { 75000, 90000, 105000, 120000 },
            }
            seen[b.buyerId] = true
        end
    end
    return bl
end)

ModAPI.onModule("lib.base_npc.obj_list.workshop_list", function(wl)
    if type(wl) ~= "table" then
        return wl
    end
    local seen = {}
    for i = 1, #wl do
        local e = wl[i]
        if type(e) == "table" and e.id then
            seen[e.id] = true
        end
    end
    local perBaseWorkshops = CONTENT_DATA.baseWorkshops or {}
    local bases = BASE_DATA.bases or {}
    for i = 1, #bases do
        local b = bases[i]
        if not seen[b.workshopId] then
            local src = perBaseWorkshops[b.slug] or { "tt_ammo_workshop", "shotgun_ammo_workshop", "mosin_ammo_workshop", "ak74_ammo_workshop" }
            local clist = {}
            for ci = 1, #src do
                clist[ci] = { id = src[ci], workshopLevel = 1 }
            end
            wl[#wl + 1] = {
                id = b.workshopId,
                levelList = {},
                craftList = clist,
            }
            seen[b.workshopId] = true
        end
    end
    return wl
end)

ModAPI.onModule("lib.base_npc.obj_list.base_npc_list", function(nl)
    if type(nl) ~= "table" then
        return nl
    end
    local seen = {}
    local irkutskEntry = nil
    local factionNameByColor = {}
    for i = 1, #nl do
        local e = nl[i]
        if type(e) == "table" and e.id then
            seen[e.id] = true
            if e.id == "base_irkutsk" then
                irkutskEntry = e
            end
            if type(e.factionColor) == "string" and type(e.factionName) == "string" and not factionNameByColor[e.factionColor] then
                factionNameByColor[e.factionColor] = e.factionName
            end
        end
    end
    local lang = detectLanguage()
    local useVi = (lang == "vi" or lang == "vn" or string.sub(lang, 1, 2) == "vi")
    if irkutskEntry and type(irkutskEntry.nearBaseList) == "table" then
        local hasUb = false
        for i = 1, #irkutskEntry.nearBaseList do
            if irkutskEntry.nearBaseList[i] == "base_asia_ulaanbaatar" then
                hasUb = true
                break
            end
        end
        if not hasUb then
            irkutskEntry.nearBaseList[#irkutskEntry.nearBaseList + 1] = "base_asia_ulaanbaatar"
        end
    end
    local bases = BASE_DATA.bases or {}
    for i = 1, #bases do
        local b = bases[i]
        if not seen[b.baseId] then
            local nbCopy = {}
            for ni = 1, #(b.nearBases or {}) do
                nbCopy[ni] = b.nearBases[ni]
            end
            local resolvedFaction = factionNameByColor[b.factionColor]
                or (type(_G.strings) == "table" and type(_G.strings.faction) == "table" and _G.strings.faction[string.gsub(b.factionColor, "^faction_", "")])
                or "Survivors"
            nl[#nl + 1] = {
                id = b.baseId,
                areaId = b.areaId,
                cityId = b.cityId,
                name = useVi and b.vi or b.en,
                bannerImageFile = b.style,
                iconFile = b.style,
                imageId = "base_" .. b.style,
                currencyId = b.currency,
                factionColor = b.factionColor,
                factionName = resolvedFaction,
                traderList = { b.traderId },
                buyerList = { b.buyerId },
                workshopList = { b.workshopId },
                nurseList = { "nurse_default" },
                hotelList = { "hotel_default" },
                wheelOfFortuneList = { "wheel_default" },
                trainList = { "train_siberia" },
                repItemId = b.repItemId,
                repList = { 0, 50, 600, 1200 },
                nearBaseList = nbCopy,
                nearLevel = b.nearLevel,
                questLevelLimit = { b.questMin, 100 },
                tagList = { "base_tag" },
                addQuestCategory = { { id = "emba_bar_quest" } },
                npcEventList = {
                    "halloween_frightening",
                    "halloween_minion_2023_1",
                    "post_halloween_frightening",
                    "new_year_helper_2023_3_3",
                    "ny_gifting",
                    "post_ny_gifting",
                },
                npcRedirectTable = { base_guard = b.guard },
                questEventRangeMult = {
                    ambush = 70, bandit_camp = 70, bury_rad = 70, camp_defence = 70,
                    camp_supply = 150, catch_thief = 70, comrade_in_trouble = 150,
                    construction_team = 70, courier_rad = 70, cover_the_fighter = 70,
                    destroy_lair = 70, intelligence = 150, new_year_deliver_cloth = 70,
                    new_year_tree_quest = 70, pioner_rad = 70, place_stash = 150,
                    reinforcement = 70, science_polygon = 70, scientist_rescue = 150,
                    secret_documents = 150, set_up_devices = 70, settlement_raid = 70,
                    take_stash = 150,
                },
            }
            seen[b.baseId] = true
        end
    end
    return nl
end)

ModAPI.onModule("lib.config.base_npc_config", function(cfg)
    if type(cfg) ~= "table" then
        return cfg
    end
    if type(cfg.baseTrainTable) == "table" then
        if type(cfg.baseTrainTable["base_irkutsk"]) ~= "table" then
            cfg.baseTrainTable["base_irkutsk"] = { "base_asia_ulaanbaatar" }
        else
            local hasUb = false
            for i = 1, #cfg.baseTrainTable["base_irkutsk"] do
                if cfg.baseTrainTable["base_irkutsk"][i] == "base_asia_ulaanbaatar" then
                    hasUb = true
                    break
                end
            end
            if not hasUb then
                cfg.baseTrainTable["base_irkutsk"][#cfg.baseTrainTable["base_irkutsk"] + 1] = "base_asia_ulaanbaatar"
            end
        end
        local bases = BASE_DATA.bases or {}
        for i = 1, #bases do
            local b = bases[i]
            if type(b.trainChildren) == "table" and #b.trainChildren > 0 then
                local ch = {}
                for ci = 1, #b.trainChildren do
                    ch[ci] = b.trainChildren[ci]
                end
                cfg.baseTrainTable[b.baseId] = ch
            end
        end
    end
    if type(cfg.trainMapBaseTable) == "table" then
        local orphans = BASE_DATA.orphanTrainMapBases or {}
        for oi = 1, #orphans do
            cfg.trainMapBaseTable[orphans[oi]] = nil
        end
        local layout = BASE_DATA.trainMapLayout or {}
        for bid, posCfg in pairs(layout) do
            cfg.trainMapBaseTable[bid] = {
                x = posCfg.x,
                y = posCfg.y,
                labelDir = posCfg.labelDir,
            }
        end
    end
    return cfg
end)

local ASIA_NPC_TO_BASE = {}
do
    local bases = BASE_DATA.bases or {}
    for i = 1, #bases do
        local b = bases[i]
        if b.traderId then ASIA_NPC_TO_BASE[b.traderId] = b.baseId end
        if b.buyerId then ASIA_NPC_TO_BASE[b.buyerId] = b.baseId end
        if b.workshopId then ASIA_NPC_TO_BASE[b.workshopId] = b.baseId end
    end
end

local function wrapAsiaNpcGetBaseNpc(orig)
    return function(selfObj, ...)
        local res = orig(selfObj, ...)
        if res == nil and type(selfObj) == "table" and type(selfObj.id) == "string" then
            local bid = ASIA_NPC_TO_BASE[selfObj.id]
            if bid and type(_G.main) == "table" and type(_G.main.baseNpc) == "table" and type(_G.main.baseNpc.get) == "function" then
                local okB, bObj = pcall(_G.main.baseNpc.get, _G.main.baseNpc, bid)
                if okB and bObj ~= nil then
                    return bObj
                end
            end
        end
        return res
    end
end

local function wrapAsiaNpcGetRestockTimeLeft(orig)
    return function(selfObj, ...)
        if type(selfObj) == "table" and type(selfObj.getBaseNpc) == "function" then
            local bObj = selfObj:getBaseNpc()
            if not bObj or not (bObj.getObjInfo and bObj:getObjInfo()) then
                return 0
            end
        end
        return orig(selfObj, ...)
    end
end

for _, clsName in ipairs({ "trader", "buyer", "workshop" }) do
    ModAPI.onModule("lib.base_npc.method." .. clsName .. "_method", function(mTbl)
        if type(mTbl) == "table" and not mTbl._asiaGetBaseWrapped then
            mTbl._asiaGetBaseWrapped = true
            if type(mTbl.getBaseNpc) == "function" then
                mTbl.getBaseNpc = wrapAsiaNpcGetBaseNpc(mTbl.getBaseNpc)
            end
            if type(mTbl.getRestockTimeLeft) == "function" then
                mTbl.getRestockTimeLeft = wrapAsiaNpcGetRestockTimeLeft(mTbl.getRestockTimeLeft)
            end
        end
        return mTbl
    end)
    ModAPI.wrapClassMethod(clsName, "getBaseNpc", function(orig, selfObj, ...)
        return wrapAsiaNpcGetBaseNpc(orig)(selfObj, ...)
    end)
    if clsName ~= "workshop" then
        ModAPI.wrapClassMethod(clsName, "getRestockTimeLeft", function(orig, selfObj, ...)
            return wrapAsiaNpcGetRestockTimeLeft(orig)(selfObj, ...)
        end)
    end
end

-- ============================================================================
-- Hook 5c: lib.base_npc.method.train_method (Geographic-Distance Shortest Path)
-- ============================================================================
local function wrapTrainGetPathAll(orig)
    return function(selfObj, params)
        if type(selfObj) ~= "table" or type(selfObj.getBaseNpc) ~= "function" then
            return orig(selfObj, params)
        end
        local baseObj = selfObj:getBaseNpc(params)
        if not baseObj or not baseObj.id then
            return nil
        end
        local srcId = baseObj.id
        local baseList = selfObj:getBaseList() or {}
        local baseTable = selfObj:getBaseTable() or {}
        local areaPos = {}
        local bNpc = _G.main and _G.main.baseNpc
        for i = 1, #baseList do
            local bid = baseList[i]
            local obj = bNpc and bNpc.get and bNpc:get(bid)
            local area = obj and obj.getAreaObj and obj:getAreaObj()
            if area and type(area.x) == "number" and type(area.y) == "number" then
                areaPos[bid] = { area.x, area.y }
            end
        end

        local adj = {}
        local dist = {}
        local prev = {}
        local unvisited = {}
        local g2 = _G.geometry2
        for i = 1, #baseList do
            local u = baseList[i]
            local nbTbl = baseTable[u] or {}
            local row = {}
            local pu = areaPos[u]
            for v in pairs(nbTbl) do
                local pv = areaPos[v]
                local w = 1.0
                if pu and pv then
                    if g2 and type(g2.getDistance) == "function" then
                        w = g2.getDistance(pu[1], pu[2], pv[1], pv[2])
                    else
                        local dx = pv[1] - pu[1]
                        local dy = pv[2] - pu[2]
                        w = math.sqrt(dx * dx + dy * dy)
                    end
                    if not w or w <= 0 then
                        w = 0.001
                    end
                end
                row[v] = w
            end
            adj[u] = row
            dist[u] = 9999
            prev[u] = srcId
            unvisited[u] = u
        end
        dist[srcId] = 0

        for _ = 1, #baseList do
            local bestU = nil
            local bestD = 99999
            for k in pairs(unvisited) do
                local dk = dist[k] or 9999
                if (not bestU) or dk < bestD then
                    bestU = k
                    bestD = dk
                end
            end
            if not bestU then
                break
            end
            local row = adj[bestU]
            if row then
                for v, w in pairs(row) do
                    local nd = (dist[bestU] or 9999) + w
                    if nd < (dist[v] or 9999) then
                        dist[v] = nd
                        prev[v] = bestU
                    end
                end
            end
            unvisited[bestU] = nil
        end
        return prev, dist
    end
end

ModAPI.onModule("lib.base_npc.method.train_method", function(tm)
    if type(tm) ~= "table" or tm._asiaGeoDijkstraWrapped then
        return tm
    end
    tm._asiaGeoDijkstraWrapped = true
    if type(tm.getPathAll) == "function" then
        tm.getPathAll = wrapTrainGetPathAll(tm.getPathAll)
    end
    return tm
end)

ModAPI.wrapClassMethod("train", "getPathAll", function(orig, selfObj, params)
    return wrapTrainGetPathAll(orig)(selfObj, params)
end)

-- ============================================================================
-- Hook 5d: Synchronized Interactive Trans-Eurasian & SE Asian Train Map UI
-- ============================================================================
local function formatIntCommas(n)
    local s = tostring(math.floor((tonumber(n) or 0) + 0.5))
    local out = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
    local prev = nil
    while out ~= prev do
        prev = out
        out = string.gsub(out, "^(-?%d+)(%d%d%d)", "%1,%2")
    end
    return out
end

local function isViLang()
    local lang = detectLanguage()
    return (lang == "vi" or lang == "vn" or string.sub(lang, 1, 2) == "vi")
end

local function getAsiaUiFont(needsViGlyphs)
    if needsViGlyphs and type(_G.DayRVietnamese) ~= "table" then
        if type(_G.native) == "table" and _G.native.systemFontBold then
            return _G.native.systemFontBold
        end
        return "default"
    end
    return "russo_one"
end

local function getAsiaStationCanvasPos(bid, baseW, baseH)
    local dom = BASE_DATA.trainMapDomain or { xMin = -3.80, xMax = 22.24, yMin = 4.90, yMax = 17.30 }
    local spanX = (dom.xMax or 22.24) - (dom.xMin or -3.80)
    local spanY = (dom.yMax or 17.30) - (dom.yMin or 4.90)
    local bObj = _G.main and _G.main.baseNpc and _G.main.baseNpc.get and _G.main.baseNpc:get(bid)
    local area = bObj and bObj.getAreaObj and bObj:getAreaObj()
    local wx, wy = nil, nil
    if area and type(area.x) == "number" and type(area.y) == "number" then
        wx, wy = area.x, area.y
    else
        local lay = BASE_DATA.trainMapLayout and BASE_DATA.trainMapLayout[bid]
        if lay then
            wx, wy = lay.wx, lay.wy
        end
    end
    if wx and wy then
        local u = (wx - (dom.xMin or -3.80)) / spanX - 0.5
        local v = (wy - (dom.yMin or 4.90)) / spanY - 0.5
        return u * baseW, v * baseH, wx, wy
    end
    local lay = BASE_DATA.trainMapLayout and BASE_DATA.trainMapLayout[bid]
    if lay then
        return (lay.x or 0) * baseW, (lay.y or 0) * baseH, lay.wx or 9.5, lay.wy or 11.0
    end
    return 0, 0, 9.5, 11.0
end

local function createAsiaTrainTrack(trackGroup, x1, y1, x2, y2, shk)
    local dx = x2 - x1
    local dy = y2 - y1
    local dist = math.sqrt(dx * dx + dy * dy)
    local ang = ((math.atan2(y1 - y2, x1 - x2) + 2 * math.pi) * 180 / math.pi) % 360 + 90
    local mx = (x1 + x2) * 0.5
    local my = (y1 + y2) * 0.5

    local bed = _G.display.newRect(trackGroup, mx, my, shk * 0.013, dist + 2)
    bed:setFillColor(0.09, 0.08, 0.06, 0.88)
    bed.rotation = ang

    local orangeObj = _G.main.obj:new({
        parent = trackGroup,
        image = "orange_path",
        width = shk * 0.0082,
        height = dist,
        rotation = ang,
        x = mx,
        y = my,
    })

    local greenObj = _G.main.obj:new({
        parent = trackGroup,
        image = "green_path",
        width = shk * 0.0115,
        height = dist,
        rotation = ang,
        x = mx,
        y = my,
        isVisible = false,
    })

    return {
        bed = bed,
        orange = orangeObj,
        green = greenObj,
        orangeBaseXS = orangeObj.xScale or 1.0,
        greenBaseXS = greenObj.xScale or 1.0,
    }
end

local function createAsiaTrainNode(uiObj, nodeGroup, bid, nx, ny, labelDir, shk, onSelect)
    local bObj = _G.main and _G.main.baseNpc and _G.main.baseNpc.get and _G.main.baseNpc:get(bid)
    if not bObj then
        return nil
    end
    local root = _G.display.newGroup()
    nodeGroup:insert(root)
    root.x = nx
    root.y = ny

    -- Outer selection glow + junction rings (pinned directly at exact geographic coordinate 0,0)
    local selGlow = _G.main.obj:new({
        parent = root,
        image = "light_circle",
        width = shk * 0.048,
        x = 0,
        y = 0,
        isVisible = false,
    })
    local orangeDot = _G.main.obj:new({
        parent = root,
        image = "orange_circle",
        width = shk * 0.024,
        x = 0,
        y = 0,
    })
    local greenDot = _G.main.obj:new({
        parent = root,
        image = "green_circle",
        width = shk * 0.026,
        x = 0,
        y = 0,
        isVisible = false,
    })

    -- Badge container holds Survivor Base shield emblem + rounded dark parchment nameplate pill
    local badge = _G.display.newGroup()
    root:insert(badge)

    local iconSize = shk * 0.036
    local iconPath = bObj.icon or (bObj.iconFile and ("image/base_icon/" .. bObj.iconFile .. ".png")) or nil
    local textObj = _G.main.obj:new({
        parent = badge,
        text = tostring(bObj.name or bid),
        font = getAsiaUiFont(isViLang()),
        fontSize = shk * 0.0195,
        color = "beige",
    })
    local tw = (textObj.getWidth and textObj:getWidth()) or textObj.width or (shk * 0.11)
    local th = (textObj.getHeight and textObj:getHeight()) or textObj.height or (shk * 0.024)
    local padX = shk * 0.008
    local padY = shk * 0.004
    local gap = iconPath and (shk * 0.005) or 0
    local pillW = (iconPath and iconSize or 0) + gap + tw + padX * 2
    local pillH = math.max(iconSize + shk * 0.004, th + padY * 2)

    local pillBg = _G.display.newRoundedRect(badge, 0, 0, pillW, pillH, shk * 0.007)
    pillBg:setFillColor(0.09, 0.08, 0.06, 0.88)
    pillBg.strokeWidth = 1.6
    pillBg:setStrokeColor(0.62, 0.52, 0.36, 0.85)
    pillBg:toBack()

    local shieldObj = nil
    if iconPath then
        shieldObj = _G.main.obj:new({
            parent = badge,
            image = iconPath,
            width = iconSize,
            x = -pillW * 0.5 + padX + iconSize * 0.5,
            y = 0,
        })
    end
    textObj.x = (iconPath and (-pillW * 0.5 + padX + iconSize + gap + tw * 0.5)) or 0
    textObj.y = 0

    -- Place badge cleanly in collision-free radial slot around station dot (0,0)
    local dotGap = shk * 0.017
    local bx, by = 0, 0
    if labelDir == "right" then
        bx = dotGap + pillW * 0.5
        by = 0
    elseif labelDir == "left" then
        bx = -(dotGap + pillW * 0.5)
        by = 0
    elseif labelDir == "top" then
        bx = 0
        by = -(dotGap + pillH * 0.5)
    elseif labelDir == "bottom" then
        bx = 0
        by = dotGap + pillH * 0.5
    elseif labelDir == "top_left" then
        bx = -(shk * 0.010 + pillW * 0.5)
        by = -(shk * 0.012 + pillH * 0.5)
    elseif labelDir == "top_right" then
        bx = shk * 0.010 + pillW * 0.5
        by = -(shk * 0.012 + pillH * 0.5)
    elseif labelDir == "bottom_left" then
        bx = -(shk * 0.010 + pillW * 0.5)
        by = shk * 0.012 + pillH * 0.5
    else
        bx = shk * 0.010 + pillW * 0.5
        by = shk * 0.012 + pillH * 0.5
    end
    badge.x = bx
    badge.y = by

    -- Short subtle bronze leader tick connecting dot to badge center
    local stem = _G.display.newLine(root, 0, 0, bx * 0.45, by * 0.45)
    stem:setStrokeColor(0.72, 0.56, 0.30, 0.70)
    stem.strokeWidth = 1.6
    stem:toBack()

    local hitFn = function(ev)
        local st = uiObj._asiaTrainMap
        if st and st.lastDragEndedAt and (_G.system and _G.system.getTimer and (_G.system.getTimer() - st.lastDragEndedAt) < 160) then
            return true
        end
        onSelect(bid)
        return true
    end
    pillBg:addEventListener("tap", hitFn)
    orangeDot:addEventListener("tap", hitFn)
    greenDot:addEventListener("tap", hitFn)
    if shieldObj then
        shieldObj:addEventListener("tap", hitFn)
    end

    return {
        id = bid,
        root = root,
        badge = badge,
        pillBg = pillBg,
        textObj = textObj,
        shieldObj = shieldObj,
        selGlow = selGlow,
        orangeDot = orangeDot,
        greenDot = greenDot,
        x = nx,
        y = ny,
    }
end

local function createAsiaHudButton(parent, label, cx, cy, w, h, shk, onTap)
    local grp = _G.display.newGroup()
    parent:insert(grp)
    grp.x = cx
    grp.y = cy
    local bg = _G.display.newRoundedRect(grp, 0, 0, w, h, shk * 0.006)
    bg:setFillColor(0.14, 0.11, 0.08, 0.90)
    bg.strokeWidth = 1.6
    bg:setStrokeColor(0.64, 0.53, 0.35, 0.90)
    local txt = _G.main.obj:new({
        parent = grp,
        text = label,
        font = getAsiaUiFont(isViLang()),
        fontSize = shk * 0.0175,
        color = "beige",
        x = 0,
        y = 0,
    })
    bg:addEventListener("tap", function()
        onTap()
        return true
    end)
    return { group = grp, bg = bg, txt = txt }
end

local function applyAsiaViewport(st)
    if not st or not st.worldCanvas or not st.worldCanvas.removeSelf then
        return
    end
    local zoom = math.max(st.zoomMin, math.min(st.zoomMax, st.zoom or 1.0))
    st.zoom = zoom
    local halfW = (st.baseW * zoom) * 0.5
    local halfH = (st.baseH * zoom) * 0.5
    local maxPanX = math.max(0, halfW - st.mapW * 0.5)
    local maxPanY = math.max(0, halfH - st.mapH * 0.5)
    local px = math.max(-maxPanX, math.min(maxPanX, st.panX or 0))
    local py = math.max(-maxPanY, math.min(maxPanY, st.panY or 0))
    st.panX = px
    st.panY = py

    st.worldCanvas.xScale = zoom
    st.worldCanvas.yScale = zoom
    st.worldCanvas.x = px
    st.worldCanvas.y = py

    -- Counter-scale station badges & track widths smoothly across all zooms
    local pinScale = (1.0 / zoom) * math.pow(zoom, 0.20)
    pinScale = math.max(0.42, math.min(1.25, pinScale))
    for _, node in pairs(st.nodes or {}) do
        if node.root and node.root.removeSelf then
            node.root.xScale = pinScale
            node.root.yScale = pinScale
        end
    end
    local trScale = math.max(0.38, math.min(1.15, (1.0 / zoom) * math.pow(zoom, 0.22)))
    for _, tr in pairs(st.tracks or {}) do
        if tr.bed and tr.bed.removeSelf then
            tr.bed.xScale = trScale
        end
        if tr.orange and tr.orange.removeSelf then
            tr.orange.xScale = (tr.orangeBaseXS or 1.0) * trScale
        end
        if tr.green and tr.green.removeSelf then
            tr.green.xScale = (tr.greenBaseXS or 1.0) * trScale
        end
    end
end

local function frameAsiaWorldBox(st, xMin, xMax, yMin, yMax)
    if not st then
        return
    end
    local dom = BASE_DATA.trainMapDomain or { xMin = -3.80, xMax = 22.24, yMin = 4.90, yMax = 17.30 }
    local spanX = (dom.xMax or 22.24) - (dom.xMin or -3.80)
    local spanY = (dom.yMax or 17.30) - (dom.yMin or 4.90)
    local u0 = (xMin - (dom.xMin or -3.80)) / spanX - 0.5
    local u1 = (xMax - (dom.xMin or -3.80)) / spanX - 0.5
    local v0 = (yMin - (dom.yMin or 4.90)) / spanY - 0.5
    local v1 = (yMax - (dom.yMin or 4.90)) / spanY - 0.5
    local boxW = math.max(0.08, math.abs(u1 - u0)) * st.baseW
    local boxH = math.max(0.08, math.abs(v1 - v0)) * st.baseH
    local zW = (st.mapW * 0.90) / boxW
    local zH = (st.mapH * 0.86) / boxH
    local z = math.max(st.zoomMin, math.min(st.zoomMax, math.min(zW, zH)))
    local cu = (u0 + u1) * 0.5
    local cv = (v0 + v1) * 0.5
    st.zoom = z
    st.panX = -(cu * st.baseW * z)
    st.panY = -(cv * st.baseH * z)
    applyAsiaViewport(st)
end

local function syncAsiaTrainMap(uiObj)
    local st = uiObj and uiObj._asiaTrainMap
    if not st or not st.worldCanvas or not st.worldCanvas.removeSelf then
        return
    end
    local baseId = uiObj.baseObj and uiObj.baseObj.id
    local targetId = uiObj.targetId
    local pathData = uiObj.pathData
    local pathList = (type(pathData) == "table" and type(pathData.baseList) == "table") and pathData.baseList or {}

    local inRouteSet = {}
    local edgeInRoute = {}
    for i = 1, #pathList do
        local idA = pathList[i]
        inRouteSet[idA] = true
        local idB = pathList[i + 1]
        if idB then
            edgeInRoute[idA .. "|" .. idB] = true
            edgeInRoute[idB .. "|" .. idA] = true
        end
    end

    for key, tr in pairs(st.tracks or {}) do
        if tr.green and tr.green.removeSelf then
            tr.green.isVisible = (edgeInRoute[key] == true)
        end
    end

    for bid, node in pairs(st.nodes or {}) do
        local isOrigin = (bid == baseId)
        local isTarget = (bid == targetId)
        local inRoute = (inRouteSet[bid] == true)
        if node.selGlow and node.selGlow.removeSelf then
            node.selGlow.isVisible = (isOrigin or isTarget)
        end
        if node.greenDot and node.greenDot.removeSelf then
            node.greenDot.isVisible = inRoute
        end
        if node.pillBg and node.pillBg.removeSelf then
            if isOrigin then
                node.pillBg:setFillColor(0.14, 0.22, 0.11, 0.94)
                node.pillBg:setStrokeColor(0.55, 0.88, 0.36, 1.0)
            elseif isTarget then
                node.pillBg:setFillColor(0.13, 0.20, 0.10, 0.94)
                node.pillBg:setStrokeColor(0.86, 0.78, 0.38, 1.0)
            elseif inRoute then
                node.pillBg:setFillColor(0.12, 0.16, 0.09, 0.92)
                node.pillBg:setStrokeColor(0.48, 0.76, 0.34, 0.95)
            else
                node.pillBg:setFillColor(0.09, 0.08, 0.06, 0.86)
                node.pillBg:setStrokeColor(0.60, 0.50, 0.35, 0.82)
            end
        end
        -- Keep latest localized base name synced
        local bObj = _G.main and _G.main.baseNpc and _G.main.baseNpc.get and _G.main.baseNpc:get(bid)
        if bObj and node.textObj and node.textObj.setText then
            pcall(node.textObj.setText, node.textObj, tostring(bObj.name or bid))
        end
    end

    -- Update bottom-left route telemetry pill
    if st.infoText and st.infoText.setText then
        local vi = isViLang()
        local msg
        if type(pathData) == "table" and (pathData.distance or 0) > 0 and #pathList >= 2 then
            local hops = #pathList - 1
            local distStr = formatIntCommas(pathData.distance)
            if vi then
                msg = "Tuyến đường sắt: " .. distStr .. " km  •  " .. tostring(hops) .. " chặng (" .. tostring(#pathList) .. " ga)"
            else
                msg = "Rail Route: " .. distStr .. " km  •  " .. tostring(hops) .. " hops (" .. tostring(#pathList) .. " stations)"
            end
        else
            if vi then
                msg = "Mạng lưới Đường sắt Á–Âu (20 ga)  •  Kéo để xem, lăn chuột / [+/-] để thu phóng"
            else
                msg = "Trans-Eurasian Rail Network (20 stations)  •  Drag to pan, scroll / [+/-] to zoom"
            end
        end
        pcall(st.infoText.setText, st.infoText, msg)
        if st.infoBg and st.infoBg.removeSelf then
            local iw = ((st.infoText.getWidth and st.infoText:getWidth()) or st.infoText.width or (st.shk * 0.34)) + st.shk * 0.028
            st.infoBg.width = iw
            st.infoBg.x = -st.mapW * 0.5 + st.shk * 0.016 + iw * 0.5
            st.infoText.x = st.infoBg.x
        end
    end
end

local function cleanupAsiaTrainViewport(uiObj)
    local st = uiObj and uiObj._asiaTrainMap
    if not st then
        return
    end
    if st.mouseListener and _G.Runtime and type(_G.Runtime.removeEventListener) == "function" then
        pcall(_G.Runtime.removeEventListener, _G.Runtime, "mouse", st.mouseListener)
        st.mouseListener = nil
    end
    if st.viewportRoot and st.viewportRoot.removeSelf then
        pcall(st.viewportRoot.removeSelf, st.viewportRoot)
    end
    uiObj._asiaTrainMap = nil
end

local function setupAsiaTrainViewport(uiObj)
    if not uiObj or not uiObj.mapGroup or not _G.display or not _G.main or not _G.main.obj then
        return
    end
    cleanupAsiaTrainViewport(uiObj)

    -- Hide vanilla's unclipped external groups & static background child inside mapGroup
    if uiObj.contRibGroup then
        uiObj.contRibGroup.isVisible = false
    end
    if uiObj.contGroup then
        uiObj.contGroup.isVisible = false
    end
    local mg = uiObj.mapGroup
    for i = 1, (mg.numChildren or 0) do
        local ch = mg[i]
        if ch then
            ch.isVisible = false
        end
    end

    local mapW = (mg.getWidth and mg:getWidth()) or mg.width or ((_G.SWK or 1920) * 0.72)
    local mapH = (mg.getHeight and mg:getHeight()) or mg.height or ((_G.SHK or 1080) * 0.55)
    local shk = _G.SHK or _G.SH or 1080
    local dom = BASE_DATA.trainMapDomain or { xMin = -3.80, xMax = 22.24, yMin = 4.90, yMax = 17.30 }
    local aspect = ((dom.xMax or 22.24) - (dom.xMin or -3.80)) / ((dom.yMax or 17.30) - (dom.yMin or 4.90))
    local baseW = mapW
    local baseH = mapW / aspect

    local viewportRoot = _G.display.newGroup()
    mg:insert(viewportRoot)

    -- Seamless Day R ocean slate-teal backdrop
    local oceanBackdrop = _G.display.newRect(viewportRoot, 0, 0, mapW + 4, mapH + 4)
    oceanBackdrop:setFillColor(63 / 255, 71 / 255, 74 / 255, 1.0)

    -- Interactive touch-drag pan layer
    local panSurface = _G.display.newRect(viewportRoot, 0, 0, mapW, mapH)
    panSurface:setFillColor(0, 0, 0, 0.01)
    panSurface.isHitTestable = true

    local worldCanvas = _G.display.newGroup()
    viewportRoot:insert(worldCanvas)

    -- Load our clean-room 2940x1400 widescreen synchronized cartographic map
    local imgPath, baseDir = nil, nil
    if _G.main.images and type(_G.main.images.getImagePath) == "function" then
        local okImg, p, d = pcall(_G.main.images.getImagePath, _G.main.images, "asia_train_map")
        if okImg and p then
            imgPath, baseDir = p, d
        end
    end
    local mapBg = _G.main.obj:new({
        parent = worldCanvas,
        image = imgPath or "image/interface/npc_base/train_map.jpg",
        baseDir = baseDir,
        width = baseW,
        height = baseH,
        x = 0,
        y = 0,
    })

    local trackGroup = _G.display.newGroup()
    worldCanvas:insert(trackGroup)
    local nodeGroup = _G.display.newGroup()
    worldCanvas:insert(nodeGroup)

    local st = {
        viewportRoot = viewportRoot,
        worldCanvas = worldCanvas,
        mapBg = mapBg,
        trackGroup = trackGroup,
        nodeGroup = nodeGroup,
        mapW = mapW,
        mapH = mapH,
        shk = shk,
        baseW = baseW,
        baseH = baseH,
        zoomMin = math.max(1.0, mapH / baseH),
        zoomMax = 3.80,
        zoom = 1.65,
        panX = 0,
        panY = 0,
        tracks = {},
        nodes = {},
        nodeCoords = {},
        lastDragEndedAt = 0,
    }
    uiObj._asiaTrainMap = st

    local trainObj = uiObj.trainObj
    local baseTable = (trainObj and trainObj.getBaseTable and trainObj:getBaseTable()) or {}
    local mapBaseList = (trainObj and trainObj.getMapBaseList and trainObj:getMapBaseList()) or {}

    -- 1. Resolve exact geographic canvas coordinates for all connected railway stations
    local stationSet = {}
    for i = 1, #mapBaseList do
        local entry = mapBaseList[i]
        local bid = entry and entry.id
        if bid and baseTable[bid] then
            local nx, ny, wx, wy = getAsiaStationCanvasPos(bid, baseW, baseH)
            local lay = BASE_DATA.trainMapLayout and BASE_DATA.trainMapLayout[bid]
            st.nodeCoords[bid] = { x = nx, y = ny, wx = wx, wy = wy, labelDir = (entry.labelDir or (lay and lay.labelDir) or "right") }
            stationSet[bid] = true
        end
    end

    -- 2. Draw all undirected railway segments (dark trackbed + orange_path + green_path)
    local seenEdge = {}
    for u, nbs in pairs(baseTable) do
        local cu = st.nodeCoords[u]
        if cu and type(nbs) == "table" then
            for v in pairs(nbs) do
                local cv = st.nodeCoords[v]
                local eKey = (u < v) and (u .. "|" .. v) or (v .. "|" .. u)
                if cv and not seenEdge[eKey] then
                    seenEdge[eKey] = true
                    local tr = createAsiaTrainTrack(trackGroup, cu.x, cu.y, cv.x, cv.y, shk)
                    st.tracks[u .. "|" .. v] = tr
                    st.tracks[v .. "|" .. u] = tr
                end
            end
        end
    end

    -- 3. Draw all 20 clickable station nodes (shield emblem + rounded Vietnamese pill nameplate)
    local function onSelectStation(bid)
        if not uiObj.baseObj or bid == uiObj.baseObj.id then
            uiObj.targetId = nil
        elseif uiObj.targetId == bid then
            uiObj.targetId = nil
        else
            uiObj.targetId = bid
        end
        if type(uiObj.update) == "function" then
            uiObj:update()
        end
    end

    for bid in pairs(stationSet) do
        local c = st.nodeCoords[bid]
        local node = createAsiaTrainNode(uiObj, nodeGroup, bid, c.x, c.y, c.labelDir, shk, onSelectStation)
        if node then
            st.nodes[bid] = node
        end
    end

    -- 4. Drag-to-pan touch handler (stage focus only after 6px drag threshold so taps on stations work cleanly)
    local dragState = { active = false, moved = false, startX = 0, startY = 0, origPanX = 0, origPanY = 0 }
    panSurface:addEventListener("touch", function(ev)
        if ev.phase == "began" then
            dragState.active = true
            dragState.moved = false
            dragState.startX = ev.x
            dragState.startY = ev.y
            dragState.origPanX = st.panX
            dragState.origPanY = st.panY
            return true
        elseif ev.phase == "moved" and dragState.active then
            local dx = ev.x - dragState.startX
            local dy = ev.y - dragState.startY
            if (not dragState.moved) and (dx * dx + dy * dy) >= 36 then
                dragState.moved = true
                if _G.display.getCurrentStage then
                    _G.display.getCurrentStage():setFocus(ev.target)
                end
            end
            if dragState.moved then
                st.panX = dragState.origPanX + dx
                st.panY = dragState.origPanY + dy
                applyAsiaViewport(st)
            end
            return true
        elseif ev.phase == "ended" or ev.phase == "cancelled" then
            if dragState.moved then
                st.lastDragEndedAt = (_G.system and _G.system.getTimer and _G.system.getTimer()) or 0
                if _G.display.getCurrentStage then
                    _G.display.getCurrentStage():setFocus(nil)
                end
            end
            dragState.active = false
            dragState.moved = false
            return true
        end
        return false
    end)

    -- 5. Mouse-wheel zoom listener with bulletproof finalize cleanup
    local function onMouseEvent(ev)
        if not (worldCanvas and worldCanvas.removeSelf and mg and mg.removeSelf) then
            if _G.Runtime and type(_G.Runtime.removeEventListener) == "function" then
                pcall(_G.Runtime.removeEventListener, _G.Runtime, "mouse", onMouseEvent)
            end
            return false
        end
        local sy = ev and ev.scrollY
        if type(sy) == "number" and sy ~= 0 then
            local bnd = mg.contentBounds
            if bnd and ev.x >= bnd.xMin and ev.x <= bnd.xMax and ev.y >= bnd.yMin and ev.y <= bnd.yMax then
                local factor = (sy < 0) and 1.16 or (1.0 / 1.16)
                local oldZ = st.zoom
                local newZ = math.max(st.zoomMin, math.min(st.zoomMax, oldZ * factor))
                if math.abs(newZ - oldZ) > 0.001 then
                    local ratio = newZ / oldZ
                    st.zoom = newZ
                    st.panX = st.panX * ratio
                    st.panY = st.panY * ratio
                    applyAsiaViewport(st)
                end
            end
        end
        return false
    end
    st.mouseListener = onMouseEvent
    if _G.Runtime and type(_G.Runtime.addEventListener) == "function" then
        _G.Runtime:addEventListener("mouse", onMouseEvent)
    end
    worldCanvas:addEventListener("finalize", function()
        if st.mouseListener and _G.Runtime and type(_G.Runtime.removeEventListener) == "function" then
            pcall(_G.Runtime.removeEventListener, _G.Runtime, "mouse", st.mouseListener)
            st.mouseListener = nil
        end
    end)

    -- 6. Camera preset helper exposed on uiObj (used by HUD buttons & verification)
    local function setViewMode(mode)
        if mode == "full" then
            frameAsiaWorldBox(st, 3.60, 14.30, 5.15, 17.15)
        elseif mode == "asia" then
            frameAsiaWorldBox(st, 8.20, 14.40, 7.40, 17.15)
        elseif mode == "indochina" then
            frameAsiaWorldBox(st, 8.25, 12.60, 13.45, 17.15)
        else
            local curId = uiObj.baseObj and uiObj.baseObj.id
            local curC = curId and st.nodeCoords[curId]
            if curC then
                if curC.wy >= 13.5 then
                    frameAsiaWorldBox(st, 8.25, 12.60, 13.45, 17.15)
                elseif curC.wy >= 8.2 then
                    frameAsiaWorldBox(st, 8.50, 14.20, 8.10, 14.90)
                else
                    frameAsiaWorldBox(st, 3.70, 10.20, 5.20, 8.90)
                end
            else
                frameAsiaWorldBox(st, 8.20, 14.40, 7.40, 17.15)
            end
        end
    end
    uiObj.setAsiaMapView = function(_, mode)
        setViewMode(mode)
    end

    -- 7. Authentic Day R HUD Controls inside mapGroup (top-left presets, top-right +/- zoom, bottom-left route bar)
    local hudGroup = _G.display.newGroup()
    viewportRoot:insert(hudGroup)
    local vi = isViLang()
    local btnH = shk * 0.036
    local topY = -mapH * 0.5 + shk * 0.028
    local curX = -mapW * 0.5 + shk * 0.016
    local presets = {
        { "full", vi and "Toàn tuyến" or "Full Map", shk * 0.115 },
        { "asia", vi and "Châu Á" or "Asia", shk * 0.092 },
        { "indochina", vi and "Đông Dương" or "Indochina", shk * 0.122 },
        { "here", vi and "Ga này" or "Here", shk * 0.088 },
    }
    for pi = 1, #presets do
        local pr = presets[pi]
        local bw = pr[3]
        createAsiaHudButton(hudGroup, pr[2], curX + bw * 0.5, topY, bw, btnH, shk, function()
            setViewMode(pr[1])
        end)
        curX = curX + bw + shk * 0.008
    end

    -- Top-right [+] / [-] zoom buttons (staying clear of right sidebar drop shadow)
    local zBtnW = shk * 0.042
    local zRightX = mapW * 0.5 - shk * 0.045
    createAsiaHudButton(hudGroup, "+", zRightX, topY, zBtnW, btnH, shk, function()
        local oldZ = st.zoom
        local newZ = math.min(st.zoomMax, oldZ * 1.25)
        local ratio = newZ / oldZ
        st.zoom = newZ
        st.panX = st.panX * ratio
        st.panY = st.panY * ratio
        applyAsiaViewport(st)
    end)
    createAsiaHudButton(hudGroup, "-", zRightX - zBtnW - shk * 0.008, topY, zBtnW, btnH, shk, function()
        local oldZ = st.zoom
        local newZ = math.max(st.zoomMin, oldZ / 1.25)
        local ratio = newZ / oldZ
        st.zoom = newZ
        st.panX = st.panX * ratio
        st.panY = st.panY * ratio
        applyAsiaViewport(st)
    end)

    -- Bottom-left telemetry pill
    local infoY = mapH * 0.5 - shk * 0.026
    local infoBg = _G.display.newRoundedRect(hudGroup, -mapW * 0.5 + shk * 0.22, infoY, shk * 0.40, shk * 0.034, shk * 0.006)
    infoBg:setFillColor(0.09, 0.08, 0.06, 0.88)
    infoBg.strokeWidth = 1.4
    infoBg:setStrokeColor(0.62, 0.52, 0.35, 0.82)
    local infoText = _G.main.obj:new({
        parent = hudGroup,
        text = "",
        font = getAsiaUiFont(isViLang()),
        fontSize = shk * 0.0175,
        color = "beige",
        x = infoBg.x,
        y = infoY,
    })
    st.infoBg = infoBg
    st.infoText = infoText

    -- Initial smart framing around current station
    setViewMode("here")
    syncAsiaTrainMap(uiObj)
end

local function installAsiaTrainUi()
    local iface = _G.main and _G.main.interface
    local tpl = iface and type(iface.table) == "table" and iface.table["npc_train"]
    if type(tpl) ~= "table" or tpl._asiaTrainUiWrapped then
        return false
    end
    tpl._asiaTrainUiWrapped = true

    local origAfterOpen = tpl.updateAfterOpen
    tpl.updateAfterOpen = function(selfObj, params, ...)
        applyCityStrings(_G.strings)
        local r1, r2 = nil, nil
        if type(origAfterOpen) == "function" then
            r1, r2 = origAfterOpen(selfObj, params, ...)
        end
        pcall(setupAsiaTrainViewport, selfObj)
        return r1, r2
    end

    local origUpdate = tpl.update
    tpl.update = function(selfObj, ...)
        local r1, r2 = nil, nil
        if type(origUpdate) == "function" then
            r1, r2 = origUpdate(selfObj, ...)
        end
        pcall(syncAsiaTrainMap, selfObj)
        return r1, r2
    end

    local origClose = tpl.close
    tpl.close = function(selfObj, params, ...)
        pcall(cleanupAsiaTrainViewport, selfObj)
        if type(origClose) == "function" then
            return origClose(selfObj, params, ...)
        end
    end
    return true
end

ModAPI.onModule("lib.interface.npc.ui_base_train", function(ret)
    installAsiaTrainUi()
    return ret
end)

local function appendLocPairsWithLang(locTbl, useVi)
    if type(locTbl) ~= "table" then
        return locTbl
    end
    if locTbl._asiaLocAppended then
        return locTbl
    end
    locTbl._asiaLocAppended = true

    -- Opt 5: Only hash-index keys belonging to our namespaces (avoids ~22,000 vanilla string key allocations per language table)
    local seen = {}
    for i = 1, #locTbl do
        local row = locTbl[i]
        local k = type(row) == "table" and row[1]
        if type(k) == "string" and (string.find(k, "sea_", 1, true) or string.find(k, "asia_", 1, true)) then
            seen[k] = true
        end
    end
    local namesArr = useVi and CITY_NAMES_VI or CITY_NAMES_EN
    for i = 1, CITY_COUNT do
        local key = "city." .. CITY_IDS[i]
        if not seen[key] then
            locTbl[#locTbl + 1] = { key, namesArr[i] }
            seen[key] = true
        end
    end
    local bases = BASE_DATA.bases or {}
    for i = 1, #bases do
        local b = bases[i]
        local bName = useVi and b.vi or b.en
        local key1 = "city." .. b.areaId
        if not seen[key1] then
            locTbl[#locTbl + 1] = { key1, bName }
            seen[key1] = true
        end
        if not seen[b.areaId] then
            locTbl[#locTbl + 1] = { b.areaId, bName }
            seen[b.areaId] = true
        end
    end
    local cItems = CONTENT_DATA.items or {}
    for i = 1, #cItems do
        local it = cItems[i]
        local kN = it.id .. ".name"
        local kD = it.id .. ".description"
        if not seen[kN] then
            locTbl[#locTbl + 1] = { kN, useVi and it.vi_name or it.en_name }
            seen[kN] = true
        end
        if not seen[kD] then
            locTbl[#locTbl + 1] = { kD, useVi and it.vi_desc or it.en_desc }
            seen[kD] = true
        end
    end
    local bScenes = CONTENT_DATA.biomeScenes or {}
    for i = 1, #bScenes do
        local sc = bScenes[i]
        local kS = "searchBiome." .. sc.textId
        if not seen[kS] then
            locTbl[#locTbl + 1] = { kS, useVi and sc.vi or sc.en }
            seen[kS] = true
        end
    end
    local cEnemies = CONTENT_DATA.enemies or {}
    for i = 1, #cEnemies do
        local en = cEnemies[i]
        local kE = "enemies." .. en.id
        if not seen[kE] then
            locTbl[#locTbl + 1] = { kE, useVi and en.vi or en.en }
            seen[kE] = true
        end
    end
    local eq = CONTENT_DATA.expeditionQuest
    if type(eq) == "table" and eq.id then
        local kQN = "quests." .. eq.id .. ".name"
        if not seen[kQN] then
            locTbl[#locTbl + 1] = { kQN, useVi and eq.name_vi or eq.name_en }
            seen[kQN] = true
        end
        for si = 1, #(eq.steps or {}) do
            local st = eq.steps[si]
            local sKey = tostring(st.step)
            local kT = "quests." .. eq.id .. "." .. sKey
            if not seen[kT] then
                locTbl[#locTbl + 1] = { kT, useVi and st.vi_text or st.en_text }
                seen[kT] = true
            end
            local hTxt = useVi and st.vi_hint or st.en_hint
            if hTxt then
                local kH = "quests." .. eq.id .. ".hint" .. sKey
                if not seen[kH] then
                    locTbl[#locTbl + 1] = { kH, hTxt }
                    seen[kH] = true
                end
            end
        end
    end
    local lmStrMap = useVi and LANDMARK_DATA.stringsVi or LANDMARK_DATA.stringsEn
    if type(lmStrMap) == "table" then
        for lk, lval in pairs(lmStrMap) do
            local keyC = "city." .. lk
            if not seen[keyC] then
                locTbl[#locTbl + 1] = { keyC, lval }
                seen[keyC] = true
            end
        end
    end
    local evStrMap = useVi and EVENT_DATA.stringsVi or EVENT_DATA.stringsEn
    if type(evStrMap) == "table" then
        for ek, eval in pairs(evStrMap) do
            local keyC = "city." .. ek
            if not seen[keyC] then
                locTbl[#locTbl + 1] = { keyC, eval }
                seen[keyC] = true
            end
            if not seen[ek] then
                locTbl[#locTbl + 1] = { ek, eval }
                seen[ek] = true
            end
        end
    end
    local evLangMap = useVi and EVENT_DATA.eventLangVi or EVENT_DATA.eventLangEn
    if type(evLangMap) == "table" then
        for evId, langEntry in pairs(evLangMap) do
            for epId, epTxt in pairs(langEntry.episode or {}) do
                local ke = "randomEvent." .. evId .. ".episode." .. tostring(epId)
                if not seen[ke] then
                    locTbl[#locTbl + 1] = { ke, epTxt }
                    seen[ke] = true
                end
            end
            for chId, chTxt in pairs(langEntry.choice or {}) do
                local kc = "randomEvent." .. evId .. ".choice." .. tostring(chId)
                if not seen[kc] then
                    locTbl[#locTbl + 1] = { kc, chTxt }
                    seen[kc] = true
                end
            end
        end
    end
    return locTbl
end

local function appendLocPairs(locTbl)
    return appendLocPairsWithLang(locTbl, false)
end

ModAPI.onModule("lib.localization.en", appendLocPairs)
ModAPI.onModule("lib.localization.ru_v2", appendLocPairs)

ModAPI.onModule("lib.language_strings.city", function(cityStrings)
    if type(cityStrings) ~= "table" then
        return cityStrings
    end
    local lang = detectLanguage()
    local useVi = (lang == "vi" or lang == "vn" or string.sub(lang, 1, 2) == "vi")
    local namesArr = useVi and CITY_NAMES_VI or CITY_NAMES_EN
    for i = 1, CITY_COUNT do
        cityStrings[CITY_IDS[i]] = namesArr[i]
    end
    local bases = BASE_DATA.bases or {}
    for i = 1, #bases do
        local b = bases[i]
        cityStrings[b.areaId] = useVi and b.vi or b.en
    end
    local lmStrMap = useVi and LANDMARK_DATA.stringsVi or LANDMARK_DATA.stringsEn
    if type(lmStrMap) == "table" then
        for lk, lval in pairs(lmStrMap) do
            cityStrings[lk] = lval
        end
    end
    local evStrMap = useVi and EVENT_DATA.stringsVi or EVENT_DATA.stringsEn
    if type(evStrMap) == "table" then
        for ek, eval in pairs(evStrMap) do
            cityStrings[ek] = eval
        end
    end
    return cityStrings
end)

-- ============================================================================
-- Hook 5e: Live EN <-> VI Settings Language-Switch Synchronization
-- ============================================================================
local function refreshAsiaOpenUiAfterLangChange(langOverride)
    local n = applyCityStrings(_G.strings, langOverride, true)
    if type(_G.__vn_z111_arsenal_sync_lang) == "function" then
        pcall(_G.__vn_z111_arsenal_sync_lang)
    end
    if type(_G.__cn_pla_arsenal_sync_lang) == "function" then
        pcall(_G.__cn_pla_arsenal_sync_lang)
    end
    if type(_G.__rc_sync_lang) == "function" then
        pcall(_G.__rc_sync_lang)
    end
    if type(_G.__rc_hc_sync_lang) == "function" then
        pcall(_G.__rc_hc_sync_lang)
    end
    if type(_G.__asia_regional_vehicles_sync_lang) == "function" then
        pcall(_G.__asia_regional_vehicles_sync_lang)
    end
    if type(_G.__vn_medical_and_rations_sync_lang) == "function" then
        pcall(_G.__vn_medical_and_rations_sync_lang)
    end
    local okMg, mg = pcall(require, "lib.map.map_global")
    if okMg and type(mg) == "table" and mg.checkOpen and mg:checkOpen() then
        pcall(function()
            if mg.obj and type(mg.obj.imageObj) == "table" then
                for id, icon in pairs(mg.obj.imageObj) do
                    if icon and icon.removeSelf then
                        icon:removeSelf()
                    end
                    mg.obj.imageObj[id] = nil
                end
            end
            mg:update()
        end)
    end
    local iface = _G.main and _G.main.interface
    if type(iface) == "table" and type(iface.getObj) == "function" then
        local okT, trainUi = pcall(iface.getObj, iface, "npc_train")
        if okT and type(trainUi) == "table" and trainUi.isOpen and trainUi._asiaTrainMap then
            pcall(syncAsiaTrainMap, trainUi)
        end
        local okQ, qUi = pcall(iface.getObj, iface, "quest_list")
        if okQ and type(qUi) == "table" and qUi.isOpen and type(qUi.update) == "function" then
            pcall(qUi.update, qUi)
        end
        local okRE, reUi = pcall(iface.getObj, iface, "random_event")
        if okRE and type(reUi) == "table" and reUi.isOpen and type(reUi.update) == "function" then
            pcall(reUi.update, reUi)
        end
    end
    return n
end

local rawSettingEditFn = nil

local function runWrappedLanguageLoad(origLoad, selfObj, ...)
    local wantedLang = detectLanguage()
    local okL, r1, r2 = pcall(origLoad, selfObj, ...)
    if (not okL) or type(_G.strings) ~= "table" or type(_G.strings.city) ~= "table" then
        local st = _G.main and _G.main.setting
        local setter = rawSettingEditFn or (type(st) == "table" and st.edit)
        if type(st) == "table" and type(setter) == "function" and wantedLang ~= "en" then
            pcall(setter, st, "language", "en")
            if type(package) == "table" and type(package.loaded) == "table" then
                package.loaded["lib.language_strings.language_generated"] = nil
            end
            okL, r1, r2 = pcall(origLoad, selfObj, ...)
            pcall(setter, st, "language", wantedLang)
        end
    end
    pcall(refreshAsiaOpenUiAfterLangChange, wantedLang)
    if okL then
        return r1, r2
    end
end

if type(ModAPI.wrapMethod) == "function" then
    ModAPI.wrapMethod("lib.language_strings.language_master", "load", function(origLoad, selfObj, ...)
        return runWrappedLanguageLoad(origLoad, selfObj, ...)
    end)
end

local function hookAsiaSettingLanguageEdit()
    local m = _G.main
    local st = type(m) == "table" and m.setting or nil
    if type(st) == "table" and type(st.edit) == "function" and not st._asiaSettingEditWrapped then
        st._asiaSettingEditWrapped = true
        local origEdit = st.edit
        rawSettingEditFn = origEdit
        st.edit = function(selfObj, key, val, ...)
            if key == "language" and type(val) == "string" and val ~= "" then
                activeLangOverride = nil
            end
            local res = origEdit(selfObj, key, val, ...)
            if key == "language" and type(val) == "string" and val ~= "" then
                pcall(refreshAsiaOpenUiAfterLangChange, val)
            end
            return res
        end
    end
    if type(m) == "table" and type(m.language) == "table" and type(m.language.load) == "function" and not m.language._asiaLangLoadWrapped then
        m.language._asiaLangLoadWrapped = true
        local origLangLoad = m.language.load
        m.language.load = function(selfObj, ...)
            return runWrappedLanguageLoad(origLangLoad, selfObj, ...)
        end
    end
end

-- ============================================================================
-- Hook 6: lib.map.map_global (8-quadrant 2x4 mosaic & -4.5*tw pin alignment)
-- ============================================================================
ModAPI.onModule("lib.map.map_global", function(mg)
    if type(mg) ~= "table" or mg._asia16x18Wrapped then
        return mg
    end
    mg._asia16x18Wrapped = true

    local origUpdate = mg.update
    if type(origUpdate) == "function" then
        mg.update = function(self, ...)
            local grp = self and self.group
            if grp and not grp.bg and type(_G.main) == "table" and _G.main.obj and _G.main.images and _G.display then
                local tileLayer = self:getLayer("tile")
                local sh = _G.SH or _G.display.contentHeight or 1080
                local qh = sh * 9.0 / 16.0
                local bg = _G.main.obj:new({ parent = tileLayer, group = true })
                grp.bg = bg
                _G.display.setDefault("magTextureFilter", "nearest")
                _G.display.setDefault("minTextureFilter", "nearest")
                for q = 1, 8 do
                    local imgPath, baseDir = _G.main.images:getImagePath("global_map" .. q)
                    local col = (q - 1) % 2
                    local row = math.ceil(q / 2)
                    if imgPath then
                        _G.main.obj:new({
                            bg,
                            image = imgPath,
                            baseDir = baseDir,
                            width = sh,
                            x = 0,
                            y = (row - 3) * qh,
                            anchorX = (col == 0) and 1 or 0,
                            anchorY = 0,
                        })
                    end
                end
                _G.display.setDefault("magTextureFilter", "linear")
                _G.display.setDefault("minTextureFilter", "linear")
                -- Refresh touch-pan border to match 16x18 world height
                if type(grp.border) == "table" then
                    local sw = _G.SW or _G.display.contentWidth or 1920
                    local shk = _G.SHK or sh
                    local swk = _G.SWK or sw
                    local bw = sh * 2.0
                    local bh = qh * 4.0
                    grp.border.left = bw * 0.5 - sw * 0.5
                    grp.border.right = -bw * 0.5 + sw * 0.5
                    grp.border.top = bh * 0.5 - sh * 0.5 + shk * 0.06
                    grp.border.bottom = -bh * 0.5 + sh * 0.5 - swk * 0.079
                end
            end
            return origUpdate(self, ...)
        end
    end

    if type(mg.obj) == "table" and type(mg.obj.create) == "function" then
        local origObjCreate = mg.obj.create
        mg.obj.create = function(selfObj, locObj, ...)
            local icon = origObjCreate(selfObj, locObj, ...)
            if type(icon) == "table" and not icon._asiaYShifted then
                local sh = _G.SH or (_G.display and _G.display.contentHeight) or 1080
                local mw = (type(_G.main) == "table" and _G.main.config and _G.main.config.map and _G.main.config.map:get("mapWidth")) or WORLD_W
                local tw = (sh * 2.0) / mw
                icon.y = (icon.y or 0) - 4.5 * tw
                icon._asiaYShifted = true
            end
            return icon
        end
    end

    if type(mg.open) == "function" then
        local origOpen = mg.open
        mg.open = function(self, ...)
            applyCityStrings(_G.strings)
            return origOpen(self, ...)
        end
    end

    return mg
end)

-- ============================================================================
-- Hook 7: lib.biome.biome_logic (Opt 2: O(1) active 3x3 tile tracker & y<=17.99)
-- ============================================================================
local _asiaLastDecodeTx = nil
local _asiaLastDecodeTy = nil
local _asiaActiveDecodedSet = {}
local _asiaDecodeSeeded = false
local _EMPTY_BIOME_TABLE = {}

local function wrapDecodePosFn(orig)
    return function(selfObj, pos)
        local m = _G.main
        if type(m) ~= "table" or not m.tile or type(m.tile.table) ~= "table" then
            return orig(selfObj, pos)
        end
        local p = pos or (m.character and m.character:get("position"))
        if not p or type(p.x) ~= "number" or type(p.y) ~= "number" then
            return orig(selfObj, pos)
        end
        local tx = math.max(1, math.min(WORLD_W, math.ceil(p.x)))
        local ty = math.max(1, math.min(WORLD_H, math.ceil(p.y)))
        local tlist = m.tile.table

        if not _asiaDecodeSeeded then
            for i = 1, #tlist do
                local to = tlist[i]
                if type(to) == "table" and to.isDecode then
                    local tidx = ((tonumber(to.y) or 1) - 1) * WORLD_W + (tonumber(to.x) or 1)
                    _asiaActiveDecodedSet[tidx] = true
                end
            end
            _asiaDecodeSeeded = true
        end

        local centerTid = (ty - 1) * WORLD_W + tx
        if tx == _asiaLastDecodeTx and ty == _asiaLastDecodeTy then
            local cTile = tlist[centerTid]
            if cTile and cTile.isDecode then
                return
            end
        end

        local keep = {}
        local tyMin = math.max(1, ty - 1)
        local tyMax = math.min(WORLD_H, ty + 1)
        local txMin = math.max(1, tx - 1)
        local txMax = math.min(WORLD_W, tx + 1)
        for ty2 = tyMin, tyMax do
            local rowOff = (ty2 - 1) * WORLD_W
            for tx2 = txMin, txMax do
                local tid = rowOff + tx2
                keep[tid] = true
                local tileObj = tlist[tid]
                if tileObj then
                    if not tileObj.isDecode then
                        selfObj:decode(tileObj)
                    end
                    _asiaActiveDecodedSet[tid] = true
                end
            end
        end

        for tid in pairs(_asiaActiveDecodedSet) do
            if not keep[tid] then
                local tileObj = tlist[tid]
                if tileObj and tileObj.isDecode then
                    tileObj.isDecode = nil
                    tileObj.biome = {}
                end
                _asiaActiveDecodedSet[tid] = nil
            end
        end

        _asiaLastDecodeTx = tx
        _asiaLastDecodeTy = ty
    end
end

local function wrapRandomBiomePosFn(orig)
    return function(selfObj, params)
        if type(params) ~= "table" or type(params.pos) ~= "table" or (params.pos.y or 0) <= 8.85 then
            return orig(selfObj, params)
        end
        if type(_G.main) ~= "table" or not _G.main.tile or type(_G.geometry2) ~= "table" then
            return orig(selfObj, params)
        end
        local pos = params.pos
        local rng = params.range or { 25, 50 }
        local tileSize = (_G.main.config and _G.main.config.map and _G.main.config.map:get("tileSize")) or 512
        local maxX = ((_G.main.config and _G.main.config.map and _G.main.config.map:get("mapWidth")) or WORLD_W) - 0.01
        local maxY = ((_G.main.config and _G.main.config.map and _G.main.config.map:get("mapHeight")) or WORLD_H) - 0.01
        local allowSet = nil
        local rawAllow = params.biomeList or params.needBiome
        if type(rawAllow) == "table" and #rawAllow > 0 then
            allowSet = {}
            for bi = 1, #rawAllow do
                allowSet[rawAllow[bi]] = true
            end
        end
        local result = nil
        for i = 1, 120 do
            local rx, ry = _G.geometry2.getCircleRandomXY(rng[1], rng[2])
            local x = math.min(math.max(pos.x + rx / tileSize, 0.01), maxX)
            local y = math.min(math.max(pos.y + ry / tileSize, 0.01), maxY)
            local tileId = _G.main.tile:getIdForXY(x, y)
            local tileObj = _G.main.tile:get(tileId)
            if tileObj and not tileObj.isDecode and type(selfObj.decode) == "function" then
                pcall(selfObj.decode, selfObj, tileObj)
            end
            local bid = (type(selfObj.getIdForXY) == "function") and selfObj:getIdForXY(x, y) or 0
            local okBiome = false
            if allowSet then
                okBiome = (allowSet[bid] == true) and (bid ~= 4)
            else
                okBiome = (type(bid) == "number" and bid ~= 4 and bid ~= 1)
            end
            local okArea = tileObj and ((not selfObj.checkBiomePosWithArea) or selfObj.checkBiomePosWithArea(tileObj, x, y))
            if okBiome and okArea then
                result = {
                    tileId = (tileObj and tileObj.id) or tileId,
                    biomeId = bid,
                    x = x,
                    y = y,
                    distance = _G.geometry2.getDistance(x, y, pos.x, pos.y),
                }
                break
            end
        end
        if not result then
            local fx = math.min(math.max(pos.x, 0.01), maxX)
            local fy = math.min(math.max(pos.y, 0.01), maxY)
            local ftid = _G.main.tile:getIdForXY(fx, fy)
            result = {
                tileId = ftid,
                biomeId = 0,
                x = fx,
                y = fy,
                distance = 0,
            }
        end
        return result
    end
end

ModAPI.onModule("lib.biome.biome_logic", function(bl)
    if type(bl) ~= "table" or bl._asia16x18BiomeWrapped then
        return bl
    end
    bl._asia16x18BiomeWrapped = true
    if type(bl.decodePos) == "function" then
        bl.decodePos = wrapDecodePosFn(bl.decodePos)
    end
    if type(bl.getRandomBiomePos) == "function" then
        bl.getRandomBiomePos = wrapRandomBiomePosFn(bl.getRandomBiomePos)
    end
    return bl
end)

ModAPI.wrapClassMethod("map_biome", "decodePos", function(orig, selfObj, pos)
    return wrapDecodePosFn(orig)(selfObj, pos)
end)

ModAPI.wrapClassMethod("map_biome", "getRandomBiomePos", function(orig, selfObj, params)
    return wrapRandomBiomePosFn(orig)(selfObj, params)
end)

-- ============================================================================
-- Hook 8: lib.map.map (Opt 3: zero-alloc +70 ms city pop-in stagger wrapper)
-- ============================================================================
local _asiaActiveOrigDelay = nil
local function _asiaCompressedPerformWithDelay(d, fn, iter)
    local orig = _asiaActiveOrigDelay
    if type(d) == "number" and d >= 70 then
        d = math.min(200, math.floor(d * 0.03))
    end
    return orig(d, fn, iter)
end

-- Hook 8c: guards for the private quad functions of lib.map.map.
-- A Lua error that escapes a Corona timer listener leaves the timer subsystem dead for the rest of the session
-- (frames keep rendering, every timer.performWithDelay stops: map streaming, autosave, quests, UI timers).
-- The private table is reached through the upvalues of the public map functions.
local _asiaQuadGuardLogged = 0
local function _asiaQuadGuardLog(fname, err)
    _asiaQuadGuardLogged = _asiaQuadGuardLogged + 1
    if _asiaQuadGuardLogged <= 5 and ModAPI and type(ModAPI.log) == "function" then
        pcall(ModAPI.log, "[asia_world_expansion] map quad guard swallowed " .. tostring(fname) .. ": " .. tostring(err))
    end
end

local function _asiaFindMapPriv(m)
    if type(m) ~= "table" or type(debug) ~= "table" or type(debug.getupvalue) ~= "function" then
        return nil
    end
    local names = { "updateTiles", "updateObjects", "update", "removeAll" }
    for ni = 1, #names do
        local fn = m[names[ni]]
        if type(fn) == "function" then
            for ui = 1, 16 do
                local okUp, upName, upVal = pcall(debug.getupvalue, fn, ui)
                if not okUp or upName == nil then
                    break
                end
                if type(upVal) == "table" and type(upVal.timerTable) == "table"
                   and type(upVal.updateQuadPart) == "function" and type(upVal.removeQuad) == "function" then
                    return upVal
                end
            end
        end
    end
    return nil
end

local function _asiaSanitizeQuadArgs(...)
    for ai = 1, select("#", ...) do
        local quad = select(ai, ...)
        if type(quad) == "table" and type(quad.partList) == "table" then
            for _, part in pairs(quad.partList) do
                if type(part) == "table" and part.textureObj ~= nil then
                    local tex = part.textureObj
                    local tt = type(tex)
                    if (tt ~= "table" and tt ~= "userdata") or type(tex.releaseSelf) ~= "function" then
                        part.textureObj = nil
                    end
                end
            end
        end
    end
end

local function _asiaInstallMapQuadGuards(m)
    local priv = _asiaFindMapPriv(m)
    if type(priv) ~= "table" or priv._asiaQuadGuarded then
        return priv ~= nil
    end
    priv._asiaQuadGuarded = true
    local guarded = {
        "createQuad", "createQuadPart", "createQuadPartPixel",
        "updateQuad", "updateQuadPart", "updateQuadPartPixel", "removeQuad",
    }
    for gi = 1, #guarded do
        local fname = guarded[gi]
        local orig = priv[fname]
        if type(orig) == "function" then
            local isRemove = (fname == "removeQuad")
            priv[fname] = function(...)
                if isRemove then
                    _asiaSanitizeQuadArgs(...)
                end
                local ok, r1, r2, r3 = pcall(orig, ...)
                if ok then
                    return r1, r2, r3
                end
                _asiaQuadGuardLog(fname, r1)
                return nil
            end
        end
    end
    return true
end

ModAPI.onModule("lib.map.map", function(m)
    if type(m) ~= "table" or m._asia16x18MapWrapped then
        return m
    end
    m._asia16x18MapWrapped = true
    pcall(_asiaInstallMapQuadGuards, m)
    if type(m.updateObjects) == "function" then
        local origUpdateObjects = m.updateObjects
        m.updateObjects = function(selfObj, ...)
            local tmr = _G.timer
            local origDelay = type(tmr) == "table" and tmr.performWithDelay or nil
            if type(origDelay) == "function" and origDelay ~= _asiaCompressedPerformWithDelay then
                local prevOrig = _asiaActiveOrigDelay
                _asiaActiveOrigDelay = origDelay
                tmr.performWithDelay = _asiaCompressedPerformWithDelay
                local ok, r1, r2, r3 = pcall(origUpdateObjects, selfObj, ...)
                tmr.performWithDelay = origDelay
                _asiaActiveOrigDelay = prevOrig
                if not ok then
                    error(r1)
                end
                return r1, r2, r3
            end
            return origUpdateObjects(selfObj, ...)
        end
    end
    return m
end)

-- ============================================================================
-- Hook 8b: Legacy smart_navigator <= 1.1.3 Southern Clamp Protection (y >= 8.98)
-- ============================================================================
local asiaPausedSmartNav = false
local asiaGuardedCacheEditFn = nil
local asiaGuardedCharMoveFn = nil

local function installLegacySmartNavGuard()
    local sn = _G.SmartNavigator
    if type(sn) ~= "table" or type(sn.worldToCell) ~= "function"
       or type(sn.setEnabled) ~= "function" or type(sn.isEnabled) ~= "function" then
        return false
    end
    local okCell, _, testGy = pcall(sn.worldToCell, 8.0, 12.0)
    if not (okCell and type(testGy) == "number" and testGy < 4608) then
        return false
    end
    local m = _G.main
    if type(m) ~= "table" then
        return false
    end

    local function syncSmartNavForCoords(destPos)
        local pPos = m.character and m.character.get and m.character:get("position")
        local tPos = destPos or (m.cache and m.cache.get and m.cache:get("targetPos"))
        local inSouth = (type(pPos) == "table" and (tonumber(pPos.y) or 0) >= 8.98)
                     or (type(tPos) == "table" and (tonumber(tPos.y) or 0) >= 8.98)
        if inSouth then
            local okEn, isEn = pcall(sn.isEnabled)
            if okEn and isEn then
                asiaPausedSmartNav = true
                pcall(sn.setEnabled, false)
            end
        elseif asiaPausedSmartNav then
            asiaPausedSmartNav = false
            pcall(sn.setEnabled, true)
        end
    end

    if type(m.cache) == "table" and type(m.cache.edit) == "function" and m.cache.edit ~= asiaGuardedCacheEditFn then
        local origCacheEdit = m.cache.edit
        asiaGuardedCacheEditFn = function(selfObj, key, val, ...)
            if key == "targetPos" then
                pcall(syncSmartNavForCoords, type(val) == "table" and val or nil)
            end
            return origCacheEdit(selfObj, key, val, ...)
        end
        m.cache.edit = asiaGuardedCacheEditFn
    end
    if type(m.character) == "table" and type(m.character.move) == "function" and m.character.move ~= asiaGuardedCharMoveFn then
        local origCharMove = m.character.move
        asiaGuardedCharMoveFn = function(selfObj, opts, ...)
            pcall(syncSmartNavForCoords, nil)
            return origCharMove(selfObj, opts, ...)
        end
        m.character.move = asiaGuardedCharMoveFn
    end
    pcall(syncSmartNavForCoords, nil)
    return true
end

local function scheduleLegacySmartNavGuard()
    if type(_G.timer) == "table" and type(_G.timer.performWithDelay) == "function" then
        _G.timer.performWithDelay(1, installLegacySmartNavGuard)
    else
        pcall(installLegacySmartNavGuard)
    end
end

ModAPI.onModule("lib.cache", function(cacheMod)
    scheduleLegacySmartNavGuard()
    return cacheMod
end)

ModAPI.onModule("lib.character", function(charMod)
    scheduleLegacySmartNavGuard()
    return charMod
end)

if ModAPI and type(ModAPI.events) == "table" and type(ModAPI.events.on) == "function" then
    pcall(ModAPI.events.on, "game:load:post", function()
        installLegacySmartNavGuard()
    end, { id = "asia_legacy_smartnav_guard_on_load" })
end

-- ============================================================================
-- Hook 9: v0.5.0 Regional Asian Items, Product Buy/Sell Catalogs & Specialist Recipes
-- ============================================================================
local function shallowCopyVal(v)
    if type(v) ~= "table" then
        return v
    end
    local out = {}
    for k, val in pairs(v) do
        out[k] = shallowCopyVal(val)
    end
    return out
end

do
    local itemModules = { "food", "drink", "medicine", "armor", "component" }
    for mi = 1, #itemModules do
        local modSuffix = itemModules[mi]
        ModAPI.onModule("lib.items.obj_list." .. modSuffix, function(il)
            if type(il) ~= "table" then
                return il
            end
            local seen = {}
            for i = 1, #il do
                if type(il[i]) == "table" and il[i].id then
                    seen[il[i].id] = true
                end
            end
            local cItems = CONTENT_DATA.items or {}
            for i = 1, #cItems do
                local it = cItems[i]
                if it.module == modSuffix and not seen[it.id] then
                    il[#il + 1] = shallowCopyVal(it.def)
                    seen[it.id] = true
                end
            end
            return il
        end)
    end
end

-- ============================================================================
-- Hook 9b: item_loot_list Registration & abundant_scavenging Global Exclusion
-- ============================================================================
local ASIA_REGIONAL_GUN_AND_AMMO_EXCLUDE = {
    "vn_k50m", "vn_sn9p", "vn_stv022", "vn_stv215", "vn_stv380", "vn_sbt12m7",
    "cn_qsz92", "cn_qcw05", "cn_type81", "cn_qbz95", "cn_qbz191", "cn_qbu88", "cn_qjb95",
    "ammo_58x42", "ammo_58x42_dbx95", "ammo_58x42_dbp191", "ammo_58x42_dvx12", "ammo_58x42_dvc12",
    "ammo_127x108", "ammo_127x108_bzt", "ammo_127x108_7n34",
    "asia_veh_super_cub", "asia_veh_bagac", "asia_veh_tuktuk", "asia_veh_volai_sampan", "asia_veh_bj212", "asia_veh_dongfeng_eq240",
    "vn_med_berberin", "vn_med_xuyen_tam_lien", "vn_med_ruou_thuoc", "vn_med_field_kit",
    "vn_rat_banh_chung", "vn_rat_luong_kho", "vn_rat_tra_da_chanh",
}

local function excludeAsiaItemsFromGlobalScavenging()
    local abs = _G.AbundantScavenging
    if type(abs) == "table" and type(abs.excludeModItem) == "function" then
        local itemIds = CONTENT_DATA.itemIds or {}
        for i = 1, #itemIds do
            pcall(abs.excludeModItem, itemIds[i])
        end
        for i = 1, #ASIA_REGIONAL_GUN_AND_AMMO_EXCLUDE do
            pcall(abs.excludeModItem, ASIA_REGIONAL_GUN_AND_AMMO_EXCLUDE[i])
        end
        return true
    end
    return false
end

excludeAsiaItemsFromGlobalScavenging()

ModAPI.onModule("lib.loot.obj_list.item_loot_list", function(ill)
    if type(ill) ~= "table" then
        return ill
    end
    local seen = {}
    for i = 1, #ill do
        if type(ill[i]) == "table" and ill[i].id then
            seen[ill[i].id] = true
        end
    end
    local cItems = CONTENT_DATA.items or {}
    for i = 1, #cItems do
        local it = cItems[i]
        if not seen[it.id] then
            ill[#ill + 1] = {
                id = it.id,
                quantity = 1,
            }
            seen[it.id] = true
        end
    end
    return ill
end)

ModAPI.onModule("lib.base_npc.obj_list.product_buy_list", function(pbl)
    if type(pbl) ~= "table" then
        return pbl
    end
    local seen = {}
    for i = 1, #pbl do
        if type(pbl[i]) == "table" and pbl[i].id then
            seen[pbl[i].id] = true
        end
    end
    local cItems = CONTENT_DATA.items or {}
    for i = 1, #cItems do
        local it = cItems[i]
        if not seen[it.id] then
            pbl[#pbl + 1] = {
                id = it.id,
                itemWorth = it.itemWorth or 100,
                quantity = it.buyQty or 20,
                reputationLevel = it.repLevel or 1,
                traderBuyMult = it.traderBuyMult or 1,
            }
            seen[it.id] = true
        end
    end
    return pbl
end)

ModAPI.onModule("lib.base_npc.obj_list.product_sell_list", function(psl)
    if type(psl) ~= "table" then
        return psl
    end
    local seen = {}
    for i = 1, #psl do
        if type(psl[i]) == "table" and psl[i].id then
            seen[psl[i].id] = true
        end
    end
    local cItems = CONTENT_DATA.items or {}
    for i = 1, #cItems do
        local it = cItems[i]
        if it.buyerSellMult and not seen[it.id] then
            psl[#psl + 1] = {
                id = it.id,
                itemWorth = it.itemWorth or 100,
                buyerSellMult = it.buyerSellMult,
            }
            seen[it.id] = true
        end
    end
    return psl
end)

ModAPI.onModule("lib.config.recipe_config", function(rc)
    if type(rc) ~= "table" or type(rc.categoryList) ~= "table" then
        return rc
    end
    local npcList = rc.categoryList.npc_base
    if type(npcList) ~= "table" then
        npcList = {}
        rc.categoryList.npc_base = npcList
    end
    local seen = {}
    for i = 1, #npcList do
        seen[npcList[i]] = true
    end
    local recs = CONTENT_DATA.workshopRecipes or {}
    for i = 1, #recs do
        local rid = recs[i].id
        if rid and not seen[rid] then
            npcList[#npcList + 1] = rid
            seen[rid] = true
        end
    end
    return rc
end)

ModAPI.onModule("lib.recipe.obj_list.recipe_list_npc", function(rln)
    if type(rln) ~= "table" then
        return rln
    end
    local seen = {}
    for i = 1, #rln do
        if type(rln[i]) == "table" and rln[i].id then
            seen[rln[i].id] = true
        end
    end
    local recs = CONTENT_DATA.workshopRecipes or {}
    for i = 1, #recs do
        local r = recs[i]
        if not seen[r.id] then
            rln[#rln + 1] = {
                id = r.id,
                craft = {
                    give = shallowCopyVal(r.give),
                    need = shallowCopyVal(r.need),
                    itemWorth = r.itemWorth or 80,
                    spendTime = r.spendTime or 25,
                    sound = r.sound or "craft",
                },
            }
            seen[r.id] = true
        end
    end
    return rln
end)

-- ============================================================================
-- Hook 10: Southern Biome Scavenging (y >= 9.0) & Regional Wildlife / Bandit Factions
-- ============================================================================
ModAPI.onModule("lib.biome.obj_list.search_biome_list", function(sbl)
    if type(sbl) ~= "table" then
        return sbl
    end
    local seen = {}
    for i = 1, #sbl do
        if type(sbl[i]) == "table" and sbl[i].textId then
            seen[sbl[i].textId] = true
        end
    end
    local bScenes = CONTENT_DATA.biomeScenes or {}
    for i = 1, #bScenes do
        local sc = bScenes[i]
        if not seen[sc.textId] then
            sbl[#sbl + 1] = {
                biomeId = sc.biomeId,
                energy = sc.energy or 4,
                loot = shallowCopyVal(sc.loot),
                mass = sc.mass or 10,
                spendTime = sc.spendTime or 15,
                textId = sc.textId,
                isAsiaSouth = true,
            }
            seen[sc.textId] = true
        end
    end
    return sbl
end)

local function wrapSearchBiomeCheckObj(orig)
    return function(selfObj, params, ...)
        local obj = nil
        if type(params) == "table" then
            obj = params.obj or params[1]
            if not obj and params.id and type(selfObj) == "table" and type(selfObj.get) == "function" then
                obj = selfObj:get(params.id)
            end
        end
        if type(obj) == "table" and obj.isAsiaSouth then
            local pos = _G.main and _G.main.character and _G.main.character.get and _G.main.character:get("position")
            if not (type(pos) == "table" and (pos.y or 0) >= 9.0) then
                return false
            end
        end
        return orig(selfObj, params, ...)
    end
end

local function asiaWildForageRate(wx, wy, biomeId)
    wy = tonumber(wy)
    if not wy or wy < 9.0 then
        return 1.0
    end
    wx = tonumber(wx) or 10.5
    biomeId = tonumber(biomeId) or 0
    local lon, lat = asiaInverseLonLat(wx, wy)
    local aSc = asiaProjectionAreaScale(wx, wy)
    local biomass = 1.0
    if ((wy < 10.65 and wx < 11.20) or lon < 101.5) and (biomeId == 0 or biomeId == 3 or biomeId == 7 or biomeId == 8 or biomeId == 9) then
        biomass = 0.58
    elseif lat < 26.0 and (biomeId == 5 or biomeId == 6) then
        biomass = 1.14
    elseif lat < 26.0 and biomeId == 3 then
        biomass = 1.05
    end
    return math.min(1.12, math.max(0.48, biomass / aSc))
end

_G.__ASIA_WILD_FORAGE_RATE = asiaWildForageRate

local _asiaInRandomSceneRoll = false
local function wrapSearchBiomeRandomScene(orig)
    return function(selfObj, params, ...)
        if _asiaInRandomSceneRoll then
            return orig(selfObj, params, ...)
        end
        local pos = _G.main and _G.main.character and _G.main.character.get and _G.main.character:get("position")
        local py = (type(pos) == "table") and tonumber(pos.y) or 0
        local px = (type(pos) == "table") and tonumber(pos.x) or 10.5
        if py < 9.0 then
            return orig(selfObj, params, ...)
        end
        local bId = 0
        if type(params) == "table" and params.biome ~= nil then
            bId = tonumber(type(params.biome) == "table" and params.biome.id or params.biome) or 0
        elseif _G.main and _G.main.cache and type(_G.main.cache.get) == "function" then
            local okB, bObj = pcall(_G.main.cache.get, _G.main.cache, "biome")
            if okB and type(bObj) == "table" then
                bId = tonumber(bObj.id) or 0
            end
        end
        local rate = asiaWildForageRate(px, py, bId)
        if math.abs(rate - 1.0) <= 0.02 or type(selfObj) ~= "table" or type(selfObj.getList) ~= "function" or type(selfObj.get) ~= "function" then
            return orig(selfObj, params, ...)
        end
        local listArgs = (type(params) == "table") and { biome = params.biome, level = params.level, zoneLevel = params.zoneLevel } or {}
        local okL, ids = pcall(selfObj.getList, selfObj, listArgs)
        if not okL or type(ids) ~= "table" or #ids == 0 then
            return orig(selfObj, params, ...)
        end
        local L, N = 0, 0
        local nothingObjs = {}
        for i = 1, #ids do
            local okO, sc = pcall(selfObj.get, selfObj, ids[i])
            if okO and type(sc) == "table" then
                local m = tonumber(sc.mass) or 1
                if sc.isNothing then
                    N = N + m
                    nothingObjs[#nothingObjs + 1] = { obj = sc, origMass = m }
                else
                    L = L + m
                end
            end
        end
        if L <= 0 or N <= 0 or #nothingObjs == 0 then
            return orig(selfObj, params, ...)
        end
        local targetN = math.max(1, math.floor((N + L * (1.0 - rate)) / rate + 0.5))
        for i = 1, #nothingObjs do
            local rec = nothingObjs[i]
            rec.obj.mass = math.max(1, math.floor(rec.origMass * (targetN / N) + 0.5))
        end
        _asiaInRandomSceneRoll = true
        local okR, r1, r2, r3 = pcall(orig, selfObj, params, ...)
        _asiaInRandomSceneRoll = false
        for i = 1, #nothingObjs do
            local rec = nothingObjs[i]
            rec.obj.mass = rec.origMass
        end
        if not okR then
            error(r1)
        end
        return r1, r2, r3
    end
end

local function installSearchBiomeSouthGate()
    local sb = _G.main and _G.main.searchBiome
    if type(sb) == "table" then
        if not sb._asiaSouthSearchWrapped and type(sb.checkObjList) == "function" then
            sb._asiaSouthSearchWrapped = true
            sb.checkObjList = wrapSearchBiomeCheckObj(sb.checkObjList)
        end
        if not sb._asiaRandomSceneWrapped and type(sb.getRandomSceneObj) == "function" then
            sb._asiaRandomSceneWrapped = true
            sb.getRandomSceneObj = wrapSearchBiomeRandomScene(sb.getRandomSceneObj)
        end
    end
end

ModAPI.onModule("lib.biome.search_biome_logic", function(sbl)
    installSearchBiomeSouthGate()
    if type(sbl) == "table" then
        if not sbl._asiaSouthSearchWrapped and type(sbl.checkObjList) == "function" then
            sbl._asiaSouthSearchWrapped = true
            sbl.checkObjList = wrapSearchBiomeCheckObj(sbl.checkObjList)
        end
        if not sbl._asiaRandomSceneWrapped and type(sbl.getRandomSceneObj) == "function" then
            sbl._asiaRandomSceneWrapped = true
            sbl.getRandomSceneObj = wrapSearchBiomeRandomScene(sbl.getRandomSceneObj)
        end
    end
    return sbl
end)

ModAPI.wrapClassMethod("biome_scene", "checkObjList", function(orig, selfObj, params, ...)
    return wrapSearchBiomeCheckObj(orig)(selfObj, params, ...)
end)

ModAPI.wrapClassMethod("biome_scene", "getRandomSceneObj", function(orig, selfObj, params, ...)
    return wrapSearchBiomeRandomScene(orig)(selfObj, params, ...)
end)

ModAPI.onModule("lib.battle.obj_list.enemy_template_list", function(etl)
    if type(etl) ~= "table" then
        return etl
    end
    local seen = {}
    for i = 1, #etl do
        if type(etl[i]) == "table" and etl[i].id then
            seen[etl[i].id] = true
        end
    end
    local cEnemies = CONTENT_DATA.enemies or {}
    for i = 1, #cEnemies do
        local en = cEnemies[i]
        if not seen[en.id] then
            local tpl = {
                id = en.id,
                groupId = en.groupId,
                iconFile = en.iconFile,
                biomeList = shallowCopyVal(en.biomeList),
                name = "<strings.enemies." .. en.id .. ">",
                sortPos = 55 + i,
                tagList = shallowCopyVal(en.tagList),
                winAdId = "battle_city1",
            }
            if en.meetSound then
                tpl.meetSound = en.meetSound
            end
            etl[#etl + 1] = tpl
            seen[en.id] = true
        end
    end
    return etl
end)

ModAPI.onModule("lib.config.enemy_config", function(ec)
    if type(ec) ~= "table" or type(ec.enemyLevelList) ~= "table" then
        return ec
    end
    local cEnemies = CONTENT_DATA.enemies or {}
    for ti = 1, #ec.enemyLevelList do
        local tier = ec.enemyLevelList[ti]
        if type(tier) == "table" and type(tier.groupTable) == "table" then
            local uLim = math.max(2, math.min(tier.unitLimit or 4, 4))
            for ei = 1, #cEnemies do
                local en = cEnemies[ei]
                local uList = {}
                for ui = 1, #(en.unitList or {}) do
                    local pair = en.unitList[ui]
                    uList[ui] = { pair[1], math.max(1, math.min(pair[2] or 2, uLim)) }
                end
                if not tier.groupTable[en.groupKey] then
                    tier.groupTable[en.groupKey] = {
                        template = en.id,
                        mass = en.mass or 12,
                        quantity = en.quantity or 12,
                        unitList = uList,
                        loot = shallowCopyVal(en.loot),
                        isAsiaSouth = true,
                        minY = en.minY or 9.0,
                        maxY = en.maxY or 19.0,
                    }
                end
                if en.huntKey and not tier.groupTable[en.huntKey] then
                    tier.groupTable[en.huntKey] = {
                        template = en.id,
                        isHunt = true,
                        mass = en.mass or 12,
                        quantity = en.quantity or 12,
                        unitList = shallowCopyVal(uList),
                        loot = shallowCopyVal(en.loot),
                        isAsiaSouth = true,
                        minY = en.minY or 9.0,
                        maxY = en.maxY or 19.0,
                    }
                end
            end
        end
    end
    return ec
end)

local function wrapEnemyCheckAlarm(orig)
    return function(selfObj, params, ...)
        local obj = type(params) == "table" and params.obj or nil
        if type(obj) == "table" and obj.isAsiaSouth then
            local pos = _G.main and _G.main.character and _G.main.character.get and _G.main.character:get("position")
            local py = (type(pos) == "table" and pos.y) or 0
            local minY = obj.minY or 9.0
            local maxY = obj.maxY or 19.0
            if py < minY or py >= maxY then
                return false
            end
        end
        return orig(selfObj, params, ...)
    end
end

local function installEnemySouthGate()
    local en = _G.main and _G.main.battle and _G.main.battle.enemy
    if type(en) == "table" and not en._asiaSouthEnemyWrapped and type(en.checkAlarmObjList) == "function" then
        en._asiaSouthEnemyWrapped = true
        en.checkAlarmObjList = wrapEnemyCheckAlarm(en.checkAlarmObjList)
    end
end

ModAPI.onModule("lib.battle.enemy_logic", function(el)
    installEnemySouthGate()
    if type(el) ~= "table" or el._asiaSouthEnemyWrapped then
        return el
    end
    el._asiaSouthEnemyWrapped = true
    if type(el.checkAlarmObjList) == "function" then
        el.checkAlarmObjList = wrapEnemyCheckAlarm(el.checkAlarmObjList)
    end
    return el
end)

ModAPI.wrapClassMethod("enemy", "checkAlarmObjList", function(orig, selfObj, params, ...)
    return wrapEnemyCheckAlarm(orig)(selfObj, params, ...)
end)

-- ============================================================================
-- Hook 11: Multi-Stop Trans-Asian Expedition Questline (`asia_expedition`)
-- ============================================================================
ModAPI.onModule("lib.language_strings.language_quest_list", function(lql)
    if type(lql) ~= "table" then
        return lql
    end
    local eq = CONTENT_DATA.expeditionQuest
    if type(eq) == "table" and eq.id then
        local useVi = isViLang()
        local qEntry = { name = useVi and eq.name_vi or eq.name_en }
        for si = 1, #(eq.steps or {}) do
            local st = eq.steps[si]
            local sKey = tostring(st.step)
            local sTxt = useVi and st.vi_text or st.en_text
            qEntry[st.step] = sTxt
            qEntry[sKey] = sTxt
            if st.en_hint or st.vi_hint then
                qEntry["hint" .. sKey] = useVi and st.vi_hint or st.en_hint
            end
        end
        lql[eq.id] = qEntry
    end
    return lql
end)

ModAPI.onModule("lib.quest.obj_list.quest_list", function(ql)
    if type(ql) ~= "table" then
        return ql
    end
    local eq = CONTENT_DATA.expeditionQuest
    if type(eq) ~= "table" or not eq.id then
        return ql
    end
    for i = 1, #ql do
        if type(ql[i]) == "table" and ql[i].id == eq.id then
            return ql
        end
    end
    local stepList = {}
    for si = 1, #(eq.steps or {}) do
        local st = eq.steps[si]
        local sKey = tostring(st.step)
        local row = {
            textId = st.step,
        }
        if st.placeId then
            row.placeId = st.placeId
        end
        if st.en_hint or st.vi_hint then
            row.hint = "<strings.quests." .. eq.id .. ".hint" .. sKey .. ">"
        end
        if st.exp then
            row.exp = st.exp
        end
        if st.give then
            row.give = shallowCopyVal(st.give)
        end
        if st.isComplete then
            row.isComplete = true
        end
        stepList[st.step] = row
    end
    ql[#ql + 1] = {
        id = eq.id,
        checkToStart = true,
        isNotice = true,
        notCancelQuest = true,
        isFailAfterDeath = false,
        flagIcon = eq.flagIcon or "map_event_icon3",
        stepList = stepList,
    }
    return ql
end)

-- ============================================================================
-- Hook 12: Regional Asian Ruined-City Building Scavenging Pools (y >= 9.0 Only)
-- ============================================================================
local activeAsiaLootCtx = nil

local function resolveAreaWorldXY(area)
    if type(area) == "table" then
        local ax, ay = tonumber(area.x), tonumber(area.y)
        if ax and ay then
            return ax, ay
        end
        if area.parentId and type(_G.main) == "table" and type(_G.main.location) == "table" and type(_G.main.location.get) == "function" then
            local okP, parent = pcall(_G.main.location.get, _G.main.location, area.parentId)
            if okP and type(parent) == "table" then
                local px, py = tonumber(parent.x), tonumber(parent.y)
                if px and py then
                    return px, py
                end
            end
        end
    end
    if type(_G.main) == "table" and type(_G.main.character) == "table" and type(_G.main.character.get) == "function" then
        local okPos, pos = pcall(_G.main.character.get, _G.main.character, "position")
        if okPos and type(pos) == "table" then
            return tonumber(pos.x), tonumber(pos.y)
        end
    end
    return nil, nil
end

local function resolveAsiaLootRegion(wx, wy)
    if type(wy) ~= "number" or wy < 9.0 then
        return nil
    end
    wx = tonumber(wx) or 10.5
    if wy < 10.65 and wx < 11.20 then
        return "mn"
    end
    if wy < 13.45 or (wy < 14.35 and wx >= 10.95) then
        return "cn"
    end
    if wx >= 10.15 then
        return "vn"
    end
    return "sea"
end

local _ASIA_ARCHETYPE_CACHE = {}
local function classifyAsiaBuildingArchetype(lootId)
    if type(lootId) ~= "string" or lootId == "" then
        return nil
    end
    local cached = _ASIA_ARCHETYPE_CACHE[lootId]
    if cached ~= nil then
        return cached or nil
    end
    local res = "residential"
    if lootId == "road_auto" or lootId == "crater" or string.find(lootId, "crater_", 1, true)
       or lootId == "base_insect" or lootId == "base_bee" or lootId == "base_ant" then
        res = false
    elseif string.find(lootId, "cafe", 1, true) or string.find(lootId, "cantina", 1, true)
       or string.find(lootId, "restaurant", 1, true) or string.find(lootId, "gastronome", 1, true) then
        res = "food_service"
    elseif string.find(lootId, "pharmacy", 1, true) or string.find(lootId, "clinic", 1, true)
       or string.find(lootId, "hospital", 1, true) or string.find(lootId, "biolab", 1, true)
       or string.find(lootId, "institute", 1, true) then
        res = "medical"
    elseif string.find(lootId, "militarybase", 1, true) or string.find(lootId, "bunker", 1, true)
       or string.find(lootId, "bomb_shelter", 1, true) or string.find(lootId, "militia", 1, true)
       or string.find(lootId, "hunter_shop", 1, true) or string.find(lootId, "bandit", 1, true)
       or string.find(lootId, "marauder", 1, true) or string.find(lootId, "mad_man", 1, true)
       or lootId == "city_camp" or lootId == "ch_bootcamp" or lootId == "ch_cache" then
        res = "military_police"
    elseif string.find(lootId, "atelier", 1, true) or string.find(lootId, "administration", 1, true)
       or string.find(lootId, "post_office", 1, true) or string.find(lootId, "bank", 1, true) then
        res = "atelier_civic"
    elseif string.find(lootId, "construction", 1, true) or string.find(lootId, "workplace", 1, true)
       or string.find(lootId, "factory", 1, true) or string.find(lootId, "zavod", 1, true)
       or string.find(lootId, "garage", 1, true) or string.find(lootId, "auto_workshop", 1, true)
       or string.find(lootId, "azs", 1, true) or string.find(lootId, "fire_station", 1, true) then
        res = "industrial"
    end
    _ASIA_ARCHETYPE_CACHE[lootId] = res
    return res or nil
end
_G.__ASIA_CLASSIFY_BUILDING_ARCHETYPE = classifyAsiaBuildingArchetype

local function cloneAsiaBuildingSlot(slotSpec, boostRare, lootScale)
    local sc = tonumber(lootScale) or 1.0
    local out = {}
    for i = 1, #slotSpec do
        local d = slotSpec[i]
        if type(d) == "table" and d.id then
            local allow = true
            if d.reqHardcore then
                local rch = _G.RealisticCalibersHardcore
                allow = (type(rch) == "table") and (type(rch.isAmmoActive) ~= "function" or rch.isAmmoActive(d.id))
            end
            if allow then
                local q1 = (type(d.quantity) == "table" and tonumber(d.quantity[1])) or 1
                local q2 = (type(d.quantity) == "table" and tonumber(d.quantity[2])) or q1
                local nq1 = math.max(1, math.floor(q1 * sc + 0.5))
                local nq2 = math.max(nq1, math.floor(q2 * sc + 0.5))
                local nch = math.min(0.95, math.max(0.04, (tonumber(d.chance) or 0.45) * (0.72 + 0.28 * sc)))
                local row = {
                    id = d.id,
                    quantity = { nq1, nq2 },
                    chance = nch,
                }
                if boostRare then
                    row.rare = 2
                end
                out[#out + 1] = row
            end
        end
    end
    return out
end

local function wrapLootMinilocGetSlotList(orig)
    return function(lootObj, params, ...)
        local slots = orig(lootObj, params, ...)
        if not activeAsiaLootCtx or type(slots) ~= "table" or #slots < 2 then
            return slots
        end
        local arch = classifyAsiaBuildingArchetype(type(lootObj) == "table" and lootObj.id or nil)
        local regPools = arch and CONTENT_DATA.buildingLootPools and CONTENT_DATA.buildingLootPools[activeAsiaLootCtx.region]
        local extraSlots = regPools and regPools[arch]
        if type(extraSlots) ~= "table" or #extraSlots == 0 then
            return slots
        end
        local out = {}
        for i = 1, #slots do
            out[i] = slots[i]
        end
        local lootScale = activeAsiaLootCtx.lootScale or 1.0
        local hasScrollUi = (type(_G.GeigerLootUI) == "table" or type(_G.DayRLootUI) == "table" or type(_G.AbundantScavenging) == "table")
        for si = 1, #extraSlots do
            local clonedSlot = cloneAsiaBuildingSlot(extraSlots[si], false, lootScale)
            if #clonedSlot > 0 then
                if hasScrollUi or #out < 8 then
                    out[#out + 1] = clonedSlot
                else
                    local targetIdx = #out - (si - 1)
                    if targetIdx >= 1 and type(out[targetIdx]) == "table" then
                        local merged = cloneAsiaBuildingSlot(extraSlots[si], true, lootScale)
                        for oi = 1, #out[targetIdx] do
                            merged[#merged + 1] = out[targetIdx][oi]
                        end
                        out[targetIdx] = merged
                    end
                end
            end
        end
        return out
    end
end

local function wrapLootMinilocGetWorth(orig)
    return function(lootObj, params, ...)
        local baseW = orig(lootObj, params, ...)
        if activeAsiaLootCtx and type(baseW) == "number" then
            local archBonus = classifyAsiaBuildingArchetype(type(lootObj) == "table" and lootObj.id or nil) and 120 or 0
            local sc = activeAsiaLootCtx.lootScale or 1.0
            return math.max(35, math.floor((baseW + archBonus) * sc + 0.5))
        end
        return baseW
    end
end

local _ASIA_FIXED_QTY_CACHE = {}
local function isAsiaFixedQuantityItem(itemId, itemInfo)
    if type(itemInfo) == "table" and itemInfo.notQuantityMult then
        return true
    end
    if not itemId then
        return false
    end
    local cached = _ASIA_FIXED_QTY_CACHE[itemId]
    if cached ~= nil then
        return cached
    end
    local isFixed = false
    local lootItemTbl = _G.main and _G.main.loot and _G.main.loot.item
    if type(lootItemTbl) == "table" and type(lootItemTbl.get) == "function" then
        local okLi, li = pcall(lootItemTbl.get, lootItemTbl, itemId)
        if okLi and type(li) == "table" and li.notQuantityMult then
            isFixed = true
        end
    end
    local il = _G.main and _G.main.itemlist
    if not isFixed and type(il) == "table" and type(il.get) == "function" then
        local okIt, it = pcall(il.get, il, itemId)
        local tags = okIt and type(it) == "table" and it.tagTable or nil
        if type(tags) == "table" then
            if tags.weapon or tags.firearm_tag or tags.durability or tags.category_weapon or tags.category_equipment or tags.category_armor or tags.category_transport or tags.category_quest then
                isFixed = true
            end
        end
    end
    if type(il) == "table" and type(lootItemTbl) == "table" then
        _ASIA_FIXED_QTY_CACHE[itemId] = isFixed
    end
    return isFixed
end

local _asiaInQtyScale = false
local function wrapLootMinilocGetItemQuantity(orig)
    return function(lootObj, params, ...)
        local q = orig(lootObj, params, ...)
        if _asiaInQtyScale or not activeAsiaLootCtx then
            return q
        end
        local sc = tonumber(activeAsiaLootCtx.lootScale) or 1.0
        if math.abs(sc - 1.0) <= 0.02 then
            return q
        end
        local itemId = type(params) == "table" and params.itemId or nil
        local itemInfo = type(params) == "table" and params.itemInfo or nil
        if isAsiaFixedQuantityItem(itemId, itemInfo) then
            return q
        end
        if type(q) == "table" then
            local n1 = tonumber(q[1])
            local n2 = tonumber(q[2])
            if n1 and n2 then
                local s1 = math.max(1, math.floor(n1 * sc + 0.5))
                local s2 = math.max(s1, math.floor(n2 * sc + 0.5))
                return { s1, s2 }
            end
        elseif type(q) == "number" then
            return math.max(1, math.floor(q * sc + 0.5))
        end
        return q
    end
end

local function wrapLootLogicGetMinilocLoot(orig)
    return function(selfObj, area, ...)
        local wx, wy = resolveAreaWorldXY(area)
        local cityId = nil
        if type(area) == "table" then
            cityId = area.parentId
            if type(cityId) ~= "string" or cityId == "" then
                local aid = tostring(area.id or "")
                cityId = string.match(aid, "^(.-)_miniloc_%d+$") or aid
            end
        end
        local cityScale = cityId and ASIA_CITY_LOOT_SCALE[cityId] or nil
        local reg = resolveAsiaLootRegion(wx, wy)
        if not reg and cityScale ~= nil and tonumber(wx) and tonumber(wx) >= 7.0 then
            reg = "mn"
        end
        if reg then
            local sc = cityScale or math.max(0.72, math.min(1.05, 1.0 / asiaProjectionAreaScale(wx, wy)))
            activeAsiaLootCtx = { wx = wx, wy = wy, region = reg, cityId = cityId, lootScale = sc }
        else
            activeAsiaLootCtx = nil
        end
        local ok, r1, r2, r3, r4 = pcall(orig, selfObj, area, ...)
        activeAsiaLootCtx = nil
        if not ok then
            error(r1)
        end
        return r1, r2, r3, r4
    end
end

local function installAsiaBuildingLootHooks()
    local m = _G.main
    if type(m) == "table" and type(m.loot) == "table" then
        if type(m.loot.getMinilocLoot) == "function" and not m.loot._asiaBuildingLootWrapped then
            m.loot._asiaBuildingLootWrapped = true
            m.loot.getMinilocLoot = wrapLootLogicGetMinilocLoot(m.loot.getMinilocLoot)
        end
        if type(m.loot.miniloc) == "table" then
            if not m.loot.miniloc._asiaMinilocSlotWrapped then
                m.loot.miniloc._asiaMinilocSlotWrapped = true
                if type(m.loot.miniloc.getSlotList) == "function" then
                    m.loot.miniloc.getSlotList = wrapLootMinilocGetSlotList(m.loot.miniloc.getSlotList)
                end
                if type(m.loot.miniloc.getWorth) == "function" then
                    m.loot.miniloc.getWorth = wrapLootMinilocGetWorth(m.loot.miniloc.getWorth)
                end
            end
            if not m.loot.miniloc._asiaMinilocQtyWrapped and type(m.loot.miniloc.getItemQuantity) == "function" then
                m.loot.miniloc._asiaMinilocQtyWrapped = true
                m.loot.miniloc.getItemQuantity = wrapLootMinilocGetItemQuantity(m.loot.miniloc.getItemQuantity)
            end
        end
    end
end

ModAPI.onModule("lib.loot.loot_logic", function(ll)
    excludeAsiaItemsFromGlobalScavenging()
    if type(ll) == "table" and type(ll.getMinilocLoot) == "function" and not ll._asiaBuildingLootWrapped then
        ll._asiaBuildingLootWrapped = true
        ll.getMinilocLoot = wrapLootLogicGetMinilocLoot(ll.getMinilocLoot)
    end
    return ll
end)

ModAPI.onModule("lib.loot.method.loot_miniloc_method", function(lm)
    if type(lm) == "table" then
        if not lm._asiaMinilocSlotWrapped then
            lm._asiaMinilocSlotWrapped = true
            if type(lm.getSlotList) == "function" then
                lm.getSlotList = wrapLootMinilocGetSlotList(lm.getSlotList)
            end
            if type(lm.getWorth) == "function" then
                lm.getWorth = wrapLootMinilocGetWorth(lm.getWorth)
            end
        end
        if not lm._asiaMinilocQtyWrapped and type(lm.getItemQuantity) == "function" then
            lm._asiaMinilocQtyWrapped = true
            lm.getItemQuantity = wrapLootMinilocGetItemQuantity(lm.getItemQuantity)
        end
    end
    return lm
end)

if type(ModAPI.wrapMethod) == "function" then
    ModAPI.wrapMethod("lib.loot.loot_logic", "initAll", function(orig, selfObj, ...)
        excludeAsiaItemsFromGlobalScavenging()
        return orig(selfObj, ...)
    end)
    ModAPI.wrapMethod("lib.loot.loot_logic", "getMinilocLoot", function(orig, selfObj, area, ...)
        return wrapLootLogicGetMinilocLoot(orig)(selfObj, area, ...)
    end)
end

ModAPI.wrapClassMethod("loot_miniloc", "getSlotList", function(orig, selfObj, params, ...)
    return wrapLootMinilocGetSlotList(orig)(selfObj, params, ...)
end)

ModAPI.wrapClassMethod("loot_miniloc", "getWorth", function(orig, selfObj, params, ...)
    return wrapLootMinilocGetWorth(orig)(selfObj, params, ...)
end)

ModAPI.wrapClassMethod("loot_miniloc", "getItemQuantity", function(orig, selfObj, params, ...)
    return wrapLootMinilocGetItemQuantity(orig)(selfObj, params, ...)
end)

-- ============================================================================
-- Hook 13: 17 Unique 1-of-1 Asian Landmarks (Moscow Red Square Parity)
-- ============================================================================
ModAPI.onModule("lib.loot.obj_list.miniloc_loot_list", function(mll)
    if type(mll) ~= "table" then
        return mll
    end
    local seen = {}
    for i = 1, #mll do
        if type(mll[i]) == "table" and mll[i].id then
            seen[mll[i].id] = true
        end
    end
    local lts = LANDMARK_DATA.lootTables or {}
    for i = 1, #lts do
        local lt = lts[i]
        if type(lt) == "table" and lt.id and not seen[lt.id] then
            mll[#mll + 1] = shallowCopyVal(lt)
            seen[lt.id] = true
        end
    end
    return mll
end)

if type(_G.main) == "table" and tostring(_G.main) == "<main>" then
    local cfgProxy = _G.main.config
    local mapProxy = cfgProxy.map
    if type(cfgProxy) == "table" and type(mapProxy) == "table" then
        rawset(mapProxy, "get", function(_, k)
            if k == "minilocHeight" then return 0.009 end
            return 1
        end)
        rawset(cfgProxy, "map", mapProxy)
        rawset(_G.main, "config", cfgProxy)
    end
end

ModAPI.onModule("lib.miniloc.obj_list.miniloc_template_list", function(mtl)
    if type(mtl) ~= "table" then
        return mtl
    end
    local seen = {}
    local mh = 0.009
    for i = 1, #mtl do
        local e = mtl[i]
        if type(e) == "table" and e.id then
            seen[e.id] = true
            if e.id == "redsquare" and type(e.imageSize) == "number" and e.imageSize > 0 then
                mh = e.imageSize / 2.65
            end
        end
    end
    local lms = LANDMARK_DATA.landmarks or {}
    for i = 1, #lms do
        local lm = lms[i]
        if not seen[lm.tplId] then
            local pTbl = {}
            for pi, pSpec in pairs(lm.partTable or {}) do
                pTbl[pi] = shallowCopyVal(pSpec)
                pTbl[pi].notFlip = true
            end
            local imgSize = mh * ((lm.gridType == 9) and 2.65 or 1.75)
            local tpl = {
                id = lm.tplId,
                nameId = lm.nameId,
                isSingleLoot = true,
                notFlip = true,
                imageId = lm.tplId,
                imageSize = imgSize,
                type = lm.gridType,
                partTable = pTbl,
            }
            if lm.gridType == 9 then
                tpl.imageY = 0.0002
            end
            mtl[#mtl + 1] = tpl
            seen[lm.tplId] = true
        end
    end
    return mtl
end)

ModAPI.onModule("lib.miniloc.obj_list.miniloc_list", function(ml)
    if type(ml) ~= "table" then
        return ml
    end
    local seen = {}
    for i = 1, #ml do
        if type(ml[i]) == "table" and ml[i].id then
            seen[ml[i].id] = true
        end
    end
    local lms = LANDMARK_DATA.landmarks or {}
    for i = 1, #lms do
        local lm = lms[i]
        if not seen[lm.minilocId] then
            ml[#ml + 1] = {
                id = lm.minilocId,
                template = lm.tplId,
                notFlip = true,
                addTags = { "quest_tag" },
            }
            seen[lm.minilocId] = true
        end
    end
    return ml
end)

local function wrapMinilocMasterGetMinilocList(orig)
    return function(selfObj, params, ...)
        local list = orig(selfObj, params, ...)
        local city = type(params) == "table" and params.city or nil
        local cityId = type(city) == "table" and city.id or nil
        local lmId = cityId and LANDMARK_DATA.cityToLandmarkId and LANDMARK_DATA.cityToLandmarkId[cityId] or nil
        if lmId and type(list) == "table" and type(selfObj) == "table" and type(selfObj.get) == "function" then
            local already = false
            for i = 1, #list do
                if type(list[i]) == "table" and list[i].id == lmId then
                    already = true
                    break
                end
            end
            if not already then
                local okLm, lmObj = pcall(selfObj.get, selfObj, lmId)
                if okLm and type(lmObj) == "table" then
                    if #list > 4 then
                        for ri = #list, 1, -1 do
                            local row = list[ri]
                            local szT = type(row) == "table" and type(row.obj) == "table" and row.obj.sizeType or 1
                            if szT == 1 then
                                table.remove(list, ri)
                                break
                            end
                        end
                    end
                    table.insert(list, 1, { id = lmObj.id, obj = lmObj })
                end
            end
        end
        return list
    end
end

local function installAsiaLandmarkHooks()
    local m = _G.main
    if type(m) == "table" and type(m.miniloc) == "table" and type(m.miniloc.getMinilocList) == "function" and not m.miniloc._asiaLandmarksWrapped then
        m.miniloc._asiaLandmarksWrapped = true
        m.miniloc.getMinilocList = wrapMinilocMasterGetMinilocList(m.miniloc.getMinilocList)
    end
end

ModAPI.onModule("lib.miniloc.miniloc_master", function(mm)
    installAsiaLandmarkHooks()
    if type(mm) == "table" and type(mm.getMinilocList) == "function" and not mm._asiaLandmarksWrapped then
        mm._asiaLandmarksWrapped = true
        mm.getMinilocList = wrapMinilocMasterGetMinilocList(mm.getMinilocList)
    end
    return mm
end)

if type(ModAPI.wrapMethod) == "function" then
    ModAPI.wrapMethod("lib.miniloc.miniloc_master", "getMinilocList", function(orig, selfObj, params, ...)
        return wrapMinilocMasterGetMinilocList(orig)(selfObj, params, ...)
    end)
end

ModAPI.wrapClassMethod("miniloc", "getMinilocList", function(orig, selfObj, params, ...)
    return wrapMinilocMasterGetMinilocList(orig)(selfObj, params, ...)
end)

-- ============================================================================
-- Hook 13b: Megacity Urban Group Brackets (size 21..34 across cityTypeId 1..3)
-- ============================================================================
ModAPI.onModule("lib.config.miniloc_config", function(mcfg)
    if type(mcfg) ~= "table" or type(mcfg.cityList) ~= "table" then
        return mcfg
    end
    local hasExpanded = {}
    local base1320 = {}
    for i = 1, #mcfg.cityList do
        local row = mcfg.cityList[i]
        if type(row) == "table" and type(row.size) == "table" and type(row.cityTypeId) == "number" then
            local ct = row.cityTypeId
            if (tonumber(row.size[2]) or 0) > 20 then
                hasExpanded[ct] = true
            elseif (tonumber(row.size[1]) or 0) <= 20 and (tonumber(row.size[2]) or 0) == 20 then
                base1320[ct] = row
            end
        end
    end

    local singletonNames = {
        administration = true,
        city_camp = true,
        bandit_base2 = true,
        bandit_base3 = true,
    }
    local anchor3Names = {
        hospital = true,
        zavod = true,
        militarybase = true,
        shop = true,
        restaurant = true,
        gastronome = true,
        garage_auto_workshop = true,
        pharmacy = true,
    }

    local function cloneScaledGroups(srcGroups, scaleMult, isTier32)
        local out = {}
        for gi = 1, #(srcGroups or {}) do
            local pair = srcGroups[gi]
            if type(pair) == "table" and type(pair[1]) == "string" then
                local gname = pair[1]
                local cnt = tonumber(pair[2]) or 1
                local newCnt = cnt
                if singletonNames[gname] then
                    if isTier32 and (gname == "administration" or gname == "city_camp") then
                        newCnt = 2
                    else
                        newCnt = 1
                    end
                else
                    newCnt = math.max(2, math.floor(cnt * scaleMult + 0.5))
                    if isTier32 and anchor3Names[gname] and newCnt < 3 then
                        newCnt = 3
                    end
                end
                out[#out + 1] = { gname, newCnt }
            end
        end
        return out
    end

    for ct = 1, 3 do
        local src = base1320[ct]
        if type(src) == "table" and not hasExpanded[ct] then
            mcfg.cityList[#mcfg.cityList + 1] = {
                cityTypeId = ct,
                size = { 21, 26 },
                groupList = cloneScaledGroups(src.groupList, 1.5, false),
                typeTable = {},
            }
            mcfg.cityList[#mcfg.cityList + 1] = {
                cityTypeId = ct,
                size = { 27, 34 },
                groupList = cloneScaledGroups(src.groupList, 2.2, true),
                typeTable = {},
            }
        end
    end
    return mcfg
end)

-- ============================================================================
-- Hook 14: v1.4.0 Overworld Bridges, Special Buildings, Bandit Forts & 24 World Encounters
-- ============================================================================
ModAPI.onModule("lib.location.obj_list.location_list", function(ll)
    if type(ll) ~= "table" then
        return ll
    end
    local seen = {}
    for i = 1, #ll do
        local e = ll[i]
        if type(e) == "table" and e.id then
            seen[e.id] = true
        end
    end
    local bridges = EVENT_DATA.bridges or {}
    for i = 1, #bridges do
        local b = bridges[i]
        if not seen[b[1]] then
            ll[#ll + 1] = {
                id = b[1],
                template = "bridge",
                x = b[2],
                y = b[3],
                isImageFlipX = (b[4] == true),
            }
            seen[b[1]] = true
        end
    end
    local cps = EVENT_DATA.checkpoints or {}
    for i = 1, #cps do
        local c = cps[i]
        if not seen[c[1]] then
            ll[#ll + 1] = {
                id = c[1],
                areaType = 3,
                size = 0.0035,
                template = "checkpoint",
                nameId = { "city", c[1] },
                isAlwaysMapDraw = true,
                x = c[2],
                y = c[3],
            }
            seen[c[1]] = true
        end
    end
    local mcs = EVENT_DATA.marauderCamps or {}
    for i = 1, #mcs do
        local m = mcs[i]
        if not seen[m[1]] then
            ll[#ll + 1] = {
                id = m[1],
                template = "marauder_base",
                x = m[2],
                y = m[3],
            }
            seen[m[1]] = true
        end
    end
    local hives = EVENT_DATA.hives or {}
    for i = 1, #hives do
        local h = hives[i]
        if not seen[h[1]] then
            ll[#ll + 1] = {
                id = h[1],
                areaType = 3,
                imageFile = "hive",
                isAlwaysMapDraw = true,
                isRespawn = true,
                lootId = "lair_beemother",
                nameId = "bee_hive",
                randomEventId = "lair_beemother",
                size = 0.0045,
                x = h[2],
                y = h[3],
            }
            seen[h[1]] = true
        end
    end
    local lairs = EVENT_DATA.wildLairs or {}
    for i = 1, #lairs do
        local l = lairs[i]
        if not seen[l[1]] then
            ll[#ll + 1] = {
                id = l[1],
                template = "chiken_farm",
                x = l[2],
                y = l[3],
            }
            seen[l[1]] = true
        end
    end
    local stories = EVENT_DATA.storyEncounters or {}
    for i = 1, #stories do
        local st = stories[i]
        if not seen[st.id] then
            local row = {
                id = st.id,
                areaType = 3,
                bgImage = "location_ground1",
                bgImageWinter = "location_ground2",
                isAlwaysMapDraw = true,
                isMapTitle = true,
                nameId = { "city", st.id },
                isNeedRandomEvent = true,
                isRespawn = true,
                isRespawnRandomEvent = true,
                respawnTime = 2419200,
                notDropItem = true,
                randomEventId = st.randomEventId,
                size = 0.0045,
                x = st.x,
                y = st.y,
            }
            if st.imageFile then
                row.imageFile = st.imageFile
            else
                row.imageId = st.imageId
            end
            ll[#ll + 1] = row
            seen[st.id] = true
        end
    end
    return ll
end)

ModAPI.onModule("lib.location.obj_list.base_enemy_list", function(bel)
    if type(bel) ~= "table" then
        return bel
    end
    local seen = {}
    for i = 1, #bel do
        local e = bel[i]
        if type(e) == "table" and e.id then
            seen[e.id] = true
        end
    end
    local forts = EVENT_DATA.enemyForts or {}
    for i = 1, #forts do
        local f = forts[i]
        if not seen[f[1]] then
            bel[#bel + 1] = {
                id = f[1],
                imageFile = "shelter6",
                lootId = "base_bandit_hell",
                randomEventId = "bandit_hell",
                nameId = { "city", f[1] },
                size = 0.0075,
                x = f[2],
                y = f[3],
            }
            seen[f[1]] = true
        end
    end
    return bel
end)

ModAPI.onModule("lib.random_event.obj_list.random_event_list", function(rel)
    if type(rel) ~= "table" then
        return rel
    end
    local seen = {}
    for i = 1, #rel do
        local e = rel[i]
        if type(e) == "table" and e.id then
            seen[e.id] = true
        end
    end
    local evs = EVENT_DATA.randomEvents or {}
    for i = 1, #evs do
        local ev = evs[i]
        if type(ev) == "table" and ev.id and not seen[ev.id] then
            rel[#rel + 1] = shallowCopyVal(ev)
            seen[ev.id] = true
        end
    end
    return rel
end)

ModAPI.onModule("lib.language_strings.random_event_language_list", function(rell)
    if type(rell) ~= "table" then
        return rell
    end
    local useVi = isViLang()
    local evLangMap = useVi and EVENT_DATA.eventLangVi or EVENT_DATA.eventLangEn
    if type(evLangMap) == "table" then
        for evId, langEntry in pairs(evLangMap) do
            rell[evId] = shallowCopyVal(langEntry)
        end
    end
    return rell
end)

-- ============================================================================
-- Boot Initialization
-- ============================================================================
ModAPI.onGameBoot(function()
    if type(ModAPI._refreshAllClassWrappers) == "function" then
        pcall(ModAPI._refreshAllClassWrappers)
    end
    excludeAsiaItemsFromGlobalScavenging()
    installAsiaTrainUi()
    installSearchBiomeSouthGate()
    installEnemySouthGate()
    installAsiaBuildingLootHooks()
    installAsiaLandmarkHooks()
    hookAsiaSettingLanguageEdit()
    installLegacySmartNavGuard()
    if type(_G.timer) == "table" and type(_G.timer.performWithDelay) == "function" then
        _G.timer.performWithDelay(50, function()
            excludeAsiaItemsFromGlobalScavenging()
            installLegacySmartNavGuard()
            hookAsiaSettingLanguageEdit()
        end)
        _G.timer.performWithDelay(250, installLegacySmartNavGuard)
    end
    local nStr = applyCityStrings(_G.strings, nil, true)
    if _G.main and _G.main.quest and type(_G.main.quest.verifyAll) == "function" then
        pcall(_G.main.quest.verifyAll, _G.main.quest)
    end
    if ModAPI and ModAPI.log then
        local nBases = #(BASE_DATA.bases or {})
        local nLandmarks = #(LANDMARK_DATA.landmarks or {})
        ModAPI.log("[" .. MOD_ID .. "] v" .. "1.7.6" .. " active: 16x18 world (288 tiles), " .. tostring(CITY_COUNT) .. " cities, " .. tostring(nBases) .. " bases, " .. tostring(nLandmarks) .. " landmarks (" .. detectLanguage() .. ", strings=" .. tostring(nStr) .. ")")
    end
end)
