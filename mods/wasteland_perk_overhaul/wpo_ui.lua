-- wpo_ui.lua: Survivor Specializations / Radial Field Atlas (Solar2D Lua 5.1)
-- v1.2.1: HiDPI text, bounded atlas zoom and progressive caption detail.
-- v1.2.2: persistent atlas patched per tap, reused chrome, prerequisite route highlight.
-- Intercepts vanilla "perk_selection" & "perk_list" windows cleanly.
-- Responsive across 16:9 desktop, 20:9 notched mobile, and 4:3 tablets.
-- Strictly <= 120 locals per function; single module-scope wheel/key/resize listeners.

local UI = {}

local floor = math.floor
local max = math.max
local min = math.min
local abs = math.abs
local sformat = string.format
local perkEmblem

local MOD_REF = nil
local Data = nil
local Logic = nil

local INK = { 0.11, 0.08, 0.04 }
local CREAM = { 1.0, 0.92, 0.74 }
local MUTE = { 0.36, 0.27, 0.17 }
local GOOD = { 0.15, 0.44, 0.08 }
local BAD = { 0.60, 0.10, 0.06 }

-- Four point-up workshop dies, never round vanillas.

local S = {
    isOpen = false,
    rootGroup = nil,
    activeTree = "all",
    selectedId = nil,
    inspectorOpen = false,
    camera = nil,
    filterMode = "all", -- "all" | "ready" | "owned"
    statusMsg = "",
    statusBad = false,
    confirmUninstall = false,
    confirmFullRespec = false,
    confirmDialog = nil,
    saveLoadoutMode = false,
    viewportOverride = nil,
    scrollOffsets = {},
    verticalScrollControls = {},
    inspScrollCtrl = nil,
    treeScrollCtrl = nil,
    zoomLabel = nil,
    snapshot = nil,
    states = nil,
    readyCount = 0,
    hoverId = nil,
    hoverRing = nil,
    hoverTip = nil,
    pointerX = nil,
    pointerY = nil,
    lastNodeTap = nil,
    lastMapTap = nil,
    inertia = nil,
    m = nil,
}

local function clampNum(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function loadVanillaFont(ttfFile, fallback)
    if native and type(native.newFont) == "function" then
        local ok, f = pcall(native.newFont, ttfFile)
        if ok and f then return f end
    end
    return fallback
end

local FONT_TITLE_EN = loadVanillaFont("russo_one.ttf", native and native.systemFontBold or nil)
local FONT_MONO = loadVanillaFont("freemono_bold.ttf", native and native.systemFontBold or nil)
local FONT_BODY = loadVanillaFont("freemono.ttf", native and native.systemFont or nil)

local function fontTitle()
    if Logic and Logic.isVietnamese() then
        return FONT_MONO
    end
    return FONT_TITLE_EN
end

local function tr(enStr, viStr)
    return Logic and Logic.tr(enStr, viStr) or enStr
end

-- Native sound feedback: main.sound:run({ id = soundId }). Fixtures and
-- headless runtimes without main.sound are a silent no-op.
local function playSound(soundId)
    if not soundId then return end
    local m = type(_G.main) == "table" and _G.main or nil
    local snd = m and m.sound
    if snd and type(snd.run) == "function" then
        pcall(snd.run, snd, { id = soundId })
    end
end

local function nowSeconds()
    if type(system) == "table" and type(system.getTimer) == "function" then
        local ok, t = pcall(system.getTimer)
        if ok and tonumber(t) then return tonumber(t) / 1000 end
    end
    return os.clock()
end

local function fetchSnapshot()
    if Logic and type(Logic.getSnapshot) == "function" then
        local snap = Logic.getSnapshot()
        if type(snap) == "table" and type(snap.stats) == "table" then return snap end
    end
    return { stats = Logic.getHeroStats(), ranks = nil, ctx = nil }
end

local function nodeDisplayFor(id, snap)
    if snap and snap.ctx and Logic and type(Logic.getNodeDisplayFromSnapshot) == "function" then
        local disp = Logic.getNodeDisplayFromSnapshot(id, snap)
        if disp then return disp end
    end
    return Logic.getNodeDisplay(id)
end

-- Android reports display pixels portrait-relative. Map the two short axes
-- to convert density-independent control sizes to Solar2D content units.
local function mobileScale(w,h)
    if not system or type(system.getInfo)~="function" then return false,1 end
    local ok,platform=pcall(system.getInfo,"platform")
    if not ok or tostring(platform):lower()~="android" then return false,1 end
    local got,dpi=pcall(system.getInfo,"androidDisplayApproximateDpi")
    local px=min(tonumber(display.pixelWidth) or 0,tonumber(display.pixelHeight) or 0)
    dpi=tonumber(dpi)
    if got and dpi and dpi>0 and px>0 then return true,(dpi/160)*min(w,h)/px end
    return true,min(w,h)/400
end

function UI.getScreenMetrics()
    local rw=max(1,tonumber(display.actualContentWidth) or tonumber(display.contentWidth) or 1280)
    local rh=max(1,tonumber(display.actualContentHeight) or tonumber(display.contentHeight) or 720)
    local w,h=rw,rh
    local x,y=tonumber(display.screenOriginX) or 0,tonumber(display.screenOriginY) or 0
    local top,left,bottom,right=0,0,0,0
    if type(display.getSafeAreaInsets)=="function" then
        local ok,t,l,b,r=pcall(display.getSafeAreaInsets)
        if ok then top,left,bottom,right=tonumber(t) or 0,tonumber(l) or 0,tonumber(b) or 0,tonumber(r) or 0 end
    end
    local sx,sy,sw,sh=tonumber(display.safeScreenOriginX),tonumber(display.safeScreenOriginY),
        tonumber(display.safeActualContentWidth),tonumber(display.safeActualContentHeight)
    if sx and sy and sw and sh and sw>0 and sh>0 then
        left,top,right,bottom=sx-x,sy-y,x+w-(sx+sw),y+h-(sy+sh)
    end
    local mobile,d=mobileScale(rw,rh)
    local sim=S.viewportOverride
    if sim then
        w,h=min(rw,max(1,tonumber(sim.sw) or rw)),min(rh,max(1,tonumber(sim.sh) or rh))
        x,y=x+(rw-w)*.5,y+(rh-h)*.5
        local t=sim.notch
        if type(t)=="table" then
            top,left,bottom,right=tonumber(t.top) or 0,tonumber(t.left) or 0,tonumber(t.bottom) or 0,tonumber(t.right) or 0
            mobile=t.mobile~=false
            d=tonumber(t.dpScale) or 1
        else
            left,right,top,bottom=tonumber(t) or 0,tonumber(t) or 0,0,0
        end
    end
    left=clampNum(left,0,w-1);right=clampNum(right,0,w-left-1)
    top=clampNum(top,0,h-1);bottom=clampNum(bottom,0,h-top-1)
    local sw,sh=w-left-right,h-top-bottom
    local u=clampNum(min(sw,sh)/1080,.48,1.25)
    -- Solar2D reports content units per physical pixel. Query the texture
    -- budget once per layout, never per glyph or during a camera move.
    local function pixelRatio(scale)
        local n = tonumber(scale)
        if n and n > 0 and n < math.huge then return 1 / n end
        return 1
    end
    local px, py = pixelRatio(display.contentScaleX), pixelRatio(display.contentScaleY)
    local texture = 2048
    if system and type(system.getInfo) == "function" then
        local ok, limit = pcall(system.getInfo, "maxTextureSize")
        limit = tonumber(limit)
        if ok and limit and limit > 0 and limit < math.huge then texture = limit end
    end
    local uiOversample = 1.25
    if mobile then
        -- A 1:1 content viewport at 560 dpi can itself be 3.5 units/dp.
        uiOversample = max(min(d, 3.5), clampNum(d * 1.25, 1.25, 2.75))
    end
    return {SW=w,SH=h,viewLeft=x,viewTop=y,safeLeft=x+left,safeRight=x+w-right,
        safeTop=y+top,safeBottom=y+h-bottom,safeW=sw,safeH=sh,
        safeCx=x+left+sw*.5,safeCy=y+top+sh*.5,U=u,aspect=sw/sh,
        isShort=sh<460,isCompact=sw<1040*u or sw/sh<1.38 or sh<460,
        pixelX=px,pixelY=py,maxTextureSize=texture,uiOversample=uiOversample,
        textLimit=max(1,min(1536,floor(texture/max(1,px,py)))),
        mobile=mobile,dp=max(.01,d)}
end

local function newVanillaImage(parent, relPath, cx, cy, iw, ih)
    if type(display) ~= "table" or type(display.newImageRect) ~= "function" then return nil end
    local im = nil
    local h = ih or iw
    if system and system.ResourceDirectory then
        local ok, obj = pcall(display.newImageRect, parent, relPath, system.ResourceDirectory, iw, h)
        if ok and obj then im = obj end
    end
    if not im then
        local ok2, obj2 = pcall(display.newImageRect, parent, relPath, iw, h)
        if ok2 and obj2 then im = obj2 end
    end
    if im then im.x, im.y = cx, cy end
    return im
end

local function fitSize(str,size,maxW,factor)
    local t=tostring(str)
    local _,extra=t:gsub("[\128-\191]","")
    local need=(#t-extra)*size*(factor or .56)
    if need>maxW and maxW>8 then return max(7.5,size*maxW/need) end
    return size
end

-- TextObject dimensions describe its unscaled texture. Layout and scrolling
-- need the size in the immediate parent, before the HUD or world transform.
local function textLocalW(o)
    return o and (o.width * abs(o.xScale or 1)) or 0
end

local function textLocalH(o, fallback)
    return o and (o.height * abs(o.yScale or 1)) or fallback
end

local function fitTextWidth(o, maxW)
    local cw = textLocalW(o)
    if cw > maxW and cw > 0 then o.xScale = (o.xScale or 1) * (maxW / cw) end
end

local function snapText(parent, x, y, m)
    if not (m.pixelX and parent and parent.localToContent and parent.contentToLocal) then return x, y end
    local sx, sy = parent:localToContent(x, y)
    local ox, oy = display.screenOriginX or 0, display.screenOriginY or 0
    return parent:contentToLocal(ox + floor((sx - ox) * m.pixelX + .5) / m.pixelX,
                                 oy + floor((sy - oy) * m.pixelY + .5) / m.pixelY)
end

local function addText(parent, str, x, y, size, opts)
    opts = opts or {}
    local m = S.m or UI.getScreenMetrics()
    local limit = m.textLimit or 1536
    local width = opts.width and min(opts.width, limit)
    local fontLimit = min(96, limit)
    size = min(size, fontLimit)
    local oversample = tonumber(opts.oversample)
    if oversample then
        oversample = clampNum(oversample, 1, 3)
    else
        oversample = m.uiOversample or 1.25
    end
    oversample = min(oversample, fontLimit / size)
    if width and width > 0 then oversample = min(oversample, limit / width) end
    if not (oversample > 1.01) then oversample = 1 end
    if not opts.world then x, y = snapText(parent, x, y, m) end
    local o = {
        parent = parent,
        text = tostring(str or ""),
        x = x,
        y = y,
        font = opts.font or FONT_BODY,
        fontSize = size * oversample,
    }
    if width then
        o.width = width * oversample
        o.align = opts.align or "left"
    end
    local t = display.newText(o)
    if not t then return nil end
    t._wpoBaseScale = 1 / oversample
    t.xScale, t.yScale = t._wpoBaseScale, t._wpoBaseScale
    t.anchorX = opts.ax or 0
    t.anchorY = opts.ay or 0
    local c = opts.color or INK
    t:setFillColor(c[1], c[2], c[3], c[4] or 1)
    return t
end

local function addTextC(parent, str, cx, cy, size, opts)
    opts = opts or {}
    opts.ax, opts.ay = 0.5, 0.5
    return addText(parent, str, cx, cy, size, opts)
end

local function getBtnTint(style)
    if style == "red" then return {0.74,0.38,0.29,1} end
    if style == "off" then return {.86,.83,.77,1} end
    if style == "confirm" then return {0.745098,0.749020,0.341176,1} end
    return {1,1,1,1}
end

-- In native Solar2D each focused display object has ONE contact slot.
-- With multitouch the documented release is setFocus(theObject,nil). The
-- no-ID mouse/single-touch path uses global focus and releases with setFocus(nil).
local inputOwners, singleID = {}, {}
local function own(target, id)
    if inputOwners[target] then return false end
    inputOwners[target] = id or singleID
    local st = display.getCurrentStage()
    if st and st.setFocus then
        if id ~= nil then st:setFocus(target,id) else st:setFocus(target) end
    end
    return true
end
local function isOwner(target,id)
    return inputOwners[target] == (id or singleID)
end
local function drop(target)
    local id = inputOwners[target]
    if id == nil then return end
    inputOwners[target] = nil
    local st = display.getCurrentStage()
    if st and st.setFocus then
        if id == singleID then st:setFocus(nil) else st:setFocus(target,nil) end
    end
end
local function releaseControls()
    for target in pairs(inputOwners) do drop(target) end
end
local function insideFace(face,x,y,w,h,slop)
    if x==nil or y==nil then return false end
    local lx,ly=face:contentToLocal(x,y)
    return math.abs(lx)<=w*.5+(slop or 0) and math.abs(ly)<=h*.5+(slop or 0)
end

local function addVanillaButton(parent, bx, by, bw, bh, lbl, style, fn, fsize, scrollCtrl, uScale, snd)
    local U = uScale or 1.0
    local baseTint = getBtnTint(style)
    local sprPath = "image/interface/buttons/button1.png"
    if style == "green" then sprPath = "image/interface/buttons/button1_green.png" end
    if style == "off" then sprPath = "image/interface/buttons/button1_grey.png" end
    if style == "confirm" then sprPath = "image/interface/buttons/button_gray2.png" end
    local btnImg = newVanillaImage(parent, sprPath, bx, by, bw, bh)
    if not btnImg then
        btnImg = display.newRect(parent, bx, by, bw, bh)
        if style=="green" then baseTint={.67,.70,.41,1} end
        if style=="off" then baseTint={.61,.60,.56,1} end
        if style=="confirm" then baseTint={.745,.749,.341,1} end
        if style~="off" and style~="green" and style~="red" and style~="confirm" then baseTint={.86,.75,.57,1} end
    end
    if btnImg then
        btnImg:setFillColor(baseTint[1], baseTint[2], baseTint[3], baseTint[4])
    end

    local inkCol = (style == "red") and CREAM or ((style == "confirm") and { 0, 0, 0 } or INK)
    local adjSize = fitSize(lbl, fsize or clampNum(12 * U, 9, 15), bw - 12 * U, 0.57)
    local lab=addTextC(parent, lbl, bx, by, adjSize, { font = fontTitle(), color = inkCol })
    fitTextWidth(lab, bw - 10 * U)

    local hitObj = btnImg
    if hitObj and type(hitObj.addEventListener) == "function" and type(fn) == "function" then
        local dragThresh = 9 * U * ((S.m and S.m.mobile and S.m.dp) or 1)
        local pressing, hovered = false, false
        local pressR, pressG, pressB = 0.78, 0.76, 0.70
        local overR, overG, overB = 0.90, 0.90, 0.90
        if style == "confirm" then
            pressR, pressG, pressB = 0.75, 0.75, 0.75
            overR, overG, overB = 0.75, 0.75, 0.75
        end
        local function tintNow(r, g, b)
            btnImg:setFillColor(baseTint[1] * r, baseTint[2] * g, baseTint[3] * b, 1)
        end
        local function restoreTint()
            if hovered then
                tintNow(overR, overG, overB)
            else
                btnImg:setFillColor(baseTint[1], baseTint[2], baseTint[3], baseTint[4])
            end
        end
        hitObj:addEventListener("mouseover", function()
            hovered = true
            if not pressing then tintNow(overR, overG, overB) end
            return false
        end)
        hitObj:addEventListener("mouseout", function()
            hovered = false
            if not pressing then restoreTint() end
            return false
        end)
        hitObj:addEventListener("touch", function(ev)
            local phase = ev.phase
            if phase == "began" then
                if not own(hitObj,ev.id) then return true end
                pressing = true
                tintNow(pressR, pressG, pressB)
                return true
            end
            if pressing and isOwner(hitObj,ev.id) then
                if phase == "moved" then
                    local moveDelta = (scrollCtrl and scrollCtrl.axis == "x")
                        and abs((ev.x or 0) - (ev.xStart or ev.x or 0))
                        or abs((ev.y or 0) - (ev.yStart or ev.y or 0))
                    if scrollCtrl and moveDelta > dragThresh then
                        pressing = false
                        restoreTint()
                        drop(hitObj)
                        if type(scrollCtrl.handOffTouch) == "function" then
                            scrollCtrl.handOffTouch(ev)
                        end
                        return true
                    end
                end
                if phase == "ended" or phase == "cancelled" then
                    pressing = false
                    restoreTint()
                    drop(hitObj)
                    if phase == "ended" then
                        if insideFace(hitObj,ev.x,ev.y,bw,bh,0) then
                            fn()
                            if snd ~= false then playSound(snd or "button_click") end
                            if S.isOpen and not hitObj._wpoOwnRender then UI.render() end
                        end
                    end
                    return true
                end
            end
            return true
        end)
    end
    return btnImg
end

local function createVerticalScroller(parent, cx, cy, cw, ch, contentH, scrollKey, U)
    local cont
    if type(display.newContainer) == "function" then
        local okC, c = pcall(display.newContainer, parent, cw, ch)
        if okC and c then cont = c end
    end
    if not cont then
        cont = display.newGroup()
        parent:insert(cont)
    end
    cont.x, cont.y = cx, cy

    local inner = display.newGroup()
    cont:insert(inner)

    local maxScroll = max(0, contentH - ch)
    local curScroll = clampNum(tonumber(S.scrollOffsets[scrollKey]) or 0, 0, maxScroll)
    inner.y = -ch * 0.5 - curScroll

    local sbW = max(5, floor(6 * U))
    local sbX = cw * 0.5 - sbW * 0.5 - 3 * U
    local trackH = max(24, ch - 12 * U)
    local trackBg = display.newRect(cont, sbX, 0, sbW, trackH)
    trackBg:setFillColor(0.20, 0.14, 0.08, 0.42)
    local thumbH = (maxScroll > 0) and max(22 * U, trackH * (ch / max(ch, contentH))) or trackH
    local thumbRect = display.newRect(cont, sbX, 0, sbW, thumbH)
    thumbRect:setFillColor(0.76, 0.56, 0.22, 0.92)
    local barHit = display.newRect(cont, sbX, 0, max(18 * U, sbW * 3), trackH)
    barHit:setFillColor(1, 1, 1, 0.005)
    barHit.isHitTestable = true

    local function updateThumb()
        if maxScroll <= 0 then
            trackBg.isVisible = false
            thumbRect.isVisible = false
            barHit.isVisible,barHit.isHitTestable = false,false
            return
        end
        trackBg.isVisible = true
        thumbRect.isVisible = true
        barHit.isVisible,barHit.isHitTestable = true,true
        local ratio = curScroll / maxScroll
        local travel = max(1, trackH - thumbH)
        thumbRect.y = -trackH * 0.5 + thumbH * 0.5 + ratio * travel
    end

    local function setScroll(ny)
        curScroll = clampNum(ny, 0, maxScroll)
        S.scrollOffsets[scrollKey] = curScroll
        inner.y = -ch * 0.5 - curScroll
        updateThumb()
    end

    local function scrollBy(delta)
        setScroll(curScroll + delta)
    end

    -- Background swipe catcher inside container
    local bgCatch = display.newRect(cont, 0, 0, cw - 14 * U, ch)
    bgCatch:setFillColor(1, 1, 1, 0.005)
    bgCatch.isHitTestable = true
    bgCatch:toBack()

    local dragging = false
    local startScroll = 0
    local startY = 0
    local function handleSwipe(ev)
        if maxScroll <= 0 then return true end
        if ev.phase == "began" then
            if not own(bgCatch,ev.id) then return true end
            dragging = true
            startScroll = curScroll
            local _,ly=cont:contentToLocal(ev.x,ev.y)
            startY = ly
        else
            if not isOwner(bgCatch,ev.id) then return true end
            if dragging and ev.phase == "moved" then
                local _,ly=cont:contentToLocal(ev.x,ev.y)
                setScroll(startScroll - (ly-startY))
            end
            if dragging and (ev.phase == "ended" or ev.phase == "cancelled") then
                dragging = false
                drop(bgCatch)
            end
        end
        return true
    end
    bgCatch:addEventListener("touch", handleSwipe)

    local sbDrag = false
    barHit:addEventListener("touch", function(ev)
        if maxScroll <= 0 then return true end
        if ev.phase == "began" then
            if not own(barHit,ev.id) then return true end
            sbDrag = true
        else
            if not isOwner(barHit,ev.id) then return true end
            if sbDrag and ev.phase == "moved" then
                local bnd = trackBg.contentBounds
                if type(bnd) == "table" and ev.y then
                    local frac = clampNum((ev.y - bnd.yMin) / max(1, bnd.yMax - bnd.yMin), 0, 1)
                    setScroll(frac * maxScroll)
                end
            end
            if sbDrag and (ev.phase == "ended" or ev.phase == "cancelled") then
                sbDrag = false
                drop(barHit)
            end
        end
        return true
    end)

    updateThumb()
    local ctrl = {
        axis = "y",
        container = cont,
        inner = inner,
        maxScroll = maxScroll,
        scrollBy = scrollBy,
        setScroll = setScroll,
        bringBarsToFront = function()
            trackBg:toFront()
            thumbRect:toFront()
            barHit:toFront()
        end,
        handOffTouch = function(ev)
            if not own(bgCatch,ev.id) then return end
            local _,first=cont:contentToLocal(ev.xStart or ev.x,ev.yStart or ev.y)
            local _,ly=cont:contentToLocal(ev.x,ev.y)
            startScroll,startY,dragging=curScroll,first,true
            setScroll(startScroll-(ly-first))
        end,
    }
    function ctrl.setContentHeight(actual)
        maxScroll=max(0,actual-ch)
        thumbH= maxScroll>0 and max(22*U,trackH*(ch/max(ch,actual))) or trackH
        thumbRect.height=thumbH
        ctrl.maxScroll=maxScroll
        setScroll(curScroll)
    end
    S.verticalScrollControls[#S.verticalScrollControls + 1] = ctrl
    return ctrl
end


local PALE = { 0.96, 0.89, 0.73 }
local GOLD = { 1.0, 0.83, 0.48, 1 }
local READY = { 0.72, 0.96, 0.45, 0.90 }
local RIM = {0.21,0.15,0.09}
local PARCH = {0.93,0.84,0.67}
local COPPER = {0.71,0.52,0.28}
local LANE_ACCENTS = {
    {0.55,0.16,0.13}, {0.31,0.39,0.16}, {0.16,0.39,0.28}, {0.56,0.34,0.12},
}

local SHORT_TREE = {
    firearms = { "FIREARMS", "HỎA LỰC" }, tactics = { "TACTICS", "CHIẾN THUẬT" },
    survival = { "SURVIVAL", "SINH TỒN" }, industry = { "INDUSTRY", "CÔNG NGHIỆP" },
}

local function rgba(obj, col, stroke)
    if stroke then
        obj:setStrokeColor(col[1], col[2], col[3], col[4] or 1)
    else
        obj:setFillColor(col[1], col[2], col[3], col[4] or 1)
    end
end

local function plate(root, x, y, w, h, radius, fill, outline)
    local r = display.newRoundedRect(root, x, y, w, h, radius)
    rgba(r, fill)
    if outline then
        r.strokeWidth = 1
        rgba(r, outline, true)
    end
    return r
end

local function layoutButton(root, x, y, w, h, label, selected, onPress, color, snd)
    -- Tabs are native paper faces, not purchase buttons. Keep each original
    -- display object as the focus owner and retain its complete touch bounds.
    local path = "image/interface/buttons/button5wide_over.png"
    if selected then path = "image/interface/buttons/button1_green.png" end
    local square = w < h * 1.30
    if square then path = "image/interface/buttons/button2.png" end
    local close = label=="X"
    if close then path="image/interface/buttons/shop_button2.png" end
    local body = newVanillaImage(root,path,x,y,w,h)
    local actual = body ~= nil
    if not body then body=plate(root,x,y,w,h,2,selected and {.85,.75,.54} or {.55,.46,.33},RIM) end
    -- The game's transparent X has a small glyph on a full-size button:
    -- never replace the focus element with a smaller image or hit rectangle.
    local lab = nil
    if close and actual then
        body.isHitTestable=true
    else
        local ink=INK
        local pad=math.min(14,math.max(6,w*.18))
        local available=math.max(7,w-2*pad)
        local size=fitSize(label,clampNum(h*.41,9,19),available,.63)
        lab=addTextC(root,label,x,y,size,{color=ink,font=fontTitle()})
        fitTextWidth(lab, available)
    end

    local pressing, hovered = false, false
    body:addEventListener("mouseover", function()
        hovered = true
        if not pressing then body.alpha = 0.90 end
        return false
    end)
    body:addEventListener("mouseout", function()
        hovered = false
        if not pressing then body.alpha = 1 end
        return false
    end)
    body:addEventListener("touch", function(ev)
        if ev.phase == "began" then
            if not own(body,ev.id) then return true end
            pressing = true
            body.alpha = 0.76
            return true
        end
        if not pressing or not isOwner(body,ev.id) then return true end
        if ev.phase == "ended" or ev.phase == "cancelled" then
            pressing = false
            drop(body)
            body.alpha = hovered and 0.90 or 1
            if ev.phase=="ended" and insideFace(body,ev.x,ev.y,w,h,0) then
                S.buttonEnd={x=ev.x,y=ev.y}
                onPress()
                if snd ~= false then playSound(snd or "button_click") end
                S.buttonEnd=nil
            end
        end
        return true
    end)
    return body, lab
end

local getNodeSize
do
    -- Static: hover hit-testing calls this 126 times per mouse move.
    local sizes = {[0]=112, [1]=64*.94, [2]=64, [3]=64*1.12, [4]=64*1.28}
    getNodeSize = function(p) return sizes[p.tier] or 60 end
end

local function newWorldLayer(parent)
    local g = display.newGroup()
    parent:insert(g)
    return g
end

local function strokeLine(group, color, width, points)
    local ln = display.newLine(group, points[1], points[2], points[3], points[4])
    if not ln then return end
    for j = 5, #points, 2 do ln:append(points[j], points[j + 1]) end
    ln.strokeWidth = width
    rgba(ln, color, true)
end

-- Fine cartographer's atlas backdrop, sector washes, and fold lines stay in map coordinates.
local function drawMapBackdrop(g, states, worldOversample)
    local gr = Data.GRAPH
    local halfW = max(abs(gr.minX), abs(gr.maxX)) + 160
    local halfH = max(abs(gr.minY), abs(gr.maxY)) + 140
    local atlas = perkEmblem(g, "image/interface/perk/wpo_map_backdrop.jpg", 0, 0, halfW * 2, halfH * 2)
    if atlas then atlas.alpha = 0.88 end
    -- Lane washes are retinted in place by Atlas.patch as perks are learned.
    local washes = {}
    for i = 1, #gr.lanes do
        local l = gr.lanes[i]
        local wash = display.newRect(g, l.signX * halfW * 0.5, l.signY * halfH * 0.5, halfW, halfH)
        if wash then
            local c = LANE_ACCENTS[l.index]
            wash:setFillColor(c[1], c[2], c[3], 0.02)
            washes[i] = wash
        end
    end
    for x=math.floor(gr.minX/100)*100,gr.maxX,100 do
        strokeLine(g,{0.24,0.16,0.08,x==0 and 0.36 or 0.11},x==0 and 1.8 or 0.9,{x,gr.minY,x,gr.maxY})
    end
    for y=math.floor(gr.minY/100)*100,gr.maxY,100 do
        strokeLine(g,{0.24,0.16,0.08,y==0 and 0.36 or 0.11},y==0 and 1.8 or 0.9,{gr.minX,y,gr.maxX,y})
    end
    -- Hand inked compass rose + concentric tier distance rings around SURVIVOR CORE.
    for _,rr in ipairs({83,98,250,430,610,790}) do
        local ring=display.newCircle(g,0,0,rr)
        ring:setFillColor(0,0,0,0);ring.strokeWidth=(rr<120) and 1.5 or 1.0
        ring:setStrokeColor(.35,.23,.12,(rr<120) and .23 or .12)
    end
    for k=0,15 do
        local a=k*math.pi/8
        local dx,dy=math.cos(a),math.sin(a)
        local extent=k%4==0 and 118 or (k%2==0 and 106 or 99)
        strokeLine(g,{.31,.20,.10,.31},k%4==0 and 1.8 or 1.1,{dx*80,dy*80,dx*extent,dy*extent})
    end
    for i=1, #gr.lanes do
        local l=gr.lanes[i]
        local c=LANE_ACCENTS[l.index]
        local x=l.signX*(math.abs(l.maxX-l.minX)*0.50+70)
        local y=l.signY*20
        local name=SHORT_TREE[l.id]
        local txt=sformat("%02d   /   %s",i,tr(name[1],name[2]))
        local group=newWorldLayer(g)
        group.x,group.y=x,y
        local icons={"target","fight","healing","lab"}
        local t=addTextC(group,txt,13,0,20,{font=fontTitle(),color=CREAM,world=true,oversample=worldOversample})
        local width=(t and textLocalW(t) or 142)+63
        local back=plate(group,0,0,width,30,3,{.25,.16,.09,.96},{.50,.36,.20,.85})
        back:toBack()
        local banner=newVanillaImage(group,"image/interface/bg/name_bg.png",0,0,width,31)
        if banner then banner:setFillColor(.44,.32,.20,.92);t:toFront() end
        local icon=newVanillaImage(group,"image/interface/icon/icon_"..icons[i]..".png",-width*.5+18,0,21,21)
        if icon then rgba(icon,GOLD) end
        local stripe=display.newRect(group,0,14,width-7,2)
        rgba(stripe,c)
    end
    return washes
end

-- Choose a short chamfered orthogonal path. Use a second corridor when a
-- straight elbow would hide behind an unrelated perk. Cache only geometry.
local function tubePath(x0,y0,x1,y1,bx)
    local dy, d1, d2 = y1-y0, bx>=x0 and 1 or -1, x1>=bx and 1 or -1
    local sy=dy>=0 and 1 or -1
    local k=min(20,abs(dy)*0.47,abs(bx-x0)*0.50,abs(x1-bx)*0.50)
    if abs(dy)<1 then return {x0,y0,x1,y1} end
    return {x0,y0,bx-k*d1,y0,bx,y0+sy*k,bx,y1-sy*k,bx+k*d2,y1,x1,y1}
end
-- 100-unit buckets of node indices with each node's clearance radius
-- precomputed. Candidates are visited in their original index order, so
-- scores (and the chosen routes) are bit-identical to the full scan.
local routeGrid=nil
local routeNear={}
local function routeIndex()
    local gr=Data.GRAPH
    local cells,nodes={},{}
    for i=1,#Data.NODES do
        local p=gr.byId[Data.NODES[i].id]
        nodes[i]={id=p.id,x=p.x,y=p.y,r=getNodeSize(p)*0.48+5}
        local key=(floor(p.x/100)+1000)*4096+floor(p.y/100)+1000
        local cell=cells[key]
        if not cell then cell={};cells[key]=cell end
        cell[#cell+1]=i
    end
    routeGrid={cells=cells,nodes=nodes}
    return routeGrid
end
local function routeScore(path,edge)
    local score=0
    local grid=routeGrid or routeIndex()
    local cells,nodes,near=grid.cells,grid.nodes,routeNear
    for j=1,#path-2,2 do
        local x,y=path[j],path[j+1]
        local dx,dy=path[j+2]-x,path[j+3]-y
        local d2=dx*dx+dy*dy
        if d2>0 then
            score=score+math.sqrt(d2)*0.02
            local xlo,xhi=min(x,path[j+2])-48,max(x,path[j+2])+48
            local ylo,yhi=min(y,path[j+3])-48,max(y,path[j+3])+48
            local count=0
            for cx=floor(xlo/100),floor(xhi/100) do
                local base=(cx+1000)*4096+1000
                for cy=floor(ylo/100),floor(yhi/100) do
                    local cell=cells[base+cy]
                    if cell then
                        for k=1,#cell do count=count+1;near[count]=cell[k] end
                    end
                end
            end
            for k=#near,count+1,-1 do near[k]=nil end
            if count>1 then table.sort(near) end
            for c=1,count do
                local p=nodes[near[c]]
                if p.id~=edge.from and p.id~=edge.to and p.x>=xlo and p.x<=xhi and p.y>=ylo and p.y<=yhi then
                    local t=clampNum(((p.x-x)*dx+(p.y-y)*dy)/d2,0,1)
                    local ex,ey=x+t*dx-p.x,y+t*dy-p.y
                    local d=math.sqrt(ex*ex+ey*ey)
                    local r=p.r
                    if d<r then score=score+(r-d)*5 end
                end
            end
        end
    end
    return score
end
local function sectionPath(x,y,x1,y1,aisleY)
    -- Aisles run in the gaps between files. Stop on the near edge of each
    -- neighbouring column, and cut the four hard right angles at 45 degrees.
    local step=x1>=x and 1 or -1
    local rail=min(55,abs(x1-x)*.33)
    local a,b=x+step*rail,x1-step*rail
    local pts={x,y,a,y,a,aisleY,b,aisleY,b,y1,x1,y1}
    local out={x,y}
    for i=3,#pts-2,2 do
        local xx,yy=pts[i],pts[i+1]
        local dx,dy=pts[i-2]-xx,pts[i-1]-yy
        local ex,ey=pts[i+2]-xx,pts[i+3]-yy
        local d,e=math.sqrt(dx*dx+dy*dy),math.sqrt(ex*ex+ey*ey)
        if d>.01 and e>.01 then
            local k=min(15,d*.4,e*.4)
            out[#out+1]=xx+dx*k/d;out[#out+1]=yy+dy*k/d
            out[#out+1]=xx+ex*k/e;out[#out+1]=yy+ey*k/e
        end
    end
    out[#out+1]=x1;out[#out+1]=y1
    return out
end
local routeCache={}
local function edgeGeometry(edge)
    local key=edge.from..":"..edge.to
    if routeCache[key] then return routeCache[key] end
    local gr=Data.GRAPH
    local q=gr.byId[edge.to]
    local p=gr.byId[edge.from] or gr.origin
    local lane=gr.laneById[q.tree]
    local x,y=p.x,p.y
    if edge.kind=="origin" then x,y=lane.signX*86,lane.signY*86 end
    local best,score=nil,1e20
    local fractions={0.50,0.28,0.72,0.13,0.87}
    for i=1,#fractions do
        local path=tubePath(x,y,q.x,q.y,x+(q.x-x)*fractions[i])
        local n=routeScore(path,edge)
        if n<score then best,score=path,n end
    end
    if score > (abs(q.x-x)+abs(q.y-y))*.02+1 then
        local offsets={45,51,57,-45,-51,-57}
        for i=1,#offsets do
            for k=1,2 do
                local ybus=(k==1 and y or q.y)+offsets[i]
                local path=sectionPath(x,y,q.x,q.y,ybus)
                local n=routeScore(path,edge)
                if n<score then best,score=path,n end
            end
        end
    end
    routeCache[key]=best
    return best
end
local function edgeInk(edge,st)
    local gr=Data.GRAPH
    local q,a=st[edge.to],st[edge.from]
    local ok=edge.kind=="origin" or (a and a.curRank >= (edge.rank or 1))
    if ok and q.curRank>0 then return LANE_ACCENTS[gr.laneById[q.tree].index],5.4 end
    if ok and q.canLearn then return {0.33,0.42,0.14},4.3 end
    return {0.28,0.20,0.13,0.66},2.0
end
local function drawRootBranches(g,st)
    local gr=Data.GRAPH
    for i=1,#gr.lanes do
        local l=gr.lanes[i]
        local x,y=l.signX*86,l.signY*86
        local c=LANE_ACCENTS[l.index]
        strokeLine(g,{0.20,0.14,0.08,0.88},8.0,{0,0,x,y})
        strokeLine(g,c,5.3,{0,0,x,y})
        rgba(display.newCircle(g,x,y,5),c)
    end
    for pass=1,2 do
        for i=1,#gr.edges do
            local edge=gr.edges[i]
            local c,w=edgeInk(edge,st)
            if (w>2)==(pass==2) then
                local path=edgeGeometry(edge)
                strokeLine(g,c,w,path)
                if w>2 and #path>=8 then
                    -- Mark the bevel exits only, keeping a dense FIT map clean.
                    for k=5,#path-2,4 do rgba(display.newCircle(g,path[k],path[k+1],w*.69),c) end
                end
            end
        end
    end
end

perkEmblem = function(parent, path, x, y, sz, sh)
    local hh = sh or sz
    local mapped = Data.ASSET_MAP[path]
    if mapped then
        local image = nil
        if system and system.DocumentsDirectory then
            local ok, im = pcall(display.newImageRect, parent, mapped, system.DocumentsDirectory, sz, hh)
            if ok then image = im end
        end
        if image then
            image.x, image.y = x, y
            return image
        end
        image = newVanillaImage(parent, mapped, x, y, sz, hh)
        return image or newVanillaImage(parent, path, x, y, sz, hh)
    end
    return newVanillaImage(parent, path, x, y, sz, hh)
end

-- Point-up hex plates: two machined bands and a coloured inset distinguish
-- tiers even without a texture. The same die is used in the drawer.
local function hex(g,x,y,r,fill,stroke,width)
    local a=0.8660254*r
    local h=display.newPolygon(g,x,y,{0,-r,a,-r*.5,a,r*.5,0,r,-a,r*.5,-a,-r*.5})
    rgba(h,fill)
    if stroke then h.strokeWidth=width;rgba(h,stroke,true) end
    return h
end
local TIER_RIMS={{0.67,0.48,0.29},{0.69,0.66,0.58},{0.83,0.64,0.32},{0.85,0.66,0.39}}
local function dieState(d)
    if d.curRank>=d.maxRank then return "max" end
    if d.curRank>0 then return "owned" end
    if d.canLearn then return "ready" end
    return "locked"
end
-- Native icons contain dark baked pixels. A tint alone cannot stamp them
-- cream on an owned copper die. Re-ink luminance, preserving the source
-- alpha and engraving; no copies of the vanilla art and no external shaders.
local inkEffect=nil
if graphics and graphics.defineEffect then
    local kernel={language="glsl",category="filter",group="wpoField",name="engravedInk"}
    kernel.fragment=[[
        P_COLOR vec4 FragmentKernel(P_UV vec2 uv) {
            P_COLOR vec4 tex=texture2D(CoronaSampler0,uv);
            P_COLOR float gray=dot(tex.rgb,vec3(0.299,0.587,0.114))/max(tex.a,0.00392);
            P_COLOR float ink=mix(0.78,1.0,smoothstep(0.05,0.80,gray));
            return CoronaColorScale(vec4(vec3(ink)*tex.a,tex.a));
        }
    ]]
    if pcall(graphics.defineEffect,kernel) then inkEffect="filter.wpoField.engravedInk" end
end
local function drawDie(parent,x,y,size,d,selected,accent)
    local tier=d.tier or 1
    local r=size*.5
    local state=dieState(d)
    local trims={locked={.56,.49,.40},ready={.63,.87,.38},owned={.72,.48,.23},max={.98,.77,.34}}
    local faces={locked={.45,.40,.33,.85},ready={.87,.80,.57,.93},owned={.18,.115,.075,.63},max={.65,.47,.21,.77}}
    local symbols={locked={.20,.17,.13,.84},ready={.13,.15,.065},owned={.99,.88,.64},max={1,.96,.75}}
    local rim,face,symbol=trims[state],faces[state],symbols[state]
    if state=="ready" or state=="max" or selected then
        local light=state=="max" and "image/interface/item_rarity/item_rar4.png" or "image/interface/light/quest_light.png"
        local aura=newVanillaImage(parent,light,x,y,size*1.44,size*1.44)
        if aura then rgba(aura,state=="max" and {.98,.77,.35,.35} or {.77,.90,.44,.28}) end
    end
    if selected then
        hex(parent,x,y,r+5.2,{0,0,0,0},{.40,.31,.12,.95},2.7)
        hex(parent,x,y,r+3.9,{0,0,0,0},{.98,.84,.36,1},1.8)
    end
    local path="mods/wasteland_perk_overhaul/assets/ui/wpo_hex_t"..tostring(tier)..".png"
    local im=perkEmblem(parent,path,x,y,size*(128/115))
    if im then
        im._wpoFrameTier=tier
        if state=="locked" then im:setFillColor(.83,.79,.73) end
        if state=="max" then im:setFillColor(1,.94,.77) end
        hex(parent,x,y,r*.69,face,rim,max(.9,r*.038))
        if state~="locked" then hex(parent,x,y,r*.986,{0,0,0,0},rim,max(.8,r*.035)) end
    else
        hex(parent,x,y+r*.055,r*1.02,{.19,.125,.075,.64})
        hex(parent,x,y,r,TIER_RIMS[tier] or COPPER,RIM,max(1.2,r*.05))
        hex(parent,x,y,r*.81,face,rim,max(1.1,r*.06))
    end
    local icon=perkEmblem(parent,d.iconPath,x,y,size*.585)
    if icon then
        if inkEffect and (state=="owned" or state=="max") then
            pcall(function() icon.fill.effect=inkEffect end)
        end
        rgba(icon,symbol)
    end
end

local function labelText(s)
    local words, used = {}, 0
    local n = 0
    for w in s:gmatch("%S+") do
        n = n + 1
        local _, continuations = w:gsub("[\128-\191]", "")
        local chars = #w - continuations
        if n > 3 or used + chars > 20 then
            if #words > 0 then return table.concat(words, " ") .. "…" end
        end
        words[#words + 1] = w
        used = used + chars + 1
    end
    return table.concat(words, " ")
end

local function drawGraphOrigin(g, worldOversample)
    local o=Data.GRAPH.origin
    local x,y=o.x,o.y
    local sz=112
    local im=perkEmblem(g,"mods/wasteland_perk_overhaul/assets/ui/wpo_hex_core.png",x,y,sz*128/115)
    if not im then
        hex(g,x,y,sz*.5,COPPER,RIM,3)
        hex(g,x,y,sz*.43,{.21,.14,.085},PARCH,1.6)
    end
    local opts={color=CREAM,font=fontTitle(),world=true,oversample=worldOversample}
    addTextC(g,tr("SURVIVOR","SINH TỒN"),x,y-18,13.5,opts)
    local mark=newVanillaImage(g,"image/interface/icon/icon_radiation.png",x,y+1,25,25)
    if mark then rgba(mark,GOLD) end
    addTextC(g,tr("CORE","CỐT LÕI"),x,y+20,14.5,opts)
end
-- Persistent atlas (v1.2.2). A full rebuild made ~2000 display objects and
-- ~235 text textures on every tap, 0.2 s on desktop and far worse on phones.
-- The world is now built once per open and patched: only dice whose state
-- changed are redrawn, tubes only when their ink changes. Captions start
-- hidden at FIT, so the first build defers them to a per-frame budget.
local Atlas = { world = nil, sections = {} }

function Atlas.alive(o)
    -- A removed Solar2D object reverts to a plain table without numChildren.
    return type(o) == "table" and o.numChildren ~= nil
end

function Atlas.clear(group)
    for k = group.numChildren, 1, -1 do group[k]:removeSelf() end
end

function Atlas.buildCaption(job)
    if not Atlas.alive(job.group) then return end
    local o=addTextC(job.group,job.label,job.x,job.y,job.size,{color=INK,font=fontTitle(),world=true,oversample=job.oversample})
    if o then
        fitTextWidth(o,102)
        local back=plate(job.group,job.x,job.y,textLocalW(o)+9,17,3,{.98,.88,.69,.96},{.31,.20,.10,.72})
        back.strokeWidth=.95;back:toBack()
    end
end

local function drawGraphNode(g,p,d,worldOversample,pending)
    local x,y,size=p.x,p.y,getNodeSize(p)
    local group=newWorldLayer(g)
    local lane=Data.GRAPH.laneById[p.tree]
    local selected=S.inspectorOpen and S.selectedId==p.id
    local state=dieState(d)
    drawDie(group,x,y,size,d,selected,LANE_ACCENTS[lane.index])
    local badges={max=tr("MAX","TỐI ĐA"),owned=sformat("%d/%d",d.curRank,d.maxRank),ready=tr("READY","SẴN SÀNG")}
    local bg={locked={.55,.11,.075},ready={.63,.84,.38},owned={.27,.16,.10},max={.94,.73,.38}}
    local txt=(state=="owned" or state=="locked") and CREAM or INK
    local by=y+size*.42
    local bw=state=="locked" and 17 or (Logic.isVietnamese() and 54 or 39)
    local badge=newWorldLayer(group)
    plate(badge,x,by,bw,14,3,bg[state],RIM)
    local tag=newVanillaImage(badge,"image/interface/price_plate.png",x,by,bw-2,12)
    if tag then rgba(tag,bg[state]) end
    if state=="locked" then
        local lock=newVanillaImage(badge,"image/interface/icon/icon_lock2.png",x,by,13,13)
        if lock then rgba(lock,CREAM) end
    else
        local rank=addTextC(badge,badges[state],x,by,fitSize(badges[state],11,bw-3,.58),
            {font=fontTitle(),color=txt,world=true,oversample=worldOversample})
        fitTextWidth(rank,bw-3)
    end
    local label=labelText(d.name)
    local caption=newWorldLayer(group)
    local entry={text=caption,badge=badge,selected=selected,priority=p.tier>=3 or state~="locked"}
    local job={group=caption,label=label,x=x,y=by+16,size=fitSize(label,13,98,0.59),
        oversample=worldOversample,priority=entry.priority}
    if pending then pending[#pending+1]=job else Atlas.buildCaption(job) end
    return group, entry
end

function Atlas.washAlphas(states)
    local owned = { firearms = 0, tactics = 0, survival = 0, industry = 0 }
    for i = 1, #Data.NODES do
        local n = Data.NODES[i]
        local st = states[n.id]
        if st and (st.curRank or 0) > 0 and owned[n.tree] ~= nil then owned[n.tree] = owned[n.tree] + 1 end
    end
    local out, lanes = {}, Data.GRAPH.lanes
    for i = 1, #lanes do
        local ratio = min(1, (owned[lanes[i].id] or 0) / 10)
        out[i] = (ratio > 0) and (0.03 + 0.08 * ratio) or 0.02
    end
    return out
end

function Atlas.edgeSig(states)
    local edges, parts = Data.GRAPH.edges, {}
    for i = 1, #edges do
        local _, w = edgeInk(edges[i], states)
        parts[i] = (w > 5 and "a") or (w > 3 and "r") or "l"
    end
    return table.concat(parts)
end

function Atlas.destroy()
    local w = Atlas.world
    Atlas.world = nil
    if transition and type(transition.cancel) == "function" then pcall(transition.cancel, "wpoBurst") end
    if w and Atlas.alive(w.group) then w.group:removeSelf() end
end

-- Layers, bottom to top: backdrop, tubes, highlighted route, core, dice, fx.
function Atlas.build(oversample)
    Atlas.destroy()
    local w = {
        lang = (Logic.isVietnamese() and "vi") or "en", oversample = oversample,
        nodeGroups = {}, nodeSigs = {}, nodeStates = {}, nodeRanks = {}, labels = {}, washAlpha = {},
    }
    local group = display.newGroup()
    w.group = group
    local backdrop = newWorldLayer(group)
    w.washes = drawMapBackdrop(backdrop, nil, oversample)
    w.edges = newWorldLayer(group)
    w.path = newWorldLayer(group)
    drawGraphOrigin(newWorldLayer(group), oversample)
    w.nodes = newWorldLayer(group)
    w.fx = newWorldLayer(group)
    if type(display.newPolygon) == "function" then
        local ring = hex(w.fx, 0, 0, 64, {0,0,0,0}, {0.784314, 0.980392, 0.392157, 0.95}, 3.4)
        ring.isVisible = false
        w.hoverRing = ring
    end
    Atlas.world = w
    return w
end

function Atlas.usable(oversample)
    local w = Atlas.world
    if not (w and Atlas.alive(w.group) and Atlas.alive(w.nodes)) then return nil end
    -- Text already rasterised sharper than needed is fine; blurrier is not.
    if w.lang ~= ((Logic.isVietnamese() and "vi") or "en") or w.oversample + 0.25 < oversample then return nil end
    return w
end

-- Gold route from the core to the selected perk through every prerequisite,
-- plus cream stubs to the perks it unlocks.
function Atlas.drawRoute(layer, id)
    local gr = Data.GRAPH
    if not id or not gr.byId[id] then return end
    if not Atlas.children then
        local kids = {}
        for i = 1, #gr.edges do
            local e = gr.edges[i]
            kids[e.from] = kids[e.from] or {}
            kids[e.from][#kids[e.from] + 1] = e
        end
        Atlas.children = kids
    end
    local chain, seen, stack, rooted = {}, {}, { id }, false
    while #stack > 0 do
        local cur = table.remove(stack)
        local p = gr.byId[cur]
        if p and not seen[cur] and p.parents then
            seen[cur] = true
            for k = 1, #p.parents do
                local e = p.parents[k]
                chain[#chain + 1] = e
                if e.kind == "origin" then rooted = true else stack[#stack + 1] = e.from end
            end
        end
    end
    local out = Atlas.children[id] or {}
    local lane = gr.laneById[gr.byId[id].tree]
    for pass = 1, 2 do
        local col = pass == 1 and {0.17, 0.10, 0.04, 0.82} or {1.0, 0.84, 0.38, 1}
        local wid = pass == 1 and 9.5 or 3.6
        for k = 1, #out do
            strokeLine(layer, pass == 1 and {0.17, 0.10, 0.04, 0.55} or {0.98, 0.94, 0.80, 0.95},
                pass == 1 and 6.5 or 2.2, edgeGeometry(out[k]))
        end
        if rooted and lane then strokeLine(layer, col, wid, {0, 0, lane.signX * 86, lane.signY * 86}) end
        for k = 1, #chain do strokeLine(layer, col, wid, edgeGeometry(chain[k])) end
    end
end

function Atlas.burst(w, p, color)
    if not (transition and type(transition.to) == "function") then return end
    local ring = hex(w.fx, p.x, p.y, getNodeSize(p) * 0.5 + 4, {0,0,0,0}, color, 4.2)
    transition.to(ring, {
        tag = "wpoBurst", time = 560, xScale = 1.65, yScale = 1.65, alpha = 0,
        transition = easing and easing.outQuad or nil,
        onComplete = function(o) if o and o.removeSelf then o:removeSelf() end end,
    })
end

-- Bring the cached world in line with the current snapshot. Cheap when
-- nothing changed: 126 string compares plus a few property writes.
function Atlas.patch(w, states)
    local gr = Data.GRAPH
    local alphas = Atlas.washAlphas(states)
    for i = 1, #gr.lanes do
        local wash = w.washes[i]
        if wash and alphas[i] ~= w.washAlpha[i] then
            local c = LANE_ACCENTS[gr.lanes[i].index]
            wash:setFillColor(c[1], c[2], c[3], alphas[i])
            w.washAlpha[i] = alphas[i]
        end
    end
    local es = Atlas.edgeSig(states)
    if es ~= w.edgeSig then
        Atlas.clear(w.edges)
        drawRootBranches(w.edges, states)
        w.edgeSig = es
    end
    local sel = S.inspectorOpen and S.selectedId or nil
    if (sel or "") ~= w.routeSig then
        Atlas.clear(w.path)
        Atlas.drawRoute(w.path, sel)
        w.routeSig = sel or ""
    end
    local first = #w.nodeGroups == 0
    local pending = first and {} or nil
    local bursts, mode = {}, S.filterMode
    for i = 1, #Data.NODES do
        local id = Data.NODES[i].id
        local d = states[id]
        local selected = sel == id
        local state = dieState(d)
        local sig = state .. (d.curRank or 0) .. "/" .. (d.maxRank or 0) .. (selected and "*" or "")
        if sig ~= w.nodeSigs[i] then
            local p = gr.byId[id]
            local group, entry = drawGraphNode(w.nodes, p, d, w.oversample, pending)
            local old = w.nodeGroups[i]
            if old then
                w.nodes:insert(i, group)
                if Atlas.alive(old) then old:removeSelf() end
                local was = w.nodeStates[i]
                if (d.curRank or 0) > (w.nodeRanks[i] or 0) then
                    bursts[#bursts + 1] = { p, {1.0, 0.85, 0.42, 1} }
                elseif was == "locked" and state == "ready" then
                    bursts[#bursts + 1] = { p, {0.70, 0.95, 0.42, 1} }
                end
            end
            w.nodeGroups[i], w.labels[i], w.nodeSigs[i] = group, entry, sig
            w.nodeStates[i] = state
        end
        w.nodeRanks[i] = d.curRank or 0
        local dim = not selected and ((mode == "owned" and (d.curRank or 0) == 0) or (mode == "ready" and not d.canLearn))
        local a = dim and .36 or 1
        local g = w.nodeGroups[i]
        if g.alpha ~= a then g.alpha = a end
    end
    if pending then
        -- Names that fade in first at desktop 100% come first.
        local queue = {}
        for pass = 1, 2 do
            for k = 1, #pending do
                if (pending[k].priority == true) == (pass == 1) then queue[#queue + 1] = pending[k] end
            end
        end
        w.pending, w.pendingAt = queue, 1
    end
    for k = 1, min(#bursts, 12) do Atlas.burst(w, bursts[k][1], bursts[k][2]) end
    if w.hoverRing then w.hoverRing:toFront() end
end

-- Spend a small slice of each frame on deferred captions.
function Atlas.pump(budgetMs)
    local w = Atlas.world
    local q = w and w.pending
    if not q then return end
    local t0 = system.getTimer()
    local i, n = w.pendingAt, #q
    while i <= n do
        local job = q[i]
        q[i] = false
        i = i + 1
        if job then Atlas.buildCaption(job) end
        if system.getTimer() - t0 >= budgetMs then break end
    end
    w.pendingAt = i
    if i > n then w.pending = nil end
end

-- Chrome sections reused across renders while their inputs are unchanged.
function Atlas.section(name, root, sig, draw)
    local k = Atlas.sections[name]
    if k and k.sig == sig and Atlas.alive(k.group) then
        root:insert(k.group)
        k.used = true
        return k, true
    end
    if k and Atlas.alive(k.group) then k.group:removeSelf() end
    local g = display.newGroup()
    root:insert(g)
    k = { sig = sig, group = g, used = true }
    Atlas.sections[name] = k
    k.extra = draw(g)
    return k, false
end

function Atlas.sig(...)
    local t = { ... }
    for i = 1, select("#", ...) do t[i] = tostring(t[i]) end
    return table.concat(t, "|")
end

local Camera = { fitZoom = 0.50 }

function Camera.configure(v, g, m)
    -- At 50% the whole graph fits the unobstructed viewport. Limit the
    -- inset on very small windows so it cannot consume more than 15%.
    local fit = min((v.availableW - min(18, v.availableW * .15)) / (g.maxX - g.minX),
                    (v.h - min(18, v.h * .15)) / (g.maxY - g.minY))
    v.zoomMin, v.zoomMax = Camera.fitZoom, 2.15
    v.base = max(.0002, fit / v.zoomMin)
    if m.mobile then
        local scMax = clampNum(1.05 * m.dp, v.base * 1.85, v.base * 2.85)
        v.zoomMax = clampNum(scMax / v.base, 1.85, 2.85)
    end
    v.worldOversample = clampNum(v.base * v.zoomMax * 1.35, 2, 3)
end

function Camera.bound(v, zoom)
    return clampNum(zoom, v.zoomMin or Camera.fitZoom, v.zoomMax)
end

function Camera.ramp(lo, hi, x)
    local t = clampNum((x - lo) / max(.0001, hi - lo), 0, 1)
    return t * t * (3 - 2 * t)
end

local function updateZoomLOD(v, z, sc)
    if v.lodZoom == z or #v.labels == 0 then return end
    v.lodZoom = z
    local t = clampNum((z - v.zoomMin) / max(.01, v.zoomMax - v.zoomMin), 0, 1)
    local dp = S.m.mobile and max(.01, S.m.dp) or 1
    local eff, peak = sc / dp, v.base * v.zoomMax / dp
    -- Delay tiny text on narrow screens, but always reach full detail
    -- within this viewport's actual range, even with a drawer open.
    local legible = Camera.ramp(min(.26, peak * .32), min(.60, peak * .62), eff)
    -- Ease out early enough for priority names to read at desktop 100%.
    local remaining = clampNum((.55 - t) / .33, 0, 1)
    local priority = (1 - remaining * remaining * remaining) * legible
    local ordinary = Camera.ramp(.55, .86, t)
    local badge = .80 + .20 * Camera.ramp(.10, .62, t)
    if priority == v.priorityAlpha and ordinary == v.ordinaryAlpha and badge == v.badgeAlpha then return end
    for i = 1, #v.labels do
        local label = v.labels[i]
        local alpha = label.selected and 1 or (label.priority and priority or ordinary)
        if alpha ~= label.alpha then
            label.text.alpha = alpha
            if label.alpha == nil or (alpha > 0) ~= (label.alpha > 0) then label.text.isVisible = alpha > 0 end
            label.alpha = alpha
        end
        if badge ~= v.badgeAlpha then label.badge.alpha = badge end
    end
    v.priorityAlpha, v.ordinaryAlpha, v.badgeAlpha = priority, ordinary, badge
end

function Camera.limitCentre(lo, hi, half, candidate)
    if hi - lo <= 2 * half then return (lo + hi) * 0.5 end
    return clampNum(candidate, lo + half, hi - half)
end

local function cancelMotion()
    if S.motion and transition and transition.cancel then transition.cancel(S.motion) end
    S.motion = nil
    S.inertia = nil
end

function Camera.mapScale(view, zoom)
    return max(0.0001, view.base * zoom)
end

function Camera.getCameraTarget(view, wx, wy, zoom)
    local g = Data.GRAPH
    local scale = Camera.mapScale(view, zoom)
    local x = Camera.limitCentre(g.minX, g.maxX, view.availableW * 0.5 / scale, wx)
    local y = Camera.limitCentre(g.minY, g.maxY, view.h * 0.5 / scale, wy)
    return x, y, scale
end

local function applyCameraCore(wx, wy, zoom, smooth, keepInertia)
    local v = S.graphView
    if not v then return end
    local z = Camera.bound(v, zoom)
    local x, y, sc = Camera.getCameraTarget(v, wx, wy, z)
    S.camera = { x = x, y = y, zoom = z }
    if not keepInertia then cancelMotion() end
    local targetX, targetY = v.bias - x * sc, -y * sc
    if smooth and transition and type(transition.to) == "function" then
        updateZoomLOD(v, Camera.bound(v, v.world.xScale / v.base), v.world.xScale)
        S.motion = transition.to(v.world, {
            time = 215, x = targetX, y = targetY, xScale = sc, yScale = sc,
            transition = easing and easing.outQuad or nil,
            onComplete = function()
                if S.graphView ~= v then return end
                S.motion = nil
                updateZoomLOD(v, z, sc)
            end,
        })
    else
        v.world.x, v.world.y, v.world.xScale, v.world.yScale = targetX, targetY, sc, sc
        updateZoomLOD(v, z, sc)
    end
    local percent = floor(.5 + 100 * z)
    if percent == v.percent then return end
    v.percent = percent
    local ztxt = sformat("%d%%", percent)
    if v.zoomText then v.zoomText.text = ztxt end
    if S.zoomLabel and S.zoomLabel ~= v.zoomText then S.zoomLabel.text = ztxt end
end

local function applyCamera(wx, wy, zoom, smooth)
    applyCameraCore(wx, wy, zoom, smooth, false)
end

function Camera.stepInertia()
    local p = S.inertia
    if not p then return end
    if not S.isOpen or S.graphView ~= p.view or not S.camera then S.inertia = nil; return end
    local now = nowSeconds()
    local dt = clampNum(now - p.lastT, 0, 0.05)
    p.lastT = now
    if dt <= 0 then return end
    local decay = math.exp(-dt / 0.22)
    local nx, ny = p.cx + p.vx * dt, p.cy + p.vy * dt
    p.vx, p.vy = p.vx * decay, p.vy * decay
    applyCameraCore(nx, ny, p.zoom, false, true)
    if S.camera then p.cx, p.cy = S.camera.x, S.camera.y end
    if abs(p.vx) + abs(p.vy) < 16 then S.inertia = nil end
end

function Camera.syncCameraFromWorld()
    local v = S.graphView
    if not v then return end
    cancelMotion()
    local scale = v.world.xScale
    S.camera = {
        x = (v.bias - v.world.x) / scale, y = -v.world.y / scale,
        zoom = Camera.bound(v, scale / v.base),
    }
    updateZoomLOD(v, S.camera.zoom, scale)
end

function Camera.focusView(branch, animate)
    local v = S.graphView
    local gr = Data and Data.GRAPH
    if not v or not gr then return end
    local l = gr.laneById[branch or ""]
    if l then
        local fit=min((v.availableW-24)/max(1,(l.maxX-l.minX)*v.base),(v.h-20)/max(1,(l.maxY-l.minY)*v.base))
        applyCamera((l.minX+l.maxX)*.5,(l.minY+l.maxY)*.5,min(fit,1.45),animate)
    else
        applyCamera((gr.minX+gr.maxX)*.5,(gr.minY+gr.maxY)*.5,v.zoomMin,animate)
    end
end

function Camera.focusPerk(p, animate)
    if not p or not S.graphView then return end
    local v = S.graphView
    local z = max(S.camera and S.camera.zoom or v.zoomMin, v.h < 350 and 1.18 or 1.25)
    if S.m.mobile then z=max(z,.84*S.m.dp/v.base) end
    applyCamera(p.x, p.y, z, animate)
end

-- Content coordinates include the viewport offset and any drawer bias.
function Camera.mapWorldAt(v, sx, sy)
    return v.world:contentToLocal(sx,sy)
end

function Camera.placeMapAnchor(v, wx, wy, sx, sy, requested, smooth)
    local z = Camera.bound(v, requested)
    local sc = Camera.mapScale(v, z)
    local lx,ly=v.container:contentToLocal(sx,sy)
    applyCamera(wx+(v.bias-lx)/sc,wy-ly/sc,z,smooth)
end

function Camera.zoomMapAt(newZoom, screenX, screenY, smooth)
    local v = S.graphView
    if not v or not S.camera then return end
    Camera.syncCameraFromWorld()
    local wx, wy = Camera.mapWorldAt(v, screenX, screenY)
    Camera.placeMapAnchor(v, wx, wy, screenX, screenY, newZoom, smooth)
end

function Camera.zoomMapBy(delta)
    if not S.camera then return end
    Camera.syncCameraFromWorld()
    local c = S.camera
    applyCamera(c.x, c.y, c.zoom + delta, true)
end

local function performLearn(id)
    if not id or not Logic or type(Logic.learnPerk) ~= "function" then return false end
    local st = S.states and S.states[id]
    local before = (st and st.curRank) or 0
    local ok, msg = Logic.learnPerk(id)
    S.statusMsg = msg or ""
    S.statusBad = not ok
    S.lastNodeTap = nil
    playSound(ok and (before == 0 and "new_skill" or "skill_approve") or "button_click")
    if S.isOpen then UI.render() end
    return ok == true
end

local function performRefund(id)
    if not id or not Logic or type(Logic.refundPerkRank) ~= "function" then return false end
    local ok, msg = Logic.refundPerkRank(id)
    S.statusMsg = msg or ""
    S.statusBad = not ok
    playSound(ok and "skill_change" or "button_click")
    if S.isOpen then UI.render() end
    return ok == true
end

local function graphPointAt(v, screenX, screenY)
    local wx,wy=Camera.mapWorldAt(v,screenX,screenY)
    local best, bdist = nil, math.huge
    local finger = S.m.mobile and 18*S.m.dp
    for i = 1, #Data.NODES do
        local p = Data.GRAPH.byId[Data.NODES[i].id]
        local dx, dy = wx - p.x, wy - p.y
        local d2 = dx * dx + dy * dy
        local radius = getNodeSize(p) * 0.5 + min(11, 6 / v.world.xScale)
        local eligible = d2 <= radius*radius
        if finger then
            local px,py=v.world:localToContent(p.x,p.y)
            local lx,ly=v.container:contentToLocal(px,py)
            -- Do not select offscreen nodes through the inspector or frame.
            if math.abs(lx)<=v.w*.5 and math.abs(ly)<=v.h*.5 then
                d2=(screenX-px)^2+(screenY-py)^2
                eligible=eligible or d2<=finger*finger
            else
                eligible=false
            end
        end
        if eligible and d2<bdist then best,bdist=p,d2 end
    end
    return best
end

local function attachMapInput(v, catcher, U)
    -- Keep raw native touch IDs for per-finger focus. Old desktop touch events
    -- may omit id; a private sentinel gives them ordinary single-drag behavior.
    local touches, order, anonymous = {}, {}, {}
    local drag, pinch, gestureWasPinch = nil, nil, false
    local sawPinch=false
    local onMap
    -- These tiny proxies have no ordinary hit region. Focus still dispatches
    -- directly to them after a contact moves outside the map or over a button.
    local function grab(t)
        local proxy=display.newRect(v.container,0,0,1,1)
        proxy.isVisible,proxy.isHitTestable=false,false
        proxy:addEventListener("touch",onMap)
        t.proxy=proxy
        own(proxy,t.id)
    end
    local function release(t)
        if t.proxy then
            drop(t.proxy)
            t.proxy:removeSelf()
            t.proxy=nil
        end
    end
    local function pair()
        return touches[order[1]], touches[order[2]]
    end
    local function distance(a, b)
        local dx, dy = b.x-a.x, b.y-a.y
        return math.sqrt(dx*dx + dy*dy)
    end
    local function startSingle(t, resumed)
        Camera.syncCameraFromWorld()
        local lx,ly=v.container:contentToLocal(t.x,t.y)
        drag = {x=t.x,y=t.y,lx=lx,ly=ly,cx=S.camera.x,cy=S.camera.y,scale=v.world.xScale,
            moved=resumed, node=not resumed and graphPointAt(v,t.x,t.y) or nil,
            lastT=nowSeconds(), lastCx=S.camera.x, lastCy=S.camera.y, vx=0, vy=0}
        pinch=nil
    end
    local function startPair()
        Camera.syncCameraFromWorld()
        local a,b=pair()
        local wx,wy=Camera.mapWorldAt(v,(a.x+b.x)*0.5,(a.y+b.y)*0.5)
        pinch={wx=wx,wy=wy,span=max(8*U,distance(a,b)),zoom=S.camera.zoom}
        if not sawPinch and S.m.mobile then
            sawPinch=true
            print("[WPO touch T2] two simultaneous contacts on tree")
        end
        drag=nil
        gestureWasPinch=true
    end
    local function updateSingle(t, pan)
        local dx,dy=t.x-drag.x,t.y-drag.y
        if dx*dx+dy*dy>(9*U)*(9*U) then drag.moved=true end
        if pan and drag.moved then
            local lx,ly=v.container:contentToLocal(t.x,t.y)
            local ncx=drag.cx-(lx-drag.lx)/drag.scale
            local ncy=drag.cy-(ly-drag.ly)/drag.scale
            local now=nowSeconds()
            local dt=now-drag.lastT
            if dt>0.008 then
                local ivx,ivy=(ncx-drag.lastCx)/dt,(ncy-drag.lastCy)/dt
                drag.vx,drag.vy=drag.vx*.35+ivx*.65,drag.vy*.35+ivy*.65
                drag.lastCx,drag.lastCy,drag.lastT=ncx,ncy,now
            end
            applyCamera(ncx,ncy,S.camera.zoom,false)
        end
    end
    local function updatePair()
        local a,b=pair()
        Camera.placeMapAnchor(v,pinch.wx,pinch.wy,(a.x+b.x)*0.5,(a.y+b.y)*0.5,
            pinch.zoom*distance(a,b)/pinch.span,false)
    end
    v.releaseInput=function()
        for i=1,#order do release(touches[order[i]]) end
        touches,order={},{}
        v.touching=false
        drag,pinch,gestureWasPinch=nil,nil,false
    end
    onMap=function(e)
        if S.graphView~=v or not S.isOpen then return true end
        local id=e.id or anonymous
        local t=touches[id]
        local phase=e.phase
        if phase=="began" then
            if t or not e.x or not e.y then return true end
            t={id=e.id,x=e.x,y=e.y}
            S.pointerX,S.pointerY=e.x,e.y
            touches[id]=t
            order[#order+1]=id
            v.touching=true
            grab(t)
            if #order==1 then startSingle(t,false) end
            if #order==2 then startPair() end
            return true
        end
        if not t then return true end
        t.x,t.y=e.x or t.x,e.y or t.y
        if phase=="moved" then
            S.pointerX,S.pointerY=t.x,t.y
            if pinch then
                if id==order[1] or id==order[2] then updatePair() end
            else
                if drag then updateSingle(t,true) end
            end
            return true
        end
        if phase~="ended" and phase~="cancelled" then return true end
        if drag then updateSingle(t,false) end
        local wasMoved=drag and drag.moved
        local velX,velY=drag and drag.vx or 0,drag and drag.vy or 0
        local tapX,tapY=drag and drag.x,drag and drag.y
        local hit=phase=="ended" and not gestureWasPinch and drag and not drag.moved and drag.node
        local tappedEmpty=phase=="ended" and not gestureWasPinch and drag and not drag.moved and not drag.node
        local inPair=id==order[1] or id==order[2]
        release(t)
        touches[id]=nil
        for i=1,#order do
            if order[i]==id then table.remove(order,i);break end
        end
        v.touching=#order>0
        if #order>=2 then
            if inPair then startPair() end
        else
            if #order==1 then
                startSingle(touches[order[1]],true)
            else
                drag,pinch,gestureWasPinch=nil,nil,false
            end
        end
        if hit then
            local now=nowSeconds()
            local last=S.lastNodeTap
            if last and last.id==hit.id and (now-last.t)<0.30 and type(Logic.learnPerk)=="function" then
                S.lastNodeTap=nil
                performLearn(hit.id)
            else
                S.lastNodeTap={id=hit.id,t=now}
                S.lastMapTap=nil
                S.activeTree,S.selectedId,S.inspectorOpen=hit.tree,hit.id,true
                S.confirmBranch=nil
                S.scrollOffsets.insp=0
                UI.render()
                if S.m.mobile then Camera.focusPerk(hit,false) end
            end
        end
        if tappedEmpty and S.m and S.m.mobile and S.camera and S.graphView==v then
            local now=nowSeconds()
            local last=S.lastMapTap
            local tol=36*U
            if last and (now-last.t)<0.30 and abs(tapX-last.x)<=tol and abs(tapY-last.y)<=tol then
                S.lastMapTap=nil
                local cur=v.world.xScale/v.base
                local target=cur>=1.32 and 1.0 or cur*1.85
                Camera.zoomMapAt(target,tapX,tapY,true)
            else
                S.lastMapTap={x=tapX,y=tapY,t=now}
            end
        end
        if #order==0 and phase=="ended" and wasMoved and not gestureWasPinch and S.m and S.m.mobile
            and type(Runtime)=="table" and type(Runtime.addEventListener)=="function"
            and (abs(velX)+abs(velY))>50 and S.camera and S.graphView==v then
            S.inertia={view=v,cx=S.camera.x,cy=S.camera.y,vx=velX,vy=velY,zoom=S.camera.zoom,lastT=nowSeconds()}
        end
        return true
    end
    catcher:addEventListener("touch",onMap)
end

-- Snapshot live rank/readiness once per UI rebuild. The Logic module
-- remains the sole owner of unlock/refund eligibility and actions.
local function readGraphStates(snap)
    local states = {}
    for i = 1, #Data.NODES do
        local p = Data.NODES[i]
        states[p.id] = assert(nodeDisplayFor(p.id, snap), "WPO logic did not resolve " .. p.id)
    end
    return states
end

local function clearHover()
    S.hoverId = nil
    if S.hoverRing then S.hoverRing.isVisible = false end
    if S.hoverTip then S.hoverTip.isVisible = false end
end

local function updateHover(sx, sy)
    local v = S.graphView
    if not S.isOpen or not v or S.confirmDialog or not sx or not sy or (S.m and S.m.mobile) then
        clearHover(); return
    end
    if sx < v.x or sx > v.x + v.availableW or sy < v.y or sy > v.y + v.h then
        clearHover(); return
    end
    local p = graphPointAt(v, sx, sy)
    if not p then clearHover(); return end
    if S.hoverId == p.id and S.hoverTip and S.hoverTip.isVisible then return end
    S.hoverId = p.id
    local st = S.states and S.states[p.id]
    local size = getNodeSize(p)
    if S.hoverRing then
        local sc = (size * 0.5 + 10) / 64
        S.hoverRing.x, S.hoverRing.y = p.x, p.y
        S.hoverRing.xScale, S.hoverRing.yScale = sc, sc
        S.hoverRing.isVisible = true
    end
    local tip = S.hoverTip
    if tip and st then
        local title, sub, status = tip._title, tip._sub, tip._status
        title.text = labelText(st.name or "")
        local stateTxt, stateCol
        if (st.curRank or 0) >= (st.maxRank or 0) and (st.maxRank or 0) > 0 then
            stateTxt = tr("MAX", "TỐI ĐA")
            stateCol = { 1.0, 0.83, 0.48, 1 }
        else
            if st.canLearn then
                stateTxt = tr("READY", "SẴN SÀNG")
                stateCol = { 0.784314, 0.980392, 0.392157, 1 }
            else
                stateTxt = tostring(st.lockReason or tr("LOCKED", "KHÓA"))
                stateCol = { 1.0, 0.69, 0.56, 1 }
            end
        end
        sub.text = sformat(tr("Tier %d · Rank %d/%d · Cost %d PT", "Bậc %d · Cấp %d/%d · Tốn %d Đ"),
            st.tier or 1, st.curRank or 0, st.maxRank or 0, st.cost or 1)
        status.text = stateTxt
        status:setFillColor(stateCol[1], stateCol[2], stateCol[3], stateCol[4])
        local m = S.m
        local tw, th = tip._w or 270, tip._h or 78
        tip.x = clampNum(sx + 16 + tw * 0.5, m.safeLeft + tw * 0.5 + 6, m.safeRight - tw * 0.5 - 6)
        tip.y = clampNum(sy - 12 - th * 0.5, m.safeTop + th * 0.5 + 6, m.safeBottom - th * 0.5 - 6)
        tip.isVisible = true
    end
end

local function buildHoverTip(root, U)
    local w, h = 272 * U, 78 * U
    local g = display.newGroup()
    root:insert(g)
    g.isVisible = false
    g._w, g._h = w, h
    local bg = display.newRoundedRect(g, 0, 0, w, h, 5 * U)
    bg:setFillColor(0.10, 0.075, 0.045, 0.95)
    bg.strokeWidth = max(1, 1.4 * U)
    bg:setStrokeColor(0.78, 0.60, 0.30, 0.95)
    local title = addText(g, "", -w * 0.5 + 10 * U, -h * 0.5 + 8 * U, 15 * U,
        { font = fontTitle(), color = CREAM, width = w - 20 * U })
    local sub = addText(g, "", -w * 0.5 + 10 * U, -h * 0.5 + 33 * U, 11 * U,
        { font = FONT_MONO, color = PALE, width = w - 20 * U })
    local status = addText(g, "", -w * 0.5 + 10 * U, h * 0.5 - 8 * U, 11 * U,
        { font = FONT_MONO, color = PALE, width = w - 20 * U, ay = 1 })
    g._title, g._sub, g._status = title, sub, status
    S.hoverTip = g
end

local function drawMapCanvas(root, x, y, w, h, drawerW, U, snap, states)
    local g = Data.GRAPH
    local cx, cy = x + w * 0.5, y + h * 0.5
    local cont = display.newContainer(root, w, h)
    cont.x, cont.y = cx, cy
    local slate = display.newRect(cont, 0, 0, w, h)
    rgba(slate, PARCH)
    local paper = newVanillaImage(cont, "image/texture/bg_paper.jpg", 0, 0, w, h)
    if paper then paper:setFillColor(1.0, 0.9, 0.8, 1); paper.alpha=.42 end
    -- Feathered edge shadows remain with the paper frame during pan/zoom.
    local ew=min(23*U,w*.07,h*.075)
    local vignettes={{0,-(h-ew)*.5,w,ew,"down"},{0,(h-ew)*.5,w,ew,"up"},
        {-(w-ew)*.5,0,ew,h,"right"},{(w-ew)*.5,0,ew,h,"left"}}
    for i=1,4 do
        local q=vignettes[i]
        local fade=display.newRect(cont,q[1],q[2],q[3],q[4])
        fade.fill={type="gradient",color1={.22,.11,.03,.30},color2={.29,.15,.05,0},direction=q[5]}
    end
    states = states or readGraphStates(snap)
    local v = {
        container = cont, cx = cx, cy = cy, w = w, h = h,
        x = x, y = y, availableW = w - drawerW, bias = -drawerW * 0.5,
    }
    Camera.configure(v, g, S.m)
    S.graphView = v
    local atlas = Atlas.usable(v.worldOversample) or Atlas.build(v.worldOversample)
    v.worldOversample = atlas.oversample
    Atlas.patch(atlas, states)
    cont:insert(atlas.group)
    atlas.group.isVisible = true
    v.world, v.labels = atlas.group, atlas.labels
    S.hoverRing = atlas.hoverRing
    if S.hoverRing then S.hoverRing.isVisible = false end
    local catcher = display.newRect(cont, 0, 0, w, h)
    catcher:setFillColor(0, 0, 0, 0.004)
    catcher.isHitTestable = true
    catcher._wpoGraphHit=true
    attachMapInput(v, catcher, U)
    catcher:addEventListener("mouseout", function() clearHover() end)
    local frame = display.newRect(root, cx, cy, w, h)
    frame:setFillColor(0, 0, 0, 0)
    frame.strokeWidth = max(1, 2 * U)
    frame:setStrokeColor(0.55, 0.46, 0.31, 0.72)
    if S.camera then
        applyCamera(S.camera.x, S.camera.y, S.camera.zoom, false)
    else
        Camera.focusView(S.activeTree, false)
    end
    return v
end

local function drawMapHeader(root,x,y,w,h,stats,U)
    local cy,p=y+h*.5,10*U
    local t=S.activeTree~="all" and Data.GRAPH.laneById[S.activeTree] or nil
    local heading=t and tr(t.name.en,t.name.vi) or tr("Skills","Kỹ năng")
    local stampW=w*.29
    local band=newVanillaImage(root,"image/interface/bg/name_bg.png",x+stampW*.5,cy,stampW,h*.91)
    if band then band:setFillColor(.32,.24,.15,1) end
    local title=addText(root,heading,x+p,cy,fitSize(heading,clampNum(h*.52,13,29),stampW-2*p),
        {ay=.5,color=CREAM,font=fontTitle()})
    fitTextWidth(title,stampW-2*p)
    local closeW=min(h*.85,w*.046)
    local zoomW=min(h*4.4,w*.24)
    local telX=x+stampW+p
    local telW=w-stampW-zoomW-closeW-6*p
    local telMid=telX+telW*.5
    local plateIm=newVanillaImage(root,"image/interface/bg/currency_bg3.png",telMid,cy,telW,h*.94)
    if not plateIm then plate(root,telMid,cy,telW,h*.90,3,RIM,COPPER) end
    local label=sformat(tr("%d skill points","%d điểm kỹ năng"),stats.availPoints)
    local spent=sformat(tr("Lv. %d   ·   %d/%d spent   ·   %d RUB","Cấp %d   ·   Đã dùng %d/%d   ·   %d Rúp"),stats.level,stats.spentPoints,stats.totalMaxPoints,stats.rubles)
    local textW=telW-15*U
    local a=addTextC(root,label,telMid,cy-h*.14,fitSize(label,clampNum(h*.34,11,19),textW),{color=CREAM,font=fontTitle()})
    local b=addTextC(root,spent,telMid,cy+h*.21,fitSize(spent,clampNum(h*.27,10,15),textW,.60),{color=PALE,font=FONT_MONO})
    fitTextWidth(a,textW)
    fitTextWidth(b,textW)
    local zx=x+w-closeW-2*p-zoomW
    local weights={.20,.31,.20,.29}
    local zs={"−","100%","+","FIT"}
    local fns={
        function() Camera.zoomMapBy(-.12) end,
        function() if S.camera then applyCamera(S.camera.x,S.camera.y,1,true) end end,
        function() Camera.zoomMapBy(.12) end,
        function() S.inspectorOpen=false;S.selectedId=nil;UI.focusBranch("all") end,
    }
    for i=1,4 do
        local bw=weights[i]*zoomW
        local _, lab = layoutButton(root,zx+bw*.5,cy,bw-2*U,h*.70,zs[i],false,fns[i],nil,"button_click")
        if i==2 then
            S.zoomLabel=lab
            if S.graphView then S.graphView.zoomText=lab end
        end
        zx=zx+bw
    end
    if S.zoomLabel then
        local z=S.camera and S.camera.zoom or 1
        S.zoomLabel.text=sformat("%d%%",floor(0.5+100*z))
    end
    layoutButton(root,x+w-closeW*.5-p,cy,closeW,h*.82,"X",false,function() UI.close() end,nil,"button_menu")
end

local function drawFocusBar(root, x, y, w, h, U, readyCount)
    local barH, gap = h - 1, max(4, 6 * U)
    local cy = y + h * 0.5
    local filterW = w * 0.23
    local leftW = w - gap * 2 - filterW
    local allW = leftW * 0.12
    local fourW = (leftW - allW - gap * 4) / 4
    layoutButton(root, x + allW * 0.5, cy, allW, barH, tr("ALL", "TẤT CẢ"), S.activeTree == "all",
        function() UI.focusBranch("all") end, nil, "button_interface")
    for i = 1, #Data.GRAPH.lanes do
        local l = Data.GRAPH.lanes[i]
        local id = l.id
        local name = SHORT_TREE[id]
        local color = LANE_ACCENTS[i]
        -- Branch progress (learned / total) when the tab has room for it.
        local label = tr(name[1], name[2])
        local total = S.laneTotal and S.laneTotal[id]
        if total and fourW >= 150 then
            label = sformat("%s  %d/%d", label, (S.laneOwned and S.laneOwned[id]) or 0, total)
        end
        layoutButton(root, x + allW + (i - 0.5) * fourW + i * gap, cy, fourW, barH,
            label, S.activeTree == id, function() UI.focusBranch(id) end,
            { color[1], color[2], color[3], 0.67 }, "button_interface")
    end
    local modes = { "all", "ready", "owned" }
    local rdEn = sformat("READY (%d)", readyCount or 0)
    local rdVi = sformat("SẴN SÀNG (%d)", readyCount or 0)
    local texts = { { "ALL", "TẤT CẢ" }, { rdEn, rdVi }, { "OWNED", "ĐÃ HỌC" } }
    local fw = (filterW - gap * 2) / 3
    for i = 1, #modes do
        local mode, labels = modes[i], texts[i]
        local fx = x + leftW + gap * 2 + (i - 1) * (fw + gap) + fw * 0.5
        layoutButton(root, fx, cy, fw, barH, tr(labels[1], labels[2]), S.filterMode == mode,
            function() UI.setFilter(mode) end, nil, "button_click")
    end
end

local function drawInspector(root, x0, y0, w, h, U, snap, compactHeader)
    local bg = display.newRect(root, x0 + w * 0.5, y0 + h * 0.5, w, h)
    bg:setFillColor(1, 1, 1, 0)
    bg.strokeWidth = 0
    bg:setStrokeColor(0.36, 0.24, 0.10, 0.55)

    local disp = nodeDisplayFor(S.selectedId, snap) or Logic.getNodeDisplay(S.selectedId)
    if not disp then return end
    local stats = (snap and snap.stats) or Logic.getHeroStats()

    -- Fixed action buttons at bottom of inspector
    local btnH = S.m.mobile and 48 or clampNum(48 * U, 33, 58)
    local btnY = y0 + h - btnH * 0.5 - 8 * U
    local btnW = (w - 22 * U) * 0.5

    local learnLbl = (disp.curRank >= disp.maxRank) and tr("MAXED", "TỐI ĐA")
        or ((disp.curRank == 0) and sformat(tr("UNLOCK (%d PT)", "HỌC (%d Đ)"), disp.cost) or sformat(tr("UPGRADE (%d PT)", "NÂNG (%d Đ)"), disp.cost))
    local learnBtn=addVanillaButton(root, x0 + 8 * U + btnW * 0.5, btnY, btnW, btnH, learnLbl, disp.canLearn and "green" or "off", function()
        performLearn(disp.id)
    end, clampNum(18.5 * U, 11, 22), nil, U, false)

    learnBtn._wpoAction='learn'
    learnBtn._wpoOwnRender=true
    local refCostLbl = stats.isFreeRespecZone and tr("REFUND (FREE)", "HOÀN (0 RUB)") or sformat(tr("REFUND (%d)", "HOÀN (%d)"), stats.singleRefundRub)
    local refundBtn=addVanillaButton(root, x0 + w - 8 * U - btnW * 0.5, btnY, btnW, btnH, refCostLbl, disp.canRefund and "beige" or "off", function()
        performRefund(disp.id)
    end, clampNum(18.5 * U, 11, 22), nil, U, false)

    refundBtn._wpoAction='refund'
    refundBtn._wpoOwnRender=true
    -- Scrollable inspector body above action buttons
    local bodyH = max(1, h - btnH - (compactHeader and 15 or (S.m.mobile and 26 or 22)) * U)
    local bodyTop = compactHeader and (2 * U) or (4 * U)
    local pad = 10 * U
    local textW = w - pad * 2 - 26 * U
    local lines = {}

    local section=tr("FIELD NOTES","HỒ SƠ")
    local function pushLine(txt, size, color, font)
        lines[#lines + 1] = { txt = txt, size = size, color = color or INK, font = font or FONT_BODY, section=section }
    end

    section=tr("Effect","Hiệu ứng")
    pushLine(tr("Current: ", "Hiện tại: ") .. disp.curEffectText, clampNum(23 * U, 13.5, 26), disp.curRank > 0 and GOOD or INK, FONT_BODY)
    if disp.curRank < disp.maxRank then
        pushLine(tr("Next: ", "Tiếp theo: ") .. disp.nextEffectText, clampNum(23 * U, 13.5, 26), INK, FONT_BODY)
    end
    section=tr("Requirements","Điều kiện")
    pushLine(sformat(tr("Rank %d / %d  |  Cost: %d PT%s", "Cấp %d / %d  |  Tốn: %d Điểm%s"),
        disp.curRank, disp.maxRank, disp.cost, disp.nextReqLevel and sformat(tr("  |  Req Lv.%d", "  |  Cần Cấp %d"), disp.nextReqLevel) or ""),
        clampNum(22 * U, 13, 25), MUTE, FONT_MONO)
    if disp.lockReason and disp.curRank < disp.maxRank then
        pushLine(tr("Status: ", "Trạng thái: ") .. disp.lockReason, clampNum(22 * U, 13, 25), disp.canLearn and GOOD or BAD, FONT_MONO)
    end

    if #disp.prereqStatus > 0 then
        local modeTxt = (disp.prereqMode == "any") and tr("Prerequisites (Any):", "Điều kiện (1 trong):") or tr("Prerequisites (All):", "Điều kiện (Tất cả):")
        pushLine(modeTxt, clampNum(22 * U, 13, 25), INK, fontTitle())
        for i = 1, #disp.prereqStatus do
            local pr = disp.prereqStatus[i]
            pushLine(sformat("  %s %s (Rank %d/%d)", pr.ok and "[OK]" or "[X]", pr.name, pr.have, pr.need), clampNum(21 * U, 12, 24), pr.ok and GOOD or BAD, FONT_MONO)
        end
    end
    section=tr("Ranks","Các bậc")
    for i = 1, #disp.allRanksText do
        pushLine("  " .. disp.allRanksText[i], clampNum(21 * U, 12, 24), (i <= disp.curRank) and GOOD or INK, FONT_BODY)
    end
    section=tr("Synergy","Cộng hưởng")
    if disp.synergyText then
        pushLine(tr("Synergy: ", "Cộng hưởng: ") .. disp.synergyText, clampNum(21 * U, 12, 24), { 0.16, 0.30, 0.48 }, FONT_BODY)
    end
    if S.statusMsg ~= "" then
        pushLine(S.statusMsg, clampNum(22 * U, 13, 25), S.statusBad and BAD or GOOD, FONT_MONO)
    end

    -- Estimate content height cleanly
    local showcaseH = compactHeader and 0 or clampNum(92 * U, 58, 109)
    local estH = showcaseH + (compactHeader and 8 or 14) * U
    for i = 1, #lines do
        local ln = lines[i]
        local charsPerLine = max(16, floor(textW / max(5, ln.size * 0.56)))
        local wrappedLines = max(1, math.ceil(#ln.txt / charsPerLine))
        estH = estH + wrappedLines * (ln.size * 1.32) + 5 * U
    end

    local scroller = createVerticalScroller(root, x0 + w * 0.5, y0 + bodyTop + bodyH * 0.5, w, bodyH, estH + 16 * U, "insp", U)
    S.inspScrollCtrl = scroller
    local inner = scroller.inner

    local cursorY = 6 * U
    if not compactHeader then
        local topY = 12 * U
        local medSz = clampNum(84 * U, 52, 102)
        local medX = -w * 0.5 + pad + medSz * 0.5
        local medY = topY + medSz * 0.5
        local lane = Data.GRAPH.laneById[disp.tree]
        drawDie(inner, medX, medY, medSz, disp, false, LANE_ACCENTS[lane.index])

        local titleX = -w * 0.5 + pad + medSz + 14 * U
        local titleW = w - pad * 2 - medSz - 16 * U
        local title = addText(inner, disp.name, titleX, topY + 6 * U, clampNum(28 * U, 16, 32),
            { font = fontTitle(), color = INK, width = titleW })
        local tierY = topY + max(34 * U, textLocalH(title,20) + 9 * U)
        local tierBadge = sformat(tr("Tier %d · %s", "Bậc %d · %s"), disp.tier, disp.tier == 4 and tr("Keystone", "Tuyệt kỹ") or tr("Perk", "Kỹ năng"))
        addText(inner, tierBadge, titleX, tierY, clampNum(22 * U, 13, 25), { font = FONT_MONO, color = MUTE })

        cursorY = max(showcaseH + 6 * U, tierY + 29 * U)
        local divider=newVanillaImage(inner,"image/texture/dotted_line.png",0,cursorY-1,textW,2*U)
        if divider then divider:setFillColor(.22,.15,.09,.60) end
    end
    local idx=1
    local xLeft=-w*.5+pad+9*U
    while idx<=#lines do
        local key=lines[idx].section
        local cardY=cursorY
        local card=newWorldLayer(inner)
        local headSize = compactHeader and 9.5 or clampNum(18*U,12,20)
        local head=addText(card,key,xLeft,cardY+(compactHeader and 0.5*U or 6*U),headSize,{color=INK,font=fontTitle()})
        if compactHeader then
            cursorY=cardY+textLocalH(head,11*U)+1.2*U
        else
            cursorY=cursorY+textLocalH(head,14*U)+11*U
        end
        while idx<=#lines and lines[idx].section==key do
            local ln=lines[idx]
            if compactHeader then
                local sz=fitSize(ln.txt,clampNum(ln.size*.55,9,10.5),textW,.60)
                local tObj=addText(card,ln.txt,xLeft,cursorY,sz,{font=ln.font,color=ln.color})
                fitTextWidth(tObj,textW)
                cursorY=cursorY+textLocalH(tObj,sz*1.4)+1.2*U
            else
                local tObj=addText(card,ln.txt,xLeft,cursorY,ln.size,{font=ln.font,color=ln.color,width=textW})
                cursorY=cursorY+textLocalH(tObj,ln.size*1.4)+5*U
            end
            idx=idx+1
        end
        if compactHeader then
            local ch=cursorY-cardY
            local div=newVanillaImage(card,"image/texture/dotted_line.png",-5*U,cardY+ch,textW,1.6*U)
            if div then div:setFillColor(.22,.15,.08,.38) end
            cursorY=cardY+ch+2.5*U
        else
            local ch=cursorY-cardY+3*U
            local div=newVanillaImage(card,"image/texture/dotted_line.png",-5*U,cardY+ch,textW,2.3*U)
            if div then div:setFillColor(.22,.15,.08,.55) end
            cursorY=cardY+ch+7*U
        end
    end
    -- Last text clears the mask and pinned actions even on the short phone sheet.
    local tailPad = compactHeader and 6 or (S.m.mobile and 30 or 16)
    scroller.setContentHeight(cursorY+tailPad*U)
    scroller.bringBarsToFront()
end

local function openConfirm(kind, title, text, confirmLabel, onConfirm, confirmSound)
    S.scrollOffsets.confirm = 0
    S.confirmDialog = {
        kind = kind, title = title, text = text,
        confirmLabel = confirmLabel or tr("OK", "ĐỒNG Ý"),
        cancelLabel = tr("CANCEL", "HỦY"),
        onConfirm = onConfirm, confirmSound = confirmSound or "button_coin",
    }
    S.confirmUninstall, S.confirmFullRespec, S.confirmBranch = false, false, nil
end

local function cancelConfirm()
    if not S.confirmDialog then return false end
    S.confirmDialog = nil
    playSound("button_menu")
    if S.isOpen then UI.render() end
    return true
end

local function acceptConfirm()
    local d = S.confirmDialog
    if not d then return false end
    S.confirmDialog = nil
    if type(d.onConfirm) == "function" then d.onConfirm() end
    playSound(d.confirmSound or "button_coin")
    if S.isOpen then UI.render() end
    return true
end

local function drawFooter(root, x0, y0, w, h, stats, U, grid)
    local gap = 5 * U
    local by = y0 + h * 0.5
    local bh = h * 0.86

    -- Compact action strip: full respec, three saved loadouts, save and uninstall.
    local loadouts = Logic.getLoadouts()
    local weights = { 1.24, 1.22, .97, .97, .97, .78, 1.38 }
    local totalWt = 0
    for i = 1, #weights do totalWt = totalWt + weights[i] end
    local usable = w - gap * (#weights - 1)

    local cx = x0
    local function nextSlot(idx, lbl, style, fn, snd)
        local bw = usable * (weights[idx] / totalWt)
        if grid then
            local col=(idx-1)%grid.cols
            local row=floor((idx-1)/grid.cols)
            bw=(w-(grid.cols-1)*4)/grid.cols
            local b=addVanillaButton(root,x0+col*(bw+4)+bw*.5,y0+row*52+24,bw,48,lbl,style,fn,15,grid.ctrl,1,snd)
            b._wpoAction=({'respecTree','respecAll','loadoutA','loadoutB','loadoutC','save','uninstall'})[idx]
            return
        end
        local b = addVanillaButton(root, cx + bw * 0.5, by, bw, bh, lbl, style, fn, clampNum(21 * U, 11, 25), nil, U, snd)
        b._wpoAction=({'respecTree','respecAll','loadoutA','loadoutB','loadoutC','save','uninstall'})[idx]
        cx = cx + bw + gap
    end

    local branchId=S.activeTree~="all" and S.activeTree or nil
    local branchLabel=tr("RESPEC TREE","TẨY NHÁNH")
    nextSlot(1,branchLabel,not branchId and "off" or "beige",function()
        if not branchId then
            S.statusMsg=tr("Choose a branch first","Chọn một nhánh trước")
            S.statusBad=true
            return
        end
        local lane=Data.GRAPH.laneById[branchId]
        local branchName=tr(lane.name.en,lane.name.vi)
        local costStr=stats.isFreeRespecZone and tr("FREE","MIỄN PHÍ") or sformat(tr("%d RUB","%d RÚP"),stats.fullRespecRub)
        openConfirm("branchRespec", tr("Respec Branch","Tẩy nhánh"),
            sformat(tr("Refund all learned perks in %s? Cost: %s.","Hoàn lại mọi kỹ năng đã học trong %s? Chi phí: %s."),branchName,costStr),
            tr("RESPEC","TẨY"), function()
                local ok,msg=Logic.respecTree(branchId)
                S.statusMsg=msg;S.statusBad=not ok
            end, "button_coin")
    end, "button_click")

    local fullLbl = stats.isFreeRespecZone and tr("FULL RESPEC", "TẨY TOÀN BỘ") or sformat(tr("RESPEC (%d)", "TẨY (%d)"), stats.fullRespecRub)
    nextSlot(2, fullLbl, "beige", function()
        local costStr=stats.isFreeRespecZone and tr("FREE","MIỄN PHÍ") or sformat(tr("%d RUB","%d RÚP"),stats.fullRespecRub)
        openConfirm("fullRespec", tr("Full Respec","Tẩy toàn bộ"),
            sformat(tr("Refund all learned perks across every branch? Cost: %s.","Hoàn lại toàn bộ kỹ năng đã học ở mọi nhánh? Chi phí: %s."),costStr),
            tr("RESPEC","TẨY"), function()
                local ok, msg = Logic.respecTree(nil)
                S.statusMsg = msg; S.statusBad = not ok
            end, "button_coin")
    end, "button_click")

    for slot = 1, 3 do
        local ld = loadouts[slot]
        local tag = string.char(64 + slot)
        local lbl = S.saveLoadoutMode
            and sformat(tr("SAVE %s", "LƯU %s"), tag)
            or sformat(tr("LOADOUT %s (%d)", "BỘ %s (%d)"), tag, ld.points)
        local slotSnd = S.saveLoadoutMode and "button_backpack" or "put_on"
        nextSlot(2 + slot, lbl, S.saveLoadoutMode and "green" or "beige", function()
            if S.saveLoadoutMode then
                S.saveLoadoutMode = false
                local ok, msg = Logic.saveLoadout(slot)
                S.statusMsg = msg; S.statusBad = not ok
            else
                local ok, msg = Logic.applyLoadout(slot)
                S.statusMsg = msg; S.statusBad = not ok
            end
        end, slotSnd)
    end

    nextSlot(6, S.saveLoadoutMode and tr("CANCEL", "HỦY") or tr("SAVE", "LƯU BỘ"), S.saveLoadoutMode and "red" or "beige", function()
        S.saveLoadoutMode = not S.saveLoadoutMode
        S.statusMsg = S.saveLoadoutMode and tr("Pick Loadout A / B / C to overwrite", "Chọn Bộ A / B / C để lưu") or ""
        S.statusBad = false
    end, "button_click")

    local uninstLbl = tr("SAFE UNINSTALL", "GỠ MOD AN TOÀN")
    nextSlot(7, uninstLbl, "beige", function()
        openConfirm("uninstall", tr("Safe Uninstall","Gỡ mod an toàn"),
            tr("Refund all wpo_ specialization perks and strip them from your save? This does not disable the mod.","Hoàn lại toàn bộ kỹ năng chuyên môn wpo_ và xóa khỏi file lưu? Thao tác này không tắt mod."),
            tr("UNINSTALL","GỠ"), function()
                local ok, msg = Logic.prepareSafeUninstall()
                S.statusMsg = msg; S.statusBad = not ok
            end, "button_coin")
    end, "button_click")
end


-- Touch and tap are separate event families in Solar2D. Keeping a real
-- display hit target above the native map (under our controls) also blocks
-- taps on margins and separate mouse events; do not trap the system Back.
local function modalInput() return true end
local function modalMouse(e)
    if S.modalWheel then S.modalWheel(e) end
    return true
end
local function removeTapTail()
    local previous=S.tapTail
    S.tapTail=nil
    if previous and previous.removeSelf then previous:removeSelf() end
end
local function guardCloseTap(pos)
    removeTapTail()
    if not pos or not timer or not timer.performWithDelay then return end
    -- A native tap may be synthesized after our X's ended callback already
    -- removed the tree. Consume *that tap*, not the next deliberate touch.
    local st=display.getCurrentStage()
    local x,y=st:contentToLocal(pos.x,pos.y)
    local reach=math.max(12,18*((S.m and S.m.dp) or 1))
    local r=display.newRect(st,x,y,reach*2/math.max(.001,math.abs(st.xScale or 1)),
                                       reach*2/math.max(.001,math.abs(st.yScale or 1)))
    r.isVisible,r.isHitTestable=false,true
    r._wpoTapTail=true
    S.tapTail=r
    r:addEventListener("touch",function(e)
        if e.phase=="began" and S.tapTail==r then removeTapTail() end
        return false
    end)
    r:addEventListener("tap",function(e)
        if S.tapTail~=r then return false end
        local same=e.x and e.y and (e.x-pos.x)^2+(e.y-pos.y)^2<=reach*reach
        removeTapTail()
        return same==true
    end)
    timer.performWithDelay(550,function() if S.tapTail==r then removeTapTail() end end)
end
local function keepModalFront()
    local group=S.modalMount
    if not group or not S.isOpen then return end
    local stage=display.getCurrentStage()
    if stage and stage.numChildren and stage[stage.numChildren]~=group then group:toFront() end
    -- Some host UI layouts translate/scale their stage. Layout is defined in
    -- global content units. With parent linear R*S the inverse is S^-1*R^-1;
    -- compose it in two groups, rather than applying R^-1*S^-1 by mistake.
    if stage and stage.contentToLocal then
        local ox,oy=stage:contentToLocal(0,0)
        local xs,ys=stage.xScale or 1,stage.yScale or 1
        if xs~=0 and ys~=0 then
            -- Write only on change: each write invalidates the whole modal's
            -- transforms, and this runs every frame while the tree is open.
            if group.x~=ox or group.y~=oy then group.x,group.y=ox,oy end
            local ix,iy=1/xs,1/ys
            if group.xScale~=ix or group.yScale~=iy then group.xScale,group.yScale=ix,iy end
            local rot=-(stage.rotation or 0)
            if S.rootGroup and S.rootGroup.rotation~=rot then S.rootGroup.rotation=rot end
        end
    end
    local v = S.graphView
    if S.motion and v then
        local sc = v.world.xScale
        updateZoomLOD(v, Camera.bound(v, sc / v.base), sc)
    end
    if S.inertia then Camera.stepInertia() end
    -- Deferred captions are built only while the map is still, so a pan,
    -- pinch or glide never pays for them.
    if Atlas.world and Atlas.world.pending and not S.motion and not S.inertia
        and not (v and v.touching) then Atlas.pump(2) end
end
local function unmount()
    local group=S.modalMount or S.rootGroup
    S.modalMount=nil
    if group and group.removeSelf then group:removeSelf() end
end
local function paintMapFrame(root, cx, cy, w, h, U)
    local m = S.m
    local dim = display.newRect(root, m.viewLeft+m.SW*.5, m.viewTop+m.SH*.5, m.SW + 2, m.SH + 2)
    dim:setFillColor(.12,.08,.045,.96)
    dim._wpoModalShield=true
    dim.isHitTestable=true
    dim:addEventListener("touch",modalInput)
    dim:addEventListener("tap",modalInput)
    dim:addEventListener("mouse",modalMouse)
    local leather=newVanillaImage(root,"image/texture/bg_net.jpg",cx,cy,w,h)
    if leather then leather:setFillColor(.79,.74,.60,1) end
    plate(root,cx,cy,w-2,h-2,2,{.15,.12,.08,.28},{.42,.33,.21,1})
    local edgeT=clampNum(13*U,7,15)
    local info={{cx,cy-h*.5+edgeT*.5,w,0,-1},{cx,cy+h*.5-edgeT*.5,w,0,1},
        {cx-w*.5+edgeT*.5,cy,h,90,1},{cx+w*.5-edgeT*.5,cy,h,-90,1}}
    for i=1,#info do
        local d=info[i]
        local e=newVanillaImage(root,"image/texture/edge_leather.png",d[1],d[2],d[3],edgeT)
        if e then e.rotation=d[4];e.yScale=d[5] end
    end

    local size = clampNum(31 * U, 19, 35)
    local corners = { { -1, -1, 0 }, { 1, -1, 90 }, { 1, 1, 180 }, { -1, 1, -90 } }
    for i = 1, #corners do
        local c = corners[i]
        local o = newVanillaImage(root, "image/interface/leather_corner.png",
            cx + c[1] * (w - size) * 0.5, cy + c[2] * (h - size) * 0.5, size, size)
        if o then o.rotation = c[3]; o.alpha = 0.84 end
    end
end

local function paintInspector(root, x, y, w, h, U, snap)
    local titleH = S.m.mobile and 48 or clampNum(33 * U, 24, 38)
    local compactHeader = (S.m.mobile and h < 340)
    local fill = plate(root, x + w * 0.5, y + h * 0.5, w, h, 8,
        { 0.79, 0.71, 0.54, 1 }, { 0.96, 0.85, 0.60, 1 })
    fill:addEventListener("touch", function() return true end)
    local paper = newVanillaImage(root,"image/texture/bg_paper_light.jpg",x+w*.5,y+h*.5,w-3,h-3)
    if paper then paper.alpha=.93 end
    local edge=newVanillaImage(root,"image/texture/edge_paper_wide.png",x+w*.5,y+max(4,8*U),w-2,max(8,16*U))
    if edge then edge.alpha=.55 end
    local band=newVanillaImage(root,"image/interface/bg/name_bg.png",x+w*.5,y+titleH*.5,w,titleH)
    if band then band:setFillColor(.25,.18,.10,compactHeader and .18 or .96) end
    local closeW=S.m.mobile and 48 or 26
    local disp = compactHeader and (nodeDisplayFor(S.selectedId, snap) or Logic.getNodeDisplay(S.selectedId)) or nil
    if disp then
        local lane = Data.GRAPH.laneById[disp.tree]
        drawDie(root, x + 23, y + titleH * 0.5, 36, disp, false, LANE_ACCENTS[lane.index])
        local tx = x + 46
        local tw = max(40, w - 52 - closeW)
        local tHead = addText(root, disp.name, tx, y + titleH * 0.31, fitSize(disp.name,14,tw),
            { ay = 0.5, color = INK, font = fontTitle() })
        fitTextWidth(tHead,tw)
        local tSub = addText(root, sformat(tr("Tier %d · Rank %d/%d", "Bậc %d · Cấp %d/%d"), disp.tier, disp.curRank, disp.maxRank),
            tx, y + titleH * 0.72, 11, { ay = 0.5, color = MUTE, font = FONT_MONO })
        fitTextWidth(tSub,tw)
    else
        -- The native ribbon is transparent at its ends. Keep ink legible on paper.
        addText(root,tr("Skill","Kỹ năng"),x+12*U,y+titleH*.5,clampNum(titleH*.47,13,22),
            {ay=.5,color=INK,font=fontTitle()})
    end
    local closeBtn=layoutButton(root, x+w-closeW*.5-2, y+titleH*.5, closeW, S.m.mobile and titleH or titleH-5, "›", false, function()
        S.inspectorOpen = false
        UI.render()
    end, nil, "button_menu")
    closeBtn._wpoAction='drawerBack'
    drawInspector(root, x + 3, y + titleH + 2, w - 6, h - titleH - 5, U, snap, compactHeader)
end

local function drawConfirmDialog(root, m)
    local d = S.confirmDialog
    if not d then return end
    local dp = (m.mobile and m.dp) or 1
    local SWK = m.safeW or m.SW
    local SHK = m.safeH or m.SH
    -- Native dialog layer: blocking black default rect (SW*1.4 x SH), alpha .75.
    local scrim = display.newRect(root, m.viewLeft + m.SW * 0.5, m.viewTop + m.SH * 0.5, m.SW * 1.4, m.SH)
    scrim:setFillColor(0, 0, 0, 0.75)
    scrim.isHitTestable = true
    scrim._wpoConfirmScrim = true
    local function swallow() return true end
    scrim:addEventListener("touch", swallow)
    scrim:addEventListener("tap", swallow)
    scrim:addEventListener("mouse", swallow)

    local cardW = SWK * 0.65
    local titleW = SWK * 0.55
    local titleFont = SHK * 0.055
    local textFont = SHK * 0.038
    local btnFont = max(10, SHK * 0.042)
    local lineW = cardW * 0.95
    local lineH = max(1, SHK * 0.0035)
    local contH = SHK * 0.55
    local pad = SHK * 0.025

    local dlg = display.newGroup()
    root:insert(dlg)
    dlg.x, dlg.y = m.safeCx, m.safeCy

    local titleProbe = addTextC(dlg, d.title or "", 0, 0, titleFont,
        { font = fontTitle(), color = { 0, 0, 0 }, width = titleW })
    local textProbe = addTextC(dlg, d.text or "", 0, 0, textFont,
        { font = FONT_BODY, color = { 0, 0, 0 }, width = cardW * 0.9 })
    local titleH = max(titleFont, textLocalH(titleProbe, titleFont * 1.2))
    local textH = max(textFont, textLocalH(textProbe, textFont * 1.2))
    if titleProbe then titleProbe:removeSelf() end
    if textProbe then textProbe:removeSelf() end

    local midH = min(contH, max(textH, SHK * 0.07))
    local h = titleH + midH + pad + SHK * 0.18
    local btnW = max(SWK * 0.2, 96 * dp)
    local btnH = max(SHK * 0.08, 48 * dp)
    local btnY = h * 0.5 - max(SHK * 0.065, btnH * 0.5 + pad)

    local card = display.newRoundedRect(dlg, 0, 0, cardW, h, max(3, 6 * dp))
    card:setFillColor(1.0, 0.9, 0.8, 1)
    card.strokeWidth = max(1.5, 2 * dp)
    card:setStrokeColor(0.36, 0.24, 0.10, 0.9)
    local paper = newVanillaImage(dlg, "image/texture/bg_paper.jpg", 0, 0, cardW - 4, h - 4)
    if paper then paper:setFillColor(1.0, 0.9, 0.8, 1); paper.alpha = 0.34 end
    local paperEdge = newVanillaImage(dlg, "image/texture/edge_paper_wide.png", 0, -h * 0.5 + max(3, 5 * dp), cardW - 6, max(7, 13 * dp))
    if paperEdge then paperEdge.alpha = 0.55 end

    local topY = -h * 0.5
    local titleY = topY + titleH * 0.5 + pad
    local title = addTextC(dlg, d.title or "", 0, titleY, titleFont,
        { font = fontTitle(), color = { 0, 0, 0 }, width = titleW })
    fitTextWidth(title, titleW)

    local titleBottom = topY + titleH + pad
    local lineTopY = titleBottom + lineH * 0.5 + SHK * 0.02
    local lineTop = display.newRect(dlg, 0, lineTopY, lineW, lineH)
    lineTop:setFillColor(0, 0, 0, 0.9)
    local lineTopBottom = lineTopY + lineH * 0.5
    local scrollText = textH > contH
    local contY = lineTopBottom + contH * 0.5
    if scrollText then
        local ctrl = createVerticalScroller(dlg, 0, contY, cardW * 0.9, contH, textH + 2, "confirm", dp)
        addText(ctrl.inner, d.text or "", -(cardW * 0.9) * 0.5, 0, textFont,
            { font = FONT_BODY, color = { 0, 0, 0 }, width = cardW * 0.9 })
        ctrl.bringBarsToFront()
    else
        local bodyText = addTextC(dlg, d.text or "", 0, lineTopBottom + textH * 0.5 + SHK * 0.03, textFont,
            { font = FONT_BODY, color = { 0, 0, 0 }, width = cardW * 0.9 })
        fitTextWidth(bodyText, cardW * 0.9)
    end
    local lineBottom = display.newRect(dlg, 0, contY + contH * 0.5 + lineH * 0.5, lineW, lineH)
    lineBottom:setFillColor(0, 0, 0, 0.9)
    lineBottom.isVisible = scrollText

    local cancelBtn = addVanillaButton(dlg, -cardW * 0.45 + btnW * 0.5, btnY, btnW, btnH,
        d.cancelLabel or tr("CANCEL", "HỦY"), "confirm", function() cancelConfirm() end,
        btnFont, nil, dp, false)
    cancelBtn._wpoAction = "confirmCancel"
    cancelBtn._wpoOwnRender = true
    local okBtn = addVanillaButton(dlg, cardW * 0.45 - btnW * 0.5, btnY, btnW, btnH,
        d.confirmLabel or tr("OK", "ĐỒNG Ý"), "confirm", function() acceptConfirm() end,
        btnFont, nil, dp, false)
    okBtn._wpoAction = "confirmOk"
    okBtn._wpoOwnRender = true
end

local function showStatus(root, x, y, w, h)
    if S.statusMsg == "" then return end
    plate(root, x + w * 0.5, y + h * 0.5, w, h, 5, { 0.06, 0.08, 0.10, 0.94 })
    addTextC(root, S.statusMsg,
        x + w * 0.5, y + h * 0.5, fitSize(S.statusMsg, 12, w - 14, 0.55),
        { color = S.statusBad and { 1, 0.69, 0.56 } or READY, font = FONT_MONO })
end

-- Mobile chrome lives in dp-space; graph input and camera stay in Solar2D
-- content coordinates. Keep the padded touch targets at every zoom level.
local function mobileBack()
    if S.confirmDialog then return cancelConfirm() end
    if S.menuPage then S.menuPage=nil;playSound("button_menu");UI.render();return true end
    if S.inspectorOpen then S.inspectorOpen=false;playSound("button_menu");UI.render();return true end
    if S.isOpen then playSound("button_menu");UI.close();return true end
    return false
end

local function phoneButton(layer,x,y,w,h,text,active,fn,key,snd)
    local b,lab=layoutButton(layer,x,y,w,h,text,active,fn,nil,snd)
    b._wpoAction=key
    return b,lab
end

local function drawMobileMenu(layer,w,h,page,stats)
    local gap=4
    local nav=math.min(48,h*.33)
    local tabs={{"branch",tr("Branches","Nhánh")},{"filter",tr("Filter","Bộ lọc")},{"build",tr("Builds","Bộ kỹ năng")}}
    for i=1,#tabs do
        local tab,label=tabs[i][1],tabs[i][2]
        local bw=(w-gap*2)/3
        phoneButton(layer,(i-.5)*bw+(i-1)*gap,nav*.5,bw,nav,label,tab==page,
            function() S.menuPage=tab;UI.render() end,"page:"..tab,"button_interface")
    end
    local choices=page=="branch" and 5 or (page=="filter" and 3 or 7)
    local cols=max(1,min(4,floor((w-12)/101)))
    local rows=math.ceil(choices/cols)
    local avail=max(1,h-nav-gap)
    local ctrl=createVerticalScroller(layer,w*.5,nav+gap+avail*.5,w,avail,rows*52+4,"mobile:"..page,1)
    local left=-w*.5+3
    local gridW=w-18
    local cell=(gridW-(cols-1)*gap)/cols
    if page=="build" then
        drawFooter(ctrl.inner,left,2,gridW,48,stats,1,{cols=cols,ctrl=ctrl})
        ctrl.bringBarsToFront()
        return
    end
    local filters={"all","ready","owned"}
    local fNames={tr("All","Tất cả"),tr("Ready","Sẵn sàng"),tr("Owned","Đã học")}
    for i=1,choices do
        local id,label,sel
        if page=="branch" then
            id=i==1 and "all" or Data.GRAPH.lanes[i-1].id
            local name=SHORT_TREE[id]
            label=name and tr(name[1],name[2]) or tr("All branches","Tất cả nhánh")
            local total=name and S.laneTotal and S.laneTotal[id]
            if total and cell>=150 then label=sformat("%s %d/%d",label,(S.laneOwned and S.laneOwned[id]) or 0,total) end
            sel=S.activeTree==id
        else
            id,label=filters[i],fNames[i]
            sel=S.filterMode==id
        end
        local function choose()
            S.menuPage=nil
            if page=="branch" then UI.focusBranch(id) else UI.setFilter(id) end
        end
        local b=addVanillaButton(ctrl.inner,left+((i-1)%cols)*(cell+gap)+cell*.5,
            26+floor((i-1)/cols)*52,cell,48,label,sel and "green" or "beige",choose,15,ctrl,1)
        b._wpoAction=page..":"..id
        b._wpoOwnRender=true
    end
    ctrl.bringBarsToFront()
end

local function mobileHud(root,m,snap,states,readyCount)
    local d=m.dp
    local w,h=m.safeW/d,m.safeH/d
    local ox,oy=m.safeLeft,m.safeTop
    local pad=min(6,w*.018,h*.018)
    local iw=w-2*pad
    local head,chipsH,foot=48,48,48
    local hud=display.newGroup();root:insert(hud)
    hud.x,hud.y,hud.xScale,hud.yScale=ox,oy,d,d
    -- Extremely small transient multi-window bounds (including rotation)
    -- cannot host usable controls. Keep the overlay safely closable instead.
    if iw<192 or h<158 then
        local bw=min(w,144)
        phoneButton(hud,w*.5,h*.5,bw,min(h,48),tr("Close tree","Đóng cây"),false,function() UI.close() end,"close","button_menu")
        return
    end
    local stats=(snap and snap.stats) or Logic.getHeroStats()
    local chipTop=pad+head+3
    local by=chipTop+chipsH+3
    local bh=h-2*pad-head-chipsH-foot-9
    local boxW,boxH=iw,bh
    local drawer=S.inspectorOpen and S.selectedId and Data.NODE_BY_ID[S.selectedId]
    local dx,dy,dw,dh=nil,0,0,0
    local sheet="none"
    if drawer and not S.menuPage then
        if iw>=470 and iw/bh>1.28 and bh>=150 then
            dw=min(400,max(215,iw*.36));dh=bh
            dx,dy=pad+iw-dw,by;boxW=iw-dw-4;sheet="side"
        else
            dw=iw;dh=min(420,max(180,bh*.52));dh=min(dh,bh)
            dx,dy=pad,by+bh-dh;boxH=max(1,bh-dh-4);sheet="bottom"
            if boxH<84 or dh<154 then
                dx,dy,dw,dh=pad,pad,iw,h-2*pad
                sheet="full";boxH=bh
            end
        end
    end
    -- Make touch menu modal: the map catcher must never handle touches
    -- through the paper background. Menu has its own independent scroll.
    if not S.menuPage then
        drawMapCanvas(root,ox+pad*d,oy+by*d,boxW*d,boxH*d,0,d,snap,states)
        hud:toFront()
    end
    local menu=S.menuPage
    local inner=display.newGroup()
    hud:insert(inner);inner.x,inner.y=pad+iw*.5,pad+24
    local avail=iw-52
    local compact=avail<360
    local left=-iw*.5
    local nameW=compact and 0 or min(285,avail*.38)
    if not compact then
        local band=newVanillaImage(inner,"image/interface/bg/name_bg.png",left+nameW*.5,0,nameW,45)
        if band then band:setFillColor(.30,.22,.13,1) end
        local lane=Data.GRAPH.laneById[S.activeTree]
        local short=SHORT_TREE[S.activeTree]
        local name=lane and tr(lane.name.en,lane.name.vi) or tr("Skills","Kỹ năng")
        if short and nameW<235 then name=tr(short[1],short[2]) end
        local headline=addText(inner,name,left+8,0,fitSize(name,19,nameW-16),{ay=.5,color=CREAM,font=fontTitle()})
        fitTextWidth(headline,nameW-16)
    end
    local cw=avail-nameW
    local cx=left+nameW+cw*.5
    local bg=newVanillaImage(inner,"image/interface/bg/currency_bg3.png",cx,0,cw,44)
    if not bg then plate(inner,cx,0,cw,44,3,RIM,COPPER) end
    local title=sformat(tr("%d skill points","%d điểm kỹ năng"),stats.availPoints)
    local info=sformat(tr("Lv. %d · %d/%d spent · %d RUB","Cấp %d · %d/%d đã dùng · %d Rúp"),stats.level,stats.spentPoints,stats.totalMaxPoints,stats.rubles)
    if cw<230 then
        info=sformat(tr("Lv.%d · %d/%d · %d RUB","C.%d · %d/%d · %d Rúp"),stats.level,stats.spentPoints,stats.totalMaxPoints,stats.rubles)
    end
    local t1=addTextC(inner,title,cx,-8,fitSize(title,16,cw-16),{color=CREAM,font=fontTitle()})
    local t2=addTextC(inner,info,cx,10,fitSize(info,13,cw-14,.60),{color=PALE,font=FONT_MONO})
    fitTextWidth(t1,cw-16)
    fitTextWidth(t2,cw-14)
    phoneButton(inner,iw*.5-24,0,48,48,"X",false,function() UI.close() end,"close","button_menu")
    -- Single-tap filter chips: native-height targets with live READY count.
    if not menu then
        local chipGap=4
        local chipCell=(iw-chipGap*2)/3
        local chipGroup=display.newGroup();hud:insert(chipGroup)
        chipGroup.x,chipGroup.y=pad,chipTop+chipsH*.5
        local chipData={
            {"all",tr("ALL","TẤT CẢ")},
            {"ready",sformat(tr("READY (%d)","SẴN SÀNG (%d)"),readyCount or 0)},
            {"owned",tr("OWNED","ĐÃ HỌC")},
        }
        for i=1,#chipData do
            local mode,label=chipData[i][1],chipData[i][2]
            local cb=layoutButton(chipGroup,
                (i-.5)*chipCell+(i-1)*chipGap,0,chipCell,chipsH,label,
                S.filterMode==mode,function() UI.setFilter(mode) end,nil,"button_click")
            cb._wpoAction="filter:"..mode
        end
    end
    local yb=h-pad-foot*.5
    if menu then
        local group=display.newGroup();hud:insert(group);group.x,group.y=pad,by
        local bg=plate(group,iw*.5,bh*.5,iw,bh,5,PARCH,COPPER)
        bg:addEventListener("touch",function() return true end)
        local menuPaper=newVanillaImage(group,"image/texture/bg_paper_light.jpg",iw*.5,bh*.5,iw-2,bh-2)
        if menuPaper then menuPaper.alpha=.90 end
        drawMobileMenu(group,iw,bh,menu,stats)
        phoneButton(hud,pad+iw*.5,yb,iw,foot,tr("Back to map","Về bản đồ"),false,mobileBack,"back","button_menu")
    else
        local actions={{"menu",tr("Menu","Menu"),function() S.menuPage="branch";UI.render() end},
            {"minus","-",function() if S.camera then applyCamera(S.camera.x,S.camera.y,S.camera.zoom/1.65,true) end end},
            {"fit","FIT",function() UI.focusBranch("all") end},
            {"plus","+",function() if S.camera then applyCamera(S.camera.x,S.camera.y,S.camera.zoom*1.65,true) end end}}
        if iw>=252 then table.insert(actions,3,{"one","100%",function() if S.camera then applyCamera(S.camera.x,S.camera.y,1,true) end end}) end
        local gap=min(4,max(0,(iw/#actions)-48))
        local bw=(iw-(#actions-1)*gap)/#actions
        for i=1,#actions do
            local e=actions[i]
            local b,lab=layoutButton(hud,pad+(i-.5)*bw+(i-1)*gap,yb,bw,foot,e[2],false,e[3],nil,"button_click")
            b._wpoAction=e[1]
            if e[1]=="one" then
                S.zoomLabel=lab
                if S.graphView then S.graphView.zoomText=lab end
                if lab and S.camera then lab.text=sformat("%d%%",floor(0.5+100*S.camera.zoom)) end
            end
        end
        if drawer then
            if sheet=="full" then
                local block=display.newRect(hud,w*.5,h*.5,w,h)
                block:setFillColor(.10,.08,.05,.96)
                block:addEventListener("touch",function() return true end)
            end
            paintInspector(hud,dx,dy,dw,dh,.83,snap)
        else
            if S.statusMsg~="" then showStatus(hud,pad+3,by+bh-23,iw-6,21) end
        end
    end
    S.mobileSheet=sheet
end

function Atlas.renderBody()
    local snap = fetchSnapshot()
    S.snapshot = snap
    local states = readGraphStates(snap)
    S.states = states
    local readyCount = 0
    local laneOwned, laneTotal = {}, {}
    for i = 1, #Data.NODES do
        local n = Data.NODES[i]
        local st = states[n.id]
        if st and st.canLearn then readyCount = readyCount + 1 end
        laneTotal[n.tree] = (laneTotal[n.tree] or 0) + 1
        if st and (st.curRank or 0) > 0 then laneOwned[n.tree] = (laneOwned[n.tree] or 0) + 1 end
    end
    S.readyCount, S.laneOwned, S.laneTotal = readyCount, laneOwned, laneTotal
    -- Fullscreen system modal: do not inherit a sibling mod's overlay
    -- transform, clipping rectangle, or the host game's HUD stacking order.
    local stage=display.getCurrentStage()
    local mount=display.newGroup()
    if mount.parent~=stage then stage:insert(mount) end
    local root=display.newGroup()
    mount:insert(root)
    S.rootGroup,S.modalMount=root,mount
    keepModalFront()
    local m = UI.getScreenMetrics()
    S.m = m
    if m.mobile then
        paintMapFrame(root,m.safeCx,m.safeCy,m.safeW,m.safeH,m.dp)
        mobileHud(root,m,snap,states,readyCount)
        if S.confirmDialog then drawConfirmDialog(root,m) end
        return
    end
    local u = m.U
    local w, h = floor(m.safeW * 0.962), floor(m.safeH * 0.962)
    paintMapFrame(root, m.safeCx, m.safeCy, w, h, u)
    local pad, gap = clampNum(12 * u, 7, 15), clampNum(6 * u, 4, 8)
    local x, y = m.safeCx - w * 0.5 + pad, m.safeCy - h * 0.5 + pad
    local iw, ih = w - 2 * pad, h - 2 * pad
    local headH = clampNum(68 * u, 36, 76)
    local pillsH = clampNum(43 * u, 26, 49)
    local footH = clampNum(48 * u, 29, 54)
    local bodyY = y + headH + pillsH + 2 * gap
    local bodyH = ih - headH - pillsH - footH - 3 * gap
    local stats = snap.stats
    local hasDrawer = S.inspectorOpen and S.selectedId and Data.NODE_BY_ID[S.selectedId]
    local drawerW = hasDrawer and max(144, iw * (m.isShort and 0.34 or 0.30)) or 0
    drawMapCanvas(root, x, bodyY, iw, bodyH, drawerW, u, snap, states)
    local lang = (Logic.isVietnamese() and "vi") or "en"
    local hk, reused = Atlas.section("header", root, Atlas.sig("h", lang, S.activeTree, stats.availPoints, stats.level,
        stats.spentPoints, stats.totalMaxPoints, stats.rubles, x, y, iw, headH, u), function(g)
        drawMapHeader(g, x, y, iw, headH, stats, u)
        return S.zoomLabel
    end)
    if reused and hk.extra then
        S.zoomLabel = hk.extra
        if S.graphView then S.graphView.zoomText = hk.extra end
        local ztxt = sformat("%d%%", floor(0.5 + 100 * (S.camera and S.camera.zoom or 1)))
        if hk.extra.text ~= ztxt then hk.extra.text = ztxt end
    end
    local counts = {}
    for i = 1, #Data.GRAPH.lanes do
        local id = Data.GRAPH.lanes[i].id
        counts[i] = (laneOwned[id] or 0) .. "/" .. (laneTotal[id] or 0)
    end
    Atlas.section("focus", root, Atlas.sig("f", lang, S.activeTree, S.filterMode, readyCount, table.concat(counts, ","),
        x, y + headH + gap, iw, pillsH, u), function(g)
        drawFocusBar(g, x, y + headH + gap, iw, pillsH, u, readyCount)
    end)
    local lo = Logic.getLoadouts()
    Atlas.section("footer", root, Atlas.sig("o", lang, S.activeTree, S.saveLoadoutMode, lo[1].points, lo[2].points,
        lo[3].points, stats.isFreeRespecZone, stats.fullRespecRub, stats.singleRefundRub, x, bodyY + bodyH + gap, iw, footH, u), function(g)
        drawFooter(g, x, bodyY + bodyH + gap, iw, footH, stats, u)
    end)
    if not hasDrawer then showStatus(root, x + 6, bodyY + bodyH - 25, iw - 12, 21) end
    if hasDrawer then paintInspector(root, x + iw - drawerW + 1, bodyY + 3, drawerW - 4, bodyH - 6, u, snap) end
    if type(display.newRoundedRect) == "function" then
        local tk, again = Atlas.section("tip", root, Atlas.sig("t", lang, u), function(g)
            buildHoverTip(g, u)
            return S.hoverTip
        end)
        if again and tk.extra then
            S.hoverTip = tk.extra
            tk.extra.isVisible = false
        end
    end
    if S.pointerX and S.pointerY then updateHover(S.pointerX, S.pointerY) end
    if S.confirmDialog then drawConfirmDialog(root, m) end
end

function UI.render()
    if not S.isOpen or not Data or not Logic then return end
    cancelMotion()
    if S.graphView and S.graphView.releaseInput then S.graphView.releaseInput() end
    releaseControls()
    S.hoverId, S.hoverTip, S.hoverRing, S.zoomLabel = nil, nil, nil, nil
    if type(display) ~= "table" or type(display.newGroup) ~= "function" then
        unmount()
        S.rootGroup, S.graphView, S.inspScrollCtrl = nil, nil, nil
        return
    end
    -- Park the cached atlas and chrome outside the modal while it is
    -- replaced. Everything returns to the new tree within this same call.
    local park = display.newGroup()
    park.isVisible = false
    local wc = Atlas.world
    if wc then
        if Atlas.alive(wc.group) then park:insert(wc.group) else Atlas.world = nil end
    end
    for name, k in pairs(Atlas.sections) do
        k.used = false
        if Atlas.alive(k.group) then park:insert(k.group) else Atlas.sections[name] = nil end
    end
    unmount()
    S.rootGroup, S.graphView, S.inspScrollCtrl = nil, nil, nil
    S.verticalScrollControls = {}
    local ok, err = pcall(Atlas.renderBody)
    -- Not shown this time (phone menu page): keep it, hidden, in the modal.
    wc = Atlas.world
    if wc and Atlas.alive(wc.group) and wc.group.parent == park then
        if ok and Atlas.alive(S.modalMount) then
            S.modalMount:insert(1, wc.group)
            wc.group.isVisible = false
        else
            Atlas.destroy()
        end
    end
    for name, k in pairs(Atlas.sections) do
        if not k.used then Atlas.sections[name] = nil end
    end
    park:removeSelf()
    if not ok then error(err, 0) end
end

function UI.focusBranch(branch)
    if not Data or (branch ~= "all" and not Data.GRAPH.laneById[branch]) then return false end
    S.activeTree = branch
    if S.isOpen then
        Camera.syncCameraFromWorld()
        S.confirmBranch=nil
        S.inspectorOpen=false
        S.selectedId=nil
        UI.render()
        Camera.focusView(branch, true)
    end
    return true
end

function UI.getCamera()
    local c = S.camera
    if not c then return nil end
    local v = S.graphView
    return {
        x = c.x, y = c.y, zoom = c.zoom, branch = S.activeTree, selected = S.selectedId,
        inspectorOpen = S.inspectorOpen == true, menuPage=S.menuPage, mobileSheet=S.mobileSheet,
        zoomMin=v and v.zoomMin, zoomMax=v and v.zoomMax, graphWidth = v and v.w, graphHeight = v and v.h,
        base=v and v.base, worldOversample=v and v.worldOversample,
        viewLeft = v and v.x, viewTop = v and v.y, scale = v and v.world.xScale,
        worldOffsetX = v and v.world.x, worldOffsetY = v and v.world.y,
    }
end

UI.getGraphView = UI.getCamera

function UI.setCamera(x, y, zoom, smooth)
    local c = S.camera
    if not c or not S.graphView then return false end
    if type(x) == "table" then
        x, y, zoom, smooth = x.x, x.y, x.zoom, y
    end
    x, y, zoom = tonumber(x or c.x), tonumber(y or c.y), tonumber(zoom or c.zoom)
    if not x or not y or not zoom or x ~= x or y ~= y or zoom ~= zoom then return false end
    applyCamera(x, y, zoom, smooth)
    return true
end

function UI.setGraphZoom(z)
    if not tonumber(z) then return false end
    return UI.setCamera(nil, nil, z, false)
end

function UI.open(branch)
    if type(system)=="table" and type(system.activate)=="function" then pcall(system.activate,"multitouch") end
    removeTapTail()
    local want = Data and Data.GRAPH.laneById[branch or ""] and branch or "all"
    pcall(Logic.reconcileSave)
    S.activeTree, S.camera, S.inspectorOpen, S.selectedId = want, nil, false, nil
    S.statusMsg, S.statusBad, S.confirmBranch = "", false, nil
    S.confirmDialog, S.confirmUninstall, S.confirmFullRespec, S.saveLoadoutMode = nil, false, false, false
    S.menuPage, S.mobileSheet, S.backArmed = nil, nil, nil
    S.hoverId, S.lastNodeTap, S.lastMapTap, S.inertia = nil, nil, nil, nil
    S.isOpen = true
    if not S.modalWatching and Runtime and Runtime.addEventListener then
        Runtime:addEventListener("enterFrame",keepModalFront);S.modalWatching=true
    end
    UI.render()
    if S.m and S.m.mobile then print("[WPO touch T2] modal open; full="..S.m.SW.."x"..S.m.SH.."; left="..S.m.viewLeft.."; safe="..S.m.safeLeft..","..S.m.safeTop..","..S.m.safeW..","..S.m.safeH) end
    if S.nextSelected then
        local queued = S.nextSelected
        S.nextSelected = nil
        UI.selectNode(queued)
    end
end

function UI.close()
    S.isOpen=false;S.menuPage=nil;S.mobileSheet=nil
    if S.modalWatching and Runtime and Runtime.removeEventListener then Runtime:removeEventListener("enterFrame",keepModalFront) end
    S.modalWatching=nil
    cancelMotion()
    S.confirmDialog, S.confirmUninstall, S.confirmFullRespec, S.saveLoadoutMode = nil, false, false, false
    S.lastNodeTap, S.lastMapTap = nil, nil
    if S.graphView and S.graphView.releaseInput then S.graphView.releaseInput() end
    releaseControls()
    Atlas.destroy()
    Atlas.sections = {}
    unmount()
    S.rootGroup, S.graphView, S.inspScrollCtrl = nil, nil, nil
    S.hoverId, S.hoverTip, S.hoverRing, S.zoomLabel, S.states, S.snapshot = nil, nil, nil, nil, nil, nil
    S.verticalScrollControls = {}
    guardCloseTap(S.buttonEnd)
end

function UI.toggle()
    if S.isOpen then UI.close() else UI.open() end
end

function UI.isOpen()
    return S.isOpen == true
end

function UI.selectNode(id)
    local nd = Data and Data.NODE_BY_ID[id]
    if not nd then return false end
    S.activeTree, S.selectedId, S.inspectorOpen = nd.tree, id, true
    S.scrollOffsets.insp = 0
    if S.isOpen then
        UI.render()
        Camera.focusPerk(Data.GRAPH.byId[id], true)
    else
        S.nextSelected = id
    end
    return true
end

function UI.setFilter(mode)
    if mode == "all" or mode == "ready" or mode == "owned" then
        S.filterMode = mode
        if S.isOpen then UI.render() end
    end
end

function UI.setSimulatedViewport(sw, sh, notch)
    if sw and sh then
        S.viewportOverride = { sw = sw, sh = sh, notch = notch or 0 }
    else
        S.viewportOverride = nil
    end
    if S.isOpen then
        local keep=S.inspectorOpen and S.selectedId
        if not keep then S.camera=nil end
        UI.render()
        if keep and S.graphView then Camera.focusPerk(Data.GRAPH.byId[keep],false) end
    end
end

local function applySkillsEntry()
    local m=type(_G.main)=="table" and _G.main
    local button=m and m.button
    local words=_G.strings
    if type(button)~="table" or type(button.getTable)~="function" or type(words)~="table" then return end
    local ok,def=pcall(button.getTable,button,"panel_perk")
    local row=ok and type(def)=="table" and type(def.obj)=="table" and def.obj[2]
    if type(row)~="table" or type(row.text)~="string" then return end
    local current,target=words.perks,words.skills
    -- Unknown locale/build or another mod's custom caption? Leave it alone.
    if type(current)~="string" or type(target)~="string" or target=="" then return end
    if row.text==current or row.text==S.skillsLabel then
        row.text=target
        S.skillsLabel=target
    end
end

local function shouldInterceptWin(arg1, arg2)
    local target = (type(arg2) == "table" or type(arg2) == "string") and arg2 or arg1
    local winId = (type(target) == "table" and target.id) or target
    return (winId == "perk_selection" or winId == "perk_list") and winId or nil
end

local function handlePerkIntercept()
    local m = type(_G.main) == "table" and _G.main or nil
    if m and type(m.cache) == "table" and type(m.cache.edit) == "function" then
        pcall(m.cache.edit, m.cache, "isNewPerkVote", false)
    end
    if m and type(m.interface) == "table" and type(m.interface.close) == "function" then
        pcall(m.interface.close, m.interface, "levelup")
        pcall(m.interface.close, m.interface, "perk_selection")
        pcall(m.interface.close, m.interface, "perk_list")
    end
    UI.open()
    return true
end

local function wrapInterfaceTable(iface)
    if type(iface) ~= "table" or iface.__wpoIfaceWrapped then
        return iface
    end
    iface.__wpoIfaceWrapped = true
    if type(iface.open) == "function" then
        local origOpen = iface.open
        iface.open = function(a1, a2, ...)
            if shouldInterceptWin(a1, a2) then
                return handlePerkIntercept()
            end
            return origOpen(a1, a2, ...)
        end
    end
    if type(iface.category) == "function" then
        local origCat = iface.category
        iface.category = function(a1, a2, ...)
            if shouldInterceptWin(a1, a2) then
                return handlePerkIntercept()
            end
            return origCat(a1, a2, ...)
        end
    end
    return iface
end

function UI.init(ModAPI, dataRef, logicRef)
    MOD_REF = ModAPI
    Data = dataRef
    Logic = logicRef
    applySkillsEntry()

    if MOD_REF and type(MOD_REF.onModule) == "function" then
        MOD_REF.onModule("lib.interface.ui_function", wrapInterfaceTable)
        MOD_REF.onModule("lib.interface.ui_logic", wrapInterfaceTable)
        MOD_REF.onModule("lib.interface.main_screen.ui_game_bottom", function(result)
            applySkillsEntry()
            return result
        end)
    end
    local m = type(_G.main) == "table" and _G.main or nil
    if m and type(m.interface) == "table" then
        wrapInterfaceTable(m.interface)
    end
end

function UI.onBoot()
    applySkillsEntry()
    local m = type(_G.main) == "table" and _G.main or nil
    if m and type(m.interface) == "table" then
        wrapInterfaceTable(m.interface)
    end
end

-- Single module-scope mousewheel/hover, keyboard, and resize listeners (Lua 5.1 safe)
function Camera.zoomAtPointer(factor)
    local v = S.graphView
    if not v or not S.camera then return false end
    local sx, sy = S.pointerX, S.pointerY
    if not (sx and sy and sx >= v.x and sx <= v.x + v.availableW and sy >= v.y and sy <= v.y + v.h) then
        sx, sy = v.x + v.availableW * 0.5, v.y + v.h * 0.5
    end
    Camera.syncCameraFromWorld()
    Camera.zoomMapAt((v.world.xScale / v.base) * factor, sx, sy, true)
    return true
end

local function cycleFilter()
    local nextMode = "all"
    if S.filterMode == "all" then nextMode = "ready" end
    if S.filterMode == "ready" then nextMode = "owned" end
    if S.filterMode == "owned" then nextMode = "all" end
    UI.setFilter(nextMode)
    playSound("button_click")
end

if type(Runtime) == "table" and type(Runtime.addEventListener) == "function" then
    S.modalWheel=function(ev)
        if not S.isOpen or type(ev) ~= "table" then return false end
        local ex, ey = tonumber(ev.x), tonumber(ev.y)
        if ex and ey then S.pointerX, S.pointerY = ex, ey end
        local sy = tonumber(ev.scrollY) or 0
        if abs(sy) <= 0.01 then
            if ex and ey then
                if S.confirmDialog then clearHover() else updateHover(ex, ey) end
            end
            return false
        end
        local m = S.m or UI.getScreenMetrics()
        local step = (sy > 0 and 1 or -1) * max(40 * m.U, abs(sy) * 0.85)
        local mx, my = tonumber(ev.x), tonumber(ev.y)
        for i = 1, #S.verticalScrollControls do
            local vc = S.verticalScrollControls[i]
            local b = vc and vc.container and vc.container.contentBounds
            if type(b) == "table" and mx and my and mx >= b.xMin and mx <= b.xMax and my >= b.yMin and my <= b.yMax then
                if vc.maxScroll > 0 then
                    vc.scrollBy(step)
                end
                return true
            end
        end
        local view = S.graphView
        if view and not (S.m.mobile and S.mobileSheet=="full") and not S.confirmDialog
            and mx and my and mx >= view.x and mx <= view.x + view.availableW
            and my >= view.y and my <= view.y + view.h then
            local factor = (sy > 0) and (1 / 1.18) or 1.18
            Camera.zoomMapAt((view.world.xScale / view.base) * factor, mx, my, false)
            return true
        end
        return false
    end
    Runtime:addEventListener("mouse",S.modalWheel)

    Runtime:addEventListener("key", function(ev)
        if type(ev) ~= "table" then return false end
        local k=tostring(ev.keyName or "")
        if k=="back" and S.isOpen then
            if ev.phase=="up" then mobileBack() end
            return true
        end
        if ev.phase~="down" then return false end
        if k == "escape" and S.isOpen then
            mobileBack()
            return true
        end
        if S.confirmDialog then return true end
        if k == "k" and MOD_REF and type(MOD_REF.hasMod) == "function" and not MOD_REF.hasMod("pc_qol") then
            local m = type(_G.main) == "table" and _G.main or nil
            if m and type(m.interface) == "table" and m.interface.isCreated then
                local isBattle = m.cache and m.cache.get and select(2, pcall(m.cache.get, m.cache, "isBattle"))
                if not isBattle then
                    UI.toggle()
                    return true
                end
            end
        end
        if not S.isOpen then return false end
        if k == "enter" or k == "space" or k == "kpenter" then
            if S.selectedId and Logic and type(Logic.learnPerk) == "function" then
                performLearn(S.selectedId)
            end
            return true
        end
        if k == "0" then
            UI.focusBranch("all")
            playSound("button_interface")
            return true
        end
        if k == "1" or k == "2" or k == "3" or k == "4" then
            local lanes = Data and Data.GRAPH and Data.GRAPH.lanes
            local lane = lanes and lanes[tonumber(k)]
            if lane then UI.focusBranch(lane.id) end
            playSound("button_interface")
            return true
        end
        if k == "f" then
            cycleFilter()
            return true
        end
        if k == "=" or k == "+" or k == "kp+" then
            Camera.zoomAtPointer(1.18)
            return true
        end
        if k == "-" or k == "kp-" then
            Camera.zoomAtPointer(1 / 1.18)
            return true
        end
        if k == "r" then
            if S.selectedId and Logic and type(Logic.refundPerkRank) == "function" then
                performRefund(S.selectedId)
            end
            return true
        end
        return false
    end)

    Runtime:addEventListener("resize", function()
        if S.isOpen then
            UI.render()
            if S.inspectorOpen and S.selectedId and S.graphView then Camera.focusPerk(Data.GRAPH.byId[S.selectedId],false) end
        end
    end)
end

return UI
