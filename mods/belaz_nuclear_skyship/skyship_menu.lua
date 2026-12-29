-- BelAZ-A75 Nuclear Skyship Mod Menu (vanilla parchment/leather style, offline-save gated)
-- PC hotkey: F9 (unused across workspace mods) • Android: compact top-left [SKY] HUD pill
local ctx = ...
local ModAPI = ctx.ModAPI
local D = ctx.data

local abs, floor, max, min = math.abs, math.floor, math.max, math.min

local menuGroup = nil
local isOpen = false
local statusMsg = "Offline saves only • F9 to toggle"
local statusOk = true
local refreshViewFn = nil
local keyInstalled = false

local FONT_TITLE_PATH = "russo_one.ttf"
local FONT_BODY_PATH = "freemono_bold.ttf"

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function safeFont(path, fallback)
    if type(native) == "table" and type(native.newFont) == "function" then
        local okF, f = pcall(native.newFont, path)
        if okF and f then return f end
    end
    return fallback or (type(native) == "table" and native.systemFontBold) or "sans-serif"
end

local function isMobilePlatform()
    local p = (ModAPI and ModAPI.platform)
        or (type(system) == "table" and type(system.getInfo) == "function" and system.getInfo("platform"))
        or "unknown"
    return (p == "android" or p == "ios")
end

local function getSafeMetrics()
    local cw = (type(display) == "table" and tonumber(display.contentWidth)) or 1280
    local ch = (type(display) == "table" and tonumber(display.contentHeight)) or 720
    local top, left, bottom, right = 0, 0, 0, 0
    if type(display) == "table" and type(display.getSafeAreaInsets) == "function" then
        local okI, t, l, b, r = pcall(display.getSafeAreaInsets)
        if okI then
            top = tonumber(t) or 0
            left = tonumber(l) or 0
            bottom = tonumber(b) or 0
            right = tonumber(r) or 0
        end
    end
    local safeW = max(320, cw - left - right)
    local safeH = max(240, ch - top - bottom)
    local U = clamp(min(safeW, safeH) / 720.0, 0.55, 1.35)
    return {
        cw = cw,
        ch = ch,
        safeX = left,
        safeY = top,
        safeW = safeW,
        safeH = safeH,
        cx = left + safeW * 0.5,
        cy = top + safeH * 0.5,
        U = U,
    }
end

local function newImgOrRect(parent, path, x, y, w, h, fr, fg, fb, fa)
    if type(display) == "table" and type(display.newImageRect) == "function" then
        local ok, img = pcall(display.newImageRect, parent, path, w, h)
        if ok and img then
            img.x = x
            img.y = y
            return img, true
        end
    end
    local r = display.newRect(parent, x, y, w, h)
    r:setFillColor(fr or 0.16, fg or 0.13, fb or 0.10, fa or 0.96)
    return r, false
end

local function isInOfflineGame()
    local m = _G.main
    if type(m) ~= "table" then
        return false, "Game runtime not ready"
    end
    if type(m.profile) == "table" and type(m.profile.get) == "function" then
        local okO, isOnline = pcall(m.profile.get, m.profile, "online")
        if okO and isOnline == true then
            return false, "Blocked: offline saves only"
        end
    end
    if type(m.character) ~= "table" or type(m.character.get) ~= "function" then
        return false, "Open an offline save first"
    end
    local okInv, inv = pcall(m.character.get, m.character, "inventory")
    if not okInv or inv == nil then
        return false, "Open an offline save first"
    end
    if type(m.inventory) ~= "table" or type(m.inventory.add) ~= "function" then
        return false, "Inventory subsystem unavailable"
    end
    return true, "ok"
end

local function getItemCount(itemId)
    local m = _G.main
    local inv = type(m) == "table" and m.inventory or nil
    if type(inv) ~= "table" or type(inv.getItemCount) ~= "function" then
        return 0
    end
    local ok1, q1 = pcall(inv.getItemCount, itemId)
    if ok1 and type(q1) == "number" then return max(0, floor(q1)) end
    local ok2, q2 = pcall(inv.getItemCount, inv, itemId)
    if ok2 and type(q2) == "number" then return max(0, floor(q2)) end
    return 0
end

local function getNpcKey(keyName)
    local m = _G.main
    if type(m) ~= "table" or type(m.character) ~= "table" or type(m.character.get) ~= "function" then
        return 0
    end
    local okT, tbl = pcall(m.character.get, m.character, "npcKeyTable")
    if okT and type(tbl) == "table" then
        return tonumber(tbl[keyName]) or 0
    end
    return 0
end

local function getQuestStep(questId)
    local m = _G.main
    if type(m) ~= "table" or type(m.character) ~= "table" or type(m.character.get) ~= "function" then
        return nil
    end
    local okQ, qList = pcall(m.character.get, m.character, "questList")
    if not okQ or type(qList) ~= "table" then
        return nil
    end
    for _, row in pairs(qList) do
        if type(row) == "table" and (row.id == questId or row.questId == questId) then
            return tonumber(row.step) or tonumber(row.stepId) or 1
        end
    end
    return nil
end

local function getEquippedTransport()
    local m = _G.main
    if type(m) ~= "table" or type(m.equipment) ~= "table" or type(m.equipment.getSlotItemObj) ~= "function" then
        return nil
    end
    local okT, obj = pcall(m.equipment.getSlotItemObj, m.equipment, "transport")
    if okT and type(obj) == "table" then
        return obj
    end
    return nil
end

local function refreshGameUiAndSave()
    local m = _G.main
    if type(m) ~= "table" then return end
    if type(m.equipment) == "table" and type(m.equipment.updateAll) == "function" then
        pcall(m.equipment.updateAll, m.equipment)
    end
    if type(m.character) == "table" then
        if type(m.character.updateSpeed) == "function" then pcall(m.character.updateSpeed, m.character) end
        if type(m.character.updateWorkload) == "function" then pcall(m.character.updateWorkload, m.character) end
    end
    if type(m.map) == "table" and type(m.map.update) == "function" then
        pcall(m.map.update, m.map)
    end
    if type(m.quest) == "table" and type(m.quest.verifyAll) == "function" then
        pcall(m.quest.verifyAll, m.quest)
    end
    if type(m.interface) == "table" and type(m.interface.update) == "function" then
        for _, uiId in ipairs({ "inventory", "droplist", "game_top", "game_bottom", "equipment", "map" }) do
            pcall(function() m.interface:update(uiId) end)
        end
    end
    if type(m.game) == "table" and type(m.game.save) == "function" then
        pcall(function() m.game:save() end)
    end
end

local function setStatus(ok, msg)
    statusOk = (ok == true)
    statusMsg = tostring(msg or "")
    if type(refreshViewFn) == "function" then
        pcall(refreshViewFn)
    end
end

local function getTelemetry()
    local eq = getEquippedTransport()
    local eqId = eq and tostring(eq.id or "none") or "none"
    local isFly = eq and (eq.isFlyingTransport == true) or false
    local speed = 0
    local capTons = 0
    if eq and type(eq.events) == "table" then
        if type(eq.events.speedTransport) == "table" then
            speed = tonumber(eq.events.speedTransport.value) or 0
        end
        if type(eq.events.workloadTransport) == "table" then
            capTons = floor((tonumber(eq.events.workloadTransport.value) or 0) / 1000000)
        end
    end
    return {
        belazQuestDone = getNpcKey("belaz") >= 3,
        skyshipStep = getQuestStep("belaz_skyship_quest"),
        skyshipOwned = getItemCount("belaz_skyship"),
        equippedId = eqId,
        isFlying = isFly,
        speed = speed,
        capTons = capTons,
    }
end

local function runActionSpawnSkyship()
    local ok, reason = isInOfflineGame()
    if not ok then return setStatus(false, reason) end
    local m = _G.main
    local okRun, err = pcall(function()
        m.inventory.add({ id = "belaz_skyship", quantity = 1, depreciation = 0 })
        if type(m.equipment) == "table" and type(m.equipment.wear) == "function" then
            pcall(m.equipment.wear, m.equipment, "belaz_skyship")
        end
        refreshGameUiAndSave()
    end)
    if not okRun then return setStatus(false, "Error: " .. tostring(err)) end
    local eq = getEquippedTransport()
    if eq and eq.id == "belaz_skyship" then
        return setStatus(true, "Spawned & equipped BelAZ-A75 Skyship (180 km/h FLY)")
    end
    return setStatus(true, "Delivered BelAZ-A75 Skyship to inventory")
end

local function runActionSpawnBelaz()
    local ok, reason = isInOfflineGame()
    if not ok then return setStatus(false, reason) end
    local m = _G.main
    local okRun, err = pcall(function()
        m.inventory.add({ id = "belaz", quantity = 1, depreciation = 0 })
        refreshGameUiAndSave()
    end)
    if not okRun then return setStatus(false, "Error: " .. tostring(err)) end
    return setStatus(true, "Delivered 1x vanilla BelAZ to inventory")
end

local function runActionGrantSubsystems()
    local ok, reason = isInOfflineGame()
    if not ok then return setStatus(false, reason) end
    local m = _G.main
    local okRun, err = pcall(function()
        m.inventory.add({ id = "skyship_reactor_core", quantity = 1, depreciation = 0 })
        m.inventory.add({ id = "skyship_grav_thrusters", quantity = 1, depreciation = 0 })
        m.inventory.add({ id = "skyship_gyro_keel", quantity = 1, depreciation = 0 })
        m.inventory.add({ id = "skyship_blueprint", quantity = 1, depreciation = 0 })
        refreshGameUiAndSave()
    end)
    if not okRun then return setStatus(false, "Error: " .. tostring(err)) end
    return setStatus(true, "Granted Core, Thrusters, Gyro-Keel & Blueprint")
end

local function runActionGrantMaterials()
    local ok, reason = isInOfflineGame()
    if not ok then return setStatus(false, reason) end
    local m = _G.main
    local okRun, err = pcall(function()
        for i = 1, #D.CRAFT_MATERIALS_CHEAT_KIT do
            local row = D.CRAFT_MATERIALS_CHEAT_KIT[i]
            m.inventory.add({ id = row[1], quantity = row[2], depreciation = 0 })
        end
        refreshGameUiAndSave()
    end)
    if not okRun then return setStatus(false, "Error: " .. tostring(err)) end
    return setStatus(true, "Granted full Workbench Lv.5 alloy & battery kit")
end

local function runActionUnlockQuest()
    local ok, reason = isInOfflineGame()
    if not ok then return setStatus(false, reason) end
    local m = _G.main
    local okRun, err = pcall(function()
        local npcTbl = m.character:get("npcKeyTable")
        if type(npcTbl) ~= "table" then npcTbl = {} end
        npcTbl.belaz = 3
        if type(m.character.edit) == "function" then
            pcall(m.character.edit, m.character, "npcKeyTable", npcTbl)
        else
            m.character.npcKeyTable = npcTbl
        end
        if type(m.quest) == "table" and type(m.quest.verifyAll) == "function" then
            pcall(m.quest.verifyAll, m.quest)
        end
        refreshGameUiAndSave()
    end)
    if not okRun then return setStatus(false, "Error: " .. tostring(err)) end
    return setStatus(true, "BelAZ quest marked DONE -> Project Burevestnik unlocked")
end

local function runActionTeleportIrkutsk()
    local ok, reason = isInOfflineGame()
    if not ok then return setStatus(false, reason) end
    local m = _G.main
    local okRun, err = pcall(function()
        local pos = { x = D.IRKUTSK_POS.x, y = D.IRKUTSK_POS.y }
        if type(m.character.setPosition) == "function" then
            pcall(m.character.setPosition, m.character, pos)
        elseif type(m.character.edit) == "function" then
            pcall(m.character.edit, m.character, "position", pos)
        end
        if type(m.map) == "table" then
            if type(m.map.setCenter) == "function" then
                pcall(m.map.setCenter, m.map, pos.x, pos.y)
            elseif type(m.map.moveTo) == "function" then
                pcall(m.map.moveTo, m.map, pos.x, pos.y)
            end
        end
        refreshGameUiAndSave()
    end)
    if not okRun then return setStatus(false, "Error: " .. tostring(err)) end
    return setStatus(true, "Moved to Irkutsk Base (Chief Designer Korolev)")
end

local ACTIONS = {
    { label = "SPAWN & EQUIP BELAZ-A75 SKYSHIP", sub = "180 km/h • FLY • 500t • Zero Fuel", tint = { 0.24, 0.56, 0.42 }, fn = runActionSpawnSkyship },
    { label = "SPAWN VANILLA BELAZ (x1)", sub = "Base truck needed for legitimate conversion", tint = { 0.48, 0.36, 0.22 }, fn = runActionSpawnBelaz },
    { label = "GRANT QUEST SUBSYSTEMS & BLUEPRINT", sub = "Core + Thrusters + Gyro-Keel + Blueprint", tint = { 0.28, 0.44, 0.58 }, fn = runActionGrantSubsystems },
    { label = "GRANT WORKBENCH CRAFT MATERIALS", sub = "Titan, Armor Tile, Batteries, Steel, Lead, Oil", tint = { 0.45, 0.40, 0.24 }, fn = runActionGrantMaterials },
    { label = "COMPLETE BELAZ QUEST & START SKYSHIP", sub = "Sets npcKeyTable.belaz=3 & checks journal", tint = { 0.52, 0.30, 0.26 }, fn = runActionUnlockQuest },
    { label = "TELEPORT TO IRKUTSK BASE (KOROLEV)", sub = "x=9.39, y=7.81 • Skyship Drydock NPC", tint = { 0.36, 0.34, 0.46 }, fn = runActionTeleportIrkutsk },
}

local function destroyMenu()
    if menuGroup then
        pcall(function()
            if menuGroup.removeSelf then
                menuGroup:removeSelf()
            end
        end)
    end
    menuGroup = nil
    refreshViewFn = nil
    isOpen = false
end

local function makeButton(parent, x, y, w, h, title, sub, tint, U, onTap)
    local grp = display.newGroup()
    parent:insert(grp)
    local bg = display.newRoundedRect(grp, x, y, w, h, 6 * U)
    bg:setFillColor(tint[1], tint[2], tint[3], 0.94)
    bg.strokeWidth = max(1, 1.5 * U)
    bg:setStrokeColor(0.86, 0.72, 0.44, 0.85)

    local tFont = safeFont(FONT_TITLE_PATH)
    local bFont = safeFont(FONT_BODY_PATH)
    local lbl = display.newText({
        parent = grp,
        text = title,
        x = x,
        y = y - h * 0.16,
        font = tFont,
        fontSize = clamp(floor(h * 0.28), 10, 17),
    })
    lbl:setFillColor(0.98, 0.94, 0.82, 1)

    local subTxt = display.newText({
        parent = grp,
        text = sub,
        x = x,
        y = y + h * 0.22,
        font = bFont,
        fontSize = clamp(floor(h * 0.20), 8, 12),
    })
    subTxt:setFillColor(0.86, 0.88, 0.80, 0.92)

    local moved = false
    bg:addEventListener("touch", function(ev)
        if ev.phase == "began" then
            moved = false
            bg.alpha = 0.76
            if display.getCurrentStage then
                pcall(function() display.getCurrentStage():setFocus(bg) end)
            end
            return true
        elseif ev.phase == "moved" then
            if abs((ev.x or 0) - (ev.xStart or 0)) > 12 * U or abs((ev.y or 0) - (ev.yStart or 0)) > 12 * U then
                moved = true
            end
            return true
        elseif ev.phase == "ended" or ev.phase == "cancelled" then
            bg.alpha = 0.94
            if display.getCurrentStage then
                pcall(function() display.getCurrentStage():setFocus(nil) end)
            end
            if not moved and ev.phase == "ended" and type(onTap) == "function" then
                pcall(onTap)
            end
            return true
        end
        return true
    end)
    return grp
end

local function openMenu()
    if not (type(display) == "table" and type(display.newGroup) == "function") then
        return false
    end
    destroyMenu()

    local m = getSafeMetrics()
    local U = m.U
    local panelW = clamp(floor(m.safeW * 0.64), floor(460 * U), floor(780 * U))
    local panelH = clamp(floor(m.safeH * 0.62), floor(380 * U), floor(460 * U))
    local px, py = m.cx, m.cy

    local root = display.newGroup()
    local overlay = (ModAPI and type(ModAPI.getOverlayLayer) == "function") and ModAPI.getOverlayLayer() or nil
    if overlay and overlay.insert then
        pcall(overlay.insert, overlay, root)
        pcall(overlay.toFront, overlay)
    end
    menuGroup = root
    isOpen = true

    local scrim = display.newRect(root, m.cx, m.cy, m.cw + 40, m.ch + 40)
    scrim:setFillColor(0.03, 0.03, 0.04, 0.72)
    scrim:addEventListener("touch", function(ev)
        if ev.phase == "ended" then destroyMenu() end
        return true
    end)

    local card = display.newRoundedRect(root, px, py, panelW, panelH, 10 * U)
    card:setFillColor(0.14, 0.11, 0.08, 0.96)
    card.strokeWidth = max(2, 2.5 * U)
    card:setStrokeColor(0.84, 0.66, 0.34, 0.95)
    card:addEventListener("touch", function() return true end)

    -- Subtle parchment backdrop inside panel
    local bgPaper, hasPaper = newImgOrRect(root, "image/texture/bg_paper.jpg", px, py, panelW - 10 * U, panelH - 10 * U, 0.18, 0.14, 0.10, 0.96)
    if hasPaper then
        pcall(bgPaper.setFillColor, bgPaper, 0.24, 0.20, 0.15, 0.96)
    end

    local tFont = safeFont(FONT_TITLE_PATH)
    local bFont = safeFont(FONT_BODY_PATH)

    local topY = py - panelH * 0.5 + 36 * U
    newImgOrRect(root, "image/items/belaz_skyship.png", px - panelW * 0.5 + 48 * U, topY, 54 * U, 53 * U, 0.2, 0.5, 0.7, 0.8)

    local hdr = display.newText({
        parent = root,
        text = "BELAZ-A75 NUCLEAR SKYSHIP  [F9]",
        x = px - 10 * U,
        y = topY - 8 * U,
        font = tFont,
        fontSize = clamp(floor(22 * U), 14, 26),
    })
    hdr:setFillColor(0.96, 0.84, 0.48, 1)

    local subHdr = display.newText({
        parent = root,
        text = "Project 'Burevestnik'  •  Cheat / Sandbox Console (Offline Only)",
        x = px - 10 * U,
        y = topY + 14 * U,
        font = bFont,
        fontSize = clamp(floor(11 * U), 9, 13),
    })
    subHdr:setFillColor(0.76, 0.88, 0.94, 0.92)

    local closeBtn = display.newRoundedRect(root, px + panelW * 0.5 - 30 * U, topY - 4 * U, 36 * U, 32 * U, 5 * U)
    closeBtn:setFillColor(0.56, 0.16, 0.14, 0.95)
    closeBtn.strokeWidth = 1.5
    closeBtn:setStrokeColor(0.95, 0.78, 0.54, 0.9)
    local closeTxt = display.newText({
        parent = root,
        text = "X",
        x = closeBtn.x,
        y = closeBtn.y,
        font = tFont,
        fontSize = clamp(floor(16 * U), 12, 20),
    })
    closeTxt:setFillColor(1, 0.94, 0.86, 1)
    closeBtn:addEventListener("touch", function(ev)
        if ev.phase == "ended" then destroyMenu() end
        return true
    end)

    -- Live telemetry bar
    local teleY = topY + 50 * U
    local teleBg = display.newRoundedRect(root, px, teleY, panelW - 34 * U, 44 * U, 6 * U)
    teleBg:setFillColor(0.08, 0.08, 0.10, 0.88)
    teleBg.strokeWidth = 1
    teleBg:setStrokeColor(0.32, 0.68, 0.82, 0.75)

    local teleTxt = display.newText({
        parent = root,
        text = "Telemetry loading...",
        x = px,
        y = teleY,
        font = bFont,
        fontSize = clamp(floor(11.5 * U), 9, 14),
    })
    teleTxt:setFillColor(0.68, 0.94, 1.0, 0.98)

    -- Action buttons (2 columns x 3 rows)
    local gridTop = teleY + 46 * U
    local availH = (py + panelH * 0.5 - 52 * U) - gridTop
    local rowH = clamp(floor(availH / 3) - 10 * U, floor(52 * U), floor(74 * U))
    local colW = floor((panelW - 46 * U) * 0.5)
    local colGap = 12 * U

    for i = 1, #ACTIONS do
        local a = ACTIONS[i]
        local col = (i - 1) % 2
        local row = floor((i - 1) / 2)
        local bx = px + (col == 0 and -(colW * 0.5 + colGap * 0.5) or (colW * 0.5 + colGap * 0.5))
        local by = gridTop + rowH * 0.5 + row * (rowH + 10 * U)
        makeButton(root, bx, by, colW, rowH, a.label, a.sub, a.tint, U, a.fn)
    end

    -- Status footer bar
    local ftrY = py + panelH * 0.5 - 26 * U
    local ftrBg = display.newRoundedRect(root, px, ftrY, panelW - 34 * U, 30 * U, 5 * U)
    ftrBg:setFillColor(0.09, 0.07, 0.05, 0.90)
    local ftrTxt = display.newText({
        parent = root,
        text = statusMsg,
        x = px,
        y = ftrY,
        font = bFont,
        fontSize = clamp(floor(11 * U), 9, 13),
    })

    refreshViewFn = function()
        if not menuGroup then return end
        local t = getTelemetry()
        local q1 = t.belazQuestDone and "DONE" or "LOCKED"
        local q2 = t.skyshipStep and ("STEP " .. tostring(t.skyshipStep)) or "INACTIVE"
        local flyStr = t.isFlying and "FLYING" or "GROUND"
        teleTxt.text = string.format(
            "BelAZ Q: %s  |  Skyship Q: %s  |  Owned: %d  |  Ride: %s (%s • %d km/h • %dt)",
            q1, q2, t.skyshipOwned, t.equippedId, flyStr, t.speed, t.capTons
        )
        ftrTxt.text = statusMsg
        if statusOk then
            ftrTxt:setFillColor(0.68, 0.96, 0.56, 1)
        else
            ftrTxt:setFillColor(1.0, 0.58, 0.48, 1)
        end
    end
    refreshViewFn()
    return true
end

local function toggleMenu()
    if isOpen then
        destroyMenu()
        return false
    end
    return openMenu()
end

local M = {
    openMenu = openMenu,
    closeMenu = destroyMenu,
    toggleMenu = toggleMenu,
    getStatus = function()
        return {
            isOpen = isOpen,
            telemetry = getTelemetry(),
            statusMsg = statusMsg,
        }
    end,
    actions = {
        spawnSkyship = runActionSpawnSkyship,
        spawnBelaz = runActionSpawnBelaz,
        grantSubsystems = runActionGrantSubsystems,
        grantMaterials = runActionGrantMaterials,
        unlockQuest = runActionUnlockQuest,
        teleportIrkutsk = runActionTeleportIrkutsk,
    },
}

_G.BelazSkyshipMod = M

function M.installHooks()
    if ModAPI and type(ModAPI.addKeybind) == "function" then
        ModAPI.addKeybind("f9", toggleMenu)
    end
    if not keyInstalled and type(Runtime) == "table" and type(Runtime.addEventListener) == "function" then
        keyInstalled = true
        Runtime:addEventListener("key", function(ev)
            if type(ev) == "table" and ev.phase == "down" and ev.keyName == "escape" and isOpen then
                destroyMenu()
                return true
            end
            return false
        end)
    end
    if ModAPI and type(ModAPI.registerWindow) == "function" then
        pcall(ModAPI.registerWindow, "belaz_skyship_mod_menu", {
            id = "belaz_skyship_mod_menu",
            open = openMenu,
            close = destroyMenu,
        })
    end
    -- Compact touch pill on Android/iOS only (PC stays clutter-free on F9)
    if isMobilePlatform() and ModAPI and type(ModAPI.registerHudWidget) == "function" then
        pcall(ModAPI.registerHudWidget, "belaz_skyship_mobile_btn", {
            hideInMenu = true,
            build = function(parent)
                local m = getSafeMetrics()
                local U = m.U
                local pill = display.newRoundedRect(parent, m.safeX + 52 * U, m.safeY + 132 * U, 68 * U, 28 * U, 6 * U)
                pill:setFillColor(0.14, 0.34, 0.44, 0.88)
                pill.strokeWidth = 1.5
                pill:setStrokeColor(0.56, 0.90, 1.0, 0.90)
                local txt = display.newText({
                    parent = parent,
                    text = "SKYSHIP",
                    x = pill.x,
                    y = pill.y,
                    font = safeFont(FONT_TITLE_PATH),
                    fontSize = clamp(floor(11 * U), 9, 13),
                })
                txt:setFillColor(0.90, 0.98, 1.0, 1)
                pill:addEventListener("touch", function(ev)
                    if ev.phase == "ended" then toggleMenu() end
                    return true
                end)
                return pill
            end,
        })
    end
end

return M
