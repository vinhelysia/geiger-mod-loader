-- Geiger LAN Co-op Native Day R Online Bridge (geiger_lan_coop v2.0.0)
-- Wires Day R 1.920.1.2's real Online UI & map systems to Geiger LAN Co-op in memory:
--   1. Exact vanilla other-player map icons (main.map:updateOnline + playerOnline + speech bubbles + Global Map pins)
--   2. Bottom-left HUD Chat & Social buttons (panel_clan_chat, panel_clan, panel_gift, flag_gift, no red offline badge)
--   3. Unrestricted native Day R Chat (ui_chat + collapsible overworld chat_mini, 0 cooldowns, all channels, /to whispers)
--   4. Unrestricted Ground-Drop Send Parcel (droplist_gift -> player_choose -> giftController -> ui_gift, 0 banned items)
--   5. Native Co-op Battle Help (ui_battle_meet '+' Ally button -> player_choose -> myAllyOnline tactical ally spawn)
-- Never sets character.table.online = true on disk, keeping offline saves 100% clean.

local Bridge = {}

local abs, floor, max, min = math.abs, math.floor, math.max, math.min
local sbyte, sformat, srep, ssub = string.byte, string.format, string.rep, string.sub
local tconcat, tsort = table.concat, table.sort

local function utf8CharCount(s)
    s = tostring(s or "")
    if type(_G.utf8) == "table" and type(_G.utf8.len) == "function" then
        local okU, n = pcall(_G.utf8.len, s)
        if okU and type(n) == "number" then return n end
    end
    local count = 0
    for i = 1, #s do
        local b = sbyte(s, i)
        if b < 128 or b >= 192 then
            count = count + 1
        end
    end
    return count
end

function Bridge.create(ModAPI, Core, ctrl, callbacks)
    callbacks = type(callbacks) == "table" and callbacks or {}
    local B = {
        ModAPI = ModAPI,
        Core = Core,
        ctrl = ctrl,
        installed = false,
        tempOnlineDepth = 0,
        lastPeerCoords = {},
        globalPinGroup = nil,
    }

    local function withTempOnline(fn, ...)
        B.tempOnlineDepth = B.tempOnlineDepth + 1
        local ok, r1, r2, r3 = pcall(fn, ...)
        B.tempOnlineDepth = max(0, B.tempOnlineDepth - 1)
        if not ok then
            if ModAPI and ModAPI.log then
                ModAPI.log("[geiger_lan_coop] bridge pcall warning: " .. tostring(r1))
            end
            return nil
        end
        return r1, r2, r3
    end

    local function safeGetUi(mainTbl, winId)
        if type(mainTbl) ~= "table" or type(mainTbl.interface) ~= "table"
            or type(mainTbl.interface.getObj) ~= "function" then
            return nil
        end
        local okU, uiObj = pcall(mainTbl.interface.getObj, mainTbl.interface, winId)
        if okU and type(uiObj) == "table" then
            return uiObj
        end
        return nil
    end

    function B.isLanActive()
        return ctrl.mode ~= "idle"
    end

    -- ------------------------------------------------------------------------
    -- 1. Sync Squad Roster -> main.server "playerList" + Exact Vanilla Map Icons
    -- ------------------------------------------------------------------------
    function B.syncOnlinePlayerList()
        local mainTbl = _G.main
        if type(mainTbl) ~= "table" or type(mainTbl.server) ~= "table" or type(mainTbl.server.edit) ~= "function" then
            return
        end

        if not B.isLanActive() or not Core.isInOfflineGame() then
            pcall(mainTbl.server.edit, mainTbl.server, "playerList", {})
            pcall(mainTbl.server.edit, mainTbl.server, "countOnline", 0)
            if mainTbl.map and type(mainTbl.map.playerObj) == "table" then
                for pid, pobj in pairs(mainTbl.map.playerObj) do
                    if pobj and pobj.transObj and type(transition) == "table" and type(transition.cancel) == "function" then
                        pcall(transition.cancel, pobj.transObj)
                        pobj.transObj = nil
                    end
                    if pobj and type(pobj.removeSelf) == "function" then
                        pcall(pobj.removeSelf, pobj)
                    end
                    mainTbl.map.playerObj[pid] = nil
                end
            end
            local layerOnline = mainTbl.map and mainTbl.map.layer and mainTbl.map.layer.online
            if layerOnline and type(layerOnline.numChildren) == "number" then
                for idx = layerOnline.numChildren, 1, -1 do
                    local ch = layerOnline[idx]
                    if ch and type(ch.removeSelf) == "function" then
                        pcall(ch.removeSelf, ch)
                    end
                end
            end
            B.lastPeerCoords = {}
            B.clearGlobalMapPins()
            return
        end

        local myPos = mainTbl.character and mainTbl.character.table and mainTbl.character.table.position
        local myX = (type(myPos) == "table" and tonumber(myPos.x)) or 0
        local myY = (type(myPos) == "table" and tonumber(myPos.y)) or 0

        local pList = {}
        local roster = ctrl.squadRoster or {}
        for i = 1, #roster do
            local m = roster[i]
            if type(m) == "table" and m.id ~= ctrl.playerId and m.inGame ~= false then
                local wx = tonumber(m.x) or 0
                local wy = tonumber(m.y) or 0
                if wx ~= 0 or wy ~= 0 then
                    local distWu = Core.distanceWorldUnits(myX, myY, wx, wy)
                    local armorIcon, armorAnim = Core.resolveArmorVisuals(m.armorId, m.armorIconId, m)
                    local dispName = tostring(m.name or m.id)
                    pList[#pList + 1] = {
                        id = tostring(m.id),
                        userId = tostring(m.id),
                        name = dispName,
                        nameShort = ssub(dispName, 1, 17),
                        info = {},
                        armorId = tostring(m.armorId or "nil"),
                        armorIcon = armorIcon,
                        armorAnimationData = armorAnim,
                        level = tonumber(m.level) or 1,
                        hp = tonumber(m.hp) or 100,
                        transport = tostring(m.transport or "On Foot"),
                        x = wx,
                        y = wy,
                        distance = distWu,
                    }
                end
            end
        end

        -- Pre-create missing playerObj entries BEFORE server:edit("playerList") and updateOnline()
        -- so Day R's 50ms delayed timer in lib.map.map:updateOnline never races and leaks a duplicate 256px unscaled icon!
        local pObjMap = mainTbl.map and mainTbl.map.playerObj
        local pOnline = mainTbl.map and mainTbl.map.playerOnline
        local mapScale = (mainTbl.map and mainTbl.map.group and mainTbl.map.group.yScale) or 1
        local activeSet = {}

        if type(pObjMap) == "table" and type(pOnline) == "table" then
            for i = 1, #pList do
                local entry = pList[i]
                local pid = entry.id
                activeSet[pid] = true
                local pObj = pObjMap[pid]
                if not pObj and type(pOnline.create) == "function" then
                    local okCr, created = pcall(pOnline.create, pOnline, entry)
                    if okCr and created then
                        pObjMap[pid] = created
                        pObj = created
                    end
                end
                if pObj then
                    pObj._geigerLanPid = pid
                    if not pObj._geigerLanTapWired and type(pObj.addEventListener) == "function" then
                        pObj._geigerLanTapWired = true
                        pObj:addEventListener("tap", function()
                            if type(callbacks.onTapMapPlayer) == "function" then
                                callbacks.onTapMapPlayer(entry)
                                return true
                            end
                            return false
                        end)
                    end
                    B.lastPeerCoords[pid] = { x = entry.x, y = entry.y }
                end
            end

            -- Remove disconnected peer chips immediately
            for pid, oldObj in pairs(pObjMap) do
                if not activeSet[pid] then
                    if oldObj and oldObj.transObj and type(transition) == "table" and type(transition.cancel) == "function" then
                        pcall(transition.cancel, oldObj.transObj)
                        oldObj.transObj = nil
                    end
                    if oldObj and type(oldObj.removeSelf) == "function" then
                        pcall(oldObj.removeSelf, oldObj)
                    end
                    pObjMap[pid] = nil
                    B.lastPeerCoords[pid] = nil
                end
            end
        end

        pcall(mainTbl.server.edit, mainTbl.server, "playerList", pList)
        pcall(mainTbl.server.edit, mainTbl.server, "countOnline", max(1, #roster))
        pcall(mainTbl.server.edit, mainTbl.server, "name", ctrl.playerName)
        _G.IS_CHAT_PLAYER_COUNT_VISIBLE = true

        if mainTbl.map and type(mainTbl.map.updateOnline) == "function" then
            withTempOnline(function()
                mainTbl.map:updateOnline(mapScale)
            end)

            -- Sweep any stray orphaned display objects in layer.online that are not in playerObj
            local layerOnline = mainTbl.map.layer and mainTbl.map.layer.online
            if layerOnline and type(layerOnline.numChildren) == "number" and type(pObjMap) == "table" then
                local validObjs = {}
                for _, obj in pairs(pObjMap) do
                    if obj then
                        validObjs[obj] = true
                        if obj.group then validObjs[obj.group] = true end
                    end
                end
                for idx = layerOnline.numChildren, 1, -1 do
                    local ch = layerOnline[idx]
                    if ch and not validObjs[ch] and type(ch.removeSelf) == "function" then
                        pcall(ch.removeSelf, ch)
                    end
                end
            end

            if mainTbl.map.player and type(mainTbl.map.player.updateArrowPlayer) == "function" then
                withTempOnline(function()
                    mainTbl.map.player:updateArrowPlayer()
                end)
            end
        end

        B.updateGlobalMapPins(pList)
    end

    function B.clearGlobalMapPins()
        if B.globalPinGroup then
            pcall(function() B.globalPinGroup:removeSelf() end)
            B.globalPinGroup = nil
        end
    end

    function B.updateGlobalMapPins(pList)
        local mainTbl = _G.main
        local gMap = mainTbl and mainTbl.map and mainTbl.map.global
        if type(gMap) ~= "table" or not gMap.isOpen or not gMap.group or not gMap.group.insert or not pList or #pList == 0 then
            B.clearGlobalMapPins()
            return
        end
        B.clearGlobalMapPins()
        local okG, grp = pcall(display.newGroup)
        if not okG or not grp then return end
        local parentGrp = gMap.mapGroup or gMap.group
        local okIns = pcall(function() parentGrp:insert(grp) end)
        if not okIns then
            pcall(function() grp:removeSelf() end)
            return
        end
        B.globalPinGroup = grp

        local tileSize = (mainTbl.config and mainTbl.config.map and mainTbl.config.map:get("tileSize")) or 512
        for i = 1, #pList do
            local entry = pList[i]
            local gx = entry.x * tileSize
            local gy = entry.y * tileSize
            pcall(function()
                local ring = display.newCircle(grp, gx, gy, 14)
                ring:setFillColor(0.22, 0.85, 0.34, 0.92)
                ring.strokeWidth = 2
                ring:setStrokeColor(0.05, 0.12, 0.05, 0.95)
                local lbl = display.newText({
                    parent = grp,
                    text = entry.nameShort,
                    x = gx,
                    y = gy - 22,
                    font = native and native.systemFontBold or "Arial",
                    fontSize = 13,
                })
                lbl:setFillColor(0.95, 0.98, 0.88, 1)
            end)
        end
    end

    -- ------------------------------------------------------------------------
    -- 2. Sync Unrestricted LAN Chat -> Native Day R ui_chat & chat_mini + Speech Bubble
    -- ------------------------------------------------------------------------
    function B.syncChatChannels(latestEntry)
        local mainTbl = _G.main
        if type(mainTbl) ~= "table" or type(mainTbl.server) ~= "table" or type(mainTbl.server.edit) ~= "function" then
            return
        end

        local beigeColor = { 0.92, 0.86, 0.74 }
        if type(mainTbl.color) == "table" and type(mainTbl.color.getValue) == "function" then
            local okC, c = pcall(mainTbl.color.getValue, mainTbl.color, "beige")
            if okC and type(c) == "table" then beigeColor = c end
        end

        local byChannel = {
            common = {},
            trade = {},
            personal = {},
            premium = {},
            clan = {},
        }

        local log = ctrl.chatLog or {}
        for i = 1, #log do
            local row = log[i]
            local ch = tostring(row.channel or "common")
            if not byChannel[ch] then ch = "common" end

            local prefix
            local nameColor
            if row.system then
                prefix = sformat("[%s] %s:", tostring(row.at or ""), tostring(row.sender or "LAN"))
                nameColor = { 0.95, 0.78, 0.32 }
            elseif row.targetName and row.targetName ~= "" then
                prefix = sformat("[%s] %s -> %s:", tostring(row.at or ""), tostring(row.sender or ""), tostring(row.targetName))
                nameColor = { 0.48, 0.86, 0.98 }
            elseif row.isHost then
                prefix = sformat("[%s] %s %s:", tostring(row.at or ""), tostring(row.sender or ""), Core.tr("[Host]", "[Chủ phòng]"))
                nameColor = { 0.56, 0.95, 0.44 }
            else
                prefix = sformat("[%s] %s:", tostring(row.at or ""), tostring(row.sender or ""))
                nameColor = { 0.35, 0.90, 0.42 }
            end

            local padSpaces = srep(" ", math.ceil(utf8CharCount(prefix) * 1.25) + 2)
            local msgObj = {
                messageId = tonumber(row.id) or i,
                userId = row.senderId,
                name = tostring(row.sender or "Survivor"),
                name2 = row.targetName,
                text = tostring(row.text or ""),
                nameChat = prefix,
                textChat = padSpaces .. tostring(row.text or ""),
                colorName = nameColor,
                color = row.system and { 0.95, 0.86, 0.55 } or beigeColor,
            }
            byChannel[ch][#byChannel[ch] + 1] = msgObj
            -- Mirror whispers into active common feed only if addressed to/from local player so nobody misses a DM
            if ch == "personal" and (row.senderId == ctrl.playerId or row.targetName == ctrl.playerName) then
                pcall(mainTbl.server.edit, mainTbl.server, "isPrivateNew", true)
            end
        end

        pcall(mainTbl.server.edit, mainTbl.server, "channel", byChannel)
        if not mainTbl.server:get("curChannel") then
            pcall(mainTbl.server.edit, mainTbl.server, "curChannel", "common")
        end

        if mainTbl.interface and type(mainTbl.interface.update) == "function" then
            pcall(mainTbl.interface.update, mainTbl.interface, "chat")
            pcall(mainTbl.interface.update, mainTbl.interface, "chat_mini")
        end

        -- Trigger official Day R speech bubble above the sender's map character chip!
        if latestEntry and not latestEntry.system and latestEntry.senderId and latestEntry.senderId ~= ctrl.playerId then
            local pObj = mainTbl.map and mainTbl.map.playerObj and mainTbl.map.playerObj[latestEntry.senderId]
            if pObj and mainTbl.animation and type(mainTbl.animation.run) == "function" then
                pcall(mainTbl.animation.run, mainTbl.animation, {
                    id = "player_speak",
                    playerObj = pObj,
                    text = ssub(tostring(latestEntry.text or ""), 1, 90),
                })
            end
        end
    end

    function B.openNativeChat(prefillWhisperName)
        local mainTbl = _G.main
        if type(mainTbl) ~= "table" or type(mainTbl.interface) ~= "table" then return false end
        if mainTbl.profile and type(mainTbl.profile.edit) == "function" then
            pcall(mainTbl.profile.edit, mainTbl.profile, "rulesWasRead", 1)
        end
        B.syncChatChannels(nil)
        pcall(mainTbl.interface.open, mainTbl.interface, "chat")
        if type(prefillWhisperName) == "string" and prefillWhisperName ~= "" then
            pcall(mainTbl.server.edit, mainTbl.server, "curChannel", "personal")
            local chatUi = safeGetUi(mainTbl, "chat")
            if chatUi and chatUi.text and type(chatUi.text.setText) == "function" then
                pcall(chatUi.text.setText, chatUi.text, "/to " .. prefillWhisperName .. ", ")
            end
            pcall(mainTbl.interface.update, mainTbl.interface, "chat")
        end
        return true
    end

    -- ------------------------------------------------------------------------
    -- 3. Sync Unrestricted Parcels -> Native Day R ui_gift & Survivor Menu Flag
    -- ------------------------------------------------------------------------
    local function encodeGiftContentTuples(parcel)
        local items = Core.normalizeParcelItems(parcel)
        local tuples = {}
        for i = 1, #items do
            local it = items[i]
            local c1, c2 = it.qty, nil
            if type(_G.math2) == "table" and type(_G.math2.numToCipher) == "function" then
                local okN, a, b = pcall(_G.math2.numToCipher, it.qty)
                if okN and a ~= nil then
                    c1, c2 = a, b
                end
            end
            tuples[#tuples + 1] = { it.id, c1, c2, it.depList }
        end
        return tuples
    end

    function B.syncGiftInbox()
        local mainTbl = _G.main
        if type(mainTbl) ~= "table" then return end

        local inbox = ctrl.inboxParcels or {}
        local giftList = {}
        for i = 1, #inbox do
            local p = inbox[i]
            if type(p) == "table" and not p.claimed and not p.deleted then
                giftList[#giftList + 1] = {
                    id = tostring(p.parcelId),
                    giftId = tostring(p.parcelId),
                    name = tostring(p.fromName or p.fromId or "Friend"),
                    sender_name = tostring(p.fromName or p.fromId or "Friend"),
                    content = encodeGiftContentTuples(p),
                    items = Core.normalizeParcelItems(p),
                    timeLeft = nil,
                }
            end
        end

        if mainTbl.cache and type(mainTbl.cache.edit) == "function" then
            pcall(mainTbl.cache.edit, mainTbl.cache, "countGift", #giftList)
        end
        if mainTbl.server and type(mainTbl.server.edit) == "function" then
            pcall(mainTbl.server.edit, mainTbl.server, "giftList", giftList)
        end
        if mainTbl.interface then
            local giftUi = safeGetUi(mainTbl, "gift")
            if type(giftUi) == "table" then
                if (not giftUi.giftId or not B.findGiftById(giftUi.giftId)) and #giftList > 0 then
                    giftUi.giftId = giftList[1].id
                    giftUi.clan = false
                elseif #giftList == 0 then
                    giftUi.giftId = nil
                end
                if giftUi.isOpen and type(giftUi.update) == "function" then
                    pcall(giftUi.update, giftUi)
                end
            end
            pcall(mainTbl.interface.update, mainTbl.interface, "game_bottom")
            pcall(mainTbl.interface.update, mainTbl.interface, "panel_list")
        end
    end

    function B.findGiftById(giftId)
        local mainTbl = _G.main
        local list = mainTbl and mainTbl.server and mainTbl.server.get and mainTbl.server:get("giftList")
        if type(list) == "table" then
            for i = 1, #list do
                if list[i] and tostring(list[i].giftId) == tostring(giftId) then
                    return list[i]
                end
            end
        end
        return nil
    end

    function B.openNativeGifts()
        local mainTbl = _G.main
        if type(mainTbl) ~= "table" or type(mainTbl.interface) ~= "table" then return false end
        B.syncGiftInbox()
        pcall(mainTbl.interface.open, mainTbl.interface, "gift")
        local giftUi = safeGetUi(mainTbl, "gift")
        local list = mainTbl.server and mainTbl.server:get("giftList") or {}
        if giftUi and #list > 0 and not giftUi.giftId then
            giftUi.giftId = list[1].id
            giftUi.clan = false
            pcall(giftUi.update, giftUi)
        end
        return true
    end

    -- ------------------------------------------------------------------------
    -- 4. Maintain Overworld HUD Buttons & Collapsible chat_mini Feed
    -- ------------------------------------------------------------------------
    local MODAL_WIN_IDS = {
        "chat", "inventory", "droplist", "gift", "battle_meet", "player_choose",
        "shop", "craft", "perk", "perk_list", "quest", "quest_list", "camp",
        "character", "equipment", "disease_list", "daily_bonus", "message",
        "main_menu", "settings",
    }

    local NON_BLOCKING_HUD_IDS = {
        game_top = true,
        game_bottom = true,
        game_navigator = true,
        system_info = true,
        game_menu = true,
        game_buttons = true,
        chat_mini = true,
    }

    function B.hasBlockingModalOpen()
        if type(callbacks.isLanPopupOpen) == "function" and callbacks.isLanPopupOpen() then
            return true
        end
        local mainTbl = _G.main
        if type(mainTbl) ~= "table" or type(mainTbl.interface) ~= "table" then
            return false
        end
        for i = 1, #MODAL_WIN_IDS do
            local w = safeGetUi(mainTbl, MODAL_WIN_IDS[i])
            if w and w.isOpen then
                return true
            end
        end
        if type(mainTbl.interface.checkOnlyMapOpen) == "function" then
            local okM, onlyMap = pcall(mainTbl.interface.checkOnlyMapOpen, mainTbl.interface)
            if okM and type(onlyMap) == "boolean" then
                return not onlyMap
            end
        end
        if type(mainTbl.interface.getOpenedInterfaceList) == "function" then
            local okL, opened = pcall(mainTbl.interface.getOpenedInterfaceList, mainTbl.interface)
            if okL and type(opened) == "table" then
                for i = 1, #opened do
                    local w = opened[i]
                    local wid = type(w) == "table" and tostring(w.id or "") or ""
                    local isMapHud = type(w) == "table" and type(w.tagTable) == "table" and w.tagTable.is_map_opened == true
                    if wid ~= "" and not NON_BLOCKING_HUD_IDS[wid] and not isMapHud then
                        return true
                    end
                end
            end
        end
        return false
    end

    function B.maintainHudState()
        if not B.installed then
            B.tryInstallHooks()
        end
        local mainTbl = _G.main
        if type(mainTbl) ~= "table" or type(mainTbl.interface) ~= "table" then return end
        if not Core.isInOfflineGame() then return end

        -- Ensure panel_gift button inside Survivor panel_list stays visible when LAN active or parcels waiting
        if mainTbl.button and type(mainTbl.button.getObj) == "function" then
            local okPg, pgBtn = pcall(mainTbl.button.getObj, mainTbl.button, "panel_gift")
            if okPg and type(pgBtn) == "table" then
                local hasGifts = #(ctrl.inboxParcels or {}) > 0
                if B.isLanActive() or hasGifts then
                    pgBtn.isVisible = true
                end
            end
        end

        -- Ensure bottom HUD bar refreshes its clan/chat enabled icons and hides red offline flag when LAN connected
        local gb = safeGetUi(mainTbl, "game_bottom")
        if type(gb) == "table" and gb.isOpen then
            if gb.panelTable then
                if gb.panelTable.panel_clan_chat and gb.panelTable.panel_clan_chat.enabled then
                    gb.panelTable.panel_clan_chat.enabled.isVisible = true
                end
                if gb.panelTable.panel_clan and gb.panelTable.panel_clan.enabled then
                    gb.panelTable.panel_clan.enabled.isVisible = true
                end
            end
            if B.isLanActive() and gb.connectionFlag then
                gb.connectionFlag.isVisible = false
            end

            -- Auto-show Day R's native collapsible chat_mini feed on the overworld when connected to LAN
            local chatMini = safeGetUi(mainTbl, "chat_mini")
            local isBattle = mainTbl.cache and mainTbl.cache.get and mainTbl.cache:get("isBattle")
            local blocked = B.hasBlockingModalOpen()
            if B.isLanActive() and not isBattle and not blocked then
                if not (chatMini and chatMini.isOpen) then
                    pcall(mainTbl.interface.open, mainTbl.interface, "chat_mini")
                end
            elseif (not B.isLanActive() or blocked) and chatMini and chatMini.isOpen then
                pcall(mainTbl.interface.close, mainTbl.interface, "chat_mini")
            end
        end
    end

    -- Helper for UI windows & buttons that Day R instantiates lazily on first main.interface:open(...)
    local function attachLazyWindowHooks(mainTbl, targetWinId)
        if type(mainTbl) ~= "table" or type(mainTbl.interface) ~= "table" then return end

        if (targetWinId == nil or targetWinId == "chat") and mainTbl.button and type(mainTbl.button.getObj) == "function" then
            local okEditBtn, editBtn = pcall(mainTbl.button.getObj, mainTbl.button, "chat_edit_name")
            if okEditBtn and type(editBtn) == "table" and not editBtn._geigerLanWrapped then
                editBtn._geigerLanWrapped = true
                local origEditAction = editBtn.action
                editBtn.action = function(...)
                    if B.isLanActive() and type(callbacks.onPromptRename) == "function" then
                        pcall(mainTbl.interface.close, mainTbl.interface, "chat")
                        callbacks.onPromptRename()
                        return
                    end
                    if origEditAction then return origEditAction(...) end
                end
            end
        end

        if targetWinId == nil or targetWinId == "droplist" then
            local dropUi = safeGetUi(mainTbl, "droplist")
            if type(dropUi) == "table" then
                if not dropUi._geigerLanWrapped then
                    dropUi._geigerLanWrapped = true
                    local origDropOpen = dropUi.updateAfterOpen
                    local origDropUpdate = dropUi.update
                    if type(origDropOpen) == "function" then
                        dropUi.updateAfterOpen = function(self, ...)
                            if B.isLanActive() then
                                return withTempOnline(origDropOpen, self, ...)
                            end
                            return origDropOpen(self, ...)
                        end
                    end
                    if type(origDropUpdate) == "function" then
                        dropUi.update = function(self, ...)
                            local r = origDropUpdate(self, ...)
                            if B.isLanActive() and self.gift then
                                self.gift.isVisible = true
                            end
                            return r
                        end
                    end
                end
                if B.isLanActive() and dropUi.isOpen and dropUi.gift then
                    dropUi.gift.isVisible = true
                end
            end
        end

        if targetWinId == nil or targetWinId == "battle_meet" then
            local bmUi = safeGetUi(mainTbl, "battle_meet")
            if type(bmUi) == "table" and not bmUi._geigerLanWrapped then
                bmUi._geigerLanWrapped = true
                local origBmUpdate = bmUi.update
                local origBmOpen = bmUi.updateAfterOpen
                if type(origBmOpen) == "function" then
                    bmUi.updateAfterOpen = function(self, ...)
                        if B.isLanActive() then
                            pcall(mainTbl.server.edit, mainTbl.server, "myAllyOnline", nil)
                            self.lastAllyName = nil
                        end
                        return origBmOpen(self, ...)
                    end
                end
                if type(origBmUpdate) == "function" then
                    bmUi.update = function(self, ...)
                        if B.isLanActive() and #(ctrl.squadRoster or {}) >= 2 then
                            return withTempOnline(origBmUpdate, self, ...)
                        end
                        return origBmUpdate(self, ...)
                    end
                end
            end
        end
    end

    local function finishInterfaceOpen(mainTbl, winId, ...)
        if winId == "droplist" or winId == "battle_meet" or winId == "chat" then
            pcall(attachLazyWindowHooks, mainTbl, winId)
        end
        return ...
    end

    -- ------------------------------------------------------------------------
    -- 5. Install Clean Runtime Hooks Onto _G.main Subsystems Once Loaded
    -- ------------------------------------------------------------------------
    function B.tryInstallHooks()
        if B.installed then return true end
        local mainTbl = _G.main
        if type(mainTbl) ~= "table"
            or type(mainTbl.character) ~= "table"
            or type(mainTbl.interface) ~= "table"
            or type(mainTbl.server) ~= "table"
            or type(mainTbl.map) ~= "table" then
            return false
        end
        if type(mainTbl.loading) == "table" and type(mainTbl.loading.checkFinish) == "function"
            and not mainTbl.loading:checkFinish() then
            return false
        end

        B.installed = true

        -- A) Scoped in-memory online flag hook (never touches character.table.online on disk)
        if type(mainTbl.character.get) == "function" and not mainTbl.character._geigerLanWrapped then
            mainTbl.character._geigerLanWrapped = true
            local origCharGet = mainTbl.character.get
            mainTbl.character.get = function(self, key, ...)
                if B.tempOnlineDepth > 0 and key == "online" and B.isLanActive() then
                    return true
                end
                return origCharGet(self, key, ...)
            end
        end

        -- A2) Lazy window instantiation hook on main.interface:open (droplist, battle_meet, gift, player_choose, chat)
        if type(mainTbl.interface.open) == "function" and not mainTbl.interface._geigerLanWrapped then
            mainTbl.interface._geigerLanWrapped = true
            local origInterfaceOpen = mainTbl.interface.open
            mainTbl.interface.open = function(...)
                local a1, a2 = ...
                local winId
                if a1 == mainTbl.interface then
                    winId = (type(a2) == "table" and a2.id) or a2
                else
                    winId = (type(a1) == "table" and a1.id) or a1
                end
                if B.isLanActive() and (winId == "droplist" or winId == "battle_meet" or winId == "gift" or winId == "player_choose") then
                    return finishInterfaceOpen(mainTbl, winId, withTempOnline(origInterfaceOpen, ...))
                end
                return finishInterfaceOpen(mainTbl, winId, origInterfaceOpen(...))
            end
        end

        -- B) Map updateOnline & playerOnline hooks: prevent duplicate 256px unscaled timer leaks & 2-second MMO stagger lag
        if type(mainTbl.map.updateOnline) == "function" and not mainTbl.map._geigerLanWrapped then
            mainTbl.map._geigerLanWrapped = true
            local origUpdateOnline = mainTbl.map.updateOnline
            mainTbl.map.updateOnline = function(self, ...)
                if B.isLanActive() then
                    return withTempOnline(origUpdateOnline, self, ...)
                end
                return origUpdateOnline(self, ...)
            end
        end

        local pOnline = mainTbl.map.playerOnline
        if type(pOnline) == "table" and not pOnline._geigerLanWrapped then
            pOnline._geigerLanWrapped = true
            local origPoCreate = pOnline.create
            local origPoMove = pOnline.move

            if type(origPoCreate) == "function" then
                pOnline.create = function(self, entry, ...)
                    local pid = type(entry) == "table" and entry.id
                    if B.isLanActive() and pid and mainTbl.map and type(mainTbl.map.playerObj) == "table" then
                        local existing = mainTbl.map.playerObj[pid]
                        if existing then
                            return existing
                        end
                    end
                    local created = origPoCreate(self, entry, ...)
                    if B.isLanActive() and created and type(entry) == "table" then
                        local ts = (mainTbl.config and mainTbl.config.map and tonumber(mainTbl.config.map:get("tileSize"))) or 512
                        local wx = tonumber(entry.x) or 0
                        local wy = tonumber(entry.y) or 0
                        pcall(function()
                            created.x = wx * ts
                            created.y = wy * ts
                            created.x2 = wx
                            created.y2 = wy
                            created.alpha = 1
                        end)
                        if mainTbl.map and type(mainTbl.map.playerObj) == "table" and pid then
                            mainTbl.map.playerObj[pid] = created
                        end
                        if type(self.update) == "function" then
                            local ys = (mainTbl.map and mainTbl.map.group and mainTbl.map.group.yScale) or 1
                            withTempOnline(function()
                                self:update(entry, created, ys)
                            end)
                        end
                    end
                    return created
                end
            end

            if type(origPoMove) == "function" then
                pOnline.move = function(self, entry, pObj, ...)
                    if not B.isLanActive() or type(entry) ~= "table" or not pObj then
                        return origPoMove(self, entry, pObj, ...)
                    end
                    local ts = (mainTbl.config and mainTbl.config.map and tonumber(mainTbl.config.map:get("tileSize"))) or 512
                    local wx = tonumber(entry.x) or 0
                    local wy = tonumber(entry.y) or 0
                    local tx = wx * ts
                    local ty = wy * ts
                    local ox = tonumber(pObj.x2) or 0
                    local oy = tonumber(pObj.y2) or 0
                    local dx = abs(wx - ox)
                    local dy = abs(wy - oy)

                    if pObj.transObj and type(transition) == "table" and type(transition.cancel) == "function" then
                        pcall(transition.cancel, pObj.transObj)
                        pObj.transObj = nil
                    end
                    pcall(function() pObj.alpha = 1 end)

                    if (ox == 0 and oy == 0) or dx > 0.08 or dy > 0.08 then
                        pcall(function()
                            pObj.x = tx
                            pObj.y = ty
                            pObj.x2 = wx
                            pObj.y2 = wy
                        end)
                        return
                    end

                    if dx < 0.000004 and dy < 0.000004 then
                        return
                    end

                    pObj.x2 = wx
                    pObj.y2 = wy
                    if type(transition) == "table" and type(transition.to) == "function" then
                        local okT, trObj = pcall(transition.to, pObj, {
                            time = 240,
                            x = tx,
                            y = ty,
                            transition = easing and easing.outQuad or nil,
                            onComplete = function()
                                if pObj then pObj.transObj = nil end
                            end,
                        })
                        if okT and trObj then
                            pObj.transObj = trObj
                        end
                    else
                        pcall(function()
                            pObj.x = tx
                            pObj.y = ty
                        end)
                    end
                end
            end
        end

        -- C) Bottom-left HUD Social (panel_clan) & Chat (panel_clan_chat) & Offline Flag hooks
        if type(mainTbl.clans) == "table" and not mainTbl.clans._geigerLanWrapped then
            mainTbl.clans._geigerLanWrapped = true
            local origCanUi = mainTbl.clans.CanOpenClanUI
            local origOpenUi = mainTbl.clans.OpenClanUI
            local origCanChat = mainTbl.clans.CanOpenClanChat
            local origOpenChat = mainTbl.clans.OpenClanChat
            local origPermit = mainTbl.clans.GetUserPermit
            local origGiftCnt = mainTbl.clans.giftCount

            mainTbl.clans.CanOpenClanUI = function(self, ...)
                if Core.isInOfflineGame() then return true end
                if origCanUi then return origCanUi(self, ...) end
                return false
            end
            mainTbl.clans.OpenClanUI = function(self, ...)
                if Core.isInOfflineGame() then
                    if type(callbacks.onOpenLanPopup) == "function" then
                        callbacks.onOpenLanPopup()
                    end
                    return true
                end
                if origOpenUi then return origOpenUi(self, ...) end
            end
            mainTbl.clans.CanOpenClanChat = function(self, ...)
                if Core.isInOfflineGame() then return true end
                if origCanChat then return origCanChat(self, ...) end
                return false
            end
            mainTbl.clans.OpenClanChat = function(self, ...)
                if Core.isInOfflineGame() then
                    if B.isLanActive() then
                        B.openNativeChat()
                    elseif type(callbacks.onOpenLanPopup) == "function" then
                        callbacks.onOpenLanPopup()
                    end
                    return true
                end
                if origOpenChat then return origOpenChat(self, ...) end
            end
            mainTbl.clans.GetUserPermit = function(self, permitName, ...)
                if B.isLanActive() and permitName == "CanChat" then
                    return true
                end
                if origPermit then return origPermit(self, permitName, ...) end
                return false
            end
            mainTbl.clans.giftCount = function(self, ...)
                if Core.isInOfflineGame() then
                    return #(ctrl.inboxParcels or {})
                end
                if origGiftCnt then return origGiftCnt(self, ...) end
                return 0
            end
        end

        if type(mainTbl.gameNetwork) == "table" and type(mainTbl.gameNetwork.getReconnectReason) == "function"
            and not mainTbl.gameNetwork._geigerLanWrapped then
            mainTbl.gameNetwork._geigerLanWrapped = true
            local origReconn = mainTbl.gameNetwork.getReconnectReason
            mainTbl.gameNetwork.getReconnectReason = function(...)
                if B.isLanActive() then
                    return false
                end
                return origReconn(...)
            end
        end

        -- Unlock Premium chat channel & free Change Name button in native ui_chat while in LAN mode
        if type(mainTbl.premiumManager) == "table" and type(mainTbl.premiumManager.isPremium) == "function"
            and not mainTbl.premiumManager._geigerLanWrapped then
            mainTbl.premiumManager._geigerLanWrapped = true
            local origIsPrem = mainTbl.premiumManager.isPremium
            mainTbl.premiumManager.isPremium = function(self, ...)
                if B.isLanActive() then
                    local chatUi = safeGetUi(mainTbl, "chat")
                    if chatUi and chatUi.isOpen then
                        return true
                    end
                end
                return origIsPrem(self, ...)
            end
        end

        pcall(attachLazyWindowHooks, mainTbl, nil)

        -- D) Unrestricted Native Day R Chat & Party Player List hooks (server & server.communication)
        if type(mainTbl.server.checkAccessAction) == "function" and not mainTbl.server._geigerLanWrapped then
            mainTbl.server._geigerLanWrapped = true
            local origCheckAccess = mainTbl.server.checkAccessAction
            mainTbl.server.checkAccessAction = function(self, actionId, ...)
                if B.isLanActive() then
                    return true, nil
                end
                return origCheckAccess(self, actionId, ...)
            end
        end

        local comm = mainTbl.server.communication
        if type(comm) == "table" and not comm._geigerLanWrapped then
            comm._geigerLanWrapped = true
            local origCheckSend = comm.checkSendMessage
            local origSendMsg = comm.sendMessage
            local origPartyList = comm.getPartyPlayerList
            local origGiftList = comm.getGiftList

            comm.checkSendMessage = function(self, text, ...)
                if B.isLanActive() then
                    local s = tostring(text or "")
                    if s == "" then return false, nil end
                    return true, nil
                end
                return origCheckSend(self, text, ...)
            end

            comm.sendMessage = function(self, text, ...)
                if B.isLanActive() then
                    local curCh = (mainTbl.server and mainTbl.server:get("curChannel")) or "common"
                    ctrl.sendChat(text, curCh)
                    local chatUi = safeGetUi(mainTbl, "chat")
                    if chatUi then
                        if chatUi.text and type(chatUi.text.setText) == "function" then
                            pcall(chatUi.text.setText, chatUi.text, "")
                        end
                        if type(chatUi.update) == "function" then
                            pcall(chatUi.update, chatUi)
                        end
                        if chatUi.cont and type(chatUi.cont.scrollBottom) == "function" then
                            pcall(chatUi.cont.scrollBottom, chatUi.cont)
                        end
                    end
                    return true
                end
                return origSendMsg(self, text, ...)
            end

            -- Used by player_choose for BOTH Send Parcel (droplist_gift) and Call for Help (battle_meet)!
            comm.getPartyPlayerList = function(self, ...)
                if B.isLanActive() then
                    local myPos = mainTbl.character and mainTbl.character.table and mainTbl.character.table.position
                    local myX = (type(myPos) == "table" and tonumber(myPos.x)) or 0
                    local myY = (type(myPos) == "table" and tonumber(myPos.y)) or 0
                    local out = {}
                    local roster = ctrl.squadRoster or {}
                    for i = 1, #roster do
                        local m = roster[i]
                        if type(m) == "table" and m.id ~= ctrl.playerId then
                            local wx = tonumber(m.x) or 0
                            local wy = tonumber(m.y) or 0
                            local distKm = Core.distanceKm(myX, myY, wx, wy)
                            local armorIcon = Core.resolveArmorVisuals(m.armorId, m.armorIconId, m)
                            local label = sformat("%s (Lv.%d, %.1f km)", tostring(m.name or m.id), tonumber(m.level) or 1, distKm)
                            out[#out + 1] = {
                                id = tostring(m.id),
                                userId = tostring(m.id),
                                name = ssub(label, 1, 28),
                                armorIcon = armorIcon,
                                _distKm = distKm,
                            }
                        end
                    end
                    tsort(out, function(a, b) return (a._distKm or 0) < (b._distKm or 0) end)
                    return out
                end
                return origPartyList(self, ...)
            end

            comm.getGiftList = function(self, opts, ...)
                if Core.isInOfflineGame() then
                    B.syncGiftInbox()
                    local list = mainTbl.server:get("giftList") or {}
                    local copy = {}
                    for i = 1, #list do copy[i] = list[i] end
                    return copy
                end
                return origGiftList(self, opts, ...)
            end
        end

        -- E) Unrestricted Ground-Drop Parcel & Gift Inbox hooks (giftController; droplist attached via attachLazyWindowHooks)
        local giftCtrl = mainTbl.multiplayer and mainTbl.multiplayer.giftController
        if type(giftCtrl) == "table" and not giftCtrl._geigerLanWrapped then
            giftCtrl._geigerLanWrapped = true
            local origCheckSend = giftCtrl.checkSend
            local origSend = giftCtrl.send
            local origCheckTake = giftCtrl.checkTake
            local origTake = giftCtrl.take
            local origDelete = giftCtrl.delete
            local origGetGift = giftCtrl.getGift
            local origGetGiftText = giftCtrl.getGiftText
            local origGetItemList = giftCtrl.getItemList
            local origGetOrigList = giftCtrl.getOriginalItemList

            giftCtrl.checkSend = function(self, req, ...)
                if B.isLanActive() then
                    local cb = type(req) == "table" and req.callback
                    if type(cb) == "function" then
                        cb({ isError = false, errorCode = 0 })
                    end
                    return true
                end
                return origCheckSend(self, req, ...)
            end

            giftCtrl.send = function(self, targetUserId, ...)
                if B.isLanActive() then
                    pcall(mainTbl.interface.close, mainTbl.interface, "loading")
                    pcall(mainTbl.interface.close, mainTbl.interface, "player_choose")
                    local okS, resOrErr = ctrl.sendGroundParcel(targetUserId)
                    local strTbl = _G.strings or {}
                    if okS then
                        local doneTitle = (strTbl.dialog and strTbl.dialog.banitems and strTbl.dialog.banitems.title) or Core.tr("Parcel Sent", "Đã gửi bưu kiện")
                        local doneText = strTbl.gift_done or Core.tr("Parcel delivered to your friend!", "Đã gửi bưu kiện cho bạn bè!")
                        pcall(mainTbl.interface.open, mainTbl.interface, {
                            id = "message",
                            title = doneTitle,
                            text = doneText,
                        })
                    else
                        pcall(mainTbl.interface.open, mainTbl.interface, {
                            id = "message",
                            title = strTbl.error or "Notice",
                            text = tostring(resOrErr),
                        })
                    end
                    return okS
                end
                return origSend(self, targetUserId, ...)
            end

            giftCtrl.checkTake = function(self, req, ...)
                if Core.isInOfflineGame() and (B.isLanActive() or #(ctrl.inboxParcels or {}) > 0) then
                    local cb = type(req) == "table" and req.callback
                    if type(cb) == "function" then
                        cb({ isError = false, errorCode = 0 })
                    end
                    return true
                end
                return origCheckTake(self, req, ...)
            end

            giftCtrl.take = function(self, giftId, ...)
                if Core.isInOfflineGame() and (B.isLanActive() or #(ctrl.inboxParcels or {}) > 0) then
                    pcall(mainTbl.interface.close, mainTbl.interface, "loading")
                    local gText = self:getGiftText(giftId)
                    local okC, grantedOrErr = ctrl.claimParcel(giftId, true)
                    B.syncGiftInbox()
                    if okC and ctrl.mode == "host" and type(grantedOrErr) == "table" then
                        local strTbl = _G.strings or {}
                        local titleTxt = (strTbl.gifts and strTbl.gifts.taked) or "Parcel Claimed"
                        pcall(mainTbl.interface.open, mainTbl.interface, {
                            id = "message",
                            title = titleTxt,
                            text = (gText and gText ~= "" and gText) or Core.describeParcelSummary(grantedOrErr),
                        })
                    end
                    return okC
                end
                return origTake(self, giftId, ...)
            end

            giftCtrl.delete = function(self, giftId, ...)
                if Core.isInOfflineGame() and (B.isLanActive() or #(ctrl.inboxParcels or {}) > 0) then
                    ctrl.deleteParcel(giftId)
                    B.syncGiftInbox()
                    return true
                end
                return origDelete(self, giftId, ...)
            end

            giftCtrl.getGift = function(self, giftId, ...)
                if Core.isInOfflineGame() then
                    local found = B.findGiftById(giftId)
                    if found then return found end
                end
                return origGetGift(self, giftId, ...)
            end

            giftCtrl.getItemList = function(self, giftObj, ...)
                if Core.isInOfflineGame() and type(giftObj) == "table" and type(giftObj.items) == "table" then
                    local out = {}
                    for i = 1, #giftObj.items do
                        local it = giftObj.items[i]
                        out[#out + 1] = { it.id, it.qty }
                    end
                    return out
                end
                return origGetItemList(self, giftObj, ...)
            end

            giftCtrl.getOriginalItemList = function(self, giftObj, ...)
                if Core.isInOfflineGame() and type(giftObj) == "table" and type(giftObj.items) == "table" then
                    local out = {}
                    for i = 1, #giftObj.items do
                        local it = giftObj.items[i]
                        out[#out + 1] = { it.id, it.qty }
                    end
                    return out
                end
                return origGetOrigList(self, giftObj, ...)
            end

            giftCtrl.getGiftText = function(self, giftId, ...)
                if Core.isInOfflineGame() then
                    local g = B.findGiftById(giftId)
                    if g and type(g.items) == "table" then
                        local lines = {}
                        for i = 1, #g.items do
                            local it = g.items[i]
                            lines[#lines + 1] = sformat("%d. %s x%d", i, Core.resolveItemNameById(it.id), tonumber(it.qty) or 1)
                        end
                        return tconcat(lines, "\n")
                    end
                end
                return origGetGiftText(self, giftId, ...)
            end
        end

        -- F) Co-op Battle Help hooks (server.invite:send; battle_meet attached via attachLazyWindowHooks)
        if mainTbl.server.invite and type(mainTbl.server.invite.send) == "function"
            and not mainTbl.server.invite._geigerLanWrapped then
            mainTbl.server.invite._geigerLanWrapped = true
            local origInviteSend = mainTbl.server.invite.send
            mainTbl.server.invite.send = function(self, req, ...)
                if B.isLanActive() then
                    local targetId = type(req) == "table" and req.userId
                    if not targetId then return false end
                    pcall(mainTbl.interface.open, mainTbl.interface, "loading")
                    local okReq = ctrl.requestBattleAlly(targetId)
                    if not okReq then
                        pcall(mainTbl.interface.close, mainTbl.interface, "loading")
                    elseif type(timer) == "table" and type(timer.performWithDelay) == "function" then
                        timer.performWithDelay(3000, function()
                            pcall(mainTbl.interface.close, mainTbl.interface, "loading")
                        end)
                    end
                    return okReq
                end
                return origInviteSend(self, req, ...)
            end
        end

        B.syncOnlinePlayerList()
        B.syncChatChannels(nil)
        B.syncGiftInbox()
        return true
    end

    -- Connect controller reactive callbacks so roster/chat/parcels sync immediately on change (zero polling waste!)
    ctrl.onRosterChanged = function()
        if B.installed or B.tryInstallHooks() then
            B.syncOnlinePlayerList()
        end
    end
    ctrl.onChatChanged = function(latestEntry)
        if B.installed or B.tryInstallHooks() then
            B.syncChatChannels(latestEntry)
        end
    end
    ctrl.onParcelsChanged = function()
        if B.installed or B.tryInstallHooks() then
            B.syncGiftInbox()
        end
    end

    return B
end

return Bridge
