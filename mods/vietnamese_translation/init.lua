-- Vietnamese Translation (Tiếng Việt) for Day R 1.920.1.2+ (ModLoader v4.0, Lua 5.1)
-- Injects "vi" (Tiếng Việt) with a clean-room Vietnam flag directly into Day R's native Language Settings
-- while preserving 100% genuine English ("en") and supporting instant live language switching without restart.

local ModAPI = ...
if not ModAPI then
    ModAPI = _G.ModAPI
end
local unpack = table.unpack or unpack

local MOD_ID = "vietnamese_translation"
local MOD_VERSION = "2.1.4"
local VI_FONT_FILE = "freemono_bold.ttf"
local VI_FONT_NAME = "freemono_bold"
local CACHE_FILE = "dayr_vi_dict_v2.cache"

local sbyte, sfind, slower, ssub = string.byte, string.find, string.lower, string.sub

local BAD_FONTS = {
    ["russo_one"] = true,
    ["russo_one.ttf"] = true,
    ["otomanopee"] = true,
    ["otomanopee.ttf"] = true,
}

-- Register clean-room 128x128 Vietnam flag texture at virtual path image/lang/vi.png
if ModAPI and type(ModAPI.registerAssets) == "function" then
    ModAPI.registerAssets(MOD_ID, {
        ["image/lang/vi.png"] = "image/lang/vi.png",
    })
end

local viActiveCached = false
local viPacksLoaded = false
local ensureTranslationPacksLoaded

local function readSettingLanguage()
    local m = _G.main
    if type(m) == "table" and type(m.setting) == "table" and type(m.setting.get) == "function" then
        local okL, lang = pcall(m.setting.get, m.setting, "language")
        if okL and type(lang) == "string" and lang ~= "" then
            return lang
        end
    end
    return nil
end

local function refreshViActiveCache(explicitLang)
    if type(explicitLang) == "string" and explicitLang ~= "" then
        viActiveCached = (explicitLang == "vi")
        return viActiveCached
    end
    local lang = readSettingLanguage()
    if lang ~= nil then
        viActiveCached = (lang == "vi")
    end
    return viActiveCached
end

local function isVietnameseActive()
    return viActiveCached
end

-- Detect Vietnamese-specific UTF-8 multi-byte sequences so "Tiếng Việt" renders cleanly even when game is in EN/RU
local function hasVietnameseChars(str)
    if type(str) ~= "string" or str == "" then
        return false
    end
    local len = #str
    local i = 1
    while i <= len do
        local b1 = sbyte(str, i)
        if b1 >= 192 then
            local b2 = sbyte(str, i + 1) or 0
            -- U+1EA0..U+1EF9 (E1 BA .. E1 BB) or Ă/ă/Đ/đ (C4 82/83/90/91) or Ơ/ơ/Ư/ư (C6 A0/A1/AF/B0)
            if (b1 == 225 and (b2 == 186 or b2 == 187))
                or (b1 == 196 and (b2 == 130 or b2 == 131 or b2 == 144 or b2 == 145))
                or (b1 == 198 and (b2 == 160 or b2 == 161 or b2 == 175 or b2 == 176)) then
                return true
            end
        end
        i = i + 1
    end
    return false
end

local function remapFont(fontVal, forceViFont)
    if not forceViFont and not isVietnameseActive() then
        return fontVal
    end
    if type(fontVal) == "string" then
        if BAD_FONTS[slower(fontVal)] then
            return VI_FONT_FILE
        end
    end
    return fontVal
end

local function installFontRedirect()
    if _G.__vi_translation_font_hooked then
        return
    end
    _G.__vi_translation_font_hooked = true

    if type(native) == "table" and type(native.newFont) == "function" then
        local origNewFont = native.newFont
        native.newFont = function(fontName, fontSize)
            return origNewFont(remapFont(fontName, false), fontSize)
        end
    end

    if type(display) == "table" and type(display.newText) == "function" then
        local origNewText = display.newText
        display.newText = function(a1, ...)
            local extraCount = select("#", ...)
            if extraCount == 0 and type(a1) == "table" then
                if not viActiveCached and not hasVietnameseChars(a1.text) then
                    return origNewText(a1)
                end
                local origFont = a1.font
                if origFont ~= nil then
                    local mapped = remapFont(origFont, true)
                    if mapped ~= origFont then
                        local copy = {}
                        for k, v in pairs(a1) do
                            copy[k] = v
                        end
                        copy.font = mapped
                        return origNewText(copy)
                    end
                end
                return origNewText(a1)
            end

            local a2 = (...)
            local txtArg = (type(a1) == "string" and a1) or (type(a2) == "string" and a2) or nil
            if not viActiveCached and not hasVietnameseChars(txtArg) then
                return origNewText(a1, ...)
            end

            local n = extraCount + 1
            local args = { a1, ... }
            local fontStartIdx = (type(a1) == "string") and 2 or 3
            for i = fontStartIdx, n do
                if type(args[i]) == "string" and BAD_FONTS[slower(args[i])] then
                    args[i] = VI_FONT_FILE
                end
            end
            return origNewText(unpack(args, 1, n))
        end
    end
end

installFontRedirect()

-- Resolve directory of this init.lua for headless simulation fallback.
local scriptDir = ""
if debug and type(debug.getinfo) == "function" then
    local info = debug.getinfo(1, "S")
    if info and type(info.source) == "string" and ssub(info.source, 1, 1) == "@" then
        local p = ssub(info.source, 2)
        scriptDir = string.match(p, "^(.*[/\\])[^/\\]+$") or ""
    end
end

local function resolveExistingFile(relPath, lfs)
    local dirs = {}
    if type(system) == "table" then
        if system.DocumentsDirectory ~= nil then dirs[#dirs + 1] = system.DocumentsDirectory end
        if system.ResourceDirectory ~= nil then dirs[#dirs + 1] = system.ResourceDirectory end
    end
    if type(system) == "table" and type(system.pathForFile) == "function" then
        for _, dir in ipairs(dirs) do
            local full = system.pathForFile(relPath, dir)
            if type(full) == "string" and full ~= "" then
                if lfs and type(lfs.attributes) == "function" then
                    local attr = lfs.attributes(full)
                    if type(attr) == "table" and attr.mode == "file" then
                        return full, attr
                    end
                else
                    local fh = io.open(full, "rb")
                    if fh then
                        fh:close()
                        return full, nil
                    end
                end
            end
        end
    end
    if scriptDir ~= "" then
        local subRel = string.gsub(relPath, "^mods/" .. MOD_ID .. "/", "")
        local p = scriptDir .. subRel
        if lfs and type(lfs.attributes) == "function" then
            local attr = lfs.attributes(p)
            if type(attr) == "table" and attr.mode == "file" then
                return p, attr
            end
        else
            local fh = io.open(p, "rb")
            if fh then
                fh:close()
                return p, nil
            end
        end
    end
    return nil, nil
end

local function readFileRelative(relPath)
    local full = resolveExistingFile(relPath, nil)
    if full then
        local fh = io.open(full, "rb")
        if fh then
            local raw = fh:read("*a")
            fh:close()
            return raw
        end
    end
    return nil
end

local okJson, jsonMod = pcall(require, "json")
local function decodeJsonSafe(raw)
    if type(raw) ~= "string" or raw == "" then
        return nil
    end
    if ssub(raw, 1, 3) == "\239\187\191" then
        raw = ssub(raw, 4)
    end
    if okJson and type(jsonMod) == "table" and type(jsonMod.decode) == "function" then
        local okD, dec = pcall(jsonMod.decode, raw)
        if okD and type(dec) == "table" then
            return dec
        end
    end
    local pos = 1
    local len = #raw
    local function skipWs()
        local _, wsEnd = sfind(raw, "^%s+", pos)
        if wsEnd then
            pos = wsEnd + 1
        end
    end
    local function utf8Encode(cp)
        if cp < 0x80 then
            return string.char(cp)
        elseif cp < 0x800 then
            return string.char(0xC0 + math.floor(cp / 64), 0x80 + (cp % 64))
        else
            return string.char(0xE0 + math.floor(cp / 4096), 0x80 + (math.floor(cp / 64) % 64), 0x80 + (cp % 64))
        end
    end
    local function parseString()
        pos = pos + 1
        local startSeg = pos
        local out = nil
        while pos <= len do
            local hit = sfind(raw, '["\\]', pos)
            if not hit then
                if out then
                    out[#out + 1] = ssub(raw, startSeg, len)
                    pos = len + 1
                    return table.concat(out)
                end
                pos = len + 1
                return ssub(raw, startSeg, len)
            end
            local ch = ssub(raw, hit, hit)
            if ch == '"' then
                local tail = ssub(raw, startSeg, hit - 1)
                pos = hit + 1
                if not out then
                    return tail
                end
                if tail ~= "" then
                    out[#out + 1] = tail
                end
                return table.concat(out)
            else
                out = out or {}
                if hit > startSeg then
                    out[#out + 1] = ssub(raw, startSeg, hit - 1)
                end
                local esc = ssub(raw, hit + 1, hit + 1)
                if esc == "n" then out[#out + 1] = "\n"; pos = hit + 2
                elseif esc == "r" then out[#out + 1] = "\r"; pos = hit + 2
                elseif esc == "t" then out[#out + 1] = "\t"; pos = hit + 2
                elseif esc == "u" then
                    local hex = ssub(raw, hit + 2, hit + 5)
                    local cp = tonumber(hex, 16)
                    if cp then
                        out[#out + 1] = utf8Encode(cp)
                        pos = hit + 6
                    else
                        out[#out + 1] = "u"
                        pos = hit + 2
                    end
                else
                    out[#out + 1] = esc
                    pos = hit + 2
                end
                startSeg = pos
            end
        end
        return out and table.concat(out) or ""
    end
    skipWs()
    local first = ssub(raw, pos, pos)
    if first == "[" then
        local arr = {}
        pos = pos + 1
        while pos <= len do
            skipWs()
            if ssub(raw, pos, pos) == "]" then pos = pos + 1; break end
            if ssub(raw, pos, pos) == '"' then
                arr[#arr + 1] = parseString()
            end
            skipWs()
            if ssub(raw, pos, pos) == "," then pos = pos + 1 end
        end
        return arr
    elseif first == "{" then
        local obj = {}
        pos = pos + 1
        while pos <= len do
            skipWs()
            if ssub(raw, pos, pos) == "}" then pos = pos + 1; break end
            if ssub(raw, pos, pos) == '"' then
                local k = parseString()
                skipWs()
                if ssub(raw, pos, pos) == ":" then pos = pos + 1 end
                skipWs()
                if ssub(raw, pos, pos) == '"' then
                    obj[k] = parseString()
                end
            end
            skipWs()
            if ssub(raw, pos, pos) == "," then pos = pos + 1 end
        end
        return obj
    end
    return nil
end

local VI_MAP = {}
local VI_COUNT = 0

local VI_FLAG_STRINGS = {
    { "language.vi", "Tiếng Việt" },
    { "language_choose_vi", "Bạn có muốn đổi ngôn ngữ trò chơi sang Tiếng Việt không?" },
    { "language_vi", "Do you want to change the game language to Vietnamese?" },
    { "lang_cancel.vi", "Hủy" },
    { "lang_ok.vi", "Đồng ý" },
}

local NATIVE_LANG_NAMES = {
    ru = "Русский",
    en = "English",
    vi = "Tiếng Việt",
    br = "Português",
    de = "Deutsch",
    es = "Español",
    fr = "Français",
    id = "Indonesia",
    it = "Italiano",
    ko = "한국어",
    ja = "日本語",
    ch = "简体中文",
    ch_tr = "繁體中文",
}

local function resolveDictCachePath()
    if type(system) ~= "table" or type(system.pathForFile) ~= "function" then
        return nil
    end
    for _, base in ipairs({ system.CachesDirectory, system.DocumentsDirectory }) do
        if base ~= nil then
            local p = system.pathForFile(CACHE_FILE, base)
            if type(p) == "string" and p ~= "" then
                return p
            end
        end
    end
    return nil
end

local function computeManifestStamp(manifest, lfs)
    local parts = {}
    for i = 1, #manifest do
        local fname = manifest[i]
        if type(fname) == "string" and fname ~= "" then
            local rel = "mods/vietnamese_translation/translations/" .. fname
            local sz = 0
            local mtime = 0
            local abs, attr = resolveExistingFile(rel, lfs)
            if type(attr) == "table" then
                sz = tonumber(attr.size) or 0
                mtime = tonumber(attr.modification) or 0
            elseif abs then
                local fh = io.open(abs, "rb")
                if fh then
                    sz = tonumber(fh:seek("end")) or 0
                    fh:close()
                end
            end
            parts[#parts + 1] = fname .. "=" .. tostring(sz) .. ":" .. tostring(mtime)
        end
    end
    return "VIDICT3:" .. MOD_VERSION .. ":" .. table.concat(parts, ",")
end

local function tryLoadDictCache(expectedStamp)
    local cachePath = resolveDictCachePath()
    if not cachePath or not expectedStamp then
        return false
    end
    local f = io.open(cachePath, "rb")
    if not f then
        return false
    end
    local blob = f:read("*a")
    f:close()
    if type(blob) ~= "string" or #blob < 16 then
        return false
    end
    local nl = sfind(blob, "\n", 1, true)
    if not nl or ssub(blob, 1, nl - 1) ~= expectedStamp then
        return false
    end
    local pos = nl + 1
    local len = #blob
    local cnt = 0
    while pos <= len do
        local kEnd = sfind(blob, "\0", pos, true)
        if not kEnd then
            break
        end
        local vEnd = sfind(blob, "\0", kEnd + 1, true)
        if not vEnd then
            break
        end
        local k = ssub(blob, pos, kEnd - 1)
        local v = ssub(blob, kEnd + 1, vEnd - 1)
        if k ~= "" and v ~= "" then
            if VI_MAP[k] == nil then
                cnt = cnt + 1
            end
            VI_MAP[k] = v
        end
        pos = vEnd + 1
    end
    if cnt > 0 then
        VI_COUNT = cnt
        return true
    end
    return false
end

local function writeDictCache(stamp)
    local cachePath = resolveDictCachePath()
    if not cachePath or not stamp then
        return
    end
    local chunks = { stamp, "\n" }
    for k, v in pairs(VI_MAP) do
        chunks[#chunks + 1] = k
        chunks[#chunks + 1] = "\0"
        chunks[#chunks + 1] = v
        chunks[#chunks + 1] = "\0"
    end
    local wf = io.open(cachePath, "wb")
    if wf then
        wf:write(table.concat(chunks))
        wf:flush()
        wf:close()
    end
end

local function loadTranslationPacks()
    local manifestRaw = readFileRelative("mods/vietnamese_translation/translations/manifest.json")
    local manifest = decodeJsonSafe(manifestRaw)
    if type(manifest) ~= "table" then
        ModAPI.log(MOD_ID .. ": failed to load translations/manifest.json")
        return false
    end
    local okLfs, lfs = pcall(require, "lfs")
    if not okLfs then
        lfs = nil
    end
    local stamp = computeManifestStamp(manifest, lfs)
    if stamp and tryLoadDictCache(stamp) then
        for i = 1, #VI_FLAG_STRINGS do
            VI_MAP[VI_FLAG_STRINGS[i][1]] = VI_FLAG_STRINGS[i][2]
        end
        ModAPI.log(string.format("%s: loaded %d translation key(s) [dict-cache]", MOD_ID, VI_COUNT))
        return true
    end
    local loadedPacks = 0
    local stampParts = {}
    for _, fname in ipairs(manifest) do
        if type(fname) == "string" and fname ~= "" then
            local raw = readFileRelative("mods/vietnamese_translation/translations/" .. fname)
            stampParts[#stampParts + 1] = fname .. "=" .. tostring(type(raw) == "string" and #raw or 0) .. ":0"
            local tbl = decodeJsonSafe(raw)
            if type(tbl) == "table" then
                loadedPacks = loadedPacks + 1
                for k, v in pairs(tbl) do
                    if type(k) == "string" and type(v) == "string" and v ~= "" then
                        if VI_MAP[k] == nil then
                            VI_COUNT = VI_COUNT + 1
                        end
                        VI_MAP[k] = v
                    end
                end
            else
                ModAPI.log(MOD_ID .. ": failed to decode pack " .. tostring(fname))
            end
        end
    end
    for i = 1, #VI_FLAG_STRINGS do
        VI_MAP[VI_FLAG_STRINGS[i][1]] = VI_FLAG_STRINGS[i][2]
    end
    if VI_COUNT > 0 then
        local cacheStamp = stamp or ("VIDICT3:" .. MOD_VERSION .. ":" .. table.concat(stampParts, ","))
        writeDictCache(cacheStamp)
    end
    ModAPI.log(string.format("%s: loaded %d translation key(s) from %d pack(s)", MOD_ID, VI_COUNT, loadedPacks))
    return true
end

ensureTranslationPacksLoaded = function()
    if viPacksLoaded then
        return
    end
    if loadTranslationPacks() then
        viPacksLoaded = true
    end
end

if refreshViActiveCache() then
    ensureTranslationPacksLoaded()
end

-- 1. Inject "vi" into Day R's native languageList (top row right beside Russian & English!)
ModAPI.onModule("lib.config.game_config", function(cfg)
    if type(cfg) == "table" and type(cfg.languageList) == "table" then
        local exists = false
        for i = 1, #cfg.languageList do
            if cfg.languageList[i] == "vi" then
                exists = true
                break
            end
        end
        if not exists then
            local insertIdx = math.min(#cfg.languageList + 1, 3)
            table.insert(cfg.languageList, insertIdx, "vi")
        end
    end
    return cfg
end)

-- 2. Ensure vi_flag is registered in image_list even if image_list loads before game_config
ModAPI.onModule("lib.interface.image_list", function(list)
    if type(list) == "table" then
        local found = false
        for i = 1, #list do
            if type(list[i]) == "table" and list[i].id == "vi_flag" then
                found = true
                break
            end
        end
        if not found then
            list[#list + 1] = {
                id = "vi_flag",
                pathFile = "image/lang/vi.png",
                width = 128,
                height = 128,
            }
        end
    end
    return list
end)

-- 3. Configure freemono_bold exclusively for "vi" while keeping "en" fonts 100% vanilla!
ModAPI.onModule("lib.config.file_config", function(cfg)
    if type(cfg) == "table" and type(cfg.fontLocalTable) == "table" then
        cfg.fontLocalTable.vi = { font = VI_FONT_NAME, isOnly = true }
    end
    return cfg
end)

-- 4. Register virtual lib.localization.vi & lib.localization.vi_v2 modules without mutating English!
local GENERATOR_KEYS = {
    ["barrel.name"] = true,
    ["moonshine.name"] = true,
    ["apple_wine.name"] = true,
    ["whiskey.name"] = true,
    ["aquavit.name"] = true,
}
local TRACKED_BASE_KEYS = {}
for key in pairs(GENERATOR_KEYS) do TRACKED_BASE_KEYS[key] = true end
for _, row in ipairs(VI_FLAG_STRINGS) do TRACKED_BASE_KEYS[row[1]] = true end

local function translateEnglishRows(enTbl, trackBaseKeys)
    local out = {}
    local seen = {}
    if type(enTbl) == "table" then
        if #enTbl > 0 then
            for i = 1, #enTbl do
                local row = enTbl[i]
                if type(row) == "table" and type(row[1]) == "string" then
                    local k = row[1]
                    local value = VI_MAP[k] or row[2]
                    out[#out + 1] = { k, value }
                    if trackBaseKeys and TRACKED_BASE_KEYS[k] then
                        seen[k] = type(value) == "string" and value ~= ""
                    end
                end
            end
        else
            for k, v in pairs(enTbl) do
                if type(k) == "string" and type(v) == "string" then
                    local value = VI_MAP[k] or v
                    out[#out + 1] = { k, value }
                    if trackBaseKeys and TRACKED_BASE_KEYS[k] then
                        seen[k] = value ~= ""
                    end
                end
            end
        end
    end
    return out, seen
end

local function buildTranslatedFromEnglish(enModName, includeFlagMeta)
    ensureTranslationPacksLoaded()
    local out, seen
    for attempt = 1, 2 do
        local okEn, enTbl = pcall(require, enModName)
        package.loaded[enModName] = nil
        out, seen = translateEnglishRows(okEn and enTbl, includeFlagMeta)
        -- The generated fermentation names read these fields before our post-load hooks.
        local complete = #out > 0
        if complete and includeFlagMeta then
            for key in pairs(GENERATOR_KEYS) do
                if not seen[key] then
                    complete = false
                    break
                end
            end
        end
        if complete then break end
        if attempt == 2 then
            error(MOD_ID .. ": incomplete " .. enModName
                .. (okEn and "" or (": " .. tostring(enTbl))), 0)
        end
        ModAPI.log(MOD_ID .. ": reloading incomplete base " .. enModName)
    end
    if includeFlagMeta then
        for i = 1, #VI_FLAG_STRINGS do
            local fk, fv = VI_FLAG_STRINGS[i][1], VI_FLAG_STRINGS[i][2]
            if not seen[fk] then
                out[#out + 1] = { fk, fv }
                seen[fk] = true
            end
        end
    end
    ModAPI.log(string.format("%s: built virtual module for %s (%d entries)", MOD_ID, enModName, #out))
    return out
end

if ModAPI and type(ModAPI.registerModule) == "function" then
    ModAPI.registerModule("lib.localization.vi", function()
        return buildTranslatedFromEnglish("lib.localization.en", true)
    end)
    ModAPI.registerModule("lib.localization.vi_v2", function()
        return buildTranslatedFromEnglish("lib.localization.en_v2", false)
    end)
end

-- 5. Ensure "Tiếng Việt" & all base flag labels exist in EVERY language so language_dialog never has nil text
local function ensureViFlagStringsInGlobal(gs)
    gs = gs or _G.strings
    if type(gs) ~= "table" then return end
    gs.language = type(gs.language) == "table" and gs.language or {}
    for code, label in pairs(NATIVE_LANG_NAMES) do
        if type(gs.language[code]) ~= "string" or gs.language[code] == "" then
            gs.language[code] = label
        end
    end
    gs.language.vi = "Tiếng Việt"
    gs.language_choose_vi = "Bạn có muốn đổi ngôn ngữ trò chơi sang Tiếng Việt không?"
    gs.language_vi = "Do you want to change the game language to Vietnamese?"
    gs.lang_cancel = type(gs.lang_cancel) == "table" and gs.lang_cancel or {}
    gs.lang_cancel.vi = "Hủy"
    gs.lang_ok = type(gs.lang_ok) == "table" and gs.lang_ok or {}
    gs.lang_ok.vi = "Đồng ý"
end

local function patchStringsTree(root, key, val)
    if type(root) ~= "table" then
        return false
    end
    local direct = root[key]
    if direct ~= nil and type(direct) ~= "table" then
        root[key] = val
        return true
    end
    local dot = sfind(key, ".", 1, true)
    if not dot then
        return false
    end
    local cur = root
    local pos = 1
    while dot do
        local seg = ssub(key, pos, dot - 1)
        local nxt = cur[seg]
        if type(nxt) ~= "table" then
            return false
        end
        cur = nxt
        pos = dot + 1
        dot = sfind(key, ".", pos, true)
    end
    local leaf = ssub(key, pos)
    if cur[leaf] ~= nil and type(cur[leaf]) ~= "table" then
        cur[leaf] = val
        return true
    end
    return false
end

local function syncViStringsOnGlobal()
    local gs = _G.strings
    if type(gs) ~= "table" then return 0 end
    ensureViFlagStringsInGlobal(gs)
    if not isVietnameseActive() then
        return 0
    end
    ensureTranslationPacksLoaded()
    local patched = 0
    for k, v in pairs(VI_MAP) do
        if patchStringsTree(gs, k, v) then
            patched = patched + 1
        end
    end
    return patched
end

-- Refresh cached .name / .text fields on item/perk/disease registries when language switches live
local function refreshRegistryNamesFromStrings()
    local m = _G.main
    local gs = _G.strings
    if type(m) ~= "table" or type(gs) ~= "table" then return end
    for _, regName in ipairs({ "itemlist", "perk", "disease" }) do
        local reg = m[regName]
        local tbl = type(reg) == "table" and reg.table
        if type(tbl) == "table" then
            for id, obj in pairs(tbl) do
                if type(obj) == "table" and type(gs[id]) == "table" then
                    if type(gs[id].name) == "string" then obj.name = gs[id].name end
                    if type(gs[id].text) == "string" then obj.text = gs[id].text end
                end
            end
        end
    end
end

-- Update mm_language (Main Menu), pause_language (In-Game Settings), and custom Main Menu buttons
local function syncLanguageButtonFlags(langId)
    local m = _G.main
    if type(m) ~= "table" or type(m.button) ~= "table" then return end
    local flagImg = tostring(langId or "en") .. "_flag"
    local bTbl = m.button.table
    if type(bTbl) == "table" then
        for _, bid in ipairs({ "mm_language", "pause_language" }) do
            local def = bTbl[bid]
            if type(def) == "table" and type(def.obj) == "table" and type(def.obj[2]) == "table" then
                def.obj[2].image = flagImg
            end
        end
        if type(ModAPI) == "table" and type(ModAPI._mainMenuButtons) == "table" then
            for i = 1, #ModAPI._mainMenuButtons do
                local mb = ModAPI._mainMenuButtons[i]
                if type(mb) == "table" and type(mb.id) == "string" and type(mb.text) == "string" then
                    local bDef = bTbl[mb.id]
                    if type(bDef) == "table" and type(bDef.obj) == "table" and type(bDef.obj[2]) == "table" then
                        bDef.obj[2].text = mb.text
                    end
                end
            end
        end
    end
end

-- Live instant language switcher (no restart required, zero annoying "notFont" warning popups!)
local function applyLanguageLive(langId)
    local m = _G.main
    if type(m) ~= "table" or type(langId) ~= "string" or langId == "" then return false end

    local previousLanguage = readSettingLanguage()
    local previousStrings = _G.strings
    if m.setting and type(m.setting.edit) == "function" then
        if not pcall(m.setting.edit, m.setting, "language", langId) then return false end
    end
    if refreshViActiveCache(langId) then
        ensureTranslationPacksLoaded()
    end

    if type(package) == "table" and type(package.loaded) == "table" then
        package.loaded["lib.language_strings.language_generated"] = nil
    end

    local ok, result = false, nil
    if m.language and type(m.language.load) == "function" then
        ok, result = pcall(m.language.load, m.language)
    end
    if not ok or type(result) ~= "table" then
        if m.setting and type(m.setting.edit) == "function" then
            pcall(m.setting.edit, m.setting, "language", previousLanguage)
        end
        _G.strings = previousStrings
        refreshViActiveCache(previousLanguage)
        ModAPI.log(MOD_ID .. ": language change failed: " .. tostring(result))
        return false
    end
    if m.setting and type(m.setting.save) == "function" then
        pcall(m.setting.save, m.setting)
    end
    if ModAPI and type(ModAPI._applyBootStringsToGlobal) == "function" then
        pcall(ModAPI._applyBootStringsToGlobal)
    end
    syncViStringsOnGlobal()
    pcall(refreshRegistryNamesFromStrings)

    if type(_G.GeigerLanCoop) == "table" and type(_G.GeigerLanCoop.onLanguageChanged) == "function" then
        pcall(_G.GeigerLanCoop.onLanguageChanged, langId)
    end
    syncLanguageButtonFlags(langId)

    if m.interface then
        pcall(m.interface.close, m.interface, "language_dialog")
        -- Rebuild open Main Menu or In-Game Settings ("settings") in-place so the new Flag & text appear immediately!
        for _, menuId in ipairs({ "main_menu", "settings" }) do
            local okU, uiObj = pcall(m.interface.getObj, m.interface, menuId)
            if okU and type(uiObj) == "table" and uiObj.isOpen then
                pcall(m.interface.remove, m.interface, menuId)
                pcall(m.interface.open, m.interface, menuId)
            end
        end
        for _, hudId in ipairs({ "game_top", "game_bottom", "game_menu", "panel_list" }) do
            pcall(m.interface.update, m.interface, hudId)
        end
    end
    return true
end

local function hookLiveSettingEdit()
    local m = _G.main
    local st = type(m) == "table" and m.setting or nil
    if type(st) ~= "table" or type(st.edit) ~= "function" or st._viEditWrapped then
        return
    end
    st._viEditWrapped = true
    local origEdit = st.edit
    st.edit = function(self, key, val, ...)
        local res = origEdit(self, key, val, ...)
        if key == "language" then
            if refreshViActiveCache(type(val) == "string" and val or nil) then
                ensureTranslationPacksLoaded()
            end
        end
        return res
    end
end

-- Hook language_master:load so first-install migration + cached language state + lazy VI pack load run seamlessly
if ModAPI and type(ModAPI.wrapMethod) == "function" then
    ModAPI.wrapMethod("lib.language_strings.language_master", "load", function(origLoad, self, ...)
        hookLiveSettingEdit()
        if ModAPI and type(ModAPI.loadData) == "function" and type(ModAPI.saveData) == "function" then
            local m = _G.main
            if type(m) == "table" and type(m.setting) == "table" and type(m.setting.edit) == "function" then
                local st = ModAPI.loadData(MOD_ID, { migratedToVi = false })
                if type(st) == "table" and not st.migratedToVi then
                    st.migratedToVi = true
                    pcall(ModAPI.saveData, MOD_ID, st)
                    pcall(m.setting.edit, m.setting, "language", "vi")
                    if type(m.setting.save) == "function" then
                        pcall(m.setting.save, m.setting)
                    end
                end
            end
        end
        if refreshViActiveCache() then
            ensureTranslationPacksLoaded()
        end
        if type(package) == "table" and type(package.loaded) == "table" then
            package.loaded["lib.language_strings.language_generated"] = nil
        end
        local previousStrings = _G.strings
        local ok, res = pcall(origLoad, self, ...)
        if not ok then
            _G.strings = previousStrings
            error(res, 0)
        end
        if refreshViActiveCache() then
            ensureTranslationPacksLoaded()
        end
        if ModAPI and type(ModAPI._applyBootStringsToGlobal) == "function" then
            pcall(ModAPI._applyBootStringsToGlobal)
        end
        syncViStringsOnGlobal()
        return res
    end)
end

-- Upgrade language_dialog layout (clean 5x3 flag grid, zero header collision) & live flag action!
local function installLiveLanguageDialogHook()
    local m = _G.main
    if type(m) ~= "table" or type(m.button) ~= "table" or type(m.button.template) ~= "table" then
        return false
    end
    local swk = tonumber(_G.SWK) or 1920
    local shk = tonumber(_G.SHK) or 1080
    local flagW = math.min(swk * 0.082, shk * 0.136)

    local tTbl = m.button.template.table
    local tpl = type(tTbl) == "table" and tTbl["language_dialog_flag"]
    if type(tpl) == "table" and not tpl._viLiveWrapped then
        tpl._viLiveWrapped = true
        if type(tpl.obj) == "table" then
            if type(tpl.obj[1]) == "table" then
                tpl.obj[1].width = flagW
            end
            if type(tpl.obj[2]) == "table" then
                tpl.obj[2].width = nil
                tpl.obj[2].widthMax = flagW * 1.28
                tpl.obj[2].top = flagW * 0.36
            end
        end
        tpl.action = function(ev)
            local parent = type(ev) == "table" and ev.target and ev.target.parent
            local langId = type(parent) == "table" and parent.langId
            if not langId then return end
            ensureViFlagStringsInGlobal(_G.strings)
            local gs = _G.strings or {}
            local title = (gs.language and gs.language[langId]) or NATIVE_LANG_NAMES[langId] or tostring(langId)
            local chooseTxt = gs["language_choose_" .. langId] or ("Switch game language to " .. title .. "?")
            local subTxt = gs["language_" .. langId] or ""
            local fullTxt = (subTxt ~= "" and subTxt ~= chooseTxt) and (chooseTxt .. "\n\n" .. subTxt) or chooseTxt
            local cancelTxt = (gs.lang_cancel and gs.lang_cancel[langId]) or "Cancel"
            local okTxt = (gs.lang_ok and gs.lang_ok[langId]) or "OK"

            if m.interface and type(m.interface.open) == "function" then
                m.interface:open({
                    id = "confirm",
                    title = title,
                    text = fullTxt,
                    textCancel = cancelTxt,
                    textConfirm = okTxt,
                    actionConfirm = function()
                        applyLanguageLive(langId)
                    end,
                })
            end
        end
    end

    local uiTbl = m.interface and m.interface.table
    local dlgDef = type(uiTbl) == "table" and uiTbl["language_dialog"]
    if type(dlgDef) == "table" and not dlgDef._viGridWrapped then
        dlgDef._viGridWrapped = true
        dlgDef.create = function(self)
            ensureViFlagStringsInGlobal(_G.strings)
            local gs = _G.strings or {}
            local titleStr = (gs.menu and gs.menu.option and gs.menu.option.description and gs.menu.option.description.language)
                or (gs.menu and gs.menu.option and gs.menu.option.language)
                or "Language"
            if self.title and type(self.title.setText) == "function" then
                self.title:setText(titleStr)
            end

            self.languageTable = {}
            local list = (m.config and m.config.game and m.config.game.get and m.config.game:get("languageList")) or {}
            local curSwk = tonumber(_G.SWK) or 1920
            local curShk = tonumber(_G.SHK) or 1080
            local curFlagW = math.min(curSwk * 0.082, curShk * 0.136)

            local cols = (#list > 12) and 5 or 4
            local rows = math.max(1, math.ceil(#list / cols))
            local dialogH = curShk * 0.72

            if self.background and type(self.background.setHeight) == "function" then
                self.background:setHeight(dialogH)
                if m.obj and type(m.obj.addLeatherBorder) == "function" then
                    m.obj:addLeatherBorder(self.background)
                end
            end
            if self.title then self.title.y = -dialogH * 0.40 end
            if self.divider then self.divider.y = -dialogH * 0.315 end
            if self.buttonClose then self.buttonClose.y = -dialogH * 0.40 end

            local colStep = curSwk * ((cols >= 5) and 0.126 or 0.145)
            local rowStep = curShk * 0.180
            local startY = -curShk * 0.095 - math.max(0, rows - 3) * (rowStep * 0.5)
            local baseFontSz = math.min(curSwk * 0.0165, curShk * 0.027)

            for idx = 1, #list do
                local langId = list[idx]
                local r = math.floor((idx - 1) / cols)
                local c = (idx - 1) % cols
                local rowCount = math.min(cols, #list - r * cols)
                local colX = -((rowCount - 1) * 0.5) * colStep + c * colStep
                local rowY = startY + r * rowStep

                local labelTxt = (gs.language and gs.language[langId]) or NATIVE_LANG_NAMES[langId] or tostring(langId)
                local fSz = baseFontSz
                if langId == "br" or langId == "ch_tr" then
                    fSz = baseFontSz * 0.80
                end
                local labelSpec = {
                    text = labelTxt,
                    widthMax = curFlagW * 1.28,
                    top = curFlagW * 0.36,
                    fontSize = fSz,
                    color = "black",
                }
                if (langId == "ko" or langId == "ja" or langId == "ch" or langId == "ch_tr") and native and native.systemFontBold then
                    labelSpec.font = native.systemFontBold
                end

                local btn = m.button:create({
                    parent = self,
                    template = "language_dialog_flag",
                    x = colX,
                    y = rowY,
                    obj = {
                        [1] = { image = langId .. "_flag", width = curFlagW },
                        [2] = labelSpec,
                    },
                })
                if btn then
                    btn.langId = langId
                    self.languageTable[langId] = btn
                end
            end
        end
    end
    return (tpl ~= nil and dlgDef ~= nil)
end

ModAPI.onModule("lib.interface.main_menu.ui_language", function(res)
    pcall(installLiveLanguageDialogHook)
    return res
end)

ModAPI.onGameBoot(function()
    installFontRedirect()
    hookLiveSettingEdit()
    pcall(installLiveLanguageDialogHook)
    local curLang = readSettingLanguage()
    if refreshViActiveCache(curLang) then
        ensureTranslationPacksLoaded()
    end
    local effectiveLang = curLang or "en"
    syncLanguageButtonFlags(effectiveLang)
    local patchedBoot = syncViStringsOnGlobal()
    if timer and type(timer.performWithDelay) == "function" then
        timer.performWithDelay(60, function()
            pcall(installLiveLanguageDialogHook)
            if refreshViActiveCache() then
                ensureTranslationPacksLoaded()
            end
            syncViStringsOnGlobal()
        end)
        timer.performWithDelay(450, function()
            if refreshViActiveCache() then
                ensureTranslationPacksLoaded()
            end
            syncViStringsOnGlobal()
        end)
    end
    ModAPI.log(string.format("%s: boot ready v%s (lang=%s, runtime_vi_synced=%d, dict=%d)",
        MOD_ID, MOD_VERSION, tostring(effectiveLang), patchedBoot, VI_COUNT))
end)

_G.DayRVietnamese = {
    version = MOD_VERSION,
    isActive = isVietnameseActive,
    setLanguageLive = applyLanguageLive,
}

return _G.DayRVietnamese
