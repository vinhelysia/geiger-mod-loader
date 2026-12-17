-- =============================================================================
-- Realistic Caliber Overhaul (realistic_calibers) v1.1.1
-- Target: 1.920.1.2+ (Windows PC & Geiger Offline, ModLoader v4.0, Lua 5.1)
-- Author: VinhElysia
-- =============================================================================
-- Features:
--   1. Re-chambers every vanilla & real-world seasonal firearm to its authentic
--      real-world cartridge and spent casing (AK-74 -> 5.45x39mm, AKM/AKMS/Midas ->
--      7.62x39mm, Makarov/PB/APS -> 9x18mm, TT-33/PPS/PPSh -> 7.62x25mm, Nagant ->
--      7.62x38mmR, Mauser C96 -> 7.63x25mm, Skorpion vz.61 -> .32 ACP, MP40 -> 9x19mm,
--      Desert Eagle -> .50 AE, Armorpiercer/RSh-12 -> 12.7x55mm, KS-23 -> 23x75mmR,
--      VSS Vintorez -> 9x39mm, Mosin/SVT/SVD/SVU/SVK/PKM/DP-27/GShG -> 7.62x54mmR,
--      Berdan II -> 10.75x58mmR, and all real-world event firearms).
--   2. Unifies 31 real-world calibers & casings idempotently with all weapon mods
--      (nato_us_arsenal, ru_civilian_arsenal, arsenal_9x39, ash12_127x55, ak50_m21,
--      and any third-party firearm or total-conversion mod).
--   3. Dynamic Caliber Visibility Engine:
--      Scans all active firearms across vanilla + installed mods + player save items.
--      Any caliber with ZERO active firearms using it is temporarily hidden across
--      UI/Inventory/Item Spawner (isHideUI=true), Workbench/Recipes (notVisible=true),
--      World Loot, Lootboxes, Settlement Traders, and Caps Shop — while remaining
--      registered in itemlist so existing saves never trigger MISSING MOD alerts.
--      Whenever a matching firearm mod is enabled or a gun is acquired, its caliber
--      automatically appears as normal everywhere.
-- =============================================================================

local ModAPI = (...) or _G.ModAPI
if not ModAPI then
    return
end

local unpack = table.unpack or unpack
local MOD_ID = "realistic_calibers"
local MOD_VERSION = "1.1.1"

-- =============================================================================
-- 0. WORKBENCH & BLUEPRINT PERFORMANCE FALLBACK (Idempotent with ModLoader v4.0+)
-- =============================================================================
-- No-op when ModLoader v4.0+ already installed `_G.__dayr_workbench_perf_v1`.
-- Activates automatically on older Android/PC runtimes using standalone `.zip`.
do
    if type(_G.__dayr_workbench_perf_v1) ~= "table" and type(ModAPI.onModule) == "function" then
        local perf = {
            version = 1,
            bpRev = 0,
            stats = {
                bpHits = 0,
                bpBuilds = 0,
                lastBpBuildMs = 0,
                updateListCalls = 0,
                lastUpdateListMs = 0,
                materializedSlots = 0,
                totalSlots = 0,
                fastSelectClicks = 0,
            },
        }
        perf.invalidateBlueprintCache = function()
            perf.bpRev = perf.bpRev + 1
        end
        _G.__dayr_workbench_perf_v1 = perf

        local function nowTimerMs()
            if system and type(system.getTimer) == "function" then
                return system.getTimer()
            end
            return 0
        end

        local bpCache = { map = nil, qx = nil, qy = nil, expT = -1, rev = -1 }

        local function rebuildBlueprintMap(m, qx, qy, now)
            local okB, baseList = pcall(m.baseNpc.getObjList, m.baseNpc, { sortId = "distance" })
            if not okB or type(baseList) ~= "table" then
                return nil, false
            end
            local map = {}
            local prodMgr = m.baseNpc.product
            local recMgr = m.recipe
            local canFastScan = (type(prodMgr) == "table" and type(prodMgr.get) == "function"
                and type(recMgr) == "table" and type(recMgr.get) == "function")

            for i = 1, #baseList do
                local baseObj = baseList[i]
                local traders = (type(baseObj) == "table" and type(baseObj.getTraderObjList) == "function")
                    and baseObj:getTraderObjList() or nil
                if type(traders) == "table" then
                    for j = 1, #traders do
                        local tr = traders[j]
                        if type(tr) == "table" then
                            if canFastScan and type(tr.productList) == "table" then
                                local plist = tr.productList
                                for k = 1, #plist do
                                    local pObj = prodMgr:get(plist[k])
                                    local rField = type(pObj) == "table" and pObj.recipe or nil
                                    local rid = type(rField) == "table" and rField[1] or nil
                                    if rid and map[rid] == nil and recMgr:get(rid) ~= nil then
                                        map[rid] = baseObj
                                    end
                                end
                            elseif type(tr.getProductObjList) == "function" then
                                local pList = tr:getProductObjList()
                                if type(pList) == "table" then
                                    for k = 1, #pList do
                                        local pObj = pList[k]
                                        local rObj = (type(pObj) == "table" and type(pObj.getRecipeObj) == "function")
                                            and pObj:getRecipeObj() or nil
                                        if type(rObj) == "table" and rObj.id and map[rObj.id] == nil then
                                            map[rObj.id] = baseObj
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end

            bpCache.map = map
            bpCache.qx = qx
            bpCache.qy = qy
            bpCache.expT = now + 1500
            bpCache.rev = perf.bpRev
            perf.stats.bpBuilds = perf.stats.bpBuilds + 1
            perf.stats.lastBpBuildMs = nowTimerMs() - now
            return map, true
        end

        local function patchCampBenchMethod(bm)
            if type(bm) ~= "table" or bm.__wbPerfBpPatched or type(bm.getUnlockRecipeBaseObj) ~= "function" then
                return bm
            end
            bm.__wbPerfBpPatched = true
            local origGetUnlock = bm.getUnlockRecipeBaseObj
            bm.getUnlockRecipeBaseObj = function(selfObj, param)
                local recObj = type(param) == "table" and param.recipeObj or nil
                local recId = type(recObj) == "table" and recObj.id or nil
                if not recId then return nil end
                local m = _G.main
                if type(m) ~= "table" or type(m.baseNpc) ~= "table" or type(m.baseNpc.getObjList) ~= "function" then
                    return origGetUnlock(selfObj, param)
                end
                local hx, hy = 0, 0
                if type(m.character) == "table" and type(m.character.get) == "function" then
                    local okX, vx = pcall(m.character.get, m.character, "x")
                    local okY, vy = pcall(m.character.get, m.character, "y")
                    hx = (okX and tonumber(vx)) or 0
                    hy = (okY and tonumber(vy)) or 0
                end
                local qx = math.floor(hx * 1000 + 0.5)
                local qy = math.floor(hy * 1000 + 0.5)
                local now = nowTimerMs()
                local map = bpCache.map
                if map == nil or bpCache.rev ~= perf.bpRev or bpCache.qx ~= qx or bpCache.qy ~= qy or now > bpCache.expT then
                    local built, ok = rebuildBlueprintMap(m, qx, qy, now)
                    if not ok then return origGetUnlock(selfObj, param) end
                    map = built
                else
                    perf.stats.bpHits = perf.stats.bpHits + 1
                end
                return map[recId]
            end
            return bm
        end

        ModAPI.onModule("lib.camp.method.camp_bench_method", patchCampBenchMethod)

        local function removeDisplayEntry(itemTable, key)
            local obj = itemTable[key]
            if not obj then return end
            itemTable[key] = nil
            if obj._wbIsButton and type(_G.main) == "table" and type(_G.main.button) == "table"
               and type(_G.main.button.remove) == "function" then
                pcall(_G.main.button.remove, _G.main.button, obj)
            end
            if type(obj.removeSelf) == "function" then
                pcall(obj.removeSelf, obj)
            end
        end

        local function cancelAllWbTimers(wbUi)
            if type(wbUi) ~= "table" or type(wbUi.timerTable) ~= "table" then return end
            for k, t in pairs(wbUi.timerTable) do
                if timer and type(timer.cancel) == "function" then pcall(timer.cancel, t) end
                wbUi.timerTable[k] = nil
            end
        end

        local function detachWbScrollWatcher(wbUi)
            if type(wbUi) ~= "table" or not wbUi._wbScrollListener then return end
            if Runtime and type(Runtime.removeEventListener) == "function" then
                pcall(Runtime.removeEventListener, Runtime, "enterFrame", wbUi._wbScrollListener)
            end
            wbUi._wbScrollListener = nil
        end

        local function patchWorkbenchTemplate()
            local m = _G.main
            local bt = type(m) == "table" and type(m.button) == "table" and m.button.template or nil
            if type(bt) ~= "table" or type(bt.get) ~= "function" then return end
            local tmpl = bt:get("pcamp_wb_recipe_item")
            if type(tmpl) ~= "table" or type(tmpl.action) ~= "function" or tmpl.__wbPerfFastSelect then return end
            tmpl.__wbPerfFastSelect = true
            local origAction = tmpl.action
            tmpl.action = function(event)
                local mm = _G.main
                local wbUi = (type(mm) == "table" and type(mm.interface) == "table" and type(mm.interface.getObj) == "function")
                    and mm.interface:getObj("player_camp_workbench") or nil
                local slot = type(event) == "table" and type(event.target) == "table" and event.target.parent or nil
                local recipeInfo = type(slot) == "table" and slot.recipeInfo or nil
                local viewObjId = type(slot) == "table" and slot.viewObjId or nil
                local recObj = type(recipeInfo) == "table" and recipeInfo.recipeObj or nil
                local recId = type(recObj) == "table" and recObj.id or nil
                if not wbUi or not recId or type(wbUi._wbUpdateRecipeFn) ~= "function" then
                    return origAction(event)
                end
                local prevRecId = wbUi.selectedRecipeId
                local prevViewId = wbUi.selectedViewObjId
                wbUi.selectedRecipeId = recId
                wbUi.selectedRecipeInfo = recipeInfo
                wbUi.selectedViewObjId = viewObjId
                local itemTable = wbUi.itemTable
                if type(itemTable) == "table" then
                    local updated = {}
                    local function touchSlot(vid)
                        if not vid or updated[vid] then return end
                        updated[vid] = true
                        local sObj = itemTable[vid]
                        if type(sObj) == "table" and type(sObj.update) == "function" and sObj.insert then
                            sObj:update()
                        end
                    end
                    touchSlot(prevViewId)
                    touchSlot(viewObjId)
                    local byRec = wbUi._wbSlotsByRecId
                    if type(byRec) == "table" then
                        local prevList = prevRecId and byRec[prevRecId] or nil
                        if type(prevList) == "table" then
                            for i = 1, #prevList do touchSlot(prevList[i]) end
                        end
                        local curList = byRec[recId]
                        if type(curList) == "table" then
                            for i = 1, #curList do touchSlot(curList[i]) end
                        end
                    end
                end
                wbUi._wbUpdateRecipeFn(wbUi)
                if type(mm.interface.close) == "function" then
                    mm.interface:close("player_camp_upgrade")
                end
                perf.stats.fastSelectClicks = perf.stats.fastSelectClicks + 1
            end
        end

        local function makeSyncVisibleSlots(headerH, cellW)
            return function(wbUi, forceUpdateVisible)
                if type(wbUi) ~= "table" or type(wbUi.itemCont) ~= "table"
                   or type(wbUi.itemCont.body) ~= "table" or type(wbUi.itemCont.body.removeSelf) ~= "function"
                   or type(wbUi._wbGroupsMeta) ~= "table" then
                    detachWbScrollWatcher(wbUi)
                    return
                end
                local m = _G.main
                local btnApi = type(m) == "table" and m.button or nil
                local itemTable = wbUi.itemTable
                if type(btnApi) ~= "table" or type(btnApi.create) ~= "function" or type(itemTable) ~= "table" then return end
                local contH = (type(wbUi.itemCont.getHeight) == "function" and wbUi.itemCont:getHeight())
                    or wbUi.itemCont.height or 0
                local bodyY = wbUi.itemCont.body.y or (contH * 0.5)
                local rawScrollY = (type(wbUi.itemCont.getScrollPosY) == "function" and wbUi.itemCont:getScrollPosY()) or 0
                local scrollOffset = -(tonumber(rawScrollY) or 0)
                local buf = cellW * 2.5
                local minY = scrollOffset - buf
                local maxY = scrollOffset + contH + buf
                local groupsMeta = wbUi._wbGroupsMeta
                for g = 1, #groupsMeta do
                    local gm = groupsMeta[g]
                    local gObj = gm.groupObj
                    if type(gObj) == "table" and type(gObj.y) == "number" and gObj.insert then
                        local gTop = bodyY + gObj.y - gm.groupH * 0.5
                        local gBot = gTop + gm.groupH
                        if gBot < minY or gTop > maxY then
                            if forceUpdateVisible or gm.visibleCount > 0 then
                                for r0 = 0, gm.maxRow0 do
                                    local rowSlots = gm.rows[r0]
                                    if rowSlots then
                                        for s = 1, #rowSlots do
                                            local slot = itemTable[rowSlots[s].viewObjId]
                                            if slot and slot.isVisible ~= false then slot.isVisible = false end
                                        end
                                    end
                                end
                                gm.visibleCount = 0
                            end
                        else
                            local visInGroup = 0
                            for r0 = 0, gm.maxRow0 do
                                local rowSlots = gm.rows[r0]
                                if rowSlots then
                                    local rTop = gTop + headerH + r0 * cellW
                                    local rBot = rTop + cellW
                                    if rBot >= minY and rTop <= maxY then
                                        for s = 1, #rowSlots do
                                            local meta = rowSlots[s]
                                            local slot = itemTable[meta.viewObjId]
                                            local created = false
                                            if not slot or not slot.insert then
                                                slot = btnApi:create({
                                                    parent = gObj,
                                                    template = "pcamp_wb_recipe_item",
                                                    top = meta.top,
                                                    x = meta.x,
                                                })
                                                if slot then
                                                    slot._wbIsButton = true
                                                    itemTable[meta.viewObjId] = slot
                                                    created = true
                                                    perf.stats.materializedSlots = perf.stats.materializedSlots + 1
                                                end
                                            end
                                            if slot then
                                                slot.recipeInfo = meta.recData
                                                slot.viewObjId = meta.viewObjId
                                                local wasHidden = (slot.isVisible == false)
                                                if wasHidden then slot.isVisible = true end
                                                if created or forceUpdateVisible or wasHidden or slot._wbDirty then
                                                    slot._wbDirty = false
                                                    slot:update()
                                                end
                                                visInGroup = visInGroup + 1
                                            end
                                        end
                                    else
                                        for s = 1, #rowSlots do
                                            local slot = itemTable[rowSlots[s].viewObjId]
                                            if slot and slot.isVisible ~= false then slot.isVisible = false end
                                        end
                                    end
                                end
                            end
                            gm.visibleCount = visInGroup
                        end
                    end
                end
                wbUi._wbLastScrollY = rawScrollY
            end
        end

        local function buildGroupGeometry(wbUi, gData, gIdx, groupCount, selectedCat, cols, headerH, cellW, contH, totalH)
            local m = _G.main
            local prefix = tostring(gData.groupId) .. tostring(selectedCat)
            local recList = type(gData.recipeDataList) == "table" and gData.recipeDataList or {}
            local rowsCount = math.floor((#recList - 1) / cols) + 1
            local groupH = headerH + rowsCount * cellW
            if (totalH + groupH) < contH and gIdx == groupCount then
                local extra = math.ceil((contH - totalH - groupH) / cellW)
                rowsCount = rowsCount + extra
                groupH = groupH + extra * cellW
            end
            local itemTable = wbUi.itemTable
            local groupKey = prefix .. "group"
            local groupObj = itemTable[groupKey]
            if groupObj and (groupObj._wbRows ~= rowsCount or groupObj._wbGroupH ~= groupH) then
                if type(groupObj._wbOwnedKeys) == "table" then
                    for okKey in pairs(groupObj._wbOwnedKeys) do removeDisplayEntry(itemTable, okKey) end
                end
            end
            if not groupObj or not groupObj.insert then
                groupObj = m.obj:new({ group = true })
                wbUi.itemCont:add(groupObj)
                itemTable[groupKey] = groupObj
            end
            groupObj._wbRows = rowsCount
            groupObj._wbGroupH = groupH
            groupObj.contHeight = groupH
            groupObj.contWidth = cellW * cols
            local ownedKeys = {}
            groupObj._wbOwnedKeys = ownedKeys

            local titleKey = prefix .. "title"
            local titleObj = itemTable[titleKey]
            if not titleObj or not titleObj.insert then
                titleObj = m.button:create({ parent = groupObj, template = "pcamp_wb_recipe_group", top = -groupH * 0.5 })
                if titleObj then titleObj._wbIsButton = true; itemTable[titleKey] = titleObj end
            end
            if titleObj then
                ownedKeys[titleKey] = true
                if titleObj.title and type(titleObj.title.setText) == "function" then titleObj.title:setText(gData.groupName) end
                if titleObj.plate and type(titleObj.plate.setFillColor) == "function" then
                    titleObj.plate:setFillColor(gData.isLevelReached and "pcamp_green" or "pcamp_brown")
                end
            end

            local lineThick = ((type(_G.SHK) == "number" and _G.SHK) or 720) * 0.0025
            if rowsCount > 0 then
                for v = 1, cols - 1 do
                    local vKey = prefix .. "vline" .. v
                    local vObj = itemTable[vKey]
                    if not vObj or not vObj.insert then
                        vObj = m.obj:new({
                            parent = groupObj, image = "pcamp_line", width = cellW * rowsCount, height = lineThick,
                            rotation = 90, color = "pcamp_brown", blendMode = "multiply",
                            x = -cellW * (cols * 0.5 - 1) + cellW * (v - 1),
                            y = -groupH * 0.5 + headerH + cellW * rowsCount * 0.5,
                        })
                        itemTable[vKey] = vObj
                    end
                    if vObj then ownedKeys[vKey] = true end
                end
            end
            if rowsCount > 1 or gIdx < groupCount then
                local maxH = (gIdx < groupCount) and rowsCount or (rowsCount - 1)
                for h = 1, maxH do
                    local hKey = prefix .. "hline" .. h
                    local hObj = itemTable[hKey]
                    if not hObj or not hObj.insert then
                        hObj = m.obj:new({
                            parent = groupObj, image = "pcamp_line", width = cellW * cols, height = lineThick,
                            color = "pcamp_brown", blendMode = "multiply",
                            y = -groupH * 0.5 + headerH + cellW * h,
                        })
                        itemTable[hKey] = hObj
                    end
                    if hObj then ownedKeys[hKey] = true end
                end
            end
            return groupKey, groupObj, prefix, recList, groupH, ownedKeys
        end

        local function patchWorkbenchWindowDef(def)
            if type(def) ~= "table" or def.id ~= "player_camp_workbench" or def.__wbPerfPatched then return end
            def.__wbPerfPatched = true
            patchWorkbenchTemplate()

            local priv = nil
            if type(debug) == "table" and type(debug.getupvalue) == "function" and type(def.update) == "function" then
                for idx = 1, 6 do
                    local _, val = debug.getupvalue(def.update, idx)
                    if type(val) == "table" and type(val.updateList) == "function" and type(val.updateRecipe) == "function" then
                        priv = val
                        break
                    end
                end
            end
            if type(def.close) == "function" then
                local origClose = def.close
                def.close = function(selfUi, ...)
                    detachWbScrollWatcher(selfUi)
                    return origClose(selfUi, ...)
                end
            end
            if not priv then return end

            local cellW = ((type(_G.SWK) == "number" and _G.SWK) or 720) * 0.085
            local headerH = cellW * 6 * 0.0489
            if type(debug) == "table" and type(debug.getupvalue) == "function" then
                local _, u1 = debug.getupvalue(priv.updateList, 1)
                local _, u2 = debug.getupvalue(priv.updateList, 2)
                if type(u1) == "number" and u1 > 0 and type(u2) == "number" and u2 > 0 then
                    headerH = u1
                    cellW = u2
                end
            end

            local syncVisibleSlots = makeSyncVisibleSlots(headerH, cellW)
            local function attachScrollWatcher(wbUi)
                if wbUi._wbScrollListener or not Runtime or type(Runtime.addEventListener) ~= "function" then return end
                local thresh = cellW * 0.25
                wbUi._wbScrollListener = function()
                    if not wbUi.itemCont or not wbUi.itemCont.body or not wbUi.itemCont.body.removeSelf then
                        detachWbScrollWatcher(wbUi)
                        return
                    end
                    local sy = (type(wbUi.itemCont.getScrollPosY) == "function" and wbUi.itemCont:getScrollPosY()) or 0
                    if wbUi._wbLastScrollY == nil or math.abs(sy - wbUi._wbLastScrollY) >= thresh then
                        syncVisibleSlots(wbUi, false)
                    end
                end
                Runtime:addEventListener("enterFrame", wbUi._wbScrollListener)
            end

            priv.updateList = function(wbUi)
                patchWorkbenchTemplate()
                wbUi._wbUpdateRecipeFn = priv.updateRecipe
                if not wbUi.benchInfo or not wbUi.benchObj then return end
                local t0 = nowTimerMs()
                cancelAllWbTimers(wbUi)
                local selectedCat = wbUi.selectedCategoryId
                local catBtn = type(wbUi.categoryTable) == "table" and wbUi.categoryTable[selectedCat] or nil
                local catData = (type(catBtn) == "table" and type(catBtn.categoryData) == "table") and catBtn.categoryData or {}
                local groupDataList = wbUi.benchObj:getRecipeGroupDataList({
                    info = wbUi.benchInfo, category = selectedCat,
                    notGroup = catData.notGroup, groupName = catData.groupName,
                }) or {}
                local cols = 6
                local contH = (type(wbUi.itemCont.getHeight) == "function" and wbUi.itemCont:getHeight()) or wbUi.itemCont.height or 0
                local totalH, totalSlots = 0, 0
                local keepKeys, groupsMeta, slotsByRecId = {}, {}, {}
                local preselectedMeta = nil
                local itemTable = wbUi.itemTable
                local groupCount = #groupDataList
                for g = 1, groupCount do
                    local gData = groupDataList[g]
                    local groupKey, groupObj, prefix, recList, groupH, ownedKeys = buildGroupGeometry(
                        wbUi, gData, g, groupCount, selectedCat, cols, headerH, cellW, contH, totalH
                    )
                    keepKeys[groupKey] = true
                    for okKey in pairs(ownedKeys) do keepKeys[okKey] = true end
                    local rows, maxRow0 = {}, 0
                    for idx = 1, #recList do
                        local recData = recList[idx]
                        local recId = (type(recData) == "table" and type(recData.recipeObj) == "table" and recData.recipeObj.id)
                            or ("empty" .. tostring(idx))
                        local viewObjId = prefix .. recId
                        keepKeys[viewObjId] = true
                        ownedKeys[viewObjId] = true
                        totalSlots = totalSlots + 1
                        local rListById = slotsByRecId[recId]
                        if not rListById then rListById = {}; slotsByRecId[recId] = rListById end
                        rListById[#rListById + 1] = viewObjId
                        local r0 = math.floor((idx - 1) / cols)
                        local c0 = (idx - 1) % cols
                        if r0 > maxRow0 then maxRow0 = r0 end
                        if wbUi.preselectedItemId == recId then
                            wbUi.preselectedItemId = nil
                            wbUi.selectedRecipeId = recId
                            wbUi.selectedRecipeInfo = recData
                            wbUi.selectedViewObjId = viewObjId
                            preselectedMeta = { groupIdx = g, r0 = r0 }
                        end
                        if not wbUi.selectedRecipeId and not wbUi.preselectedItemId then
                            wbUi.selectedRecipeId = recId
                            wbUi.selectedRecipeInfo = recData
                            wbUi.selectedViewObjId = viewObjId
                        elseif wbUi.selectedRecipeId == recId then
                            wbUi.selectedRecipeInfo = recData
                            if not wbUi.selectedViewObjId then wbUi.selectedViewObjId = viewObjId end
                        end
                        local existing = itemTable[viewObjId]
                        if existing then
                            existing.recipeInfo = recData
                            existing.viewObjId = viewObjId
                            existing._wbDirty = true
                        end
                        local rowArr = rows[r0]
                        if not rowArr then rowArr = {}; rows[r0] = rowArr end
                        rowArr[#rowArr + 1] = {
                            viewObjId = viewObjId, recId = recId, recData = recData,
                            top = -groupH * 0.5 + headerH + cellW * r0,
                            x = -cellW * (cols * 0.5 - 0.5) + cellW * c0,
                        }
                    end
                    totalH = totalH + groupH
                    groupsMeta[g] = { groupObj = groupObj, groupH = groupH, rows = rows, maxRow0 = maxRow0, visibleCount = 0 }
                end
                for k in pairs(itemTable) do
                    if not keepKeys[k] then removeDisplayEntry(itemTable, k) end
                end
                local matCount = 0
                for _, vList in pairs(slotsByRecId) do
                    for i = 1, #vList do
                        if itemTable[vList[i]] then matCount = matCount + 1 end
                    end
                end
                perf.stats.materializedSlots = matCount
                perf.stats.totalSlots = totalSlots
                wbUi._wbGroupsMeta = groupsMeta
                wbUi._wbSlotsByRecId = slotsByRecId
                wbUi.itemCont:update()
                if wbUi.selectedCategoryIdOld ~= selectedCat then wbUi.itemCont:scrollTop() end
                wbUi.selectedCategoryIdOld = selectedCat
                if preselectedMeta and type(wbUi.itemCont.scrollToPosition) == "function" then
                    local gm = groupsMeta[preselectedMeta.groupIdx]
                    local gObj = gm and gm.groupObj or nil
                    if gObj and type(gObj.y) == "number" then
                        local bodyY = (wbUi.itemCont.body and wbUi.itemCont.body.y) or (contH * 0.5)
                        local rTop = bodyY + gObj.y - gm.groupH * 0.5 + headerH + preselectedMeta.r0 * cellW
                        if rTop > contH - cellW then
                            local maxOff = math.max(0, totalH - contH)
                            wbUi.itemCont:scrollToPosition({ y = -math.max(0, math.min(maxOff, rTop - contH * 0.35)), time = 0 })
                        end
                    end
                end
                syncVisibleSlots(wbUi, true)
                attachScrollWatcher(wbUi)
                perf.stats.updateListCalls = perf.stats.updateListCalls + 1
                perf.stats.lastUpdateListMs = nowTimerMs() - t0
            end
        end

        ModAPI.onModule("lib.interface.ui_logic", function(uiLogic)
            if type(uiLogic) ~= "table" or type(uiLogic.init) ~= "function" or uiLogic.__wbPerfUiHooked then
                return uiLogic
            end
            uiLogic.__wbPerfUiHooked = true
            local origInit = uiLogic.init
            uiLogic.init = function(selfObj, def, ...)
                if type(def) == "table" and def.id == "player_camp_workbench" then
                    patchWorkbenchWindowDef(def)
                end
                return origInit(selfObj, def, ...)
            end
            return uiLogic
        end)

        if ModAPI and type(ModAPI.log) == "function" then
            ModAPI.log(MOD_ID .. ": installed fallback Workbench & Blueprint performance engine (v1)")
        end
    end
end

-- =============================================================================
-- 1. MASTER REAL-WORLD CALIBER REGISTRY (31 Firearm Calibers)
-- =============================================================================
-- Preserves vanilla IDs (`tt_ammo`, `ak74_ammo`, `mosin_ammo`, `shotgun_ammo`,
-- revived `pm_ammo`, `nagant_ammo`) and shares exact mod IDs (`ammo_9x19_nato`,
-- `ammo_45_acp`, `ammo_357_magnum`, `ammo_57x28_nato`, `ammo_12g_nato`,
-- `ammo_556x45_nato`, `ammo_762x51_nato`, `ammo_50_bmg_m21`, `ammo_40x46_he`,
-- `ammo_9x39`, `ammo_127x55_ps12b`, `ammo_545x39_7n40`, `ammo_762x39_bp`,
-- `ammo_366_tkm_ap`) so zero duplicate items ever appear.

local CALIBER_DEFS = {
    -- [1] 9x18mm Makarov (revived vanilla `pm_ammo` + `pm_shell`)
    {
        ammoId = "pm_ammo", shellId = "pm_shell", reloadId = "pm_ammo_reload", craftId = "pm_ammo",
        isVanillaAmmo = true, isVanillaShell = true, customIcon = true,
        rank = 2, weight = 10, shellWeight = 4, costAfterDeath = 3, worth = 8,
        disGive = { { "gunpowder", 1 }, { "capsule", 1 } },
        batch = { qty = 10, lead = 12, gp = 6, cap = 10, mat = "scrap_metal", matQty = 2, bench = 1, exp = 4, time = 8 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 1 },
        anchor = "tt_ammo", lootChance = 0.45, lootQty = { 6, 16 }, boxQty = 25, boxMass = 110,
        shopQty = 60, shopCaps = 35, shopWeight = 20, traderQty = 450, traderMult = 2,
        en = { "9x18mm Makarov", "Standard 9x18mm Soviet pistol cartridge (57-N-181S) for the Makarov PM, PB silenced pistol, Stechkin APS, OTs-02 Kiparis, and PP-19 Bizon.", "9x18mm Makarov Shell", "Spent 9x18mm bimetallic casing. Can be reloaded at a workbench." },
        ru = { "Патрон 9x18 мм ПМ", "Стандартный советский пистолетный патрон 9x18 мм (57-Н-181С) для ПМ, ПБ, АПС, ОЦ-02 «Кипарис» и ПП-19 «Бизон».", "Гильза 9x18 мм ПМ", "Стреляная биметаллическая гильза 9x18 мм. Можно переснарядить на верстаке." },
        vi = { "Đạn 9x18mm Makarov", "Đạn súng ngắn tiêu chuẩn Liên Xô cỡ 9x18mm (57-N-181S) dùng cho Makarov PM, súng giảm thanh PB, Stechkin APS, Kiparis và PP-19 Bizon.", "Vỏ đạn 9x18mm Makarov", "Vỏ đạn 9x18mm đã bắn. Có thể nhồi tái chế lại tại Bàn chế tạo." },
    },
    -- [2] 7.62x25mm Tokarev (vanilla `tt_ammo` + `tt_shell`)
    {
        ammoId = "tt_ammo", shellId = "tt_shell", reloadId = "tt_ammo", craftId = "tt_ammo_batch",
        isVanillaAmmo = true, isVanillaShell = true, customIcon = false, keepVanillaCore = true,
        rank = 2, weight = 11, shellWeight = 5, costAfterDeath = 3, worth = 10,
        batch = { qty = 10, lead = 14, gp = 8, cap = 10, mat = "scrap_metal", matQty = 2, bench = 1, exp = 5, time = 8 },
        en = { "7.62x25mm Tokarev", "High-velocity bottlenecked 7.62x25mm Soviet cartridge (57-N-134S) fired by the TT-33 pistol, PPS-43, and PPSh-41 submachine guns.", "7.62x25mm Tokarev Shell", "Spent 7.62x25mm brass casing. Used to reload Tokarev ammunition at a workbench." },
        ru = { "Патрон 7,62x25 мм ТТ", "Высокоскоростной бутылочный патрон 7,62x25 мм (57-Н-134С) для пистолета ТТ-33 и пистолетов-пулемётов ППС-43 и ППШ-41.", "Гильза 7,62x25 мм ТТ", "Стреляная гильза 7,62x25 мм ТТ для переснаряжения на верстаке." },
        vi = { "Đạn 7.62x25mm Tokarev", "Đạn cổ chai sơ tốc cao 7.62x25mm Liên Xô dùng cho súng ngắn TT-33 và tiểu liên PPS-43, PPSh-41.", "Vỏ đạn 7.62x25mm Tokarev", "Vỏ đạn đồng 7.62x25mm đã bắn, dùng để nhồi lại đạn Tokarev tại Bàn chế tạo." },
    },
    -- [3] 7.62x38mmR Nagant (revived vanilla `nagant_ammo` + `nagant_shell`)
    {
        ammoId = "nagant_ammo", shellId = "nagant_shell", reloadId = "nagant_ammo_reload", craftId = "nagant_ammo",
        isVanillaAmmo = true, isVanillaShell = true, customIcon = true,
        rank = 2, weight = 12, shellWeight = 5, costAfterDeath = 3, worth = 9,
        disGive = { { "gunpowder", 1 }, { "capsule", 1 } },
        batch = { qty = 8, lead = 12, gp = 6, cap = 8, mat = "scrap_metal", matQty = 2, bench = 1, exp = 4, time = 8 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 1 },
        anchor = "tt_ammo", lootChance = 0.35, lootQty = { 5, 14 }, boxQty = 20, boxMass = 95,
        shopQty = 50, shopCaps = 35, shopWeight = 21, traderQty = 350, traderMult = 2,
        en = { "7.62x38mmR Nagant", "Gas-seal rimmed 7.62x38mmR revolver cartridge with the bullet seated completely inside the brass case mouth. Chambered for the Nagant M1895 revolver and Nagant carbine.", "7.62x38mmR Nagant Shell", "Long rimmed 7.62x38mmR brass casing. Can be reloaded at a workbench." },
        ru = { "Патрон 7,62x38 мм Наган", "Фланцевый револьверный патрон 7,62x38 мм Р с пулей, утопленной в дульце гильзы для обтюрации газов в револьвере Нагана обр. 1895 г.", "Гильза 7,62x38 мм Наган", "Длинная латунная гильза 7,62x38 мм Наган для переснаряжения." },
        vi = { "Đạn 7.62x38mmR Nagant", "Đạn ổ quay có vành 7.62x38mmR với đầu đạn thụt hẳn vào trong miệng vỏ đồng để bịt kín khí thuốc trên súng lục ổ quay Nagant M1895.", "Vỏ đạn 7.62x38mmR Nagant", "Vỏ đồng dài có vành 7.62x38mmR đã bắn, nhồi lại được tại Bàn chế tạo." },
    },
    -- [4] 7.63x25mm Mauser (`ammo_763x25_mauser`)
    {
        ammoId = "ammo_763x25_mauser", shellId = "shell_763x25_mauser", reloadId = "ammo_763x25_mauser_reload", craftId = "ammo_763x25_mauser",
        customIcon = true,
        rank = 3, weight = 11, shellWeight = 5, costAfterDeath = 4, worth = 12,
        disGive = { { "gunpowder", 1 }, { "capsule", 1 } },
        batch = { qty = 8, lead = 12, gp = 7, cap = 8, mat = "scrap_metal", matQty = 2, bench = 2, exp = 5, time = 8 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 2 },
        anchor = "tt_ammo", lootChance = 0.22, lootQty = { 4, 12 }, boxQty = 18, boxMass = 70,
        shopQty = 50, shopCaps = 40, shopWeight = 22, traderQty = 260, traderMult = 2,
        en = { "7.63x25mm Mauser", "Classic German bottlenecked high-velocity pistol cartridge with a cupronickel-jacketed round nose, chambered for the Mauser C96 'Broomhandle'.", "7.63x25mm Mauser Shell", "Spent 7.63x25mm Mauser brass casing." },
        ru = { "Патрон 7,63x25 мм Маузер", "Классический немецкий высокоскоростной бутылочный патрон для самозарядного пистолета Mauser C96.", "Гильза 7,63x25 мм Маузер", "Стреляная латунная гильза 7,63x25 мм Маузер." },
        vi = { "Đạn 7.63x25mm Mauser", "Đạn súng ngắn cổ chai tốc độ cao đầu bọc đồng-niken chuẩn Đức dành cho súng lục Mauser C96 'Broomhandle'.", "Vỏ đạn 7.63x25mm Mauser", "Vỏ đồng 7.63x25mm Mauser đã bắn." },
    },
    -- [5] .32 ACP / 7.65x17mmSR Browning (`ammo_32_acp`)
    {
        ammoId = "ammo_32_acp", shellId = "shell_32_acp", reloadId = "ammo_32_acp_reload", craftId = "ammo_32_acp",
        customIcon = true,
        rank = 3, weight = 8, shellWeight = 3, costAfterDeath = 3, worth = 9,
        disGive = { { "gunpowder", 1 }, { "capsule", 1 } },
        batch = { qty = 12, lead = 12, gp = 6, cap = 12, mat = "scrap_metal", matQty = 2, bench = 2, exp = 4, time = 8 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 2 },
        anchor = "tt_ammo", lootChance = 0.26, lootQty = { 6, 16 }, boxQty = 24, boxMass = 75,
        shopQty = 60, shopCaps = 35, shopWeight = 22, traderQty = 320, traderMult = 2,
        en = { ".32 ACP (7.65x17mmSR)", "Compact low-recoil semi-rimmed centerfire pistol cartridge designed by John Browning. Enables controllable full-auto bursts in the Skorpion vz. 61 and suppressed Type 64.", ".32 ACP Shell", "Spent 7.65x17mmSR semi-rimmed brass casing." },
        ru = { "Патрон 7,65x17 мм (.32 ACP)", "Компактный малоимпульсный пистолетный патрон с полуфланцем для пистолета-пулемёта Škorpion vz. 61 и бесшумного Type 64.", "Гильза 7,65x17 мм (.32 ACP)", "Стреляная латунная гильза .32 ACP." },
        vi = { "Đạn .32 ACP (7.65x17mmSR)", "Đạn súng ngắn cỡ nhỏ độ giật thấp giúp kiểm soát loạt bắn liên thanh cực êm trên tiểu liên Skorpion vz. 61 và súng giảm thanh Type 64.", "Vỏ đạn .32 ACP", "Vỏ đồng 7.65x17mmSR đã bắn." },
    },
    -- [6] 9x19mm Parabellum (`ammo_9x19_nato` — shared with nato_us_arsenal & ru_civilian_arsenal)
    {
        ammoId = "ammo_9x19_nato", shellId = "shell_9x19_nato", reloadId = "ammo_9x19_nato_reload", craftId = "ammo_9x19_nato",
        customIcon = true,
        rank = 3, weight = 12, shellWeight = 4, costAfterDeath = 4, worth = 12,
        disGive = { { "gunpowder", 1 }, { "capsule", 1 } },
        batch = { qty = 10, lead = 15, gp = 8, cap = 10, mat = "scrap_metal", matQty = 2, bench = 2, exp = 6, time = 9 },
        reload = { lead = 2, gp = 1, cap = 1, bench = 2 },
        anchor = "tt_ammo", lootChance = 0.30, lootQty = { 6, 16 }, boxQty = 24, boxMass = 85,
        shopQty = 60, shopCaps = 45, shopWeight = 23, traderQty = 360, traderMult = 3,
        en = { "9x19mm Parabellum", "World-standard 9x19mm Luger / Parabellum centerfire cartridge used by the MP 40, Beretta M9, HK MP5A3, Saiga-9, STM-9, Z111 SN9P, Uzi, and TEC-9.", "9x19mm Parabellum Shell", "Spent 9x19mm casing ready for workbench reloading." },
        ru = { "Патрон 9x19 мм Парабеллум", "Единый пистолетный патрон 9x19 мм Люгер / Парабеллум для MP 40, Beretta M9, MP5A3, Сайги-9, STM-9, SN9P, Uzi и TEC-9.", "Гильза 9x19 мм", "Стреляная гильза 9x19 мм для переснаряжения." },
        vi = { "Đạn 9x19mm Parabellum", "Đạn 9x19mm Luger / Parabellum chuẩn quốc tế dùng cho tiểu liên MP 40, Beretta M9, HK MP5A3, Saiga-9, STM-9, Z111 SN9P, Uzi và TEC-9.", "Vỏ đạn 9x19mm", "Vỏ đạn 9x19mm đã bắn dùng để nhồi lại tại Bàn chế tạo." },
    },
    -- [7] .50 Action Express (`ammo_50_ae`)
    {
        ammoId = "ammo_50_ae", shellId = "shell_50_ae", reloadId = "ammo_50_ae_reload", craftId = "ammo_50_ae",
        customIcon = true,
        rank = 4, weight = 32, shellWeight = 10, costAfterDeath = 8, worth = 28,
        disGive = { { "gunpowder", 3 }, { "capsule", 1 } },
        batch = { qty = 6, lead = 18, gp = 12, cap = 6, mat = "scrap_metal", matQty = 3, bench = 3, exp = 10, time = 10 },
        reload = { lead = 3, gp = 2, cap = 1, bench = 3 },
        anchor = "mosin_ammo", lootChance = 0.18, lootQty = { 3, 8 }, boxQty = 12, boxMass = 55,
        shopQty = 30, shopCaps = 55, shopWeight = 25, traderQty = 150, traderMult = 3,
        en = { ".50 Action Express (.50 AE)", "Massive rebated-rim magnum pistol cartridge delivering devastating handcannon stopping power for the Desert Eagle and Magnum Gold.", ".50 AE Shell", "Heavy spent .50 Action Express brass casing." },
        ru = { "Патрон .50 Action Express", "Крупнокалиберный пистолетный патрон магнум-класса (12,7x33 мм) сокрушительной мощности для пистолетов Desert Eagle.", "Гильза .50 AE", "Массивная латунная гильза .50 Action Express." },
        vi = { "Đạn .50 Action Express (.50 AE)", "Đạn đại bác cầm tay cỡ .50 AE (12.7x33mm) sức công phá khủng khiếp dành riêng cho dòng súng lục Desert Eagle và Magnum Gold.", "Vỏ đạn .50 AE", "Vỏ đồng dày cỡ lớn .50 Action Express đã bắn." },
    },
    -- [8] 12.7x55mm STs-130 PS12B (`ammo_127x55_ps12b` — shared with ash12_127x55)
    {
        ammoId = "ammo_127x55_ps12b", shellId = "shell_127x55", reloadId = "ammo_127x55_ps12b_reload", craftId = "ammo_127x55_ps12b",
        customIcon = true,
        rank = 5, weight = 52, shellWeight = 14, costAfterDeath = 8, worth = 35,
        disGive = { { "gunpowder", 3 }, { "capsule", 1 } },
        batch = { qty = 6, lead = 12, gp = 12, cap = 6, mat = "steel", matQty = 1, bench = 3, exp = 12, time = 12 },
        reload = { lead = 2, gp = 2, cap = 1, bench = 3 },
        anchor = "ak74_ammo", lootChance = 0.22, lootQty = { 3, 9 }, boxQty = 12, boxMass = 60,
        shopQty = 20, shopCaps = 50, shopWeight = 25, traderQty = 120, traderMult = 3,
        en = { "12.7x55mm STs-130 (PS12B)", "Heavy Russian armor-piercing 12.7x55mm cartridge for the Armorpiercer (RSh-12) assault revolver and ASh-12 bullpup battle rifle.", "12.7x55mm Shell", "Long spent 12.7x55mm brass casing." },
        ru = { "Патрон 12,7x55 мм СЦ-130 (ПС12Б)", "Тяжёлый бронебойный патрон 12,7x55 мм для револьвера «Бронебойщик» (РШ-12) и штурмового автомата АШ-12.", "Гильза 12,7x55 мм", "Длинная латунная гильза 12,7x55 мм." },
        vi = { "Đạn 12.7x55mm STs-130 (PS12B)", "Đạn xuyên giáp hạng nặng 12.7x55mm của Nga dùng cho súng ổ quay Armorpiercer (RSh-12) và súng trường bullpup ASh-12.", "Vỏ đạn 12.7x55mm", "Vỏ đồng dài 12.7x55mm đã bắn." },
    },
    -- [9] 12x70mm Buckshot (`shotgun_ammo` + `shotgun_shell` vanilla)
    {
        ammoId = "shotgun_ammo", shellId = "shotgun_shell", reloadId = "shotgun_ammo", craftId = "shotgun_ammo_batch",
        isVanillaAmmo = true, isVanillaShell = true, customIcon = false, keepVanillaCore = true,
        rank = 3, weight = 40, shellWeight = 20, costAfterDeath = 5, worth = 40,
        batch = { qty = 6, lead = 24, gp = 14, cap = 6, mat = "scrap_metal", matQty = 2, bench = 1, exp = 8, time = 10 },
        en = { "12x70mm Buckshot (12 Gauge)", "Standard 12-gauge (18.5x70mm) 8.5mm buckshot shotshell for IZH-18, TOZ-34, TOZ-87, MTs-255, Saiga-12, and 12-gauge combat shotguns.", "12x70mm Shotgun Hull", "Spent 12-gauge plastic/brass shotshell hull for workbench reloading." },
        ru = { "Патрон 12x70 мм (Картечь 12к)", "Стандартный ружейный патрон 12-го калибра (12/70) с картечью для ИЖ-18, ТОЗ-34, ТОЗ-87, МЦ-255, Сайги-12 и других дробовиков 12к.", "Гильза 12x70 мм", "Стреляная ружейная гильза 12-го калибра." },
        vi = { "Đạn ghém 12x70mm (12 Gauge)", "Đạn hoa cải 12-gauge (12/70) tiêu chuẩn dùng cho IZH-18, TOZ-34, TOZ-87, MTs-255, Saiga-12 và các dòng shotgun 12G.", "Vỏ đạn ghém 12x70mm", "Vỏ đạn nhựa đế đồng 12x70mm đã bắn dùng để nhồi lại." },
    },
    -- [10] 23x75mmR KS-23 (`ammo_23x75r`)
    {
        ammoId = "ammo_23x75r", shellId = "shell_23x75r", reloadId = "ammo_23x75r_reload", craftId = "ammo_23x75r",
        customIcon = true,
        rank = 4, weight = 82, shellWeight = 24, costAfterDeath = 10, worth = 55,
        disGive = { { "gunpowder", 4 }, { "capsule", 1 } },
        batch = { qty = 4, lead = 24, gp = 16, cap = 4, mat = "steel", matQty = 1, bench = 3, exp = 14, time = 12 },
        reload = { lead = 5, gp = 4, cap = 1, bench = 3 },
        anchor = "shotgun_ammo", lootChance = 0.18, lootQty = { 2, 6 }, boxQty = 8, boxMass = 50,
        shopQty = 20, shopCaps = 60, shopWeight = 26, traderQty = 90, traderMult = 3,
        en = { "23x75mmR Shrapnel-25 / Barrikada", "Colossal 23x75mmR (4-gauge aircraft cannon bore) heavy shell engineered exclusively for the KS-23 'Grouse' rifled special carbine.", "23x75mmR KS-23 Hull", "Massive spent 23x75mmR olive hull with high brass base." },
        ru = { "Патрон 23x75 мм Р («Шрапнель-25»)", "Мощнейший 23-мм патрон (4-й калибр) специально для нарезного карабина КС-23 («Селезень»).", "Гильза 23x75 мм Р", "Крупнокалиберная стреляная гильза 23x75 мм от КС-23." },
        vi = { "Đạn 23x75mmR (KS-23 4-Gauge)", "Đạn pháo cầm tay cỡ 23x75mmR (tương đương cỡ nòng 4-gauge từ pháo phòng không 23mm) chuyên dụng cho khẩu KS-23 'Grouse'.", "Vỏ đạn 23x75mmR KS-23", "Vỏ đạn 23x75mmR cỡ đại đã bắn của KS-23." },
    },
    -- [11] 5.45x39mm PS (`ak74_ammo` + `ak74_shell` vanilla)
    {
        ammoId = "ak74_ammo", shellId = "ak74_shell", reloadId = "ak74_ammo", craftId = "ak74_ammo_batch",
        isVanillaAmmo = true, isVanillaShell = true, customIcon = false, keepVanillaCore = true,
        rank = 3, weight = 11, shellWeight = 5, costAfterDeath = 5, worth = 12,
        batch = { qty = 10, lead = 14, gp = 9, cap = 10, mat = "scrap_metal", matQty = 2, bench = 2, exp = 6, time = 9 },
        en = { "5.45x39mm PS (7N6)", "Standard Soviet 5.45x39mm high-velocity intermediate rifle cartridge chambered for the AK-74, AKS-74U, AN-94 Abakan, and RPK-74.", "5.45x39mm Shell", "Spent 5.45x39mm lacquered steel casing for workbench reloading." },
        ru = { "Патрон 5,45x39 мм ПС (7Н6)", "Штатный советский малоимпульсный автоматный патрон 5,45x39 мм для АК-74, АКС-74У, АН-94 «Абакан» и РПК-74.", "Гильза 5,45x39 мм", "Стреляная стальная гильза 5,45x39 мм." },
        vi = { "Đạn 5.45x39mm PS (7N6)", "Đạn súng trường tấn công Liên Xô cỡ 5.45x39mm dùng cho AK-74, AKS-74U, AN-94 Abakan và trung liên RPK-74.", "Vỏ đạn 5.45x39mm", "Vỏ thép phủ sơn 5.45x39mm đã bắn dùng để nhồi lại." },
    },
    -- [12] 7.62x39mm PS M43 (`ammo_762x39` + `shell_762x39`)
    {
        ammoId = "ammo_762x39", shellId = "shell_762x39", reloadId = "ammo_762x39_reload", craftId = "ammo_762x39",
        customIcon = true,
        rank = 3, weight = 16, shellWeight = 7, costAfterDeath = 6, worth = 15,
        disGive = { { "gunpowder", 2 }, { "capsule", 1 } },
        batch = { qty = 10, lead = 18, gp = 11, cap = 10, mat = "scrap_metal", matQty = 3, bench = 2, exp = 8, time = 10 },
        reload = { lead = 2, gp = 1, cap = 1, bench = 2 },
        anchor = "ak74_ammo", lootChance = 0.42, lootQty = { 6, 18 }, boxQty = 25, boxMass = 105,
        shopQty = 60, shopCaps = 45, shopWeight = 24, traderQty = 400, traderMult = 2,
        en = { "7.62x39mm PS (57-N-231)", "Iconic Soviet M43 7.62x39mm intermediate cartridge with a steel-core bullet in an olive-lacquered tapered case. Fired by the AKM, AKMS, Golden AK-47, SKS, RPK, STV-022/215/380, and Type 81.", "7.62x39mm Shell", "Spent 7.62x39mm olive-lacquered steel casing." },
        ru = { "Патрон 7,62x39 мм ПС (57-Н-231)", "Легендарный советский промежуточный патрон обр. 1943 г. калибра 7,62x39 мм для автоматов АКМ, АКМС, АК-47, СКС, STV-215/380 и Type 81.", "Гильза 7,62x39 мм", "Стреляная лакированная стальная гильза 7,62x39 мм." },
        vi = { "Đạn 7.62x39mm PS (M43)", "Đạn trung gian 7.62x39mm huyền thoại của Liên Xô (vỏ thép sơn xanh ô-liu, viền keo đỏ) dùng cho AKM, AKMS, AK-47 Midas, SKS, dòng STV và Type 81.", "Vỏ đạn 7.62x39mm", "Vỏ thép 7.62x39mm đã bắn, nhồi lại được tại Bàn chế tạo." },
    },
    -- [13] 9x39mm SP-6 (`ammo_9x39` — shared with arsenal_9x39)
    {
        ammoId = "ammo_9x39", shellId = "shell_9x39", reloadId = "ammo_9x39_reload", craftId = "ammo_9x39",
        customIcon = true,
        rank = 4, weight = 23, shellWeight = 7, costAfterDeath = 6, worth = 26,
        disGive = { { "gunpowder", 2 }, { "capsule", 1 } },
        batch = { qty = 5, lead = 15, gp = 8, cap = 5, mat = "scrap_metal", matQty = 5, bench = 3, exp = 8, time = 10 },
        reload = { lead = 3, gp = 2, cap = 1, bench = 3 },
        anchor = "ak74_ammo", lootChance = 0.25, lootQty = { 4, 10 }, boxQty = 15, boxMass = 75,
        shopQty = 40, shopCaps = 50, shopWeight = 25, traderQty = 300, traderMult = 3,
        en = { "9x39mm SP-6 Subsonic", "Heavy subsonic armor-piercing 9x39mm cartridge designed for the integrally suppressed VSS Vintorez, AS Val, SR-3M Vikhr, 9A-91, and VSK-94.", "9x39mm Shell", "Spent 9x39mm lacquered steel casing." },
        ru = { "Патрон 9x39 мм СП-6", "Дозвуковой бронебойный специальный патрон калибра 9x39 мм для ВСС «Винторез», АС «Вал», СР-3М «Вихрь», 9А-91 и ВСК-94.", "Гильза 9x39 мм", "Стреляная стальная гильза 9x39 мм." },
        vi = { "Đạn 9x39mm SP-6 Cận Âm", "Đạn cận âm xuyên giáp 9x39mm chuyên dụng cho súng bắn tỉa giảm thanh VSS Vintorez, AS Val, SR-3M Vikhr, 9A-91 và VSK-94.", "Vỏ đạn 9x39mm", "Vỏ thép 9x39mm đã bắn." },
    },
    -- [14] 7.62x54mmR LPS (`mosin_ammo` + `mosin_shell` vanilla)
    {
        ammoId = "mosin_ammo", shellId = "mosin_shell", reloadId = "mosin_ammo", craftId = "mosin_ammo_batch",
        isVanillaAmmo = true, isVanillaShell = true, customIcon = false, keepVanillaCore = true,
        rank = 3, weight = 25, shellWeight = 9, costAfterDeath = 5, worth = 20,
        batch = { qty = 6, lead = 18, gp = 14, cap = 6, mat = "scrap_metal", matQty = 3, bench = 2, exp = 10, time = 10 },
        en = { "7.62x54mmR LPS", "Full-power rimmed Russian 7.62x54mmR rifle & machine-gun cartridge fired by the Mosin-Nagant, SVT-40, SVD Dragunov, SVU, SVK, DP-27, Maxim, RP-46, PKM, and GShG-7.62.", "7.62x54mmR Shell", "Spent rimmed 7.62x54mmR brass/bimetallic casing." },
        ru = { "Патрон 7,62x54 мм R ЛПС", "Мощный винтовочно-пулемётный патрон 7,62x54 мм R для винтовки Мосина, СВТ-40, СВД, СВУ, СВК, ДП-27, Максима, РП-46, ПКМ и ГШГ-7,62.", "Гильза 7,62x54 мм R", "Стреляная фланцевая гильза 7,62x54 мм R." },
        vi = { "Đạn 7.62x54mmR LPS", "Đạn súng trường & đại liên có vành 7.62x54mmR uy lực lớn dùng cho Mosin-Nagant, SVT-40, SVD Dragunov, SVU, SVK, DP-27, Maxim, RP-46, PKM và GShG-7.62.", "Vỏ đạn 7.62x54mmR", "Vỏ đạn có vành 7.62x54mmR đã bắn." },
    },
    -- [15] 10.75x58mmR Berdan (`ammo_1075x58r`)
    {
        ammoId = "ammo_1075x58r", shellId = "shell_1075x58r", reloadId = "ammo_1075x58r_reload", craftId = "ammo_1075x58r",
        customIcon = true,
        rank = 2, weight = 39, shellWeight = 13, costAfterDeath = 4, worth = 18,
        disGive = { { "gunpowder", 3 }, { "capsule", 1 } },
        batch = { qty = 6, lead = 24, gp = 14, cap = 6, mat = "scrap_metal", matQty = 2, bench = 1, exp = 6, time = 10 },
        reload = { lead = 4, gp = 2, cap = 1, bench = 1 },
        anchor = "mosin_ammo", lootChance = 0.24, lootQty = { 3, 8 }, boxQty = 12, boxMass = 65,
        shopQty = 30, shopCaps = 35, shopWeight = 22, traderQty = 180, traderMult = 2,
        en = { "10.75x58mmR Berdan (.42 Berdan)", "Imperial Russian 4.2-line black-powder rimmed brass cartridge with a heavy paper-patched lead bullet for the Berdan II M1870 single-shot rifle.", "10.75x58mmR Berdan Shell", "Antique long rimmed 10.75x58mmR brass casing." },
        ru = { "Патрон 10,75x58 мм R Бердана", "Четырёхлинейный дымный винтовочный патрон с обёрнутой бумагой свинцовой пулей для однозарядной винтовки Бердана №2 обр. 1870 г.", "Гильза 10,75x58 мм R", "Длинная старинная латунная гильза 10,75x58 мм R." },
        vi = { "Đạn 10.75x58mmR Berdan (.42)", "Đạn thuốc súng đen có vành cỡ 10.75x58mmR đầu chì quấn giấy cổ điển của Đế quốc Nga dành cho súng trường phát một Berdan II M1870.", "Vỏ đạn 10.75x58mmR Berdan", "Vỏ đồng dài cổ 10.75x58mmR đã bắn." },
    },

    -- =========================================================================
    -- MOD & SEASONAL CALIBERS (Automatically HIDDEN when no active gun uses them,
    -- and SHOWN NORMALLY as soon as a matching weapon mod or owned gun is active!)
    -- =========================================================================

    -- [16] .45 ACP (`ammo_45_acp` — shared with nato_us_arsenal)
    {
        ammoId = "ammo_45_acp", shellId = "shell_45_acp", reloadId = "ammo_45_acp_reload", craftId = "ammo_45_acp",
        customIcon = true,
        rank = 3, weight = 21, shellWeight = 6, costAfterDeath = 5, worth = 15,
        disGive = { { "gunpowder", 2 }, { "capsule", 1 } },
        batch = { qty = 10, lead = 20, gp = 10, cap = 10, mat = "scrap_metal", matQty = 2, bench = 2, exp = 6, time = 9 },
        reload = { lead = 2, gp = 1, cap = 1, bench = 2 },
        anchor = "tt_ammo", lootChance = 0.25, lootQty = { 5, 14 }, boxQty = 20, boxMass = 75,
        shopQty = 50, shopCaps = 45, shopWeight = 24, traderQty = 300, traderMult = 3,
        en = { ".45 ACP (11.43x23mm)", "Heavy subsonic American .45 Automatic Colt Pistol cartridge for the M1911A1, HK UMP-45, KRISS Vector, and M1928/M1A1 Thompson.", ".45 ACP Shell", "Spent .45 ACP brass casing." },
        ru = { "Патрон .45 ACP (11,43x23 мм)", "Крупнокалиберный пистолетный патрон .45 ACP для M1911A1, UMP-45, KRISS Vector и пистолетов-пулемётов Томпсона.", "Гильза .45 ACP", "Стреляная латунная гильза .45 ACP." },
        vi = { "Đạn .45 ACP (11.43x23mm)", "Đạn cận âm đầu lớn .45 ACP của Mỹ dùng cho M1911A1, HK UMP-45, KRISS Vector và tiểu liên Thompson.", "Vỏ đạn .45 ACP", "Vỏ đồng .45 ACP đã bắn." },
    },
    -- [17] .357 Magnum (`ammo_357_magnum` — shared with nato_us_arsenal)
    {
        ammoId = "ammo_357_magnum", shellId = "shell_357_magnum", reloadId = "ammo_357_magnum_reload", craftId = "ammo_357_magnum",
        customIcon = true,
        rank = 4, weight = 16, shellWeight = 5, costAfterDeath = 5, worth = 20,
        disGive = { { "gunpowder", 2 }, { "capsule", 1 } },
        batch = { qty = 8, lead = 16, gp = 10, cap = 8, mat = "scrap_metal", matQty = 2, bench = 2, exp = 7, time = 9 },
        reload = { lead = 2, gp = 2, cap = 1, bench = 2 },
        anchor = "tt_ammo", lootChance = 0.22, lootQty = { 4, 12 }, boxQty = 18, boxMass = 65,
        shopQty = 40, shopCaps = 45, shopWeight = 24, traderQty = 220, traderMult = 3,
        en = { ".357 Magnum (9x33mmR)", "High-pressure rimmed magnum revolver cartridge for the Colt Python and heavy custom hunting revolvers.", ".357 Magnum Shell", "Spent .357 Magnum rimmed brass casing." },
        ru = { "Патрон .357 Magnum", "Мощный револьверный патрон магнум-класса (9x33 мм R) для револьвера Colt Python и тяжёлых охотничьих револьверов.", "Гильза .357 Magnum", "Стреляная гильза .357 Magnum." },
        vi = { "Đạn .357 Magnum (9x33mmR)", "Đạn súng lục ổ quay áp suất cao .357 Magnum dùng cho Colt Python và các dòng súng ổ quay săn bắn hạng nặng.", "Vỏ đạn .357 Magnum", "Vỏ đồng .357 Magnum đã bắn." },
    },
    -- [18] 5.7x28mm FN (`ammo_57x28_nato` — shared with nato_us_arsenal)
    {
        ammoId = "ammo_57x28_nato", shellId = "shell_57x28_nato", reloadId = "ammo_57x28_nato_reload", craftId = "ammo_57x28_nato",
        customIcon = true,
        rank = 4, weight = 7, shellWeight = 3, costAfterDeath = 5, worth = 22,
        disGive = { { "gunpowder", 1 }, { "capsule", 1 } },
        batch = { qty = 12, lead = 12, gp = 10, cap = 12, mat = "steel", matQty = 1, bench = 3, exp = 8, time = 10 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 3 },
        anchor = "ak74_ammo", lootChance = 0.22, lootQty = { 6, 16 }, boxQty = 25, boxMass = 65,
        shopQty = 60, shopCaps = 50, shopWeight = 25, traderQty = 280, traderMult = 3,
        en = { "5.7x28mm FN SS190", "High-velocity armor-piercing PDW cartridge developed by FN Herstal for the FN P90 and FN Five-seveN.", "5.7x28mm FN Shell", "Spent bottlenecked 5.7x28mm brass casing." },
        ru = { "Патрон 5,7x28 мм FN SS190", "Высокоскоростной бронебойный патрон PDW от FN Herstal для пистолета-пулемёта FN P90 и пистолета Five-seveN.", "Гильза 5,7x28 мм", "Стреляная гильза 5,7x28 мм." },
        vi = { "Đạn 5.7x28mm FN SS190", "Đạn PDW xuyên giáp sơ tốc cao của FN Herstal dành cho tiểu liên FN P90 và súng ngắn FN Five-seveN.", "Vỏ đạn 5.7x28mm FN", "Vỏ đồng cổ chai 5.7x28mm đã bắn." },
    },
    -- [19] 12/70 Rifled Slug (`ammo_12g_nato` — shared with nato_us_arsenal & ru_civilian_arsenal)
    {
        ammoId = "ammo_12g_nato", shellId = "shell_12g_nato", reloadId = "ammo_12g_nato_reload", craftId = "ammo_12g_nato",
        customIcon = true,
        rank = 4, weight = 42, shellWeight = 9, costAfterDeath = 6, worth = 28,
        disGive = { { "gunpowder", 3 }, { "capsule", 1 } },
        batch = { qty = 6, lead = 20, gp = 14, cap = 6, mat = "steel", matQty = 1, bench = 3, exp = 9, time = 10 },
        reload = { lead = 3, gp = 2, cap = 1, bench = 3 },
        anchor = "shotgun_ammo", lootChance = 0.24, lootQty = { 3, 8 }, boxQty = 12, boxMass = 65,
        shopQty = 30, shopCaps = 45, shopWeight = 25, traderQty = 180, traderMult = 3,
        en = { "12x70mm AP-20 Rifled Slug", "Armor-piercing 12-gauge solid slug load for tactical shotguns including Mossberg 590A1, Benelli M4, and Baikal MP-155.", "12x70mm Tactical Slug Hull", "Spent 12-gauge high-brass tactical hull." },
        ru = { "Патрон 12x70 мм Пуля AP-20", "Бронебойный пулевой патрон 12-го калибра для тактических дробовиков Mossberg 590A1, Benelli M4 и МР-155.", "Гильза 12x70 мм (Пулевая)", "Стреляная тактическая гильза 12-го калибра." },
        vi = { "Đạn độc 12x70mm Slug AP-20", "Đạn chì nguyên khối xuyên giáp 12-gauge tầm xa dành cho Mossberg 590A1, Benelli M4 và Baikal MP-155.", "Vỏ đạn 12x70mm Slug", "Vỏ đạn 12-gauge đế cao đã bắn." },
    },
    -- [20] 5.56x45mm NATO (`ammo_556x45_nato` — shared with nato_us_arsenal & ru_civilian_arsenal)
    {
        ammoId = "ammo_556x45_nato", shellId = "shell_556x45_nato", reloadId = "ammo_556x45_nato_reload", craftId = "ammo_556x45_nato",
        customIcon = true,
        rank = 4, weight = 13, shellWeight = 6, costAfterDeath = 6, worth = 22,
        disGive = { { "gunpowder", 2 }, { "capsule", 1 } },
        batch = { qty = 10, lead = 15, gp = 12, cap = 10, mat = "steel", matQty = 1, bench = 3, exp = 9, time = 10 },
        reload = { lead = 2, gp = 2, cap = 1, bench = 3 },
        anchor = "ak74_ammo", lootChance = 0.28, lootQty = { 5, 15 }, boxQty = 20, boxMass = 75,
        shopQty = 60, shopCaps = 55, shopWeight = 25, traderQty = 320, traderMult = 3,
        en = { "5.56x45mm NATO (M855A1)", "Standard NATO intermediate rifle cartridge chambered for the M4A1, M16A4, HK416D, Steyr AUG A3, M249 SAW, HK G36C, and ADAR 2-15.", "5.56x45mm NATO Shell", "Spent 5.56x45mm NATO brass casing." },
        ru = { "Патрон 5,56x45 мм НАТО (M855A1)", "Стандартный промежуточный патрон НАТО для M4A1, M16A4, HK416D, Steyr AUG A3, M249 SAW, HK G36C и ADAR 2-15.", "Гильза 5,56x45 мм НАТО", "Стреляная латунная гильза 5,56x45 мм." },
        vi = { "Đạn 5.56x45mm NATO (M855A1)", "Đạn súng trường tấn công chuẩn NATO dùng cho M4A1, M16A4, HK416D, Steyr AUG A3, M249 SAW, HK G36C và ADAR 2-15.", "Vỏ đạn 5.56x45mm NATO", "Vỏ đồng 5.56x45mm NATO đã bắn." },
    },
    -- [21] 7.62x51mm NATO (`ammo_762x51_nato` — shared with nato_us_arsenal & ru_civilian_arsenal)
    {
        ammoId = "ammo_762x51_nato", shellId = "shell_762x51_nato", reloadId = "ammo_762x51_nato_reload", craftId = "ammo_762x51_nato",
        customIcon = true,
        rank = 5, weight = 25, shellWeight = 11, costAfterDeath = 7, worth = 30,
        disGive = { { "gunpowder", 3 }, { "capsule", 1 } },
        batch = { qty = 8, lead = 18, gp = 14, cap = 8, mat = "steel", matQty = 1, bench = 3, exp = 11, time = 11 },
        reload = { lead = 2, gp = 2, cap = 1, bench = 3 },
        anchor = "mosin_ammo", lootChance = 0.25, lootQty = { 4, 10 }, boxQty = 16, boxMass = 70,
        shopQty = 40, shopCaps = 60, shopWeight = 26, traderQty = 220, traderMult = 3,
        en = { "7.62x51mm NATO (.308 Win)", "Full-power NATO battle rifle & sniper cartridge for the FN SCAR-H, Mk 14 EBR, M24 SWS, FN M240B, M60, Walther WA 2000, ORSIS T-5000M, and Lobaev DVL-10.", "7.62x51mm NATO Shell", "Spent 7.62x51mm NATO brass casing." },
        ru = { "Патрон 7,62x51 мм НАТО (.308 Win)", "Винтовочно-пулемётный патрон НАТО для SCAR-H, Mk 14 EBR, M24, M240B, M60, WA 2000, ОРСИС Т-5000М и ДВЛ-10.", "Гильза 7,62x51 мм НАТО", "Стреляная латунная гильза 7,62x51 мм." },
        vi = { "Đạn 7.62x51mm NATO (.308 Win)", "Đạn súng trường chiến đấu & bắn tỉa chuẩn NATO dùng cho SCAR-H, Mk 14 EBR, M24, M240B, M60, WA 2000, ORSIS T-5000M và DVL-10.", "Vỏ đạn 7.62x51mm NATO", "Vỏ đồng 7.62x51mm NATO đã bắn." },
    },
    -- [22] .50 BMG / 12.7x99mm NATO (`ammo_50_bmg_m21` — shared with ak50_m21 & nato_us_arsenal)
    {
        ammoId = "ammo_50_bmg_m21", shellId = "shell_50_bmg_m21", reloadId = "ammo_50_bmg_m21_reload", craftId = "ammo_50_bmg_m21",
        customIcon = true,
        rank = 5, weight = 110, shellWeight = 55, costAfterDeath = 10, worth = 65,
        disGive = { { "gunpowder", 4 }, { "capsule", 1 } },
        batch = { qty = 4, lead = 20, gp = 20, cap = 4, mat = "steel", matQty = 2, bench = 4, exp = 16, time = 15 },
        reload = { lead = 4, gp = 4, cap = 1, bench = 4 },
        anchor = "mosin_ammo", lootChance = 0.16, lootQty = { 2, 5 }, boxQty = 8, boxMass = 50,
        shopQty = 15, shopCaps = 75, shopWeight = 27, traderQty = 60, traderMult = 3,
        en = { ".50 BMG (12.7x99mm NATO)", "Anti-materiel heavy machine-gun and sniper cartridge fired by the AK-50, Barrett M82A1, and Big Fifty.", ".50 BMG Shell", "Massive spent 12.7x99mm NATO brass casing." },
        ru = { "Патрон .50 BMG (12,7x99 мм НАТО)", "Крупнокалиберный антиматериальный патрон 12,7x99 мм НАТО для винтовок АК-50 и Barrett M82A1.", "Гильза .50 BMG", "Крупнокалиберная стреляная латунная гильза 12,7x99 мм." },
        vi = { "Đạn .50 BMG (12.7x99mm NATO)", "Đạn bắn tỉa công phá hạng nặng 12.7x99mm NATO dùng cho AK-50, Barrett M82A1 và Big Fifty.", "Vỏ đạn .50 BMG", "Vỏ đồng 12.7x99mm cỡ đại đã bắn." },
    },
    -- [23] 40x46mm HE Grenade (`ammo_40x46_he` — shared with nato_us_arsenal)
    {
        ammoId = "ammo_40x46_he", shellId = "shell_40x46_he", reloadId = "ammo_40x46_he_reload", craftId = "ammo_40x46_he",
        customIcon = true,
        rank = 5, weight = 230, shellWeight = 48, costAfterDeath = 18, worth = 120,
        disGive = { { "plastic_explosives", 1 }, { "aluminium", 1 } },
        batch = { qty = 2, lead = 6, gp = 16, cap = 2, mat = "plastic_explosives", matQty = 2, bench = 4, exp = 25, time = 18 },
        reload = { lead = 2, gp = 6, cap = 1, mat = "plastic_explosives", matQty = 1, bench = 4 },
        anchor = "mosin_ammo", lootChance = 0.10, lootQty = { 1, 3 }, boxQty = 4, boxMass = 35,
        shopQty = 8, shopCaps = 85, shopWeight = 28, traderQty = 24, traderMult = 3,
        en = { "40x46mm M406 HE Grenade", "Low-velocity 40x46mm high-explosive fragmentation grenade round for the M79 Thumper and Milkor M32 MGL.", "40x46mm Aluminium Casing", "Spent 40x46mm high-low propulsion aluminium shell." },
        ru = { "Выстрел 40x46 мм M406 ОФ", "Осколочно-фугасный 40-мм гранатомётный выстрел для M79 и револьверного гранатомёта Milkor M32.", "Гильза 40x46 мм", "Стреляная алюминиевая гильза 40x46 мм." },
        vi = { "Đạn phóng lựu 40x46mm M406 HE", "Đạn lựu nổ phá mảnh 40x46mm dùng cho súng phóng lựu M79 Thumper và Milkor M32 MGL.", "Vỏ đạn 40x46mm", "Vỏ nhôm 40x46mm đã bắn." },
    },
    -- [24] 5.45x39mm 7N40 AP (`ammo_545x39_7n40` — shared with ru_civilian_arsenal)
    {
        ammoId = "ammo_545x39_7n40", shellId = "shell_545x39_7n40", reloadId = "ammo_545x39_7n40_reload", craftId = "ammo_545x39_7n40",
        customIcon = true,
        rank = 4, weight = 11, shellWeight = 5, costAfterDeath = 6, worth = 24,
        disGive = { { "gunpowder", 2 }, { "capsule", 1 } },
        batch = { qty = 8, lead = 12, gp = 12, cap = 8, mat = "steel", matQty = 1, bench = 3, exp = 10, time = 10 },
        reload = { lead = 2, gp = 2, cap = 1, bench = 3 },
        anchor = "ak74_ammo", lootChance = 0.20, lootQty = { 4, 12 }, boxQty = 16, boxMass = 65,
        shopQty = 45, shopCaps = 55, shopWeight = 25, traderQty = 220, traderMult = 3,
        en = { "5.45x39mm 7N40 Improved AP", "Modernized Russian match-grade armor-piercing 5.45x39mm load for custom precision carbines (CGNL NL545, SAG AK-545).", "5.45x39mm 7N40 Shell", "Spent 5.45x39mm precision steel casing." },
        ru = { "Патрон 5,45x39 мм 7Н40 БП", "Улучшенный бронебойный патрон повышенной кучности 5,45x39 мм 7Н40 для кастомных карабинов NL545 и SAG AK-545.", "Гильза 5,45x39 мм 7Н40", "Стреляная гильза 5,45x39 мм 7Н40." },
        vi = { "Đạn 5.45x39mm 7N40 Xuyên Giáp", "Đạn 5.45x39mm 7N40 xuyên giáp độ chính xác cao thế hệ mới dành cho các dòng súng độ CGNL NL545 và SAG AK-545.", "Vỏ đạn 5.45x39mm 7N40", "Vỏ thép 5.45x39mm 7N40 đã bắn." },
    },
    -- [25] 7.62x39mm MAI AP (`ammo_762x39_bp` — shared with ru_civilian_arsenal)
    {
        ammoId = "ammo_762x39_bp", shellId = "shell_762x39_bp", reloadId = "ammo_762x39_bp_reload", craftId = "ammo_762x39_bp",
        customIcon = true,
        rank = 4, weight = 16, shellWeight = 7, costAfterDeath = 7, worth = 28,
        disGive = { { "gunpowder", 2 }, { "capsule", 1 } },
        batch = { qty = 8, lead = 14, gp = 14, cap = 8, mat = "steel", matQty = 1, bench = 3, exp = 11, time = 10 },
        reload = { lead = 2, gp = 2, cap = 1, bench = 3 },
        anchor = "ak74_ammo", lootChance = 0.20, lootQty = { 4, 12 }, boxQty = 16, boxMass = 65,
        shopQty = 45, shopCaps = 60, shopWeight = 25, traderQty = 200, traderMult = 3,
        en = { "7.62x39mm MAI AP", "Experimental tungsten-carbide armor-piercing 7.62x39mm cartridge for custom rifles (CMMG Mk47 Mutant, CGNL NL47, RD-704).", "7.62x39mm MAI AP Shell", "Spent 7.62x39mm brass/steel casing." },
        ru = { "Патрон 7,62x39 мм MAI AP", "Экспериментальный бронебойный патрон 7,62x39 мм с вольфрамовым сердечником для Mk47 Mutant, NL47 и RD-704.", "Гильза 7,62x39 мм MAI AP", "Стреляная гильза 7,62x39 мм MAI AP." },
        vi = { "Đạn 7.62x39mm MAI AP", "Đạn 7.62x39mm lõi hợp kim vonfram xuyên giáp cao cấp dùng cho CMMG Mk47 Mutant, CGNL NL47 và RD-704.", "Vỏ đạn 7.62x39mm MAI AP", "Vỏ đạn 7.62x39mm MAI AP đã bắn." },
    },
    -- [26] .366 TKM AP-M (`ammo_366_tkm_ap` — shared with ru_civilian_arsenal)
    {
        ammoId = "ammo_366_tkm_ap", shellId = "shell_366_tkm_ap", reloadId = "ammo_366_tkm_ap_reload", craftId = "ammo_366_tkm_ap",
        customIcon = true,
        rank = 3, weight = 19, shellWeight = 8, costAfterDeath = 5, worth = 18,
        disGive = { { "gunpowder", 2 }, { "capsule", 1 } },
        batch = { qty = 8, lead = 16, gp = 10, cap = 8, mat = "scrap_metal", matQty = 2, bench = 2, exp = 7, time = 9 },
        reload = { lead = 2, gp = 2, cap = 1, bench = 2 },
        anchor = "shotgun_ammo", lootChance = 0.22, lootQty = { 5, 14 }, boxQty = 18, boxMass = 70,
        shopQty = 50, shopCaps = 45, shopWeight = 24, traderQty = 250, traderMult = 2,
        en = { ".366 TKM AP-M (9.5x38mm)", "Russian civilian Lancaster/Paradox heavy armor-piercing cartridge necked up from 7.62x39mm for the Molot VPO-209 and VPO-215 Gornostay.", ".366 TKM Shell", "Spent .366 TKM tapered steel casing." },
        ru = { "Патрон .366 ТКМ БП-М", "Тяжёлый российский патрон 9,5x38 мм (.366 ТКМ) с бронебойной пулей для карабинов ВПО-209 и ВПО-215 «Горностай».", "Гильза .366 ТКМ", "Стреляная гильза .366 ТКМ." },
        vi = { "Đạn .366 TKM AP-M (9.5x38mm)", "Đạn săn bán khương tuyến cỡ 9.5x38mm (.366 TKM) xuyên giáp của Nga dùng cho súng Molot VPO-209 và VPO-215 Gornostay.", "Vỏ đạn .366 TKM", "Vỏ thép .366 TKM đã bắn." },
    },
    -- [27] 5.8x42mm DBP87 (`ammo_58x42` — PLA firearms)
    {
        ammoId = "ammo_58x42", shellId = "shell_58x42", reloadId = "ammo_58x42_reload", craftId = "ammo_58x42",
        customIcon = true,
        rank = 4, weight = 13, shellWeight = 6, costAfterDeath = 6, worth = 22,
        disGive = { { "gunpowder", 2 }, { "capsule", 1 } },
        batch = { qty = 10, lead = 14, gp = 11, cap = 10, mat = "steel", matQty = 1, bench = 3, exp = 8, time = 10 },
        reload = { lead = 2, gp = 2, cap = 1, bench = 3 },
        anchor = "ak74_ammo", lootChance = 0.20, lootQty = { 5, 14 }, boxQty = 18, boxMass = 65,
        shopQty = 50, shopCaps = 50, shopWeight = 25, traderQty = 240, traderMult = 3,
        en = { "5.8x42mm DBP10 / DBP87", "High-velocity Chinese intermediate service cartridge in a brown-lacquered steel case for the QSZ-92, QCW-05, QBZ-95-1, QBZ-191, QBU-88 DMR, and QJB-95-1 LMG.", "5.8x42mm Shell", "Spent 5.8x42mm brown-lacquered steel casing." },
        ru = { "Патрон 5,8x42 мм DBP10 / DBP87", "Высокоскоростной китайский промежуточный патрон 5,8x42 мм для пистолета QSZ-92, ПП QCW-05, автоматов QBZ-95-1 и QBZ-191, винтовки QBU-88 и пулемёта QJB-95-1.", "Гильза 5,8x42 мм", "Стреляная стальная гильза 5,8x42 мм." },
        vi = { "Đạn 5.8x42mm DBP10 / DBP87", "Đạn súng trường tiêu chuẩn 5.8x42mm vỏ thép phủ sơn nâu của TQ dùng cho QSZ-92, QCW-05, QBZ-95-1, QBZ-191, bắn tỉa QBU-88 và trung liên QJB-95-1.", "Vỏ đạn 5.8x42mm", "Vỏ thép 5.8x42mm đã bắn." },
    },
    -- [28] 12.7x108mm B-32 (`ammo_127x108` — Soviet/PLA heavy AMR & HMG)
    {
        ammoId = "ammo_127x108", shellId = "shell_127x108", reloadId = "ammo_127x108_reload", craftId = "ammo_127x108",
        customIcon = true,
        rank = 5, weight = 132, shellWeight = 62, costAfterDeath = 12, worth = 70,
        disGive = { { "gunpowder", 5 }, { "capsule", 1 } },
        batch = { qty = 4, lead = 22, gp = 22, cap = 4, mat = "steel", matQty = 2, bench = 4, exp = 18, time = 15 },
        reload = { lead = 4, gp = 5, cap = 1, bench = 4 },
        anchor = "mosin_ammo", lootChance = 0.14, lootQty = { 2, 5 }, boxQty = 6, boxMass = 45,
        shopQty = 15, shopCaps = 75, shopWeight = 27, traderQty = 55, traderMult = 3,
        en = { "12.7x108mm B-32 API", "Massive Soviet 12.7x108mm armor-piercing incendiary anti-materiel cartridge with a black-over-red projectile tip for the SBT-12M7, KSVK/Ulcer, and QBU-10 12.7mm rifles.", "12.7x108mm Shell", "Huge spent 12.7x108mm bimetallic casing." },
        ru = { "Патрон 12,7x108 мм Б-32 БЗ", "Крупнокалиберный бронебойно-зажигательный патрон 12,7x108 мм для антиматериальных винтовок SBT-12M7, КСВК и QBU-10.", "Гильза 12,7x108 мм", "Массивная стреляная гильза 12,7x108 мм." },
        vi = { "Đạn 12.7x108mm B-32 Xuyên Cháy", "Đạn đại liên & bắn tỉa công phá 12.7x108mm đầu đen-đỏ xuyên giáp gây cháy dùng cho súng bắn tỉa công phá SBT-12M7 và QBU-10.", "Vỏ đạn 12.7x108mm", "Vỏ đạn 12.7x108mm khổng lồ đã bắn." },
    },
    -- [29] .338 Lapua Magnum (`ammo_338_lapua`)
    {
        ammoId = "ammo_338_lapua", shellId = "shell_338_lapua", reloadId = "ammo_338_lapua_reload", craftId = "ammo_338_lapua",
        customIcon = true,
        rank = 5, weight = 44, shellWeight = 19, costAfterDeath = 9, worth = 48,
        disGive = { { "gunpowder", 4 }, { "capsule", 1 } },
        batch = { qty = 5, lead = 18, gp = 16, cap = 5, mat = "steel", matQty = 1, bench = 4, exp = 14, time = 12 },
        reload = { lead = 3, gp = 3, cap = 1, bench = 4 },
        anchor = "mosin_ammo", lootChance = 0.16, lootQty = { 3, 7 }, boxQty = 10, boxMass = 55,
        shopQty = 20, shopCaps = 65, shopWeight = 26, traderQty = 90, traderMult = 3,
        en = { ".338 Lapua Magnum (8.6x70mm)", "Dedicated extreme-long-range rimless bottlenecked sniper cartridge built for the Accuracy International AWM and precision .338 rifles.", ".338 Lapua Magnum Shell", "Spent 8.6x70mm heavy-wall brass sniper casing." },
        ru = { "Патрон .338 Lapua Magnum (8,6x70 мм)", "Высокоточный дальнобойный снайперский патрон 8,6x70 мм для винтовок Accuracy International AWM.", "Гильза .338 Lapua Magnum", "Стреляная толстостенная латунная гильза 8,6x70 мм." },
        vi = { "Đạn .338 Lapua Magnum (8.6x70mm)", "Đạn bắn tỉa siêu xa chuyên dụng 8.6x70mm dành cho súng bắn tỉa Accuracy International AWM và các dòng súng .338.", "Vỏ đạn .338 Lapua Magnum", "Vỏ đồng dày 8.6x70mm đã bắn." },
    },
    -- [30] .22 Long Rifle (`ammo_22_lr`)
    {
        ammoId = "ammo_22_lr", shellId = "shell_22_lr", reloadId = "ammo_22_lr_reload", craftId = "ammo_22_lr",
        customIcon = true,
        rank = 2, weight = 4, shellWeight = 1, costAfterDeath = 2, worth = 5,
        disGive = { { "gunpowder", 1 } },
        batch = { qty = 20, lead = 12, gp = 4, cap = 6, mat = "scrap_metal", matQty = 1, bench = 1, exp = 3, time = 6 },
        reload = { lead = 1, gp = 1, cap = 1, bench = 1 },
        anchor = "tt_ammo", lootChance = 0.25, lootQty = { 10, 25 }, boxQty = 40, boxMass = 80,
        shopQty = 100, shopCaps = 25, shopWeight = 19, traderQty = 600, traderMult = 2,
        en = { ".22 Long Rifle (5.6x15mmR)", "Lightweight rimfire target and small-game cartridge with minimal recoil, fired by precision match pistols and .22 rifles.", ".22 LR Rimfire Shell", "Tiny spent 5.6x15mmR rimfire brass casing." },
        ru = { "Патрон .22 LR (5,6x15 мм R)", "Малокалиберный патрон кольцевого воспламенения 5,6 мм для спортивных пистолетов Марголина и мелкокалиберных винтовок.", "Гильза .22 LR", "Маленькая стреляная латунная гильза 5,6 мм." },
        vi = { "Đạn thể thao .22 LR (5.6x15mmR)", "Đạn lửa vành cỡ nhỏ 5.6mm độ giật cực thấp dùng cho súng ngắn bắn bia thể thao Margolin và súng trường .22.", "Vỏ đạn .22 LR", "Vỏ đồng nhỏ 5.6x15mmR đã bắn." },
    },
    -- [31] 4.73x33mm DM11 Caseless (`ammo_473x33_caseless` — HK G11)
    {
        ammoId = "ammo_473x33_caseless", shellId = nil, reloadId = nil, craftId = "ammo_473x33_caseless",
        customIcon = true,
        rank = 5, weight = 5, shellWeight = 0, costAfterDeath = 7, worth = 28,
        disGive = { { "gunpowder", 2 }, { "capsule", 1 } },
        batch = { qty = 12, lead = 12, gp = 16, cap = 12, mat = "glue_tag", matQty = 1, bench = 4, exp = 12, time = 12 },
        anchor = "ak74_ammo", lootChance = 0.16, lootQty = { 6, 16 }, boxQty = 24, boxMass = 55,
        shopQty = 60, shopCaps = 60, shopWeight = 26, traderQty = 200, traderMult = 3,
        en = { "4.73x33mm DM11 Caseless", "Experimental German rectangular solid-propellant caseless cartridge with a telescoped bullet for the HK G11 ('Horizon') bullpup rifle. Leaves zero spent brass.", nil, nil },
        ru = { "Безгильзовый патрон 4,73x33 мм DM11", "Экспериментальный прямоугольный безгильзовый боеприпас из прессованного метательного заряда для автомата HK G11 («Горизонт»).", nil, nil },
        vi = { "Đạn không vỏ 4.73x33mm DM11", "Đạn khối thuốc phóng rắn hình hộp chữ nhật không vỏ đạn độc đáo của Đức dành cho súng trường HK G11 ('Horizon'). Không rơi vỏ sau khi bắn.", nil, nil },
    },
}

-- =============================================================================
-- 2. COMPLETE REAL-WORLD RE-CHAMBERING MAP (Vanilla + Seasonal Firearms)
-- =============================================================================
-- Format: weapon_id = { ammo_id, shell_id_or_false } (shot count preserved from weapon entry!)
local VANILLA_WEAPON_CHAMBERS = {
    -- 9x18mm Makarov
    pm                     = { "pm_ammo", "pm_shell" },
    pm_bronze              = { "pm_ammo", "pm_shell" },
    pm_dual                = { "pm_ammo", "pm_shell" },
    pm_award               = { "pm_ammo", "pm_shell" },
    pm_award_dual          = { "pm_ammo", "pm_shell" },
    pm_broken              = { "pm_ammo", "pm_shell" },
    pb                     = { "pm_ammo", "pm_shell" },
    pb_dual                = { "pm_ammo", "pm_shell" },
    aps                    = { "pm_ammo", "pm_shell" },
    aps_dual               = { "pm_ammo", "pm_shell" },
    aps_broken             = { "pm_ammo", "pm_shell" },

    -- 7.62x25mm Tokarev
    tt                     = { "tt_ammo", "tt_shell" },
    tt_dual                = { "tt_ammo", "tt_shell" },
    tt_broken              = { "tt_ammo", "tt_shell" },
    pps                    = { "tt_ammo", "tt_shell" },
    pps_broken             = { "tt_ammo", "tt_shell" },
    ppsh                   = { "tt_ammo", "tt_shell" },
    ppsh_broken            = { "tt_ammo", "tt_shell" },

    -- 7.62x38mmR Nagant
    nagant                 = { "nagant_ammo", "nagant_shell" },
    nagant_dual            = { "nagant_ammo", "nagant_shell" },
    nagant_award           = { "nagant_ammo", "nagant_shell" },
    nagant_award_dual      = { "nagant_ammo", "nagant_shell" },
    nagant_broken          = { "nagant_ammo", "nagant_shell" },

    -- 7.63x25mm Mauser
    mauser                 = { "ammo_763x25_mauser", "shell_763x25_mauser" },
    mauser_dual            = { "ammo_763x25_mauser", "shell_763x25_mauser" },

    -- .32 ACP (7.65x17mmSR Browning)
    scorpion_pistol        = { "ammo_32_acp", "shell_32_acp" },
    scorpion_pistol_dual   = { "ammo_32_acp", "shell_32_acp" },

    -- 9x19mm Parabellum
    mp40                   = { "ammo_9x19_nato", "shell_9x19_nato" },

    -- .50 Action Express
    desert_eagle           = { "ammo_50_ae", "shell_50_ae" },
    desert_eagle_dual      = { "ammo_50_ae", "shell_50_ae" },
    desert_eagle_gold      = { "ammo_50_ae", "shell_50_ae" },
    desert_eagle_gold_dual = { "ammo_50_ae", "shell_50_ae" },
    desert_eagle_gold_broken = { "ammo_50_ae", false },

    -- 12.7x55mm STs-130 (RSh-12 "Armorpiercer")
    armorpiercer           = { "ammo_127x55_ps12b", "shell_127x55" },
    armorpiercer_dual      = { "ammo_127x55_ps12b", "shell_127x55" },

    -- 12x70mm Buckshot (12 Gauge)
    izh                    = { "shotgun_ammo", "shotgun_shell" },
    izh_short              = { "shotgun_ammo", "shotgun_shell" },
    izh_broken             = { "shotgun_ammo", "shotgun_shell" },
    toz                    = { "shotgun_ammo", "shotgun_shell" },
    toz_short              = { "shotgun_ammo", "shotgun_shell" },
    toz_broken             = { "shotgun_ammo", "shotgun_shell" },
    toz87                  = { "shotgun_ammo", "shotgun_shell" },
    toz87_short            = { "shotgun_ammo", "shotgun_shell" },
    mc255                  = { "shotgun_ammo", "shotgun_shell" },
    mc255_short            = { "shotgun_ammo", "shotgun_shell" },
    saiga                  = { "shotgun_ammo", "shotgun_shell" },
    pepperbox              = { "shotgun_ammo", "shotgun_shell" },

    -- 23x75mmR (KS-23 4-Gauge)
    ks23                   = { "ammo_23x75r", "shell_23x75r" },

    -- 5.45x39mm
    aks74u                 = { "ak74_ammo", "ak74_shell" },
    aks74u_broken          = { "ak74_ammo", "ak74_shell" },
    ak74_single            = { "ak74_ammo", "ak74_shell" },
    ak74_broken            = { "ak74_ammo", "ak74_shell" },
    abakan                 = { "ak74_ammo", "ak74_shell" },
    rpk74                  = { "ak74_ammo", "ak74_shell" },
    rpk74_broken           = { "ak74_ammo", "ak74_shell" },

    -- 7.62x39mm
    akm                    = { "ammo_762x39", "shell_762x39" },
    akms                   = { "ammo_762x39", "shell_762x39" },
    ak47_gold              = { "ammo_762x39", "shell_762x39" },

    -- 9x39mm
    vss                    = { "ammo_9x39", "shell_9x39" },

    -- 7.62x54mmR
    mosin                  = { "mosin_ammo", "mosin_shell" },
    mosin_short            = { "mosin_ammo", "mosin_shell" },
    mosin_sniper           = { "mosin_ammo", "mosin_shell" },
    mosin_broken           = { "mosin_ammo", "mosin_shell" },
    svt                    = { "mosin_ammo", "mosin_shell" },
    svt_broken             = { "mosin_ammo", "mosin_shell" },
    svd                    = { "mosin_ammo", "mosin_shell" },
    svd_broken             = { "mosin_ammo", "mosin_shell" },
    svu                    = { "mosin_ammo", "mosin_shell" },
    svk                    = { "mosin_ammo", "mosin_shell" },
    dp                     = { "mosin_ammo", "mosin_shell" },
    dp_broken              = { "mosin_ammo", "mosin_shell" },
    mt                     = { "mosin_ammo", "mosin_shell" },
    rp46                   = { "mosin_ammo", "mosin_shell" },
    pk                     = { "mosin_ammo", "mosin_shell" },
    pk_broken              = { "mosin_ammo", "mosin_shell" },
    gshg                   = { "mosin_ammo", "mosin_shell" },

    -- 10.75x58mmR Berdan
    berdan                 = { "ammo_1075x58r", "shell_1075x58r" },
}

local SEASONAL_WEAPON_CHAMBERS = {
    -- Smugglers (NATO / Western black-market firearms)
    smug_ar                = { "ammo_556x45_nato", "shell_556x45_nato" },
    smug_pp                = { "ammo_57x28_nato", "shell_57x28_nato" },
    smug_shotgun           = { "shotgun_ammo", "shotgun_shell" },
    smug_pistol            = { "ammo_9x19_nato", "shell_9x19_nato" },
    smug_pistol_dual       = { "ammo_9x19_nato", "shell_9x19_nato" },
    smug_rifle             = { "ammo_50_bmg_m21", "shell_50_bmg_m21" },
    smug_walther           = { "ammo_762x51_nato", "shell_762x51_nato" },
    smug_mg                = { "ammo_556x45_nato", "shell_556x45_nato" },
    smug26_pistol          = { "ammo_50_ae", "shell_50_ae" },
    smug26_shotgun         = { "shotgun_ammo", "shotgun_shell" },
    smug26_sniper          = { "ammo_338_lapua", "shell_338_lapua" },
    smug26_mg              = { "ammo_762x51_nato", "shell_762x51_nato" },
    smug26_ar              = { "ammo_473x33_caseless", false },

    -- China event real-world firearms
    ch_pistol              = { "ammo_32_acp", "shell_32_acp" },
    ch_mg                  = { "ammo_58x42", "shell_58x42" },
    ch26_pistol            = { "ammo_763x25_mauser", "shell_763x25_mauser" },
    ch26_rifle             = { "ammo_58x42", "shell_58x42" },
    ch26_rifle_heavy       = { "ammo_127x108", "shell_127x108" },
    ch26_ar                = { "ammo_58x42", "shell_58x42" },
    ch26_shotgun           = { "shotgun_ammo", "shotgun_shell" },

    -- EMBA real-world cartridge firearms
    revolver_rifle         = { "nagant_ammo", "nagant_shell" },
    emba_pp                = { "pm_ammo", "pm_shell" },
    emba_minigun           = { "mosin_ammo", "mosin_shell" },
    emba_rifle             = { "ammo_127x108", "shell_127x108" },
    emba_ar                = { "ak74_ammo", "ak74_shell" },

    -- Jackpot / Casino firearms
    jack_ar                = { "ammo_45_acp", "shell_45_acp" },
    jack_aksu              = { "ak74_ammo", "ak74_shell" },
    jack_shotgun           = { "shotgun_ammo", "shotgun_shell" },
    jack_shotgun_shorty    = { "shotgun_ammo", "shotgun_shell" },
    jack_pistol            = { "ammo_357_magnum", "shell_357_magnum" },
    jack_mg                = { "mosin_ammo", "mosin_shell" },
    jack_rifle             = { "ammo_762x51_nato", "shell_762x51_nato" },
    jack26_pistol          = { "ammo_357_magnum", "shell_357_magnum" },
    jack26_ar              = { "ammo_762x39", "shell_762x39" },
    jack26_mg              = { "ammo_762x39", "shell_762x39" },
    jack26_rifle           = { "ammo_338_lapua", "shell_338_lapua" },

    -- Hunting & Fishing firearms
    hf26_rifle             = { "ammo_762x39", "shell_762x39" },
    hf26_pistol            = { "ammo_22_lr", "shell_22_lr" },
    hf26_ar                = { "pm_ammo", "pm_shell" },

    -- FWL firearms
    fwl26_smg              = { "ammo_9x19_nato", "shell_9x19_nato" },
    fwl26_smg_2            = { "ammo_9x19_nato", "shell_9x19_nato" },
    fwl26_rifle            = { "mosin_ammo", "mosin_shell" },
    fwl26_ar               = { "ammo_45_acp", "shell_45_acp" },
    fwl26_custom_revolver  = { "ammo_357_magnum", "shell_357_magnum" },
    fwl26_custom_ar        = { "mosin_ammo", "mosin_shell" },
    fwl26_pps              = { "tt_ammo", "tt_shell" },
    fwl26_mosin            = { "mosin_ammo", "mosin_shell" },
    fwl26_vss              = { "ammo_9x39", "shell_9x39" },

    -- Caravan firearms (applied post-initAll so offline CAR proxy strings stay safe)
    crvn26_pistol          = { "ammo_357_magnum", "shell_357_magnum" },
    crvn26_sniper          = { "ammo_762x39", "shell_762x39" },
    crvn26_shotgun         = { "shotgun_ammo", "shotgun_shell" },
}

-- Secondary calibers used by dual-ammo modded weapons (`nato_us_arsenal`, `ru_civilian_arsenal`, `vn_z111_arsenal`, `cn_pla_arsenal`)
local DUAL_AMMO_SECONDARY = {
    mossberg_590a1   = { "ammo_12g_nato", "shotgun_ammo" },
    benelli_m4       = { "ammo_12g_nato", "shotgun_ammo" },
    baikal_mp155     = { "ammo_12g_nato", "shotgun_ammo" },
    cgnl_nl545_di    = { "ammo_545x39_7n40", "ak74_ammo" },
    cgnl_nl545_gp    = { "ammo_545x39_7n40", "ak74_ammo" },
    sag_ak545        = { "ammo_545x39_7n40", "ak74_ammo" },
    cmmg_mk47_mutant = { "ammo_762x39_bp", "ammo_762x39", "ak74_ammo" },
    cgnl_nl47        = { "ammo_762x39_bp", "ammo_762x39", "ak74_ammo" },
    rd_704_custom    = { "ammo_762x39_bp", "ammo_762x39", "ak74_ammo" },
    adar_2_15        = { "ammo_556x45_nato", "ak74_ammo" },
    stm_9_gen2       = { "ammo_9x19_nato", "pm_ammo", "tt_ammo" },
    saiga_9_carbine  = { "ammo_9x19_nato", "pm_ammo", "tt_ammo" },
    molot_vpo_209    = { "ammo_366_tkm_ap", "shotgun_ammo" },
    molot_vpo_215    = { "ammo_366_tkm_ap", "shotgun_ammo" },
    orsis_t5000m     = { "ammo_762x51_nato", "mosin_ammo" },
    lobaev_dvl10     = { "ammo_762x51_nato", "mosin_ammo" },
    -- Vietnamese Z111 Arsenal
    vn_k50m          = { "tt_ammo", "pm_ammo" },
    vn_sn9p          = { "ammo_9x19_nato", "pm_ammo" },
    vn_stv022        = { "ammo_762x39", "ammo_762x39_bp" },
    vn_stv215        = { "ammo_762x39", "ammo_762x39_bp" },
    vn_stv380        = { "ammo_762x39", "ammo_762x39_bp" },
    vn_sbt12m7       = { "ammo_127x108" },
    -- Chinese PLA Arsenal
    cn_qsz92         = { "ammo_58x42", "tt_ammo", "ammo_9x19_nato" },
    cn_qcw05         = { "ammo_58x42" },
    cn_type81        = { "ammo_762x39", "ammo_762x39_bp" },
    cn_qbz95         = { "ammo_58x42" },
    cn_qbz191        = { "ammo_58x42" },
    cn_qbu88         = { "ammo_58x42" },
    cn_qjb95         = { "ammo_58x42" },
}

-- Known mod ID -> calibers used (enables instant pre-detection even before lib.items.obj_list.weapon loads!)
local MOD_CALIBER_HINTS = {
    nato_us_arsenal = {
        "ammo_9x19_nato", "ammo_45_acp", "ammo_357_magnum", "ammo_57x28_nato",
        "ammo_12g_nato", "ammo_556x45_nato", "ammo_762x51_nato", "ammo_50_bmg_m21", "ammo_40x46_he",
    },
    ru_civilian_arsenal = {
        "ammo_545x39_7n40", "ammo_762x39_bp", "ammo_366_tkm_ap",
        "ammo_9x19_nato", "ammo_12g_nato", "ammo_556x45_nato", "ammo_762x51_nato",
    },
    vn_z111_arsenal = {
        "tt_ammo", "pm_ammo", "ammo_9x19_nato", "ammo_762x39", "ammo_127x108",
    },
    cn_pla_arsenal = {
        "ammo_58x42", "ammo_762x39", "tt_ammo",
    },
    asia_world_expansion = {
        "ammo_58x42", "ammo_762x39", "ammo_9x19_nato", "ammo_127x108",
    },
    arsenal_9x39 = { "ammo_9x39" },
    ash12_127x55 = { "ammo_127x55_ps12b" },
    ak50_m21     = { "ammo_50_bmg_m21" },
}

-- Calibers excluded from blanket vanilla-trader auto-stocking when `asia_world_expansion` manages regional stocks
local ASIA_REGIONAL_TRADER_EXCLUDED = {
    ammo_58x42 = true,
    ammo_127x108 = true,
}

local function isAsiaExpansionActive()
    return (type(ModAPI.hasMod) == "function" and ModAPI.hasMod("asia_world_expansion"))
        or (type(ModAPI.modMeta) == "table" and ModAPI.modMeta["asia_world_expansion"] ~= nil)
end

-- =============================================================================
-- 3. INDEXING & SHARED RUNTIME STATE
-- =============================================================================
local CALIBER_BY_AMMO = {}
local CALIBER_BY_SHELL = {}
local SHELL_FOR_AMMO = {}
local RECIPE_TO_AMMO = {}
local BASE_VANILLA_ACTIVE = {
    crossbow_ammo = true,
    homemade_gun_ammo = true,
    homemade_rifle_ammo = true,
    rocket_launcher_ammo = true,
    rpg7_ammo = true,
}

for _, def in ipairs(CALIBER_DEFS) do
    CALIBER_BY_AMMO[def.ammoId] = def
    if def.shellId then
        CALIBER_BY_SHELL[def.shellId] = def
        SHELL_FOR_AMMO[def.ammoId] = def.shellId
    end
    if def.craftId then
        RECIPE_TO_AMMO[def.craftId] = def.ammoId
    end
    if def.reloadId then
        RECIPE_TO_AMMO[def.reloadId] = def.ammoId
    end
end
for _, pair in pairs(VANILLA_WEAPON_CHAMBERS) do
    BASE_VANILLA_ACTIVE[pair[1]] = true
end

local STATE = {
    activeCalibers = {},
    hiddenCalibers = {},
    seasonalWeaponIds = {},
    retained = {},
}
for wId, _ in pairs(SEASONAL_WEAPON_CHAMBERS) do
    STATE.seasonalWeaponIds[wId] = true
end

-- =============================================================================
-- 4. UNIVERSAL PC + ANDROID CUSTOM ASSET OVERLAY (53 x 170x167 RGBA PNGs)
-- =============================================================================
do
    local ASSET_MAP = {}
    for _, def in ipairs(CALIBER_DEFS) do
        if def.customIcon then
            ASSET_MAP["image/items/" .. def.ammoId .. ".png"] = "mods/" .. MOD_ID .. "/assets/" .. def.ammoId .. ".png"
            if def.shellId then
                ASSET_MAP["image/items/" .. def.shellId .. ".png"] = "mods/" .. MOD_ID .. "/assets/" .. def.shellId .. ".png"
            end
        end
    end

    local function normalizeAssetPath(p)
        if type(p) ~= "string" then return nil end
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
            if type(absPath) ~= "string" or absPath == "" then return false end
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
            if not rel then return nil, nil, nil end
            local dirs = {}
            if system.DocumentsDirectory ~= nil then dirs[#dirs + 1] = system.DocumentsDirectory end
            if system.ResourceDirectory ~= nil then dirs[#dirs + 1] = system.ResourceDirectory end
            for i = 1, #dirs do
                local dir = dirs[i]
                local full = origPathForFile(rel, dir)
                if isReadableFile(full) then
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
                if full then return full end
            end
            return origPathForFile(filename, baseDir)
        end

        if type(display) == "table" then
            if type(display.newImage) == "function" then
                local origNewImage = display.newImage
                display.newImage = function(...) return rewriteDisplayArgs(origNewImage, ...) end
            end
            if type(display.newImageRect) == "function" then
                local origNewImageRect = display.newImageRect
                display.newImageRect = function(...) return rewriteDisplayArgs(origNewImageRect, ...) end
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

    if type(ModAPI.registerAssets) == "function" then
        ModAPI.registerAssets(MOD_ID, ASSET_MAP)
    else
        installAssetOverlay()
    end
end

-- =============================================================================
-- 5. HELPERS & DYNAMIC CALIBER VISIBILITY ENGINE
-- =============================================================================
local reconcileAllCalibers

do
    local IGNORED_PSEUDO_AMMO = {
        fear = true,
        joy = true,
        emba_biomass = true,
        nail = true,
        lymph = true,
        scrap_metal = true,
        icicle = true,
    }

    local function isManagedOrModAmmoId(id)
        if type(id) ~= "string" or IGNORED_PSEUDO_AMMO[id] then return false end
        if CALIBER_BY_AMMO[id] then return true end
        if id:find("^ammo_") or id:find("_ammo$") then return true end
        return false
    end

    local function hasTagInEntry(entry, tagName)
        if type(entry) ~= "table" then return false end
        if type(entry.tagTable) == "table" and entry.tagTable[tagName] then
            return true
        end
        for _, field in ipairs({ "tagList", "addTags" }) do
            local arr = entry[field]
            if type(arr) == "table" then
                for i = 1, #arr do
                    if arr[i] == tagName then return true end
                end
            end
        end
        return false
    end

    local function getLiveOwnedCount(itemId)
        if type(itemId) ~= "string" or itemId == "" then return 0 end
        local m = _G.main
        if type(m) ~= "table" then return 0 end
        local total = 0
        local inv = m.inventory
        if type(inv) == "table" then
            if type(inv.getItemCount) == "function" then
                local ok1, c1 = pcall(inv.getItemCount, itemId)
                if ok1 and type(c1) == "number" then
                    total = total + c1
                else
                    local ok2, c2 = pcall(inv.getItemCount, inv, itemId)
                    if ok2 and type(c2) == "number" then total = total + c2 end
                end
            end
            if type(inv.getDropCount) == "function" then
                local ok1, d1 = pcall(inv.getDropCount, itemId)
                if ok1 and type(d1) == "number" then
                    total = total + d1
                else
                    local ok2, d2 = pcall(inv.getDropCount, inv, itemId)
                    if ok2 and type(d2) == "number" then total = total + d2 end
                end
            end
        end
        local eq = m.equipment
        if type(eq) == "table" and type(eq.checkWearWeapon) == "function" then
            local okW, worn = pcall(eq.checkWearWeapon, eq, itemId)
            if okW and worn == true then
                total = total + 1
            end
        end
        if type(inv) == "table" and type(inv.getEveryWhereItemCount) == "function" then
            local okE1, e1 = pcall(inv.getEveryWhereItemCount, inv, itemId)
            if okE1 and type(e1) == "number" and e1 > total then
                total = e1
            else
                local okE2, e2 = pcall(inv.getEveryWhereItemCount, itemId)
                if okE2 and type(e2) == "number" and e2 > total then
                    total = e2
                end
            end
        end
        if type(m.itemlist) == "table" and type(m.itemlist.get) == "function" then
            local okO, obj = pcall(m.itemlist.get, m.itemlist, itemId)
            if okO and type(obj) == "table" and type(obj.getProtectQuantity) == "function" then
                local okP, pq = pcall(obj.getProtectQuantity, obj)
                if okP and type(pq) == "number" and pq > 0 then
                    total = total + pq
                end
            end
        end
        return total
    end

    local function collectLoadedModHints(active)
        if type(ModAPI.loadedMods) == "table" then
            for i = 1, #ModAPI.loadedMods do
                local info = ModAPI.loadedMods[i]
                local mid = type(info) == "table" and info.id or nil
                local list = mid and MOD_CALIBER_HINTS[mid] or nil
                if list then
                    for j = 1, #list do
                        active[list[j]] = true
                    end
                end
            end
        end
        if type(ModAPI.modMeta) == "table" then
            for mid, _ in pairs(ModAPI.modMeta) do
                local list = MOD_CALIBER_HINTS[mid]
                if list then
                    for j = 1, #list do
                        active[list[j]] = true
                    end
                end
            end
        end
    end

    local function inspectWeaponForActiveAmmo(w, active, forceSeasonalCheck)
        if type(w) ~= "table" or type(w.id) ~= "string" then return end
        local am = w.ammo
        local ammoId = (type(am) == "table") and am[1] or nil
        if type(ammoId) ~= "string" or ammoId == "" or ammoId == w.id or IGNORED_PSEUDO_AMMO[ammoId] then
            return
        end
        local isSeasonal = forceSeasonalCheck or STATE.seasonalWeaponIds[w.id] == true or hasTagInEntry(w, "season_event")
        if isSeasonal then
            if getLiveOwnedCount(w.id) > 0 then
                active[ammoId] = true
            end
        else
            active[ammoId] = true
            local dual = DUAL_AMMO_SECONDARY[w.id]
            if dual then
                for i = 1, #dual do
                    active[dual[i]] = true
                end
            end
        end
    end

    local function computeActiveCalibers()
        local active = {}
        for k, v in pairs(BASE_VANILLA_ACTIVE) do
            if v then active[k] = true end
        end
        collectLoadedModHints(active)

        local wList = STATE.retained.weaponList
        if type(wList) == "table" then
            for i = 1, #wList do
                inspectWeaponForActiveAmmo(wList[i], active, false)
            end
        end

        local sLists = STATE.retained.seasonLists
        if type(sLists) == "table" then
            for _, list in pairs(sLists) do
                if type(list) == "table" then
                    for i = 1, #list do
                        inspectWeaponForActiveAmmo(list[i], active, true)
                    end
                end
            end
        end

        -- Scan live main.itemlist to catch any runtime/virtual/late-registered mod weapons!
        local m = _G.main
        if type(m) == "table" and type(m.itemlist) == "table" then
            local all = (type(m.itemlist.getAll) == "function" and m.itemlist:getAll()) or m.itemlist.table
            if type(all) == "table" then
                for _, obj in pairs(all) do
                    if type(obj) == "table" and obj.ammo ~= nil then
                        inspectWeaponForActiveAmmo(obj, active, false)
                    end
                end
            end
        end

        return active
    end

    local function syncItemAndShellVisibility(active)
        local hidden = {}

        -- 1. Retained ammo table (covers only managed firearm calibers / custom ammo, never pseudo/event ammo)
        local ammoList = STATE.retained.ammoList
        if type(ammoList) == "table" then
            for i = 1, #ammoList do
                local entry = ammoList[i]
                if type(entry) == "table" and type(entry.id) == "string" and isManagedOrModAmmoId(entry.id) then
                    local aid = entry.id
                    local isUsed = (active[aid] == true)
                    if isUsed then
                        entry.isHideUI = nil
                    else
                        entry.isHideUI = true
                        hidden[aid] = true
                    end
                end
            end
        else
            for _, def in ipairs(CALIBER_DEFS) do
                if not active[def.ammoId] then
                    hidden[def.ammoId] = true
                end
            end
        end

        -- 2. Retained component table (spent shells)
        local compList = STATE.retained.componentList
        if type(compList) == "table" then
            for i = 1, #compList do
                local entry = compList[i]
                if type(entry) == "table" and entry.template == "shell" and type(entry.id) == "string" then
                    local def = CALIBER_BY_SHELL[entry.id]
                    local linkedAmmo = def and def.ammoId or entry.id:gsub("^shell_", "ammo_"):gsub("_shell$", "_ammo")
                    if active[linkedAmmo] then
                        entry.isHideUI = nil
                    else
                        entry.isHideUI = true
                    end
                end
            end
        end

        -- 3. Live main.itemlist objects
        local m = _G.main
        if type(m) == "table" and type(m.itemlist) == "table" then
            local all = (type(m.itemlist.getAll) == "function" and m.itemlist:getAll()) or m.itemlist.table
            if type(all) == "table" then
                for _, obj in pairs(all) do
                    if type(obj) == "table" and type(obj.id) == "string" then
                        local t = type(obj.tagTable) == "table" and obj.tagTable or nil
                        if isManagedOrModAmmoId(obj.id) then
                            if active[obj.id] then
                                obj.isHideUI = nil
                            else
                                obj.isHideUI = true
                                hidden[obj.id] = true
                            end
                        elseif CALIBER_BY_SHELL[obj.id] or (t and t.shell_tag) or obj.template == "shell" then
                            local def = CALIBER_BY_SHELL[obj.id]
                            local linkedAmmo = def and def.ammoId or obj.id:gsub("^shell_", "ammo_"):gsub("_shell$", "_ammo")
                            if linkedAmmo == "gilza" or active[linkedAmmo] then
                                obj.isHideUI = nil
                            else
                                obj.isHideUI = true
                            end
                        end
                    end
                end
            end
        end

        STATE.activeCalibers = active
        STATE.hiddenCalibers = hidden
    end

    local function resolveRecipeTargetAmmo(rec)
        if type(rec) ~= "table" or type(rec.id) ~= "string" then return nil end
        if RECIPE_TO_AMMO[rec.id] then
            return RECIPE_TO_AMMO[rec.id]
        end
        local craft = rec.craft
        local give = type(craft) == "table" and craft.give or nil
        if type(give) == "table" and type(give[1]) == "table" and type(give[1][1]) == "string" then
            local outId = give[1][1]
            if CALIBER_BY_AMMO[outId] or outId:find("^ammo_") or outId:find("_ammo$") then
                return outId
            end
        end
        return nil
    end

    local function syncRecipesAndWorkbench(active)
        local recList = STATE.retained.recipeList
        if type(recList) == "table" then
            for i = 1, #recList do
                local rec = recList[i]
                local ammoId = resolveRecipeTargetAmmo(rec)
                if ammoId then
                    if active[ammoId] then
                        rec.notVisible = nil
                    else
                        rec.notVisible = true
                    end
                end
            end
        end

        -- Sync live main.recipe objects if initialized
        local m = _G.main
        if type(m) == "table" and type(m.recipe) == "table" then
            local allRec = (type(m.recipe.getAll) == "function" and m.recipe:getAll()) or m.recipe.table or m.recipe.objList
            if type(allRec) == "table" then
                for _, recObj in pairs(allRec) do
                    local ammoId = resolveRecipeTargetAmmo(recObj)
                    if ammoId then
                        if active[ammoId] then
                            recObj.notVisible = nil
                        else
                            recObj.notVisible = true
                        end
                    end
                end
            end
        end

        -- Sync Workbench unlocks (`bench.id == "workbench"`)
        local function patchWorkbenchList(wbRecipes)
            if type(wbRecipes) ~= "table" then return end
            -- Remove unlocks whose target caliber is currently inactive
            for i = #wbRecipes, 1, -1 do
                local slot = wbRecipes[i]
                local rid = type(slot) == "table" and slot.id or nil
                local ammoId = rid and RECIPE_TO_AMMO[rid] or nil
                if not ammoId and type(rid) == "string" then
                    local base = rid:gsub("_reload$", ""):gsub("_batch$", "")
                    if CALIBER_BY_AMMO[base] or base:find("^ammo_") then
                        ammoId = base
                    end
                end
                if ammoId and not active[ammoId] then
                    table.remove(wbRecipes, i)
                end
            end
            -- Ensure all active calibers' recipes are unlocked
            local present = {}
            for i = 1, #wbRecipes do
                local slot = wbRecipes[i]
                if type(slot) == "table" and slot.id then
                    present[slot.id] = true
                end
            end
            for _, def in ipairs(CALIBER_DEFS) do
                if active[def.ammoId] then
                    if def.craftId and def.batch and not present[def.craftId] then
                        wbRecipes[#wbRecipes + 1] = { id = def.craftId, benchLevel = def.batch.bench or 1 }
                        present[def.craftId] = true
                    end
                    if def.reloadId and def.reload and not present[def.reloadId] then
                        wbRecipes[#wbRecipes + 1] = { id = def.reloadId, benchLevel = def.reload.bench or 1 }
                        present[def.reloadId] = true
                    end
                end
            end
        end

        local benchList = STATE.retained.benchList
        if type(benchList) == "table" then
            for i = 1, #benchList do
                local b = benchList[i]
                if type(b) == "table" and b.id == "workbench" and type(b.recipeList) == "table" then
                    patchWorkbenchList(b.recipeList)
                end
            end
        end

        if type(m) == "table" and type(m.camp) == "table" and type(m.camp.bench) == "table" and type(m.camp.bench.get) == "function" then
            local okB, liveWb = pcall(m.camp.bench.get, m.camp.bench, "workbench")
            if okB and type(liveWb) == "table" and type(liveWb.recipeList) == "table" then
                patchWorkbenchList(liveWb.recipeList)
            end
        end
    end

    local function syncTradersAndShop(active)
        -- 1. Settlement Traders (`trader_list`)
        local hasAsia = isAsiaExpansionActive()
        local traderList = STATE.retained.traderList
        if type(traderList) == "table" then
            for i = 1, #traderList do
                local trader = traderList[i]
                local plist = type(trader) == "table" and trader.productList or nil
                if type(plist) == "table" then
                    local sellsAmmo = false
                    for j = #plist, 1, -1 do
                        local pid = plist[j]
                        if pid == "ak74_ammo" or pid == "tt_ammo" or pid == "shotgun_ammo" then
                            sellsAmmo = true
                        end
                        if isManagedOrModAmmoId(pid) and not active[pid] then
                            table.remove(plist, j)
                        end
                    end
                    if sellsAmmo then
                        local has = {}
                        for j = 1, #plist do has[plist[j]] = true end
                        for _, def in ipairs(CALIBER_DEFS) do
                            if not def.keepVanillaCore and def.traderQty and active[def.ammoId] and not has[def.ammoId]
                                and not (hasAsia and ASIA_REGIONAL_TRADER_EXCLUDED[def.ammoId]) then
                                plist[#plist + 1] = def.ammoId
                                has[def.ammoId] = true
                            end
                        end
                    end
                end
            end
        end

        -- 2. Caps Shop (`shop_list` + `shop_config`)
        local shopList = STATE.retained.shopList
        if type(shopList) == "table" then
            for i = #shopList, 1, -1 do
                local entry = shopList[i]
                local sid = type(entry) == "table" and entry.id or nil
                local itemId = (type(entry) == "table" and type(entry.item) == "table") and entry.item[1] or sid
                if isManagedOrModAmmoId(itemId) and not active[itemId] then
                    table.remove(shopList, i)
                end
            end
            local hasOffer = {}
            for i = 1, #shopList do
                local e = shopList[i]
                if type(e) == "table" and e.id then hasOffer[e.id] = true end
            end
            for _, def in ipairs(CALIBER_DEFS) do
                if not def.keepVanillaCore and def.shopQty and active[def.ammoId] and not hasOffer[def.ammoId] then
                    shopList[#shopList + 1] = {
                        id = def.ammoId,
                        item = { def.ammoId, def.shopQty },
                        textId = { def.ammoId, "description" },
                        needCaps = def.shopCaps or 45,
                    }
                    hasOffer[def.ammoId] = true
                end
            end
        end

        local cfg = STATE.retained.shopConfig
        if type(cfg) == "table" then
            if type(cfg.cardTemplatesForObject) == "table" then
                for _, def in ipairs(CALIBER_DEFS) do
                    if not def.keepVanillaCore and def.shopQty and cfg.cardTemplatesForObject[def.ammoId] == nil then
                        cfg.cardTemplatesForObject[def.ammoId] = { cardId = "ui_shop_small_card" }
                    end
                end
            end
            if type(cfg.shopObjectWeight) == "table" then
                for _, def in ipairs(CALIBER_DEFS) do
                    if not def.keepVanillaCore and def.shopWeight and cfg.shopObjectWeight[def.ammoId] == nil then
                        cfg.shopObjectWeight[def.ammoId] = def.shopWeight
                    end
                end
            end
            if type(cfg.categoryTable) == "table" then
                for _, catName in ipairs({ "battle", "battle2" }) do
                    local catTbl = cfg.categoryTable[catName]
                    if type(catTbl) == "table" then
                        local existing = {}
                        local maxKey = 0
                        for k, slot in pairs(catTbl) do
                            if type(k) == "number" and k > maxKey then maxKey = k end
                            if type(slot) == "table" then
                                for s = #slot, 1, -1 do
                                    local id = slot[s]
                                    if isManagedOrModAmmoId(id) and not active[id] then
                                        table.remove(slot, s)
                                    else
                                        existing[id] = true
                                    end
                                end
                                if #slot == 0 then
                                    catTbl[k] = nil
                                end
                            end
                        end
                        for _, def in ipairs(CALIBER_DEFS) do
                            if not def.keepVanillaCore and def.shopQty and active[def.ammoId] and not existing[def.ammoId] then
                                maxKey = maxKey + 1
                                catTbl[maxKey] = { def.ammoId }
                                existing[def.ammoId] = true
                            end
                        end
                    end
                end
            end
        end
    end

    local function syncLootAndWolf(active)
        -- 1. Building scavenging (`miniloc_loot_list`)
        local mList = STATE.retained.minilocLootList
        if type(mList) == "table" then
            for i = 1, #mList do
                local loc = mList[i]
                local slots = type(loc) == "table" and loc.itemList or nil
                if type(slots) == "table" then
                    local anchors = {}
                    local present = {}
                    for s = #slots, 1, -1 do
                        local slot = slots[s]
                        if type(slot) == "table" then
                            for d = #slot, 1, -1 do
                                local drop = slot[d]
                                local did = type(drop) == "table" and drop.id or nil
                                if did == "tt_ammo" or did == "ak74_ammo" or did == "mosin_ammo" or did == "shotgun_ammo" then
                                    anchors[did] = true
                                end
                                if isManagedOrModAmmoId(did) and not active[did] then
                                    table.remove(slot, d)
                                elseif did then
                                    present[did] = true
                                end
                            end
                            if #slot == 0 then
                                table.remove(slots, s)
                            end
                        end
                    end
                    for _, def in ipairs(CALIBER_DEFS) do
                        if not def.keepVanillaCore and def.anchor and anchors[def.anchor] and active[def.ammoId] and not present[def.ammoId] then
                            slots[#slots + 1] = {
                                { id = def.ammoId, chance = def.lootChance or 0.25, quantity = { def.lootQty[1], def.lootQty[2] } },
                            }
                            present[def.ammoId] = true
                        end
                    end
                end
            end
        end

        -- 2. Lootboxes (`lootbox_list`)
        local lbList = STATE.retained.lootboxList
        if type(lbList) == "table" then
            for i = 1, #lbList do
                local box = lbList[i]
                local drops = type(box) == "table" and box.itemList or nil
                if type(drops) == "table" then
                    local anchors = {}
                    local present = {}
                    local usesMass = false
                    for d = #drops, 1, -1 do
                        local drop = drops[d]
                        if type(drop) == "table" then
                            if drop.mass ~= nil or type(drop.quantity) == "number" then
                                usesMass = true
                            end
                            local did = drop.id
                            if did == "tt_ammo" or did == "ak74_ammo" or did == "mosin_ammo" or did == "shotgun_ammo" then
                                anchors[did] = true
                            end
                            if isManagedOrModAmmoId(did) and not active[did] then
                                table.remove(drops, d)
                            elseif did then
                                present[did] = true
                            end
                        end
                    end
                    for _, def in ipairs(CALIBER_DEFS) do
                        if not def.keepVanillaCore and def.anchor and anchors[def.anchor] and active[def.ammoId] and not present[def.ammoId] then
                            if usesMass then
                                drops[#drops + 1] = {
                                    id = def.ammoId,
                                    quantity = def.boxQty or 15,
                                    chanceText = 0.06,
                                    mass = def.boxMass or 65,
                                }
                            else
                                drops[#drops + 1] = {
                                    id = def.ammoId,
                                    chance = def.lootChance or 0.25,
                                    quantity = { def.lootQty[1], def.lootQty[2] },
                                }
                            end
                            present[def.ammoId] = true
                        end
                    end
                end
            end
        end

        -- 3. Pet Wolf ammo search (`ally_command_list` -> `wolf_search_ammo`)
        local allyList = STATE.retained.allyCmdList
        if type(allyList) == "table" then
            for i = 1, #allyList do
                local cmd = allyList[i]
                if type(cmd) == "table" and cmd.id == "wolf_search_ammo" and type(cmd.resultList) == "table" then
                    for r = 1, #cmd.resultList do
                        local res = cmd.resultList[r]
                        local ilist = type(res) == "table" and res.itemList or nil
                        if type(ilist) == "table" then
                            local present = {}
                            for k = #ilist, 1, -1 do
                                local row = ilist[k]
                                local rid = type(row) == "table" and row[1] or nil
                                if isManagedOrModAmmoId(rid) and not active[rid] then
                                    table.remove(ilist, k)
                                elseif rid then
                                    present[rid] = true
                                end
                            end
                            for _, def in ipairs(CALIBER_DEFS) do
                                if not def.keepVanillaCore and def.lootQty and active[def.ammoId] and not present[def.ammoId] then
                                    ilist[#ilist + 1] = { def.ammoId, { def.lootQty[1], def.lootQty[2] } }
                                    present[def.ammoId] = true
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    local function buildCaliberSyncSignature(active)
        local keys = {}
        for k, v in pairs(active) do
            if v then keys[#keys + 1] = tostring(k) end
        end
        table.sort(keys)
        local r = STATE.retained
        local m = _G.main
        local mask = table.concat({
            r.ammoList and "1" or "0",
            r.componentList and "1" or "0",
            r.recipeList and "1" or "0",
            r.benchList and "1" or "0",
            r.traderList and "1" or "0",
            r.shopList and "1" or "0",
            r.shopConfig and "1" or "0",
            r.minilocLootList and "1" or "0",
            r.lootboxList and "1" or "0",
            r.allyCmdList and "1" or "0",
            (type(m) == "table" and type(m.itemlist) == "table") and "1" or "0",
            (type(m) == "table" and type(m.recipe) == "table") and "1" or "0",
            (type(m) == "table" and type(m.camp) == "table") and "1" or "0",
        })
        return table.concat(keys, ","), mask
    end

    reconcileAllCalibers = function(reason)
        local active = computeActiveCalibers()
        local activeSig, retainedSig = buildCaliberSyncSignature(active)
        if reason ~= "manual_refresh" and STATE.lastActiveSig == activeSig and STATE.lastRetainedSig == retainedSig then
            return STATE.lastActiveCnt or 0, STATE.lastHiddenCnt or 0
        end

        syncItemAndShellVisibility(active)
        syncRecipesAndWorkbench(active)
        syncTradersAndShop(active)
        syncLootAndWolf(active)

        local activeCnt, hiddenCnt = 0, 0
        for _ in pairs(STATE.activeCalibers) do activeCnt = activeCnt + 1 end
        for _ in pairs(STATE.hiddenCalibers) do hiddenCnt = hiddenCnt + 1 end
        STATE.lastActiveSig = activeSig
        STATE.lastRetainedSig = retainedSig
        STATE.lastActiveCnt = activeCnt
        STATE.lastHiddenCnt = hiddenCnt

        if type(_G.__dayr_workbench_perf_v1) == "table"
           and type(_G.__dayr_workbench_perf_v1.invalidateBlueprintCache) == "function" then
            _G.__dayr_workbench_perf_v1.invalidateBlueprintCache()
        end
        if reason then
            ModAPI.log(string.format("%s: synced calibers [%s] -> %d active, %d hidden", MOD_ID, tostring(reason), activeCnt, hiddenCnt))
        end
        return activeCnt, hiddenCnt
    end
end

-- =============================================================================
-- 6. MODULE HOOKS (Items, Shells, Weapons, Recipes, Camp, Loot, Traders, Shop)
-- =============================================================================
do
    local function appendUniqueById(list, entries)
        if type(list) ~= "table" then return list, 0 end
        local exists = {}
        for i = 1, #list do
            local item = list[i]
            if type(item) == "table" and item.id ~= nil then
                exists[item.id] = item
            end
        end
        local added = 0
        for i = 1, #entries do
            local entry = entries[i]
            if not exists[entry.id] then
                list[#list + 1] = entry
                exists[entry.id] = entry
                added = added + 1
            end
        end
        return list, added, exists
    end

    local function applyChamberMapToList(list, map)
        if type(list) ~= "table" then return 0 end
        local patched = 0
        for i = 1, #list do
            local w = list[i]
            local spec = (type(w) == "table" and type(w.id) == "string") and map[w.id] or nil
            if spec then
                local newAmmoId, newShellId = spec[1], spec[2]
                local shots = 1
                if type(w.ammo) == "table" and tonumber(w.ammo[2]) then
                    shots = tonumber(w.ammo[2])
                end
                w.ammo = { newAmmoId, shots }
                if type(w.events) == "table" and type(w.events.usedInBattle) == "table" then
                    if newShellId == false then
                        w.events.usedInBattle.give = nil
                    elseif type(newShellId) == "string" then
                        w.events.usedInBattle.give = { { newShellId, { 0, shots } } }
                    end
                elseif type(newShellId) == "string" and w.template ~= "weapon_broken" then
                    w.events = type(w.events) == "table" and w.events or {}
                    w.events.usedInBattle = type(w.events.usedInBattle) == "table" and w.events.usedInBattle or { depreciation = 1 }
                    w.events.usedInBattle.give = { { newShellId, { 0, shots } } }
                end
                patched = patched + 1
            end
        end
        return patched
    end

    -- 6a. Ammunition (`lib.items.obj_list.ammo`)
    ModAPI.onModule("lib.items.obj_list.ammo", function(list)
        if type(list) ~= "table" then return list end
        STATE.retained.ammoList = list
        local byId = {}
        for i = 1, #list do
            local a = list[i]
            if type(a) == "table" and a.id then byId[a.id] = a end
        end

        local added = 0
        for _, def in ipairs(CALIBER_DEFS) do
            local existing = byId[def.ammoId]
            if existing then
                -- Revive dormant vanilla `pm_ammo` & `nagant_ammo` with icons, rank & loot tags
                if def.ammoId == "pm_ammo" or def.ammoId == "nagant_ammo" then
                    existing.imageFile = def.ammoId
                    existing.rank = def.rank
                    existing.weight = def.weight
                    existing.costAfterDeath = def.costAfterDeath
                    existing.addTags = { "ammo_tag", "ammo_loot_tag" }
                elseif def.ammoId == "ak74_ammo" then
                    existing.rank = 3
                end
            else
                local newEntry = {
                    id = def.ammoId,
                    template = "ammo",
                    imageFile = def.ammoId,
                    rank = def.rank,
                    weight = def.weight,
                    costAfterDeath = def.costAfterDeath,
                    addTags = { "ammo_tag", "ammo_loot_tag" },
                    events = {
                        craft = {
                            need = { { def.ammoId, 1, true }, { "tools_tag", 1 } },
                            give = def.disGive or { { "gunpowder", 1 }, { "capsule", 1 } },
                        },
                    },
                }
                list[#list + 1] = newEntry
                byId[def.ammoId] = newEntry
                added = added + 1
            end
        end
        reconcileAllCalibers("ammo_module +" .. tostring(added))
        return list
    end)

    -- 6b. Spent Casings (`lib.items.obj_list.component`)
    ModAPI.onModule("lib.items.obj_list.component", function(list)
        if type(list) ~= "table" then return list end
        STATE.retained.componentList = list
        local byId = {}
        for i = 1, #list do
            local c = list[i]
            if type(c) == "table" and c.id then byId[c.id] = c end
        end

        local added = 0
        for _, def in ipairs(CALIBER_DEFS) do
            if def.shellId then
                local existing = byId[def.shellId]
                if existing then
                    if def.shellId == "pm_shell" or def.shellId == "nagant_shell" then
                        existing.imageFile = def.shellId
                        existing.weight = def.shellWeight
                    end
                else
                    local sEntry = {
                        id = def.shellId,
                        template = "shell",
                        imageFile = def.shellId,
                        weight = def.shellWeight or 5,
                    }
                    list[#list + 1] = sEntry
                    byId[def.shellId] = sEntry
                    added = added + 1
                end
            end
        end
        reconcileAllCalibers(nil)
        return list
    end)

    -- 6c. Standard Vanilla & Modded Firearms (`lib.items.obj_list.weapon`)
    ModAPI.onModule("lib.items.obj_list.weapon", function(list)
        if type(list) ~= "table" then return list end
        STATE.retained.weaponList = list
        local n = applyChamberMapToList(list, VANILLA_WEAPON_CHAMBERS)
        reconcileAllCalibers("weapon_module patched=" .. tostring(n))
        return list
    end)

    -- 6d. Seasonal Real-World Firearms (`lib.items.obj_list.season_*`)
    STATE.retained.seasonLists = {}
    local SEASON_MODULES = {
        "season_smug",
        "season_china",
        "season_emba",
        "season_jack",
        "season_hunting_and_fishing",
        "season_fwl",
    }
    for _, smod in ipairs(SEASON_MODULES) do
        ModAPI.onModule("lib.items.obj_list." .. smod, function(list)
            if type(list) ~= "table" then return list end
            STATE.retained.seasonLists[smod] = list
            applyChamberMapToList(list, SEASONAL_WEAPON_CHAMBERS)
            return list
        end)
    end

    -- 6e. New-Game Starter Inventory (`pm_broken` starts with `pm_ammo` instead of `tt_ammo`)
    ModAPI.onModule("lib.config.game_config", function(cfg)
        if type(cfg) == "table" and type(cfg.newGameAddItems) == "table" and type(cfg.newGameAddItems.inventory) == "table" then
            local inv = cfg.newGameAddItems.inventory
            for i = 1, #inv do
                local row = inv[i]
                if type(row) == "table" and row[1] == "tt_ammo" then
                    row[1] = "pm_ammo"
                end
            end
        end
        return cfg
    end)

    -- 6f. Early Bandit / Marauder Corpse Drops (`pm` -> `pm_ammo`, `nagant` -> `nagant_ammo`)
    ModAPI.onModule("lib.items.obj_list.corpse", function(list)
        if type(list) ~= "table" then return list end
        for i = 1, #list do
            local c = list[i]
            local ev = type(c) == "table" and c.events or nil
            local cr = type(ev) == "table" and ev.craft1 or nil
            local give = type(cr) == "table" and cr.give or nil
            if type(give) == "table" then
                local hasPm = false
                for j = 1, #give do
                    local g = give[j]
                    if type(g) == "table" and (g[1] == "pm_broken" or g[1] == "pm") then
                        hasPm = true
                        break
                    end
                end
                if hasPm then
                    for j = 1, #give do
                        local g = give[j]
                        if type(g) == "table" then
                            if g[1] == "tt_ammo" then g[1] = "pm_ammo"
                            elseif g[1] == "tt_shell" then g[1] = "pm_shell" end
                        end
                    end
                end
            end
        end
        return list
    end)

    ModAPI.onModule("lib.chest.obj_list.chest_list", function(list)
        if type(list) ~= "table" then return list end
        for i = 1, #list do
            local ch = list[i]
            local cid = type(ch) == "table" and ch.id or nil
            if (cid == "corpse_bandit_pm" or cid == "corpse_bandit_aps") and type(ch.itemList) == "table" then
                for s = 1, #ch.itemList do
                    local slot = ch.itemList[s]
                    if type(slot) == "table" then
                        for d = 1, #slot do
                            local item = slot[d]
                            if item == "tt_ammo" then slot[d] = "pm_ammo"
                            elseif item == "tt_shell" then slot[d] = "pm_shell"
                            elseif type(item) == "table" then
                                if item.id == "tt_ammo" then item.id = "pm_ammo"
                                elseif item.id == "tt_shell" then item.id = "pm_shell" end
                            end
                        end
                    end
                end
            elseif cid == "corpse_bandit_nagant" and type(ch.itemList) == "table" then
                for s = 1, #ch.itemList do
                    local slot = ch.itemList[s]
                    if type(slot) == "table" then
                        for d = 1, #slot do
                            local item = slot[d]
                            if item == "tt_ammo" then slot[d] = "nagant_ammo"
                            elseif item == "tt_shell" then slot[d] = "nagant_shell"
                            elseif type(item) == "table" then
                                if item.id == "tt_ammo" then item.id = "nagant_ammo"
                                elseif item.id == "tt_shell" then item.id = "nagant_shell" end
                            end
                        end
                    end
                end
            elseif cid == "skeleton3" and type(ch.itemList) == "table" then
                for s = 1, #ch.itemList do
                    local slot = ch.itemList[s]
                    if type(slot) == "table" then
                        for d = 1, #slot do
                            local item = slot[d]
                            if type(item) == "table" and item.id == "tt_ammo" then
                                slot[#slot + 1] = { id = "pm_ammo", quantity = { 1, 5 } }
                                slot[#slot + 1] = { id = "nagant_ammo", quantity = { 1, 5 } }
                                break
                            end
                        end
                    end
                end
            end
        end
        return list
    end)

    -- 6g. Item Worth & Scavenger Chest Metadata
    ModAPI.onModule("lib.item_worth_list", function(list)
        if type(list) ~= "table" then return list end
        local seen = {}
        for i = 1, #list do
            local row = list[i]
            if type(row) == "table" and type(row[1]) == "string" then
                seen[row[1]] = true
            end
        end
        for _, def in ipairs(CALIBER_DEFS) do
            if not seen[def.ammoId] then
                list[#list + 1] = { def.ammoId, def.worth or 15 }
                seen[def.ammoId] = true
            end
            if def.shellId and not seen[def.shellId] then
                list[#list + 1] = { def.shellId, 1 }
                seen[def.shellId] = true
            end
        end
        return list
    end)

    ModAPI.onModule("lib.chest.obj_list.item_chest_list", function(list)
        if type(list) ~= "table" then return list end
        local entries = {}
        for _, def in ipairs(CALIBER_DEFS) do
            entries[#entries + 1] = { id = def.ammoId, quantity = 1, rare = 1 }
            if def.shellId then
                entries[#entries + 1] = { id = def.shellId, quantity = 1, rare = 1 }
            end
        end
        appendUniqueById(list, entries)
        return list
    end)

    -- 6h. Crafting Recipes & Workbench Unlocks
    ModAPI.onModule("lib.recipe.obj_list.recipe_list", function(list)
        if type(list) ~= "table" then return list end
        STATE.retained.recipeList = list
        local toAdd = {}
        for _, def in ipairs(CALIBER_DEFS) do
            if def.craftId and def.batch then
                local b = def.batch
                local need = {
                    { "lead", b.lead, true },
                    { "gunpowder", b.gp, true },
                    { "capsule", b.cap, true },
                }
                if b.mat and b.matQty then
                    need[#need + 1] = { b.mat, b.matQty, true }
                end
                need[#need + 1] = { "tools_tag", 1 }
                toAdd[#toAdd + 1] = {
                    id = def.craftId,
                    tagList = { "weapon", "workbench_tag" },
                    craft = {
                        exp = b.exp or 5,
                        sound = "craft",
                        spendTime = b.time or 8,
                        give = { { def.ammoId, b.qty, 0 } },
                        need = need,
                    },
                }
            end
            if def.reloadId and def.reload and def.shellId and not def.keepVanillaCore then
                local r = def.reload
                local need = {
                    { def.shellId, 1, true },
                    { "lead", r.lead, true },
                    { "gunpowder", r.gp, true },
                    { "capsule", r.cap, true },
                }
                if r.mat and r.matQty then
                    need[#need + 1] = { r.mat, r.matQty, true }
                end
                need[#need + 1] = { "tools_tag", 1 }
                toAdd[#toAdd + 1] = {
                    id = def.reloadId,
                    tagList = { "weapon", "workbench_tag" },
                    craft = {
                        exp = 2,
                        sound = "craft",
                        spendTime = 5,
                        give = { { def.ammoId, 1, 0 } },
                        need = need,
                    },
                }
            end
        end
        appendUniqueById(list, toAdd)
        reconcileAllCalibers(nil)
        return list
    end)

    ModAPI.onModule("lib.camp.obj_list.camp_bench_list", function(list)
        if type(list) ~= "table" then return list end
        STATE.retained.benchList = list
        reconcileAllCalibers("workbench_module")
        return list
    end)

    -- 6i. Settlement Traders & Caps Shop
    ModAPI.onModule("lib.base_npc.obj_list.product_buy_list", function(list)
        if type(list) ~= "table" then return list end
        STATE.retained.productBuyList = list
        local entries = {}
        for _, def in ipairs(CALIBER_DEFS) do
            if not def.keepVanillaCore and def.traderQty then
                entries[#entries + 1] = {
                    id = def.ammoId,
                    quantity = def.traderQty,
                    traderBuyMult = def.traderMult or 3,
                }
            end
        end
        appendUniqueById(list, entries)
        return list
    end)

    ModAPI.onModule("lib.base_npc.obj_list.trader_list", function(list)
        if type(list) ~= "table" then return list end
        STATE.retained.traderList = list
        reconcileAllCalibers("trader_module")
        return list
    end)

    ModAPI.onModule("lib.shop.obj_list.shop_list", function(list)
        if type(list) ~= "table" then return list end
        STATE.retained.shopList = list
        reconcileAllCalibers("shop_module")
        return list
    end)

    ModAPI.onModule("lib.config.shop_config", function(cfg)
        if type(cfg) ~= "table" then return cfg end
        STATE.retained.shopConfig = cfg
        reconcileAllCalibers(nil)
        return cfg
    end)

    -- 6j. World Scavenging, Lootboxes & Pet Wolf Ammo Search
    ModAPI.onModule("lib.loot.obj_list.miniloc_loot_list", function(list)
        if type(list) ~= "table" then return list end
        STATE.retained.minilocLootList = list
        reconcileAllCalibers("loot_module")
        return list
    end)

    ModAPI.onModule("lib.lootbox.obj_list.lootbox_list", function(list)
        if type(list) ~= "table" then return list end
        STATE.retained.lootboxList = list
        reconcileAllCalibers("lootbox_module")
        return list
    end)

    ModAPI.onModule("lib.ally.obj_list.ally_command_list", function(list)
        if type(list) ~= "table" then return list end
        STATE.retained.allyCmdList = list
        reconcileAllCalibers(nil)
        return list
    end)
end

-- =============================================================================
-- 7. TRILINGUAL LOCALIZATION (English + Russian + Vietnamese Auto-Sync)
-- =============================================================================
do
    local STR_EN = {}
    local STR_RU = {}
    local STR_VI = {}

    local function buildPairs(out, langKey, reloadFmt, batchFmt)
        for _, def in ipairs(CALIBER_DEFS) do
            local loc = def[langKey] or def.en
            local aName, aDesc, sName, sDesc = loc[1], loc[2], loc[3], loc[4]
            out[#out + 1] = { def.ammoId .. ".name", aName }
            out[#out + 1] = { def.ammoId .. ".description", aDesc }
            -- Override vanilla shop26_<id>_text placeholders on tt_ammo, ak74_ammo, mosin_ammo, shotgun_ammo!
            if def.keepVanillaCore then
                out[#out + 1] = { "shop26_" .. def.ammoId .. "_text", aDesc }
            end
            if def.shellId and sName then
                out[#out + 1] = { def.shellId .. ".name", sName }
                out[#out + 1] = { def.shellId .. ".description", sDesc or "" }
            end
            if def.reloadId and not def.keepVanillaCore then
                out[#out + 1] = { def.reloadId .. ".name", string.format(reloadFmt, aName) }
                out[#out + 1] = { def.reloadId .. ".description", aDesc }
            end
            if def.craftId and def.craftId ~= def.ammoId then
                out[#out + 1] = { def.craftId .. ".name", string.format(batchFmt, aName) }
                out[#out + 1] = { def.craftId .. ".description", aDesc }
            end
        end
    end

    buildPairs(STR_EN, "en", "%s (Reload)", "%s (Batch Craft)")
    buildPairs(STR_RU, "ru", "%s (переснаряжение)", "%s (партия)")
    buildPairs(STR_VI, "vi", "%s (Nhồi lại vỏ)", "%s (Chế tạo lô)")

    local function isVietnameseActive()
        local lang = (_G.main and _G.main.language and (_G.main.language.lang or _G.main.language.currentLang))
        if type(lang) == "string" then
            local low = string.lower(string.sub(lang, 1, 2))
            if low == "vi" then return true end
            if low == "en" or low == "ru" then return false end
        end
        if _G.main and _G.main.setting and type(_G.main.setting.get) == "function" then
            local okS, sv = pcall(_G.main.setting.get, _G.main.setting, "language")
            if okS and type(sv) == "string" then
                local low = string.lower(string.sub(sv, 1, 2))
                if low == "vi" then return true end
                if low == "en" or low == "ru" then return false end
            end
        end
        if _G.__vi_translation_font_hooked then
            return true
        end
        if type(ModAPI.modMeta) == "table" and ModAPI.modMeta["vietnamese_translation"] ~= nil then
            return true
        end
        return false
    end

    local function isRussianActive()
        local lang = (_G.main and _G.main.language and (_G.main.language.lang or _G.main.language.currentLang or _G.main.language.id))
        return type(lang) == "string" and string.sub(string.lower(lang), 1, 2) == "ru"
    end

    local function applyOverwritePairs(tbl, pairsList)
        if type(tbl) ~= "table" then return tbl end
        local idxByKey = {}
        for i = 1, #tbl do
            local row = tbl[i]
            if type(row) == "table" and type(row[1]) == "string" then
                idxByKey[row[1]] = i
            end
        end
        for i = 1, #pairsList do
            local p = pairsList[i]
            local ex = idxByKey[p[1]]
            if ex then
                tbl[ex][2] = p[2]
            else
                tbl[#tbl + 1] = { p[1], p[2] }
                idxByKey[p[1]] = #tbl
            end
        end
        return tbl
    end

    local NON_RU_LOCALES = {
        "en", "en_v2", "br", "br_v2", "ch", "ch_v2", "ch_tr", "ch_tr_v2",
        "de", "de_v2", "es", "es_v2", "fr", "fr_v2", "id", "id_v2",
        "it", "it_v2", "ja", "ja_v2", "ko", "ko_v2",
    }
    for _, code in ipairs(NON_RU_LOCALES) do
        ModAPI.onModule("lib.localization." .. code, function(tbl)
            local chosen = ((code == "en" or code == "en_v2") and isVietnameseActive()) and STR_VI or STR_EN
            return applyOverwritePairs(tbl, chosen)
        end)
    end
    ModAPI.onModule("lib.localization.ru_v2", function(tbl)
        return applyOverwritePairs(tbl, STR_RU)
    end)

    local function syncGlobalCaliberStrings()
        local activePairs = isRussianActive() and STR_RU or (isVietnameseActive() and STR_VI or STR_EN)
        local gs = _G.strings
        if type(gs) == "table" then
            for i = 1, #activePairs do
                local pair = activePairs[i]
                local fullKey, val = pair[1], pair[2]
                local dot = string.find(fullKey, ".", 1, true)
                if dot then
                    local id = string.sub(fullKey, 1, dot - 1)
                    local field = string.sub(fullKey, dot + 1)
                    if type(gs[id]) == "table" then
                        gs[id][field] = val
                    elseif gs[id] == nil then
                        gs[id] = { [field] = val }
                    end
                else
                    gs[fullKey] = val
                end
            end
        end

        -- Refresh cached `.name` and `.description` on live item objects in main.itemlist!
        local m = _G.main
        if type(m) == "table" and type(m.itemlist) == "table" and type(m.itemlist.get) == "function" then
            local langField = isRussianActive() and "ru" or (isVietnameseActive() and "vi" or "en")
            for _, def in ipairs(CALIBER_DEFS) do
                local loc = def[langField] or def.en
                local okA, aObj = pcall(m.itemlist.get, m.itemlist, def.ammoId)
                if okA and type(aObj) == "table" then
                    aObj.name = loc[1]
                    aObj.description = loc[2]
                end
                if def.shellId and loc[3] then
                    local okS, sObj = pcall(m.itemlist.get, m.itemlist, def.shellId)
                    if okS and type(sObj) == "table" then
                        sObj.name = loc[3]
                        sObj.description = loc[4] or ""
                    end
                end
            end
        end
    end

    STATE.syncStrings = syncGlobalCaliberStrings
    _G.__rc_sync_lang = syncGlobalCaliberStrings
end

-- =============================================================================
-- 8. LOAD-ORDER INDEPENDENT CLASS, BOOT, SAVE-LOAD & CROSS-MOD BRIDGES
-- =============================================================================
do
    local function patchLiveCaravanAndWeapons()
        local m = _G.main
        if type(m) ~= "table" or type(m.itemlist) ~= "table" or type(m.itemlist.get) ~= "function" then
            return
        end
        local function applyLive(map)
            for wId, spec in pairs(map) do
                local ok, obj = pcall(m.itemlist.get, m.itemlist, wId)
                if ok and type(obj) == "table" then
                    local shots = (type(obj.ammo) == "table" and tonumber(obj.ammo[2])) or 1
                    obj.ammo = { spec[1], shots }
                    if type(obj.events) == "table" and type(obj.events.usedInBattle) == "table" then
                        if spec[2] == false then
                            obj.events.usedInBattle.give = nil
                        elseif type(spec[2]) == "string" then
                            obj.events.usedInBattle.give = { { spec[2], { 0, shots } } }
                        end
                    end
                end
            end
        end
        applyLive(VANILLA_WEAPON_CHAMBERS)
        applyLive(SEASONAL_WEAPON_CHAMBERS)
    end

    local function bridgeEfdrMod()
        local efdr = _G.EFDR
        if type(efdr) ~= "table" then return end
        if efdr.__realisticCalibersBridged then return end
        efdr.__realisticCalibersBridged = true

        -- Update EFDR Loadout Kits (`pm` -> `pm_ammo`, `akm` -> `ammo_762x39`)
        if type(efdr.LOADOUT_KITS) == "table" then
            for i = 1, #efdr.LOADOUT_KITS do
                local kit = efdr.LOADOUT_KITS[i]
                local items = type(kit) == "table" and kit.items or nil
                if type(items) == "table" then
                    local hasPm, hasAkm = false, false
                    for j = 1, #items do
                        local it = items[j]
                        if type(it) == "table" then
                            if it.id == "pm" then hasPm = true
                            elseif it.id == "akm" or it.id == "akms" then hasAkm = true end
                        end
                    end
                    for j = 1, #items do
                        local it = items[j]
                        if type(it) == "table" then
                            if hasPm and it.id == "tt_ammo" then it.id = "pm_ammo"
                            elseif hasAkm and it.id == "ak74_ammo" then it.id = "ammo_762x39" end
                        end
                    end
                end
            end
        end

        -- Stock Prapor with 9x18mm Makarov and 7.62x39mm PS in EFDR
        if type(efdr.TRADERS) == "table" then
            for i = 1, #efdr.TRADERS do
                local tr = efdr.TRADERS[i]
                if type(tr) == "table" and tr.id == "prapor" and type(tr.offers) == "table" then
                    local seen = {}
                    for j = 1, #tr.offers do
                        local o = tr.offers[j]
                        if type(o) == "table" and o.id then seen[o.id] = true end
                    end
                    if not seen["pm_ammo"] then
                        tr.offers[#tr.offers + 1] = { id = "pm_ammo", qty = 30, cost = 4200, rep = 0, label = "30x 9x18mm Makarov" }
                    end
                    if not seen["ammo_762x39"] then
                        tr.offers[#tr.offers + 1] = { id = "ammo_762x39", qty = 30, cost = 11000, rep = 0, label = "30x 7.62x39mm PS" }
                    end
                end
            end
        end
        ModAPI.log(MOD_ID .. ": bridged EFDR loadouts & Prapor ammo stock")
    end

    local function extractAddedItemId(a, b)
        if type(a) == "table" and type(a.id) == "string" then
            return a.id
        end
        if type(b) == "table" and type(b.id) == "string" then
            return b.id
        end
        if type(a) == "string" then
            return a
        end
        if type(b) == "string" then
            return b
        end
        return nil
    end

    local function wrapInventoryTable(inv)
        if type(inv) ~= "table" then return end
        for _, fnName in ipairs({ "add", "putItemTo", "addItemInfo" }) do
            if type(inv[fnName]) == "function" and not inv["__rcal_wrap_" .. fnName] then
                inv["__rcal_wrap_" .. fnName] = true
                local origFn = inv[fnName]
                inv[fnName] = function(a, b, ...)
                    local r1, r2, r3 = origFn(a, b, ...)
                    local itemId = extractAddedItemId(a, b)
                    if type(itemId) == "string" and (STATE.seasonalWeaponIds[itemId] or DUAL_AMMO_SECONDARY[itemId]) then
                        reconcileAllCalibers("acquired:" .. itemId)
                    end
                    return r1, r2, r3
                end
            end
        end
    end

    ModAPI.onModule("lib.inventory", function(invMod)
        wrapInventoryTable(invMod)
        if type(_G.main) == "table" and type(_G.main.inventory) == "table" then
            wrapInventoryTable(_G.main.inventory)
        end
        return invMod
    end)

    ModAPI.onModule("lib.items.method.item_method", function(itemMethod)
        if type(itemMethod) == "table" then
            for _, fnName in ipairs({ "addProtectQuantity", "setProtectQuantity" }) do
                if type(itemMethod[fnName]) == "function" and not itemMethod["__rcal_wrap_" .. fnName] then
                    itemMethod["__rcal_wrap_" .. fnName] = true
                    local origFn = itemMethod[fnName]
                    itemMethod[fnName] = function(selfObj, ...)
                        local r1, r2, r3 = origFn(selfObj, ...)
                        local itemId = type(selfObj) == "table" and selfObj.id or nil
                        if type(itemId) == "string" and STATE.seasonalWeaponIds[itemId] then
                            reconcileAllCalibers("acquired_protect:" .. itemId)
                        end
                        return r1, r2, r3
                    end
                end
            end
        end
        return itemMethod
    end)

    local function installLiveInventoryWatchers()
        local m = _G.main
        if type(m) ~= "table" then return end
        wrapInventoryTable(m.inventory)
        local eq = m.equipment
        if type(eq) == "table" and type(eq.wearWeapon) == "function" and not eq.__rcal_wear_wrapped then
            eq.__rcal_wear_wrapped = true
            local origWear = eq.wearWeapon
            eq.wearWeapon = function(a, b, ...)
                local r1, r2, r3 = origWear(a, b, ...)
                local itemId = extractAddedItemId(a, b)
                if type(itemId) == "string" and STATE.seasonalWeaponIds[itemId] then
                    reconcileAllCalibers("equipped:" .. itemId)
                end
                return r1, r2, r3
            end
        end
    end

    -- Run immediately after `main.itemlist:initAll()` finishes loading ALL 28 item modules across ALL mods
    -- (before `recipe`, `loot`, `baseNpc`, `camp`, `shop`, `lootbox` initialize in `loading_list`!)
    if type(ModAPI.wrapClassMethod) == "function" then
        ModAPI.wrapClassMethod("item", "initAll", function(origFn, selfObj, ...)
            local r1, r2, r3 = origFn(selfObj, ...)
            patchLiveCaravanAndWeapons()
            reconcileAllCalibers("itemlist_initAll")
            return r1, r2, r3
        end)
    end

    if ModAPI.events and type(ModAPI.events.on) == "function" then
        ModAPI.events.on("game:load:post", function()
            patchLiveCaravanAndWeapons()
            reconcileAllCalibers("save_loaded")
            STATE.syncStrings()
        end)
    end

    ModAPI.onGameBoot(function()
        patchLiveCaravanAndWeapons()
        reconcileAllCalibers("game_boot")
        STATE.syncStrings()
        bridgeEfdrMod()
        installLiveInventoryWatchers()

        -- Re-sync strings after vietnamese_translation's 50ms & 400ms timers so realistic caliber names stay intact!
        if timer and type(timer.performWithDelay) == "function" then
            timer.performWithDelay(120, function()
                reconcileAllCalibers(nil)
                STATE.syncStrings()
                bridgeEfdrMod()
            end)
            timer.performWithDelay(550, function()
                STATE.syncStrings()
            end)
        end
    end)
end

-- Public API for cross-mod & live test introspection
_G.RealisticCalibers = {
    version = MOD_VERSION,
    getCaliberDefs = function() return CALIBER_DEFS end,
    getCaliberByAmmo = function(ammoId) return CALIBER_BY_AMMO[ammoId] end,
    getShellForAmmo = function(ammoId) return SHELL_FOR_AMMO[ammoId] end,
    isCaliberActive = function(ammoId) return STATE.activeCalibers[ammoId] == true end,
    isCaliberHidden = function(ammoId) return STATE.hiddenCalibers[ammoId] == true end,
    getActiveCalibers = function()
        local out = {}
        for k, v in pairs(STATE.activeCalibers) do
            if v then out[#out + 1] = k end
        end
        table.sort(out)
        return out
    end,
    getHiddenCalibers = function()
        local out = {}
        for k, v in pairs(STATE.hiddenCalibers) do
            if v then out[#out + 1] = k end
        end
        table.sort(out)
        return out
    end,
    refresh = function(reason)
        return reconcileAllCalibers(reason or "manual_refresh")
    end,
}
