-- Map tile update memoization for the Geiger Performance Suite.
-- lib.map.map priv.updateQuadPart (function <?:804,853> at 0100C698, build
-- 1.922.3.5) builds a new composite fill (3 tables plus the biome path string)
-- and reassigns part.bg.fill.effect on every call. Its own early exit is
-- "if preload.id == part.textureId and part.textureId then return end"
-- (bytecode 73-79), but part.textureId is assigned from textureObj.id, which is
-- nil, so the early return never fires. The probe measured a fill rebuild on
-- 100% of calls (528/528). Wrapping
-- priv.updateQuadPart outermost lets an unchanged part skip the rebuild while
-- still writing the per-call zoom/relief fields with the vanilla formulas
-- (zoom=(0.24-max(zoom,0.005))/0.235, relief=winter?0.98:0.95).
-- Kill switch: _G.GEIGER_PERF_DISABLE = { map_memo = true }.

return function(ModAPI, logPerf, suite)
    if type(suite) ~= "table" then
        return nil, "no_suite"
    end
    if rawget(_G, "__geigerMapMemoArmed") == true then
        return suite.status and suite.status.mapMemo == "active" and "active" or "armed"
    end
    if type(debug) ~= "table" or type(debug.getupvalue) ~= "function" then
        return nil, "no_debug_getupvalue"
    end

    local stats = {
        hits = 0,
        misses = 0,
        wraps = 0,
    }
    suite.mapMemoStats = stats

    local booted = false

    local function getMapTable(preferred)
        local gMain = rawget(_G, "main")
        local mainMap = type(gMain) == "table" and gMain.map or nil
        if type(mainMap) == "table" and type(mainMap.updateTiles) == "function" then
            return mainMap
        end
        if type(preferred) == "table" and type(preferred.updateTiles) == "function" then
            return preferred
        end
        local loaded = type(package) == "table" and type(package.loaded) == "table"
            and package.loaded["lib.map.map"] or nil
        if type(loaded) == "table" and type(loaded.updateTiles) == "function" then
            return loaded
        end
        return nil
    end

    local function getPrivateFromMap(mapTbl)
        if type(mapTbl) ~= "table" or type(mapTbl.updateTiles) ~= "function" then
            return nil
        end
        for index = 1, 4 do
            local ok, name, value = pcall(debug.getupvalue, mapTbl.updateTiles, index)
            if not ok or name == nil then
                break
            end
            if type(value) == "table" and type(value.updateQuadPart) == "function" then
                return value
            end
        end
        return nil
    end

    local function installPriv(mapTbl)
        local priv = getPrivateFromMap(mapTbl)
        if not priv then
            return false
        end
        if priv.__geigerMapMemoWrapped == true then
            return true
        end
        local orig = priv.updateQuadPart
        local mapRef = mapTbl
        local wrapped = function(tile, quad, qx, qy, partIdx, ...)
            local partList = type(quad) == "table" and quad.partList or nil
            local part = type(partList) == "table" and partList[partIdx] or nil
            if type(part) ~= "table" or type(tile) ~= "table" then
                return orig(tile, quad, qx, qy, partIdx, ...)
            end
            local gMain = rawget(_G, "main")
            local graphic = type(gMain) == "table" and gMain.graphic or nil
            local weather = type(gMain) == "table" and gMain.weather or nil
            local textureMgr = type(gMain) == "table" and gMain.texture or nil
            if type(graphic) ~= "table" or type(weather) ~= "table" or type(textureMgr) ~= "table"
                or type(graphic.getConfigObj) ~= "function" or type(graphic.getConfigMap) ~= "function"
                or type(weather.checkWinter) ~= "function" or type(textureMgr.getPreloadResource) ~= "function"
            then
                return orig(tile, quad, qx, qy, partIdx, ...)
            end

            local configObj = graphic:getConfigObj()
            if type(configObj) ~= "table" then
                return orig(tile, quad, qx, qy, partIdx, ...)
            end
            local lowFilter = configObj.isLowFilter and true or false
            local isWinter = weather:checkWinter() and true or false
            local configMap = graphic:getConfigMap()
            if type(configMap) ~= "table" then
                return orig(tile, quad, qx, qy, partIdx, ...)
            end
            local atlasTex
            if isWinter then
                atlasTex = configMap.textureWinter
                if atlasTex == nil or atlasTex == false then
                    atlasTex = configMap.texture
                end
            else
                atlasTex = configMap.texture
            end
            local atlasRes = textureMgr:getPreloadResource(atlasTex)
            if atlasRes == nil then
                return orig(tile, quad, qx, qy, partIdx, ...)
            end

            local tileId = tile.id
            local bg = part.bg
            local texObj = part.textureObj
            local fill = type(bg) == "table" and bg.fill or nil
            local effect = (type(fill) == "table" or type(fill) == "userdata") and fill.effect or nil
            local oldFill = fill
            if part._geigerMapMemoValid == true
                and part._geigerMapMemoTileId == tileId
                and part._geigerMapMemoPartIdx == partIdx
                and part._geigerMapMemoQx == qx
                and part._geigerMapMemoQy == qy
                and part._geigerMapMemoBg == bg
                and type(bg) == "table"
                and type(bg.removeSelf) == "function"
                and part._geigerMapMemoTexObj == texObj
                and part._geigerMapMemoAtlas == atlasRes
                and part._geigerMapMemoLowFilter == lowFilter
                and part._geigerMapMemoWinter == isWinter
                and effect ~= nil
            then
                local group = mapRef.group
                if type(group) == "table" and type(mapRef.getZoom) == "function" then
                    local zoom = mapRef:getZoom(group.xScale)
                    if type(zoom) == "number" and zoom == zoom then
                        if type(effect) == "table" or type(effect) == "userdata" then
                            effect.zoom = (0.24 - math.max(zoom, 0.005)) / 0.235
                            effect.relief = isWinter and 0.98 or 0.95
                            part.textureId = texObj.id
                            stats.hits = stats.hits + 1
                            return
                        end
                    end
                end
            end

            local result = orig(tile, quad, qx, qy, partIdx, ...)
            stats.misses = stats.misses + 1
            local afterBg = part.bg
            local afterFill = type(afterBg) == "table" and afterBg.fill or nil
            local afterTexObj = part.textureObj
            local afterEffect = (type(afterFill) == "table" or type(afterFill) == "userdata") and afterFill.effect or nil
            local textOk = type(afterTexObj) == "table" or type(afterTexObj) == "userdata"
            if type(afterBg) == "table"
                and type(afterBg.removeSelf) == "function"
                and (type(afterFill) == "table" or type(afterFill) == "userdata")
                and afterFill ~= oldFill
                and afterEffect ~= nil
                and textOk
                and part.textureId == afterTexObj.id
            then
                part._geigerMapMemoValid = true
                part._geigerMapMemoTileId = tileId
                part._geigerMapMemoPartIdx = partIdx
                part._geigerMapMemoQx = qx
                part._geigerMapMemoQy = qy
                part._geigerMapMemoBg = afterBg
                part._geigerMapMemoTexObj = afterTexObj
                part._geigerMapMemoAtlas = atlasRes
                part._geigerMapMemoLowFilter = lowFilter
                part._geigerMapMemoWinter = isWinter
            end
            return result
        end
        priv.updateQuadPart = wrapped
        priv.__geigerMapMemoWrapped = true
        stats.wraps = stats.wraps + 1
        if type(suite.status) == "table" then
            suite.status.mapMemo = "active"
        end
        if type(logPerf) == "function" then
            pcall(logPerf, "map_memo: active")
        end
        return true
    end

    local function ensureUpdateHook(preferred)
        local mapTbl = getMapTable(preferred)
        if not mapTbl then
            return false
        end
        if mapTbl.__geigerMapMemoUpdateHooked == true then
            return true
        end
        local updateFn = mapTbl.update
        if type(updateFn) ~= "function" then
            return false
        end
        mapTbl.__geigerMapMemoUpdateHooked = true
        local function hookedUpdate(selfObj, ...)
            local installed = installPriv(mapTbl)
            if installed and mapTbl.update == hookedUpdate then
                mapTbl.update = updateFn
                mapTbl.__geigerMapMemoUpdateHooked = false
            end
            return updateFn(selfObj, ...)
        end
        mapTbl.update = hookedUpdate
        return true
    end

    if type(ModAPI) == "table" and type(ModAPI.onModule) == "function" then
        ModAPI.onModule("lib.map.map", function(tbl)
            if booted then
                ensureUpdateHook(tbl)
            end
            return tbl
        end)
    end

    if type(ModAPI) == "table" and type(ModAPI.onGameBoot) == "function" then
        ModAPI.onGameBoot(function()
            booted = true
            ensureUpdateHook(nil)
        end)
    else
        booted = true
        ensureUpdateHook(nil)
    end

    rawset(_G, "__geigerMapMemoArmed", true)
    return "armed"
end
