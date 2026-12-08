-- PC Quality-of-Life Pack (pc_qol v1.1.0)
-- Target: 1.920.1.2+ on Windows PC (ModLoader v4.0 / Lua 5.1)
-- Zero save impact. Auto-skips on mobile platforms.

local ModAPI = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end

local platform = (ModAPI and ModAPI.platform) or (system and system.getInfo and system.getInfo("platform")) or "unknown"
if platform == "android" or platform == "ios" then
    if ModAPI and ModAPI.log then
        ModAPI.log("pc_qol: skipped on mobile platform `" .. tostring(platform) .. "`")
    end
    return
end

local modKeys = {
    shift = false,
    ctrl = false,
}

local controlMasterRef = nil
local prevRightDown = false

-- ============================================================================
-- 1. Wider Local & Global Map Zoom (preserves vanilla LOD tier counts)
-- ============================================================================
ModAPI.onModule("lib.config.map_config", function(cfg)
    if type(cfg) ~= "table" then
        return cfg
    end

    if type(cfg.zoomList) == "table" and #cfg.zoomList >= 2 then
        cfg.zoomList[1] = math.min(cfg.zoomList[1], 0.0014)
        cfg.zoomList[#cfg.zoomList] = math.max(cfg.zoomList[#cfg.zoomList], 0.48)
    end

    if type(cfg.zoomGlobalList) == "table" and #cfg.zoomGlobalList >= 2 then
        cfg.zoomGlobalList[1] = math.min(cfg.zoomGlobalList[1], 0.06)
        cfg.zoomGlobalList[#cfg.zoomGlobalList] = math.max(cfg.zoomGlobalList[#cfg.zoomGlobalList], 1.15)
    end

    ModAPI.log("pc_qol: widened map_config zoom range")
    return cfg
end)

-- ============================================================================
-- 2. Visibility, ScrollView Tracking & Mouse Wheel UI Scrolling
-- ============================================================================
local scrollRegistry = setmetatable({}, { __mode = "k" })
local scrollOrder = 0

local function isDisplayObjAlive(node)
    return (type(node) == "table" or type(node) == "userdata") and node.removeSelf ~= nil
end

local function isVisibleInHierarchy(node)
    local cur = node
    for _ = 1, 32 do
        if not isDisplayObjAlive(cur) then
            return false
        end
        if cur.isVisible == false then
            return false
        end
        local alpha = tonumber(cur.alpha)
        if alpha ~= nil and alpha <= 0.01 then
            return false
        end
        if cur.parent == nil then
            return true
        end
        cur = cur.parent
    end
    return false
end

local function getScrollDims(sv)
    local visW = tonumber(sv.width) or 0
    local visH = tonumber(sv.height) or 0
    local viewW = 0
    local viewH = 0

    if type(sv.getViewHeight) == "function" then
        local okH, resH = pcall(sv.getViewHeight, sv)
        if okH and type(resH) == "number" then
            viewH = resH
        end
    end
    if viewH <= 0 and type(sv._view) == "table" and type(sv._view.contentHeight) == "number" then
        viewH = sv._view.contentHeight
    end

    if type(sv.getViewWidth) == "function" then
        local okW, resW = pcall(sv.getViewWidth, sv)
        if okW and type(resW) == "number" then
            viewW = resW
        end
    end
    if viewW <= 0 and type(sv._view) == "table" and type(sv._view.contentWidth) == "number" then
        viewW = sv._view.contentWidth
    end

    return visW, visH, viewW, viewH
end

local function isPointInsideBounds(bounds, x, y)
    if type(bounds) ~= "table" or type(x) ~= "number" or type(y) ~= "number" then
        return false
    end
    if type(bounds.xMin) ~= "number" or type(bounds.xMax) ~= "number"
        or type(bounds.yMin) ~= "number" or type(bounds.yMax) ~= "number" then
        return false
    end
    return x >= bounds.xMin and x <= bounds.xMax and y >= bounds.yMin and y <= bounds.yMax
end

local function findBestScrollView(mx, my, allowFallback)
    local bestHit = nil
    local bestHitOrder = -1
    local bestFallback = nil
    local bestFallbackOrder = -1

    for sv, order in pairs(scrollRegistry) do
        if isVisibleInHierarchy(sv) then
            local visW, visH, viewW, viewH = getScrollDims(sv)
            local canV = (sv.verticalScrollDisabled ~= true) and (viewH > visH + 2) and (type(sv.setScrollPosY) == "function")
            local canH = (sv.horizontalScrollDisabled ~= true) and (viewW > visW + 2) and (type(sv.setScrollPosX) == "function")
            if canV or canH then
                if isPointInsideBounds(sv.contentBounds, mx, my) then
                    if order > bestHitOrder then
                        bestHit = sv
                        bestHitOrder = order
                    end
                elseif allowFallback and order > bestFallbackOrder then
                    bestFallback = sv
                    bestFallbackOrder = order
                end
            end
        end
    end

    return bestHit or bestFallback
end

local function scrollViewByWheel(sv, scrollY, isShift)
    local visW, visH, viewW, viewH = getScrollDims(sv)
    local mult = isShift and 2.2 or 1.0

    local maxY = math.max(0, viewH - visH)
    if sv.verticalScrollDisabled ~= true and maxY > 2 and type(sv.setScrollPosY) == "function" then
        local curY = 0
        if type(sv.getScrollPosY) == "function" then
            local okY, yVal = pcall(sv.getScrollPosY, sv)
            if okY and type(yVal) == "number" then
                curY = yVal
            end
        end
        local step = math.max(90, math.min(240, visH * 0.28)) * mult
        local dir = (scrollY > 0) and -1 or 1
        local newY = math.max(-maxY, math.min(0, curY + dir * step))
        pcall(sv.setScrollPosY, sv, newY, 60)
        if type(sv.updateScrollHints) == "function" then
            pcall(sv.updateScrollHints, sv)
        end
        return true
    end

    local maxX = math.max(0, viewW - visW)
    if sv.horizontalScrollDisabled ~= true and maxX > 2 and type(sv.setScrollPosX) == "function" then
        local curX = 0
        if type(sv.getScrollPosX) == "function" then
            local okX, xVal = pcall(sv.getScrollPosX, sv)
            if okX and type(xVal) == "number" then
                curX = xVal
            end
        end
        local step = math.max(90, math.min(240, visW * 0.28)) * mult
        local dir = (scrollY > 0) and -1 or 1
        local newX = math.max(-maxX, math.min(0, curX + dir * step))
        pcall(sv.setScrollPosX, sv, newX, 60)
        if type(sv.updateScrollHints) == "function" then
            pcall(sv.updateScrollHints, sv)
        end
        return true
    end

    return false
end

ModAPI.onModule("lib.interface.obj", function(obj)
    if type(obj) ~= "table" or type(obj.newScrollView) ~= "function" then
        return obj
    end
    if not _G.__pc_qol_scroll_wrapped then
        _G.__pc_qol_scroll_wrapped = true
        local origNewScrollView = obj.newScrollView
        obj.newScrollView = function(...)
            local sv = origNewScrollView(...)
            if type(sv) == "table" or type(sv) == "userdata" then
                scrollOrder = scrollOrder + 1
                scrollRegistry[sv] = scrollOrder
            end
            return sv
        end
        ModAPI.log("pc_qol: wrapped lib.interface.obj.newScrollView for mouse-wheel UI scrolling")
    end
    return obj
end)

-- ============================================================================
-- 3. Game State, Fullscreen, Camera, ESC Toggle & Modal Helpers
-- ============================================================================
local State = {}

function State.isCustomModWindowOpen()
    local coop = _G.GeigerLanCoop
    if type(coop) == "table" then
        if type(coop.getState) == "function" then
            local ok, st = pcall(coop.getState)
            if ok and type(st) == "table" and st.isOpen == true then
                return true
            end
        elseif type(coop.view) == "table" and coop.view.isOpen == true then
            return true
        end
    end

    local merc = _G.MercenaryCompanion
    if type(merc) == "table" and type(merc.UI) == "table" and type(merc.UI.isOpen) == "function" then
        local ok, isOpen = pcall(merc.UI.isOpen)
        if ok and isOpen == true then
            return true
        end
    end

    return false
end

function State.isInMemoryGameLoaded()
    if type(main) ~= "table" or type(main.interface) ~= "table" then
        return false
    end
    if main.interface.isCreated ~= true then
        return false
    end
    if type(main.character) ~= "table" or type(main.character.get) ~= "function" then
        return false
    end
    local okInv, inv = pcall(main.character.get, main.character, "inventory")
    return okInv and inv ~= nil
end

function State.isInterfaceOpen(uiId)
    if type(main) ~= "table" or type(main.interface) ~= "table" or type(main.interface.getObj) ~= "function" then
        return false
    end
    local ok, obj = pcall(main.interface.getObj, main.interface, uiId)
    return ok and type(obj) == "table" and obj.isOpen == true
end

function State.isTextInputActive()
    if State.isCustomModWindowOpen() then
        return true
    end
    for _, uiId in ipairs({ "input_dialog", "online_set_name", "chat", "moder_chat", "clan_create", "clan_search", "shop_email" }) do
        if State.isInterfaceOpen(uiId) then
            return true
        end
    end
    return false
end

function State.hasBlockingDialogOpen()
    for _, uiId in ipairs({ "confirm", "message", "input_dialog", "settings", "main_menu", "language_dialog", "drop", "relax", "recipe_craft", "dialog_marker", "item_obj_info", "choose_item" }) do
        if State.isInterfaceOpen(uiId) then
            return true
        end
    end
    return false
end

function State.isTutorialActive()
    if type(main) ~= "table" or type(main.character) ~= "table" or type(main.character.get) ~= "function" then
        return false
    end
    local okT, tut = pcall(main.character.get, main.character, "tutorialInfo")
    return okT and tut ~= nil and tut ~= false
end

function State.isBackActionRestricted()
    if type(main) ~= "table" or type(main.cache) ~= "table" or type(main.cache.get) ~= "function" then
        return false
    end
    local okR, restricted = pcall(main.cache.get, main.cache, "isBackActionRestricted")
    return okR and restricted == true
end

function State.triggerButtonById(btnId, requireVisible)
    if type(main) ~= "table" or type(main.button) ~= "table" or type(main.button.getObj) ~= "function" then
        return false
    end
    local okGet, btn = pcall(main.button.getObj, main.button, btnId)
    if not okGet or not isDisplayObjAlive(btn) then
        return false
    end
    if requireVisible ~= false and not isVisibleInHierarchy(btn) then
        return false
    end
    if type(btn._action) == "function" then
        pcall(btn._action, btn)
        return true
    end
    return false
end

function State.closePauseSettingsMenu()
    if State.triggerButtonById("pause_close", false) then
        return true
    end
    if type(main) == "table" and type(main.game) == "table" and type(main.game.timeResume) == "function" then
        pcall(main.game.timeResume, main.game)
    end
    if type(main) == "table" and type(main.interface) == "table" and type(main.interface.close) == "function" then
        pcall(main.interface.close, main.interface, "settings")
        return true
    end
    return false
end

function State.resumeFromMainMenuIfLoaded(mmUi)
    if not State.isInMemoryGameLoaded() then
        return false
    end
    local resumeObj = (type(mmUi) == "table" and mmUi.gameResume) or nil
    if resumeObj and resumeObj.isVisible == false then
        return false
    end
    if State.triggerButtonById("mm_resume", false) then
        return true
    end
    if type(main) == "table" and type(main.game) == "table" and type(main.game.resumeGame) == "function" then
        pcall(main.game.resumeGame, main.game)
        return true
    end
    return false
end

function State.tryTriggerModalConfirm()
    if type(main) ~= "table" or type(main.interface) ~= "table" or type(main.interface.getOpenedInterfaceList) ~= "function" then
        return false
    end
    local okList, opened = pcall(main.interface.getOpenedInterfaceList, main.interface)
    if not okList or type(opened) ~= "table" then
        return false
    end
    for i = 1, #opened do
        local entry = opened[i]
        if type(entry) == "table" and entry.isOpen then
            local id = entry.id
            if id == "confirm" then
                return State.triggerButtonById("confirm_ok", true)
            elseif id == "message" then
                return State.triggerButtonById("message_close", true)
            elseif id == "drop" then
                return State.triggerButtonById("item_drop_ok", true)
            elseif id == "relax" then
                return State.triggerButtonById("relax_ok", true)
            elseif id == "recipe_craft" then
                return State.triggerButtonById("ci_start", true)
            elseif id == "settings" or id == "main_menu" or id == "input_dialog" then
                return false
            end
        end
    end
    return false
end

local function toggleFullscreen()
    if type(native) ~= "table" or type(native.getProperty) ~= "function" or type(native.setProperty) ~= "function" then
        return
    end
    local okGet, mode = pcall(native.getProperty, "windowMode")
    if not okGet then
        return
    end
    local nextMode = (mode == "fullscreen") and "normal" or "fullscreen"
    local okSet = pcall(native.setProperty, "windowMode", nextMode)
    if okSet then
        ModAPI.log("pc_qol: windowMode -> " .. tostring(nextMode))
    end
end

local function isMapInteractive(control)
    if type(control) ~= "table" or type(control.checkMapKeyEvent) ~= "function" then
        return false
    end
    local ok, res = pcall(control.checkMapKeyEvent, control)
    return ok and res == true
end

local function isGlobalMapOpen()
    return type(main) == "table"
        and type(main.map) == "table"
        and type(main.map.global) == "table"
        and type(main.map.global.checkOpen) == "function"
        and main.map.global:checkOpen() == true
end

local function isTutorialFixedMap()
    if type(main) ~= "table" or type(main.tutorial) ~= "table" then
        return false
    end
    if type(main.tutorial.isFixedMap) == "function" then
        local ok, fixed = pcall(main.tutorial.isFixedMap, main.tutorial)
        return ok and fixed == true
    end
    return false
end

local function zoomMapByFactor(control, factor)
    if not isMapInteractive(control) or isTutorialFixedMap() then
        return false
    end
    if type(main) ~= "table" or type(main.map) ~= "table" then
        return false
    end
    local g = main.map.group
    if (type(g) ~= "table" and type(g) ~= "userdata") or type(g.xScale) ~= "number" then
        return false
    end
    if type(main.map.zoom) == "function" then
        pcall(main.map.zoom, main.map, { scale = g.xScale * factor })
    end
    if type(main.map.update) == "function" then
        pcall(main.map.update, main.map)
    end
    return true
end

local function recenterOnPlayer()
    if type(main) ~= "table" or type(main.map) ~= "table" then
        return false
    end
    if type(main.map.move) == "function" then
        pcall(main.map.move, main.map, { time = 220 })
        return true
    end
    return false
end

local function isCutsceneOrDreamOpen()
    return State.isInterfaceOpen("cutscene") or State.isInterfaceOpen("dream")
end

local function isPlayerMovingOrHasTarget()
    if type(main) ~= "table" or type(main.cache) ~= "table" or type(main.cache.get) ~= "function" then
        return false
    end
    local okGo, isGoing = pcall(main.cache.get, main.cache, "go")
    local okLast, isLast = pcall(main.cache.get, main.cache, "isLastStep")
    if (okGo and isGoing) and not (okLast and isLast) then
        return true
    end
    local okTgt, targetPos = pcall(main.cache.get, main.cache, "targetPos")
    local okPos, curPos = false, nil
    if type(main.character) == "table" and type(main.character.get) == "function" then
        okPos, curPos = pcall(main.character.get, main.character, "position")
    end
    if okTgt and type(targetPos) == "table" and okPos and type(curPos) == "table" then
        if targetPos.x ~= curPos.x or targetPos.y ~= curPos.y then
            return true
        end
    end
    return false
end

-- ============================================================================
-- 4. Module-Scope Key Listener (Shift/Ctrl tracking + Battle popup ESC/Enter)
-- ============================================================================
if not _G.__pc_qol_modkeys_installed and Runtime and type(Runtime.addEventListener) == "function" then
    _G.__pc_qol_modkeys_installed = true
    Runtime:addEventListener("key", function(event)
        if type(event) ~= "table" or not event.keyName then
            return false
        end
        local k = string.lower(tostring(event.keyName))
        local isDown = (event.phase == "down")
        if event.phase == "down" or event.phase == "up" then
            if k == "leftshift" or k == "rightshift" or k == "shift" then
                modKeys.shift = isDown
            elseif k == "leftcontrol" or k == "rightcontrol" or k == "control" then
                modKeys.ctrl = isDown
            end
        end

        if isDown and event.isRepeat ~= true then
            local finishOk = type(main) == "table"
                and type(main.loading) == "table"
                and type(main.loading.checkFinish) == "function"
                and select(2, pcall(main.loading.checkFinish, main.loading)) == true

            if finishOk and not State.isCustomModWindowOpen() and type(main.cache) == "table" and type(main.cache.get) == "function" then
                local okB, isBattle = pcall(main.cache.get, main.cache, "isBattle")
                local okA, isAnim = pcall(main.cache.get, main.cache, "isAnimBattle")
                if okB and isBattle == true and not (okA and isAnim == true) then
                    if k == "escape" or k == "back" then
                        if not State.isBackActionRestricted()
                            and type(main.interface) == "table"
                            and type(main.interface.closeCurrentInterface) == "function" then
                            local okC, closed = pcall(main.interface.closeCurrentInterface, main.interface, { isBackAction = true })
                            if okC and closed == true then
                                return true
                            end
                        end
                    elseif k == "enter" or k == "numpadenter" then
                        if State.tryTriggerModalConfirm() then
                            return true
                        end
                    end
                end
            end
        end
        return false
    end)
end

-- ============================================================================
-- 5. On-Button PC Keycap Badges (Zero anchorChildren Layout Shift)
-- ============================================================================
local Badges = {
    count = 0,
    font = nil,
}

local BUTTON_BADGE_SPECS = {
    -- Bottom HUD bar (ui_game_bottom)
    panel_clan_chat = { label = "T", anchor = "bl_hud" },
    panel_clan      = { label = "O", anchor = "bl_hud" },
    panel_character = { label = "P", anchor = "bl_hud" },
    panel_quest     = { label = "Q", anchor = "bl_hud" },
    panel_shop      = { label = "B", anchor = "bl_hud" },
    panel_inventory = { label = "I", anchor = "bl_hud" },
    panel_droplist  = { label = "G", anchor = "bl_hud" },
    panel_camp      = { label = "C", anchor = "bl_hud" },

    -- Character popup sub-menu (panel_list)
    panel_disease   = { label = "H", anchor = "bl_sub" },
    panel_perk      = { label = "K", anchor = "bl_sub" },
    panel_ally      = { label = "L", anchor = "bl_sub" },
    panel_mail      = { label = "U", anchor = "bl_sub" },

    -- Overworld navigator Move / Stop button
    nav_move        = { label = "SPACE", anchor = "bc" },

    -- Area / Inventory / Droplist quick actions
    area_search_location  = { label = "F", anchor = "br" },
    area_base_open        = { label = "F", anchor = "br" },
    area_story_start      = { label = "F", anchor = "br" },
    droplist_pickup_all   = { label = "X", anchor = "br" },
    droplist_search_all   = { label = "V", anchor = "br" },
    droplist_sorting      = { label = "Z", anchor = "br" },
    inventory_sorting     = { label = "Z", anchor = "br" },
    inventory_arrow_left  = { label = "A", anchor = "bc" },
    inventory_arrow_right = { label = "D", anchor = "bc" },
    droplist_arrow_left   = { label = "A", anchor = "bc" },
    droplist_arrow_right  = { label = "D", anchor = "bc" },

    -- Primary Confirm / OK / Start modal buttons
    confirm_ok      = { label = "ENTER", anchor = "br" },
    message_close   = { label = "ENTER", anchor = "br" },
    item_drop_ok    = { label = "ENTER", anchor = "br" },
    relax_ok        = { label = "ENTER", anchor = "br" },
    ci_start        = { label = "ENTER", anchor = "br" },

    -- Close / Cancel buttons (ESC)
    pause_close       = { label = "ESC", anchor = "bc" },
    area_cross        = { label = "ESC", anchor = "bc" },
    item_cross        = { label = "ESC", anchor = "bc" },
    equipment_cross   = { label = "ESC", anchor = "bc" },
    quest_cross       = { label = "ESC", anchor = "bc" },
    camp_close_button = { label = "ESC", anchor = "bc" },
    map_global_close  = { label = "ESC", anchor = "bc" },
    ci_close          = { label = "ESC", anchor = "bc" },
    confirm_cancel    = { label = "ESC", anchor = "br" },
    relax_cancel      = { label = "ESC", anchor = "br" },
    item_drop_cancel  = { label = "ESC", anchor = "br" },

    -- Main menu Resume (only shown when returning to an already-loaded in-memory game)
    mm_resume         = { label = "ESC", anchor = "br", onlyWhenGameLoaded = true },
}

local function loadBadgeFont()
    if Badges.font ~= nil then
        return Badges.font
    end
    if type(native) == "table" then
        if type(native.newFont) == "function" then
            local ok, f = pcall(native.newFont, "russo_one.ttf")
            if ok and f then
                Badges.font = f
                return f
            end
        end
        Badges.font = native.systemFontBold or native.systemFont or "Arial"
        return Badges.font
    end
    Badges.font = "Arial"
    return Badges.font
end

local function newKeyRect(parent, w, h, radius)
    if type(display) ~= "table" then
        return nil
    end
    if type(display.newRoundedRect) == "function" then
        local ok, r = pcall(display.newRoundedRect, parent, 0, 0, w, h, radius)
        if ok and r then
            return r
        end
    end
    if type(display.newRect) == "function" then
        local ok2, r2 = pcall(display.newRect, parent, 0, 0, w, h)
        if ok2 and r2 then
            return r2
        end
    end
    return nil
end

local function measureButtonBaseDims(btn, anchorMode)
    if not isDisplayObjAlive(btn) then
        return 0, 0
    end
    if anchorMode == "tl_circle" and type(btn.obj) == "table" and isDisplayObjAlive(btn.obj[2]) then
        local c = btn.obj[2]
        local cw = (tonumber(c.width) or 0) * math.abs(tonumber(c.xScale) or 1)
        local ch = (tonumber(c.height) or 0) * math.abs(tonumber(c.yScale) or 1)
        if cw > 12 and ch > 12 then
            return cw, ch
        end
    end

    local w = tonumber(btn._width) or tonumber(btn.width) or 0
    local h = tonumber(btn._height) or tonumber(btn.height) or 0
    if (w <= 0 or h <= 0) and type(btn.obj) == "table" and isDisplayObjAlive(btn.obj[1]) then
        local o = btn.obj[1]
        w = (tonumber(o.width) or 0) * math.abs(tonumber(o.xScale) or 1)
        h = (tonumber(o.height) or 0) * math.abs(tonumber(o.yScale) or 1)
    end
    return w, h
end

function Badges.attach(btn, label, anchorMode, opts)
    if type(display) ~= "table" or type(display.newGroup) ~= "function" then
        return false
    end
    if not isDisplayObjAlive(btn) or type(label) ~= "string" or label == "" then
        return false
    end

    if btn.__pcQolBadgeLabel == label and isDisplayObjAlive(btn.__pcQolBadgeGroup) then
        if type(opts) == "table" and opts.onlyWhenGameLoaded then
            btn.__pcQolBadgeGroup.isVisible = State.isInMemoryGameLoaded()
        end
        pcall(btn.__pcQolBadgeGroup.toFront, btn.__pcQolBadgeGroup)
        return true
    end

    if isDisplayObjAlive(btn.__pcQolBadgeGroup) then
        pcall(btn.__pcQolBadgeGroup.removeSelf, btn.__pcQolBadgeGroup)
        btn.__pcQolBadgeGroup = nil
        btn.__pcQolBadgeLabel = nil
    end

    local baseW, baseH = measureButtonBaseDims(btn, anchorMode)
    if baseW < 24 or baseH < 20 then
        return false
    end

    local shk = tonumber(_G.SHK) or 1080
    local bh
    if baseH < shk * 0.072 then
        bh = math.floor(shk * 0.020)
    elseif baseH < shk * 0.096 then
        bh = math.floor(shk * 0.0215)
    else
        bh = math.floor(shk * 0.026)
    end
    bh = math.max(16, math.min(bh, math.floor(baseH * 0.40), math.floor(baseH - 6)))

    local n = string.len(label)
    local bw
    if n == 1 then
        bw = math.max(bh + 2, math.floor(bh * 1.14))
    elseif n <= 3 then
        bw = math.floor(bh * 2.05)
    else
        bw = math.floor(bh * 2.85)
    end
    bw = math.max(18, math.min(bw, math.floor(baseW - 6)))

    if bw < 16 or bh < 14 then
        return false
    end

    -- Keep outer shadow strictly inside button bounds so anchorChildren=true never shifts
    local shadowW = math.min(baseW - 4, bw + 3)
    local shadowH = math.min(baseH - 4, bh + 3)
    local rimW = math.max(12, shadowW - 2)
    local rimH = math.max(10, shadowH - 2)
    local faceW = math.max(10, rimW - 2)
    local faceH = math.max(8, rimH - 2)

    local maxX = math.max(0, (baseW - shadowW) * 0.5 - 2)
    local maxY = math.max(0, (baseH - shadowH) * 0.5 - 2)

    local bx, by = 0, 0
    if anchorMode == "bl_hud" then
        bx = -baseW * 0.5 + shadowW * 0.5 + 8
        by = baseH * 0.5 - shadowH * 0.5 - 18
    elseif anchorMode == "bl_sub" then
        bx = -baseW * 0.5 + shadowW * 0.5 + 10
        by = baseH * 0.5 - shadowH * 0.5 - 9
    elseif anchorMode == "ml" then
        bx = -baseW * 0.5 + shadowW * 0.5 + 8
        by = 0
    elseif anchorMode == "bc" then
        bx = 0
        by = baseH * 0.5 - shadowH * 0.5 - 2
    elseif anchorMode == "tl_circle" then
        bx = -baseW * 0.31
        by = -baseH * 0.31
    else -- "br"
        bx = baseW * 0.5 - shadowW * 0.5 - 6
        by = baseH * 0.5 - shadowH * 0.5 - 5
    end

    bx = math.max(-maxX, math.min(maxX, bx))
    by = math.max(-maxY, math.min(maxY, by))

    local badgeGrp = display.newGroup()
    badgeGrp.x = bx
    badgeGrp.y = by

    local isEsc = (label == "ESC")

    local shadow = newKeyRect(badgeGrp, shadowW, shadowH, 5)
    if shadow and shadow.setFillColor then
        shadow:setFillColor(0.03, 0.02, 0.02, 0.90)
    end

    local rim = newKeyRect(badgeGrp, rimW, rimH, 4)
    if rim and rim.setFillColor then
        if isEsc then
            rim:setFillColor(0.96, 0.68, 0.32, 0.95)
        else
            rim:setFillColor(0.88, 0.73, 0.40, 0.92)
        end
    end

    local face = newKeyRect(badgeGrp, faceW, faceH, 3.5)
    if face and face.setFillColor then
        face:setFillColor(0.12, 0.10, 0.08, 0.95)
    end

    if type(display.newRect) == "function" then
        local hiW = math.max(4, faceW - 4)
        local okHi, hi = pcall(display.newRect, badgeGrp, 0, -faceH * 0.5 + 1.5, hiW, 1.5)
        if okHi and hi and hi.setFillColor then
            hi:setFillColor(1.0, 0.94, 0.76, 0.22)
        end
    end

    if type(display.newText) == "function" then
        local fontMult = (n == 1 and 0.66) or (n <= 3 and 0.56) or 0.48
        local fSize = math.max(10, math.floor(faceH * fontMult))
        local okTxt, txt = pcall(display.newText, {
            parent = badgeGrp,
            text = label,
            x = 0,
            y = 0,
            font = loadBadgeFont(),
            fontSize = fSize,
        })
        if okTxt and txt and txt.setFillColor then
            if isEsc then
                txt:setFillColor(1.0, 0.88, 0.54, 1.0)
            else
                txt:setFillColor(1.0, 0.94, 0.76, 1.0)
            end
            if txt.width and txt.width > (faceW - 4) and txt.width > 0 then
                local sc = (faceW - 4) / txt.width
                txt.xScale = sc
                txt.yScale = sc
            end
        end
    end

    if type(opts) == "table" and opts.onlyWhenGameLoaded then
        badgeGrp.isVisible = State.isInMemoryGameLoaded()
    end

    if type(btn.insert) == "function" then
        btn:insert(badgeGrp)
    end

    btn.__pcQolBadgeGroup = badgeGrp
    btn.__pcQolBadgeLabel = label
    btn.__pcQolBadgeOnlyLoaded = (type(opts) == "table" and opts.onlyWhenGameLoaded == true)
    Badges.count = Badges.count + 1

    if type(btn.update) == "function" and not btn.__pcQolUpdateWrapped then
        btn.__pcQolUpdateWrapped = true
        local origBtnUpdate = btn.update
        btn.update = function(selfBtn, ...)
            local r1, r2, r3 = origBtnUpdate(selfBtn, ...)
            if isDisplayObjAlive(selfBtn.__pcQolBadgeGroup) then
                if selfBtn.__pcQolBadgeOnlyLoaded then
                    selfBtn.__pcQolBadgeGroup.isVisible = State.isInMemoryGameLoaded()
                end
                pcall(selfBtn.__pcQolBadgeGroup.toFront, selfBtn.__pcQolBadgeGroup)
            end
            return r1, r2, r3
        end
    end

    return true
end

function Badges.decorateNavigator(navUi)
    if type(navUi) ~= "table" and type(navUi) ~= "userdata" then
        return
    end
    if type(navUi.navTable) == "table" then
        if navUi.navTable.nav_pause then
            Badges.attach(navUi.navTable.nav_pause, "ESC", "bc")
        end
        if navUi.navTable.nav_map_global then
            Badges.attach(navUi.navTable.nav_map_global, "M", "bc")
        end
        if navUi.navTable.nav_marker then
            Badges.attach(navUi.navTable.nav_marker, "N", "bc")
        end
    end
    if type(navUi.hotBarTable) == "table" then
        for slotIdx = 1, 4 do
            local slotBtn = navUi.hotBarTable[slotIdx]
            if slotBtn then
                Badges.attach(slotBtn, tostring(slotIdx), "tl_circle")
            end
        end
    end
    if navUi.moveButton then
        Badges.attach(navUi.moveButton, "SPACE", "bc")
    end
end

function Badges.syncMainMenuResume(mmUi)
    local loaded = State.isInMemoryGameLoaded()
    local btn = (type(mmUi) == "table" and mmUi.gameResume) or nil
    if not isDisplayObjAlive(btn) and type(main) == "table" and type(main.button) == "table" and type(main.button.getObj) == "function" then
        local okG, b = pcall(main.button.getObj, main.button, "mm_resume")
        if okG then btn = b end
    end
    if isDisplayObjAlive(btn) then
        if isDisplayObjAlive(btn.__pcQolBadgeGroup) then
            btn.__pcQolBadgeGroup.isVisible = loaded
            pcall(btn.__pcQolBadgeGroup.toFront, btn.__pcQolBadgeGroup)
        else
            Badges.attach(btn, "ESC", "br", { onlyWhenGameLoaded = true })
        end
    end
end

-- Hook Surface 1: lib.interface.button_logic (button creation)
ModAPI.onModule("lib.interface.button_logic", function(buttonLogic)
    if type(buttonLogic) ~= "table" or type(buttonLogic.create) ~= "function" then
        return buttonLogic
    end
    if not _G.__pc_qol_button_logic_wrapped then
        _G.__pc_qol_button_logic_wrapped = true
        local origCreate = buttonLogic.create
        buttonLogic.create = function(self, params, ...)
            local btn = origCreate(self, params, ...)
            if isDisplayObjAlive(btn) then
                local bid = (type(params) == "table" and params.id) or btn._buttonId
                local spec = bid and BUTTON_BADGE_SPECS[bid] or nil
                if spec then
                    pcall(Badges.attach, btn, spec.label, spec.anchor, spec)
                end
            end
            return btn
        end
        ModAPI.log("pc_qol: hooked lib.interface.button_logic.create for PC keycap badges")
    end
    return buttonLogic
end)

-- Hook Surface 2: lib.interface.ui_logic (universal ESC on buttonClose + dynamic navigator/main_menu)
ModAPI.onModule("lib.interface.ui_logic", function(uiLogic)
    if type(uiLogic) ~= "table" or type(uiLogic.create) ~= "function" then
        return uiLogic
    end
    if not _G.__pc_qol_ui_logic_wrapped then
        _G.__pc_qol_ui_logic_wrapped = true
        local origUiCreate = uiLogic.create
        uiLogic.create = function(self, params, ...)
            local uiObj = origUiCreate(self, params, ...)
            if isDisplayObjAlive(uiObj) then
                local uiId = uiObj.id
                -- Universal ESC badge on buttonClose (NEVER on settings.buttonClose which is Main Menu)
                if uiId ~= "settings" and uiObj.notBackClose ~= true and isDisplayObjAlive(uiObj.buttonClose) then
                    if not isDisplayObjAlive(uiObj.buttonClose.__pcQolBadgeGroup) then
                        local bw0, bh0 = measureButtonBaseDims(uiObj.buttonClose, "bc")
                        local mode = (bw0 <= bh0 * 1.45) and "bc" or "br"
                        pcall(Badges.attach, uiObj.buttonClose, "ESC", mode)
                    end
                end

                if uiId == "game_navigator" then
                    pcall(Badges.decorateNavigator, uiObj)
                    if not uiObj.__pcQolNavWrapped then
                        uiObj.__pcQolNavWrapped = true
                        for _, fnName in ipairs({ "updateAfterOpen", "updateTick10", "update" }) do
                            if type(uiObj[fnName]) == "function" then
                                local origFn = uiObj[fnName]
                                uiObj[fnName] = function(selfNav, ...)
                                    local r1, r2 = origFn(selfNav, ...)
                                    pcall(Badges.decorateNavigator, selfNav)
                                    return r1, r2
                                end
                            end
                        end
                    end
                elseif uiId == "main_menu" then
                    pcall(Badges.syncMainMenuResume, uiObj)
                    if not uiObj.__pcQolMainMenuWrapped then
                        uiObj.__pcQolMainMenuWrapped = true
                        for _, fnName in ipairs({ "updateBeforeOpen", "updateAfterOpen", "update" }) do
                            if type(uiObj[fnName]) == "function" then
                                local origFn = uiObj[fnName]
                                uiObj[fnName] = function(selfMm, ...)
                                    local r1, r2 = origFn(selfMm, ...)
                                    pcall(Badges.syncMainMenuResume, selfMm)
                                    return r1, r2
                                end
                            end
                        end
                    end
                end
            end
            return uiObj
        end
        ModAPI.log("pc_qol: hooked lib.interface.ui_logic.create for ESC & navigator keycap badges")
    end
    return uiLogic
end)

-- Hook Surface 3: lib.interface.ui_function (fix ESC/Right-Click closing settings & resuming from main_menu)
ModAPI.onModule("lib.interface.ui_function", function(uiFn)
    local target = (type(main) == "table" and type(main.interface) == "table" and main.interface) or uiFn
    if type(target) ~= "table" or type(target.closeCurrentInterface) ~= "function" then
        return uiFn
    end
    if not _G.__pc_qol_close_current_wrapped then
        _G.__pc_qol_close_current_wrapped = true
        local origCloseCurrent = target.closeCurrentInterface
        target.closeCurrentInterface = function(self, params, ...)
            local okList, opened = pcall(self.getOpenedInterfaceList, self)
            if okList and type(opened) == "table" then
                local isBack = (type(params) == "table" and params.isBackAction == true)
                for i = 1, #opened do
                    local entry = opened[i]
                    if type(entry) == "table" and entry.isOpen then
                        if entry.id == "settings" then
                            return State.closePauseSettingsMenu()
                        elseif entry.id == "main_menu" then
                            State.resumeFromMainMenuIfLoaded(entry)
                            return true
                        elseif entry.id == "panel_list" then
                            if type(self.category) == "table" and type(self.category.closeAll) == "function" then
                                pcall(self.category.closeAll, self.category)
                            elseif type(self.close) == "function" then
                                pcall(self.close, self, "panel_list")
                            end
                            return true
                        end
                        if (isBack and entry.notBackClose)
                            or (type(entry.buttonClose) == "table" and type(entry.buttonClose._action) == "function")
                            or (type(entry.closeAction) == "function") then
                            return origCloseCurrent(self, params, ...)
                        end
                    end
                end
            end
            return origCloseCurrent(self, params, ...)
        end
        ModAPI.log("pc_qol: wrapped main.interface.closeCurrentInterface for clean ESC Pause/Main Menu toggle")
    end
    return uiFn
end)

-- ============================================================================
-- 6. Unified Mouse Handler & Control Master Back-Action Fix
-- ============================================================================
local function canRightClickCloseModal()
    if type(main) ~= "table" or type(main.interface) ~= "table" then
        return false
    end
    if State.isCustomModWindowOpen() or State.isBackActionRestricted() then
        return false
    end
    return type(main.interface.closeCurrentInterface) == "function"
end

local function onPcMouseEvent(event)
    if type(event) ~= "table" then
        return false
    end

    -- Edge-triggered Right-Click closes active modal/settings (never opens Settings on bare map)
    local isRightDown = (event.isSecondaryButtonDown == true)
    if isRightDown and not prevRightDown then
        prevRightDown = true
        if controlMasterRef and not isMapInteractive(controlMasterRef) and canRightClickCloseModal() then
            pcall(main.interface.closeCurrentInterface, main.interface, { isBackAction = true })
            return true
        end
    elseif not isRightDown then
        prevRightDown = false
    end

    -- Mouse wheel handling
    local scrollY = tonumber(event.scrollY) or 0
    if math.abs(scrollY) > 0.05 then
        local onMap = isMapInteractive(controlMasterRef)
        local sv = findBestScrollView(event.x, event.y, not onMap)
        if sv then
            scrollViewByWheel(sv, scrollY, modKeys.shift)
            return true
        end

        if onMap and not isTutorialFixedMap() and type(main) == "table" and type(main.map) == "table" then
            if isGlobalMapOpen() then
                local gg = main.map.global.group
                if (type(gg) == "table" or type(gg) == "userdata")
                    and type(gg.xScale) == "number"
                    and type(main.map.global.zoom) == "function" then
                    local gFactor = modKeys.ctrl
                        and (scrollY > 0 and 0.72 or 1.38)
                        or (scrollY > 0 and 0.88 or 1.14)
                    pcall(main.map.global.zoom, main.map.global, { scale = gg.xScale * gFactor })
                    if type(main.map.global.update) == "function" then
                        pcall(main.map.global.update, main.map.global)
                    end
                    return true
                end
            end

            local factor = modKeys.ctrl
                and (scrollY > 0 and 0.72 or 1.38)
                or (scrollY > 0 and 0.88 or 1.14)
            zoomMapByFactor(controlMasterRef, factor)
            return true
        end
    end

    return false
end

ModAPI.onModule("lib.control._control_master", function(control)
    if type(control) ~= "table" then
        return control
    end
    controlMasterRef = control

    if not _G.__pc_qol_mouse_wrapped and type(control.initAll) == "function" then
        _G.__pc_qol_mouse_wrapped = true
        local origInitAll = control.initAll

        control.initAll = function(self, ...)
            controlMasterRef = self or control
            local replacedMouse = false

            local origAdd = Runtime and Runtime.addEventListener
            if type(origAdd) == "function" then
                Runtime.addEventListener = function(rt, eventName, listener, ...)
                    if eventName == "mouse" then
                        replacedMouse = true
                        return origAdd(rt, "mouse", onPcMouseEvent, ...)
                    end
                    return origAdd(rt, eventName, listener, ...)
                end
                local okInit, errInit = pcall(origInitAll, self, ...)
                Runtime.addEventListener = origAdd
                if not okInit then
                    error(errInit)
                end
                if not replacedMouse and not _G.__pc_qol_mouse_attached then
                    _G.__pc_qol_mouse_attached = true
                    origAdd(Runtime, "mouse", onPcMouseEvent)
                end
            else
                origInitAll(self, ...)
            end
        end
        ModAPI.log("pc_qol: hooked lib.control._control_master.initAll for unified PC mouse control")
    end

    if not _G.__pc_qol_back_wrapped and type(control.onBackAction) == "function" then
        _G.__pc_qol_back_wrapped = true
        control.onBackAction = function(self)
            if State.isCustomModWindowOpen() or State.isBackActionRestricted() then
                return
            end
            if type(main) ~= "table" or type(main.interface) ~= "table" then
                return
            end

            if State.isTutorialActive() then
                local hasMenuOrDialog = false
                if type(main.interface.getOpenedInterfaceList) == "function" then
                    local okL, opened = pcall(main.interface.getOpenedInterfaceList, main.interface)
                    if okL and type(opened) == "table" then
                        for i = 1, #opened do
                            local e = opened[i]
                            if type(e) == "table" and e.isOpen then
                                local id = e.id
                                if id == "settings" or id == "main_menu" or id == "confirm" or id == "message"
                                    or id == "language_dialog" or id == "technical_support" or id == "privacy_policy"
                                    or id == "profile_menu" or id == "game_new" then
                                    hasMenuOrDialog = true
                                    break
                                end
                            end
                        end
                    end
                end
                if hasMenuOrDialog and type(main.interface.closeCurrentInterface) == "function" then
                    pcall(main.interface.closeCurrentInterface, main.interface, { isBackAction = true })
                elseif type(main.interface.open) == "function" then
                    pcall(main.interface.open, main.interface, "settings")
                end
                return
            end

            local closed = false
            if type(main.interface.closeCurrentInterface) == "function" then
                local okC, resC = pcall(main.interface.closeCurrentInterface, main.interface, { isBackAction = true })
                closed = (okC and resC == true)
            end
            if not closed and type(main.interface.open) == "function" then
                pcall(main.interface.open, main.interface, "settings")
            end
        end
        ModAPI.log("pc_qol: wrapped lib.control._control_master.onBackAction for ESC menu toggle")
    end

    return control
end)

-- ============================================================================
-- 7. PC Hotkeys, Contextual Actions, Arrow Panning, Zoom & Recenter
-- ============================================================================
local function tryInventoryPageStep(dir)
    if State.isTextInputActive() or State.hasBlockingDialogOpen() then
        return false
    end
    local suffix = (dir < 0) and "_arrow_left" or "_arrow_right"
    if State.isInterfaceOpen("droplist") then
        if State.triggerButtonById("droplist" .. suffix, true) then
            return true
        end
    end
    if State.isInterfaceOpen("inventory") then
        if State.triggerButtonById("inventory" .. suffix, true) then
            return true
        end
    end
    return false
end

ModAPI.onModule("lib.control.control_gpg", function(control)
    if type(control) ~= "table" or type(control.keyDownTable) ~= "table" then
        return control
    end
    controlMasterRef = control

    local kd = control.keyDownTable
    local ku = type(control.keyUpTable) == "table" and control.keyUpTable or nil

    -- Bottom HUD & Character sub-panel hotkeys (matches on-button badges)
    local panelKeys = {
        i   = "inventory",
        tab = "inventory",
        e   = "equipment",
        c   = "camp",
        q   = "quest",
        j   = "quest",
        g   = "droplist",
        b   = "shop",
        p   = "character",
        h   = "disease",
        k   = "perk_list",
        l   = "ally",
        u   = "shop_v2_mail",
    }
    for keyName, catName in pairs(panelKeys) do
        if kd[keyName] == nil then
            kd[keyName] = function()
                if State.isTextInputActive() then
                    return
                end
                if type(control.checkBottomMenuKeyEvent) == "function" and control:checkBottomMenuKeyEvent() then
                    if type(control.onBottomMenuAction) == "function" then
                        control:onBottomMenuAction(catName)
                    end
                end
            end
        end
    end

    -- Chat (T) & Clan (O) bottom HUD buttons
    if kd["t"] == nil then
        kd["t"] = function()
            if State.isInterfaceOpen("chat") then
                if type(main) == "table" and type(main.interface) == "table" and type(main.interface.closeCurrentInterface) == "function" then
                    pcall(main.interface.closeCurrentInterface, main.interface, { isBackAction = true })
                end
                return
            end
            if State.isTextInputActive() then
                return
            end
            if type(control.checkBottomMenuKeyEvent) == "function" and control:checkBottomMenuKeyEvent() then
                State.triggerButtonById("panel_clan_chat", true)
            end
        end
    end

    if kd["o"] == nil then
        kd["o"] = function()
            if State.isTextInputActive() then
                return
            end
            if type(control.checkBottomMenuKeyEvent) == "function" and control:checkBottomMenuKeyEvent() then
                State.triggerButtonById("panel_clan", true)
            end
        end
    end

    -- Map Marker dialog toggle (N)
    if kd["n"] == nil then
        kd["n"] = function()
            if State.isTextInputActive() then
                return
            end
            if State.isInterfaceOpen("dialog_marker") then
                if type(main) == "table" and type(main.interface) == "table" and type(main.interface.closeCurrentInterface) == "function" then
                    pcall(main.interface.closeCurrentInterface, main.interface, { isBackAction = true })
                end
                return
            end
            if isMapInteractive(control) then
                local navUi = type(main) == "table" and type(main.interface) == "table"
                    and type(main.interface.getObj) == "function"
                    and main.interface:getObj("game_navigator") or nil
                local mkBtn = type(navUi) == "table" and type(navUi.navTable) == "table" and navUi.navTable.nav_marker or nil
                if isDisplayObjAlive(mkBtn) and type(mkBtn._action) == "function" then
                    pcall(mkBtn._action, mkBtn)
                elseif type(main) == "table" and type(main.interface) == "table" and type(main.interface.open) == "function" then
                    pcall(main.interface.open, main.interface, "dialog_marker")
                end
            end
        end
    end

    -- Contextual Area / Droplist / Inventory action hotkeys (F / X / V / Z)
    if kd["f"] == nil then
        kd["f"] = function()
            if State.isTextInputActive() or State.hasBlockingDialogOpen() then
                return
            end
            if State.isInterfaceOpen("area") then
                if not State.triggerButtonById("area_search_location", true) then
                    if not State.triggerButtonById("area_base_open", true) then
                        State.triggerButtonById("area_story_start", true)
                    end
                end
            end
        end
    end

    if kd["x"] == nil then
        kd["x"] = function()
            if State.isTextInputActive() or State.hasBlockingDialogOpen() then
                return
            end
            if State.isInterfaceOpen("droplist") then
                State.triggerButtonById("droplist_pickup_all", true)
            end
        end
    end

    if kd["v"] == nil then
        kd["v"] = function()
            if State.isTextInputActive() or State.hasBlockingDialogOpen() then
                return
            end
            if State.isInterfaceOpen("droplist") then
                State.triggerButtonById("droplist_search_all", true)
            end
        end
    end

    if kd["z"] == nil then
        kd["z"] = function()
            if State.isTextInputActive() or State.hasBlockingDialogOpen() then
                return
            end
            if State.isInterfaceOpen("droplist") then
                State.triggerButtonById("droplist_sorting", true)
            elseif State.isInterfaceOpen("inventory") then
                State.triggerButtonById("inventory_sorting", true)
            end
        end
    end

    -- Wrap A / D so they also flip Inventory/Droplist pages when those panels are open
    if type(kd["a"]) == "function" and not kd.__pc_qol_a_wrapped then
        local origA = kd["a"]
        kd["a"] = function(...)
            if not isMapInteractive(control) and not isGlobalMapOpen() then
                if tryInventoryPageStep(-1) then
                    return
                end
            end
            return origA(...)
        end
        kd.__pc_qol_a_wrapped = true
    end

    if type(kd["d"]) == "function" and not kd.__pc_qol_d_wrapped then
        local origD = kd["d"]
        kd["d"] = function(...)
            if not isMapInteractive(control) and not isGlobalMapOpen() then
                if tryInventoryPageStep(1) then
                    return
                end
            end
            return origD(...)
        end
        kd.__pc_qol_d_wrapped = true
    end

    -- Arrow-key map panning (and Inventory/Droplist page flipping via Left/Right) mirroring W/A/S/D
    local arrowPairs = {
        { "up", "w" },
        { "left", "a" },
        { "down", "s" },
        { "right", "d" },
    }
    for _, pair in ipairs(arrowPairs) do
        local arrow, wasd = pair[1], pair[2]
        if kd[arrow] == nil and type(kd[wasd]) == "function" then
            kd[arrow] = kd[wasd]
        end
        if ku and ku[arrow] == nil and type(ku[wasd]) == "function" then
            ku[arrow] = ku[wasd]
        end
    end

    -- Enter / Numpad Enter confirms active dialogs (OK/Craft/Sleep/Drop) before cutscene skip
    if type(kd["enter"]) == "function" and not kd.__pc_qol_enter_wrapped then
        local origEnter = kd["enter"]
        kd["enter"] = function(...)
            if State.tryTriggerModalConfirm() then
                return
            end
            return origEnter(...)
        end
        kd.__pc_qol_enter_wrapped = true
    elseif kd["enter"] == nil then
        kd["enter"] = function()
            State.tryTriggerModalConfirm()
        end
    end
    if kd["numPadEnter"] == nil and type(kd["enter"]) == "function" then
        kd["numPadEnter"] = kd["enter"]
    end

    -- Keyboard zoom (+/-)
    local zoomInFn = function()
        zoomMapByFactor(control, 1.18)
    end
    local zoomOutFn = function()
        zoomMapByFactor(control, 0.84)
    end
    if kd["="] == nil then kd["="] = zoomInFn end
    if kd["+"] == nil then kd["+"] = zoomInFn end
    if kd["numPadAdd"] == nil then kd["numPadAdd"] = zoomInFn end
    if kd["-"] == nil then kd["-"] = zoomOutFn end
    if kd["numPadSubtract"] == nil then kd["numPadSubtract"] = zoomOutFn end

    -- Home recenter
    if kd["home"] == nil then
        kd["home"] = function()
            if isMapInteractive(control) then
                recenterOnPlayer()
            end
        end
    end

    -- Idle Space recenter (keeps vanilla stop-move / target-player / cutscene-skip behavior intact)
    if type(kd["space"]) == "function" and not kd.__pc_qol_space_wrapped then
        local origSpace = kd["space"]
        kd["space"] = function(...)
            if isMapInteractive(control) and not isCutsceneOrDreamOpen() and not isPlayerMovingOrHasTarget() then
                if recenterOnPlayer() then
                    return
                end
            end
            return origSpace(...)
        end
        kd.__pc_qol_space_wrapped = true
    end

    ModAPI.log("pc_qol: installed PC hotkeys, contextual modal actions, arrow panning, keyboard zoom, and Home/idle-Space recenter")
    return control
end)

-- Lightweight diagnostic API (no F9 popup)
_G.__pcQolApi = {
    version = "1.1.0",
    getBadgeCount = function()
        return Badges.count
    end,
    hasBadge = function(btn)
        return isDisplayObjAlive(btn) and isDisplayObjAlive(btn.__pcQolBadgeGroup)
    end,
    getBadgeLabel = function(btn)
        if type(btn) == "table" or type(btn) == "userdata" then
            return btn.__pcQolBadgeLabel
        end
        return nil
    end,
    isInMemoryGameLoaded = State.isInMemoryGameLoaded,
    closePauseSettingsMenu = State.closePauseSettingsMenu,
}

ModAPI.addKeybind("f11", toggleFullscreen)

ModAPI.log("pc_qol: initialized v1.1.0 on platform `" .. tostring(platform) .. "`")
