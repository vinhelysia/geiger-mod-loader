-- Geiger LAN Co-op Core Engine (geiger_lan_coop v2.3.3)
-- Cross-platform Lua 5.1 non-blocking TCP/UDP transport, zero-config auto-identity,
-- mod parity check, dedicated Online/Co-op Save isolation & Host-approved Offline Save import,
-- separate per-player loot & atomic Host Vault sync,
-- delta-compressed squad map telemetry, unrestricted multi-channel LAN chat,
-- unrestricted multi-item ground-drop & quick parcels, and live co-op battle ally help.

local M = {}

local abs, ceil, floor, max, min, sqrt = math.abs, math.ceil, math.floor, math.max, math.min, math.sqrt
local sbyte, schar, sfind, sformat, sgmatch, sgsub, slower, ssub, supper =
    string.byte, string.char, string.find, string.format, string.gmatch, string.gsub, string.lower, string.sub, string.upper
local tconcat, tremove, tsort = table.concat, table.remove, table.sort

M.VERSION = "2.3.3"
M.PROTOCOL_VERSION = 2
M.DEFAULT_TCP_PORT = 47895
M.DEFAULT_UDP_PORT = 47896
M.DEFAULT_RELAY_URL = "https://geiger-online-relay.geigervinhelysia.workers.dev"

local LEGACY_DEV_RELAYS = {
    ["https://seventh-album-using-tears.trycloudflare.com"] = true,
}
M.MAX_FRAME_BYTES = 8 * 1024 * 1024
M.MAX_PEERS = 16
M.MAX_CHAT_HISTORY = 120
M.MAX_CHAT_TEXT_BYTES = 4096
M.BEACON_MAGIC = "GEIGER_LAN_BEACON_V1"
M.DISCOVER_MAGIC = "GEIGER_LAN_DISCOVER_V1"

local okSocket, socketLib = pcall(require, "socket")
if not (okSocket and type(socketLib) == "table" and type(socketLib.tcp) == "function") then
    socketLib = nil
end

local okJson, jsonLib = pcall(require, "json")
if not (okJson and type(jsonLib) == "table" and type(jsonLib.encode) == "function") then
    jsonLib = nil
end

local okLfs, lfsLib = pcall(require, "lfs")
if not (okLfs and type(lfsLib) == "table" and type(lfsLib.mkdir) == "function") then
    lfsLib = nil
end

local okMime, mimeLib = pcall(require, "mime")
if not (okMime and type(mimeLib) == "table" and type(mimeLib.b64) == "function") then
    mimeLib = nil
end

local SELF_MODS_ROOT = nil
if debug and type(debug.getinfo) == "function" then
    local info = debug.getinfo(1, "S")
    local src = info and info.source
    if type(src) == "string" and ssub(src, 1, 1) == "@" then
        local selfPath = sgsub(ssub(src, 2), "\\", "/")
        local rootDir = selfPath:match("^(.*)/[^/]+/[^/]+$")
        if type(rootDir) == "string" and rootDir ~= "" then
            SELF_MODS_ROOT = rootDir
        end
    end
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function isFinite(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function nowClock()
    if type(system) == "table" and type(system.getTimer) == "function" then
        local okT, ms = pcall(system.getTimer)
        if okT and type(ms) == "number" then
            return ms * 0.001
        end
    end
    return os.clock()
end

M.nowClock = nowClock

function M.isVietnamese()
    local mainTbl = _G.main
    if type(mainTbl) == "table" and type(mainTbl.setting) == "table" and type(mainTbl.setting.get) == "function" then
        local okL, lang = pcall(mainTbl.setting.get, mainTbl.setting, "language")
        if okL and lang == "vi" then
            return true
        end
    end
    local viMod = _G.DayRVietnamese
    if type(viMod) == "table" and type(viMod.isActive) == "function" then
        local okV, active = pcall(viMod.isActive)
        if okV and active == true then
            return true
        end
    end
    return false
end

function M.tr(enText, viText)
    if M.isVietnamese() then
        return viText
    end
    return enText
end

-- ============================================================================
-- 1. Pure Lua 5.1 Binary Framing, Base64, Deterministic Checksum & Room Codes
-- ============================================================================
function M.packUint32BE(n)
    n = floor(tonumber(n) or 0)
    if n < 0 then n = 0 end
    local b4 = n % 256
    n = floor(n / 256)
    local b3 = n % 256
    n = floor(n / 256)
    local b2 = n % 256
    n = floor(n / 256)
    local b1 = n % 256
    return schar(b1, b2, b3, b4)
end

function M.unpackUint32BE(s, offset)
    offset = offset or 1
    if type(s) ~= "string" or #s < offset + 3 then
        return nil
    end
    local b1, b2, b3, b4 = sbyte(s, offset, offset + 3)
    return ((b1 * 256 + b2) * 256 + b3) * 256 + b4
end

function M.packFrame(tbl)
    if not jsonLib then return nil, "json unavailable" end
    local okE, payload = pcall(jsonLib.encode, tbl)
    if not okE or type(payload) ~= "string" then
        return nil, "encode failed"
    end
    if #payload == 0 or #payload > M.MAX_FRAME_BYTES then
        return nil, "frame size out of bounds"
    end
    return M.packUint32BE(#payload) .. payload, nil
end

local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_DEC = {}
for i = 1, #B64_CHARS do
    B64_DEC[sbyte(B64_CHARS, i)] = i - 1
end

function M.b64Encode(raw)
    if type(raw) ~= "string" or raw == "" then return "" end
    if mimeLib and type(mimeLib.b64) == "function" then
        local okB, res = pcall(mimeLib.b64, raw)
        if okB and type(res) == "string" then
            return sgsub(res, "[\r\n]+", "")
        end
    end
    local out = {}
    local len = #raw
    local i = 1
    while i <= len do
        local b1 = sbyte(raw, i) or 0
        local b2 = sbyte(raw, i + 1)
        local b3 = sbyte(raw, i + 2)
        local n = b1 * 65536 + (b2 or 0) * 256 + (b3 or 0)
        local c1 = floor(n / 262144) % 64
        local c2 = floor(n / 4096) % 64
        local c3 = floor(n / 64) % 64
        local c4 = n % 64
        out[#out + 1] = ssub(B64_CHARS, c1 + 1, c1 + 1)
        out[#out + 1] = ssub(B64_CHARS, c2 + 1, c2 + 1)
        out[#out + 1] = b2 and ssub(B64_CHARS, c3 + 1, c3 + 1) or "="
        out[#out + 1] = b3 and ssub(B64_CHARS, c4 + 1, c4 + 1) or "="
        i = i + 3
    end
    return tconcat(out)
end

function M.b64Decode(enc)
    if type(enc) ~= "string" or enc == "" then return "" end
    local clean = sgsub(enc, "%s+", "")
    if mimeLib and type(mimeLib.unb64) == "function" then
        local okU, res = pcall(mimeLib.unb64, clean)
        if okU and type(res) == "string" then
            return res
        end
    end
    local out = {}
    local len = #clean
    local i = 1
    while i <= len do
        local v1 = B64_DEC[sbyte(clean, i) or 0]
        local v2 = B64_DEC[sbyte(clean, i + 1) or 0]
        local b3c = sbyte(clean, i + 2)
        local b4c = sbyte(clean, i + 3)
        local v3 = (b3c and b3c ~= 61) and B64_DEC[b3c] or nil
        local v4 = (b4c and b4c ~= 61) and B64_DEC[b4c] or nil
        if v1 == nil or v2 == nil then break end
        local n = v1 * 262144 + v2 * 4096 + (v3 or 0) * 64 + (v4 or 0)
        local o1 = floor(n / 65536) % 256
        local o2 = floor(n / 256) % 256
        local o3 = n % 256
        if v3 ~= nil and v4 ~= nil then
            out[#out + 1] = schar(o1, o2, o3)
        elseif v3 ~= nil then
            out[#out + 1] = schar(o1, o2)
        else
            out[#out + 1] = schar(o1)
        end
        i = i + 4
    end
    return tconcat(out)
end

function M.wireHash(str)
    str = tostring(str or "")
    local h1 = 2166136261
    local h2 = 16777619
    local s1 = 1
    local s2 = 0
    for i = 1, #str do
        local b = sbyte(str, i)
        h1 = ((h1 + b) * 16777619) % 4294967296
        h2 = ((h2 + b * (i % 251 + 1)) * 1103515245 + 12345) % 4294967296
        s1 = (s1 + b) % 65521
        s2 = (s2 + s1) % 65521
    end
    local mixA = (h1 + s2 * 65536 + s1) % 4294967296
    local mixB = (h2 + #str * 2654435761) % 4294967296
    return sformat("%08x%08x", mixA, mixB)
end

function M.hashPin(playerId, rawPin)
    local cleanId = M.sanitizeId(playerId)
    local cleanPin = sgsub(tostring(rawPin or "0000"), "%s+", "")
    return M.wireHash("geiger_lan_pin_v1:" .. cleanId .. ":" .. cleanPin)
end

local RC_ALPHA = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
local RC_MAP = {}
for i = 1, #RC_ALPHA do
    RC_MAP[sbyte(RC_ALPHA, i)] = i - 1
end

function M.encodeRoomCode(ip, port)
    if type(ip) ~= "string" then return nil end
    local a, b, c, d = ip:match("^(%d+)%.(%d+)%.(%d+)%.(%d+)$")
    a, b, c, d = tonumber(a), tonumber(b), tonumber(c), tonumber(d)
    if not (a and b and c and d and a <= 255 and b <= 255 and c <= 255 and d <= 255) then
        return nil
    end
    local pOff = clamp(floor((tonumber(port) or M.DEFAULT_TCP_PORT) - M.DEFAULT_TCP_PORT), 0, 1023)
    local ipVal = ((a * 256 + b) * 256 + c) * 256 + d
    local chk = (a + b + c + d + pOff) % 8
    local low13 = pOff * 8 + chk
    local total = ipVal * 8192 + low13
    local chars = {}
    for idx = 9, 1, -1 do
        local rem = total % 32
        total = floor(total / 32)
        chars[idx] = ssub(RC_ALPHA, rem + 1, rem + 1)
    end
    return tconcat(chars, "", 1, 4) .. "-" .. tconcat(chars, "", 5, 9)
end

function M.decodeRoomCode(code)
    if type(code) ~= "string" then return nil, nil, "Enter a 9-character Room Code" end
    local clean = supper(sgsub(code, "[%s%-_]", ""))
    if #clean ~= 9 then
        return nil, nil, "Room Code must be 9 letters/numbers"
    end
    local total = 0
    for i = 1, 9 do
        local v = RC_MAP[sbyte(clean, i)]
        if v == nil then
            return nil, nil, "Invalid letter in Room Code"
        end
        total = total * 32 + v
    end
    local low13 = total % 8192
    local ipVal = floor(total / 8192)
    local chk = low13 % 8
    local pOff = floor(low13 / 8)
    local d = ipVal % 256
    ipVal = floor(ipVal / 256)
    local c = ipVal % 256
    ipVal = floor(ipVal / 256)
    local b = ipVal % 256
    local a = floor(ipVal / 256) % 256
    if (a + b + c + d + pOff) % 8 ~= chk then
        return nil, nil, "Room Code typo detected, please check again"
    end
    return sformat("%d.%d.%d.%d", a, b, c, d), M.DEFAULT_TCP_PORT + pOff, nil
end

function M.parseEndpoint(inputStr, defaultPort)
    local s = sgsub(tostring(inputStr or ""), "^%s+", "")
    s = sgsub(s, "%s+$", "")
    if s == "" then return nil, nil, "Enter a Room Code or IP address" end
    local ipHost, pStr = s:match("^([%d%.]+):(%d+)$")
    if ipHost and pStr then
        return ipHost, clamp(floor(tonumber(pStr) or M.DEFAULT_TCP_PORT), 1024, 65535), nil
    end
    if s:match("^%d+%.%d+%.%d+%.%d+$") then
        return s, tonumber(defaultPort) or M.DEFAULT_TCP_PORT, nil
    end
    if slower(s) == "localhost" then
        return "127.0.0.1", tonumber(defaultPort) or M.DEFAULT_TCP_PORT, nil
    end
    local _, portL = s:match("^(localhost):(%d+)$")
    if portL then
        return "127.0.0.1", clamp(floor(tonumber(portL) or M.DEFAULT_TCP_PORT), 1024, 65535), nil
    end
    return M.decodeRoomCode(s)
end

function M.normalizeRelayUrl(rawUrl)
    local s = sgsub(tostring(rawUrl or ""), "^%s+", "")
    s = sgsub(s, "%s+$", "")
    s = sgsub(s, "/+$", "")
    if s == "" then
        return M.DEFAULT_RELAY_URL
    end
    if not s:match("^https?://") then
        s = "https://" .. s
    end
    return s
end

function M.isOnlineRelayCode(inputStr)
    if type(inputStr) ~= "string" then return false, nil end
    local trimmed = sgsub(sgsub(inputStr, "^%s+", ""), "%s+$", "")
    if trimmed:find("%.") or trimmed:find(":") or trimmed:find("/") or trimmed:find("#") then
        return false, nil
    end
    local clean = supper(sgsub(trimmed, "[%s%-_]", ""))
    if #clean ~= 7 then
        return false, nil
    end
    for i = 1, 7 do
        if RC_MAP[sbyte(clean, i)] == nil then
            return false, nil
        end
    end
    return true, ssub(clean, 1, 3) .. "-" .. ssub(clean, 4, 7)
end

-- Parses 1-paste Smart Invites ("https://my-relay.workers.dev#K7M-4P9Q",
-- "https://xxxx.trycloudflare.com/K7M-4P9Q", server-only URLs, 7-char Online codes,
-- or 9-char LAN/P2P codes & IP:Port endpoints).
function M.parseSmartInvite(rawInput)
    local trimmed = sgsub(sgsub(tostring(rawInput or ""), "^%s+", ""), "%s+$", "")
    if trimmed == "" then
        return { kind = "empty" }
    end

    local okPlain7, code7 = M.isOnlineRelayCode(trimmed)
    if okPlain7 then
        return { kind = "relay_code", roomCode = code7 }
    end

    -- Check for URL + trailing 7-char Room Code separated by #, ?, /, |, or space
    local hasHttp = (trimmed:match("^https?://") ~= nil)
    local looksLikeDomain = hasHttp or (trimmed:match("^[%w%-]+%.[%a][%w%.%-]*") ~= nil and not trimmed:match("^%d+%.%d+%.%d+%.%d+"))
    if looksLikeDomain then
        -- 1) Explicit #CODE or ?code=CODE or ?room=CODE or whitespace/pipe CODE
        local urlBase, tailCode = trimmed:match("^(.-)[#%s|]+([%w%-_]+)$")
        if not urlBase then
            urlBase, tailCode = trimmed:match("^(.-)[%?&]code=([%w%-_]+)$")
        end
        if not urlBase then
            urlBase, tailCode = trimmed:match("^(.-)[%?&]room=([%w%-_]+)$")
        end
        if not urlBase then
            -- Trailing /XXX-XXXX path segment
            local uPath, pCode = trimmed:match("^(https?://[^/]+.-)/+([%w%-_]+)$")
            if not uPath and not hasHttp then
                uPath, pCode = trimmed:match("^([^/]+)/+([%w%-_]+)$")
            end
            if uPath and pCode then
                local okP, fmtP = M.isOnlineRelayCode(pCode)
                if okP then
                    urlBase, tailCode = uPath, fmtP
                end
            end
        end
        if urlBase and tailCode and urlBase ~= "" then
            local okT, fmtT = M.isOnlineRelayCode(tailCode)
            if okT then
                return {
                    kind = "relay_invite",
                    relayUrl = M.normalizeRelayUrl(urlBase),
                    roomCode = fmtT,
                }
            end
        end

        -- 2) Server-only URL (e.g. player pasted https://my-relay.workers.dev into code box)
        if hasHttp or trimmed:find("%.workers%.dev") or trimmed:find("%.trycloudflare%.com") or trimmed:find("%.pages%.dev") or trimmed:find("%.onrender%.com") then
            return {
                kind = "relay_url_only",
                relayUrl = M.normalizeRelayUrl(trimmed),
            }
        end
    end

    return { kind = "lan", target = trimmed }
end

function M.formatShareableInvite(roomCode, relayUrl, isRelaySession)
    local codeStr = tostring(roomCode or "")
    if isRelaySession and codeStr ~= "" and codeStr ~= "..." then
        local norm = M.normalizeRelayUrl(relayUrl)
        if norm ~= M.DEFAULT_RELAY_URL then
            return norm .. "#" .. codeStr, true
        end
    end
    return codeStr, false
end

function M.describeRelayError(errOrCode)
    local raw = tostring(errOrCode or "network error")
    local low = slower(raw)
    if sfind(low, "429", 1, true) or sfind(low, "1027", 1, true) or sfind(low, "quota", 1, true) or sfind(low, "exceeded", 1, true) then
        return M.tr(
            "4G Server reached today's free limit. Use OPEN WI-FI / P2P (Tailscale) or set your own free Server in SETTINGS -> SERVER.",
            "Máy chủ 4G chung đã hết lượt miễn phí hôm nay. Hãy bấm MỞ WI-FI / P2P (Tailscale) hoặc cài Máy chủ riêng miễn phí trong CÀI ĐẶT -> MÁY CHỦ."
        )
    end
    if sfind(low, "530", 1, true) or sfind(low, "1033", 1, true) or sfind(low, "502", 1, true) or sfind(low, "504", 1, true) then
        return M.tr(
            "4G Server tunnel is offline (" .. raw .. "). Ask Host for a fresh invite or reset SETTINGS -> SERVER to Default.",
            "Máy chủ 4G đang tắt hoặc đã đổi link mới (" .. raw .. "). Hãy xin lại Mã mời mới hoặc vào CÀI ĐẶT -> MÁY CHỦ xóa trắng về Mặc định."
        )
    end
    return raw
end

function M.hashRoomPassword(rawPw)
    local clean = sgsub(tostring(rawPw or ""), "^%s+", "")
    clean = sgsub(clean, "%s+$", "")
    if clean == "" then return "" end
    return M.wireHash("geiger_room_pw_v1:" .. clean)
end

local function isUsableIpv4(ip)
    if type(ip) ~= "string" then return false end
    local a, b, c, d = ip:match("^(%d+)%.(%d+)%.(%d+)%.(%d+)$")
    a, b, c, d = tonumber(a), tonumber(b), tonumber(c), tonumber(d)
    if not (a and b and c and d and a <= 255 and b <= 255 and c <= 255 and d <= 255) then
        return false
    end
    if a == 0 or a == 127 then return false end
    if a == 169 and b == 254 then return false end
    return true, a, b, c, d
end

local function probeRouteIp(destIp, destPort)
    if not socketLib or type(socketLib.udp) ~= "function" then return nil end
    local okU, u = pcall(socketLib.udp)
    if not (okU and u) then return nil end
    pcall(function() u:settimeout(0) end)
    local okPeer = pcall(function() u:setpeername(destIp, destPort or 80) end)
    local outIp = nil
    if okPeer then
        local okName, ip = pcall(function() return u:getsockname() end)
        if okName and isUsableIpv4(ip) then
            outIp = ip
        end
    end
    pcall(function() u:close() end)
    return outIp
end

local function classifyAdapterIp(ip, isDefaultRoute)
    local ok, a, b, c = isUsableIpv4(ip)
    if not ok then return nil end
    if a == 100 and b >= 64 and b <= 127 then
        -- 100.64.0.0/10 is shared by Tailscale and carrier-grade NAT. On the
        -- default route it is the phone's 4G/5G carrier address, which no
        -- friend can reach; Tailscale shows up via the 100.100.100.100 probe.
        if isDefaultRoute then
            return "cgnat", "Mobile Data (use ONLINE ROOM)", "Dữ liệu di động (dùng PHÒNG ONLINE)", false
        end
        return "tailscale", "Tailscale P2P", "Tailscale P2P", true
    elseif a == 26 then
        return "radmin", "Radmin VPN", "Radmin VPN", true
    elseif a == 25 then
        return "hamachi", "Hamachi VPN", "Hamachi VPN", true
    elseif a == 192 and b == 168 and (c == 43 or c == 137) then
        return "hotspot", "Phone Hotspot", "Điểm phát sóng", false
    elseif not isDefaultRoute then
        return "zerotier", "ZeroTier / Virtual P2P", "ZeroTier / P2P ảo", true
    end
    return "lan", "Wi-Fi / LAN", "Wi-Fi / Mạng LAN", false
end

function M.detectNetworkAdapters(tcpPort)
    local port = tonumber(tcpPort) or M.DEFAULT_TCP_PORT
    local out = {}
    local seen = {}

    local function addCandidate(ip, isDef)
        if not isUsableIpv4(ip) or seen[ip] then return end
        local kind, enLbl, viLbl, isP2P = classifyAdapterIp(ip, isDef)
        if not kind then return end
        seen[ip] = true
        out[#out + 1] = {
            kind = kind,
            labelEn = enLbl,
            labelVi = viLbl,
            ip = ip,
            roomCode = M.encodeRoomCode(ip, port) or "",
            isP2P = (isP2P == true),
        }
    end

    local defaultIp = probeRouteIp("8.8.8.8", 53)
        or probeRouteIp("192.168.1.1", 80)
        or probeRouteIp("10.0.0.1", 80)
        or probeRouteIp("172.16.0.1", 80)
    if defaultIp then
        addCandidate(defaultIp, true)
    end

    local virtualProbes = {
        "100.100.100.100",
        "26.0.0.1",
        "25.0.0.1",
        "10.147.17.1",
        "10.147.20.1",
        "10.244.0.1",
        "192.168.191.1",
        "192.168.192.1",
        "192.168.195.1",
        "192.168.196.1",
        "172.22.0.1",
        "172.25.0.1",
        "172.28.0.1",
        "172.30.0.1",
        "192.168.43.1",
        "192.168.137.1",
    }
    for i = 1, #virtualProbes do
        local cand = probeRouteIp(virtualProbes[i], 80)
        if cand and cand ~= defaultIp then
            addCandidate(cand, false)
        end
    end

    if socketLib and type(socketLib.dns) == "table"
        and type(socketLib.dns.gethostname) == "function"
        and type(socketLib.dns.toip) == "function" then
        local okH, hname = pcall(socketLib.dns.gethostname)
        if okH and type(hname) == "string" and hname ~= "" then
            local okIp, primaryIp, details = pcall(socketLib.dns.toip, hname)
            if okIp then
                if isUsableIpv4(primaryIp) then
                    addCandidate(primaryIp, primaryIp == defaultIp)
                end
                if type(details) == "table" and type(details.ip) == "table" then
                    for i = 1, #details.ip do
                        local dip = details.ip[i]
                        addCandidate(dip, dip == defaultIp)
                    end
                end
            end
        end
    end

    if #out == 0 then
        out[1] = {
            kind = "loopback",
            labelEn = "Local Device",
            labelVi = "Máy cục bộ",
            ip = "127.0.0.1",
            roomCode = M.encodeRoomCode("127.0.0.1", port) or "",
            isP2P = false,
        }
    end
    return out
end

function M.detectLocalLanIp()
    local list = M.detectNetworkAdapters(M.DEFAULT_TCP_PORT)
    return (list[1] and list[1].ip) or "127.0.0.1"
end

function M.httpJsonRequest(method, url, payloadTbl, callback)
    if type(callback) ~= "function" then return false end
    if not jsonLib then
        callback(false, "json unavailable", nil)
        return false
    end
    local bodyStr = nil
    if method == "POST" then
        local okE, enc = pcall(jsonLib.encode, payloadTbl or {})
        if not okE or type(enc) ~= "string" then
            callback(false, "json encode failed", nil)
            return false
        end
        bodyStr = enc
    end

    if type(_G.network) == "table" and type(_G.network.request) == "function" then
        local params = {
            timeout = 10,
            headers = {
                ["Content-Type"] = "application/json; charset=utf-8",
                ["Accept"] = "application/json",
            },
            body = bodyStr,
        }
        local okReq, reqId = pcall(_G.network.request, url, method, function(ev)
            if type(ev) ~= "table" then
                callback(false, "empty network event", nil)
                return
            end
            if ev.isError then
                callback(false, tostring(ev.errorMessage or "network error"), nil)
                return
            end
            local status = tonumber(ev.status) or 200
            local respText = tostring(ev.response or "")
            local okD, dec = pcall(jsonLib.decode, respText)
            if not okD or type(dec) ~= "table" then
                callback(false, "HTTP " .. tostring(status) .. " invalid JSON", nil)
                return
            end
            if status >= 400 or dec.ok == false then
                callback(false, tostring(dec.err or ("HTTP " .. tostring(status))), dec)
                return
            end
            callback(true, status, dec)
        end, params)
        if okReq and reqId ~= nil then
            return true
        end
    end

    local okHttp, httpLib = pcall(require, "socket.http")
    local okLtn, ltn12 = pcall(require, "ltn12")
    if okHttp and okLtn and type(httpLib) == "table" and url:match("^http://") then
        local chunks = {}
        httpLib.TIMEOUT = 4
        local hdrs = { ["Accept"] = "application/json" }
        local src = nil
        if bodyStr then
            hdrs["Content-Type"] = "application/json"
            hdrs["Content-Length"] = tostring(#bodyStr)
            src = ltn12.source.string(bodyStr)
        end
        local okC, _, code = pcall(httpLib.request, {
            url = url,
            method = method,
            headers = hdrs,
            source = src,
            sink = ltn12.sink.table(chunks),
        })
        if not okC then
            callback(false, tostring(code or "http request failed"), nil)
            return false
        end
        local st = tonumber(code) or 0
        local okD, dec = pcall(jsonLib.decode, tconcat(chunks))
        if not okD or type(dec) ~= "table" then
            callback(false, "HTTP " .. tostring(st) .. " invalid response", nil)
            return false
        end
        if st >= 400 or dec.ok == false then
            callback(false, tostring(dec.err or ("HTTP " .. tostring(st))), dec)
            return false
        end
        callback(true, st, dec)
        return true
    end

    callback(false, "HTTPS network client unavailable", nil)
    return false
end

-- ============================================================================
-- 2. Cross-Platform Filesystem, Auto-Identity & Safe Atomic Vault Storage
-- ============================================================================
function M.sanitizeId(raw, fallback)
    local s = slower(tostring(raw or ""))
    s = sgsub(s, "[^a-z0-9_%-]", "_")
    s = sgsub(s, "_+", "_")
    s = sgsub(s, "^_+", "")
    s = sgsub(s, "_+$", "")
    if #s > 24 then s = ssub(s, 1, 24) end
    if s == "" then s = fallback or "survivor" end
    return s
end

function M.resolveDocsRoot(ModAPI)
    if ModAPI and type(ModAPI._overrideDocsRoot) == "string" and ModAPI._overrideDocsRoot ~= "" then
        return (sgsub(sgsub(ModAPI._overrideDocsRoot, "\\", "/"), "/+$", ""))
    end
    if type(system) == "table" and type(system.pathForFile) == "function" and system.DocumentsDirectory ~= nil then
        local root = system.pathForFile(nil, system.DocumentsDirectory)
            or system.pathForFile("", system.DocumentsDirectory)
        if type(root) == "string" and root ~= "" then
            return (sgsub(sgsub(root, "\\", "/"), "/+$", ""))
        end
    end
    return nil
end

local function truncateUtf8Name(str, maxChars)
    if type(str) ~= "string" then return "" end
    local limit = maxChars or 24
    local count = 0
    local i = 1
    local len = #str
    while i <= len do
        local b = sbyte(str, i)
        local charLen = 1
        if b >= 0xF0 then
            charLen = 4
        elseif b >= 0xE0 then
            charLen = 3
        elseif b >= 0xC0 then
            charLen = 2
        end
        if count + 1 > limit or (i + charLen - 1) > len then
            return ssub(str, 1, i - 1)
        end
        count = count + 1
        i = i + charLen
    end
    return str
end

function M.sanitizeCharacterName(raw, maxChars)
    if raw == nil then return nil end
    local s = sgsub(tostring(raw), "[%z\1-\31\127]", " ")
    s = sgsub(s, "%s+", " ")
    s = sgsub(s, "^%s+", "")
    s = sgsub(s, "%s+$", "")
    if s == "" or s == "nil" then
        return nil
    end
    s = truncateUtf8Name(s, maxChars or 24)
    s = sgsub(s, "%s+$", "")
    if s == "" then return nil end
    return s
end

function M.isGenericAutoName(name)
    local s = M.sanitizeCharacterName(name, 32)
    if not s then return true end
    if s == "Survivor" or s == "Offline" then return true end
    if s:match("^Survivor %x%x%x$") ~= nil then return true end
    return false
end

function M.resolveOfflineCharacterName(ModAPI)
    if type(ModAPI) == "table" and type(ModAPI.getCharacterName) == "function" then
        local okG, n = pcall(ModAPI.getCharacterName)
        if okG then
            local clean = M.sanitizeCharacterName(n, 24)
            if clean then return clean end
        end
    end
    local mainTbl = _G.main
    if type(mainTbl) == "table" then
        local ct = type(mainTbl.character) == "table" and mainTbl.character.table
        if type(ct) == "table" then
            local cleanC = M.sanitizeCharacterName(ct.geigerPlayerName, 24)
            if cleanC then return cleanC end
        end
        if type(mainTbl.profile) == "table" and type(mainTbl.profile.get) == "function" then
            local okN, n = pcall(mainTbl.profile.get, mainTbl.profile, "nameOnline")
            if okN then
                local cleanP = M.sanitizeCharacterName(n, 24)
                if cleanP then return cleanP end
            end
        end
    end
    return nil
end

function M.generateDefaultIdentity(ModAPI, localIp)
    local seedParts = { tostring(M.resolveDocsRoot(ModAPI) or "docs") }
    if type(system) == "table" and type(system.getInfo) == "function" then
        for _, k in ipairs({ "deviceID", "name", "model", "platformName" }) do
            local okI, v = pcall(system.getInfo, k)
            if okI and type(v) == "string" and v ~= "" then
                seedParts[#seedParts + 1] = v
            end
        end
    end
    seedParts[#seedParts + 1] = tostring(localIp or M.detectLocalLanIp())
    local h = M.wireHash(tconcat(seedParts, "|"))
    local shortHex = ssub(h, 1, 6)
    local pinNum = (tonumber(ssub(h, 7, 12), 16) or 4821) % 9000 + 1000
    local defName = M.resolveOfflineCharacterName(ModAPI)
    if not defName or defName == "" then
        defName = "Survivor " .. supper(ssub(shortHex, 1, 3))
    end
    return {
        playerId = "surv_" .. shortHex,
        playerName = defName,
        pin = sformat("%04d", pinNum),
    }
end

function M.ensureDir(dirPath)
    if not lfsLib or type(dirPath) ~= "string" or dirPath == "" then
        return false
    end
    local norm = sgsub(dirPath, "\\", "/")
    local cur = (ssub(norm, 1, 1) == "/") and "/" or ""
    for seg in sgmatch(norm, "[^/]+") do
        if cur == "" or cur == "/" then
            cur = cur .. seg
        else
            cur = cur .. "/" .. seg
        end
        if not seg:match("^%a:$") then
            local okA, attr = pcall(lfsLib.attributes, cur)
            if not (okA and type(attr) == "table") then
                pcall(lfsLib.mkdir, cur)
            end
        end
    end
    return true
end

function M.readFileRaw(absPath)
    if type(absPath) ~= "string" or absPath == "" then return nil end
    local f = io.open(absPath, "rb")
    if not f then return nil end
    local data = f:read("*a")
    f:close()
    return data
end

function M.writeFileAtomic(absPath, rawBytes)
    if type(absPath) ~= "string" or absPath == "" or type(rawBytes) ~= "string" then
        return false, "invalid path or bytes"
    end
    local parent = absPath:match("^(.*)/[^/]+$")
    if parent then M.ensureDir(parent) end
    local tmpPath = absPath .. ".tmp"
    local bakPath = absPath .. ".bak"
    local wf, openErr = io.open(tmpPath, "wb")
    if not wf then
        return false, "open tmp failed: " .. tostring(openErr)
    end
    wf:write(rawBytes)
    wf:flush()
    wf:close()

    local verify = M.readFileRaw(tmpPath)
    if type(verify) ~= "string" or #verify ~= #rawBytes then
        pcall(os.remove, tmpPath)
        return false, "atomic size verification failed"
    end

    local existing = io.open(absPath, "rb")
    if existing then
        existing:close()
        pcall(os.remove, bakPath)
        pcall(os.rename, absPath, bakPath)
    end
    pcall(os.remove, absPath)
    local okRen, renErr = os.rename(tmpPath, absPath)
    if not okRen then
        local df = io.open(absPath, "wb")
        if not df then
            return false, "rename failed: " .. tostring(renErr)
        end
        df:write(rawBytes)
        df:flush()
        df:close()
        pcall(os.remove, tmpPath)
    end
    return true, nil
end

-- ============================================================================
-- 3. Live Day R State Inspection, Separate Ground-Drop Parcels & Combat Ally
-- ============================================================================
function M.getActiveSlot()
    local mainTbl = _G.main
    if type(mainTbl) == "table" and type(mainTbl.setting) == "table" then
        if type(mainTbl.setting.get) == "function" then
            local okS, s = pcall(mainTbl.setting.get, mainTbl.setting, "slot")
            if okS and tonumber(s) then return clamp(floor(tonumber(s)), 1, 3) end
        end
        if tonumber(mainTbl.setting.slot) then
            return clamp(floor(tonumber(mainTbl.setting.slot)), 1, 3)
        end
    end
    return 1
end

function M.isInOfflineGame()
    local mainTbl = _G.main
    if type(mainTbl) ~= "table" then return false, "not_ready" end
    if type(mainTbl.loading) ~= "table" or type(mainTbl.loading.checkFinish) ~= "function"
        or not mainTbl.loading:checkFinish() then
        return false, "loading"
    end
    if type(mainTbl.character) ~= "table" or type(mainTbl.character.table) ~= "table" then
        return false, "no_character"
    end
    if rawget(mainTbl.character.table, "online") == true then
        return false, "online"
    end
    if mainTbl.character.table.inventory == nil then
        return false, "no_save"
    end
    return true, "ok"
end

function M.resolveItemObj(itemId)
    local mainTbl = _G.main
    if type(mainTbl) == "table" and type(mainTbl.itemlist) == "table" and type(mainTbl.itemlist.get) == "function" then
        local okO, obj = pcall(mainTbl.itemlist.get, mainTbl.itemlist, itemId)
        if okO and type(obj) == "table" then return obj end
    end
    return nil
end

function M.resolveItemNameById(itemId)
    local obj = M.resolveItemObj(itemId)
    if type(obj) == "table" then
        if type(obj.name) == "string" and obj.name ~= "" and not obj.name:match("^<strings%.") then
            return obj.name
        end
    end
    if type(_G.strings) == "table" and type(_G.strings[itemId]) == "table" and type(_G.strings[itemId].name) == "string" then
        return _G.strings[itemId].name
    end
    return tostring(itemId or "item")
end

function M.resolveArmorVisuals(armorId, armorIconId, playerInfo)
    local defaultIcon = "image/battle/unit_icon/player/naked.png"
    local targetId = (type(armorIconId) == "string" and armorIconId ~= "" and armorIconId ~= "nil" and armorIconId)
        or (type(armorId) == "string" and armorId ~= "" and armorId ~= "nil" and armorId)
        or nil
    if not targetId then
        return defaultIcon, nil
    end
    local itemObj = M.resolveItemObj(targetId) or M.resolveItemObj(armorId)
    if type(itemObj) ~= "table" then
        return defaultIcon, nil
    end
    local iconPath = defaultIcon
    local animData = nil
    local pInfo = type(playerInfo) == "table" and playerInfo or {}
    if type(itemObj.getArmorIcon) == "function" then
        local okI, ic = pcall(itemObj.getArmorIcon, itemObj, { playerInfo = pInfo })
        if okI and type(ic) == "string" and ic ~= "" then
            iconPath = ic
        end
    elseif type(itemObj.unitIcon) == "string" and itemObj.unitIcon ~= "" then
        iconPath = itemObj.unitIcon
    end
    if type(itemObj.getArmorAnimationData) == "function" then
        local okA, ad = pcall(itemObj.getArmorAnimationData, itemObj, { playerInfo = pInfo })
        if okA and type(ad) == "table" then
            animData = ad
        end
    end
    return iconPath, animData
end

function M.readLocalTelemetry(playerId, playerName)
    local out = {
        id = M.sanitizeId(playerId, "survivor"),
        name = tostring(playerName or playerId or "Survivor"),
        x = 0,
        y = 0,
        level = 1,
        hp = 100,
        rad = 0,
        armorId = "nil",
        armorIconId = "nil",
        transportId = "",
        transport = "On Foot",
        weaponIds = {},
        inGame = false,
        inBattle = false,
    }
    local mainTbl = _G.main
    if type(mainTbl) ~= "table" or type(mainTbl.character) ~= "table" then
        out.sig = "offline"
        return out
    end
    local cTbl = mainTbl.character.table
    local pos = cTbl and cTbl.position
    if type(pos) == "table" and isFinite(pos.x) and isFinite(pos.y) then
        out.x = tonumber(pos.x) or 0
        out.y = tonumber(pos.y) or 0
        out.inGame = (cTbl.inventory ~= nil)
    end
    if type(mainTbl.level) == "table" and type(mainTbl.level.getHeroValue) == "function" then
        local okL, lv = pcall(mainTbl.level.getHeroValue, mainTbl.level, "level")
        if okL and tonumber(lv) then out.level = max(1, floor(tonumber(lv))) end
    end
    if cTbl then
        if tonumber(cTbl.hp) then out.hp = clamp(floor(tonumber(cTbl.hp)), 0, 9999) end
        if tonumber(cTbl.radiation) then out.rad = max(0, floor(tonumber(cTbl.radiation))) end
        if type(cTbl.wearWeaponList) == "table" then
            for i = 1, #cTbl.wearWeaponList do
                local wid = cTbl.wearWeaponList[i]
                if type(wid) == "string" and wid ~= "" then
                    out.weaponIds[#out.weaponIds + 1] = wid
                end
            end
        end
    end
    local eq = mainTbl.equipment
    if type(eq) == "table" then
        if type(eq.getSlotItemId) == "function" then
            local okA, aId = pcall(eq.getSlotItemId, eq, "armor")
            if okA and type(aId) == "string" and aId ~= "" then
                out.armorId = aId
                out.armorIconId = aId
            end
            local okT, trId = pcall(eq.getSlotItemId, eq, "transport")
            if okT and type(trId) == "string" and trId ~= "" then
                out.transportId = trId
                out.transport = M.resolveItemNameById(trId)
            end
        end
        if type(eq.getIconArmorObj) == "function" then
            local okIc, icObj = pcall(eq.getIconArmorObj, eq)
            if okIc and type(icObj) == "table" and type(icObj.id) == "string" and icObj.id ~= "" then
                out.armorIconId = icObj.id
            end
        end
    end
    if type(mainTbl.cache) == "table" and type(mainTbl.cache.get) == "function" then
        local okB, isB = pcall(mainTbl.cache.get, mainTbl.cache, "isBattle")
        if okB and isB == true then out.inBattle = true end
    end
    out.sig = sformat("%d:%d:%s:%s:%s:%s:%s",
        out.level, out.hp, tostring(out.armorId), tostring(out.armorIconId),
        tostring(out.transportId), tostring(out.inGame), tconcat(out.weaponIds, ","))
    return out
end

function M.telemetryNeedsSend(prev, curr, now, lastSentAt, idleIntervalSec)
    if not prev then return true end
    if prev.sig ~= curr.sig or prev.name ~= curr.name or prev.inBattle ~= curr.inBattle then
        return true
    end
    local dx = abs((tonumber(curr.x) or 0) - (tonumber(prev.x) or 0))
    local dy = abs((tonumber(curr.y) or 0) - (tonumber(prev.y) or 0))
    if dx > 0.00003 or dy > 0.00003 then
        return (now - (lastSentAt or 0)) >= 0.22
    end
    return (now - (lastSentAt or 0)) >= (tonumber(idleIntervalSec) or 5.0)
end

-- World distance in Day R map tile units (0.015 = ~7.7 km party range)
function M.distanceWorldUnits(ax, ay, bx, by)
    if not (isFinite(ax) and isFinite(ay) and isFinite(bx) and isFinite(by)) then
        return 999
    end
    if type(_G.geometry2) == "table" and type(_G.geometry2.getDistance) == "function" then
        local okG, dG = pcall(_G.geometry2.getDistance, ax, ay, bx, by)
        if okG and type(dG) == "number" and dG >= 0 then
            return dG
        end
    end
    local dx = bx - ax
    local dy = by - ay
    return sqrt(dx * dx + dy * dy)
end

function M.distanceKm(ax, ay, bx, by)
    local wu = M.distanceWorldUnits(ax, ay, bx, by)
    if wu >= 990 then return 0 end
    return wu * 512.0
end

function M.getInventoryCount(itemId)
    if type(itemId) ~= "string" or itemId == "" then return 0 end
    local mainTbl = _G.main
    local inv = type(mainTbl) == "table" and mainTbl.inventory or nil
    if type(inv) ~= "table" or type(inv.getItemCount) ~= "function" then return 0 end
    local ok1, q1 = pcall(inv.getItemCount, itemId)
    if ok1 and type(q1) == "number" then return max(0, floor(q1)) end
    local ok2, q2 = pcall(inv.getItemCount, inv, itemId)
    if ok2 and type(q2) == "number" then return max(0, floor(q2)) end
    return 0
end

function M.getDropCount(itemId)
    if type(itemId) ~= "string" or itemId == "" then return 0 end
    local mainTbl = _G.main
    local inv = type(mainTbl) == "table" and mainTbl.inventory or nil
    if type(inv) ~= "table" or type(inv.getDropCount) ~= "function" then return 0 end
    local ok1, q1 = pcall(inv.getDropCount, itemId)
    if ok1 and type(q1) == "number" then return max(0, floor(q1)) end
    local ok2, q2 = pcall(inv.getDropCount, inv, itemId)
    if ok2 and type(q2) == "number" then return max(0, floor(q2)) end
    return 0
end

function M.isItemEquipped(itemId)
    local obj = M.resolveItemObj(itemId)
    if type(obj) ~= "table" then return false end
    local mainTbl = _G.main
    local eq = type(mainTbl) == "table" and mainTbl.equipment or nil
    if type(eq) ~= "table" then return false end
    if type(obj.getEquipSlotId) == "function" and type(eq.getSlotItemId) == "function" then
        local okS, slotId = pcall(obj.getEquipSlotId, obj)
        if okS and type(slotId) == "string" and slotId ~= "" then
            local okE, curId = pcall(eq.getSlotItemId, eq, slotId)
            if okE and curId == itemId then return true end
        end
    end
    if type(eq.checkWearWeapon) == "function" then
        local okW, worn = pcall(eq.checkWearWeapon, eq, itemId)
        if okW and worn == true then return true end
    end
    return false
end

-- Lists ALL unequipped items in player inventory (zero online giftBanItems blacklist!)
function M.listTradableInventory()
    local out = {}
    if not M.isInOfflineGame() then return out end
    local mainTbl = _G.main
    local invTbl = mainTbl.character and mainTbl.character.table and mainTbl.character.table.inventory
    local seen = {}
    if type(invTbl) == "table" then
        for k, entry in pairs(invTbl) do
            local id = (type(entry) == "table" and (entry[1] or entry.id)) or (type(k) == "string" and k) or nil
            if type(id) == "string" and id ~= "" and not seen[id] then
                seen[id] = true
                local cnt = M.getInventoryCount(id)
                local obj = M.resolveItemObj(id)
                if cnt > 0 and not M.isItemEquipped(id) then
                    out[#out + 1] = {
                        id = id,
                        name = M.resolveItemNameById(id),
                        count = cnt,
                        rank = (obj and (tonumber(obj.rank) or tonumber(obj.rare) or 1)) or 1,
                        obj = obj,
                    }
                end
            end
        end
    end
    tsort(out, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return slower(a.name) < slower(b.name)
    end)
    return out
end

function M.decodeTupleQuantity(entry, itemObj)
    if type(entry) ~= "table" then return 0 end
    if type(entry.qty) == "number" then return max(0, floor(entry.qty)) end
    if type(entry.quantity) == "number" then return max(0, floor(entry.quantity)) end
    if type(_G.math2) == "table" and type(_G.math2.cipherToNum) == "function" and entry[2] ~= nil and entry[3] ~= nil then
        local okC, num = pcall(_G.math2.cipherToNum, entry[2], entry[3])
        if okC and type(num) == "number" and num > 0 then
            return floor(num)
        end
    end
    if type(itemObj) == "table" and type(itemObj.getInfoQuantity) == "function" then
        local okQ, q = pcall(itemObj.getInfoQuantity, itemObj, entry)
        if okQ and type(q) == "number" and q > 0 then
            return floor(q)
        end
    end
    if type(entry[2]) == "number" and entry[3] == nil then
        return max(0, floor(entry[2]))
    end
    return 0
end

-- Collects ALL items currently in the local ground droplist (exact Day R Online Send Parcel mechanic, zero bans!)
function M.collectAndClearLocalDroplist()
    local okGame, reason = M.isInOfflineGame()
    if not okGame then
        return nil, "Open a game save first (" .. tostring(reason) .. ")"
    end
    local mainTbl = _G.main
    local areaId = nil
    if type(mainTbl.cache) == "table" and type(mainTbl.cache.get) == "function" then
        local okA, aid = pcall(mainTbl.cache.get, mainTbl.cache, "area", "id")
        if okA and aid ~= nil then areaId = aid end
    end
    local dropTbl = nil
    if areaId ~= nil and type(mainTbl.character) == "table" and type(mainTbl.character.get) == "function" then
        local okD, dt = pcall(mainTbl.character.get, mainTbl.character, "droplist", areaId)
        if okD and type(dt) == "table" then dropTbl = dt end
    end
    if type(dropTbl) ~= "table" then
        return nil, "Drop at least one item onto the ground first"
    end

    local items = {}
    for _, row in pairs(dropTbl) do
        if type(row) == "table" and type(row[1]) == "string" and row[1] ~= "" then
            local id = row[1]
            local obj = M.resolveItemObj(id)
            local qty = M.decodeTupleQuantity(row, obj)
            if qty >= 1 then
                local depCopy = nil
                if type(row[4]) == "table" then
                    depCopy = {}
                    for di = 1, #row[4] do
                        depCopy[di] = row[4][di]
                    end
                end
                items[#items + 1] = {
                    id = id,
                    name = M.resolveItemNameById(id),
                    qty = qty,
                    depList = depCopy,
                }
            end
        end
    end

    if #items == 0 then
        return nil, "Drop at least one item onto the ground first"
    end

    for k in pairs(dropTbl) do
        dropTbl[k] = nil
    end
    if mainTbl.inventory and type(mainTbl.inventory.afterAction) == "function" then
        pcall(mainTbl.inventory.afterAction)
    end
    M.refreshLiveGameUi(true)
    return items, nil
end

function M.deductInventoryItem(itemId, qty)
    qty = floor(tonumber(qty) or 0)
    if type(itemId) ~= "string" or itemId == "" or qty < 1 then
        return false, "Invalid item or quantity"
    end
    local okGame, reason = M.isInOfflineGame()
    if not okGame then
        return false, "Open your game save first (" .. tostring(reason) .. ")"
    end
    if M.isItemEquipped(itemId) then
        return false, "Unequip this item before sending it"
    end
    local before = M.getInventoryCount(itemId)
    if before < qty then
        return false, sformat("Not enough %s (have %d, need %d)", M.resolveItemNameById(itemId), before, qty)
    end
    local inv = _G.main and _G.main.inventory
    if type(inv) ~= "table" then return false, "Inventory unavailable" end

    if type(inv.spendItemInfo) == "function" then
        pcall(inv.spendItemInfo, inv, { info = { itemId, qty } })
    end
    if M.getInventoryCount(itemId) == before then
        local remQty = before - qty
        if remQty <= 0 and type(inv.removeItem) == "function" then
            pcall(inv.removeItem, inv, itemId)
        elseif remQty > 0 and type(inv.setItemQuantity) == "function" then
            pcall(inv.setItemQuantity, inv, itemId, remQty)
        end
        if type(inv.afterAction) == "function" then
            pcall(inv.afterAction)
        end
    end

    local after = M.getInventoryCount(itemId)
    if after ~= (before - qty) then
        if after < before and type(inv.add) == "function" then
            pcall(inv.add, { id = itemId, quantity = (before - after), depreciation = 0 })
        end
        return false, "Inventory deduction check failed"
    end
    M.refreshLiveGameUi(true)
    return true, nil
end

function M.normalizeParcelItems(parcel)
    local out = {}
    if type(parcel) ~= "table" then return out end
    if type(parcel.items) == "table" and #parcel.items > 0 then
        for i = 1, #parcel.items do
            local it = parcel.items[i]
            local id = type(it) == "table" and tostring(it.id or it[1] or "") or ""
            local qty = type(it) == "table" and floor(tonumber(it.qty or it.quantity or it[2]) or 0) or 0
            if id ~= "" and qty >= 1 then
                out[#out + 1] = {
                    id = id,
                    name = tostring((type(it) == "table" and it.name) or M.resolveItemNameById(id)),
                    qty = qty,
                    depList = type(it) == "table" and it.depList or nil,
                }
            end
        end
    elseif type(parcel.itemId) == "string" and parcel.itemId ~= "" then
        local qty = max(1, floor(tonumber(parcel.qty) or 1))
        out[#out + 1] = {
            id = parcel.itemId,
            name = tostring(parcel.itemName or M.resolveItemNameById(parcel.itemId)),
            qty = qty,
        }
    end
    return out
end

function M.describeParcelSummary(parcel)
    local items = M.normalizeParcelItems(parcel)
    if #items == 0 then return "Empty Parcel" end
    if #items == 1 then
        return sformat("%dx %s", items[1].qty, items[1].name)
    end
    return sformat("%dx %s (+%d more)", items[1].qty, items[1].name, #items - 1)
end

-- Grants parcel items either onto ground droplist (exact Day R Online ui_gift behavior) or directly into inventory
function M.grantParcelItems(parcel, preferGroundDrop)
    local items = M.normalizeParcelItems(parcel)
    if #items == 0 then
        return false, "Invalid parcel items"
    end
    if not M.isInOfflineGame() then
        return false, "Load into the map first to receive parcels"
    end
    local mainTbl = _G.main
    local inv = mainTbl and mainTbl.inventory
    if type(inv) ~= "table" then
        return false, "Inventory unavailable"
    end

    -- Atomic pre-flight item registry verification: reject unknown mod items before mutating inventory/droplist
    for i = 1, #items do
        local checkId = items[i].id
        if not M.resolveItemObj(checkId) then
            return false, M.tr(
                "Blocked unknown item '" .. tostring(checkId) .. "' (sender has a different item mod)",
                "Đã chặn vật phẩm lạ '" .. tostring(checkId) .. "' (người gửi dùng Mod vật phẩm khác)"
            )
        end
    end

    local hasArea = false
    if preferGroundDrop and type(mainTbl.cache) == "table" and type(mainTbl.cache.get) == "function" then
        local okA, aid = pcall(mainTbl.cache.get, mainTbl.cache, "area", "id")
        hasArea = (okA and aid ~= nil)
    end

    for i = 1, #items do
        local it = items[i]
        local placed = false
        if preferGroundDrop and hasArea and type(inv.putItemTo) == "function" then
            local dropBefore = M.getDropCount(it.id)
            local okP = pcall(inv.putItemTo, {
                camp = true,
                id = it.id,
                quantity = it.qty,
                depList = it.depList,
            })
            local dropAfter = M.getDropCount(it.id)
            if okP and dropAfter >= (dropBefore + it.qty) then
                placed = true
            end
        end
        if not placed and type(inv.add) == "function" then
            local invBefore = M.getInventoryCount(it.id)
            local dropBefore = M.getDropCount(it.id)
            local dep0 = (type(it.depList) == "table" and tonumber(it.depList[1])) or 0
            local okA = pcall(inv.add, { id = it.id, quantity = it.qty, depreciation = dep0 })
            local invAfter = M.getInventoryCount(it.id)
            local dropAfter = M.getDropCount(it.id)
            if okA and ((invAfter + dropAfter) >= (invBefore + dropBefore + it.qty)) then
                placed = true
            end
        end
        if not placed then
            return false, "Could not place item '" .. tostring(it.id) .. "' (missing mod item?)"
        end
    end

    if type(mainTbl.character) == "table" and type(mainTbl.character.get) == "function" and type(mainTbl.character.edit) == "function" then
        pcall(function()
            local prev = tonumber(mainTbl.character:get("statistics", "giftReceived")) or 0
            mainTbl.character:edit({ "statistics", "giftReceived" }, prev + 1)
        end)
    end
    M.refreshLiveGameUi(true)
    return true, nil
end

function M.grantInventoryItem(itemId, qty)
    return M.grantParcelItems({ itemId = itemId, qty = qty }, false)
end

function M.refreshLiveGameUi(saveNow)
    local mainTbl = _G.main
    if type(mainTbl) ~= "table" then return end
    if type(mainTbl.equipment) == "table" and type(mainTbl.equipment.updateAll) == "function" then
        pcall(mainTbl.equipment.updateAll, mainTbl.equipment)
    end
    if type(mainTbl.interface) == "table" and type(mainTbl.interface.update) == "function" then
        for _, uiId in ipairs({ "inventory", "droplist", "gift", "game_top", "game_bottom", "equipment", "map" }) do
            pcall(mainTbl.interface.update, mainTbl.interface, uiId)
        end
    end
    if saveNow and type(mainTbl.game) == "table" and type(mainTbl.game.save) == "function" then
        pcall(mainTbl.game.save, mainTbl.game)
    end
end

-- Captures exact combat ally snapshot matching lib.multiplayer.server.invite:take
function M.captureLocalBattleSnapshot(playerName, fallbackTelem)
    local snap = {
        name = tostring(playerName or (fallbackTelem and fallbackTelem.name) or "Ally"),
        hp = 100,
        armorId = (fallbackTelem and fallbackTelem.armorId ~= "nil" and fallbackTelem.armorId) or nil,
        armorIconId = (fallbackTelem and fallbackTelem.armorIconId ~= "nil" and fallbackTelem.armorIconId) or nil,
        armorDep = 0,
        icon = "naked",
        wearWeaponList = (fallbackTelem and type(fallbackTelem.weaponIds) == "table" and fallbackTelem.weaponIds) or {},
        apStart = 5,
        apRegen = 4,
        apMax = 10,
        speed = 3,
        apMove = 1,
        battleEffectList = {},
    }
    if not M.isInOfflineGame() then
        return snap
    end
    local mainTbl = _G.main
    pcall(function()
        if mainTbl.equipment and type(mainTbl.equipment.checkWeaponAll) == "function" then
            mainTbl.equipment:checkWeaponAll()
        end
        local iconArmor = mainTbl.equipment and mainTbl.equipment.getIconArmorObj and mainTbl.equipment:getIconArmorObj()
        local armorObj = mainTbl.equipment and mainTbl.equipment.getSlotItemObj and mainTbl.equipment:getSlotItemObj("armor")
        if type(armorObj) == "table" and type(armorObj.id) == "string" then
            snap.armorId = armorObj.id
            if mainTbl.inventory and type(mainTbl.inventory.getItem) == "function" then
                local invRow = mainTbl.inventory.getItem(armorObj.id)
                if type(invRow) == "table" and type(invRow[4]) == "table" and tonumber(invRow[4][1]) then
                    snap.armorDep = tonumber(invRow[4][1])
                end
            end
        end
        snap.armorIconId = (type(iconArmor) == "table" and iconArmor.id) or snap.armorId
        if mainTbl.seasonEvent and type(mainTbl.seasonEvent.getItemLevel) == "function" then
            for _, sk in ipairs({ "halloween", "new_year", "emba_event", "china_season" }) do
                snap[sk] = mainTbl.seasonEvent:getItemLevel(sk)
            end
        end
        local hpVal = mainTbl.character and mainTbl.character.get and mainTbl.character:get("hp")
        if tonumber(hpVal) then snap.hp = max(1, ceil(tonumber(hpVal))) end
        local wList = mainTbl.character and mainTbl.character.get and mainTbl.character:get("wearWeaponList")
        if type(wList) == "table" and #wList > 0 then
            local copyW = {}
            for i = 1, #wList do copyW[i] = wList[i] end
            snap.wearWeaponList = copyW
        end
        local bUnit = mainTbl.battle and mainTbl.battle.unit
        local calc = mainTbl.calculate
        if bUnit and type(bUnit.get) == "function" and calc and type(calc.getUnitValue) == "function" then
            snap.apStart = (tonumber(bUnit:get("hero", "apStart")) or 4) + (tonumber(calc:getUnitValue("apStart", 0)) or 0)
            snap.apRegen = (tonumber(bUnit:get("hero", "apRegen")) or 4) + (tonumber(calc:getUnitValue("apRegen", 0)) or 0)
            snap.apMax = (tonumber(bUnit:get("hero", "apMax")) or 8) + (tonumber(calc:getUnitValue("apMax", 0)) or 0)
            snap.speed = (tonumber(bUnit:get("hero", "speed")) or 3) + (tonumber(calc:getUnitValue("unitSpeed", 0)) or 0)
            snap.apMove = (tonumber(bUnit:get("hero", "apMove")) or 1) + (tonumber(calc:getUnitValue("apMove", 0)) or 0)
        end
    end)
    return snap
end

-- Builds exact myAllyOnline combat unit table matching lib.multiplayer.server.invite:response
function M.buildAllyOnlineUnit(snapData)
    if type(snapData) ~= "table" then return nil end
    local mainTbl = _G.main
    if type(mainTbl) ~= "table" then return nil end

    local partyColor = { 0.45, 0.92, 0.38 }
    if type(mainTbl.color) == "table" and type(mainTbl.color.getValue) == "function" then
        local okC, c = pcall(mainTbl.color.getValue, mainTbl.color, "player_party")
        if okC and type(c) == "table" then partyColor = c end
    end

    local armorObj = snapData.armorId and M.resolveItemObj(snapData.armorId) or nil
    local seasonArmorObj = nil
    if armorObj and type(mainTbl.seasonEvent) == "table" and type(mainTbl.seasonEvent.getItemObj) == "function" then
        local okS, so = pcall(mainTbl.seasonEvent.getItemObj, mainTbl.seasonEvent, snapData.armorId, snapData)
        if okS and type(so) == "table" then seasonArmorObj = so end
    end
    local iconPath = M.resolveArmorVisuals(snapData.armorId, snapData.armorIconId, snapData)

    local hp = max(1, ceil(tonumber(snapData.hp) or 100))
    local ally = {
        id = "ally_online",
        isAllyOnline = true,
        name = tostring(snapData.name or "Ally"),
        hp = hp,
        hpMax = max(hp, 100),
        apStart = tonumber(snapData.apStart) or 5,
        apRegen = tonumber(snapData.apRegen) or 4,
        apMax = tonumber(snapData.apMax) or 10,
        speed = tonumber(snapData.speed) or 3,
        apMove = tonumber(snapData.apMove) or 1,
        iconLayer = {
            image = iconPath,
            color = partyColor,
        },
    }

    if type(armorObj) == "table" then
        local armorLoss = tonumber(armorObj.armorLoss) or 0.5
        local armorMax = tonumber((seasonArmorObj and seasonArmorObj.armor) or armorObj.armor) or 0
        local dep = clamp(tonumber(snapData.armorDep) or 0, 0, 100)
        ally.armorMax = armorMax
        ally.armor = max(0, ceil((armorMax * armorLoss) * ((1 / armorLoss) - dep * 0.01)))
    end

    local weaponList = {}
    local effectList = {}
    if type(snapData.battleEffectList) == "table" and mainTbl.battle and mainTbl.battle.effect then
        for i = 1, #snapData.battleEffectList do
            local effId = snapData.battleEffectList[i]
            local okE, effObj = pcall(mainTbl.battle.effect.get, mainTbl.battle.effect, effId)
            if okE and type(effObj) == "table" and effObj.id then
                effectList[#effectList + 1] = { id = effObj.id }
            end
        end
    end

    if type(snapData.wearWeaponList) == "table" and mainTbl.battle and mainTbl.battle.weapon then
        for i = 1, #snapData.wearWeaponList do
            local wid = snapData.wearWeaponList[i]
            local itemObj = wid and M.resolveItemObj(wid)
            local bwId = itemObj and (itemObj.weaponId or itemObj.id) or wid
            if type(bwId) == "string" and bwId ~= "" then
                local okW, bwObj = pcall(mainTbl.battle.weapon.get, mainTbl.battle.weapon, bwId)
                if okW and type(bwObj) == "table" and bwObj.id then
                    local entry = { id = bwObj.id }
                    if bwObj.isSummon or bwObj.isEffect then
                        entry.maxUse = 3
                        entry.cooldown = 3
                    elseif bwObj.isTargetExplosion then
                        entry.cooldown = 1
                    end
                    weaponList[#weaponList + 1] = entry
                end
            end
        end
    end
    weaponList[#weaponList + 1] = { id = "fist" }
    ally.weaponList = weaponList
    ally.effectList = effectList
    return ally
end

-- ============================================================================
-- 4. Multi-Layer Symmetric Mod Parity Guard & Save Bundle Capture / Restore
-- ============================================================================
-- Pure client-side UI/language localization mods that add ZERO items, recipes,
-- battle units, stats, or world locations (safe across English <-> Vietnamese peers).
M.COSMETIC_CLIENT_ONLY_MODS = {
    vietnamese_translation = true,
    __dayr_autotest_probe = true,
}

local modCodeHashCache = {}
local cachedItemRegistryCount = -1
local cachedItemRegistrySample = ""
local cachedItemRegistryHash = ""

function M.clearModManifestCache()
    modCodeHashCache = {}
    cachedItemRegistryCount = -1
    cachedItemRegistrySample = ""
    cachedItemRegistryHash = ""
end

local function normalizeModId(rawId)
    local id = slower(sgsub(tostring(rawId or ""), "^%s+", ""))
    id = sgsub(id, "%s+$", "")
    return id
end

local function canonicalizeScriptBytes(raw)
    if type(raw) ~= "string" or raw == "" then return "" end
    if ssub(raw, 1, 3) == "\239\187\191" then
        raw = ssub(raw, 4)
    end
    raw = sgsub(raw, "\r\n", "\n")
    raw = sgsub(raw, "\r", "\n")
    raw = sgsub(raw, "[ \t\n]+$", "")
    return raw
end

local DECLARATIVE_MOD_JSON_KEYS = {
    "version", "entry", "items", "armor", "ammo", "transport",
    "battle_weapons", "recipes", "events", "code_puzzles",
    "collections", "sounds", "append", "patch_by_id",
}

local function canonicalSerializeValue(val, depth)
    depth = (depth or 0) + 1
    if depth > 14 then return "\"<max_depth>\"" end
    local tv = type(val)
    if tv == "nil" then
        return "null"
    elseif tv == "boolean" then
        return val and "true" or "false"
    elseif tv == "number" then
        return tostring(val)
    elseif tv == "string" then
        return sformat("%q", canonicalizeScriptBytes(val))
    elseif tv == "table" then
        local n = #val
        local isArr = true
        local count = 0
        for k in pairs(val) do
            count = count + 1
            if type(k) ~= "number" or k < 1 or k > n or floor(k) ~= k then
                isArr = false
            end
        end
        if isArr and count == n then
            local parts = {}
            for i = 1, n do
                parts[i] = canonicalSerializeValue(val[i], depth)
            end
            return "[" .. tconcat(parts, ",") .. "]"
        else
            local keys = {}
            for k in pairs(val) do
                keys[#keys + 1] = tostring(k)
            end
            tsort(keys)
            local parts = {}
            local keyLookup = {}
            for k in pairs(val) do
                keyLookup[tostring(k)] = k
            end
            for i = 1, #keys do
                local ks = keys[i]
                parts[i] = sformat("%q:%s", ks, canonicalSerializeValue(val[keyLookup[ks]], depth))
            end
            return "{" .. tconcat(parts, ",") .. "}"
        end
    end
    return sformat("%q", tostring(val))
end

local function canonicalizeModJsonBytes(raw, isRootModJson)
    local norm = canonicalizeScriptBytes(raw)
    if norm == "" then return "" end
    if jsonLib and type(jsonLib.decode) == "function" then
        local okJ, dec = pcall(jsonLib.decode, norm)
        if okJ and type(dec) == "table" then
            if isRootModJson then
                local subset = {}
                for i = 1, #DECLARATIVE_MOD_JSON_KEYS do
                    local k = DECLARATIVE_MOD_JSON_KEYS[i]
                    if dec[k] ~= nil then
                        subset[k] = dec[k]
                    end
                end
                return canonicalSerializeValue(subset, 0)
            end
            return canonicalSerializeValue(dec, 0)
        end
    end
    return norm
end

local function resolveModDiskLocation(ModAPI, modId, source, entryScript)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    local isFlatJson = (ssub(modId, -5) == ".json")
    local entryName = (type(entryScript) == "string" and entryScript ~= "" and entryScript) or "init.lua"

    local candidateRoots = {}
    if source == "documents" and docsRoot then
        candidateRoots[#candidateRoots + 1] = docsRoot .. "/mods"
    end
    if type(system) == "table" and type(system.pathForFile) == "function" then
        if system.DocumentsDirectory ~= nil then
            local probeRel = isFlatJson and ("mods/" .. modId) or ("mods/" .. modId .. "/mod.json")
            local pDoc = system.pathForFile(probeRel, system.DocumentsDirectory)
                or (not isFlatJson and system.pathForFile("mods/" .. modId .. "/" .. entryName, system.DocumentsDirectory))
            if type(pDoc) == "string" and pDoc ~= "" then
                local normP = sgsub(pDoc, "\\", "/")
                local rootP = isFlatJson and normP:match("^(.*)/[^/]+$") or normP:match("^(.*)/[^/]+/[^/]+$")
                if rootP then candidateRoots[#candidateRoots + 1] = rootP end
            end
        end
        if system.ResourceDirectory ~= nil then
            local probeRel = isFlatJson and ("mods/" .. modId) or ("mods/" .. modId .. "/mod.json")
            local pRes = system.pathForFile(probeRel, system.ResourceDirectory)
                or (not isFlatJson and system.pathForFile("mods/" .. modId .. "/" .. entryName, system.ResourceDirectory))
            if type(pRes) == "string" and pRes ~= "" then
                local normP = sgsub(pRes, "\\", "/")
                local rootP = isFlatJson and normP:match("^(.*)/[^/]+$") or normP:match("^(.*)/[^/]+/[^/]+$")
                if rootP then candidateRoots[#candidateRoots + 1] = rootP end
            end
        end
    end
    if docsRoot then
        candidateRoots[#candidateRoots + 1] = docsRoot .. "/mods"
    end
    if SELF_MODS_ROOT then
        candidateRoots[#candidateRoots + 1] = SELF_MODS_ROOT
    end

    local seen = {}
    for i = 1, #candidateRoots do
        local r = sgsub(sgsub(tostring(candidateRoots[i] or ""), "\\", "/"), "/+$", "")
        if r ~= "" and not seen[r] then
            seen[r] = true
            local target = r .. "/" .. modId
            if isFlatJson then
                local f = io.open(target, "rb")
                if f then
                    f:close()
                    return target, true
                end
            else
                if lfsLib then
                    local okA, attr = pcall(lfsLib.attributes, target)
                    if okA and type(attr) == "table" and attr.mode == "directory" then
                        return target, false
                    end
                end
                local f1 = io.open(target .. "/mod.json", "rb") or io.open(target .. "/" .. entryName, "rb")
                if f1 then
                    f1:close()
                    return target, false
                end
            end
        end
    end
    return nil, isFlatJson
end

local function collectModCodeFilesRecursive(absDir, relPrefix, outFiles)
    if not lfsLib then return end
    local okD, iter, dirObj = pcall(lfsLib.dir, absDir)
    if not okD or not iter then return end
    local names = {}
    for entry in iter, dirObj do
        if entry ~= "." and entry ~= ".." and ssub(entry, 1, 1) ~= "." then
            names[#names + 1] = entry
        end
    end
    tsort(names)
    for i = 1, #names do
        local name = names[i]
        local low = slower(name)
        if ssub(low, -9) ~= ".disabled" and low ~= "art" and low ~= "__pycache__" then
            local childAbs = absDir .. "/" .. name
            local childRel = (relPrefix ~= "" and (relPrefix .. "/" .. name)) or name
            local okA, attr = pcall(lfsLib.attributes, childAbs)
            if okA and type(attr) == "table" then
                if attr.mode == "directory" then
                    collectModCodeFilesRecursive(childAbs, childRel, outFiles)
                elseif attr.mode == "file" then
                    if ssub(low, -4) == ".lua" or ssub(low, -5) == ".json" then
                        outFiles[#outFiles + 1] = {
                            rel = childRel,
                            abs = childAbs,
                            isJson = (ssub(low, -5) == ".json"),
                        }
                    end
                end
            end
        end
    end
end

function M.computeModCodeHash(ModAPI, modId, source, version, entryScript)
    local cleanId = normalizeModId(modId)
    if cleanId == "" then return "" end
    local docsKey = tostring(M.resolveDocsRoot(ModAPI) or "")
    local cacheKey = docsKey .. "|" .. cleanId .. "|" .. tostring(source or "") .. "|" .. tostring(version or "")
    if modCodeHashCache[cacheKey] ~= nil then
        return modCodeHashCache[cacheKey]
    end

    local diskPath, isFlatJson = resolveModDiskLocation(ModAPI, cleanId, source, entryScript)
    local digest = ""
    if diskPath then
        if isFlatJson then
            local raw = M.readFileRaw(diskPath)
            if type(raw) == "string" then
                digest = ssub(M.wireHash("flat_json_v2:" .. cleanId .. ":" .. canonicalizeModJsonBytes(raw, false)), 1, 12)
            end
        else
            local files = {}
            collectModCodeFilesRecursive(diskPath, "", files)
            if #files == 0 then
                for _, fallbackRel in ipairs({ "mod.json", entryScript or "init.lua", "init.lua" }) do
                    local raw = M.readFileRaw(diskPath .. "/" .. fallbackRel)
                    if type(raw) == "string" then
                        files[#files + 1] = {
                            rel = fallbackRel,
                            abs = diskPath .. "/" .. fallbackRel,
                            isJson = (ssub(slower(fallbackRel), -5) == ".json"),
                        }
                    end
                end
            end
            tsort(files, function(a, b) return a.rel < b.rel end)
            local chunks = { "folder_mod_v2:" .. cleanId }
            local seenRel = {}
            for i = 1, #files do
                local f = files[i]
                if not seenRel[f.rel] then
                    seenRel[f.rel] = true
                    local raw = M.readFileRaw(f.abs)
                    if type(raw) == "string" then
                        local norm = f.isJson
                            and canonicalizeModJsonBytes(raw, f.rel == "mod.json")
                            or canonicalizeScriptBytes(raw)
                        chunks[#chunks + 1] = f.rel .. "=" .. M.wireHash(norm)
                    end
                end
            end
            if #chunks > 1 then
                digest = ssub(M.wireHash(tconcat(chunks, "\n")), 1, 12)
            end
        end
    end

    modCodeHashCache[cacheKey] = digest
    return digest
end

function M.getActiveWorldId(ModAPI)
    if ModAPI and type(ModAPI.isSandboxMode) == "function" then
        local okS, inSandbox = pcall(ModAPI.isSandboxMode)
        if okS and inSandbox == true then
            local mapId = "custom"
            if type(ModAPI.getActiveSandboxMap) == "function" then
                local okM, sm = pcall(ModAPI.getActiveSandboxMap)
                if okM and type(sm) == "table" and type(sm.id) == "string" and sm.id ~= "" then
                    mapId = slower(sm.id)
                end
            end
            return "sandbox:" .. mapId
        end
    end
    return "vanilla"
end

function M.computeItemRegistryFingerprint()
    local mainTbl = _G.main
    local itemlist = type(mainTbl) == "table" and mainTbl.itemlist or nil
    if type(itemlist) ~= "table" then
        return 0, ""
    end

    local ids = {}
    local seen = {}
    if type(itemlist.table) == "table" then
        for k, v in pairs(itemlist.table) do
            local id = (type(v) == "table" and type(v.id) == "string" and v.id)
                or (type(k) == "string" and k)
                or nil
            if type(id) == "string" and id ~= "" and not seen[id] then
                seen[id] = true
                ids[#ids + 1] = id
            end
        end
    end
    if #ids == 0 and type(itemlist.getList) == "function" then
        local okL, list = pcall(itemlist.getList, itemlist)
        if okL and type(list) == "table" then
            for i = 1, #list do
                local obj = list[i]
                local id = type(obj) == "table" and obj.id or nil
                if type(id) == "string" and id ~= "" and not seen[id] then
                    seen[id] = true
                    ids[#ids + 1] = id
                end
            end
        end
    end

    local count = #ids
    if count == 0 then
        return 0, ""
    end
    tsort(ids)
    local mid = ids[max(1, floor(count * 0.5))] or ""
    local sample = tostring(count) .. ":" .. tostring(ids[1]) .. ":" .. mid .. ":" .. tostring(ids[count])
    if count == cachedItemRegistryCount and sample == cachedItemRegistrySample and cachedItemRegistryHash ~= "" then
        return count, cachedItemRegistryHash
    end
    local digest = ssub(M.wireHash("items_v2:" .. tostring(count) .. ":" .. tconcat(ids, ",")), 1, 16)
    cachedItemRegistryCount = count
    cachedItemRegistrySample = sample
    cachedItemRegistryHash = digest
    return count, digest
end

local function normalizeGameVersionMajorMinor(verStr)
    local s = tostring(verStr or "")
    local maj, minVer = s:match("^(%d+)%.(%d+)")
    if maj and minVer then
        return maj .. "." .. minVer
    end
    return ""
end

local cachedModManifest = nil
local cachedModManifestLoadedCount = -1

function M.invalidateModManifest()
    cachedModManifest = nil
    cachedModManifestLoadedCount = -1
end

function M.buildModManifest(ModAPI)
    local entries = {}
    local modRecords = {}
    local cosmeticEntries = {}
    local loaded = (ModAPI and type(ModAPI.loadedMods) == "table") and ModAPI.loadedMods or {}
    local metaMap = (ModAPI and type(ModAPI.modMeta) == "table") and ModAPI.modMeta or {}
    local seen = {}

    for i = 1, #loaded do
        local m = loaded[i]
        local rawId = type(m) == "table" and tostring(m.id or "") or ""
        local id = normalizeModId(rawId)
        if id ~= "" and id ~= "__dayr_autotest_probe" and not seen[id] then
            seen[id] = true
            local info = metaMap[rawId] or metaMap[id] or m
            local ver = (type(info) == "table" and info.version and tostring(info.version))
                or (type(m) == "table" and m.version and tostring(m.version))
                or "0.0.0"
            local dispName = (type(info) == "table" and type(info.name) == "string" and info.name ~= "" and info.name)
                or (type(m) == "table" and type(m.name) == "string" and m.name ~= "" and m.name)
                or rawId
            local src = (type(info) == "table" and info.source) or (type(m) == "table" and m.source) or nil
            local entryName = (type(info) == "table" and info.entry) or "init.lua"
            local codeHash = M.computeModCodeHash(ModAPI, rawId, src, ver, entryName)

            if M.COSMETIC_CLIENT_ONLY_MODS[id] then
                cosmeticEntries[#cosmeticEntries + 1] = id .. "@" .. ver
            else
                local sig = (codeHash ~= "") and (id .. "@" .. ver .. "#" .. codeHash) or (id .. "@" .. ver)
                entries[#entries + 1] = sig
                modRecords[#modRecords + 1] = {
                    id = id,
                    name = dispName,
                    version = ver,
                    codeHash = codeHash,
                }
            end
        end
    end

    tsort(entries)
    tsort(cosmeticEntries)
    tsort(modRecords, function(a, b) return a.id < b.id end)

    local worldId = M.getActiveWorldId(ModAPI)
    local gameVer = tostring(
        (ModAPI and type(ModAPI.gameVersion) == "string" and ModAPI.gameVersion ~= "" and ModAPI.gameVersion ~= "unknown" and ModAPI.gameVersion)
        or _G.CURRENT_VERSION
        or "1.920.1.2"
    )
    local itemCount, itemHash = M.computeItemRegistryFingerprint()
    local paritySeed = sformat("mods_v2|proto=%d|world=%s|mods=%s",
        M.PROTOCOL_VERSION, worldId, tconcat(entries, ";"))

    local manifest = {
        schema = 2,
        proto = M.PROTOCOL_VERSION,
        gameVersion = gameVer,
        worldId = worldId,
        itemCount = itemCount,
        itemHash = itemHash,
        mods = modRecords,
        entries = entries,
        cosmetic = cosmeticEntries,
        gameplayModCount = #modRecords,
        hash = M.wireHash(paritySeed),
    }
    cachedModManifest = manifest
    cachedModManifestLoadedCount = #loaded
    return manifest
end

function M.getCachedModManifest(ModAPI)
    local loaded = (ModAPI and type(ModAPI.loadedMods) == "table") and ModAPI.loadedMods or nil
    local loadedLen = loaded and #loaded or 0
    if cachedModManifest ~= nil
        and loadedLen == cachedModManifestLoadedCount
        and cachedModManifest.worldId == M.getActiveWorldId(ModAPI)
        and not (cachedModManifest.itemCount == 0
            and type(_G.main) == "table"
            and type(_G.main.itemlist) == "table"
            and type(_G.main.itemlist.table) == "table"
            and next(_G.main.itemlist.table) ~= nil)
    then
        return cachedModManifest
    end
    return M.buildModManifest(ModAPI)
end

local function parseManifestModsMap(manifestOrEntries)
    local byId = {}
    local meta = {
        proto = nil,
        gameVersion = nil,
        worldId = nil,
        itemCount = 0,
        itemHash = "",
    }
    if type(manifestOrEntries) ~= "table" then
        return byId, meta
    end

    local isFullManifest = (manifestOrEntries.mods ~= nil)
        or (manifestOrEntries.entries ~= nil)
        or (manifestOrEntries.worldId ~= nil)
        or (manifestOrEntries.proto ~= nil)
        or (manifestOrEntries.itemCount ~= nil)

    if isFullManifest then
        meta.proto = tonumber(manifestOrEntries.proto)
        meta.gameVersion = manifestOrEntries.gameVersion and tostring(manifestOrEntries.gameVersion) or nil
        meta.worldId = manifestOrEntries.worldId and tostring(manifestOrEntries.worldId) or nil
        meta.itemCount = tonumber(manifestOrEntries.itemCount) or 0
        meta.itemHash = tostring(manifestOrEntries.itemHash or "")

        if type(manifestOrEntries.mods) == "table" and #manifestOrEntries.mods > 0 then
            for i = 1, #manifestOrEntries.mods do
                local rec = manifestOrEntries.mods[i]
                if type(rec) == "table" then
                    local id = normalizeModId(rec.id)
                    if id ~= "" and not M.COSMETIC_CLIENT_ONLY_MODS[id] then
                        byId[id] = {
                            id = id,
                            name = tostring(rec.name or id),
                            version = tostring(rec.version or "0.0.0"),
                            codeHash = tostring(rec.codeHash or ""),
                        }
                    end
                end
            end
            return byId, meta
        end
    end

    local rawList = isFullManifest and (manifestOrEntries.entries or {}) or manifestOrEntries
    for i = 1, #rawList do
        local item = rawList[i]
        if type(item) == "string" then
            local rawId, rest = item:match("^([^@#]+)(.*)$")
            local id = normalizeModId(rawId)
            if id ~= "" and not M.COSMETIC_CLIENT_ONLY_MODS[id] then
                local ver = "0.0.0"
                local cHash = ""
                if type(rest) == "string" and rest ~= "" then
                    local vPart = rest:match("@([^#]+)")
                    local hPart = rest:match("#([%w_%-]+)")
                    if vPart and vPart ~= "" then ver = vPart end
                    if hPart and hPart ~= "" then cHash = hPart end
                end
                byId[id] = {
                    id = id,
                    name = id,
                    version = ver,
                    codeHash = cHash,
                }
            end
        elseif type(item) == "table" and item.id then
            local id = normalizeModId(item.id)
            if id ~= "" and not M.COSMETIC_CLIENT_ONLY_MODS[id] then
                byId[id] = {
                    id = id,
                    name = tostring(item.name or id),
                    version = tostring(item.version or "0.0.0"),
                    codeHash = tostring(item.codeHash or ""),
                }
            end
        end
    end
    return byId, meta
end

function M.verifyModManifests(hostManifestOrEntries, clientManifestOrEntries)
    local hostMods, hostMeta = parseManifestModsMap(hostManifestOrEntries)
    local clientMods, clientMeta = parseManifestModsMap(clientManifestOrEntries)

    local diff = {
        ok = true,
        protoMismatch = nil,
        gameVersionMismatch = nil,
        worldMismatch = nil,
        missing = {},
        extra = {},
        versionMismatch = {},
        hashMismatch = {},
        itemMismatch = nil,
    }

    if hostMeta.proto and clientMeta.proto and hostMeta.proto ~= clientMeta.proto then
        diff.ok = false
        diff.protoMismatch = {
            hostProto = hostMeta.proto,
            clientProto = clientMeta.proto,
        }
    end

    if hostMeta.worldId and clientMeta.worldId and hostMeta.worldId ~= clientMeta.worldId then
        diff.ok = false
        diff.worldMismatch = {
            hostWorld = hostMeta.worldId,
            clientWorld = clientMeta.worldId,
        }
    end

    if hostMeta.gameVersion and clientMeta.gameVersion then
        local hMaj = normalizeGameVersionMajorMinor(hostMeta.gameVersion)
        local cMaj = normalizeGameVersionMajorMinor(clientMeta.gameVersion)
        if hMaj ~= "" and cMaj ~= "" and hMaj ~= cMaj then
            diff.ok = false
            diff.gameVersionMismatch = {
                hostVersion = hostMeta.gameVersion,
                clientVersion = clientMeta.gameVersion,
            }
        end
    end

    local allIds = {}
    local seen = {}
    for id in pairs(hostMods) do
        seen[id] = true
        allIds[#allIds + 1] = id
    end
    for id in pairs(clientMods) do
        if not seen[id] then
            seen[id] = true
            allIds[#allIds + 1] = id
        end
    end
    tsort(allIds)

    for i = 1, #allIds do
        local id = allIds[i]
        local h = hostMods[id]
        local c = clientMods[id]
        if h and not c then
            diff.ok = false
            diff.missing[#diff.missing + 1] = {
                id = id,
                name = h.name,
                hostVersion = h.version,
            }
        elseif c and not h then
            diff.ok = false
            diff.extra[#diff.extra + 1] = {
                id = id,
                name = c.name,
                clientVersion = c.version,
            }
        elseif h and c then
            if h.version ~= c.version then
                diff.ok = false
                diff.versionMismatch[#diff.versionMismatch + 1] = {
                    id = id,
                    name = (h.name ~= id and h.name) or c.name,
                    hostVersion = h.version,
                    clientVersion = c.version,
                }
            elseif h.codeHash ~= "" and c.codeHash ~= "" and h.codeHash ~= c.codeHash then
                diff.ok = false
                diff.hashMismatch[#diff.hashMismatch + 1] = {
                    id = id,
                    name = (h.name ~= id and h.name) or c.name,
                    version = h.version,
                    hostHash = ssub(h.codeHash, 1, 8),
                    clientHash = ssub(c.codeHash, 1, 8),
                }
            end
        end
    end

    if hostMeta.itemCount > 0 and clientMeta.itemCount > 0
        and hostMeta.itemHash ~= "" and clientMeta.itemHash ~= "" then
        if hostMeta.itemCount ~= clientMeta.itemCount or hostMeta.itemHash ~= clientMeta.itemHash then
            diff.ok = false
            diff.itemMismatch = {
                hostCount = hostMeta.itemCount,
                clientCount = clientMeta.itemCount,
                hostHash = ssub(hostMeta.itemHash, 1, 8),
                clientHash = ssub(clientMeta.itemHash, 1, 8),
            }
        end
    end

    return diff.ok, diff
end

function M.formatParityDiffWire(diff)
    if type(diff) ~= "table" or diff.ok then
        return "Mods Matched"
    end
    local parts = {}
    if diff.protoMismatch then
        parts[#parts + 1] = sformat("Protocol mismatch (Host v%s vs Client v%s)",
            tostring(diff.protoMismatch.hostProto), tostring(diff.protoMismatch.clientProto))
    end
    if diff.worldMismatch then
        parts[#parts + 1] = sformat("World mismatch (Host=%s vs Client=%s)",
            tostring(diff.worldMismatch.hostWorld), tostring(diff.worldMismatch.clientWorld))
    end
    if diff.gameVersionMismatch then
        parts[#parts + 1] = sformat("Game version mismatch (Host %s vs Client %s)",
            tostring(diff.gameVersionMismatch.hostVersion), tostring(diff.gameVersionMismatch.clientVersion))
    end
    if type(diff.missing) == "table" and #diff.missing > 0 then
        local items = {}
        for i = 1, #diff.missing do
            local m = diff.missing[i]
            items[i] = sformat("%s@%s", tostring(m.id), tostring(m.hostVersion))
        end
        parts[#parts + 1] = "Missing: " .. tconcat(items, ", ")
    end
    if type(diff.extra) == "table" and #diff.extra > 0 then
        local items = {}
        for i = 1, #diff.extra do
            local m = diff.extra[i]
            items[i] = sformat("%s@%s", tostring(m.id), tostring(m.clientVersion))
        end
        parts[#parts + 1] = "Extra: " .. tconcat(items, ", ")
    end
    if type(diff.versionMismatch) == "table" and #diff.versionMismatch > 0 then
        local items = {}
        for i = 1, #diff.versionMismatch do
            local m = diff.versionMismatch[i]
            items[i] = sformat("%s (Host %s vs Client %s)", tostring(m.id), tostring(m.hostVersion), tostring(m.clientVersion))
        end
        parts[#parts + 1] = "Version mismatch: " .. tconcat(items, ", ")
    end
    if type(diff.hashMismatch) == "table" and #diff.hashMismatch > 0 then
        local items = {}
        for i = 1, #diff.hashMismatch do
            local m = diff.hashMismatch[i]
            items[i] = sformat("%s@%s [%s vs %s]", tostring(m.id), tostring(m.version), tostring(m.hostHash), tostring(m.clientHash))
        end
        parts[#parts + 1] = "Modified files checksum mismatch: " .. tconcat(items, ", ")
    end
    if diff.itemMismatch then
        parts[#parts + 1] = sformat("Item registry mismatch (Host %s items [%s] vs Client %s items [%s])",
            tostring(diff.itemMismatch.hostCount), tostring(diff.itemMismatch.hostHash),
            tostring(diff.itemMismatch.clientCount), tostring(diff.itemMismatch.clientHash))
    end
    return "Mod parity mismatch. " .. tconcat(parts, " | ")
end

local function formatModLabel(rec, ver)
    local id = tostring(rec.id or "")
    local nm = tostring(rec.name or id)
    if nm ~= "" and slower(nm) ~= slower(id) then
        return sformat("%s (%s v%s)", nm, id, tostring(ver or "0.0.0"))
    end
    return sformat("%s v%s", id, tostring(ver or "0.0.0"))
end

function M.formatParityDiffForUser(diff)
    if type(diff) ~= "table" or diff.ok then
        return M.tr("Mods Matched", "Mod đồng bộ")
    end
    local vi = M.isVietnamese()
    local parts = {}

    if diff.protoMismatch then
        parts[#parts + 1] = vi
            and "Khác phiên bản Geiger LAN Co-op (hãy cập nhật Mod lên bản mới nhất)"
            or "Different Geiger LAN Co-op network version (update Geiger LAN Co-op on both devices)"
    end
    if diff.worldMismatch then
        parts[#parts + 1] = vi
            and sformat("Khác chế độ bản đồ (Chủ phòng: %s, Bạn: %s)", tostring(diff.worldMismatch.hostWorld), tostring(diff.worldMismatch.clientWorld))
            or sformat("Different world map mode (Host: %s, You: %s)", tostring(diff.worldMismatch.hostWorld), tostring(diff.worldMismatch.clientWorld))
    end
    if diff.gameVersionMismatch then
        parts[#parts + 1] = vi
            and sformat("Khác phiên bản game Day R (Chủ phòng %s vs Bạn %s)", tostring(diff.gameVersionMismatch.hostVersion), tostring(diff.gameVersionMismatch.clientVersion))
            or sformat("Different Day R game version (Host %s vs You %s)", tostring(diff.gameVersionMismatch.hostVersion), tostring(diff.gameVersionMismatch.clientVersion))
    end
    if type(diff.missing) == "table" and #diff.missing > 0 then
        local items = {}
        for i = 1, #diff.missing do
            items[i] = formatModLabel(diff.missing[i], diff.missing[i].hostVersion)
        end
        parts[#parts + 1] = (vi and "Máy bạn thiếu Mod: " or "Install/enable missing mod: ") .. tconcat(items, ", ")
    end
    if type(diff.extra) == "table" and #diff.extra > 0 then
        local items = {}
        for i = 1, #diff.extra do
            items[i] = formatModLabel(diff.extra[i], diff.extra[i].clientVersion)
        end
        parts[#parts + 1] = (vi and "Hãy tắt Mod thừa: " or "Disable extra mod: ") .. tconcat(items, ", ")
    end
    if type(diff.versionMismatch) == "table" and #diff.versionMismatch > 0 then
        local items = {}
        for i = 1, #diff.versionMismatch do
            local m = diff.versionMismatch[i]
            items[i] = vi
                and sformat("%s (Chủ phòng v%s vs Bạn v%s)", tostring(m.id), tostring(m.hostVersion), tostring(m.clientVersion))
                or sformat("%s (Host v%s vs You v%s)", tostring(m.id), tostring(m.hostVersion), tostring(m.clientVersion))
        end
        parts[#parts + 1] = (vi and "Khác phiên bản Mod: " or "Update mod version: ") .. tconcat(items, ", ")
    end
    if type(diff.hashMismatch) == "table" and #diff.hashMismatch > 0 then
        local items = {}
        for i = 1, #diff.hashMismatch do
            local m = diff.hashMismatch[i]
            items[i] = formatModLabel(m, m.version)
        end
        parts[#parts + 1] = (vi and "Tệp Mod bị chỉnh sửa hoặc khác bản cài (hãy cài lại cùng file zip): " or "Modified mod files detected (reinstall exact same mod zip): ")
            .. tconcat(items, ", ")
    end
    if diff.itemMismatch then
        parts[#parts + 1] = vi
            and sformat("Danh sách vật phẩm trong game không khớp (Chủ phòng %d món vs Bạn %d món)",
                tonumber(diff.itemMismatch.hostCount) or 0, tonumber(diff.itemMismatch.clientCount) or 0)
            or sformat("In-game item registry mismatch (Host %d items vs You %d items)",
                tonumber(diff.itemMismatch.hostCount) or 0, tonumber(diff.itemMismatch.clientCount) or 0)
    end

    local prefix = vi and "Không thể vào phòng (Khác bộ Mod): " or "Mod parity mismatch: "
    return prefix .. tconcat(parts, " | ")
end

function M.diffModManifests(hostEntries, clientEntries)
    local ok, diff = M.verifyModManifests(hostEntries, clientEntries)
    local missingOut, extraOut = {}, {}
    for i = 1, #diff.missing do
        missingOut[#missingOut + 1] = diff.missing[i].id .. "@" .. diff.missing[i].hostVersion
    end
    for i = 1, #diff.extra do
        extraOut[#extraOut + 1] = diff.extra[i].id .. "@" .. diff.extra[i].clientVersion
    end
    for i = 1, #diff.versionMismatch do
        local vm = diff.versionMismatch[i]
        missingOut[#missingOut + 1] = vm.id .. "@" .. vm.hostVersion
        extraOut[#extraOut + 1] = vm.id .. "@" .. vm.clientVersion
    end
    for i = 1, #diff.hashMismatch do
        local hm = diff.hashMismatch[i]
        missingOut[#missingOut + 1] = hm.id .. "@" .. hm.version .. "#" .. hm.hostHash
        extraOut[#extraOut + 1] = hm.id .. "@" .. hm.version .. "#" .. hm.clientHash
    end
    tsort(missingOut)
    tsort(extraOut)
    return ok, missingOut, extraOut, diff
end

function M.captureLocalSaveBundle(ModAPI, playerId, playerName, seq, skipFlush)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot then return nil, "DocumentsDirectory unavailable" end

    if not skipFlush and M.isInOfflineGame() then
        local mainTbl = _G.main
        if mainTbl.character and mainTbl.character.table then
            mainTbl.character.table.online = nil
        end
        if type(mainTbl.inventory) == "table" then
            if type(mainTbl.inventory.clearMatrix) == "function" then pcall(mainTbl.inventory.clearMatrix) end
            if type(mainTbl.inventory.clearMatrixDrop) == "function" then pcall(mainTbl.inventory.clearMatrixDrop) end
            if type(mainTbl.inventory.updateMatrix) == "function" then pcall(mainTbl.inventory.updateMatrix) end
            if type(mainTbl.inventory.updateMatrixDrop) == "function" then pcall(mainTbl.inventory.updateMatrixDrop) end
        end
        if type(mainTbl.game) == "table" and type(mainTbl.game.save) == "function" then
            pcall(mainTbl.game.save, mainTbl.game)
        end
        if type(mainTbl.profile) == "table" and type(mainTbl.profile.save) == "function" then
            pcall(mainTbl.profile.save, mainTbl.profile)
        end
    end

    local slot = M.getActiveSlot()
    local dataName = "data_" .. tostring(slot) .. ".txt"
    local profRaw = M.readFileRaw(docsRoot .. "/profile.txt") or ""
    local dataRaw = M.readFileRaw(docsRoot .. "/" .. dataName) or ""
    if dataRaw == "" and profRaw == "" then
        return nil, "No local save file found yet"
    end

    local moddataMap = {}
    local moddataBytes = 0
    if lfsLib then
        local okD, iter, dirObj = pcall(lfsLib.dir, docsRoot)
        if okD and iter then
            for entry in iter, dirObj do
                if type(entry) == "string"
                    and entry:match("^moddata_[A-Za-z0-9_%-]+%.json$")
                    and entry ~= "moddata_geiger_lan_coop.json"
                    and entry ~= "moddata___dayr_autotest_probe.json" then
                    local rawMd = M.readFileRaw(docsRoot .. "/" .. entry)
                    if type(rawMd) == "string" then
                        moddataMap[entry] = rawMd
                        moddataBytes = moddataBytes + #rawMd
                    end
                end
            end
        end
    end

    local telem = M.readLocalTelemetry(playerId, playerName)
    local totalBytes = #profRaw + #dataRaw + moddataBytes
    return {
        playerId = M.sanitizeId(playerId, "survivor"),
        playerName = tostring(playerName or playerId or "Survivor"),
        slot = slot,
        seq = floor(tonumber(seq) or 1),
        updatedAt = os.time(),
        level = telem.level,
        x = telem.x,
        y = telem.y,
        hp = telem.hp,
        transport = telem.transport,
        profileB64 = M.b64Encode(profRaw),
        dataB64 = M.b64Encode(dataRaw),
        profileBytes = #profRaw,
        dataBytes = #dataRaw,
        totalBytes = totalBytes,
        profileHash = M.wireHash(profRaw),
        dataHash = M.wireHash(dataRaw),
        moddata = moddataMap,
    }, nil
end

function M.saveBundleToHostVault(ModAPI, bundle, pinHash, allowOlderSeq)
    M._vaultProfilesCache = nil
    if type(bundle) ~= "table" then return false, "invalid bundle" end
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot then return false, "DocumentsDirectory unavailable" end

    local pid = M.sanitizeId(bundle.playerId, "")
    if pid == "" then return false, "invalid playerId" end

    local profRaw = M.b64Decode(bundle.profileB64 or "")
    local dataRaw = M.b64Decode(bundle.dataB64 or "")
    if M.wireHash(profRaw) ~= tostring(bundle.profileHash or "") then
        return false, "profile checksum mismatch"
    end
    if M.wireHash(dataRaw) ~= tostring(bundle.dataHash or "") then
        return false, "save slot checksum mismatch"
    end
    if #profRaw == 0 and #dataRaw == 0 then
        return false, "empty save payload rejected"
    end

    local pDir = docsRoot .. "/geiger_lan/host/players/" .. pid
    M.ensureDir(pDir)
    local metaPath = pDir .. "/meta.json"
    local existingMeta = nil
    local rawOldMeta = M.readFileRaw(metaPath)
    if rawOldMeta and jsonLib then
        local okM, dec = pcall(jsonLib.decode, rawOldMeta)
        if okM and type(dec) == "table" then existingMeta = dec end
    end

    if existingMeta and existingMeta.pinHash and pinHash and existingMeta.pinHash ~= "" and existingMeta.pinHash ~= pinHash then
        return false, "PIN mismatch for player profile '" .. pid .. "'"
    end
    local nextSeq = floor(tonumber(bundle.seq) or 1)
    if existingMeta and not allowOlderSeq then
        local prevSeq = tonumber(existingMeta.seq) or 0
        if nextSeq < prevSeq then
            nextSeq = prevSeq + 1
        end
    end

    local okP, errP = M.writeFileAtomic(pDir .. "/profile.dat", profRaw)
    if not okP then return false, errP end
    local okD, errD = M.writeFileAtomic(pDir .. "/data_slot.dat", dataRaw)
    if not okD then return false, errD end

    local mdText = jsonLib and jsonLib.encode(type(bundle.moddata) == "table" and bundle.moddata or {}) or "{}"
    local okMd, errMd = M.writeFileAtomic(pDir .. "/moddata_bundle.json", mdText)
    if not okMd then return false, errMd end

    local meta = {
        playerId = pid,
        playerName = tostring(bundle.playerName or (existingMeta and existingMeta.playerName) or pid),
        pinHash = tostring(pinHash or (existingMeta and existingMeta.pinHash) or ""),
        seq = nextSeq,
        slot = clamp(floor(tonumber(bundle.slot) or 1), 1, 3),
        updatedAt = tonumber(bundle.updatedAt) or os.time(),
        level = tonumber(bundle.level) or 1,
        x = tonumber(bundle.x) or 0,
        y = tonumber(bundle.y) or 0,
        hp = tonumber(bundle.hp) or 100,
        transport = tostring(bundle.transport or "On Foot"),
        profileBytes = #profRaw,
        dataBytes = #dataRaw,
        totalBytes = #profRaw + #dataRaw + #mdText,
        profileHash = M.wireHash(profRaw),
        dataHash = M.wireHash(dataRaw),
    }
    local okMeta, errMeta = M.writeFileAtomic(metaPath, jsonLib.encode(meta))
    if not okMeta then return false, errMeta end
    return true, meta
end

function M.loadBundleFromHostVault(ModAPI, playerId)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot then return nil, "DocumentsDirectory unavailable" end
    local pid = M.sanitizeId(playerId, "")
    if pid == "" then return nil, "invalid playerId" end
    local pDir = docsRoot .. "/geiger_lan/host/players/" .. pid
    local rawMeta = M.readFileRaw(pDir .. "/meta.json")
    if not rawMeta or not jsonLib then
        return nil, "no saved profile for " .. pid
    end
    local okM, meta = pcall(jsonLib.decode, rawMeta)
    if not okM or type(meta) ~= "table" then
        return nil, "corrupt vault meta.json"
    end
    local profRaw = M.readFileRaw(pDir .. "/profile.dat") or ""
    local dataRaw = M.readFileRaw(pDir .. "/data_slot.dat") or ""
    if M.wireHash(profRaw) ~= tostring(meta.profileHash or "") or M.wireHash(dataRaw) ~= tostring(meta.dataHash or "") then
        return nil, "vault integrity hash mismatch"
    end
    local mdMap = {}
    local rawMd = M.readFileRaw(pDir .. "/moddata_bundle.json")
    if rawMd then
        local okMd, decMd = pcall(jsonLib.decode, rawMd)
        if okMd and type(decMd) == "table" then mdMap = decMd end
    end
    return {
        playerId = pid,
        playerName = meta.playerName or pid,
        slot = meta.slot or 1,
        seq = meta.seq or 1,
        updatedAt = meta.updatedAt or 0,
        level = meta.level or 1,
        x = meta.x or 0,
        y = meta.y or 0,
        hp = meta.hp or 100,
        transport = meta.transport or "On Foot",
        profileB64 = M.b64Encode(profRaw),
        dataB64 = M.b64Encode(dataRaw),
        profileBytes = #profRaw,
        dataBytes = #dataRaw,
        totalBytes = meta.totalBytes or (#profRaw + #dataRaw),
        profileHash = meta.profileHash,
        dataHash = meta.dataHash,
        moddata = mdMap,
    }, meta
end

function M.listHostVaultProfiles(ModAPI)
    local out = {}
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot or not lfsLib or not jsonLib then return out end
    local baseDir = docsRoot .. "/geiger_lan/host/players"
    local okD, iter, dirObj = pcall(lfsLib.dir, baseDir)
    if not okD or not iter then return out end
    for entry in iter, dirObj do
        if entry ~= "." and entry ~= ".." then
            local rawM = M.readFileRaw(baseDir .. "/" .. entry .. "/meta.json")
            if rawM then
                local okJ, meta = pcall(jsonLib.decode, rawM)
                if okJ and type(meta) == "table" and type(meta.playerId) == "string" then
                    out[#out + 1] = meta
                end
            end
        end
    end
    tsort(out, function(a, b)
        return (tonumber(a.updatedAt) or 0) > (tonumber(b.updatedAt) or 0)
    end)
    return out
end

-- Roster rebuilds run every 0.25s while anyone moves; rescanning the vault
-- folder each time hitches the frame on Android. saveBundleToHostVault clears
-- the cache, the TTL covers anything else touching the folder.
function M.listHostVaultProfilesCached(ModAPI, ttlSec)
    local now = nowClock()
    local cache = M._vaultProfilesCache
    if cache and (now - cache.at) < (tonumber(ttlSec) or 10.0) then
        return cache.list
    end
    local list = M.listHostVaultProfiles(ModAPI)
    M._vaultProfilesCache = { at = now, list = list }
    return list
end

function M.backupClientSoloSaveOnce(ModAPI, forceBackup)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot or not jsonLib then return false, "no docs root" end
    local bDir = docsRoot .. "/geiger_lan/client_solo_backup"
    if not forceBackup and M.readFileRaw(bDir .. "/meta.json") then
        return true, "already backed up"
    end
    local bundle, errB = M.captureLocalSaveBundle(ModAPI, "solo_local", "Solo Backup", 1, false)
    if not bundle then
        return false, errB
    end
    M.ensureDir(bDir)
    M.writeFileAtomic(bDir .. "/profile.dat", M.b64Decode(bundle.profileB64))
    M.writeFileAtomic(bDir .. "/data_slot.dat", M.b64Decode(bundle.dataB64))
    M.writeFileAtomic(bDir .. "/moddata_bundle.json", jsonLib.encode(bundle.moddata or {}))
    M.writeFileAtomic(bDir .. "/meta.json", jsonLib.encode({
        slot = bundle.slot,
        updatedAt = os.time(),
        profileHash = bundle.profileHash,
        dataHash = bundle.dataHash,
        totalBytes = bundle.totalBytes,
        level = bundle.level,
        x = bundle.x,
        y = bundle.y,
    }))
    return true, nil
end

function M.hasClientSoloBackup(ModAPI)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot then return false end
    return M.readFileRaw(docsRoot .. "/geiger_lan/client_solo_backup/meta.json") ~= nil
end

function M.applySaveBundleToLocal(ModAPI, state, bundle, skipSoloBackup)
    if type(bundle) ~= "table" then return false, "missing bundle" end
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot then return false, "DocumentsDirectory unavailable" end

    local profRaw = M.b64Decode(bundle.profileB64 or "")
    local dataRaw = M.b64Decode(bundle.dataB64 or "")
    if M.wireHash(profRaw) ~= tostring(bundle.profileHash or "")
        or M.wireHash(dataRaw) ~= tostring(bundle.dataHash or "") then
        return false, "incoming save bundle checksum failed"
    end

    if not skipSoloBackup then
        M.backupClientSoloSaveOnce(ModAPI, false)
    end

    local slot = M.getActiveSlot()
    local dataName = "data_" .. tostring(slot) .. ".txt"
    local dataBakName = "data_" .. tostring(slot) .. "_backup.txt"

    state.suppressAutoPush = true
    if #profRaw > 0 then
        local ok1, e1 = M.writeFileAtomic(docsRoot .. "/profile.txt", profRaw)
        if not ok1 then state.suppressAutoPush = false; return false, e1 end
        M.writeFileAtomic(docsRoot .. "/profile_backup.txt", profRaw)
    end
    if #dataRaw > 0 then
        local ok2, e2 = M.writeFileAtomic(docsRoot .. "/" .. dataName, dataRaw)
        if not ok2 then state.suppressAutoPush = false; return false, e2 end
        M.writeFileAtomic(docsRoot .. "/" .. dataBakName, dataRaw)
    end
    local incomingModdata = type(bundle.moddata) == "table" and bundle.moddata or {}
    if lfsLib then
        local okD, iter, dirObj = pcall(lfsLib.dir, docsRoot)
        if okD and iter then
            for entry in iter, dirObj do
                if type(entry) == "string"
                    and entry:match("^moddata_[A-Za-z0-9_%-]+%.json$")
                    and entry ~= "moddata_geiger_lan_coop.json"
                    and not entry:match("^moddata___dayr_")
                    and incomingModdata[entry] == nil then
                    pcall(os.remove, docsRoot .. "/" .. entry)
                end
            end
        end
    end
    for fname, rawText in pairs(incomingModdata) do
        if type(fname) == "string" and fname:match("^moddata_[A-Za-z0-9_%-]+%.json$")
            and fname ~= "moddata_geiger_lan_coop.json"
            and not fname:match("^moddata___dayr_")
            and type(rawText) == "string" then
            M.writeFileAtomic(docsRoot .. "/" .. fname, rawText)
        end
    end

    local mainTbl = _G.main
    if type(mainTbl) == "table" then
        if type(mainTbl.profile) == "table" and type(mainTbl.profile.loadProfileFile) == "function" then
            pcall(mainTbl.profile.loadProfileFile, mainTbl.profile)
        end
        if ModAPI and type(ModAPI._reloadAllSaveData) == "function" then
            pcall(ModAPI._reloadAllSaveData)
        end
        if #dataRaw > 0 and type(mainTbl.game) == "table" then
            if M.isInOfflineGame() and (type(mainTbl.game.load) == "function" or type(mainTbl.game.loadPlayerFile) == "function") then
                if type(mainTbl.game.load) == "function" then
                    pcall(mainTbl.game.load, mainTbl.game)
                elseif type(mainTbl.game.loadPlayerFile) == "function" then
                    local okL, loadedTbl = pcall(mainTbl.game.loadPlayerFile, mainTbl.game, slot)
                    if okL and type(loadedTbl) == "table" and mainTbl.character then
                        mainTbl.character.table = loadedTbl
                    end
                    if type(mainTbl.game.updateAfterLoad) == "function" then
                        pcall(mainTbl.game.updateAfterLoad, mainTbl.game)
                    end
                end
                if mainTbl.character and mainTbl.character.table then
                    mainTbl.character.table.online = nil
                end
                if type(mainTbl.inventory) == "table" then
                    if type(mainTbl.inventory.clearMatrix) == "function" then pcall(mainTbl.inventory.clearMatrix) end
                    if type(mainTbl.inventory.clearMatrixDrop) == "function" then pcall(mainTbl.inventory.clearMatrixDrop) end
                    if type(mainTbl.inventory.updateMatrix) == "function" then pcall(mainTbl.inventory.updateMatrix) end
                    if type(mainTbl.inventory.updateMatrixDrop) == "function" then pcall(mainTbl.inventory.updateMatrixDrop) end
                end
                if type(mainTbl.character) == "table" then
                    if type(mainTbl.character.whereIAm) == "function" then pcall(mainTbl.character.whereIAm, mainTbl.character) end
                    if type(mainTbl.character.updateEffectAll) == "function" then pcall(mainTbl.character.updateEffectAll, mainTbl.character) end
                    if type(mainTbl.character.updateWorkload) == "function" then pcall(mainTbl.character.updateWorkload, mainTbl.character) end
                    if type(mainTbl.character.updateSpeed) == "function" then pcall(mainTbl.character.updateSpeed, mainTbl.character) end
                end
                if type(mainTbl.equipment) == "table" and type(mainTbl.equipment.verifyAll) == "function" then
                    pcall(mainTbl.equipment.verifyAll, mainTbl.equipment)
                end
                if type(mainTbl.perk) == "table" and type(mainTbl.perk.verifyAll) == "function" then
                    pcall(mainTbl.perk.verifyAll, mainTbl.perk)
                end
                if type(mainTbl.quest) == "table" and type(mainTbl.quest.verifyQuestAll) == "function" then
                    pcall(mainTbl.quest.verifyQuestAll, mainTbl.quest)
                end
                local pos = mainTbl.character and mainTbl.character.table and mainTbl.character.table.position
                if type(pos) == "table" and isFinite(pos.x) and isFinite(pos.y)
                    and type(mainTbl.map) == "table" and type(mainTbl.map.move) == "function" then
                    pcall(mainTbl.map.move, mainTbl.map, { x = pos.x, y = pos.y })
                    if type(mainTbl.map.update) == "function" then
                        pcall(mainTbl.map.update, mainTbl.map)
                    end
                end
                M.refreshLiveGameUi(false)
            elseif type(mainTbl.game.start) == "function"
                and type(mainTbl.loading) == "table"
                and type(mainTbl.loading.checkFinish) == "function"
                and mainTbl.loading:checkFinish() then
                pcall(mainTbl.interface.close, mainTbl.interface, "main_menu")
                pcall(mainTbl.interface.close, mainTbl.interface, "game_new_first")
                pcall(mainTbl.game.start, mainTbl.game, { isNew = false })
            end
        end
    end
    state.suppressAutoPush = false
    if state and type(state.syncOfflineCharacterName) == "function" and state.mode == "idle" then
        pcall(state.syncOfflineCharacterName, true)
    end
    return true, nil
end

function M.restoreClientSoloBackup(ModAPI, state)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot or not jsonLib then return false, "DocumentsDirectory unavailable" end
    local bDir = docsRoot .. "/geiger_lan/client_solo_backup"
    local rawM = M.readFileRaw(bDir .. "/meta.json")
    if not rawM then return false, "No solo save backup found" end
    local okJ, meta = pcall(jsonLib.decode, rawM)
    if not okJ or type(meta) ~= "table" then return false, "Corrupt solo backup metadata" end
    local profRaw = M.readFileRaw(bDir .. "/profile.dat") or ""
    local dataRaw = M.readFileRaw(bDir .. "/data_slot.dat") or ""
    local mdMap = {}
    local rawMd = M.readFileRaw(bDir .. "/moddata_bundle.json")
    if rawMd then
        local okMd, dec = pcall(jsonLib.decode, rawMd)
        if okMd and type(dec) == "table" then mdMap = dec end
    end
    return M.applySaveBundleToLocal(ModAPI, state, {
        profileB64 = M.b64Encode(profRaw),
        dataB64 = M.b64Encode(dataRaw),
        profileHash = meta.profileHash or M.wireHash(profRaw),
        dataHash = meta.dataHash or M.wireHash(dataRaw),
        moddata = mdMap,
    }, true)
end

-- ============================================================================
-- 4b. Dedicated Online/Co-op Save Isolation (Offline Parking + Host Co-op Save)
-- ============================================================================
function M.countCurrentInventoryStacks()
    if not M.isInOfflineGame() then return 0 end
    local mainTbl = _G.main
    local invTbl = mainTbl and mainTbl.character and mainTbl.character.table and mainTbl.character.table.inventory
    if type(invTbl) ~= "table" then return 0 end
    local seen = {}
    local n = 0
    for k, entry in pairs(invTbl) do
        local id = (type(entry) == "table" and (entry[1] or entry.id)) or (type(k) == "string" and k) or nil
        if type(id) == "string" and id ~= "" and not seen[id] then
            seen[id] = true
            if M.getInventoryCount(id) > 0 then
                n = n + 1
            end
        end
    end
    return n
end

function M.saveBundleToDir(dirPath, bundle, extraMeta)
    if type(dirPath) ~= "string" or dirPath == "" or type(bundle) ~= "table" or not jsonLib then
        return false, "invalid args"
    end
    local profRaw = M.b64Decode(bundle.profileB64 or "")
    local dataRaw = M.b64Decode(bundle.dataB64 or "")
    if M.wireHash(profRaw) ~= tostring(bundle.profileHash or "")
        or M.wireHash(dataRaw) ~= tostring(bundle.dataHash or "") then
        return false, "bundle checksum mismatch"
    end
    if #profRaw == 0 and #dataRaw == 0 then
        return false, "empty bundle"
    end
    M.ensureDir(dirPath)
    local ok1, e1 = M.writeFileAtomic(dirPath .. "/profile.dat", profRaw)
    if not ok1 then return false, e1 end
    local ok2, e2 = M.writeFileAtomic(dirPath .. "/data_slot.dat", dataRaw)
    if not ok2 then return false, e2 end
    local mdText = jsonLib.encode(type(bundle.moddata) == "table" and bundle.moddata or {})
    local ok3, e3 = M.writeFileAtomic(dirPath .. "/moddata_bundle.json", mdText)
    if not ok3 then return false, e3 end

    local meta = {
        playerId = tostring(bundle.playerId or "survivor"),
        playerName = tostring(bundle.playerName or "Survivor"),
        slot = clamp(floor(tonumber(bundle.slot) or 1), 1, 3),
        seq = floor(tonumber(bundle.seq) or 1),
        updatedAt = tonumber(bundle.updatedAt) or os.time(),
        level = max(1, floor(tonumber(bundle.level) or 1)),
        x = tonumber(bundle.x) or 0,
        y = tonumber(bundle.y) or 0,
        hp = tonumber(bundle.hp) or 100,
        transport = tostring(bundle.transport or "On Foot"),
        itemStacks = max(0, floor(tonumber(bundle.itemStacks) or 0)),
        profileBytes = #profRaw,
        dataBytes = #dataRaw,
        totalBytes = #profRaw + #dataRaw + #mdText,
        profileHash = M.wireHash(profRaw),
        dataHash = M.wireHash(dataRaw),
    }
    if type(extraMeta) == "table" then
        for k, v in pairs(extraMeta) do
            meta[k] = v
        end
    end
    local okM, eM = M.writeFileAtomic(dirPath .. "/meta.json", jsonLib.encode(meta))
    if not okM then return false, eM end
    return true, meta
end

function M.loadBundleFromDir(dirPath)
    if type(dirPath) ~= "string" or dirPath == "" or not jsonLib then
        return nil, "invalid dir"
    end
    local rawMeta = M.readFileRaw(dirPath .. "/meta.json")
    if not rawMeta then return nil, "not found" end
    local okM, meta = pcall(jsonLib.decode, rawMeta)
    if not okM or type(meta) ~= "table" then return nil, "corrupt meta.json" end
    local profRaw = M.readFileRaw(dirPath .. "/profile.dat") or ""
    local dataRaw = M.readFileRaw(dirPath .. "/data_slot.dat") or ""
    if M.wireHash(profRaw) ~= tostring(meta.profileHash or "")
        or M.wireHash(dataRaw) ~= tostring(meta.dataHash or "") then
        return nil, "checksum mismatch"
    end
    local mdMap = {}
    local rawMd = M.readFileRaw(dirPath .. "/moddata_bundle.json")
    if rawMd then
        local okMd, decMd = pcall(jsonLib.decode, rawMd)
        if okMd and type(decMd) == "table" then mdMap = decMd end
    end
    return {
        playerId = tostring(meta.playerId or "survivor"),
        playerName = tostring(meta.playerName or "Survivor"),
        slot = tonumber(meta.slot) or 1,
        seq = tonumber(meta.seq) or 1,
        updatedAt = tonumber(meta.updatedAt) or 0,
        level = tonumber(meta.level) or 1,
        x = tonumber(meta.x) or 0,
        y = tonumber(meta.y) or 0,
        hp = tonumber(meta.hp) or 100,
        transport = tostring(meta.transport or "On Foot"),
        itemStacks = tonumber(meta.itemStacks) or 0,
        profileB64 = M.b64Encode(profRaw),
        dataB64 = M.b64Encode(dataRaw),
        profileBytes = #profRaw,
        dataBytes = #dataRaw,
        totalBytes = tonumber(meta.totalBytes) or (#profRaw + #dataRaw),
        profileHash = meta.profileHash,
        dataHash = meta.dataHash,
        moddata = mdMap,
    }, meta
end

function M.getOfflineParkedMeta(ModAPI)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot or not jsonLib then return nil end
    local raw = M.readFileRaw(docsRoot .. "/geiger_lan/offline_parked/meta.json")
    if not raw then return nil end
    local ok, meta = pcall(jsonLib.decode, raw)
    if ok and type(meta) == "table" then return meta end
    return nil
end

function M.hasActiveOfflineParked(ModAPI)
    local meta = M.getOfflineParkedMeta(ModAPI)
    if type(meta) == "table" and meta.active == true then
        return true, meta
    end
    return false, nil
end

function M.getCurrentOrParkedOfflineSummary(ModAPI)
    local isParked, meta = M.hasActiveOfflineParked(ModAPI)
    if isParked and type(meta) == "table" then
        return {
            level = max(1, floor(tonumber(meta.level) or 1)),
            hp = floor(tonumber(meta.hp) or 100),
            transport = tostring(meta.transport or "On Foot"),
            itemStacks = max(0, floor(tonumber(meta.itemStacks) or 0)),
            totalBytes = max(0, floor(tonumber(meta.totalBytes) or 0)),
            isParked = true,
        }
    end
    local telem = M.readLocalTelemetry("offline_solo", "Offline")
    return {
        level = max(1, floor(tonumber(telem.level) or 1)),
        hp = floor(tonumber(telem.hp) or 100),
        transport = tostring(telem.transport or "On Foot"),
        itemStacks = M.countCurrentInventoryStacks(),
        totalBytes = 0,
        isParked = false,
    }
end

function M.parkOfflineSave(ModAPI, role)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot or not jsonLib then return false, "DocumentsDirectory unavailable" end
    local pDir = docsRoot .. "/geiger_lan/offline_parked"
    local hasActive, existingMeta = M.hasActiveOfflineParked(ModAPI)
    if hasActive and type(existingMeta) == "table" then
        -- Already parked (e.g. crash recovery or switching rooms); never overwrite the real Offline save!
        if role and existingMeta.role ~= role then
            existingMeta.role = tostring(role)
            M.writeFileAtomic(pDir .. "/meta.json", jsonLib.encode(existingMeta))
        end
        return true, existingMeta
    end

    local bundle, errB = M.captureLocalSaveBundle(ModAPI, "offline_solo", "Offline Save", 1, false)
    if not bundle then
        return false, errB
    end
    bundle.itemStacks = M.countCurrentInventoryStacks()
    local okS, metaOrErr = M.saveBundleToDir(pDir, bundle, {
        active = true,
        role = tostring(role or "host"),
        parkedAt = os.time(),
    })
    if not okS then return false, metaOrErr end

    -- Keep legacy client_solo_backup mirrored as an extra safety copy
    pcall(M.saveBundleToDir, docsRoot .. "/geiger_lan/client_solo_backup", bundle, {
        updatedAt = os.time(),
    })
    return true, metaOrErr
end

function M.loadOfflineParkedBundle(ModAPI)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot then return nil, "DocumentsDirectory unavailable" end
    local b, m = M.loadBundleFromDir(docsRoot .. "/geiger_lan/offline_parked")
    if b then return b, m end
    return M.loadBundleFromDir(docsRoot .. "/geiger_lan/client_solo_backup")
end

function M.restoreOfflineParkedSave(ModAPI, state)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot or not jsonLib then return false, "DocumentsDirectory unavailable" end
    local pDir = docsRoot .. "/geiger_lan/offline_parked"
    local bundle, metaOrErr = M.loadBundleFromDir(pDir)
    if not bundle then
        local okLegacy, errLegacy = M.restoreClientSoloBackup(ModAPI, state)
        return okLegacy, errLegacy
    end
    local okA, errA = M.applySaveBundleToLocal(ModAPI, state, bundle, true)
    if not okA then
        return false, errA
    end
    if type(metaOrErr) == "table" then
        metaOrErr.active = false
        metaOrErr.restoredAt = os.time()
        M.writeFileAtomic(pDir .. "/meta.json", jsonLib.encode(metaOrErr))
    end
    return true, metaOrErr
end

function M.hasCoopHostSave(ModAPI)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot or not jsonLib then return false, nil end
    local b, meta = M.loadBundleFromDir(docsRoot .. "/geiger_lan/coop_host_save")
    if b and type(meta) == "table" then
        return true, meta
    end
    return false, nil
end

function M.saveCoopHostBundle(ModAPI, bundle)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot or type(bundle) ~= "table" then return false, "invalid args" end
    if bundle.itemStacks == nil then
        bundle.itemStacks = M.countCurrentInventoryStacks()
    end
    return M.saveBundleToDir(docsRoot .. "/geiger_lan/coop_host_save", bundle, {
        isCoopHostSave = true,
    })
end

function M.loadCoopHostBundle(ModAPI)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot then return nil, "DocumentsDirectory unavailable" end
    return M.loadBundleFromDir(docsRoot .. "/geiger_lan/coop_host_save")
end

function M.startFreshCoopCharacter(ModAPI, state, hardId)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    local mainTbl = _G.main
    if type(mainTbl) ~= "table" then
        return nil, "Game engine unavailable"
    end
    local diff = (type(hardId) == "string" and hardId ~= "") and hardId or "normal"
    if state then state.suppressAutoPush = true end

    -- Clear per-mod save files so Offline mod progress does not bleed into a fresh Online character
    if docsRoot and lfsLib then
        local okD, iter, dirObj = pcall(lfsLib.dir, docsRoot)
        if okD and iter then
            for entry in iter, dirObj do
                if type(entry) == "string"
                    and entry:match("^moddata_[A-Za-z0-9_%-]+%.json$")
                    and entry ~= "moddata_geiger_lan_coop.json"
                    and not entry:match("^moddata___dayr_") then
                    pcall(os.remove, docsRoot .. "/" .. entry)
                end
            end
        end
    end
    if ModAPI and type(ModAPI._reloadAllSaveData) == "function" then
        pcall(ModAPI._reloadAllSaveData)
    end

    if M.isInOfflineGame() and type(mainTbl.character) == "table" and type(mainTbl.character.new) == "function" then
        pcall(mainTbl.character.new, mainTbl.character, {
            isNew = true,
            hardId = diff,
            isFirst = false,
        })
        if type(mainTbl.game) == "table" and type(mainTbl.game.choiceHard) == "function" then
            pcall(mainTbl.game.choiceHard, mainTbl.game, diff)
        end
        if mainTbl.character and mainTbl.character.table then
            mainTbl.character.table.online = nil
            if state and type(state.playerName) == "string" and not M.isGenericAutoName(state.playerName) then
                mainTbl.character.table.geigerPlayerName = state.playerName
            end
        end
        if type(mainTbl.inventory) == "table" then
            if type(mainTbl.inventory.clearMatrix) == "function" then pcall(mainTbl.inventory.clearMatrix) end
            if type(mainTbl.inventory.clearMatrixDrop) == "function" then pcall(mainTbl.inventory.clearMatrixDrop) end
            if type(mainTbl.inventory.updateMatrix) == "function" then pcall(mainTbl.inventory.updateMatrix) end
            if type(mainTbl.inventory.updateMatrixDrop) == "function" then pcall(mainTbl.inventory.updateMatrixDrop) end
        end
        if type(mainTbl.game) == "table" and type(mainTbl.game.save) == "function" then
            pcall(mainTbl.game.save, mainTbl.game)
        end
        if type(mainTbl.profile) == "table" and type(mainTbl.profile.save) == "function" then
            pcall(mainTbl.profile.save, mainTbl.profile)
        end
        if type(mainTbl.game) == "table" and type(mainTbl.game.updateAfterLoad) == "function" then
            pcall(mainTbl.game.updateAfterLoad, mainTbl.game)
        end
        local pos = mainTbl.character and mainTbl.character.table and mainTbl.character.table.position
        if type(pos) == "table" and isFinite(pos.x) and isFinite(pos.y)
            and type(mainTbl.map) == "table" and type(mainTbl.map.move) == "function" then
            pcall(mainTbl.map.move, mainTbl.map, { x = pos.x, y = pos.y })
            if type(mainTbl.map.update) == "function" then
                pcall(mainTbl.map.update, mainTbl.map)
            end
        end
        M.refreshLiveGameUi(false)
    elseif type(mainTbl.game) == "table" and type(mainTbl.game.start) == "function"
        and type(mainTbl.loading) == "table" and type(mainTbl.loading.checkFinish) == "function"
        and mainTbl.loading:checkFinish() then
        if type(mainTbl.interface) == "table" and type(mainTbl.interface.close) == "function" then
            pcall(mainTbl.interface.close, mainTbl.interface, "main_menu")
            pcall(mainTbl.interface.close, mainTbl.interface, "game_new_first")
        end
        pcall(mainTbl.game.start, mainTbl.game, {
            isNew = true,
            hardId = diff,
            isFirst = false,
        })
        if mainTbl.character and mainTbl.character.table then
            mainTbl.character.table.online = nil
            if state and type(state.playerName) == "string" and not M.isGenericAutoName(state.playerName) then
                mainTbl.character.table.geigerPlayerName = state.playerName
            end
        end
        if type(mainTbl.game.save) == "function" then
            pcall(mainTbl.game.save, mainTbl.game)
        end
    end

    if state then state.suppressAutoPush = false end
    local pid = (state and state.playerId) or "survivor"
    local pname = (state and state.playerName) or "Survivor"
    local seq = (state and state.saveSeq) or 1
    local freshBundle, errCap = M.captureLocalSaveBundle(ModAPI, pid, pname, seq, true)
    if freshBundle then
        freshBundle.itemStacks = M.countCurrentInventoryStacks()
    end
    return freshBundle, errCap
end

-- ============================================================================
-- 5. Host Escrow Parcel Store & Cursor-Optimized Non-Blocking TCP Transport
-- ============================================================================
function M.loadHostParcels(ModAPI)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot or not jsonLib then return {} end
    local raw = M.readFileRaw(docsRoot .. "/geiger_lan/host/parcels.json")
    if not raw then return {} end
    local okJ, list = pcall(jsonLib.decode, raw)
    if okJ and type(list) == "table" then return list end
    return {}
end

function M.saveHostParcels(ModAPI, list)
    local docsRoot = M.resolveDocsRoot(ModAPI)
    if not docsRoot or not jsonLib then return false end
    return M.writeFileAtomic(docsRoot .. "/geiger_lan/host/parcels.json", jsonLib.encode(list or {}))
end

local function createStreamPeer(sock, ip, port, isConnecting)
    pcall(function() sock:settimeout(0) end)
    pcall(function() sock:setoption("tcp-nodelay", true) end)
    pcall(function() sock:setoption("keepalive", true) end)
    local now = nowClock()
    return {
        sock = sock,
        ip = tostring(ip or "unknown"),
        port = tonumber(port) or 0,
        connecting = (isConnecting == true),
        createdAt = now,
        rxBuf = "",
        rxPos = 1,
        txQueue = {},
        txOffset = 1,
        authed = false,
        modMatch = false,
        playerId = nil,
        playerName = nil,
        pinHash = nil,
        lastSeen = now,
        telemetry = nil,
        closed = false,
    }
end

local function isTransientSocketErr(err, peer)
    if err == "timeout" or err == "wantread" or err == "wantwrite" then
        return true
    end
    if type(err) == "string" then
        local low = slower(err)
        if sfind(low, "already in progress", 1, true) or sfind(low, "would block", 1, true) then
            return true
        end
        if sfind(low, "not connected", 1, true) and peer and (nowClock() - (peer.createdAt or 0)) < 3.0 then
            return true
        end
    end
    return false
end

local function checkPeerConnectReady(peer)
    if not peer or peer.closed or not peer.sock then return false end
    if not peer.connecting then return true end
    if socketLib and type(socketLib.select) == "function" then
        local _, wr = socketLib.select(nil, { peer.sock }, 0)
        if wr and #wr > 0 then
            local ok2, err2 = peer.sock:connect(peer.ip, peer.port)
            local low2 = slower(tostring(err2 or ""))
            if ok2 or sfind(low2, "already connected", 1, true) then
                pcall(function() peer.sock:settimeout(0) end)
                pcall(function() peer.sock:setoption("tcp-nodelay", true) end)
                pcall(function() peer.sock:setoption("keepalive", true) end)
                peer.connecting = false
                peer.lastSeen = nowClock()
                return true
            elseif not isTransientSocketErr(err2, peer) then
                peer.closed = true
                pcall(function() peer.sock:close() end)
                return false
            end
        end
        if (nowClock() - (peer.createdAt or 0)) > 4.5 then
            peer.closed = true
            pcall(function() peer.sock:close() end)
        end
        return false
    end
    pcall(function() peer.sock:connect(peer.ip, peer.port) end)
    pcall(function() peer.sock:settimeout(0) end)
    peer.connecting = false
    return true
end

local function createRelayPeer(relayPeerId, onUrgentEnqueue)
    local now = nowClock()
    return {
        isRelay = true,
        relayPeerId = tostring(relayPeerId or "relay"),
        relayInbox = {},
        relayOutbox = {},
        onRelayEnqueue = onUrgentEnqueue,
        sock = nil,
        ip = "relay:" .. tostring(relayPeerId or "peer"),
        port = 443,
        connecting = false,
        createdAt = now,
        authed = false,
        modMatch = false,
        playerId = nil,
        playerName = nil,
        pinHash = nil,
        lastSeen = now,
        telemetry = nil,
        closed = false,
    }
end

local function enqueuePeerPacket(peer, pkt)
    if not peer or peer.closed then return false end
    if peer.isRelay then
        local pt = type(pkt) == "table" and pkt.t or nil
        local box = peer.relayOutbox
        -- roster/telem are full snapshots: keep only the newest one queued so a
        -- 0.8s relay batch never carries stale copies or crowds out chat/saves.
        local isSnapshot = (pt == "roster" or pt == "telem")
        local replaced = false
        if isSnapshot then
            for k = #box, 1, -1 do
                if type(box[k]) == "table" and box[k].t == pt then
                    box[k] = pkt
                    replaced = true
                    break
                end
            end
        end
        if not replaced and #box < 96 then
            box[#box + 1] = pkt
        end
        -- Snapshots ride the normal poll cadence; flagging them urgent made the
        -- host poll the relay back-to-back whenever anyone moved.
        if not isSnapshot and pt ~= "ping" and pt ~= "pong" and type(peer.onRelayEnqueue) == "function" then
            peer.onRelayEnqueue()
        end
        return true
    end
    local framed = M.packFrame(pkt)
    if not framed then return false end
    peer.txQueue[#peer.txQueue + 1] = framed
    return true
end

local function flushPeerWrites(peer)
    if not peer or peer.closed then return false end
    if peer.isRelay then
        return true
    end
    if not peer.sock then return false end
    if not checkPeerConnectReady(peer) then return true end
    local q = peer.txQueue
    while #q > 0 do
        local head = q[1]
        local sent, err, lastSent = peer.sock:send(head, peer.txOffset)
        if sent then
            tremove(q, 1)
            peer.txOffset = 1
        else
            if type(lastSent) == "number" and lastSent >= peer.txOffset then
                peer.txOffset = lastSent + 1
                if peer.txOffset > #head then
                    tremove(q, 1)
                    peer.txOffset = 1
                end
            end
            if isTransientSocketErr(err, peer) then
                return true
            end
            peer.closed = true
            pcall(function() peer.sock:close() end)
            return false
        end
    end
    if peer.closeAfterFlush and #q == 0 then
        peer.closed = true
    end
    return true
end

-- Cursor-indexed frame reader: avoids O(N) string slicing on every incoming packet
local function drainPeerFrames(peer, maxFrames)
    if not peer or peer.closed then return nil end
    maxFrames = maxFrames or 32
    if peer.isRelay then
        local out = {}
        local q = peer.relayInbox
        while #q > 0 and #out < maxFrames do
            out[#out + 1] = tremove(q, 1)
        end
        if #out > 0 then
            peer.lastSeen = nowClock()
        end
        return out
    end
    if not peer.sock then return nil end
    if not checkPeerConnectReady(peer) then return {} end
    local chunks = nil
    for _ = 1, 8 do
        local chunk, err, partial = peer.sock:receive(32768)
        local got = chunk or partial
        if type(got) == "string" and #got > 0 then
            if not chunks then chunks = {} end
            chunks[#chunks + 1] = got
            peer.lastSeen = nowClock()
        end
        if not chunk then
            if not isTransientSocketErr(err, peer) then
                peer.closed = true
                pcall(function() peer.sock:close() end)
            end
            break
        end
    end

    if chunks then
        local unread = (peer.rxPos <= #peer.rxBuf) and ssub(peer.rxBuf, peer.rxPos) or ""
        if unread ~= "" then
            peer.rxBuf = unread .. tconcat(chunks)
        else
            peer.rxBuf = tconcat(chunks)
        end
        peer.rxPos = 1
        if #peer.rxBuf > (M.MAX_FRAME_BYTES + 65536) then
            peer.closed = true
            pcall(function() peer.sock:close() end)
            return nil
        end
    end

    local frames = {}
    local buf = peer.rxBuf
    local bufLen = #buf
    local pos = peer.rxPos

    while #frames < maxFrames and (bufLen - pos + 1) >= 4 do
        local bodyLen = M.unpackUint32BE(buf, pos)
        if not bodyLen or bodyLen <= 0 or bodyLen > M.MAX_FRAME_BYTES then
            peer.closed = true
            pcall(function() peer.sock:close() end)
            break
        end
        if (bufLen - pos + 1) < (4 + bodyLen) then
            break
        end
        local rawJson = ssub(buf, pos + 4, pos + 3 + bodyLen)
        pos = pos + 4 + bodyLen
        if jsonLib then
            local okD, obj = pcall(jsonLib.decode, rawJson)
            if okD and type(obj) == "table" and type(obj.t) == "string" then
                frames[#frames + 1] = obj
            end
        end
    end

    if pos > bufLen then
        peer.rxBuf = ""
        peer.rxPos = 1
    elseif pos > 32768 then
        peer.rxBuf = ssub(buf, pos)
        peer.rxPos = 1
    else
        peer.rxPos = pos
    end
    return frames
end

-- ============================================================================
-- 6. Session Instance Constructor (Host, Primary Client & Loopback Test Peers)
-- ============================================================================
function M.parseWhisperPrefix(rawText)
    local txt = tostring(rawText or "")
    local target, rest = txt:match("^/[tT][oO]%s+([^,%s]+),?%s*(.+)$")
    if not target then
        target, rest = txt:match("^/[wW]%s+([^,%s]+),?%s*(.+)$")
    end
    if target and rest and rest ~= "" then
        return target, rest
    end
    return nil, txt
end

function M.createController(ModAPI, savedCfg, defaultIdentity, startupAdapters)
    savedCfg = type(savedCfg) == "table" and savedCfg or {}
    local tcpPort = clamp(floor(tonumber(savedCfg.tcpPort) or M.DEFAULT_TCP_PORT), 1024, 65534)
    local adapters = startupAdapters or M.detectNetworkAdapters(tcpPort)
    local autoId = defaultIdentity or M.generateDefaultIdentity(ModAPI, adapters[1].ip)
    -- The startup scan precedes loading the saved port. Only room codes depend on it.
    if startupAdapters and tcpPort ~= M.DEFAULT_TCP_PORT then
        for _, adapter in ipairs(adapters) do
            adapter.roomCode = M.encodeRoomCode(adapter.ip, tcpPort) or ""
        end
    end
    local initPid = savedCfg.playerId
    if type(initPid) ~= "string" or initPid == "" then
        initPid = autoId.playerId
    end
    local initName = savedCfg.playerName
    if type(initName) ~= "string" or initName == "" then
        initName = autoId.playerName
    end
    local initPin = savedCfg.pin
    if type(initPin) ~= "string" or initPin == "" then
        initPin = autoId.pin
    end

    local initRelayRaw = tostring(savedCfg.relayUrl or "")
    if LEGACY_DEV_RELAYS[slower(sgsub(initRelayRaw, "/+$", ""))] then
        initRelayRaw = ""
    end

    local ctrl = {
        ModAPI = ModAPI,
        mode = "idle",
        playerId = M.sanitizeId(initPid, autoId.playerId),
        playerName = ssub(tostring(initName), 1, 24),
        pin = tostring(initPin),
        roomName = tostring(savedCfg.roomName or (ssub(tostring(initName), 1, 16) .. "'s Room")),
        roomPassword = tostring(savedCfg.roomPassword or ""),
        relayUrl = M.normalizeRelayUrl(initRelayRaw),
        tcpPort = tcpPort,
        connectInput = tostring(savedCfg.connectInput or ""),
        autoSyncSaves = (savedCfg.autoSyncSaves ~= false),
        autoLoadVaultOnConnect = (savedCfg.autoLoadVaultOnConnect ~= false),
        autoScanEnabled = false,
        adapters = adapters,
        selectedAdapterIdx = 1,
        localIp = "127.0.0.1",
        roomCode = "",
        isRelaySession = false,
        relayOpening = false,
        relayInFlight = false,
        relayUrgent = false,
        relayHostToken = nil,
        relayPeerId = nil,
        relayPeerToken = nil,
        relayCloseQueue = {},
        lastRelaySyncAt = 0,
        relayFailStreak = 0,
        statusText = M.tr("Ready to host or join friends on Wi-Fi, 4G Online, or P2P.", "Sẵn sàng tạo phòng hoặc vào phòng qua Wi-Fi, 4G Online, hoặc P2P."),
        statusIsError = false,
        toastText = nil,
        toastExpireAt = 0,
        modParityOk = true,
        modParityNote = M.tr("Mods Ready", "Mod đồng bộ"),
        lastParityDiff = nil,
        saveSeq = tonumber(savedCfg.saveSeq) or 1,
        saveDirty = false,
        lastAutoSavePushAt = 0,
        lastRosterIdsSig = "",
        suppressAutoPush = false,
        coopSessionActive = false,
        hostSaveMode = "coop_separate",
        pendingImportRequests = {},
        importReqState = "idle",
        importDecisionNote = "",
        _checkedCrashRecovery = false,
        hostServer = nil,
        hostUdp = nil,
        hostPeers = {},
        hostParcels = {},
        parcelSeq = 1,
        chatSeq = 1,
        battleReqSeq = 1,
        pendingBattleCallbacks = {},
        clientPeer = nil,
        clientConnecting = false,
        clientConnectDeadline = 0,
        clientHostInfo = nil,
        squadRoster = {},
        inboxParcels = {},
        chatLog = {},
        discoveredRooms = {},
        scanUdp = nil,
        lastBeaconAt = 0,
        lastScanAt = 0,
        lastSentTelem = nil,
        lastSentTelemAt = 0,
        lastHostRosterSig = "",
        lastHostRosterAt = 0,
        lastPingAt = 0,
        lastCombatAidRound = -1,
        loopbackPeers = {},
        onChange = nil,
        onChatChanged = nil,
        onParcelsChanged = nil,
        onRosterChanged = nil,
    }
    for i = 1, #ctrl.adapters do
        if ctrl.adapters[i].isP2P then
            ctrl.selectedAdapterIdx = i
            break
        end
    end
    ctrl.localIp = (ctrl.adapters[ctrl.selectedAdapterIdx] and ctrl.adapters[ctrl.selectedAdapterIdx].ip) or "127.0.0.1"
    ctrl.roomCode = M.encodeRoomCode(ctrl.localIp, ctrl.tcpPort) or ""

    local function notifyUi(kind)
        if type(ctrl.onChange) == "function" then
            pcall(ctrl.onChange, kind or "state")
        end
    end

    local function computeRosterMembersSig(list)
        local ids = {}
        for i = 1, #(list or {}) do
            local r = list[i]
            ids[i] = tostring(r.id or "") .. ":" .. tostring(r.name or "") .. ":" .. tostring(r.level or 1)
        end
        return tconcat(ids, "|")
    end

    local function notifyRoster()
        if type(ctrl.onRosterChanged) == "function" then
            pcall(ctrl.onRosterChanged, ctrl.squadRoster)
        end
        local memSig = computeRosterMembersSig(ctrl.squadRoster)
        local kind = (memSig ~= ctrl.lastRosterIdsSig) and "state" or "telemetry"
        ctrl.lastRosterIdsSig = memSig
        notifyUi(kind)
    end

    local function notifyChat(newEntry)
        if type(ctrl.onChatChanged) == "function" then
            pcall(ctrl.onChatChanged, newEntry)
        end
        notifyUi()
    end

    local function notifyParcels(isNewArrival)
        if type(ctrl.onParcelsChanged) == "function" then
            pcall(ctrl.onParcelsChanged, ctrl.inboxParcels, isNewArrival == true)
        end
        notifyUi()
    end

    function ctrl.pushToast(msg, durationSec)
        ctrl.toastText = tostring(msg or "")
        ctrl.toastExpireAt = nowClock() + (tonumber(durationSec) or 3.8)
        notifyUi()
    end

    function ctrl.setStatus(msg, isErr)
        ctrl.statusText = tostring(msg or "")
        ctrl.statusIsError = (isErr == true)
        if ModAPI and ModAPI.log then
            ModAPI.log("[geiger_lan_coop] " .. ctrl.statusText)
        end
        notifyUi()
    end

    local rebuildHostRosterAndBroadcast

    function ctrl.setPlayerName(newName, fromOfflineSync)
        local clean = M.sanitizeCharacterName(newName, 24)
        if not clean then return false end
        ctrl.playerName = clean
        if ctrl.roomName:match("'s Room$") or ctrl.roomName == "Geiger LAN Room" then
            ctrl.roomName = truncateUtf8Name(ctrl.playerName, 16) .. "'s Room"
        end
        if _G.main and _G.main.server and type(_G.main.server.edit) == "function" then
            pcall(_G.main.server.edit, _G.main.server, "name", ctrl.playerName)
        end
        if not fromOfflineSync and not ctrl._syncingCharName
            and ModAPI and type(ModAPI.setCharacterName) == "function" then
            ctrl._syncingCharName = true
            pcall(ModAPI.setCharacterName, ctrl.playerName, nil, {
                skipGameSave = (ctrl.coopSessionActive == true),
            })
            ctrl._syncingCharName = false
        end
        ctrl.persistConfig()
        if ctrl.mode == "host" and type(rebuildHostRosterAndBroadcast) == "function" then
            pcall(rebuildHostRosterAndBroadcast, true)
        end
        notifyUi()
        return true
    end

    function ctrl.syncOfflineCharacterName(preferOffline)
        if ctrl._syncingCharName then
            return false, "busy"
        end
        local offName = M.resolveOfflineCharacterName(ModAPI)
        if offName and offName ~= "" and not M.isGenericAutoName(offName) then
            if preferOffline == true or M.isGenericAutoName(ctrl.playerName) or ctrl.playerName ~= offName then
                ctrl.setPlayerName(offName, true)
                return true, "merged_from_offline"
            end
            return false, "already_matched"
        elseif not M.isGenericAutoName(ctrl.playerName)
            and ModAPI and type(ModAPI.setCharacterName) == "function" then
            ctrl._syncingCharName = true
            pcall(ModAPI.setCharacterName, ctrl.playerName)
            ctrl._syncingCharName = false
            return true, "seeded_to_offline"
        end
        return false, "no_custom_name"
    end

    function ctrl.appendChatEntry(opts)
        opts = type(opts) == "table" and opts or {}
        if opts.id ~= nil then
            local wantId = tonumber(opts.id)
            local wantSender = tostring(opts.senderId or "")
            local startIdx = max(1, #ctrl.chatLog - 24)
            for i = startIdx, #ctrl.chatLog do
                local ex = ctrl.chatLog[i]
                if ex and ex.id == wantId and tostring(ex.senderId or "") == wantSender then
                    return ex
                end
            end
        end
        ctrl.chatSeq = ctrl.chatSeq + 1
        local ch = tostring(opts.channel or "common")
        if ch ~= "common" and ch ~= "trade" and ch ~= "clan" and ch ~= "personal" and ch ~= "premium" then
            ch = "common"
        end
        local line = {
            id = tonumber(opts.id) or ctrl.chatSeq,
            at = tostring(opts.at or os.date("%H:%M")),
            channel = ch,
            senderId = tostring(opts.senderId or ""),
            sender = tostring(opts.sender or "LAN"),
            targetName = opts.targetName and tostring(opts.targetName) or nil,
            text = ssub(tostring(opts.text or ""), 1, M.MAX_CHAT_TEXT_BYTES),
            isHost = (opts.isHost == true),
            system = (opts.system == true),
        }
        ctrl.chatLog[#ctrl.chatLog + 1] = line
        while #ctrl.chatLog > M.MAX_CHAT_HISTORY do
            tremove(ctrl.chatLog, 1)
        end
        notifyChat(line)
        return line
    end

    function ctrl.appendChat(senderName, text, isSystem)
        return ctrl.appendChatEntry({
            channel = "common",
            sender = senderName,
            text = text,
            system = isSystem,
        })
    end

    function ctrl.persistConfig()
        if ModAPI and type(ModAPI.saveData) == "function" then
            pcall(ModAPI.saveData, "geiger_lan_coop", {
                playerId = ctrl.playerId,
                playerName = ctrl.playerName,
                pin = ctrl.pin,
                roomName = ctrl.roomName,
                roomPassword = ctrl.roomPassword,
                relayUrl = (ctrl.relayUrl ~= M.DEFAULT_RELAY_URL) and ctrl.relayUrl or "",
                tcpPort = ctrl.tcpPort,
                connectInput = ctrl.connectInput,
                autoSyncSaves = ctrl.autoSyncSaves,
                autoLoadVaultOnConnect = ctrl.autoLoadVaultOnConnect,
                saveSeq = ctrl.saveSeq,
            })
        end
    end

    function ctrl.refreshAdapters(preferP2P)
        local prevKind = ctrl.adapters[ctrl.selectedAdapterIdx] and ctrl.adapters[ctrl.selectedAdapterIdx].kind or nil
        ctrl.adapters = M.detectNetworkAdapters(ctrl.tcpPort)
        local pick = 1
        if preferP2P then
            for i = 1, #ctrl.adapters do
                if ctrl.adapters[i].isP2P then pick = i; break end
            end
        elseif prevKind then
            for i = 1, #ctrl.adapters do
                if ctrl.adapters[i].kind == prevKind then pick = i; break end
            end
        end
        ctrl.selectedAdapterIdx = pick
        local cur = ctrl.adapters[pick]
        ctrl.localIp = (cur and cur.ip) or "127.0.0.1"
        if not ctrl.isRelaySession then
            ctrl.roomCode = M.encodeRoomCode(ctrl.localIp, ctrl.tcpPort) or ""
        end
        notifyUi()
        return cur
    end

    function ctrl.cycleAdapterCode()
        ctrl.adapters = M.detectNetworkAdapters(ctrl.tcpPort)
        if #ctrl.adapters <= 1 then
            return ctrl.adapters[1]
        end
        ctrl.selectedAdapterIdx = (ctrl.selectedAdapterIdx % #ctrl.adapters) + 1
        local cur = ctrl.adapters[ctrl.selectedAdapterIdx]
        ctrl.localIp = cur.ip
        if not ctrl.isRelaySession then
            ctrl.roomCode = cur.roomCode
        end
        notifyUi()
        return cur
    end

    function ctrl.getActiveAdapter()
        if #ctrl.adapters == 0 then
            ctrl.adapters = M.detectNetworkAdapters(ctrl.tcpPort)
        end
        return ctrl.adapters[ctrl.selectedAdapterIdx] or ctrl.adapters[1]
    end

    local function removePendingImportRequest(targetPid)
        local want = M.sanitizeId(targetPid, "")
        if want == "" then return nil end
        for i = #ctrl.pendingImportRequests, 1, -1 do
            if ctrl.pendingImportRequests[i].playerId == want then
                local removed = ctrl.pendingImportRequests[i]
                tremove(ctrl.pendingImportRequests, i)
                return removed
            end
        end
        return nil
    end

    function ctrl.recoverParkedOfflineSaveIfNeeded()
        if ctrl._checkedCrashRecovery or ctrl.mode ~= "idle" then
            return false
        end
        if not M.isInOfflineGame() then
            return false
        end
        ctrl._checkedCrashRecovery = true
        local hasParked, meta = M.hasActiveOfflineParked(ModAPI)
        if not hasParked then
            return false
        end
        if type(meta) == "table" and meta.role == "host" then
            local crashedCoop = M.captureLocalSaveBundle(ModAPI, ctrl.playerId, ctrl.playerName, ctrl.saveSeq, false)
            if crashedCoop then
                M.saveCoopHostBundle(ModAPI, crashedCoop)
                M.saveBundleToHostVault(ModAPI, crashedCoop, M.hashPin(ctrl.playerId, ctrl.pin), false)
            end
        end
        local okR = M.restoreOfflineParkedSave(ModAPI, ctrl)
        if okR then
            ctrl.pushToast(M.tr(
                "Restored your Offline single-player save (Online save kept separately).",
                "Đã tự khôi phục Save Offline chơi đơn (Save Online đã được cất riêng)."
            ), 4.5)
        end
        return okR == true
    end

    function ctrl.kickPeer(targetPlayerId)
        if ctrl.mode ~= "host" then return false end
        local want = M.sanitizeId(targetPlayerId, "")
        if want == "" or want == ctrl.playerId then return false end
        for i = 1, #ctrl.hostPeers do
            local p = ctrl.hostPeers[i]
            if p.playerId == want and not p.closed then
                local kickedName = tostring(p.playerName or want)
                removePendingImportRequest(want)
                enqueuePeerPacket(p, {
                    t = "reject",
                    code = "kicked",
                    reason = M.tr("Removed from the room by Host.", "Chủ phòng đã mời bạn rời khỏi phòng."),
                })
                p.closeAfterFlush = true
                flushPeerWrites(p)
                ctrl.setStatus(M.tr("Removed ", "Đã mời rời phòng: ") .. kickedName, false)
                return true
            end
        end
        return false
    end

    local function buildParcelsFor(targetId)
        local tid = M.sanitizeId(targetId, "")
        local out = {}
        for i = 1, #ctrl.hostParcels do
            local p = ctrl.hostParcels[i]
            if type(p) == "table" and not p.claimed and not p.deleted and p.toId == tid then
                out[#out + 1] = p
            end
        end
        return out
    end

    local function findPeerByPlayerId(pid)
        local want = M.sanitizeId(pid, "")
        for i = 1, #ctrl.hostPeers do
            local p = ctrl.hostPeers[i]
            if p.authed and not p.closed and p.playerId == want then
                return p
            end
        end
        return nil
    end

    local function broadcastFromHost(pkt, excludePeer)
        for i = 1, #ctrl.hostPeers do
            local p = ctrl.hostPeers[i]
            if p ~= excludePeer and p.authed and not p.closed then
                enqueuePeerPacket(p, pkt)
            end
        end
    end

    local function computeRosterSig(list)
        local parts = {}
        for i = 1, #list do
            local r = list[i]
            parts[i] = sformat("%s:%.5f:%.5f:%s:%s",
                tostring(r.id), tonumber(r.x) or 0, tonumber(r.y) or 0,
                tostring(r.sig or ""), tostring(r.name or ""))
        end
        return tconcat(parts, "|")
    end

    rebuildHostRosterAndBroadcast = function(forceSend)
        local list = {}
        local hostTelem = M.readLocalTelemetry(ctrl.playerId, ctrl.playerName)
        hostTelem.role = "HOST"
        list[#list + 1] = hostTelem
        for i = 1, #ctrl.hostPeers do
            local p = ctrl.hostPeers[i]
            if p.authed and not p.closed then
                local pt = p.telemetry or {
                    id = p.playerId,
                    name = p.playerName,
                    x = 0, y = 0, level = 1, hp = 100, rad = 0,
                    armorId = "nil", armorIconId = "nil",
                    transport = "Connected",
                    weaponIds = {},
                    inGame = false,
                }
                pt.id = p.playerId
                pt.name = p.playerName
                pt.role = "PEER"
                list[#list + 1] = pt
            end
        end
        ctrl.squadRoster = list
        ctrl.inboxParcels = buildParcelsFor(ctrl.playerId)

        local now = nowClock()
        local newSig = computeRosterSig(list)
        local heartbeatInterval = ctrl.isRelaySession and 12.0 or 3.0
        if forceSend or newSig ~= ctrl.lastHostRosterSig or (now - ctrl.lastHostRosterAt) >= heartbeatInterval then
            ctrl.lastHostRosterSig = newSig
            ctrl.lastHostRosterAt = now
            if #ctrl.hostPeers > 0 then
                broadcastFromHost({
                    t = "roster",
                    roster = list,
                    vaultProfiles = M.listHostVaultProfilesCached(ModAPI, 10.0),
                }, nil)
            end
            notifyRoster()
        end
    end

    local function storeAndDeliverHostParcel(fromId, fromName, toId, itemsList)
        local normItems = M.normalizeParcelItems({ items = itemsList })
        if #normItems == 0 or toId == "" then return nil end
        ctrl.parcelSeq = ctrl.parcelSeq + 1
        local entry = {
            parcelId = sformat("pcl_%d_%d", os.time(), ctrl.parcelSeq),
            fromId = fromId,
            fromName = fromName,
            toId = toId,
            items = normItems,
            itemId = normItems[1].id,
            itemName = normItems[1].name,
            qty = normItems[1].qty,
            createdAt = os.time(),
            claimed = false,
        }
        ctrl.hostParcels[#ctrl.hostParcels + 1] = entry
        M.saveHostParcels(ModAPI, ctrl.hostParcels)
        local summary = M.describeParcelSummary(entry)
        if toId == ctrl.playerId then
            ctrl.inboxParcels = buildParcelsFor(ctrl.playerId)
            ctrl.pushToast(M.tr("New parcel from ", "Bưu kiện mới từ ") .. tostring(fromName) .. ": " .. summary, 4.2)
            notifyParcels(true)
        else
            local tp = findPeerByPlayerId(toId)
            if tp then
                enqueuePeerPacket(tp, {
                    t = "parcels_update",
                    parcels = buildParcelsFor(toId),
                    newFrom = fromName,
                    summary = summary,
                })
            end
        end
        return entry
    end

    local function applyBattleHelpResponse(pkt)
        if type(pkt) ~= "table" or type(pkt.data) ~= "table" then return end
        local allyObj = M.buildAllyOnlineUnit(pkt.data)
        local mainTbl = _G.main
        if type(mainTbl) == "table" then
            if type(mainTbl.interface) == "table" and type(mainTbl.interface.close) == "function" then
                pcall(mainTbl.interface.close, mainTbl.interface, "loading")
            end
            if allyObj and type(mainTbl.server) == "table" and type(mainTbl.server.edit) == "function" then
                pcall(mainTbl.server.edit, mainTbl.server, "sendInviteTime", nil)
                pcall(mainTbl.server.edit, mainTbl.server, "myAllyOnline", allyObj)
            end
            if type(mainTbl.interface) == "table" and type(mainTbl.interface.update) == "function" then
                pcall(mainTbl.interface.update, mainTbl.interface, "battle_meet")
            end
        end
        local reqId = tostring(pkt.reqId or "")
        local cb = ctrl.pendingBattleCallbacks[reqId]
        ctrl.pendingBattleCallbacks[reqId] = nil
        if type(cb) == "function" then
            pcall(cb, allyObj)
        end
        if allyObj then
            ctrl.pushToast(tostring(allyObj.name) .. M.tr(" joined your battle squad!", " đã tham gia đội hình chiến đấu!"), 3.2)
        end
    end

    local function handleHostPeerFrame(peer, pkt)
        local t = pkt.t
        if t == "hello" then
            local pid = M.sanitizeId(pkt.playerId, "")
            local pname = ssub(tostring(pkt.playerName or pid), 1, 24)
            local pinHash = tostring(pkt.pinHash or "")
            if pid == "" or pinHash == "" then
                enqueuePeerPacket(peer, { t = "reject", reason = "Missing survivor ID or PIN" })
                peer.closeAfterFlush = true
                return
            end
            if pid == ctrl.playerId then
                -- Auto-disambiguate only if user left an identical manual ID; keep explicit PIN tests intact
                enqueuePeerPacket(peer, { t = "reject", reason = "Survivor ID '" .. pid .. "' is already in use by Host" })
                peer.closeAfterFlush = true
                return
            end
            if ctrl.roomPassword ~= "" then
                local wantPw = M.hashRoomPassword(ctrl.roomPassword)
                if tostring(pkt.roomPassHash or "") ~= wantPw then
                    enqueuePeerPacket(peer, {
                        t = "reject",
                        code = "wrong_password",
                        reason = M.tr(
                            "Wrong Room Password (tap SETTINGS to enter the Host's Room Password)",
                            "Sai Mật khẩu phòng (hãy bấm CÀI ĐẶT để nhập Mật khẩu phòng của Chủ phòng)"
                        ),
                    })
                    peer.closeAfterFlush = true
                    return
                end
            end
            local hostMan = M.buildModManifest(ModAPI)
            local clientMan = type(pkt.manifest) == "table"
                and pkt.manifest
                or {
                    proto = tonumber(pkt.proto) or M.PROTOCOL_VERSION,
                    entries = type(pkt.mods) == "table" and pkt.mods or {},
                }
            local parityOk, parityDiff = M.verifyModManifests(hostMan, clientMan)
            if not parityOk then
                local wireMsg = M.formatParityDiffWire(parityDiff)
                enqueuePeerPacket(peer, {
                    t = "reject",
                    code = "mod_parity",
                    reason = wireMsg,
                    parityDiff = parityDiff,
                    hostMods = hostMan.entries,
                    hostManifest = hostMan,
                })
                peer.closeAfterFlush = true
                return
            end

            local existingBundle, metaOrErr = M.loadBundleFromHostVault(ModAPI, pid)
            local existingMeta = (existingBundle ~= nil and type(metaOrErr) == "table") and metaOrErr or nil
            if existingMeta and type(existingMeta.pinHash) == "string" and existingMeta.pinHash ~= "" and existingMeta.pinHash ~= pinHash then
                enqueuePeerPacket(peer, { t = "reject", reason = "Wrong PIN for stored profile '" .. pid .. "'" })
                peer.closeAfterFlush = true
                return
            end

            for i = #ctrl.hostPeers, 1, -1 do
                local other = ctrl.hostPeers[i]
                if other ~= peer and other.playerId == pid then
                    other.closed = true
                    if other.isRelay and other.relayPeerId then
                        ctrl.relayCloseQueue[#ctrl.relayCloseQueue + 1] = other.relayPeerId
                    end
                    if other.sock then pcall(function() other.sock:close() end) end
                end
            end

            peer.authed = true
            peer.modMatch = true
            peer.playerId = pid
            peer.playerName = pname
            peer.pinHash = pinHash
            peer.telemetry = type(pkt.telemetry) == "table" and pkt.telemetry or nil

            enqueuePeerPacket(peer, {
                t = "welcome",
                roomName = ctrl.roomName,
                hostId = ctrl.playerId,
                hostName = ctrl.playerName,
                modHash = hostMan.hash,
                hostManifest = hostMan,
                hasSavedProfile = (existingBundle ~= nil),
                savedBundle = existingBundle,
                savedMeta = existingMeta,
                parcels = buildParcelsFor(pid),
                vaultProfiles = M.listHostVaultProfiles(ModAPI),
                chatHistory = ctrl.chatLog,
            })
            ctrl.pushToast(pname .. M.tr(" joined the room", " đã vào phòng"), 3.2)
            ctrl.appendChatEntry({
                channel = "common",
                sender = "SYSTEM",
                text = pname .. M.tr(" joined the LAN room.", " đã vào phòng LAN."),
                system = true,
            })
            rebuildHostRosterAndBroadcast(true)
            return
        end

        if not peer.authed then
            enqueuePeerPacket(peer, { t = "reject", reason = "Not authenticated" })
            peer.closeAfterFlush = true
            return
        end

        if t == "ping" then
            enqueuePeerPacket(peer, { t = "pong", ts = pkt.ts })
        elseif t == "telem" and type(pkt.data) == "table" then
            peer.telemetry = pkt.data
            peer.telemetry.id = peer.playerId
            peer.playerName = ssub(tostring(pkt.data.name or peer.playerName), 1, 24)
            peer.telemetry.name = peer.playerName
            rebuildHostRosterAndBroadcast(false)
        elseif t == "chat" then
            local msg = ssub(tostring(pkt.text or ""), 1, M.MAX_CHAT_TEXT_BYTES)
            if msg ~= "" then
                local ch = tostring(pkt.channel or "common")
                local tName = pkt.targetName and tostring(pkt.targetName) or nil
                local line = ctrl.appendChatEntry({
                    channel = ch,
                    senderId = peer.playerId,
                    sender = peer.playerName,
                    targetName = tName,
                    text = msg,
                    isHost = false,
                    system = false,
                })
                broadcastFromHost({
                    t = "chat",
                    id = line.id,
                    at = line.at,
                    channel = line.channel,
                    senderId = line.senderId,
                    sender = line.sender,
                    targetName = line.targetName,
                    text = line.text,
                }, nil)
            end
        elseif t == "save_push" and type(pkt.bundle) == "table" then
            local allowOverride = false
            if pkt.isApprovedImport == true then
                if peer.approvedOfflineImport ~= true then
                    enqueuePeerPacket(peer, {
                        t = "save_push_ack",
                        ok = false,
                        err = M.tr("Offline save import was not approved by Host.", "Chủ phòng chưa chấp nhận nhập Save Offline."),
                    })
                    return
                end
                peer.approvedOfflineImport = false
                allowOverride = true
            end
            pkt.bundle.playerId = peer.playerId
            pkt.bundle.playerName = peer.playerName
            local okS, metaOrErr = M.saveBundleToHostVault(ModAPI, pkt.bundle, peer.pinHash, allowOverride)
            if okS then
                enqueuePeerPacket(peer, {
                    t = "save_push_ack",
                    ok = true,
                    seq = metaOrErr.seq,
                    totalBytes = metaOrErr.totalBytes,
                    imported = allowOverride,
                    vaultProfiles = M.listHostVaultProfiles(ModAPI),
                })
                if allowOverride then
                    ctrl.pushToast(sformat(M.tr("Synced %s's imported Offline Save!", "Đã đồng bộ Save Offline của %s vào phòng!"), peer.playerName), 4.0)
                    ctrl.appendChatEntry({
                        channel = "common",
                        sender = "SYSTEM",
                        text = sformat(M.tr("%s's Offline Save was imported and synced.", "Save Offline của %s đã được nhập và đồng bộ."), peer.playerName),
                        system = true,
                    })
                end
                rebuildHostRosterAndBroadcast(true)
            else
                enqueuePeerPacket(peer, { t = "save_push_ack", ok = false, err = tostring(metaOrErr) })
            end
        elseif t == "save_import_req" then
            local sum = type(pkt.summary) == "table" and pkt.summary or {}
            local entry = {
                reqId = ssub(tostring(pkt.reqId or sformat("imp_%d", os.time())), 1, 48),
                playerId = peer.playerId,
                playerName = peer.playerName,
                level = clamp(floor(tonumber(sum.level) or 1), 1, 999),
                hp = clamp(floor(tonumber(sum.hp) or 100), 0, 9999),
                transport = ssub(tostring(sum.transport or "On Foot"), 1, 32),
                itemStacks = clamp(floor(tonumber(sum.itemStacks) or 0), 0, 99999),
                totalBytes = clamp(floor(tonumber(sum.totalBytes) or 0), 0, 16 * 1024 * 1024),
                requestedAt = os.time(),
            }
            removePendingImportRequest(peer.playerId)
            ctrl.pendingImportRequests[#ctrl.pendingImportRequests + 1] = entry
            ctrl.pushToast(sformat(
                M.tr("%s asks to bring Offline Save (Lv.%d)! Open Co-op to accept/reject.", "%s xin đưa Save Offline (Lv.%d) vào phòng! Mở cửa sổ Co-op để duyệt."),
                peer.playerName, entry.level
            ), 6.0)
            ctrl.appendChatEntry({
                channel = "common",
                sender = "SYSTEM",
                text = sformat(
                    M.tr("%s requested to import their Offline Save (Lv.%d, %d item types).", "%s vừa yêu cầu đưa Save Offline (Lv.%d, %d loại đồ) vào phòng."),
                    peer.playerName, entry.level, entry.itemStacks
                ),
                system = true,
            })
            notifyUi("state")
        elseif t == "save_pull_req" then
            local bundle, metaOrErr = M.loadBundleFromHostVault(ModAPI, peer.playerId)
            if bundle then
                enqueuePeerPacket(peer, { t = "save_pull_res", ok = true, bundle = bundle })
            else
                enqueuePeerPacket(peer, { t = "save_pull_res", ok = false, err = tostring(metaOrErr) })
            end
        elseif t == "parcel_send" and type(pkt.parcel) == "table" then
            local pc = pkt.parcel
            local toId = M.sanitizeId(pc.toId, "")
            local normItems = M.normalizeParcelItems(pc)
            if toId ~= "" and #normItems > 0 then
                local entry = storeAndDeliverHostParcel(peer.playerId, peer.playerName, toId, normItems)
                if entry then
                    enqueuePeerPacket(peer, { t = "parcel_send_ack", ok = true, parcelId = entry.parcelId })
                end
            end
        elseif t == "parcel_claim_req" then
            local wantId = tostring(pkt.parcelId or "")
            local granted = nil
            for i = 1, #ctrl.hostParcels do
                local p = ctrl.hostParcels[i]
                if p.parcelId == wantId and not p.claimed and not p.deleted and p.toId == peer.playerId then
                    p.claimed = true
                    p.claimedAt = os.time()
                    granted = p
                    break
                end
            end
            if granted then
                M.saveHostParcels(ModAPI, ctrl.hostParcels)
                enqueuePeerPacket(peer, {
                    t = "parcel_claim_grant",
                    ok = true,
                    preferDrop = (pkt.preferDrop == true),
                    parcel = granted,
                    parcels = buildParcelsFor(peer.playerId),
                })
            else
                enqueuePeerPacket(peer, {
                    t = "parcel_claim_grant",
                    ok = false,
                    err = "Parcel already claimed or unavailable",
                    parcels = buildParcelsFor(peer.playerId),
                })
            end
        elseif t == "parcel_delete_req" then
            local wantId = tostring(pkt.parcelId or "")
            for i = 1, #ctrl.hostParcels do
                local p = ctrl.hostParcels[i]
                if p.parcelId == wantId and p.toId == peer.playerId then
                    p.deleted = true
                    p.claimed = true
                end
            end
            M.saveHostParcels(ModAPI, ctrl.hostParcels)
            enqueuePeerPacket(peer, {
                t = "parcels_update",
                parcels = buildParcelsFor(peer.playerId),
            })
        elseif t == "battle_help_req" then
            local targetId = M.sanitizeId(pkt.toId, "")
            if targetId == ctrl.playerId then
                local snap = M.captureLocalBattleSnapshot(ctrl.playerName, M.readLocalTelemetry(ctrl.playerId, ctrl.playerName))
                enqueuePeerPacket(peer, {
                    t = "battle_help_res",
                    reqId = pkt.reqId,
                    fromId = ctrl.playerId,
                    toId = peer.playerId,
                    data = snap,
                })
            else
                local tp = findPeerByPlayerId(targetId)
                if tp then
                    enqueuePeerPacket(tp, {
                        t = "battle_help_req",
                        reqId = pkt.reqId,
                        fromId = peer.playerId,
                        fromName = peer.playerName,
                        toId = targetId,
                    })
                end
            end
        elseif t == "battle_help_res" then
            local destId = M.sanitizeId(pkt.toId, "")
            if destId == ctrl.playerId then
                applyBattleHelpResponse(pkt)
            else
                local dp = findPeerByPlayerId(destId)
                if dp then
                    enqueuePeerPacket(dp, pkt)
                end
            end
        end
    end

    local function handleClientFrame(pkt)
        local t = pkt.t
        if t == "reject" then
            local rawReason = tostring(pkt.reason or "Connection declined by Host")
            local isParity = (pkt.code == "mod_parity")
                or (type(pkt.parityDiff) == "table")
                or (sfind(slower(rawReason), "mod parity", 1, true) ~= nil)
            ctrl.modParityOk = not isParity
            ctrl.lastParityDiff = type(pkt.parityDiff) == "table" and pkt.parityDiff or nil
            local displayReason = (type(pkt.parityDiff) == "table")
                and M.formatParityDiffForUser(pkt.parityDiff)
                or (M.tr("Could not join: ", "Không thể vào phòng: ") .. rawReason)
            ctrl.modParityNote = displayReason
            ctrl.stopAll(displayReason, true)
            if isParity and _G.main and _G.main.interface and type(_G.main.interface.open) == "function" then
                pcall(_G.main.interface.open, _G.main.interface, {
                    id = "message",
                    title = M.tr("MOD PARITY GUARD", "KIỂM TRA ĐỒNG BỘ MOD"),
                    text = displayReason,
                })
            end
            return
        elseif t == "welcome" then
            -- Symmetric Client-side Mod Parity Guard: verify Host's manifest before accepting session or loading saves
            local localMan = M.buildModManifest(ModAPI)
            if type(pkt.hostManifest) == "table" then
                local symOk, symDiff = M.verifyModManifests(pkt.hostManifest, localMan)
                if not symOk then
                    local symReason = M.formatParityDiffForUser(symDiff)
                    ctrl.modParityOk = false
                    ctrl.lastParityDiff = symDiff
                    ctrl.modParityNote = symReason
                    ctrl.stopAll(symReason, true)
                    return
                end
            elseif type(pkt.modHash) == "string" and pkt.modHash ~= "" and pkt.modHash ~= localMan.hash then
                local symReason = M.tr(
                    "Mod parity mismatch: Host is running a different mod set or older Geiger LAN Co-op version.",
                    "Không thể vào phòng (Khác bộ Mod): Chủ phòng đang dùng bộ Mod khác hoặc bản Geiger LAN Co-op cũ."
                )
                ctrl.modParityOk = false
                ctrl.lastParityDiff = nil
                ctrl.modParityNote = symReason
                ctrl.stopAll(symReason, true)
                return
            end
            ctrl.modParityOk = true
            ctrl.lastParityDiff = nil
            ctrl.modParityNote = M.tr("Mods Matched", "Mod đồng bộ")
            ctrl.clientHostInfo = {
                roomName = pkt.roomName,
                hostId = pkt.hostId,
                hostName = pkt.hostName,
                hasSavedProfile = pkt.hasSavedProfile == true,
                savedMeta = pkt.savedMeta,
                vaultProfiles = pkt.vaultProfiles or {},
            }
            ctrl.inboxParcels = type(pkt.parcels) == "table" and pkt.parcels or {}
            if type(pkt.chatHistory) == "table" and #ctrl.chatLog == 0 then
                for i = 1, #pkt.chatHistory do
                    ctrl.chatLog[#ctrl.chatLog + 1] = pkt.chatHistory[i]
                end
            end
            notifyParcels(false)
            notifyChat(nil)

            ctrl.importReqState = "idle"
            ctrl.importDecisionNote = ""
            if M.isInOfflineGame() then
                M.parkOfflineSave(ModAPI, "client")
                ctrl.coopSessionActive = true
            end

            if pkt.hasSavedProfile and type(pkt.savedBundle) == "table" and ctrl.autoLoadVaultOnConnect then
                local okApply = M.applySaveBundleToLocal(ModAPI, ctrl, pkt.savedBundle, true)
                if okApply then
                    ctrl.saveSeq = max(ctrl.saveSeq, (tonumber(pkt.savedBundle.seq) or 1) + 1)
                    ctrl.persistConfig()
                    ctrl.setStatus(M.tr("Joined ", "Đã vào phòng ") .. tostring(pkt.roomName) .. M.tr(". Loaded your Online character for this room (Offline save kept safe).", ". Đã tải nhân vật Online của bạn ở phòng này (Save Offline được cất riêng an toàn)."), false)
                    ctrl.pushToast(M.tr("Joined ", "Đã vào ") .. tostring(pkt.roomName) .. M.tr(" (Online save loaded)", " (đã tải Save Online)"), 3.5)
                    return
                end
            else
                -- First time joining this Host: start on a clean separate Lv.1 Online survivor
                -- so Offline saves are never brought in without Host approval.
                local freshB = M.startFreshCoopCharacter(ModAPI, ctrl, "normal")
                if freshB then
                    ctrl.coopSessionActive = true
                    local newTelem = M.readLocalTelemetry(ctrl.playerId, ctrl.playerName)
                    ctrl.lastSentTelem = newTelem
                    ctrl.lastSentTelemAt = nowClock()
                    if ctrl.clientPeer and not ctrl.clientPeer.closed then
                        enqueuePeerPacket(ctrl.clientPeer, { t = "telem", data = newTelem })
                        flushPeerWrites(ctrl.clientPeer)
                    end
                    if ctrl.autoSyncSaves then
                        ctrl.saveDirty = true
                        ctrl.lastAutoSavePushAt = nowClock() - (ctrl.isRelaySession and 86.0 or 41.0)
                    end
                end
            end
            ctrl.setStatus(M.tr("Connected to ", "Đã vào phòng ") .. tostring(pkt.roomName) .. M.tr(" with a separate Online save. Tap REQUEST IMPORT to ask Host for your Offline save.", " bằng Save Online riêng. Bấm XIN ĐƯA SAVE VÀO nếu muốn mang Save Offline sang."), false)
            ctrl.pushToast(M.tr("Joined ", "Đã vào phòng ") .. tostring(pkt.roomName) .. M.tr(" (separate Online save)", " (Save Online riêng)"), 3.5)
        elseif t == "roster" then
            ctrl.squadRoster = type(pkt.roster) == "table" and pkt.roster or {}
            if ctrl.clientHostInfo and type(pkt.vaultProfiles) == "table" then
                ctrl.clientHostInfo.vaultProfiles = pkt.vaultProfiles
            end
            notifyRoster()
        elseif t == "chat" then
            ctrl.appendChatEntry({
                id = pkt.id,
                at = pkt.at,
                channel = pkt.channel or "common",
                senderId = pkt.senderId,
                sender = pkt.sender or "Survivor",
                targetName = pkt.targetName,
                text = pkt.text or "",
                system = false,
            })
        elseif t == "save_push_ack" then
            if pkt.ok then
                ctrl.saveSeq = max(ctrl.saveSeq, (tonumber(pkt.seq) or ctrl.saveSeq) + 1)
                ctrl.persistConfig()
                if ctrl.clientHostInfo then
                    ctrl.clientHostInfo.hasSavedProfile = true
                    if type(pkt.vaultProfiles) == "table" then
                        ctrl.clientHostInfo.vaultProfiles = pkt.vaultProfiles
                    end
                end
                ctrl.setStatus(M.tr("Progress auto-saved on Host.", "Đã tự động lưu tiến trình lên Chủ phòng."), false)
            else
                ctrl.setStatus(M.tr("Host save error: ", "Lỗi lưu trên Chủ phòng: ") .. tostring(pkt.err), true)
            end
        elseif t == "save_pull_res" then
            if pkt.ok and type(pkt.bundle) == "table" then
                local okApply, errApply = M.applySaveBundleToLocal(ModAPI, ctrl, pkt.bundle, false)
                if okApply then
                    ctrl.saveSeq = max(ctrl.saveSeq, (tonumber(pkt.bundle.seq) or 1) + 1)
                    ctrl.persistConfig()
                    ctrl.setStatus(M.tr("Loaded your saved survivor from Host.", "Đã tải nhân vật đã lưu từ Chủ phòng."), false)
                else
                    ctrl.setStatus("Could not apply Host save: " .. tostring(errApply), true)
                end
            else
                ctrl.setStatus("No saved profile on Host yet: " .. tostring(pkt.err), true)
            end
        elseif t == "parcels_update" then
            local prevCnt = #ctrl.inboxParcels
            ctrl.inboxParcels = type(pkt.parcels) == "table" and pkt.parcels or {}
            local isArrival = (#ctrl.inboxParcels > prevCnt)
            if isArrival and pkt.newFrom then
                ctrl.pushToast("New parcel from " .. tostring(pkt.newFrom) .. ": " .. tostring(pkt.summary or ""), 4.2)
            end
            ctrl.setStatus(sformat("Parcels waiting: %d", #ctrl.inboxParcels), false)
            notifyParcels(isArrival)
        elseif t == "parcel_claim_grant" then
            ctrl.inboxParcels = type(pkt.parcels) == "table" and pkt.parcels or ctrl.inboxParcels
            if pkt.ok and type(pkt.parcel) == "table" then
                local p = pkt.parcel
                local preferDrop = (pkt.preferDrop == true)
                local okG, errG = M.grantParcelItems(p, preferDrop)
                if okG then
                    local summary = M.describeParcelSummary(p)
                    ctrl.setStatus("Received parcel from " .. tostring(p.fromName) .. ": " .. summary, false)
                    if preferDrop and _G.main and _G.main.interface and type(_G.main.interface.open) == "function" then
                        local strTbl = _G.strings
                        local titleTxt = (type(strTbl) == "table" and type(strTbl.gifts) == "table" and strTbl.gifts.taked) or "Parcel Received"
                        pcall(_G.main.interface.open, _G.main.interface, {
                            id = "message",
                            title = titleTxt,
                            text = summary,
                        })
                    end
                    if ctrl.autoSyncSaves then
                        ctrl.pushSaveToHost(true)
                    end
                else
                    ctrl.setStatus("Parcel delivery warning: " .. tostring(errG), true)
                end
            else
                ctrl.setStatus("Parcel claim failed: " .. tostring(pkt.err), true)
            end
            notifyParcels(false)
        elseif t == "save_import_decision" then
            if pkt.accepted == true then
                local parkedBundle, errP = M.loadOfflineParkedBundle(ModAPI)
                if parkedBundle then
                    local okApply, errApply = M.applySaveBundleToLocal(ModAPI, ctrl, parkedBundle, true)
                    if okApply then
                        ctrl.importReqState = "accepted"
                        ctrl.importDecisionNote = M.tr("Approved by Host", "Chủ phòng đã đồng ý")
                        local freshB = M.captureLocalSaveBundle(ModAPI, ctrl.playerId, ctrl.playerName, ctrl.saveSeq, false)
                        if freshB and ctrl.clientPeer and not ctrl.clientPeer.closed then
                            enqueuePeerPacket(ctrl.clientPeer, {
                                t = "save_push",
                                bundle = freshB,
                                isApprovedImport = true,
                            })
                            local curT = M.readLocalTelemetry(ctrl.playerId, ctrl.playerName)
                            ctrl.lastSentTelem = curT
                            ctrl.lastSentTelemAt = nowClock()
                            enqueuePeerPacket(ctrl.clientPeer, { t = "telem", data = curT })
                            flushPeerWrites(ctrl.clientPeer)
                        end
                        local okMsg = M.tr(
                            "Host accepted! Your Offline Save is now loaded into this room and synced.",
                            "Chủ phòng đã chấp nhận! Save Offline của bạn đã được đưa vào phòng và đồng bộ."
                        )
                        ctrl.setStatus(okMsg, false)
                        ctrl.pushToast(M.tr("Offline Save approved & synced!", "Đã duyệt và đồng bộ Save Offline!"), 4.2)
                    else
                        ctrl.importReqState = "idle"
                        ctrl.setStatus(M.tr("Could not load parked Offline Save: ", "Không thể tải Save Offline: ") .. tostring(errApply), true)
                    end
                else
                    ctrl.importReqState = "idle"
                    ctrl.setStatus(M.tr("Offline Save backup unavailable: ", "Không tìm thấy bản lưu Offline: ") .. tostring(errP), true)
                end
            else
                ctrl.importReqState = "rejected"
                local rejMsg = M.tr(
                    "Host declined your request to import your Offline Save. You remain on this room's Online save.",
                    "Chủ phòng đã từ chối yêu cầu đưa Save Offline của bạn vào phòng. Bạn tiếp tục dùng nhân vật Online của phòng."
                )
                ctrl.importDecisionNote = rejMsg
                ctrl.setStatus(rejMsg, true)
                ctrl.pushToast(M.tr("Host declined your Offline Save request.", "Chủ phòng đã từ chối yêu cầu đưa Save Offline vào phòng."), 5.0)
                if _G.main and _G.main.interface and type(_G.main.interface.open) == "function" then
                    pcall(_G.main.interface.open, _G.main.interface, {
                        id = "message",
                        title = M.tr("SAVE IMPORT DECLINED", "YÊU CẦU ĐƯA SAVE BỊ TỪ CHỐI"),
                        text = rejMsg,
                    })
                end
            end
        elseif t == "battle_help_req" then
            local snap = M.captureLocalBattleSnapshot(ctrl.playerName, M.readLocalTelemetry(ctrl.playerId, ctrl.playerName))
            if ctrl.clientPeer and not ctrl.clientPeer.closed then
                enqueuePeerPacket(ctrl.clientPeer, {
                    t = "battle_help_res",
                    reqId = pkt.reqId,
                    fromId = ctrl.playerId,
                    toId = pkt.fromId,
                    data = snap,
                })
                flushPeerWrites(ctrl.clientPeer)
            end
        elseif t == "battle_help_res" then
            applyBattleHelpResponse(pkt)
        end
    end

    function ctrl.enterHostCoopSaveMode(saveMode)
        local modeChoice = tostring(saveMode or "coop_separate")
        if modeChoice ~= "import_offline" and modeChoice ~= "coop_new" then
            modeChoice = "coop_separate"
        end
        ctrl.hostSaveMode = modeChoice

        if M.isInOfflineGame() then
            M.parkOfflineSave(ModAPI, "host")
        end

        local activeBundle = nil
        if modeChoice == "import_offline" then
            local offB = M.loadOfflineParkedBundle(ModAPI)
            if offB then
                M.applySaveBundleToLocal(ModAPI, ctrl, offB, true)
                offB.playerId = ctrl.playerId
                offB.playerName = ctrl.playerName
                offB.seq = ctrl.saveSeq
                activeBundle = offB
                M.saveCoopHostBundle(ModAPI, offB)
            else
                activeBundle = M.captureLocalSaveBundle(ModAPI, ctrl.playerId, ctrl.playerName, ctrl.saveSeq, false)
                if activeBundle then
                    M.saveCoopHostBundle(ModAPI, activeBundle)
                end
            end
        elseif modeChoice == "coop_new" then
            activeBundle = M.startFreshCoopCharacter(ModAPI, ctrl, "normal")
            if activeBundle then
                M.saveCoopHostBundle(ModAPI, activeBundle)
            end
        else
            local existingCoop = M.loadCoopHostBundle(ModAPI)
            if existingCoop then
                local okApp = M.applySaveBundleToLocal(ModAPI, ctrl, existingCoop, true)
                if okApp then
                    activeBundle = existingCoop
                    activeBundle.playerId = ctrl.playerId
                    activeBundle.playerName = ctrl.playerName
                end
            end
            if not activeBundle then
                activeBundle = M.startFreshCoopCharacter(ModAPI, ctrl, "normal")
                if activeBundle then
                    M.saveCoopHostBundle(ModAPI, activeBundle)
                end
            end
        end

        if activeBundle then
            M.saveBundleToHostVault(ModAPI, activeBundle, M.hashPin(ctrl.playerId, ctrl.pin), true)
        end
        if M.hasActiveOfflineParked(ModAPI) then
            ctrl.coopSessionActive = true
        end
        return activeBundle ~= nil
    end

    function ctrl.requestImportOfflineSave()
        if ctrl.mode ~= "client" or not ctrl.clientPeer or ctrl.clientPeer.closed then
            ctrl.setStatus(M.tr("Join a friend's room first.", "Hãy vào phòng của bạn bè trước."), true)
            return false, "not connected"
        end
        local hasParked, meta = M.hasActiveOfflineParked(ModAPI)
        if not hasParked or type(meta) ~= "table" then
            ctrl.setStatus(M.tr("No Offline Save available to import.", "Không tìm thấy Save Offline để đưa vào."), true)
            return false, "no parked offline save"
        end
        if ctrl.importReqState == "pending" then
            ctrl.setStatus(M.tr("Already waiting for Host to review your request.", "Đang chờ Chủ phòng duyệt yêu cầu của bạn."), false)
            return false, "pending"
        end
        ctrl.importReqState = "pending"
        ctrl.importDecisionNote = ""
        enqueuePeerPacket(ctrl.clientPeer, {
            t = "save_import_req",
            reqId = sformat("imp_%d_%d", os.time(), ctrl.saveSeq),
            summary = {
                level = tonumber(meta.level) or 1,
                hp = tonumber(meta.hp) or 100,
                transport = tostring(meta.transport or "On Foot"),
                itemStacks = tonumber(meta.itemStacks) or 0,
                totalBytes = tonumber(meta.totalBytes) or 0,
            },
        })
        flushPeerWrites(ctrl.clientPeer)
        if ctrl.isRelaySession then
            ctrl.relayUrgent = true
        end
        ctrl.setStatus(M.tr(
            "Requested Host permission to bring your Offline Save into this room...",
            "Đã gửi yêu cầu đưa Save Offline vào phòng. Đang chờ Chủ phòng đồng ý..."
        ), false)
        return true, nil
    end

    function ctrl.respondOfflineSaveImport(targetPlayerId, acceptBool)
        if ctrl.mode ~= "host" then
            return false, "host only"
        end
        local want = M.sanitizeId(targetPlayerId, "")
        local req = removePendingImportRequest(want)
        local peer = findPeerByPlayerId(want)
        if not peer then
            ctrl.setStatus(M.tr("That player already left the room.", "Người chơi đó đã rời phòng."), true)
            notifyUi("state")
            return false, "peer offline"
        end
        local reqId = (req and req.reqId) or sformat("imp_%d", os.time())
        if acceptBool == true then
            peer.approvedOfflineImport = true
            enqueuePeerPacket(peer, {
                t = "save_import_decision",
                reqId = reqId,
                accepted = true,
                hostName = ctrl.playerName,
            })
            flushPeerWrites(peer)
            local msg = sformat(M.tr("Accepted %s's Offline Save. Syncing...", "Đã chấp nhận Save Offline của %s. Đang đồng bộ..."), peer.playerName)
            ctrl.appendChatEntry({ channel = "common", sender = "SYSTEM", text = msg, system = true })
            ctrl.setStatus(msg, false)
        else
            peer.approvedOfflineImport = false
            enqueuePeerPacket(peer, {
                t = "save_import_decision",
                reqId = reqId,
                accepted = false,
                hostName = ctrl.playerName,
            })
            flushPeerWrites(peer)
            local msg = sformat(M.tr("Declined %s's Offline Save import request.", "Đã từ chối yêu cầu nhập Save Offline của %s."), peer.playerName)
            ctrl.appendChatEntry({ channel = "common", sender = "SYSTEM", text = msg, system = true })
            ctrl.setStatus(msg, false)
        end
        if ctrl.isRelaySession then
            ctrl.relayUrgent = true
        end
        notifyUi("state")
        return true, nil
    end

    function ctrl.stopAll(customMsg, isErr)
        if ctrl.coopSessionActive then
            if ctrl.mode == "host" and M.isInOfflineGame() then
                local lastCoop = M.captureLocalSaveBundle(ModAPI, ctrl.playerId, ctrl.playerName, ctrl.saveSeq, false)
                if lastCoop then
                    M.saveCoopHostBundle(ModAPI, lastCoop)
                    M.saveBundleToHostVault(ModAPI, lastCoop, M.hashPin(ctrl.playerId, ctrl.pin), false)
                end
            end
            M.restoreOfflineParkedSave(ModAPI, ctrl)
            ctrl.coopSessionActive = false
        end
        ctrl.pendingImportRequests = {}
        ctrl.importReqState = "idle"
        ctrl.importDecisionNote = ""
        if ctrl.isRelaySession and ctrl.roomCode ~= "" then
            local closePayload = { roomCode = ctrl.roomCode }
            if ctrl.relayHostToken then
                closePayload.hostToken = ctrl.relayHostToken
            elseif ctrl.relayPeerId and ctrl.relayPeerToken then
                closePayload.peerId = ctrl.relayPeerId
                closePayload.peerToken = ctrl.relayPeerToken
            end
            if closePayload.hostToken or closePayload.peerToken then
                pcall(M.httpJsonRequest, "POST", M.normalizeRelayUrl(ctrl.relayUrl) .. "/v1/close", closePayload, function() end)
            end
        end
        for i = #ctrl.loopbackPeers, 1, -1 do
            local lp = ctrl.loopbackPeers[i]
            if lp.peer and lp.peer.sock then pcall(function() lp.peer.sock:close() end) end
            ctrl.loopbackPeers[i] = nil
        end
        for i = #ctrl.hostPeers, 1, -1 do
            local hp = ctrl.hostPeers[i]
            if hp.sock then pcall(function() hp.sock:close() end) end
            ctrl.hostPeers[i] = nil
        end
        if ctrl.hostServer then
            pcall(function() ctrl.hostServer:close() end)
            ctrl.hostServer = nil
        end
        if ctrl.hostUdp then
            pcall(function() ctrl.hostUdp:close() end)
            ctrl.hostUdp = nil
        end
        if ctrl.clientPeer and ctrl.clientPeer.sock then
            pcall(function() ctrl.clientPeer.sock:close() end)
        end
        ctrl.clientPeer = nil
        ctrl.clientConnecting = false
        ctrl.clientHostInfo = nil
        ctrl.isRelaySession = false
        ctrl.relayOpening = false
        ctrl.relayInFlight = false
        ctrl.relayUrgent = false
        ctrl.relayHostToken = nil
        ctrl.relayPeerId = nil
        ctrl.relayPeerToken = nil
        ctrl.relayCloseQueue = {}
        ctrl.relayFailStreak = 0
        ctrl.mode = "idle"
        ctrl.squadRoster = {}
        ctrl.lastRosterIdsSig = ""
        ctrl.saveDirty = false
        ctrl.lastSentTelem = nil
        ctrl.lastHostRosterSig = ""
        ctrl.pendingBattleCallbacks = {}
        local ad = ctrl.getActiveAdapter()
        ctrl.localIp = (ad and ad.ip) or "127.0.0.1"
        ctrl.roomCode = M.encodeRoomCode(ctrl.localIp, ctrl.tcpPort) or ""
        notifyRoster()
        ctrl.setStatus(customMsg or M.tr("Disconnected from room.", "Đã ngắt kết nối phòng."), isErr == true)
    end

    function ctrl.startHost(portOverride, hostSaveMode)
        if not socketLib then
            ctrl.setStatus("Network socket library unavailable.", true)
            return false, "no socket"
        end
        ctrl.stopAll("Starting room...", false)
        local port = clamp(floor(tonumber(portOverride) or ctrl.tcpPort), 1024, 65534)
        local srv, errS = socketLib.tcp()
        if not srv then
            ctrl.setStatus("Could not create room socket: " .. tostring(errS), true)
            return false, errS
        end
        pcall(function() srv:setoption("reuseaddr", true) end)
        local okBind, errBind = srv:bind("0.0.0.0", port)
        if not okBind then
            pcall(function() srv:close() end)
            ctrl.setStatus(sformat("Port %d is busy (%s). Change port in Settings.", port, tostring(errBind)), true)
            return false, errBind
        end
        local okListen, errListen = srv:listen(M.MAX_PEERS)
        if not okListen then
            pcall(function() srv:close() end)
            ctrl.setStatus("Could not listen on port: " .. tostring(errListen), true)
            return false, errListen
        end
        srv:settimeout(0)

        ctrl.tcpPort = port
        ctrl.hostServer = srv
        ctrl.mode = "host"
        ctrl.isRelaySession = false
        local activeAd = ctrl.refreshAdapters(true)
        ctrl.localIp = (activeAd and activeAd.ip) or M.detectLocalLanIp()
        ctrl.roomCode = M.encodeRoomCode(ctrl.localIp, ctrl.tcpPort) or ""
        ctrl.hostParcels = M.loadHostParcels(ModAPI)
        ctrl.parcelSeq = #ctrl.hostParcels + 1

        if type(socketLib.udp) == "function" then
            local okU, udp = pcall(socketLib.udp)
            if okU and udp then
                pcall(function() udp:settimeout(0) end)
                local udpPort = (port == M.DEFAULT_TCP_PORT) and M.DEFAULT_UDP_PORT or (port + 1)
                local okUb = pcall(function() return udp:setsockname("0.0.0.0", udpPort) end)
                if okUb then
                    pcall(function() udp:setoption("broadcast", true) end)
                    ctrl.hostUdp = udp
                else
                    pcall(function() udp:close() end)
                end
            end
        end

        ctrl.enterHostCoopSaveMode(hostSaveMode)
        M.invalidateModManifest()

        ctrl.persistConfig()
        rebuildHostRosterAndBroadcast(true)
        notifyParcels(false)
        local adLabel = (activeAd and (M.isVietnamese() and activeAd.labelVi or activeAd.labelEn)) or "Wi-Fi / LAN"
        ctrl.appendChatEntry({
            channel = "common",
            sender = "SYSTEM",
            text = M.isVietnamese()
                and sformat("Phòng '%s' đã mở (%s)! Mã phòng: %s", ctrl.roomName, adLabel, ctrl.roomCode)
                or sformat("Room '%s' is live (%s)! Share Room Code: %s", ctrl.roomName, adLabel, ctrl.roomCode),
            system = true,
        })
        ctrl.setStatus(M.isVietnamese()
            and sformat("Đang mở phòng (%s). Mã phòng: %s", adLabel, ctrl.roomCode)
            or sformat("Hosting room (%s). Share Code: %s", adLabel, ctrl.roomCode), false)
        return true, nil
    end

    function ctrl.startOnlineHost(relayUrlOverride, hostSaveMode)
        if relayUrlOverride and relayUrlOverride ~= "" then
            ctrl.relayUrl = M.normalizeRelayUrl(relayUrlOverride)
        else
            ctrl.relayUrl = M.normalizeRelayUrl(ctrl.relayUrl)
        end
        ctrl.stopAll(M.tr("Opening Online Room (4G / Internet)...", "Đang mở Phòng Online Xuyên Mạng (4G / Internet)..."), false)
        ctrl.mode = "host"
        ctrl.isRelaySession = true
        ctrl.relayOpening = true
        ctrl.roomCode = "..."
        ctrl.hostParcels = M.loadHostParcels(ModAPI)
        ctrl.parcelSeq = #ctrl.hostParcels + 1

        ctrl.enterHostCoopSaveMode(hostSaveMode)
        M.invalidateModManifest()
        ctrl.persistConfig()
        rebuildHostRosterAndBroadcast(true)
        notifyParcels(false)

        local man = M.buildModManifest(ModAPI)
        local openReq = {
            roomName = ctrl.roomName,
            hostName = ctrl.playerName,
            modHash = ssub(man.hash, 1, 12),
            modCount = man.gameplayModCount or #man.entries,
            worldId = man.worldId,
            gameVersion = man.gameVersion,
            hasPassword = (ctrl.roomPassword ~= ""),
            isPublic = true,
        }
        local sessionRef = {}
        ctrl._relaySessionRef = sessionRef
        M.httpJsonRequest("POST", ctrl.relayUrl .. "/v1/host_open", openReq, function(ok, errOrCode, res)
            if ctrl._relaySessionRef ~= sessionRef or ctrl.mode ~= "host" or not ctrl.isRelaySession then
                return
            end
            ctrl.relayOpening = false
            if not ok or type(res) ~= "table" or type(res.roomCode) ~= "string" or type(res.hostToken) ~= "string" then
                ctrl.stopAll(M.describeRelayError(errOrCode), true)
                return
            end
            ctrl.roomCode = res.roomCode
            ctrl.relayHostToken = res.hostToken
            ctrl.relayHotUntil = nowClock() + 3.0
            ctrl.lastRelaySyncAt = 0
            ctrl.appendChatEntry({
                channel = "common",
                sender = "SYSTEM",
                text = M.isVietnamese()
                    and sformat("Phòng Online 4G/Internet '%s' đã mở! Mã Online 7 ký tự: %s", ctrl.roomName, ctrl.roomCode)
                    or sformat("Online 4G/Internet Room '%s' is live! 7-char Online Code: %s", ctrl.roomName, ctrl.roomCode),
                system = true,
            })
            ctrl.setStatus(M.isVietnamese()
                and sformat("Phòng Online 4G/Wi-Fi đang mở! Gửi Mã Online: %s", ctrl.roomCode)
                or sformat("Online 4G/Wi-Fi Room live! Share Online Code: %s", ctrl.roomCode), false)
            notifyUi()
        end)
        return true, nil
    end

    function ctrl.connectOnlineRelay(rawCode, relayUrlOverride)
        local isR, formattedCode = M.isOnlineRelayCode(rawCode)
        if not isR then
            ctrl.setStatus(M.tr("Invalid 7-character Online Room Code.", "Mã Phòng Online 7 ký tự không hợp lệ."), true)
            return false, "invalid online code"
        end
        if relayUrlOverride and relayUrlOverride ~= "" then
            ctrl.relayUrl = M.normalizeRelayUrl(relayUrlOverride)
        else
            ctrl.relayUrl = M.normalizeRelayUrl(ctrl.relayUrl)
        end
        ctrl.connectInput = formattedCode
        ctrl.stopAll(M.tr("Joining Online Room ", "Đang vào Phòng Online ") .. formattedCode .. "...", false)
        M.invalidateModManifest()

        ctrl.mode = "client"
        ctrl.isRelaySession = true
        ctrl.clientConnecting = true
        ctrl.clientConnectDeadline = nowClock() + 12.0
        ctrl.roomCode = formattedCode
        ctrl.persistConfig()

        local man = M.buildModManifest(ModAPI)
        local telem = M.readLocalTelemetry(ctrl.playerId, ctrl.playerName)
        ctrl.lastSentTelem = telem
        ctrl.lastSentTelemAt = nowClock()
        local helloPkt = {
            t = "hello",
            proto = M.PROTOCOL_VERSION,
            playerId = ctrl.playerId,
            playerName = ctrl.playerName,
            pinHash = M.hashPin(ctrl.playerId, ctrl.pin),
            roomPassHash = M.hashRoomPassword(ctrl.roomPassword),
            mods = man.entries,
            manifest = man,
            telemetry = telem,
        }

        local sessionRef = {}
        ctrl._relaySessionRef = sessionRef
        M.httpJsonRequest("POST", ctrl.relayUrl .. "/v1/peer_join", {
            roomCode = formattedCode,
            outbox = { helloPkt },
        }, function(ok, errOrCode, res)
            if ctrl._relaySessionRef ~= sessionRef or ctrl.mode ~= "client" or not ctrl.isRelaySession then
                return
            end
            if not ok or type(res) ~= "table" or type(res.peerId) ~= "string" or type(res.peerToken) ~= "string" then
                ctrl.stopAll(M.tr("Could not join Online Room: ", "Không thể vào Phòng Online: ") .. M.describeRelayError(errOrCode), true)
                return
            end
            ctrl.relayPeerId = res.peerId
            ctrl.relayPeerToken = res.peerToken
            ctrl.clientConnecting = false
            ctrl.clientPeer = createRelayPeer(res.peerId, function()
                ctrl.relayUrgent = true
            end)
            ctrl.relayUrgent = true
            ctrl.relayHotUntil = nowClock() + 3.5
            ctrl.lastRelaySyncAt = 0
            notifyUi()
        end)
        return true, nil
    end

    function ctrl.buildShareableInvite()
        return M.formatShareableInvite(ctrl.roomCode, ctrl.relayUrl, ctrl.isRelaySession)
    end

    function ctrl.connectToHost(endpointStr)
        local rawTarget = tostring(endpointStr or ctrl.connectInput or "")
        local smart = M.parseSmartInvite(rawTarget)
        if smart.kind == "relay_invite" then
            return ctrl.connectOnlineRelay(smart.roomCode, smart.relayUrl)
        elseif smart.kind == "relay_url_only" then
            ctrl.relayUrl = smart.relayUrl
            ctrl.connectInput = ""
            ctrl.persistConfig()
            ctrl.setStatus(M.tr(
                "Saved custom 4G Server (" .. smart.relayUrl .. ")! Now enter the 7-letter Code or tap OPEN 4G ROOM.",
                "Đã lưu Máy chủ 4G riêng (" .. smart.relayUrl .. ")! Giờ hãy nhập Mã 7 ký tự hoặc bấm MỞ PHÒNG ONLINE."
            ), false)
            return true, nil
        elseif smart.kind == "relay_code" then
            return ctrl.connectOnlineRelay(smart.roomCode)
        end
        if not socketLib then
            ctrl.setStatus("Network socket library unavailable.", true)
            return false, "no socket"
        end
        local ip, port, parseErr = M.parseEndpoint(rawTarget, ctrl.tcpPort)
        if not ip then
            ctrl.setStatus(tostring(parseErr), true)
            return false, parseErr
        end
        ctrl.connectInput = tostring(endpointStr or (ip .. ":" .. tostring(port)))
        ctrl.stopAll("Joining friend's room...", false)
        M.invalidateModManifest()

        local sock, errC = socketLib.tcp()
        if not sock then
            ctrl.setStatus("Socket error: " .. tostring(errC), true)
            return false, errC
        end
        sock:settimeout(0)
        local okConn, connErr = sock:connect(ip, port)
        if not okConn and not isTransientSocketErr(connErr, { createdAt = nowClock() }) then
            pcall(function() sock:close() end)
            ctrl.setStatus("Could not reach room (" .. tostring(connErr) .. ")", true)
            return false, connErr
        end

        ctrl.mode = "client"
        ctrl.isRelaySession = false
        ctrl.clientPeer = createStreamPeer(sock, ip, port, not okConn)
        ctrl.clientConnecting = (not okConn)
        ctrl.clientConnectDeadline = nowClock() + 4.5
        ctrl.persistConfig()

        local man = M.buildModManifest(ModAPI)
        local telem = M.readLocalTelemetry(ctrl.playerId, ctrl.playerName)
        ctrl.lastSentTelem = telem
        ctrl.lastSentTelemAt = nowClock()
        enqueuePeerPacket(ctrl.clientPeer, {
            t = "hello",
            proto = M.PROTOCOL_VERSION,
            playerId = ctrl.playerId,
            playerName = ctrl.playerName,
            pinHash = M.hashPin(ctrl.playerId, ctrl.pin),
            roomPassHash = M.hashRoomPassword(ctrl.roomPassword),
            mods = man.entries,
            manifest = man,
            telemetry = telem,
        })
        if not ctrl.clientConnecting then
            flushPeerWrites(ctrl.clientPeer)
        end
        return true, nil
    end

    function ctrl.scanLanRooms()
        if not socketLib or type(socketLib.udp) ~= "function" then return false end
        if not ctrl.scanUdp then
            local okU, u = pcall(socketLib.udp)
            if okU and u then
                pcall(function() u:settimeout(0) end)
                pcall(function() u:setsockname("0.0.0.0", 0) end)
                pcall(function() u:setoption("broadcast", true) end)
                ctrl.scanUdp = u
            end
        end
        if not ctrl.scanUdp then return false end
        local probe = jsonLib and jsonLib.encode({ magic = M.DISCOVER_MAGIC }) or M.DISCOVER_MAGIC
        local targets = { "255.255.255.255", "127.0.0.1" }
        local a, b, c = tostring(ctrl.localIp or ""):match("^(%d+)%.(%d+)%.(%d+)%.%d+$")
        if a and b and c then
            targets[#targets + 1] = sformat("%s.%s.%s.255", a, b, c)
        end
        local ports = { M.DEFAULT_UDP_PORT }
        if ctrl.tcpPort ~= M.DEFAULT_TCP_PORT then
            ports[#ports + 1] = ctrl.tcpPort + 1
        end
        for _, ip in ipairs(targets) do
            for _, up in ipairs(ports) do
                pcall(function() ctrl.scanUdp:sendto(probe, ip, up) end)
            end
        end
        ctrl.lastScanAt = nowClock()
        return true
    end

    function ctrl.onLocalGameSaved()
        if ctrl.mode == "idle" or not ctrl.autoSyncSaves or ctrl.suppressAutoPush then
            return false
        end
        ctrl.saveDirty = true
        return true
    end

    function ctrl.pushSaveToHost(skipGameFlush, isQuietBackground)
        if ctrl.suppressAutoPush then return false, "suppressed" end
        ctrl.saveDirty = false
        ctrl.lastAutoSavePushAt = nowClock()
        local bundle, errB = M.captureLocalSaveBundle(ModAPI, ctrl.playerId, ctrl.playerName, ctrl.saveSeq, skipGameFlush == true)
        if not bundle then
            if not isQuietBackground then
                ctrl.setStatus("Could not save yet: " .. tostring(errB), true)
            end
            return false, errB
        end
        if ctrl.mode == "host" then
            M.saveCoopHostBundle(ModAPI, bundle)
            local okS, metaOrErr = M.saveBundleToHostVault(ModAPI, bundle, M.hashPin(ctrl.playerId, ctrl.pin), false)
            if okS then
                ctrl.saveSeq = metaOrErr.seq + 1
                ctrl.persistConfig()
                rebuildHostRosterAndBroadcast(true)
                if not isQuietBackground then
                    ctrl.setStatus(M.tr("Progress saved on Host.", "Đã lưu tiến trình trên Chủ phòng."), false)
                end
                return true, metaOrErr
            end
            ctrl.setStatus("Save error: " .. tostring(metaOrErr), true)
            return false, metaOrErr
        elseif ctrl.mode == "client" and ctrl.clientPeer and not ctrl.clientPeer.closed then
            enqueuePeerPacket(ctrl.clientPeer, { t = "save_push", bundle = bundle })
            flushPeerWrites(ctrl.clientPeer)
            if not isQuietBackground then
                ctrl.setStatus(M.tr("Saving progress to Host...", "Đang đồng bộ lưu về Chủ phòng..."), false)
            end
            return true, nil
        end
        if not isQuietBackground then
            ctrl.setStatus(M.tr("Host or join a room first.", "Hãy mở phòng hoặc vào phòng trước."), true)
        end
        return false, "not connected"
    end

    function ctrl.pullSaveFromHost(targetPlayerId)
        local pid = M.sanitizeId(targetPlayerId or ctrl.playerId, ctrl.playerId)
        if ctrl.mode == "host" then
            local bundle, errL = M.loadBundleFromHostVault(ModAPI, pid)
            if not bundle then
                ctrl.setStatus("Load error: " .. tostring(errL), true)
                return false, errL
            end
            local okA, errA = M.applySaveBundleToLocal(ModAPI, ctrl, bundle, false)
            if not okA then
                ctrl.setStatus("Restore error: " .. tostring(errA), true)
                return false, errA
            end
            ctrl.setStatus("Restored saved survivor '" .. pid .. "'.", false)
            return true, bundle
        elseif ctrl.mode == "client" and ctrl.clientPeer and not ctrl.clientPeer.closed then
            enqueuePeerPacket(ctrl.clientPeer, { t = "save_pull_req" })
            flushPeerWrites(ctrl.clientPeer)
            ctrl.setStatus("Loading your survivor from Host...", false)
            return true, nil
        end
        ctrl.setStatus("Not connected to a room.", true)
        return false, "not connected"
    end

    -- Unrestricted multi-channel & whisper chat (0 cooldown, no level gate, up to 4096 bytes)
    function ctrl.sendChat(text, channelOverride)
        local raw = sgsub(tostring(text or ""), "^[\r\n]+", "")
        raw = sgsub(raw, "[\r\n]+$", "")
        if raw == "" then return false end
        raw = ssub(raw, 1, M.MAX_CHAT_TEXT_BYTES)

        local whisperTarget, body = M.parseWhisperPrefix(raw)
        local ch = whisperTarget and "personal" or tostring(channelOverride or "common")
        local finalBody = whisperTarget and body or raw

        if ctrl.mode == "host" then
            local line = ctrl.appendChatEntry({
                channel = ch,
                senderId = ctrl.playerId,
                sender = ctrl.playerName,
                targetName = whisperTarget,
                text = finalBody,
                isHost = true,
                system = false,
            })
            broadcastFromHost({
                t = "chat",
                id = line.id,
                at = line.at,
                channel = line.channel,
                senderId = line.senderId,
                sender = line.sender,
                targetName = line.targetName,
                text = line.text,
            }, nil)
            return true
        elseif ctrl.mode == "client" and ctrl.clientPeer and not ctrl.clientPeer.closed then
            enqueuePeerPacket(ctrl.clientPeer, {
                t = "chat",
                channel = ch,
                targetName = whisperTarget,
                text = finalBody,
            })
            flushPeerWrites(ctrl.clientPeer)
            return true
        end
        ctrl.setStatus("Host or join a room first to chat with friends.", true)
        return false
    end

    -- Sends ALL items currently on the local ground droplist as one parcel (exact Day R Online mechanic, zero bans!)
    function ctrl.sendGroundParcel(toPlayerId)
        local toId = M.sanitizeId(toPlayerId, "")
        if toId == "" or toId == ctrl.playerId then
            ctrl.setStatus("Choose a friend to receive the parcel.", true)
            return false, "invalid recipient"
        end
        if ctrl.mode ~= "host" and not (ctrl.mode == "client" and ctrl.clientPeer and not ctrl.clientPeer.closed) then
            ctrl.setStatus("Join or host a LAN room before sending parcels.", true)
            return false, "not connected"
        end
        local items, errCollect = M.collectAndClearLocalDroplist()
        if not items then
            ctrl.setStatus(tostring(errCollect), true)
            return false, errCollect
        end
        if _G.main and _G.main.character and type(_G.main.character.get) == "function" and type(_G.main.character.edit) == "function" then
            pcall(function()
                local prev = tonumber(_G.main.character:get("statistics", "giftSent")) or 0
                _G.main.character:edit({ "statistics", "giftSent" }, prev + 1)
            end)
        end
        if ctrl.mode == "host" then
            local entry = storeAndDeliverHostParcel(ctrl.playerId, ctrl.playerName, toId, items)
            local summary = M.describeParcelSummary(entry)
            ctrl.setStatus(M.tr("Parcel sent: ", "Đã gửi bưu kiện: ") .. summary, false)
            ctrl.pushToast(M.tr("Sent parcel: ", "Đã gửi: ") .. summary, 3.2)
            return true, entry
        else
            enqueuePeerPacket(ctrl.clientPeer, {
                t = "parcel_send",
                parcel = {
                    toId = toId,
                    items = items,
                    itemId = items[1].id,
                    itemName = items[1].name,
                    qty = items[1].qty,
                },
            })
            flushPeerWrites(ctrl.clientPeer)
            local summary = M.describeParcelSummary({ items = items })
            ctrl.setStatus(M.tr("Parcel sent: ", "Đã gửi bưu kiện: ") .. summary, false)
            ctrl.pushToast(M.tr("Sent parcel: ", "Đã gửi: ") .. summary, 3.2)
            return true, nil
        end
    end

    -- Sends a specific item stack directly from inventory (Quick Parcel helper)
    function ctrl.sendParcel(toPlayerId, itemId, qty)
        local toId = M.sanitizeId(toPlayerId, "")
        qty = clamp(floor(tonumber(qty) or 1), 1, 9999999)
        if toId == "" or toId == ctrl.playerId then
            ctrl.setStatus("Choose a connected friend first.", true)
            return false, "invalid recipient"
        end
        if ctrl.mode ~= "host" and not (ctrl.mode == "client" and ctrl.clientPeer and not ctrl.clientPeer.closed) then
            ctrl.setStatus("Host or join a room before sending parcels.", true)
            return false, "not connected"
        end

        local okDed, errDed = M.deductInventoryItem(itemId, qty)
        if not okDed then
            ctrl.setStatus(tostring(errDed), true)
            return false, errDed
        end

        local itemName = M.resolveItemNameById(itemId)
        local items = { { id = itemId, name = itemName, qty = qty } }
        if ctrl.mode == "host" then
            local entry = storeAndDeliverHostParcel(ctrl.playerId, ctrl.playerName, toId, items)
            ctrl.setStatus(sformat("Sent %dx %s parcel.", qty, itemName), false)
            return true, entry
        else
            enqueuePeerPacket(ctrl.clientPeer, {
                t = "parcel_send",
                parcel = { toId = toId, items = items, itemId = itemId, itemName = itemName, qty = qty },
            })
            flushPeerWrites(ctrl.clientPeer)
            ctrl.setStatus(sformat("Sent %dx %s parcel.", qty, itemName), false)
            return true, nil
        end
    end

    function ctrl.claimParcel(parcelId, preferGroundDrop)
        local preferDrop = (preferGroundDrop == true)
        if ctrl.mode == "host" then
            local granted = nil
            for i = 1, #ctrl.hostParcels do
                local p = ctrl.hostParcels[i]
                if p.parcelId == parcelId and not p.claimed and not p.deleted and p.toId == ctrl.playerId then
                    local okG, errG = M.grantParcelItems(p, preferDrop)
                    if not okG then
                        ctrl.setStatus("Claim failed: " .. tostring(errG), true)
                        return false, errG
                    end
                    p.claimed = true
                    p.claimedAt = os.time()
                    granted = p
                    break
                end
            end
            if granted then
                M.saveHostParcels(ModAPI, ctrl.hostParcels)
                ctrl.inboxParcels = buildParcelsFor(ctrl.playerId)
                local summary = M.describeParcelSummary(granted)
                ctrl.setStatus(M.tr("Received parcel from ", "Đã nhận bưu kiện từ ") .. tostring(granted.fromName) .. ": " .. summary, false)
                notifyParcels(false)
                return true, granted
            end
            ctrl.setStatus("Parcel already claimed or not found.", true)
            return false, "not found"
        elseif ctrl.mode == "client" and ctrl.clientPeer and not ctrl.clientPeer.closed then
            enqueuePeerPacket(ctrl.clientPeer, {
                t = "parcel_claim_req",
                parcelId = parcelId,
                preferDrop = preferDrop,
            })
            flushPeerWrites(ctrl.clientPeer)
            return true, nil
        end
        return false, "not connected"
    end

    function ctrl.deleteParcel(parcelId)
        if ctrl.mode == "host" then
            for i = 1, #ctrl.hostParcels do
                local p = ctrl.hostParcels[i]
                if p.parcelId == parcelId and p.toId == ctrl.playerId then
                    p.deleted = true
                    p.claimed = true
                end
            end
            M.saveHostParcels(ModAPI, ctrl.hostParcels)
            ctrl.inboxParcels = buildParcelsFor(ctrl.playerId)
            notifyParcels(false)
            return true
        elseif ctrl.mode == "client" and ctrl.clientPeer and not ctrl.clientPeer.closed then
            for i = #ctrl.inboxParcels, 1, -1 do
                if ctrl.inboxParcels[i].parcelId == parcelId then
                    tremove(ctrl.inboxParcels, i)
                end
            end
            enqueuePeerPacket(ctrl.clientPeer, { t = "parcel_delete_req", parcelId = parcelId })
            flushPeerWrites(ctrl.clientPeer)
            notifyParcels(false)
            return true
        end
        return false
    end

    -- Requests a connected LAN friend's live survivor combat snapshot to spawn as ally_online in battle
    function ctrl.requestBattleAlly(targetUserId, callback)
        local tid = M.sanitizeId(targetUserId, "")
        if tid == "" or tid == ctrl.playerId then
            return false, "invalid ally target"
        end
        ctrl.battleReqSeq = ctrl.battleReqSeq + 1
        local reqId = sformat("bh_%d", ctrl.battleReqSeq)
        if type(callback) == "function" then
            ctrl.pendingBattleCallbacks[reqId] = callback
        end
        if ctrl.mode == "host" then
            local tp = findPeerByPlayerId(tid)
            if not tp then
                ctrl.pendingBattleCallbacks[reqId] = nil
                return false, "ally offline"
            end
            enqueuePeerPacket(tp, {
                t = "battle_help_req",
                reqId = reqId,
                fromId = ctrl.playerId,
                fromName = ctrl.playerName,
                toId = tid,
            })
            flushPeerWrites(tp)
            return true, reqId
        elseif ctrl.mode == "client" and ctrl.clientPeer and not ctrl.clientPeer.closed then
            enqueuePeerPacket(ctrl.clientPeer, {
                t = "battle_help_req",
                reqId = reqId,
                fromId = ctrl.playerId,
                fromName = ctrl.playerName,
                toId = tid,
            })
            flushPeerWrites(ctrl.clientPeer)
            return true, reqId
        end
        ctrl.pendingBattleCallbacks[reqId] = nil
        return false, "not connected"
    end

    -- Real TCP loopback peer client for automated multi-player verification in a single DayR.exe
    function ctrl.spawnLoopbackTestPeer(opts)
        opts = type(opts) == "table" and opts or {}
        if not socketLib then return nil, "no socket" end
        local pid = M.sanitizeId(opts.playerId or "friend_anna", "friend_anna")
        local pname = tostring(opts.playerName or "Anna")
        local pin = tostring(opts.pin or "7788")
        local port = tonumber(opts.port) or ctrl.tcpPort

        local sock, errS = socketLib.tcp()
        if not sock then return nil, errS end
        sock:settimeout(0)
        local okConn = sock:connect("127.0.0.1", port)
        local peer = createStreamPeer(sock, "127.0.0.1", port, not okConn)
        local man = M.buildModManifest(ModAPI)
        local armorId = tostring(opts.armorId or "chitin_armor")
        local weaponIds = type(opts.weaponIds) == "table" and opts.weaponIds or { "ak74", "pm" }
        local bot = {
            playerId = pid,
            playerName = pname,
            pin = pin,
            peer = peer,
            welcomed = false,
            lastPushAck = nil,
            lastPullBundle = nil,
            parcels = {},
            chatReceived = {},
            battleHelpCount = 0,
            telemetry = {
                id = pid,
                name = pname,
                x = tonumber(opts.x) or 2.88,
                y = tonumber(opts.y) or 1.50,
                level = tonumber(opts.level) or 14,
                hp = tonumber(opts.hp) or 96,
                rad = 2,
                armorId = armorId,
                armorIconId = armorId,
                transportId = "motorcycle",
                transport = tostring(opts.transport or "Motorcycle"),
                weaponIds = weaponIds,
                inGame = true,
                sig = sformat("14:96:%s:%s:motorcycle:true:%s", armorId, armorId, tconcat(weaponIds, ",")),
            },
        }
        local peerManifest = nil
        if type(opts.overrideManifest) == "table" then
            peerManifest = opts.overrideManifest
        elseif opts.overrideMods == nil then
            peerManifest = man
        end
        enqueuePeerPacket(peer, {
            t = "hello",
            proto = tonumber(opts.overrideProto) or M.PROTOCOL_VERSION,
            playerId = pid,
            playerName = pname,
            pinHash = M.hashPin(pid, pin),
            roomPassHash = M.hashRoomPassword(opts.roomPassword or ctrl.roomPassword),
            mods = opts.overrideMods or (peerManifest and peerManifest.entries) or man.entries,
            manifest = peerManifest,
            telemetry = bot.telemetry,
        })
        function bot.sendPacket(pkt)
            enqueuePeerPacket(peer, pkt)
            flushPeerWrites(peer)
        end
        ctrl.loopbackPeers[#ctrl.loopbackPeers + 1] = bot
        return bot, nil
    end

    local function tickHostUdp(now)
        if not ctrl.hostUdp or not jsonLib then return end
        local beaconStr = nil
        local function getBeacon()
            if not beaconStr then
                local man = M.getCachedModManifest(ModAPI)
                beaconStr = jsonLib.encode({
                    magic = M.BEACON_MAGIC,
                    roomName = ctrl.roomName,
                    hostName = ctrl.playerName,
                    ip = ctrl.localIp,
                    tcpPort = ctrl.tcpPort,
                    players = #ctrl.squadRoster,
                    maxPlayers = M.MAX_PEERS,
                    modHash = ssub(man.hash, 1, 12),
                    modCount = man.gameplayModCount or #man.entries,
                    worldId = man.worldId,
                    gameVersion = man.gameVersion,
                    roomCode = ctrl.roomCode,
                })
            end
            return beaconStr
        end
        for _ = 1, 8 do
            local dgram, srcIp, srcPort = ctrl.hostUdp:receivefrom()
            if not dgram then break end
            if sfind(dgram, M.DISCOVER_MAGIC, 1, true) and srcIp and srcPort then
                pcall(function() ctrl.hostUdp:sendto(getBeacon(), srcIp, tonumber(srcPort)) end)
            end
        end
        if now - ctrl.lastBeaconAt >= 1.8 then
            ctrl.lastBeaconAt = now
            local udpPort = (ctrl.tcpPort == M.DEFAULT_TCP_PORT) and M.DEFAULT_UDP_PORT or (ctrl.tcpPort + 1)
            pcall(function() ctrl.hostUdp:sendto(getBeacon(), "255.255.255.255", udpPort) end)
        end
    end

    local function tickScanUdp(now)
        if ctrl.autoScanEnabled and ctrl.mode == "idle" and (now - ctrl.lastScanAt) >= 2.2 then
            ctrl.scanLanRooms()
        end
        if not ctrl.scanUdp or not jsonLib then return end
        local changed = false
        for _ = 1, 10 do
            local dgram, srcIp = ctrl.scanUdp:receivefrom()
            if not dgram then break end
            local okJ, obj = pcall(jsonLib.decode, dgram)
            if okJ and type(obj) == "table" and obj.magic == M.BEACON_MAGIC and tonumber(obj.tcpPort) then
                local realIp = (srcIp and srcIp ~= "0.0.0.0") and srcIp or tostring(obj.ip or "127.0.0.1")
                local key = realIp .. ":" .. tostring(obj.tcpPort)
                ctrl.discoveredRooms[key] = {
                    key = key,
                    ip = realIp,
                    tcpPort = tonumber(obj.tcpPort),
                    roomName = tostring(obj.roomName or "LAN Room"),
                    hostName = tostring(obj.hostName or "Survivor"),
                    players = tonumber(obj.players) or 1,
                    maxPlayers = tonumber(obj.maxPlayers) or M.MAX_PEERS,
                    modHash = tostring(obj.modHash or ""),
                    modCount = tonumber(obj.modCount) or 0,
                    worldId = tostring(obj.worldId or "vanilla"),
                    gameVersion = tostring(obj.gameVersion or ""),
                    roomCode = M.encodeRoomCode(realIp, tonumber(obj.tcpPort)) or tostring(obj.roomCode or ""),
                    seenAt = now,
                }
                changed = true
            end
        end
        for k, rm in pairs(ctrl.discoveredRooms) do
            if now - (rm.seenAt or 0) > 10.0 then
                ctrl.discoveredRooms[k] = nil
                changed = true
            end
        end
        if changed then notifyUi() end
    end

    local function processHostPeersTick(now)
        local removedAny = false
        for i = #ctrl.hostPeers, 1, -1 do
            local p = ctrl.hostPeers[i]
            local frames = drainPeerFrames(p, 32)
            if frames then
                for f = 1, #frames do
                    handleHostPeerFrame(p, frames[f])
                end
            end
            flushPeerWrites(p)
            local authTimeout = p.isRelay and 18.0 or 6.0
            if not p.authed and (now - p.lastSeen) > authTimeout then
                p.closed = true
                if p.isRelay and p.relayPeerId then
                    ctrl.relayCloseQueue[#ctrl.relayCloseQueue + 1] = p.relayPeerId
                end
            end
            if p.closed then
                if p.sock then pcall(function() p.sock:close() end) end
                if p.authed then
                    removePendingImportRequest(p.playerId)
                    local leftName = tostring(p.playerName or p.playerId)
                    ctrl.pushToast(leftName .. M.tr(" left the room", " đã rời phòng"), 3.0)
                    ctrl.appendChatEntry({
                        channel = "common",
                        sender = "SYSTEM",
                        text = leftName .. M.tr(" left the room.", " đã rời phòng."),
                        system = true,
                    })
                end
                tremove(ctrl.hostPeers, i)
                removedAny = true
            end
        end

        if removedAny or (now - ctrl.lastSentTelemAt >= 0.25) then
            ctrl.lastSentTelemAt = now
            rebuildHostRosterAndBroadcast(removedAny)
        end
    end

    local function tickRelayHost(now)
        if ctrl.relayOpening or ctrl.relayInFlight or not ctrl.relayHostToken then
            return
        end
        local interval
        if ctrl.relayUrgent then
            interval = 0.03
            ctrl.relayHotUntil = max(ctrl.relayHotUntil or 0, now + 2.6)
        elseif now < (ctrl.relayHotUntil or 0) then
            interval = 0.22
        elseif #ctrl.hostPeers == 0 then
            interval = 1.45
        else
            interval = 0.80
        end
        if (now - ctrl.lastRelaySyncAt) < interval then
            return
        end
        ctrl.relayUrgent = false
        ctrl.relayInFlight = true
        ctrl.lastRelaySyncAt = now

        local toPeer = {}
        local closePeers = {}
        for i = 1, #ctrl.relayCloseQueue do
            closePeers[#closePeers + 1] = ctrl.relayCloseQueue[i]
        end
        ctrl.relayCloseQueue = {}

        for i = 1, #ctrl.hostPeers do
            local p = ctrl.hostPeers[i]
            if p.isRelay and p.relayPeerId then
                if #p.relayOutbox > 0 then
                    local batch = {}
                    for k = 1, #p.relayOutbox do
                        batch[k] = p.relayOutbox[k]
                    end
                    p.relayOutbox = {}
                    toPeer[p.relayPeerId] = batch
                end
                if p.closeAfterFlush then
                    closePeers[#closePeers + 1] = p.relayPeerId
                    p.closed = true
                end
            end
        end

        local sessionRef = ctrl._relaySessionRef
        M.httpJsonRequest("POST", ctrl.relayUrl .. "/v1/host_sync", {
            roomCode = ctrl.roomCode,
            hostToken = ctrl.relayHostToken,
            toPeer = toPeer,
            closePeers = closePeers,
        }, function(ok, errOrCode, res)
            ctrl.relayInFlight = false
            if ctrl._relaySessionRef ~= sessionRef or ctrl.mode ~= "host" or not ctrl.isRelaySession then
                return
            end
            if not ok or type(res) ~= "table" then
                ctrl.relayFailStreak = ctrl.relayFailStreak + 1
                if (type(res) == "table" and res.closed == true) or ctrl.relayFailStreak >= 12 then
                    ctrl.stopAll(M.tr("Online Relay connection lost: ", "Mất kết nối Phòng Online: ") .. M.describeRelayError(errOrCode), true)
                end
                return
            end
            ctrl.relayFailStreak = 0

            local gotActivity = false
            local byRelayId = {}
            for i = 1, #ctrl.hostPeers do
                local hp = ctrl.hostPeers[i]
                if hp.isRelay and hp.relayPeerId then
                    byRelayId[hp.relayPeerId] = hp
                end
            end

            if type(res.joins) == "table" then
                if #res.joins > 0 then gotActivity = true end
                for i = 1, #res.joins do
                    local pid = tostring(res.joins[i] or "")
                    if pid ~= "" and not byRelayId[pid] and #ctrl.hostPeers < M.MAX_PEERS then
                        local rp = createRelayPeer(pid, function()
                            ctrl.relayUrgent = true
                        end)
                        ctrl.hostPeers[#ctrl.hostPeers + 1] = rp
                        byRelayId[pid] = rp
                    end
                end
            end

            if type(res.fromPeer) == "table" then
                for pid, frames in pairs(res.fromPeer) do
                    gotActivity = true
                    local rp = byRelayId[tostring(pid)]
                    if not rp and #ctrl.hostPeers < M.MAX_PEERS then
                        rp = createRelayPeer(tostring(pid), function()
                            ctrl.relayUrgent = true
                        end)
                        ctrl.hostPeers[#ctrl.hostPeers + 1] = rp
                        byRelayId[tostring(pid)] = rp
                    end
                    if rp and type(frames) == "table" then
                        for f = 1, #frames do
                            local obj = frames[f]
                            if type(obj) == "table" and type(obj.t) == "string" then
                                rp.relayInbox[#rp.relayInbox + 1] = obj
                            end
                        end
                        rp.lastSeen = nowClock()
                    end
                end
            end

            if type(res.leaves) == "table" then
                if #res.leaves > 0 then gotActivity = true end
                for i = 1, #res.leaves do
                    local rp = byRelayId[tostring(res.leaves[i] or "")]
                    if rp then
                        rp.closed = true
                    end
                end
            end
            if gotActivity then
                ctrl.relayHotUntil = max(ctrl.relayHotUntil or 0, nowClock() + 2.6)
            end

            processHostPeersTick(nowClock())
        end)
    end

    local function tickRelayClient(now, cp)
        if ctrl.relayInFlight or not ctrl.relayPeerToken or not ctrl.relayPeerId then
            return
        end
        local interval
        if ctrl.relayUrgent then
            interval = 0.03
            ctrl.relayHotUntil = max(ctrl.relayHotUntil or 0, now + 2.6)
        elseif now < (ctrl.relayHotUntil or 0) then
            interval = 0.22
        else
            interval = 0.80
        end
        if (now - ctrl.lastRelaySyncAt) < interval then
            return
        end
        ctrl.relayUrgent = false
        ctrl.relayInFlight = true
        ctrl.lastRelaySyncAt = now

        local outbox = {}
        for i = 1, #cp.relayOutbox do
            outbox[i] = cp.relayOutbox[i]
        end
        cp.relayOutbox = {}

        local sessionRef = ctrl._relaySessionRef
        M.httpJsonRequest("POST", ctrl.relayUrl .. "/v1/peer_sync", {
            roomCode = ctrl.roomCode,
            peerId = ctrl.relayPeerId,
            peerToken = ctrl.relayPeerToken,
            outbox = outbox,
        }, function(ok, errOrCode, res)
            ctrl.relayInFlight = false
            if ctrl._relaySessionRef ~= sessionRef or ctrl.mode ~= "client" or not ctrl.isRelaySession then
                return
            end
            if not ok or type(res) ~= "table" then
                ctrl.relayFailStreak = ctrl.relayFailStreak + 1
                if ctrl.relayFailStreak >= 12 then
                    ctrl.stopAll(M.tr("Online Relay connection lost: ", "Mất kết nối Phòng Online: ") .. M.describeRelayError(errOrCode), true)
                end
                return
            end
            ctrl.relayFailStreak = 0

            if type(res.inbox) == "table" and #res.inbox > 0 then
                ctrl.relayHotUntil = max(ctrl.relayHotUntil or 0, nowClock() + 2.6)
                for i = 1, #res.inbox do
                    local obj = res.inbox[i]
                    if type(obj) == "table" and type(obj.t) == "string" then
                        handleClientFrame(obj)
                        if ctrl.mode ~= "client" then
                            return
                        end
                    end
                end
            end

            if res.closed == true then
                local closeMsg = (type(res.reason) == "string" and res.reason ~= "" and res.reason)
                    or M.tr("Host closed the online room.", "Chủ phòng đã đóng phòng Online.")
                ctrl.stopAll(closeMsg, true)
            end
        end)
    end

    function ctrl.tick()
        if ctrl.mode == "idle" and not ctrl.autoScanEnabled and not ctrl.toastText and not ctrl.scanUdp and #ctrl.loopbackPeers == 0 then
            return
        end
        local now = nowClock()
        if ctrl.toastText and now >= ctrl.toastExpireAt then
            ctrl.toastText = nil
            notifyUi("state")
        end
        if ctrl.saveDirty and ctrl.mode ~= "idle" and ctrl.autoSyncSaves and not ctrl.suppressAutoPush then
            local minSaveInterval = ctrl.isRelaySession and 90.0 or 45.0
            if (now - ctrl.lastAutoSavePushAt) >= minSaveInterval and M.isInOfflineGame() then
                ctrl.pushSaveToHost(true, true)
            end
        end
        tickScanUdp(now)

        -- Advance any loopback test peers
        for i = #ctrl.loopbackPeers, 1, -1 do
            local bot = ctrl.loopbackPeers[i]
            local bp = bot.peer
            if bp then
                if not bp.closed then
                    flushPeerWrites(bp)
                end
                local frames = drainPeerFrames(bp, 24) or {}
                for f = 1, #frames do
                    local pkt = frames[f]
                    if pkt.t == "welcome" then
                        bot.welcomed = true
                        bot.parcels = pkt.parcels or {}
                    elseif pkt.t == "reject" then
                        bot.rejected = pkt.reason
                        bot.rejectedDiff = pkt.parityDiff
                    elseif pkt.t == "save_push_ack" then
                        bot.lastPushAck = pkt
                    elseif pkt.t == "save_import_decision" then
                        bot.lastImportDecision = pkt
                    elseif pkt.t == "save_pull_res" then
                        bot.lastPullBundle = pkt.bundle
                    elseif pkt.t == "parcels_update" then
                        bot.parcels = pkt.parcels or {}
                    elseif pkt.t == "parcel_claim_grant" then
                        bot.lastClaimGrant = pkt
                        bot.parcels = pkt.parcels or bot.parcels
                    elseif pkt.t == "chat" then
                        bot.chatReceived[#bot.chatReceived + 1] = pkt
                    elseif pkt.t == "battle_help_req" then
                        bot.battleHelpCount = bot.battleHelpCount + 1
                        local snap = {
                            name = bot.playerName,
                            hp = bot.telemetry.hp or 96,
                            armorId = bot.telemetry.armorId,
                            armorIconId = bot.telemetry.armorIconId,
                            armorDep = 0,
                            wearWeaponList = bot.telemetry.weaponIds or { "ak74" },
                            apStart = 6,
                            apRegen = 5,
                            apMax = 10,
                            speed = 3,
                            apMove = 1,
                        }
                        bot.sendPacket({
                            t = "battle_help_res",
                            reqId = pkt.reqId,
                            fromId = bot.playerId,
                            toId = pkt.fromId,
                            data = snap,
                        })
                    end
                end
            end
        end

        if ctrl.mode == "host" and ctrl.isRelaySession then
            tickRelayHost(now)
            processHostPeersTick(now)
        elseif ctrl.mode == "host" and ctrl.hostServer then
            tickHostUdp(now)
            for _ = 1, 4 do
                local clientSock = ctrl.hostServer:accept()
                if not clientSock then break end
                if #ctrl.hostPeers >= M.MAX_PEERS then
                    pcall(function() clientSock:close() end)
                else
                    local cip, cport = "peer", 0
                    pcall(function() cip, cport = clientSock:getpeername() end)
                    ctrl.hostPeers[#ctrl.hostPeers + 1] = createStreamPeer(clientSock, cip, cport)
                end
            end
            processHostPeersTick(now)
        elseif ctrl.mode == "client" and ctrl.isRelaySession then
            if ctrl.clientConnecting then
                if now > ctrl.clientConnectDeadline then
                    ctrl.stopAll(M.tr("Online Room join timed out. Check Room Code or Relay URL.", "Quá thời gian kết nối Phòng Online. Kiểm tra Mã Phòng hoặc URL Relay."), true)
                    return
                end
            elseif ctrl.clientPeer then
                local cp = ctrl.clientPeer
                if now - ctrl.lastSentTelemAt >= 0.24 then
                    local curTelem = M.readLocalTelemetry(ctrl.playerId, ctrl.playerName)
                    if M.telemetryNeedsSend(ctrl.lastSentTelem, curTelem, now, ctrl.lastSentTelemAt, 12.0) then
                        ctrl.lastSentTelem = curTelem
                        ctrl.lastSentTelemAt = now
                        enqueuePeerPacket(cp, {
                            t = "telem",
                            data = curTelem,
                        })
                    end
                end
                tickRelayClient(now, cp)
            end
        elseif ctrl.mode == "client" and ctrl.clientPeer then
            local cp = ctrl.clientPeer
            if ctrl.clientConnecting then
                if checkPeerConnectReady(cp) then
                    ctrl.clientConnecting = false
                    flushPeerWrites(cp)
                elseif cp.closed or now > ctrl.clientConnectDeadline then
                    ctrl.stopAll("Could not connect. Check the Room Code and make sure Host is open.", true)
                    return
                end
            else
                local frames = drainPeerFrames(cp, 32)
                if frames then
                    for f = 1, #frames do
                        handleClientFrame(frames[f])
                        if ctrl.mode ~= "client" then return end
                    end
                end
                if now - ctrl.lastSentTelemAt >= 0.20 then
                    local curTelem = M.readLocalTelemetry(ctrl.playerId, ctrl.playerName)
                    if M.telemetryNeedsSend(ctrl.lastSentTelem, curTelem, now, ctrl.lastSentTelemAt) then
                        ctrl.lastSentTelem = curTelem
                        ctrl.lastSentTelemAt = now
                        enqueuePeerPacket(cp, {
                            t = "telem",
                            data = curTelem,
                        })
                    end
                end
                if now - ctrl.lastPingAt >= 5.0 then
                    ctrl.lastPingAt = now
                    enqueuePeerPacket(cp, { t = "ping", ts = now })
                end
                flushPeerWrites(cp)
                if cp.closed then
                    ctrl.stopAll("Host closed the room or connection dropped.", true)
                end
            end
        end
    end

    function ctrl.onBattleRoundBegin(ev)
        if ctrl.mode == "idle" or #ctrl.squadRoster < 2 then return end
        local unit = ev and ev.unit
        if type(unit) ~= "table" or unit.isEnemy == true then return end
        local unitId = tostring(unit.id or unit.unitId or "")
        if unitId ~= "hero" and unit.isHero ~= true and unit.team ~= 1 then return end
        local now = nowClock()
        if now - ctrl.lastCombatAidRound < 12.0 then return end
        ctrl.lastCombatAidRound = now
        local mainTbl = _G.main
        if type(mainTbl) == "table" and type(mainTbl.character) == "table" and type(mainTbl.character.changeStat) == "function" then
            pcall(mainTbl.character.changeStat, mainTbl.character, "hp", 3)
        end
    end

    return ctrl
end

return M
