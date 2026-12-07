-- Geiger LAN Co-op (geiger_lan_coop v2.0.0)
-- Authentic Day R Online mechanics over local Wi-Fi / Hotspot / Virtual LAN for Windows, Android, macOS, and Linux.
-- Features:
--   - Exact vanilla Day R Online map player icons (playerOnline + green party range + speech bubbles + Global Map pins)
--   - Native bottom-left HUD Social & Chat buttons + collapsible chat_mini + full Day R Chat with ZERO restrictions
--   - Separate per-player world/building loot + unrestricted Ground-Drop Send Parcel (droplist_gift -> ui_gift, 0 banned items)
--   - Native Co-op Battle Help ('+' Ally slot in battle_meet -> spawns real friend survivor as ally_online)
--   - Compact, zero-jargon "Play With Friends" popup + automatic Host Vault save sync (~30 KB per player)

local ModAPI, modMeta = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

if _G.__geiger_lan_coop_loaded then
    return _G.GeigerLanCoop
end
_G.__geiger_lan_coop_loaded = true

local MOD_ID = (type(modMeta) == "table" and type(modMeta.id) == "string" and modMeta.id ~= "" and modMeta.id)
    or "geiger_lan_coop"

local function loadModSibling(relFile)
    local tried = {}
    if debug and type(debug.getinfo) == "function" then
        local info = debug.getinfo(1, "S")
        local src = info and info.source
        if type(src) == "string" and string.sub(src, 1, 1) == "@" then
            local selfPath = string.gsub(string.sub(src, 2), "\\", "/")
            local dir = string.match(selfPath, "^(.*)/[^/]+$")
            if dir then
                tried[#tried + 1] = dir .. "/" .. relFile
            end
        end
    end
    if type(system) == "table" and type(system.pathForFile) == "function" then
        if system.DocumentsDirectory ~= nil then
            local p1 = system.pathForFile("mods/" .. MOD_ID .. "/" .. relFile, system.DocumentsDirectory)
            if type(p1) == "string" and p1 ~= "" then tried[#tried + 1] = p1 end
        end
        if system.ResourceDirectory ~= nil then
            local p2 = system.pathForFile("mods/" .. MOD_ID .. "/" .. relFile, system.ResourceDirectory)
            if type(p2) == "string" and p2 ~= "" then tried[#tried + 1] = p2 end
        end
    end

    for i = 1, #tried do
        local f = io.open(tried[i], "rb")
        if f then
            local code = f:read("*a")
            f:close()
            if code and string.sub(code, 1, 3) == "\239\187\191" then
                code = string.sub(code, 4)
            end
            local fn, err = loadstring(code, "@" .. tried[i])
            if not fn then
                error("compile error in " .. relFile .. ": " .. tostring(err))
            end
            return fn()
        end
    end
    error("could not locate sibling module: " .. tostring(relFile))
end

local Core = loadModSibling("lan_core.lua")
local BridgeMod = loadModSibling("lan_online_bridge.lua")
local UI = loadModSibling("lan_ui.lua")

local autoId = Core.generateDefaultIdentity(ModAPI)
local defaultCfg = {
    playerId = autoId.playerId,
    playerName = autoId.playerName,
    pin = autoId.pin,
    roomName = string.sub(autoId.playerName, 1, 16) .. "'s Room",
    tcpPort = Core.DEFAULT_TCP_PORT,
    connectInput = "",
    autoSyncSaves = true,
    autoLoadVaultOnConnect = true,
    saveSeq = 1,
}

local savedCfg = (ModAPI and type(ModAPI.loadData) == "function" and ModAPI.loadData(MOD_ID, defaultCfg)) or defaultCfg
local ctrl = Core.createController(ModAPI, savedCfg)
local view = UI.create(ModAPI, Core, ctrl, nil)
local bridge = BridgeMod.create(ModAPI, Core, ctrl, {
    isLanPopupOpen = function()
        return view.isOpen == true
    end,
    onOpenLanPopup = function()
        UI.openWindow(view, "room")
    end,
    onTapMapPlayer = function(playerEntry)
        UI.openMapPlayerCard(view, playerEntry)
    end,
    onPromptRename = function()
        view.promptInput(
            Core.tr("YOUR SURVIVOR NAME", "TÊN NHÂN VẬT CỦA BẠN"),
            ctrl.playerName,
            Core.tr("Shown above your character on friends' maps and in chat", "Hiển thị trên đầu nhân vật ở bản đồ và trong khung chat"),
            function(val)
                ctrl.setPlayerName(val)
            end
        )
    end,
})
UI.setBridge(view, bridge)

local function syncMenuButtonLanguage()
    if type(ModAPI) == "table" and type(ModAPI._mainMenuButtons) == "table" then
        for i = 1, #ModAPI._mainMenuButtons do
            local btn = ModAPI._mainMenuButtons[i]
            if type(btn) == "table" and btn.id == "geiger_lan_coop_menu_btn" then
                btn.text = Core.tr("PLAY WITH FRIENDS", "CHƠI CÙNG BẠN BÈ")
            end
        end
    end
end

if ModAPI and type(ModAPI.onGameBoot) == "function" then
    ModAPI.onGameBoot(function()
        syncMenuButtonLanguage()
        if ctrl.mode == "idle" then
            ctrl.statusText = Core.tr("Ready to host or join friends on Wi-Fi / LAN.", "Sẵn sàng tạo phòng hoặc vào phòng bạn bè qua Wi-Fi / LAN.")
        end
        pcall(bridge.tryInstallHooks)
    end)
end

if ModAPI and type(ModAPI.registerMainMenuButton) == "function" then
    ModAPI.registerMainMenuButton({
        id = "geiger_lan_coop_menu_btn",
        text = Core.tr("PLAY WITH FRIENDS", "CHƠI CÙNG BẠN BÈ"),
        action = function()
            UI.openWindow(view, "room")
        end,
    })
end

if ModAPI and type(ModAPI.events) == "table" and type(ModAPI.events.on) == "function" then
    ModAPI.events.on("game:save:post", function()
        if ctrl.mode ~= "idle" and ctrl.autoSyncSaves and not ctrl.suppressAutoPush then
            ctrl.pushSaveToHost(true)
        end
    end, { id = "geiger_lan_autosync" })

    ModAPI.events.on("battle:round:begin", function(ev)
        ctrl.onBattleRoundBegin(ev)
    end, { id = "geiger_lan_battle_aid" })
end

local frameCounter = 0
if type(Runtime) == "table" and type(Runtime.addEventListener) == "function" then
    Runtime:addEventListener("enterFrame", function()
        ctrl.tick()
        frameCounter = frameCounter + 1
        if frameCounter % 15 == 0 then
            pcall(UI.updateHudAndMapOverlay, view)
        end
    end)

    Runtime:addEventListener("key", function(ev)
        return UI.handleKeyEvent(view, ev)
    end)

    Runtime:addEventListener("resize", function()
        if view.isOpen then
            pcall(view.render)
        end
        pcall(UI.updateHudAndMapOverlay, view)
    end)

    Runtime:addEventListener("system", function(ev)
        local t = ev and ev.type
        if t == "applicationExit" then
            if ctrl.mode ~= "idle" and ctrl.autoSyncSaves and Core.isInOfflineGame() then
                pcall(ctrl.pushSaveToHost, true)
            end
            pcall(ctrl.stopAll, "Application exit", false)
        end
    end)
end

local api = {
    version = "2.1.1",
    Core = Core,
    Bridge = bridge,
    UI = UI,
    ctrl = ctrl,
    view = view,
    onLanguageChanged = function()
        syncMenuButtonLanguage()
        if ctrl.mode == "idle" then
            ctrl.statusText = Core.tr("Ready to host or join friends on Wi-Fi / LAN.", "Sẵn sàng tạo phòng hoặc vào phòng bạn bè qua Wi-Fi / LAN.")
        end
        if view.isOpen then
            view.render()
        end
        pcall(UI.updateHudAndMapOverlay, view)
    end,
    openWindow = function(tabId) UI.openWindow(view, tabId) end,
    closeWindow = function() UI.closeWindow(view) end,
    openNativeChat = function(whisperTo) return bridge.openNativeChat(whisperTo) end,
    openNativeGifts = function() return bridge.openNativeGifts() end,
    setTab = function(tabId)
        view.activeTab = tabId
        if view.isOpen then UI.openWindow(view, tabId) end
    end,
    setSimulatedViewport = function(w, h, notch) UI.setSimulatedViewport(view, w, h, notch) end,
    startHost = function(port) return ctrl.startHost(port) end,
    stopAll = function(msg) return ctrl.stopAll(msg, false) end,
    connectToHost = function(ep) return ctrl.connectToHost(ep) end,
    scanLanRooms = function() return ctrl.scanLanRooms() end,
    pushSaveToHost = function(skipFlush) return ctrl.pushSaveToHost(skipFlush) end,
    pullSaveFromHost = function(pid) return ctrl.pullSaveFromHost(pid) end,
    sendChat = function(txt, ch) return ctrl.sendChat(txt, ch) end,
    sendGroundParcel = function(toId) return ctrl.sendGroundParcel(toId) end,
    sendParcel = function(toId, itemId, qty) return ctrl.sendParcel(toId, itemId, qty) end,
    claimParcel = function(parcelId, preferDrop) return ctrl.claimParcel(parcelId, preferDrop) end,
    deleteParcel = function(parcelId) return ctrl.deleteParcel(parcelId) end,
    requestBattleAlly = function(toId, cb) return ctrl.requestBattleAlly(toId, cb) end,
    spawnLoopbackTestPeer = function(opts) return ctrl.spawnLoopbackTestPeer(opts) end,
    getState = function()
        local mapOnlineCount = 0
        if _G.main and _G.main.map and type(_G.main.map.playerObj) == "table" then
            for _ in pairs(_G.main.map.playerObj) do
                mapOnlineCount = mapOnlineCount + 1
            end
        end
        return {
            version = "2.1.1",
            mode = ctrl.mode,
            playerId = ctrl.playerId,
            playerName = ctrl.playerName,
            localIp = ctrl.localIp,
            tcpPort = ctrl.tcpPort,
            roomCode = ctrl.roomCode,
            modParityOk = ctrl.modParityOk,
            squadCount = #ctrl.squadRoster,
            mapPlayerIconCount = mapOnlineCount,
            inboxCount = #ctrl.inboxParcels,
            chatCount = #ctrl.chatLog,
            vaultCount = #Core.listHostVaultProfiles(ModAPI),
            bridgeInstalled = bridge.installed,
            isOpen = view.isOpen,
            activeTab = view.activeTab,
            statusText = ctrl.statusText,
        }
    end,
}

_G.GeigerLanCoop = api
if ModAPI and type(ModAPI.provide) == "function" then
    ModAPI.provide("geiger_lan_coop", "2.1.1", api)
end
if ModAPI and type(ModAPI.log) == "function" then
    ModAPI.log("[geiger_lan_coop] initialized v2.1.1 (TCP " .. tostring(ctrl.tcpPort) .. ")")
end

return api
