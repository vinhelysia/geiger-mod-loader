-- Workbench & Blueprint Performance Engine (Standalone mirror of ModLoader v1.7.5)
-- Returns (perfTable, mode) where mode is 'builtin_active' or 'mod_installed'.
return function(ModAPI, writeModLog)
local function installWorkbenchPerformanceHooks()
    if type(_G.__dayr_workbench_perf_v1) == "table" and type(_G.__dayr_workbench_perf_v1.version) == "number" and _G.__dayr_workbench_perf_v1.version >= 1 then
        return _G.__dayr_workbench_perf_v1, "builtin_active"
    end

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

    -- 1. O(1) Nearest-Settlement Blueprint Cache
    local bpCache = { map = nil, qx = nil, qy = nil, expT = -1, rev = -1 }

    local function rebuildBlueprintMap(m, origGetUnlock, selfObj, param, qx, qy, now)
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
            if not recId then
                return nil
            end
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
                local built, ok = rebuildBlueprintMap(m, origGetUnlock, selfObj, param, qx, qy, now)
                if not ok then
                    return origGetUnlock(selfObj, param)
                end
                map = built
            else
                perf.stats.bpHits = perf.stats.bpHits + 1
            end
            return map[recId]
        end
        return bm
    end

    ModAPI.onModule("lib.camp.method.camp_bench_method", patchCampBenchMethod)
    if type(package.loaded["lib.camp.method.camp_bench_method"]) == "table" then
        patchCampBenchMethod(package.loaded["lib.camp.method.camp_bench_method"])
    end

    -- 2. Viewport-Virtualized player_camp_workbench + O(1) Slot Selection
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
            if timer and type(timer.cancel) == "function" then
                pcall(timer.cancel, t)
            end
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
        if type(tmpl) ~= "table" or type(tmpl.action) ~= "function" or tmpl.__wbPerfFastSelect then
            return
        end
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
        local function hideRows(itemTable, gm, first, last)
            for r0 = first, last do
                local rowSlots = gm.rows[r0]
                if rowSlots then
                    for s = 1, #rowSlots do
                        local slot = itemTable[rowSlots[s].viewObjId]
                        if slot and slot.isVisible ~= false then
                            slot.isVisible = false
                        end
                    end
                end
            end
        end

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
            if type(btnApi) ~= "table" or type(btnApi.create) ~= "function" or type(itemTable) ~= "table" then
                return
            end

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
                    -- Only visit rows in the buffered viewport and rows leaving the previous window.
                    local first, last = 0, -1
                    if not (gBot < minY or gTop > maxY) then
                        first = math.max(0, math.floor((minY - gTop - headerH) / cellW) - 2)
                        last = math.min(gm.maxRow0, math.ceil((maxY - gTop - headerH) / cellW) + 1)
                    end
                    local oldFirst = forceUpdateVisible and 0 or gm._windowFirst or 0
                    local oldLast = forceUpdateVisible and gm.maxRow0 or gm._windowLast or gm.maxRow0
                    if oldFirst < first then
                        hideRows(itemTable, gm, oldFirst, math.min(oldLast, first - 1))
                    end
                    if oldLast > last then
                        hideRows(itemTable, gm, math.max(oldFirst, last + 1), oldLast)
                    end
                    gm._windowFirst, gm._windowLast = first, last
                    if first > last then
                        gm.visibleCount = 0
                    else
                        local visInGroup = 0
                        for r0 = first, last do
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
                                            if wasHidden then
                                                slot.isVisible = true
                                            end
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
                                        if slot and slot.isVisible ~= false then
                                            slot.isVisible = false
                                        end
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
                for okKey in pairs(groupObj._wbOwnedKeys) do
                    removeDisplayEntry(itemTable, okKey)
                end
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
            titleObj = m.button:create({
                parent = groupObj,
                template = "pcamp_wb_recipe_group",
                top = -groupH * 0.5,
            })
            if titleObj then
                titleObj._wbIsButton = true
                itemTable[titleKey] = titleObj
            end
        end
        if titleObj then
            ownedKeys[titleKey] = true
            if titleObj.title and type(titleObj.title.setText) == "function" then
                titleObj.title:setText(gData.groupName)
            end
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
                        parent = groupObj,
                        image = "pcamp_line",
                        width = cellW * rowsCount,
                        height = lineThick,
                        rotation = 90,
                        color = "pcamp_brown",
                        blendMode = "multiply",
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
                        parent = groupObj,
                        image = "pcamp_line",
                        width = cellW * cols,
                        height = lineThick,
                        color = "pcamp_brown",
                        blendMode = "multiply",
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
        if type(def) ~= "table" or def.id ~= "player_camp_workbench" or def.__wbPerfPatched then
            return
        end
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

        if not priv then
            return
        end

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
            if wbUi._wbScrollListener or not Runtime or type(Runtime.addEventListener) ~= "function" then
                return
            end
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
            if not wbUi.benchInfo or not wbUi.benchObj then
                return
            end

            local t0 = nowTimerMs()
            cancelAllWbTimers(wbUi)

            local selectedCat = wbUi.selectedCategoryId
            local catBtn = type(wbUi.categoryTable) == "table" and wbUi.categoryTable[selectedCat] or nil
            local catData = (type(catBtn) == "table" and type(catBtn.categoryData) == "table") and catBtn.categoryData or {}
            local groupDataList = wbUi.benchObj:getRecipeGroupDataList({
                info = wbUi.benchInfo,
                category = selectedCat,
                notGroup = catData.notGroup,
                groupName = catData.groupName,
            }) or {}

            local cols = 6
            local contH = (type(wbUi.itemCont.getHeight) == "function" and wbUi.itemCont:getHeight())
                or wbUi.itemCont.height or 0
            local totalH = 0
            local totalSlots = 0
            local keepKeys = {}
            local groupsMeta = {}
            local slotsByRecId = {}
            local preselectedMeta = nil
            local itemTable = wbUi.itemTable

            local groupCount = #groupDataList
            for g = 1, groupCount do
                local gData = groupDataList[g]
                local groupKey, groupObj, prefix, recList, groupH, ownedKeys = buildGroupGeometry(
                    wbUi, gData, g, groupCount, selectedCat, cols, headerH, cellW, contH, totalH
                )
                keepKeys[groupKey] = true
                for okKey in pairs(ownedKeys) do
                    keepKeys[okKey] = true
                end

                local rows = {}
                local maxRow0 = 0
                for idx = 1, #recList do
                    local recData = recList[idx]
                    local recId = (type(recData) == "table" and type(recData.recipeObj) == "table" and recData.recipeObj.id)
                        or ("empty" .. tostring(idx))
                    local viewObjId = prefix .. recId
                    keepKeys[viewObjId] = true
                    ownedKeys[viewObjId] = true
                    totalSlots = totalSlots + 1

                    local rListById = slotsByRecId[recId]
                    if not rListById then
                        rListById = {}
                        slotsByRecId[recId] = rListById
                    end
                    rListById[#rListById + 1] = viewObjId

                    local r0 = math.floor((idx - 1) / cols)
                    local c0 = (idx - 1) % cols
                    if r0 > maxRow0 then maxRow0 = r0 end
                    local slotTop = -groupH * 0.5 + headerH + cellW * r0
                    local slotX = -cellW * (cols * 0.5 - 0.5) + cellW * c0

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
                        if not wbUi.selectedViewObjId then
                            wbUi.selectedViewObjId = viewObjId
                        end
                    end

                    local existing = itemTable[viewObjId]
                    if existing then
                        existing.recipeInfo = recData
                        existing.viewObjId = viewObjId
                        existing._wbDirty = true
                    end

                    local rowArr = rows[r0]
                    if not rowArr then
                        rowArr = {}
                        rows[r0] = rowArr
                    end
                    rowArr[#rowArr + 1] = {
                        viewObjId = viewObjId,
                        recId = recId,
                        recData = recData,
                        top = slotTop,
                        x = slotX,
                    }
                end

                totalH = totalH + groupH
                groupsMeta[g] = {
                    groupObj = groupObj,
                    groupH = groupH,
                    rows = rows,
                    maxRow0 = maxRow0,
                    visibleCount = 0,
                }
            end

            for k in pairs(itemTable) do
                if not keepKeys[k] then
                    removeDisplayEntry(itemTable, k)
                end
            end

            local matCount = 0
            for _, vList in pairs(slotsByRecId) do
                for i = 1, #vList do
                    if itemTable[vList[i]] then
                        matCount = matCount + 1
                    end
                end
            end
            perf.stats.materializedSlots = matCount
            perf.stats.totalSlots = totalSlots

            wbUi._wbGroupsMeta = groupsMeta
            wbUi._wbSlotsByRecId = slotsByRecId

            wbUi.itemCont:update()
            if wbUi.selectedCategoryIdOld ~= selectedCat then
                wbUi.itemCont:scrollTop()
            end
            wbUi.selectedCategoryIdOld = selectedCat

            if preselectedMeta and type(wbUi.itemCont.scrollToPosition) == "function" then
                local gm = groupsMeta[preselectedMeta.groupIdx]
                local gObj = gm and gm.groupObj or nil
                if gObj and type(gObj.y) == "number" then
                    local bodyY = (wbUi.itemCont.body and wbUi.itemCont.body.y) or (contH * 0.5)
                    local rTop = bodyY + gObj.y - gm.groupH * 0.5 + headerH + preselectedMeta.r0 * cellW
                    if rTop > contH - cellW then
                        local maxOff = math.max(0, totalH - contH)
                        local targetOff = math.max(0, math.min(maxOff, rTop - contH * 0.35))
                        wbUi.itemCont:scrollToPosition({ y = -targetOff, time = 0 })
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

    if type(_G.main) == "table" then
        if type(_G.main.interface) == "table" and type(_G.main.interface.table) == "table" then
            patchWorkbenchWindowDef(_G.main.interface.table["player_camp_workbench"])
        end
        if type(_G.main.camp) == "table" and type(_G.main.camp.bench) == "table" then
            local wb = type(_G.main.camp.bench.get) == "function" and _G.main.camp.bench:get("workbench") or nil
            local mt = type(wb) == "table" and getmetatable(wb) or nil
            if type(mt) == "table" and type(mt.__index) == "table" then
                patchCampBenchMethod(mt.__index)
            end
        end
    end

    writeModLog("geiger_performance_pack: installed Workbench O(1) blueprint cache + virtualized UI engine (v1)")
    return perf, "mod_installed"
end
    return installWorkbenchPerformanceHooks()
end
