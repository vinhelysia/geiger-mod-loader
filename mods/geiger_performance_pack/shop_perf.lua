-- Caps Shop v2 Performance & Virtualization Engine (Standalone mirror of ModLoader v1.7.5)
-- Returns (perfTable, mode) where mode is 'builtin_active' or 'mod_installed'.
return function(ModAPI, writeModLog)
local function installShopV2PerformanceHooks()
    if type(_G.__dayr_shop_v2_perf_v1) == "table" and type(_G.__dayr_shop_v2_perf_v1.version) == "number" and _G.__dayr_shop_v2_perf_v1.version >= 2 then
        return _G.__dayr_shop_v2_perf_v1, "builtin_active"
    end

    local perf = {
        version = 2,
        compactThreshold = 24,
        compactGridPref = nil,
        stats = {
            totalSlots = 0,
            materializedSlots = 0,
            syncCalls = 0,
            lastSyncMs = 0,
            lastUpdateCardsMs = 0,
            compactGrid = false,
            subFilter = "all",
            filterCounts = {},
            stripWidth = 0,
            maxScroll = 0,
            categoryWidths = {},
        },
    }
    _G.__dayr_shop_v2_perf_v1 = perf

    local templateDims = {}
    local resizeHooked = false
    local activeShopPriv = nil

    local FILTER_ORDER = { "all", "weapon", "ammo", "gear", "meds", "packs" }
    local BUCKET_RANK = { weapon = 1, ammo = 2, gear = 3, meds = 4, packs = 5 }
    local FILTERABLE_CATS = { battle2 = true, survival2 = true }

    local LABELS_EN = {
        all = "ALL",
        weapon = "GUNS",
        ammo = "AMMO",
        gear = "GEAR",
        meds = "MEDS",
        packs = "PACKS",
        grid2 = "2x GRID",
        grid1 = "1x TALL",
    }
    local LABELS_VI = {
        all = "TẤT CẢ",
        weapon = "VŨ KHÍ",
        ammo = "ĐẠN",
        gear = "TRANG BỊ",
        meds = "Y TẾ",
        packs = "GÓI",
        grid2 = "2 HÀNG",
        grid1 = "1 HÀNG",
    }

    local function nowTimerMs()
        if type(system) == "table" and type(system.getTimer) == "function" then
            return system.getTimer()
        end
        return os.clock() * 1000
    end

    local function clampNum(v, lo, hi)
        if v < lo then return lo end
        if v > hi then return hi end
        return v
    end

    local function getShopLabels()
        local m = _G.main
        local isVi = false
        if type(m) == "table" and type(m.setting) == "table" and type(m.setting.get) == "function" then
            local okL, lang = pcall(m.setting.get, m.setting, "language")
            if okL and type(lang) == "string" and string.lower(lang):sub(1, 2) == "vi" then
                isVi = true
            end
        end
        if not isVi and type(_G.strings) == "table" and type(_G.strings.shop) == "string" then
            if _G.strings.shop == "Cửa hàng" or _G.strings.shop == "CỬA HÀNG" then
                isVi = true
            end
        end
        return isVi and LABELS_VI or LABELS_EN
    end

    local function getActiveShopUi()
        local m = _G.main
        if type(m) == "table" and type(m.interface) == "table" and type(m.interface.getObj) == "function" then
            return m.interface:getObj("shop_v2")
        end
        return nil
    end

    local function isShopTopInteractive(shopUi)
        if type(shopUi) ~= "table" or not shopUi.isOpen or not shopUi.mainCont then
            return false
        end
        local m = _G.main
        if type(m) == "table" and type(m.interface) == "table" and type(m.interface.getObj) == "function" then
            local infoUi = m.interface:getObj("item_obj_info")
            if type(infoUi) == "table" and infoUi.isOpen then
                return false
            end
        end
        return true
    end

    local function resolvePrimaryOfferItem(shopData)
        local m = _G.main
        if type(shopData) ~= "table" or type(m) ~= "table" or type(m.itemlist) ~= "table" or type(m.itemlist.get) ~= "function" then
            return nil, nil, 0
        end
        local obj = shopData.obj
        if type(obj) ~= "table" then
            return nil, nil, 0
        end
        if type(obj.itemList) == "table" and #obj.itemList > 0 then
            local first = obj.itemList[1]
            local itemId = type(first) == "table" and first[1] or (type(first) == "string" and first or nil)
            local itemObj = itemId and m.itemlist:get(itemId) or nil
            return itemId, itemObj, #obj.itemList
        end
        if type(obj.item) == "table" and obj.item[1] ~= nil then
            local itemId = obj.item[1]
            local itemObj = m.itemlist:get(itemId)
            return itemId, itemObj, 1
        end
        return nil, nil, 0
    end

    local function itemHasTag(itemObj, tag)
        if type(itemObj) ~= "table" or type(tag) ~= "string" then
            return false
        end
        if type(itemObj.hasTag) == "function" then
            local okT, has = pcall(itemObj.hasTag, itemObj, tag)
            if okT and has then return true end
        end
        if type(itemObj.tagTable) == "table" and itemObj.tagTable[tag] then
            return true
        end
        local lists = { itemObj.tagList, itemObj.tags, itemObj.addTags }
        for li = 1, #lists do
            local arr = lists[li]
            if type(arr) == "table" then
                for i = 1, #arr do
                    if arr[i] == tag then return true end
                end
            end
        end
        return false
    end

    local function classifyShopOffer(shopData)
        if type(shopData) ~= "table" then
            return "packs"
        end
        if shopData.isOffer or shopData.isPremium or shopData.isPremiumExtra or shopData.isBattlePass
            or shopData.isDailyOffer or shopData.isDailyReward or shopData.isAd or shopData.isCoupon then
            return "packs"
        end
        local itemId, itemObj, itemCount = resolvePrimaryOfferItem(shopData)
        if itemCount > 1 or not itemObj then
            return "packs"
        end
        local t = type(itemObj.type) == "string" and string.lower(itemObj.type) or ""
        local sub = type(itemObj.subType) == "string" and string.lower(itemObj.subType) or ""
        local cat = type(itemObj.category) == "string" and string.lower(itemObj.category) or ""
        local tpl = type(itemObj.template) == "string" and string.lower(itemObj.template) or ""
        local lvlCat = (type(itemObj.level) == "table" and type(itemObj.level[1]) == "string")
            and string.lower(itemObj.level[1]) or ""
        local idLow = type(itemId) == "string" and string.lower(itemId) or ""

        if tpl == "ammo" or t == "ammo" or itemHasTag(itemObj, "ammo_tag") or itemHasTag(itemObj, "ammo") then
            return "ammo"
        end
        if lvlCat == "weapon" or type(itemObj.ammo) == "table"
            or tpl:find("firearm", 1, true) or tpl:find("weapon", 1, true)
            or tpl:find("melee", 1, true) or tpl:find("grenade", 1, true)
            or tpl:find("explosive", 1, true) or tpl:find("crossbow", 1, true)
            or itemHasTag(itemObj, "weapon") or itemHasTag(itemObj, "firearm_tag")
            or itemHasTag(itemObj, "light_weapon") or itemHasTag(itemObj, "heavy_weapon")
            or itemHasTag(itemObj, "melee_tag") or itemHasTag(itemObj, "grenade_tag")
            or t == "weapon" or t == "grenade" or t == "throwable" or t == "explosive"
            or itemObj.weaponType ~= nil or (itemObj.damage ~= nil and t ~= "ammo") then
            return "weapon"
        end
        if sub == "ammo" or cat == "ammo" or itemObj.isAmmo == true
            or idLow:find("ammo", 1, true) or idLow:find("bullet", 1, true)
            or idLow:find("cartridge", 1, true) or idLow:find("buckshot", 1, true)
            or idLow:find("_round", 1, true) or idLow:find("rounds", 1, true)
            or idLow:find("_slug", 1, true) then
            return "ammo"
        end
        if tpl:find("med", 1, true) or tpl:find("food", 1, true)
            or tpl:find("drink", 1, true) or tpl:find("water", 1, true)
            or tpl:find("drug", 1, true) or tpl:find("pill", 1, true)
            or itemHasTag(itemObj, "medicine") or itemHasTag(itemObj, "med_tag")
            or itemHasTag(itemObj, "food") or itemHasTag(itemObj, "drink")
            or t == "medicine" or t == "med" or t == "food" or t == "water" or t == "drink"
            or t == "consumable" or sub == "medicine" or sub == "stim"
            or idLow:find("stim", 1, true) or idLow:find("medkit", 1, true)
            or idLow:find("injector", 1, true) or idLow:find("bandage", 1, true)
            or idLow:find("ifak", 1, true) or idLow:find("afak", 1, true)
            or idLow:find("salewa", 1, true) or idLow:find("grizzly", 1, true)
            or idLow:find("propital", 1, true) or idLow:find("morphine", 1, true)
            or idLow:find("antidote", 1, true) or idLow:find("painkiller", 1, true)
            or idLow:find("ration", 1, true) then
            return "meds"
        end
        return "gear"
    end

    local function canUseCompactSmallCard(shopData)
        local m = _G.main
        if type(shopData) ~= "table" or type(m) ~= "table" or type(m.shop) ~= "table" or type(m.shop.uiTemplate) ~= "table" then
            return false
        end
        local smallBuilder = m.shop.uiTemplate["ui_shop_small_card"]
        local medBuilder = m.shop.uiTemplate["ui_shop_medium_card"]
        if not smallBuilder or not medBuilder then
            return false
        end
        if shopData.uiBuilder ~= medBuilder and shopData.uiTemplateId ~= "ui_shop_medium_card" then
            return false
        end
        if shopData.isOffer or shopData.isPremium or shopData.isPremiumExtra or shopData.isBattlePass
            or shopData.isDailyOffer or shopData.isDailyReward or shopData.isAd or shopData.isCoupon then
            return false
        end
        local _, itemObj, itemCount = resolvePrimaryOfferItem(shopData)
        return (itemCount == 1 and itemObj ~= nil)
    end

    local function refreshShopFilterMetadata(shopUi)
        local m = _G.main
        local counts = { all = 0, weapon = 0, ammo = 0, gear = 0, meds = 0, packs = 0 }
        local totalAllCats = 0
        if type(m) == "table" and type(m.shop) == "table" and type(m.shop.getCategoryShopListV2) == "function" then
            local catList = (type(m.shop.getCategoryListV2) == "function" and m.shop:getCategoryListV2()) or {}
            for i = 1, #catList do
                local cDef = catList[i]
                local cid = type(cDef) == "table" and cDef.id or nil
                if cid then
                    local raw = m.shop:getCategoryShopListV2(cid) or {}
                    totalAllCats = totalAllCats + #raw
                    if FILTERABLE_CATS[cid] then
                        for j = 1, #raw do
                            local bucket = classifyShopOffer(raw[j])
                            counts.all = counts.all + 1
                            counts[bucket] = (counts[bucket] or 0) + 1
                        end
                    end
                end
            end
        end

        if type(shopUi) == "table" then
            shopUi._shopFilterCounts = counts
            if not shopUi._shopSubFilter then
                shopUi._shopSubFilter = "all"
            end
            if shopUi._shopSubFilter ~= "all" and (counts[shopUi._shopSubFilter] or 0) == 0 then
                shopUi._shopSubFilter = "all"
            end
            if perf.compactGridPref ~= nil then
                shopUi._shopCompactGrid = (perf.compactGridPref == true)
            else
                shopUi._shopCompactGrid = (totalAllCats >= perf.compactThreshold)
            end
            perf.stats.compactGrid = (shopUi._shopCompactGrid == true)
            perf.stats.subFilter = shopUi._shopSubFilter
        end
        perf.stats.filterCounts = counts
        return counts
    end

    local function organizeCategoryOffers(shopUi, catId, rawList)
        if type(rawList) ~= "table" or #rawList == 0 then
            return rawList or {}
        end
        if not FILTERABLE_CATS[catId] then
            return rawList
        end
        local activeFilter = (type(shopUi) == "table" and shopUi._shopSubFilter) or "all"
        local buckets = { weapon = {}, ammo = {}, gear = {}, meds = {}, packs = {} }
        for i = 1, #rawList do
            local offer = rawList[i]
            local b = classifyShopOffer(offer)
            if activeFilter == "all" or activeFilter == b then
                local list = buckets[b]
                list[#list + 1] = offer
            end
        end
        local out = {}
        local order = { "weapon", "ammo", "gear", "meds", "packs" }
        for i = 1, #order do
            local list = buckets[order[i]]
            for j = 1, #list do
                out[#out + 1] = list[j]
            end
        end
        return out
    end

    local function getShopScrollBounds(shopUi)
        local sw = (type(_G.SW) == "number" and _G.SW) or 1280
        if type(shopUi) ~= "table" or not shopUi.mainCont then
            return 0, 0, sw, sw
        end
        local contW = (type(shopUi.mainCont.width) == "number" and shopUi.mainCont.width > 0 and shopUi.mainCont.width) or sw
        local viewList = shopUi.categoryCardViewDataList or {}
        local catTable = shopUi.categoryCardTable or {}
        local minLeft = nil
        local maxRight = nil
        for i = 1, #viewList do
            local vInfo = viewList[i]
            local catId = vInfo and vInfo.categoryId
            local catCard = catId and catTable[catId] or nil
            if catCard and type(catCard.x) == "number" then
                local w = catCard.contWidth or (vInfo and vInfo.width) or 0
                local l = catCard.x - w * 0.5
                local r = l + w
                if minLeft == nil or l < minLeft then minLeft = l end
                if maxRight == nil or r > maxRight then maxRight = r end
            end
        end
        if minLeft == nil or maxRight == nil then
            return 0, 0, contW, contW
        end
        local stripW = math.max(contW, maxRight - minLeft)
        local maxScroll = math.max(0, stripW - contW)
        local originScrollX = -(minLeft + contW * 0.5)
        return originScrollX, maxScroll, stripW, contW
    end

    local function syncShopScrubberVisual(shopUi, scrollPosX)
        if type(shopUi) ~= "table" or not shopUi._shopScrubberGroup or not shopUi._shopScrubberGroup.removeSelf then
            return
        end
        local grp = shopUi._shopScrubberGroup
        local originX, maxScroll, stripW, contW = getShopScrollBounds(shopUi)
        perf.stats.stripWidth = stripW
        perf.stats.maxScroll = maxScroll
        if maxScroll <= 20 then
            grp.isVisible = false
            return
        end
        grp.isVisible = true
        local curX = scrollPosX
        if type(curX) ~= "number" then
            curX = (shopUi.mainCont and type(shopUi.mainCont.getScrollPosX) == "function" and shopUi.mainCont:getScrollPosX()) or originX
        end
        local frac = clampNum((originX - curX) / maxScroll, 0, 1)
        local trackW = grp._trackW or 400
        local shk = (type(_G.SHK) == "number" and _G.SHK) or 720
        local thumbW = clampNum((contW / math.max(1, stripW)) * trackW, shk * 0.065, trackW)
        local thumb = grp._thumb
        if thumb and thumb.removeSelf then
            thumb.width = thumbW
            thumb.x = -trackW * 0.5 + thumbW * 0.5 + frac * (trackW - thumbW)
        end
        grp._lastFrac = frac
    end

    local function ensureResizeInvalidator()
        if resizeHooked or type(Runtime) ~= "table" or type(Runtime.addEventListener) ~= "function" then
            return
        end
        resizeHooked = true
        Runtime:addEventListener("resize", function()
            templateDims = {}
        end)
    end

    local SMALL_CARD_DESC_MAX_GLYPHS = 52
    local MEDIUM_CARD_DESC_MAX_GLYPHS = 76
    local CLAUSE_PATTERNS = {
        { "%.%s", true },
        { "!%s", true },
        { "%?%s", true },
        { ";%s", false },
        { ":%s", false },
        { "%s\226\128\148%s", false },
        { "%s\226\128\147%s", false },
        { "%s%-%s", false },
    }

    local function utf8GlyphCount(s)
        if type(s) ~= "string" or s == "" then return 0 end
        local _, count = string.gsub(s, "[^\128-\191]", "")
        return count
    end

    local function summarizeShopCardText(rawText, maxGlyphs)
        if type(rawText) ~= "string" or rawText == "" then
            return rawText
        end
        local s = string.gsub(rawText, "[\r\n\t]+", " ")
        s = string.gsub(s, "%s+", " ")
        s = string.match(s, "^%s*(.-)%s*$") or ""
        if s == "" or utf8GlyphCount(s) <= maxGlyphs then
            return s
        end

        local stripped = string.gsub(s, "%s*%([^%)]*%)", "")
        stripped = string.gsub(stripped, "%s+", " ")
        stripped = string.match(stripped, "^%s*(.-)%s*$") or ""
        if utf8GlyphCount(stripped) >= 14 then
            s = stripped
            if utf8GlyphCount(s) <= maxGlyphs then
                return s
            end
        end

        local bestCand = nil
        local bestPos = nil
        for i = 1, #CLAUSE_PATTERNS do
            local pat = CLAUSE_PATTERNS[i][1]
            local keepPunct = CLAUSE_PATTERNS[i][2]
            local searchFrom = 1
            while true do
                local sIdx, eIdx = string.find(s, pat, searchFrom)
                if not sIdx then break end
                local cand = keepPunct and string.sub(s, 1, sIdx) or string.sub(s, 1, sIdx - 1)
                local cg = utf8GlyphCount(cand)
                if cg >= 18 and cg <= maxGlyphs then
                    if bestPos == nil or sIdx < bestPos then
                        bestPos = sIdx
                        bestCand = cand
                    end
                    break
                elseif cg > maxGlyphs then
                    break
                end
                searchFrom = eIdx + 1
            end
        end
        if bestCand then
            bestCand = string.gsub(bestCand, "%s+$", "")
            return bestCand
        end

        local limit = math.max(12, maxGlyphs - 3)
        local g = 0
        local cutByte = #s
        local lastSpaceByte = nil
        for pos = 1, #s do
            local b = string.byte(s, pos)
            if b < 128 or b >= 192 then
                g = g + 1
                if g > limit then
                    cutByte = pos - 1
                    break
                end
            end
            if b == 32 then
                lastSpaceByte = pos - 1
            end
        end
        if lastSpaceByte and lastSpaceByte >= math.floor(cutByte * 0.55) then
            cutByte = lastSpaceByte
        end
        local head = string.sub(s, 1, cutByte)
        head = string.gsub(head, "[,;:%-%.%s]+$", "")
        if head == "" then
            head = string.sub(s, 1, cutByte)
        end
        return head .. "..."
    end

    local function prepareShopOfferCardText(shopData, effBuilder, effTemplateId)
        if type(shopData) ~= "table" or type(shopData.obj) ~= "table" then
            return
        end
        local obj = shopData.obj
        if obj._origShopText == nil and type(obj.text) == "string" then
            obj._origShopText = obj.text
        end
        local orig = obj._origShopText
        if type(orig) ~= "string" or orig == "" then
            return
        end
        local m = _G.main
        local uiTpl = (type(m) == "table" and type(m.shop) == "table" and type(m.shop.uiTemplate) == "table")
            and m.shop.uiTemplate or nil
        local isSmall = (effTemplateId == "ui_shop_small_card")
            or (uiTpl ~= nil and effBuilder ~= nil and effBuilder == uiTpl["ui_shop_small_card"])
        local isMed = (effTemplateId == "ui_shop_medium_card")
            or (uiTpl ~= nil and effBuilder ~= nil and effBuilder == uiTpl["ui_shop_medium_card"])
        if isSmall then
            obj.text = summarizeShopCardText(orig, SMALL_CARD_DESC_MAX_GLYPHS)
        elseif isMed then
            obj.text = summarizeShopCardText(orig, MEDIUM_CARD_DESC_MAX_GLYPHS)
        end
    end

    local function materializeOfferSlot(shopUi, catCard, catId, slot, forceUpdate)
        if not catCard or not slot or not catCard.insert then
            return nil
        end
        local m = _G.main
        if type(m) ~= "table" or type(m.button) ~= "table" then
            return nil
        end
        prepareShopOfferCardText(slot.shopData, slot.uiBuilder, slot.uiTemplateId)
        local cardTable = catCard.cardTable
        if type(cardTable) ~= "table" then
            cardTable = {}
            catCard.cardTable = cardTable
            catCard._matCount = 0
        elseif type(catCard._matCount) ~= "number" then
            local n = 0
            for _, cObj in pairs(cardTable) do
                if cObj and cObj.removeSelf then n = n + 1 end
            end
            catCard._matCount = n
        end
        local card = cardTable[slot.id]
        local wantedKey = slot.uiBuilder or slot.uiTemplateId
        if card and card.removeSelf and card._shopBuilderKey ~= nil and card._shopBuilderKey ~= wantedKey then
            pcall(card.removeSelf, card)
            cardTable[slot.id] = nil
            catCard._matCount = math.max(0, (catCard._matCount or 1) - 1)
            if shopUi and type(shopUi.cardUpdateOnTick) == "table" and shopUi.cardUpdateOnTick[catId] == card then
                shopUi.cardUpdateOnTick[catId] = nil
            end
            card = nil
        end
        if not card or not card.removeSelf then
            if card ~= nil then
                cardTable[slot.id] = nil
                catCard._matCount = math.max(0, (catCard._matCount or 1) - 1)
            end
            if slot.uiBuilder and type(slot.uiBuilder.createCard) == "function" then
                card = slot.uiBuilder:createCard({ parent = catCard, shopData = slot.shopData })
            elseif slot.uiTemplateId then
                card = m.button:create({ parent = catCard, template = slot.uiTemplateId })
            end
            if card then
                card.anchorX = 0
                card.anchorY = 0
                card._shopBuilderKey = wantedKey
                cardTable[slot.id] = card
                if card.removeSelf then
                    catCard._matCount = (catCard._matCount or 0) + 1
                end
                if slot.shopData and slot.shopData.updateOnTick and shopUi and type(shopUi.cardUpdateOnTick) == "table" then
                    shopUi.cardUpdateOnTick[catId] = card
                end
                card._shopDirty = true
            end
        end
        if card then
            card.objData = slot.shopData
            if forceUpdate or card._shopDirty then
                card._shopDirty = false
                if type(card.update) == "function" then
                    card:update()
                end
                if card.main_desc and type(card.main_desc.setText) == "function"
                    and slot.shopData and type(slot.shopData.obj) == "table"
                    and type(slot.shopData.obj.text) == "string" then
                    pcall(card.main_desc.setText, card.main_desc, slot.shopData.obj.text)
                end
            end
            if type(slot.x) == "number" then card.x = slot.x end
            if type(slot.y) == "number" then card.y = slot.y end
        end
        return card
    end

    local function getOfferSlotDims(shopUi, catCard, catId, shopData, effBuilder, effTemplateId)
        local offerId = shopData.id
        local dimKey = effBuilder or effTemplateId
        local cardTable = catCard.cardTable
        local existing = type(cardTable) == "table" and cardTable[offerId] or nil
        if existing and existing.removeSelf and existing._shopBuilderKey ~= nil and existing._shopBuilderKey ~= dimKey then
            pcall(existing.removeSelf, existing)
            cardTable[offerId] = nil
            if type(catCard._matCount) == "number" and catCard._matCount > 0 then
                catCard._matCount = catCard._matCount - 1
            end
            existing = nil
        end
        if existing and existing.removeSelf and type(existing.getWidth) == "function" and type(existing.getHeight) == "function" then
            existing.objData = shopData
            existing._shopDirty = true
            local w = existing:getWidth()
            local h = existing:getHeight()
            if type(w) == "number" and w > 0 and type(h) == "number" and h > 0 then
                return w, h, existing
            end
        end

        local mustMaterializeNow = (shopData.updateOnTick == true) or (catId == "daily_offer") or (dimKey == nil)
        local dims = (not mustMaterializeNow) and templateDims[dimKey] or nil
        if dims then
            return dims.w, dims.h, nil
        end

        local probeSlot = {
            id = offerId,
            shopData = shopData,
            uiTemplateId = effTemplateId,
            uiBuilder = effBuilder,
            x = 0,
            y = 0,
        }
        local card = materializeOfferSlot(shopUi, catCard, catId, probeSlot, true)
        if not card or type(card.getWidth) ~= "function" or type(card.getHeight) ~= "function" then
            return 0, 0, nil
        end
        local w = card:getWidth() or 0
        local h = card:getHeight() or 0
        if not mustMaterializeNow and dimKey ~= nil and w > 0 and h > 0 then
            templateDims[dimKey] = { w = w, h = h }
        end
        return w, h, card
    end

    local function syncVisibleShopCards(shopUi, forceUpdateVisible, overrideScrollX)
        if type(shopUi) ~= "table" or not shopUi.mainCont then
            return
        end
        local t0 = nowTimerMs()
        local sw = (type(_G.SW) == "number" and _G.SW) or 1280
        local contW = (type(shopUi.mainCont.width) == "number" and shopUi.mainCont.width) or sw
        local scrollX = overrideScrollX
        if type(scrollX) ~= "number" then
            scrollX = (type(shopUi.mainCont.getScrollPosX) == "function" and shopUi.mainCont:getScrollPosX()) or 0
        end
        local visLeft = -contW * 0.5 - scrollX - sw * 0.75
        local visRight = contW * 0.5 - scrollX + sw * 1.25

        local totalSlots = 0
        local matCount = 0
        local catWidths = perf.stats.categoryWidths
        if type(catWidths) ~= "table" then
            catWidths = {}
            perf.stats.categoryWidths = catWidths
        else
            for k in pairs(catWidths) do
                catWidths[k] = nil
            end
        end
        local viewList = shopUi.categoryCardViewDataList or {}
        local catTable = shopUi.categoryCardTable or {}

        for i = 1, #viewList do
            local vInfo = viewList[i]
            local catId = vInfo and vInfo.categoryId
            local catCard = catId and catTable[catId] or nil
            local slots = catCard and catCard._shopSlots or nil
            if catCard and type(slots) == "table" then
                totalSlots = totalSlots + #slots
                local catW = catCard.contWidth or (vInfo and vInfo.width) or 0
                catWidths[catId] = catW
                local catX = type(catCard.x) == "number" and catCard.x or nil
                local inView = false
                local catLeft = 0
                if catX then
                    catLeft = catX - catW * 0.5
                    local catRight = catLeft + catW
                    inView = (catRight >= visLeft and catLeft <= visRight)
                end
                if inView then
                    for s = 1, #slots do
                        local slot = slots[s]
                        local sLeft = catLeft + slot.x
                        local sRight = sLeft + slot.w
                        if sRight >= visLeft and sLeft <= visRight then
                            materializeOfferSlot(shopUi, catCard, catId, slot, forceUpdateVisible)
                        end
                    end
                end
                local mc = catCard._matCount
                if type(mc) ~= "number" then
                    mc = 0
                    if type(catCard.cardTable) == "table" then
                        for _, cObj in pairs(catCard.cardTable) do
                            if cObj and cObj.removeSelf then
                                mc = mc + 1
                            end
                        end
                    end
                    catCard._matCount = mc
                end
                matCount = matCount + mc
            end
        end

        perf.stats.totalSlots = totalSlots
        perf.stats.materializedSlots = matCount
        perf.stats.syncCalls = perf.stats.syncCalls + 1
        perf.stats.lastSyncMs = nowTimerMs() - t0
        syncShopScrubberVisual(shopUi, scrollX)
    end

    local function jumpShopScrollTo(shopUi, priv, targetX, timeMs)
        if type(shopUi) ~= "table" or not shopUi.mainCont then
            return false
        end
        local originX, maxScroll = getShopScrollBounds(shopUi)
        local clamped = clampNum(targetX, originX - maxScroll, originX)
        if type(shopUi.mainCont.setScrollPosX) == "function" then
            shopUi.mainCont:setScrollPosX(clamped, timeMs or 0)
        end
        shopUi._lastPerfScrollX = clamped
        syncVisibleShopCards(shopUi, false, clamped)
        if priv and type(priv.onScrollMove) == "function" then
            pcall(priv.onScrollMove)
        end
        return true
    end

    local function nudgeShopScroll(shopUi, priv, deltaX, timeMs)
        if type(shopUi) ~= "table" or not shopUi.mainCont then
            return false
        end
        local curX = (type(shopUi.mainCont.getScrollPosX) == "function" and shopUi.mainCont:getScrollPosX()) or 0
        return jumpShopScrollTo(shopUi, priv, curX + deltaX, timeMs or 150)
    end

    local function applyShopSubFilter(shopUi, priv, filterId)
        if type(shopUi) ~= "table" or type(priv) ~= "table" or type(priv.updateCategoryCards) ~= "function" then
            return false
        end
        local chosen = filterId or "all"
        if chosen ~= "all" and not BUCKET_RANK[chosen] then
            chosen = "all"
        end
        shopUi._shopSubFilter = chosen
        perf.stats.subFilter = chosen
        priv.updateCategoryCards(shopUi)

        local targetCat = nil
        if chosen ~= "all" then
            local catTable = shopUi.categoryCardTable or {}
            local preferred = (shopUi.selectedCategory == "survival2") and { "survival2", "battle2" } or { "battle2", "survival2" }
            for i = 1, #preferred do
                local cid = preferred[i]
                local cc = catTable[cid]
                if cc and type(cc._shopSlots) == "table" and #cc._shopSlots > 0 then
                    targetCat = cid
                    break
                end
            end
        else
            targetCat = shopUi.selectedCategory or "battle2"
        end
        if targetCat and type(priv.scrollToCategory) == "function" then
            pcall(priv.scrollToCategory, targetCat, 0)
        end
        return true
    end

    local function applyShopCompactMode(shopUi, priv, enabled)
        if type(shopUi) ~= "table" or type(priv) ~= "table" or type(priv.updateCategoryCards) ~= "function" then
            return false
        end
        local want = (enabled == true)
        perf.compactGridPref = want
        shopUi._shopCompactGrid = want
        perf.stats.compactGrid = want
        local keepCat = shopUi.selectedCategory
        priv.updateCategoryCards(shopUi)
        if keepCat and type(priv.scrollToCategory) == "function" then
            pcall(priv.scrollToCategory, keepCat, 0)
        end
        return true
    end

    local function buildOrUpdateShopTopControls(shopUi, priv)
        if type(shopUi) ~= "table" or not shopUi.topGroup or not shopUi.topGroup.insert then
            return
        end
        if type(display) ~= "table" or type(display.newGroup) ~= "function" or type(display.newRoundedRect) ~= "function" then
            return
        end

        if shopUi._shopTopControls and shopUi._shopTopControls.removeSelf then
            pcall(shopUi._shopTopControls.removeSelf, shopUi._shopTopControls)
            shopUi._shopTopControls = nil
        end

        local sw = (type(_G.SW) == "number" and _G.SW) or 1280
        local swk = (type(_G.SWK) == "number" and _G.SWK) or sw
        local shk = (type(_G.SHK) == "number" and _G.SHK) or 720
        local notch = (type(_G.NOTCH_WIDTH) == "number" and _G.NOTCH_WIDTH) or 0
        local safeW = sw - 2 * notch

        local titleRight = -safeW * 0.34
        if shopUi.title then
            if type(shopUi.title.getRight) == "function" then
                local okR, r = pcall(shopUi.title.getRight, shopUi.title)
                if okR and type(r) == "number" then titleRight = r end
            elseif type(shopUi.title.x) == "number" and type(shopUi.title.width) == "number" then
                titleRight = shopUi.title.x + shopUi.title.width * (1 - (shopUi.title.anchorX or 0.5))
            end
        end

        local sepLeftX = safeW * 0.5 - shk * 0.22 - swk * 0.18
        if shopUi.capsInfo and type(shopUi.capsInfo.getLeft) == "function" then
            local okL, cl = pcall(shopUi.capsInfo.getLeft, shopUi.capsInfo)
            if okL and type(cl) == "number" and cl < sepLeftX then
                sepLeftX = cl - shk * 0.015
            end
        end

        local barLeft = math.max(-safeW * 0.42, titleRight + shk * 0.022)
        local barRight = sepLeftX - shk * 0.018
        local availW = barRight - barLeft
        if availW < shk * 0.28 then
            return
        end

        local labels = getShopLabels()
        local counts = shopUi._shopFilterCounts or {}
        local activeFilter = shopUi._shopSubFilter or "all"
        local compactOn = (shopUi._shopCompactGrid == true)

        local chips = {}
        for i = 1, #FILTER_ORDER do
            local fid = FILTER_ORDER[i]
            local cnt = counts[fid] or 0
            if fid == "all" or cnt > 0 then
                chips[#chips + 1] = {
                    kind = "filter",
                    id = fid,
                    label = labels[fid] or string.upper(fid),
                    count = cnt,
                    active = (activeFilter == fid),
                }
            end
        end
        chips[#chips + 1] = {
            kind = "toggle",
            id = "density",
            label = compactOn and labels.grid2 or labels.grid1,
            count = nil,
            active = compactOn,
        }

        local font = (type(native) == "table" and native.systemFontBold) or nil
        local chipH = shk * 0.050
        local gap = shk * 0.008
        local toggleGap = shk * 0.016
        local fontSize = math.max(10, math.floor(shk * 0.0185 + 0.5))
        local showCounts = true

        local function measureChipWidths(useCounts, fSize, padX)
            local totalW = 0
            local widths = {}
            for i = 1, #chips do
                local c = chips[i]
                local txt = c.label
                if useCounts and c.kind == "filter" and (c.count or 0) > 0 then
                    txt = txt .. " " .. tostring(c.count)
                end
                local _, glyphCount = string.gsub(txt, "[^\128-\191]", "")
                local estTextW = glyphCount * fSize * 0.62
                local w = math.max(shk * 0.062, estTextW + padX * 2)
                widths[i] = w
                totalW = totalW + w
                if i > 1 then
                    totalW = totalW + ((c.kind == "toggle") and toggleGap or gap)
                end
            end
            return totalW, widths
        end

        local padX = shk * 0.014
        local totalW, widths = measureChipWidths(showCounts, fontSize, padX)
        if totalW > availW then
            showCounts = false
            padX = shk * 0.010
            totalW, widths = measureChipWidths(false, fontSize, padX)
        end
        if totalW > availW then
            fontSize = math.max(9, math.floor(shk * 0.0155 + 0.5))
            gap = shk * 0.005
            toggleGap = shk * 0.010
            totalW, widths = measureChipWidths(false, fontSize, padX)
        end
        if totalW > availW and totalW > 0 then
            local scale = (availW - gap * (#chips - 1)) / math.max(1, totalW - gap * (#chips - 1))
            for i = 1, #widths do
                widths[i] = math.max(shk * 0.048, widths[i] * scale)
            end
            totalW = availW
        end

        local root = display.newGroup()
        shopUi.topGroup:insert(root)
        shopUi._shopTopControls = root

        local startX = barLeft + math.max(0, (availW - totalW) * 0.5)
        local cursorX = startX

        for i = 1, #chips do
            local c = chips[i]
            if i > 1 then
                cursorX = cursorX + ((c.kind == "toggle") and toggleGap or gap)
            end
            local w = widths[i]
            local cx = cursorX + w * 0.5
            cursorX = cursorX + w

            local cg = display.newGroup()
            cg.x = cx
            cg.y = 0
            root:insert(cg)

            local bg = display.newRoundedRect(cg, 0, 0, w, chipH, shk * 0.008)
            bg.strokeWidth = math.max(1, shk * 0.0022)
            if c.kind == "toggle" then
                if c.active then
                    bg:setFillColor(0.16, 0.34, 0.28, 0.96)
                    bg:setStrokeColor(0.42, 0.80, 0.66, 0.98)
                else
                    bg:setFillColor(0.17, 0.19, 0.21, 0.94)
                    bg:setStrokeColor(0.46, 0.44, 0.38, 0.88)
                end
            else
                if c.active then
                    bg:setFillColor(0.80, 0.58, 0.20, 0.96)
                    bg:setStrokeColor(0.99, 0.82, 0.44, 1.0)
                else
                    bg:setFillColor(0.13, 0.15, 0.16, 0.92)
                    bg:setStrokeColor(0.38, 0.34, 0.26, 0.85)
                end
            end

            local txtStr = c.label
            if showCounts and c.kind == "filter" and (c.count or 0) > 0 then
                txtStr = txtStr .. " " .. tostring(c.count)
            end
            local lbl = display.newText({
                parent = cg,
                text = txtStr,
                x = 0,
                y = 0,
                font = font,
                fontSize = fontSize,
            })
            if lbl then
                if c.kind == "toggle" then
                    if c.active then
                        lbl:setFillColor(0.88, 0.99, 0.93)
                    else
                        lbl:setFillColor(0.85, 0.83, 0.78)
                    end
                else
                    if c.active then
                        lbl:setFillColor(0.08, 0.07, 0.05)
                    else
                        lbl:setFillColor(0.87, 0.85, 0.79)
                    end
                end
                if type(lbl.width) == "number" and lbl.width > (w - shk * 0.010) then
                    local sx = (w - shk * 0.010) / lbl.width
                    lbl.xScale = sx
                    lbl.yScale = sx
                end
            end

            bg:addEventListener("touch", function(ev)
                if ev.phase == "ended" then
                    if c.kind == "toggle" then
                        applyShopCompactMode(shopUi, priv, not (shopUi._shopCompactGrid == true))
                    else
                        applyShopSubFilter(shopUi, priv, c.id)
                    end
                end
                return true
            end)
        end
    end

    local function buildOrUpdateShopScrubber(shopUi, priv)
        if type(shopUi) ~= "table" or not shopUi.insert then
            return
        end
        if type(display) ~= "table" or type(display.newGroup) ~= "function" or type(display.newRoundedRect) ~= "function" then
            return
        end

        if shopUi._shopScrubberGroup and shopUi._shopScrubberGroup.removeSelf then
            pcall(shopUi._shopScrubberGroup.removeSelf, shopUi._shopScrubberGroup)
            shopUi._shopScrubberGroup = nil
        end

        local sw = (type(_G.SW) == "number" and _G.SW) or 1280
        local sh = (type(_G.SH) == "number" and _G.SH) or 720
        local shk = (type(_G.SHK) == "number" and _G.SHK) or sh
        local notch = (type(_G.NOTCH_WIDTH) == "number" and _G.NOTCH_WIDTH) or 0
        local safeW = sw - 2 * notch

        local stripW = math.min(safeW * 0.86, sw * 0.86)
        local btnW = shk * 0.050
        local btnH = shk * 0.032
        local btnGap = shk * 0.014
        local trackW = math.max(shk * 0.25, stripW - 2 * (btnW + btnGap))
        local barY = sh * 0.5 - shk * 0.125 - shk * 0.024

        local grp = display.newGroup()
        grp.x = 0
        grp.y = barY
        grp._trackW = trackW
        shopUi:insert(grp)
        shopUi._shopScrubberGroup = grp

        local font = (type(native) == "table" and native.systemFontBold) or nil
        local arrowSize = math.max(10, math.floor(shk * 0.019 + 0.5))

        local function makeStepBtn(xPos, labelTxt, dirSign)
            local bg = display.newRoundedRect(grp, xPos, 0, btnW, btnH, shk * 0.006)
            bg:setFillColor(0.14, 0.16, 0.17, 0.90)
            bg:setStrokeColor(0.56, 0.45, 0.26, 0.92)
            bg.strokeWidth = math.max(1, shk * 0.002)
            local tx = display.newText({
                parent = grp,
                text = labelTxt,
                x = xPos,
                y = 0,
                font = font,
                fontSize = arrowSize,
            })
            if tx then tx:setFillColor(0.92, 0.82, 0.54) end
            bg:addEventListener("touch", function(ev)
                if ev.phase == "ended" then
                    nudgeShopScroll(shopUi, priv, dirSign * sw * 0.85, 180)
                end
                return true
            end)
        end

        makeStepBtn(-trackW * 0.5 - btnGap - btnW * 0.5, "<", 1)
        makeStepBtn(trackW * 0.5 + btnGap + btnW * 0.5, ">", -1)

        local hitRect = display.newRect(grp, 0, 0, trackW, shk * 0.042)
        hitRect.alpha = 0.01
        hitRect.isHitTestable = true

        local trackBg = display.newRoundedRect(grp, 0, 0, trackW, shk * 0.011, shk * 0.005)
        trackBg:setFillColor(0.12, 0.13, 0.14, 0.90)
        trackBg:setStrokeColor(0.42, 0.36, 0.25, 0.80)
        trackBg.strokeWidth = math.max(1, shk * 0.0016)

        local thumb = display.newRoundedRect(grp, -trackW * 0.4, 0, shk * 0.08, shk * 0.015, shk * 0.007)
        thumb:setFillColor(0.84, 0.62, 0.24, 0.96)
        thumb:setStrokeColor(0.99, 0.86, 0.52, 0.95)
        thumb.strokeWidth = math.max(1, shk * 0.0016)
        grp._thumb = thumb

        local function scrubFromEvent(ev)
            local lx = 0
            if type(grp.contentToLocal) == "function" then
                lx = grp:contentToLocal(ev.x, ev.y)
            else
                lx = (ev.x or 0) - (sw * 0.5)
            end
            local frac = clampNum((lx + trackW * 0.5) / math.max(1, trackW), 0, 1)
            local originX, maxScroll = getShopScrollBounds(shopUi)
            if maxScroll > 0 then
                jumpShopScrollTo(shopUi, priv, originX - frac * maxScroll, 0)
            end
        end

        hitRect:addEventListener("touch", function(ev)
            local stage = type(display.getCurrentStage) == "function" and display.getCurrentStage() or nil
            if ev.phase == "began" then
                if stage and type(stage.setFocus) == "function" then
                    pcall(stage.setFocus, stage, hitRect)
                end
                hitRect._dragging = true
                scrubFromEvent(ev)
                return true
            elseif hitRect._dragging then
                if ev.phase == "moved" then
                    scrubFromEvent(ev)
                elseif ev.phase == "ended" or ev.phase == "cancelled" then
                    hitRect._dragging = false
                    if stage and type(stage.setFocus) == "function" then
                        pcall(stage.setFocus, stage, nil)
                    end
                end
                return true
            end
            return false
        end)

        syncShopScrubberVisual(shopUi)
    end

    local function patchShopCategoryCardTemplate()
        local m = _G.main
        if type(m) ~= "table" or type(m.button) ~= "table" or type(m.button.template) ~= "table" then
            return false
        end
        local tpl = type(m.button.template.table) == "table" and m.button.template.table["shop_v2_category_card"] or nil
        if not tpl and type(m.button.template.get) == "function" then
            local okT, t = pcall(m.button.template.get, m.button.template, "shop_v2_category_card")
            if okT then tpl = t end
        end
        if type(tpl) ~= "table" or tpl.__shopV2PerfPatched then
            return tpl ~= nil
        end
        tpl.__shopV2PerfPatched = true
        ensureResizeInvalidator()

        local origUpdate = tpl.update
        local catGapMap = nil
        local maxColY = nil
        if type(debug) == "table" and type(debug.getupvalue) == "function" and type(origUpdate) == "function" then
            for idx = 1, 6 do
                local _, val = debug.getupvalue(origUpdate, idx)
                if type(val) == "table" and type(val.caps) == "table" then
                    catGapMap = val
                elseif type(val) == "number" and val > 50 then
                    maxColY = val
                end
            end
        end

        tpl.update = function(catCard)
            local mm = _G.main
            if type(mm) ~= "table" or type(mm.interface) ~= "table" or type(mm.shop) ~= "table" then
                if type(origUpdate) == "function" then return origUpdate(catCard) end
                return
            end
            local shopUi = mm.interface:getObj("shop_v2")
            local catData = catCard and catCard.categoryData
            if not catData then
                return
            end

            local catId = catData.id
            local rawList = mm.shop:getCategoryShopListV2(catId) or {}
            local shopList = organizeCategoryOffers(shopUi, catId, rawList)
            local compactOn = (type(shopUi) == "table" and shopUi._shopCompactGrid == true)
            local activeFilter = (type(shopUi) == "table" and shopUi._shopSubFilter) or "all"
            local smallBuilder = (type(mm.shop.uiTemplate) == "table") and mm.shop.uiTemplate["ui_shop_small_card"] or nil

            local rawText = catData.text or ""
            local displayText = rawText
            if FILTERABLE_CATS[catId] and activeFilter ~= "all" then
                local labels = getShopLabels()
                local fLbl = labels[activeFilter] or string.upper(activeFilter)
                displayText = rawText .. " · " .. fLbl .. " (" .. tostring(#shopList) .. ")"
            end
            if catCard.lastRawText ~= displayText then
                catCard.lastRawText = displayText
                if catCard.title and type(catCard.title.setText) == "function" then
                    local upTxt = (type(_G.utf8) == "table" and type(_G.utf8.upper) == "function")
                        and _G.utf8.upper(displayText) or string.upper(displayText)
                    catCard.title:setText(upTxt)
                end
            end
            if catCard.background and type(catCard.background.setFillColor) == "function" then
                catCard.background:setFillColor(catData.bgColor)
            end

            local shk = (type(_G.SHK) == "number" and _G.SHK) or 720
            local limY = maxColY or (catCard.background and catCard.background.height) or (shk * 0.745)
            catCard.cursorX = shk * 0.01
            catCard.cursorY = catCard.startCursorY or 0

            local gapCfg = (type(catGapMap) == "table" and type(catGapMap[catId]) == "table") and catGapMap[catId] or nil
            local extraGapX = (gapCfg and gapCfg.gapX) or 0
            local extraGapY = (gapCfg and gapCfg.gapY) or 0
            local effGapX = (compactOn and FILTERABLE_CATS[catId])
                and math.min(catCard.gapX or 0, shk * 0.011) or (catCard.gapX or 0)
            local effGapY = (compactOn and FILTERABLE_CATS[catId])
                and math.min(catCard.gapY or 0, shk * 0.014) or (catCard.gapY or 0)

            local bgW = (catCard.background and type(catCard.background.getWidth) == "function" and catCard.background:getWidth())
                or (catCard.background and catCard.background.width) or 0
            local colMaxW = 0
            local minLeft = 0
            local maxRight = bgW
            local seenIds = {}
            local slots = {}
            local slotsById = {}

            for i = 1, #shopList do
                local shopData = shopList[i]
                local offerId = shopData and shopData.id
                if offerId ~= nil then
                    seenIds[offerId] = true
                    local effBuilder = shopData.uiBuilder
                    local effTemplateId = shopData.uiTemplateId
                    if compactOn and smallBuilder and canUseCompactSmallCard(shopData) then
                        effBuilder = smallBuilder
                        effTemplateId = "ui_shop_small_card"
                    end
                    local cardW, cardH, cardObj = getOfferSlotDims(shopUi, catCard, catId, shopData, effBuilder, effTemplateId)
                    if cardW > 0 or cardH > 0 then
                        if (catCard.cursorY + cardH) > limY then
                            catCard.cursorY = catCard.startCursorY or 0
                            catCard.cursorX = catCard.cursorX + colMaxW + effGapX + extraGapX * 2
                            colMaxW = 0
                        end
                        local cx = catCard.cursorX + extraGapX
                        local cy = catCard.cursorY + extraGapY
                        catCard.cursorY = cy + cardH + effGapY
                        if colMaxW < cardW then colMaxW = cardW end
                        if cx < minLeft then minLeft = cx end
                        if (cx + cardW) > maxRight then maxRight = cx + cardW end

                        local slot = {
                            id = offerId,
                            shopData = shopData,
                            uiTemplateId = effTemplateId,
                            uiBuilder = effBuilder,
                            x = cx,
                            y = cy,
                            w = cardW,
                            h = cardH,
                        }
                        slots[#slots + 1] = slot
                        slotsById[offerId] = slot

                        if cardObj then
                            cardObj.x = cx
                            cardObj.y = cy
                        end
                    end
                end
            end

            if type(catCard.cardTable) == "table" then
                local keptMat = 0
                for k, cObj in pairs(catCard.cardTable) do
                    if cObj and not seenIds[k] then
                        if type(cObj.removeSelf) == "function" then
                            cObj:removeSelf()
                        end
                        catCard.cardTable[k] = nil
                        if shopUi and type(shopUi.cardUpdateOnTick) == "table" and shopUi.cardUpdateOnTick[catId] == cObj then
                            shopUi.cardUpdateOnTick[catId] = nil
                        end
                    elseif cObj and cObj.removeSelf then
                        keptMat = keptMat + 1
                    end
                end
                catCard._matCount = keptMat
            else
                catCard._matCount = 0
            end

            if type(display) == "table" and type(display.newRect) == "function" then
                if not catCard._shopRightSpacer or not catCard._shopRightSpacer.removeSelf then
                    local sp = display.newRect(catCard, 0, 0, 1, 1)
                    sp.anchorX = 0
                    sp.anchorY = 0
                    sp.alpha = 0
                    sp.isHitTestable = false
                    catCard._shopRightSpacer = sp
                end
                catCard._shopRightSpacer.x = math.max(0, maxRight - 1)
                catCard._shopRightSpacer.y = 0

                if minLeft < 0 then
                    if not catCard._shopLeftSpacer or not catCard._shopLeftSpacer.removeSelf then
                        local lsp = display.newRect(catCard, 0, 0, 1, 1)
                        lsp.anchorX = 0
                        lsp.anchorY = 0
                        lsp.alpha = 0
                        lsp.isHitTestable = false
                        catCard._shopLeftSpacer = lsp
                    end
                    catCard._shopLeftSpacer.x = minLeft
                    catCard._shopLeftSpacer.y = 0
                elseif catCard._shopLeftSpacer and catCard._shopLeftSpacer.removeSelf then
                    catCard._shopLeftSpacer:removeSelf()
                    catCard._shopLeftSpacer = nil
                end
            end

            catCard.contWidth = math.max(bgW, maxRight - minLeft)
            catCard._shopSlots = slots
            catCard._shopSlotsById = slotsById

            if catId == "daily_offer" then
                local adObj = mm.shop:getDailyOfferResetAd()
                if adObj and not catCard.fullResetAdButton then
                    catCard.fullResetAdButton = mm.button:create({
                        parent = catCard,
                        id = "shop_v2_daily_reset_ad",
                        right = colMaxW + shk * 0.005,
                        y = shk * 0.034,
                    })
                end
                if catCard.fullResetAdButton then
                    catCard.fullResetAdButton.adObj = adObj
                    if type(catCard.fullResetAdButton.update) == "function" then
                        catCard.fullResetAdButton:update()
                    end
                end
            end
        end
        return true
    end

    local function detachShopScrollWatcher(shopUi)
        if type(shopUi) ~= "table" then
            return
        end
        if type(Runtime) == "table" and type(Runtime.removeEventListener) == "function" then
            if shopUi._shopScrollWatcher then
                pcall(Runtime.removeEventListener, Runtime, "enterFrame", shopUi._shopScrollWatcher)
                shopUi._shopScrollWatcher = nil
            end
            if shopUi._shopMouseListener then
                pcall(Runtime.removeEventListener, Runtime, "mouse", shopUi._shopMouseListener)
                shopUi._shopMouseListener = nil
            end
            if shopUi._shopKeyListener then
                pcall(Runtime.removeEventListener, Runtime, "key", shopUi._shopKeyListener)
                shopUi._shopKeyListener = nil
            end
        else
            shopUi._shopScrollWatcher = nil
            shopUi._shopMouseListener = nil
            shopUi._shopKeyListener = nil
        end
    end

    local function attachShopScrollWatcher(shopUi, priv)
        if type(shopUi) ~= "table" or type(Runtime) ~= "table" or type(Runtime.addEventListener) ~= "function" then
            return
        end
        if not shopUi._shopScrollWatcher then
            shopUi._shopScrollWatcher = function()
                if not shopUi.isOpen or not shopUi.mainCont or not shopUi.mainCont.body or not shopUi.mainCont.body.removeSelf then
                    detachShopScrollWatcher(shopUi)
                    return
                end
                local curX = (type(shopUi.mainCont.getScrollPosX) == "function" and shopUi.mainCont:getScrollPosX()) or 0
                local sw = (type(_G.SW) == "number" and _G.SW) or 1280
                if shopUi._lastScrubberScrollX == nil or math.abs(curX - shopUi._lastScrubberScrollX) >= 4 then
                    shopUi._lastScrubberScrollX = curX
                    syncShopScrubberVisual(shopUi, curX)
                end
                if shopUi._lastPerfScrollX == nil or math.abs(curX - shopUi._lastPerfScrollX) >= (sw * 0.12) then
                    shopUi._lastPerfScrollX = curX
                    syncVisibleShopCards(shopUi, false, curX)
                end
            end
            Runtime:addEventListener("enterFrame", shopUi._shopScrollWatcher)
        end

        if not shopUi._shopMouseListener then
            shopUi._shopMouseListener = function(ev)
                if type(ev) ~= "table" or ev.type ~= "scroll" then
                    return false
                end
                if not isShopTopInteractive(shopUi) then
                    return false
                end
                local dy = (type(ev.scrollY) == "number" and ev.scrollY) or 0
                local dx = (type(ev.scrollX) == "number" and ev.scrollX) or 0
                local raw = (math.abs(dx) > math.abs(dy)) and dx or dy
                if raw == 0 then
                    return false
                end
                local sw = (type(_G.SW) == "number" and _G.SW) or 1280
                local sign = (raw > 0) and 1 or -1
                local notches = clampNum(math.floor(math.abs(raw) / 120 + 0.5), 1, 3)
                nudgeShopScroll(shopUi, priv, -sign * sw * 0.38 * notches, 110)
                return true
            end
            Runtime:addEventListener("mouse", shopUi._shopMouseListener)
        end

        if not shopUi._shopKeyListener then
            shopUi._shopKeyListener = function(ev)
                if type(ev) ~= "table" or ev.phase ~= "down" then
                    return false
                end
                if not isShopTopInteractive(shopUi) then
                    return false
                end
                local key = ev.keyName
                local sw = (type(_G.SW) == "number" and _G.SW) or 1280
                if key == "left" or key == "a" then
                    nudgeShopScroll(shopUi, priv, sw * 0.45, 130)
                    return true
                elseif key == "right" or key == "d" then
                    nudgeShopScroll(shopUi, priv, -sw * 0.45, 130)
                    return true
                elseif key == "pageUp" then
                    nudgeShopScroll(shopUi, priv, sw * 0.85, 160)
                    return true
                elseif key == "pageDown" then
                    nudgeShopScroll(shopUi, priv, -sw * 0.85, 160)
                    return true
                elseif key == "home" then
                    local originX = getShopScrollBounds(shopUi)
                    jumpShopScrollTo(shopUi, priv, originX, 160)
                    return true
                elseif key == "end" then
                    local originX, maxScroll = getShopScrollBounds(shopUi)
                    jumpShopScrollTo(shopUi, priv, originX - maxScroll, 160)
                    return true
                end
                return false
            end
            Runtime:addEventListener("key", shopUi._shopKeyListener)
        end
    end

    perf.setSubFilter = function(filterId)
        local shopUi = getActiveShopUi()
        return applyShopSubFilter(shopUi, activeShopPriv, filterId)
    end

    perf.setCompactGrid = function(enabled)
        local shopUi = getActiveShopUi()
        return applyShopCompactMode(shopUi, activeShopPriv, enabled)
    end

    perf.scrubToFraction = function(frac)
        local shopUi = getActiveShopUi()
        if not shopUi then return false end
        local originX, maxScroll = getShopScrollBounds(shopUi)
        local clamped = clampNum(tonumber(frac) or 0, 0, 1)
        return jumpShopScrollTo(shopUi, activeShopPriv, originX - clamped * maxScroll, 0)
    end

    local function patchShopV2WindowDef(def)
        if type(def) ~= "table" or def.id ~= "shop_v2" or def.__shopV2PerfPatched then
            return
        end
        def.__shopV2PerfPatched = true
        patchShopCategoryCardTemplate()

        if type(def.close) == "function" then
            local origClose = def.close
            def.close = function(selfUi, ...)
                detachShopScrollWatcher(selfUi)
                return origClose(selfUi, ...)
            end
        end

        local priv = nil
        if type(debug) == "table" and type(debug.getupvalue) == "function" and type(def.update) == "function" then
            for idx = 1, 6 do
                local _, val = debug.getupvalue(def.update, idx)
                if type(val) == "table" and type(val.updateCategoryCards) == "function" and type(val.onScrollMove) == "function" then
                    priv = val
                    break
                end
            end
        end
        if not priv then
            return
        end
        activeShopPriv = priv

        local origUpdateCards = priv.updateCategoryCards
        priv.updateCategoryCards = function(shopUi, ...)
            patchShopCategoryCardTemplate()
            local t0 = nowTimerMs()
            if type(shopUi) == "table" then
                refreshShopFilterMetadata(shopUi)
            end
            local res = origUpdateCards(shopUi, ...)
            if type(shopUi) == "table" then
                if shopUi.offerId and shopUi.selectedCategory and type(shopUi.categoryCardTable) == "table" then
                    local cCard = shopUi.categoryCardTable[shopUi.selectedCategory]
                    local targetSlot = cCard and cCard._shopSlotsById and cCard._shopSlotsById[shopUi.offerId] or nil
                    if targetSlot then
                        materializeOfferSlot(shopUi, cCard, shopUi.selectedCategory, targetSlot, true)
                    end
                end
                buildOrUpdateShopTopControls(shopUi, priv)
                buildOrUpdateShopScrubber(shopUi, priv)
                local curX = (shopUi.mainCont and type(shopUi.mainCont.getScrollPosX) == "function" and shopUi.mainCont:getScrollPosX()) or 0
                shopUi._lastPerfScrollX = curX
                shopUi._lastScrubberScrollX = curX
                syncVisibleShopCards(shopUi, true, curX)
                attachShopScrollWatcher(shopUi, priv)
            end
            perf.stats.lastUpdateCardsMs = nowTimerMs() - t0
            return res
        end

        local origOnScrollMove = priv.onScrollMove
        priv.onScrollMove = function(...)
            local res = origOnScrollMove(...)
            local shopUi = getActiveShopUi()
            if shopUi and shopUi.mainCont and type(shopUi.mainCont.getScrollPosX) == "function" then
                local curX = shopUi.mainCont:getScrollPosX() or 0
                syncShopScrubberVisual(shopUi, curX)
                local sw = (type(_G.SW) == "number" and _G.SW) or 1280
                if shopUi._lastPerfScrollX == nil or math.abs(curX - shopUi._lastPerfScrollX) >= (sw * 0.12) then
                    shopUi._lastPerfScrollX = curX
                    syncVisibleShopCards(shopUi, false, curX)
                end
            end
            return res
        end

        if type(def.obj) == "table" then
            for i = 1, #def.obj do
                local objDef = def.obj[i]
                if type(objDef) == "table" and objDef.id == "mainCont" then
                    objDef.listener = priv.onScrollMove
                end
            end
        end

        if type(priv.scrollToCategory) == "function" then
            local origScrollToCat = priv.scrollToCategory
            priv.scrollToCategory = function(catId, timeMs, ...)
                local shopUi = getActiveShopUi()
                if shopUi and not FILTERABLE_CATS[catId] and shopUi._shopSubFilter and shopUi._shopSubFilter ~= "all" then
                    shopUi._shopSubFilter = "all"
                    perf.stats.subFilter = "all"
                    priv.updateCategoryCards(shopUi)
                end
                if shopUi and shopUi.mainCont and type(shopUi.categoryCardTable) == "table" then
                    local cCard = shopUi.categoryCardTable[catId]
                    if cCard and type(cCard.x) == "number" then
                        local contW = shopUi.mainCont.width or ((type(_G.SW) == "number" and _G.SW) or 1280)
                        local catW = cCard.contWidth or 0
                        local estScrollX = -(cCard.x - catW * 0.5 + contW * 0.5)
                        syncVisibleShopCards(shopUi, false, estScrollX)
                    end
                end
                local res = origScrollToCat(catId, timeMs, ...)
                if shopUi then
                    syncVisibleShopCards(shopUi, false)
                end
                return res
            end
        end

        if type(priv.scrollToOffer) == "function" then
            local origScrollToOffer = priv.scrollToOffer
            priv.scrollToOffer = function(shopUi, ...)
                if type(shopUi) == "table" and shopUi.offerId and shopUi.selectedCategory and type(shopUi.categoryCardTable) == "table" then
                    if shopUi._shopSubFilter and shopUi._shopSubFilter ~= "all" then
                        local cCard0 = shopUi.categoryCardTable[shopUi.selectedCategory]
                        if not (cCard0 and cCard0._shopSlotsById and cCard0._shopSlotsById[shopUi.offerId]) then
                            shopUi._shopSubFilter = "all"
                            perf.stats.subFilter = "all"
                            priv.updateCategoryCards(shopUi)
                        end
                    end
                    local cCard = shopUi.categoryCardTable[shopUi.selectedCategory]
                    local targetSlot = cCard and cCard._shopSlotsById and cCard._shopSlotsById[shopUi.offerId] or nil
                    if targetSlot then
                        materializeOfferSlot(shopUi, cCard, shopUi.selectedCategory, targetSlot, true)
                    end
                end
                local res = origScrollToOffer(shopUi, ...)
                if type(timer) == "table" and type(timer.performWithDelay) == "function" then
                    timer.performWithDelay(2, function()
                        if type(shopUi) == "table" and shopUi.isOpen then
                            syncVisibleShopCards(shopUi, false)
                        end
                    end)
                end
                return res
            end
        end
    end

    ModAPI.onModule("lib.interface.ui_logic", function(uiLogic)
        if type(uiLogic) ~= "table" or type(uiLogic.init) ~= "function" or uiLogic.__shopV2PerfUiHooked then
            return uiLogic
        end
        uiLogic.__shopV2PerfUiHooked = true
        local origInit = uiLogic.init
        uiLogic.init = function(selfObj, def, ...)
            if type(def) == "table" and def.id == "shop_v2" then
                patchShopV2WindowDef(def)
            end
            return origInit(selfObj, def, ...)
        end
        return uiLogic
    end)

    if type(_G.main) == "table" and type(_G.main.interface) == "table" and type(_G.main.interface.table) == "table" then
        patchShopV2WindowDef(_G.main.interface.table["shop_v2"])
    end

    writeModLog("geiger_performance_pack: installed Caps Shop v2 virtualization & sub-filters (v2)")
    return perf, "mod_installed"
end
    return installShopV2PerformanceHooks()
end
