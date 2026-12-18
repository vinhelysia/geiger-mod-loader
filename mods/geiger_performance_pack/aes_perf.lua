-- Table-driven AES-256-CBC for the PC runtime's pure-Lua plugin.openssl shim.
-- The shim XORs one byte per C call through a wrapper closure, so every autosave
-- (34 KB encrypted on a heavy mod set) blocks the main thread for ~140 ms.
-- This module computes the same bytes with 32-bit T-tables and native plugin.bit.
-- It installs only over the PC shim, only after a self-test against the shim, and
-- any runtime error falls back to the shim for the rest of the session.
-- Encrypt additionally uses plugin.geiger_native.aes256_cbc_encrypt when present
-- and byte-identical to the shim on lengths 0,1,15,16,17 and to the self-tested
-- T-table path on 4096 and 16384.

return function(ModAPI, logPerf)
    local okBit, bit = pcall(require, "plugin.bit")
    if not okBit or type(bit) ~= "table" or type(bit.bxor) ~= "function" then
        return nil, "no_plugin_bit"
    end
    local bxor = bit.bxor
    local okVar, v7 = pcall(bxor, 1, 2, 4, 8, 16)
    if not okVar or v7 ~= 31 or bxor(0xFFFFFFFF, 0) ~= -1 then
        return nil, "plugin_bit_semantics"
    end

    if type(package.preload) ~= "table" or type(package.preload["plugin.openssl"]) ~= "function" then
        return nil, "no_pc_shim"
    end
    local okO, ossl = pcall(require, "plugin.openssl")
    if not okO or type(ossl) ~= "table" or type(ossl.get_cipher) ~= "function" then
        return nil, "no_openssl_module"
    end
    local okC, cipher = pcall(ossl.get_cipher, "aes-256-cbc")
    if not okC or type(cipher) ~= "table" or type(cipher.encrypt) ~= "function" or type(cipher.decrypt) ~= "function" then
        return nil, "no_cipher_table"
    end
    if rawget(cipher, "_geigerFastAes") then
        return "already_active"
    end
    local info = debug.getinfo(cipher.encrypt, "S")
    if not info or not tostring(info.source):find("plugin_openssl_compat", 1, true) then
        return nil, "not_pc_shim"
    end

    local origEncrypt, origDecrypt = cipher.encrypt, cipher.decrypt
    local sbyte, schar, ssub, srep, tconcat = string.byte, string.char, string.sub, string.rep, table.concat

    -- GF(2^8) helpers on plain numbers (table build only).
    local function xor8(a, b) return bxor(a, b) % 256 end
    local function xtime(x)
        x = x * 2
        if x >= 256 then x = xor8(x - 256, 0x1b) end
        return x
    end
    local function gmul(a, b)
        local p = 0
        while b > 0 do
            if b % 2 == 1 then p = xor8(p, a) end
            a = xtime(a)
            b = (b - b % 2) / 2
        end
        return p
    end

    -- S-box from the multiplicative inverse + affine transform.
    local S, Si = {}, {}
    do
        local p, q = 1, 1
        repeat
            p = xor8(p, xtime(p))                       -- p * 3
            q = xor8(q, q * 2 % 256)                    -- q / 3
            q = xor8(q, q * 4 % 256)
            q = xor8(q, q * 16 % 256)
            if q >= 128 then q = xor8(q, 0x09) end
            local function rotl8(x, s) return ((x * 2 ^ s) % 256) + math.floor(x / 2 ^ (8 - s)) end
            local x = xor8(xor8(xor8(xor8(q, rotl8(q, 1)), rotl8(q, 2)), rotl8(q, 3)), rotl8(q, 4))
            S[p] = xor8(x, 0x63)
        until p == 1
        S[0] = 0x63
        for i = 0, 255 do Si[S[i]] = i end
    end

    local W24, W16, W8 = 16777216, 65536, 256
    local Te0, Te1, Te2, Te3, Td0, Td1, Td2, Td3 = {}, {}, {}, {}, {}, {}, {}, {}
    for x = 0, 255 do
        local s = S[x]
        local s2, s3 = gmul(s, 2), gmul(s, 3)
        Te0[x] = s2 * W24 + s * W16 + s * W8 + s3
        Te1[x] = s3 * W24 + s2 * W16 + s * W8 + s
        Te2[x] = s * W24 + s3 * W16 + s2 * W8 + s
        Te3[x] = s * W24 + s * W16 + s3 * W8 + s2
        local t = Si[x]
        local t9, t11, t13, t14 = gmul(t, 9), gmul(t, 11), gmul(t, 13), gmul(t, 14)
        Td0[x] = t14 * W24 + t9 * W16 + t13 * W8 + t11
        Td1[x] = t11 * W24 + t14 * W16 + t9 * W8 + t13
        Td2[x] = t13 * W24 + t11 * W16 + t14 * W8 + t9
        Td3[x] = t9 * W24 + t13 * W16 + t11 * W8 + t14
    end
    -- Final-round S-box values pre-shifted into each byte lane.
    local S24, S16, S8, Si24, Si16, Si8 = {}, {}, {}, {}, {}, {}
    for x = 0, 255 do
        S24[x], S16[x], S8[x] = S[x] * W24, S[x] * W16, S[x] * W8
        Si24[x], Si16[x], Si8[x] = Si[x] * W24, Si[x] * W16, Si[x] * W8
    end

    -- Byte-for-byte the shim's key handling: truncate/zero-pad to 32 bytes, standard AES-256 schedule.
    local RCON = { 0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80, 0x1b, 0x36 }
    local function padBytes(s, n)
        local out = {}
        local len = s and #s or 0
        if len > n then len = n end
        for i = 0, len - 1 do out[i] = sbyte(s, i + 1) end
        for i = len, n - 1 do out[i] = 0 end
        return out
    end
    local keyCache, keyCacheOrder = {}, {}
    local function schedule(key)
        local hit = keyCache[key]
        if hit then return hit[1], hit[2] end
        local w = padBytes(key, 32)
        for i = 32, 239, 4 do
            local t0, t1, t2, t3 = w[i - 4], w[i - 3], w[i - 2], w[i - 1]
            local wi = i / 4
            if wi % 8 == 0 then
                local r = t0
                t0 = xor8(S[t1], RCON[wi / 8])
                t1, t2, t3 = S[t2], S[t3], S[r]
            elseif wi % 8 == 4 then
                t0, t1, t2, t3 = S[t0], S[t1], S[t2], S[t3]
            end
            w[i] = xor8(w[i - 32], t0)
            w[i + 1] = xor8(w[i - 31], t1)
            w[i + 2] = xor8(w[i - 30], t2)
            w[i + 3] = xor8(w[i - 29], t3)
        end
        local ek, dk = {}, {}
        for i = 0, 59 do
            local b = i * 4
            ek[i] = w[b] * W24 + w[b + 1] * W16 + w[b + 2] * W8 + w[b + 3]
        end
        -- Equivalent inverse cipher: dk[round] = InvMixColumns(ek[round]) for rounds 1..13.
        for i = 0, 59 do
            local round = (i - i % 4) / 4
            if round == 0 or round == 14 then
                dk[i] = ek[i]
            else
                local b = i * 4
                dk[i] = bxor(Td0[S[w[b]]], Td1[S[w[b + 1]]], Td2[S[w[b + 2]]], Td3[S[w[b + 3]]]) % 4294967296
            end
        end
        keyCache[key] = { ek, dk }
        keyCacheOrder[#keyCacheOrder + 1] = key
        if #keyCacheOrder > 4 then
            keyCache[table.remove(keyCacheOrder, 1)] = nil
        end
        return ek, dk
    end

    local function ivWords(iv)
        local b = padBytes(iv, 16)
        return b[0] * W24 + b[1] * W16 + b[2] * W8 + b[3],
            b[4] * W24 + b[5] * W16 + b[6] * W8 + b[7],
            b[8] * W24 + b[9] * W16 + b[10] * W8 + b[11],
            b[12] * W24 + b[13] * W16 + b[14] * W8 + b[15]
    end

    local function fastEncrypt(data, key, iv)
        local ek = schedule(key)
        local c0, c1, c2, c3 = ivWords(iv)
        local len = #data
        local padLen = 16 - (len % 16)
        local src = data .. srep(schar(padLen), padLen)
        local total = len + padLen
        local out, on = {}, 0
        local k0, k1, k2, k3 = ek[0], ek[1], ek[2], ek[3]
        local u, r, a0, a1, a2, a3, b0, b1, b2, b3, d0, d1, d2, d3, e0, e1, e2, e3
        for off = 1, total, 16 do
            local p0, p1, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11, p12, p13, p14, p15 = sbyte(src, off, off + 15)
            local s0 = bxor(p0 * W24 + p1 * W16 + p2 * W8 + p3, c0, k0) % 4294967296
            local s1 = bxor(p4 * W24 + p5 * W16 + p6 * W8 + p7, c1, k1) % 4294967296
            local s2 = bxor(p8 * W24 + p9 * W16 + p10 * W8 + p11, c2, k2) % 4294967296
            local s3 = bxor(p12 * W24 + p13 * W16 + p14 * W8 + p15, c3, k3) % 4294967296
            for rk = 4, 52, 4 do
                -- split each state word into bytes (unsigned arithmetic, no C calls)
                r = s0 % W24; a0 = (s0 - r) / W24; u = r % W16; a1 = (r - u) / W16; r = u % W8; a2 = (u - r) / W8; a3 = r
                r = s1 % W24; b0 = (s1 - r) / W24; u = r % W16; b1 = (r - u) / W16; r = u % W8; b2 = (u - r) / W8; b3 = r
                r = s2 % W24; d0 = (s2 - r) / W24; u = r % W16; d1 = (r - u) / W16; r = u % W8; d2 = (u - r) / W8; d3 = r
                r = s3 % W24; e0 = (s3 - r) / W24; u = r % W16; e1 = (r - u) / W16; r = u % W8; e2 = (u - r) / W8; e3 = r
                s0 = bxor(Te0[a0], Te1[b1], Te2[d2], Te3[e3], ek[rk]) % 4294967296
                s1 = bxor(Te0[b0], Te1[d1], Te2[e2], Te3[a3], ek[rk + 1]) % 4294967296
                s2 = bxor(Te0[d0], Te1[e1], Te2[a2], Te3[b3], ek[rk + 2]) % 4294967296
                s3 = bxor(Te0[e0], Te1[a1], Te2[b2], Te3[d3], ek[rk + 3]) % 4294967296
            end
            r = s0 % W24; a0 = (s0 - r) / W24; u = r % W16; a1 = (r - u) / W16; r = u % W8; a2 = (u - r) / W8; a3 = r
            r = s1 % W24; b0 = (s1 - r) / W24; u = r % W16; b1 = (r - u) / W16; r = u % W8; b2 = (u - r) / W8; b3 = r
            r = s2 % W24; d0 = (s2 - r) / W24; u = r % W16; d1 = (r - u) / W16; r = u % W8; d2 = (u - r) / W8; d3 = r
            r = s3 % W24; e0 = (s3 - r) / W24; u = r % W16; e1 = (r - u) / W16; r = u % W8; e2 = (u - r) / W8; e3 = r
            c0 = bxor(S24[a0] + S16[b1] + S8[d2] + S[e3], ek[56]) % 4294967296
            c1 = bxor(S24[b0] + S16[d1] + S8[e2] + S[a3], ek[57]) % 4294967296
            c2 = bxor(S24[d0] + S16[e1] + S8[a2] + S[b3], ek[58]) % 4294967296
            c3 = bxor(S24[e0] + S16[a1] + S8[b2] + S[d3], ek[59]) % 4294967296
            r = c0 % W24; a0 = (c0 - r) / W24; u = r % W16; a1 = (r - u) / W16; r = u % W8; a2 = (u - r) / W8; a3 = r
            r = c1 % W24; b0 = (c1 - r) / W24; u = r % W16; b1 = (r - u) / W16; r = u % W8; b2 = (u - r) / W8; b3 = r
            r = c2 % W24; d0 = (c2 - r) / W24; u = r % W16; d1 = (r - u) / W16; r = u % W8; d2 = (u - r) / W8; d3 = r
            r = c3 % W24; e0 = (c3 - r) / W24; u = r % W16; e1 = (r - u) / W16; r = u % W8; e2 = (u - r) / W8; e3 = r
            on = on + 1
            out[on] = schar(a0, a1, a2, a3, b0, b1, b2, b3, d0, d1, d2, d3, e0, e1, e2, e3)
        end
        return tconcat(out)
    end

    local function fastDecrypt(data, key, iv)
        local _, dk = schedule(key)
        local v0, v1, v2, v3 = ivWords(iv)
        local len = #data
        local out, on = {}, 0
        local u, r, a0, a1, a2, a3, b0, b1, b2, b3, d0, d1, d2, d3, e0, e1, e2, e3
        for off = 1, len, 16 do
            local p0, p1, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11, p12, p13, p14, p15 = sbyte(data, off, off + 15)
            local x0 = p0 * W24 + p1 * W16 + p2 * W8 + p3
            local x1 = p4 * W24 + p5 * W16 + p6 * W8 + p7
            local x2 = p8 * W24 + p9 * W16 + p10 * W8 + p11
            local x3 = p12 * W24 + p13 * W16 + p14 * W8 + p15
            local s0 = bxor(x0, dk[56]) % 4294967296
            local s1 = bxor(x1, dk[57]) % 4294967296
            local s2 = bxor(x2, dk[58]) % 4294967296
            local s3 = bxor(x3, dk[59]) % 4294967296
            for rk = 52, 4, -4 do
                r = s0 % W24; a0 = (s0 - r) / W24; u = r % W16; a1 = (r - u) / W16; r = u % W8; a2 = (u - r) / W8; a3 = r
                r = s1 % W24; b0 = (s1 - r) / W24; u = r % W16; b1 = (r - u) / W16; r = u % W8; b2 = (u - r) / W8; b3 = r
                r = s2 % W24; d0 = (s2 - r) / W24; u = r % W16; d1 = (r - u) / W16; r = u % W8; d2 = (u - r) / W8; d3 = r
                r = s3 % W24; e0 = (s3 - r) / W24; u = r % W16; e1 = (r - u) / W16; r = u % W8; e2 = (u - r) / W8; e3 = r
                s0 = bxor(Td0[a0], Td1[e1], Td2[d2], Td3[b3], dk[rk]) % 4294967296
                s1 = bxor(Td0[b0], Td1[a1], Td2[e2], Td3[d3], dk[rk + 1]) % 4294967296
                s2 = bxor(Td0[d0], Td1[b1], Td2[a2], Td3[e3], dk[rk + 2]) % 4294967296
                s3 = bxor(Td0[e0], Td1[d1], Td2[b2], Td3[a3], dk[rk + 3]) % 4294967296
            end
            r = s0 % W24; a0 = (s0 - r) / W24; u = r % W16; a1 = (r - u) / W16; r = u % W8; a2 = (u - r) / W8; a3 = r
            r = s1 % W24; b0 = (s1 - r) / W24; u = r % W16; b1 = (r - u) / W16; r = u % W8; b2 = (u - r) / W8; b3 = r
            r = s2 % W24; d0 = (s2 - r) / W24; u = r % W16; d1 = (r - u) / W16; r = u % W8; d2 = (u - r) / W8; d3 = r
            r = s3 % W24; e0 = (s3 - r) / W24; u = r % W16; e1 = (r - u) / W16; r = u % W8; e2 = (u - r) / W8; e3 = r
            local o0 = bxor(Si24[a0] + Si16[e1] + Si8[d2] + Si[b3], dk[0], v0) % 4294967296
            local o1 = bxor(Si24[b0] + Si16[a1] + Si8[e2] + Si[d3], dk[1], v1) % 4294967296
            local o2 = bxor(Si24[d0] + Si16[b1] + Si8[a2] + Si[e3], dk[2], v2) % 4294967296
            local o3 = bxor(Si24[e0] + Si16[d1] + Si8[b2] + Si[a3], dk[3], v3) % 4294967296
            v0, v1, v2, v3 = x0, x1, x2, x3
            r = o0 % W24; a0 = (o0 - r) / W24; u = r % W16; a1 = (r - u) / W16; r = u % W8; a2 = (u - r) / W8; a3 = r
            r = o1 % W24; b0 = (o1 - r) / W24; u = r % W16; b1 = (r - u) / W16; r = u % W8; b2 = (u - r) / W8; b3 = r
            r = o2 % W24; d0 = (o2 - r) / W24; u = r % W16; d1 = (r - u) / W16; r = u % W8; d2 = (u - r) / W8; d3 = r
            r = o3 % W24; e0 = (o3 - r) / W24; u = r % W16; e1 = (r - u) / W16; r = u % W8; e2 = (u - r) / W8; e3 = r
            on = on + 1
            out[on] = schar(a0, a1, a2, a3, b0, b1, b2, b3, d0, d1, d2, d3, e0, e1, e2, e3)
        end
        local joined = tconcat(out)
        local padLen = sbyte(joined, #joined)
        if not padLen or padLen < 1 or padLen > 16 or padLen > #joined then
            return nil
        end
        for i = #joined - padLen + 1, #joined do
            if sbyte(joined, i) ~= padLen then return nil end
        end
        return ssub(joined, 1, #joined - padLen)
    end

    -- Self-test against the shim before anything is replaced.
    local function randBytes(n, seed)
        local t, x = {}, seed
        for i = 1, n do
            x = (x * 1103515245 + 12345) % 2147483648
            t[i] = schar((x - x % 65536) / 65536 % 256)
        end
        return tconcat(t)
    end
    local function selfTest()
        local keys = { randBytes(32, 7), randBytes(20, 11), randBytes(40, 13), "" }
        local ivs = { randBytes(16, 17), nil, randBytes(5, 19), randBytes(24, 23) }
        local lens = { 0, 1, 15, 16, 17, 31, 32, 33, 100, 257 }
        local n = 0
        for ki = 1, #keys do
            for li = 1, #lens do
                local iv = ivs[(li % #ivs) + 1]
                local pt = randBytes(lens[li], ki * 101 + li)
                local want = origEncrypt(cipher, pt, keys[ki], iv)
                local got = fastEncrypt(pt, keys[ki], iv)
                if got ~= want then return false, "enc_mismatch k" .. ki .. " len" .. lens[li] end
                local back = fastDecrypt(want, keys[ki], iv)
                if back ~= origDecrypt(cipher, want, keys[ki], iv) or back ~= pt then
                    return false, "dec_mismatch k" .. ki .. " len" .. lens[li]
                end
                n = n + 1
            end
        end
        -- corrupted padding must yield nil exactly like the shim
        local ct = origEncrypt(cipher, "geiger", keys[1], ivs[1])
        local bad = ssub(ct, 1, 15) .. schar((sbyte(ct, 16) + 1) % 256)
        if fastDecrypt(bad, keys[1], ivs[1]) ~= origDecrypt(cipher, bad, keys[1], ivs[1]) then
            return false, "badpad_mismatch"
        end
        return true, n
    end
    local okT, passed, detail = pcall(selfTest)
    if not okT then return nil, "selftest_error:" .. tostring(passed) end
    if not passed then return nil, "selftest_failed:" .. tostring(detail) end

    -- Optional native AES-256-CBC encrypt (plugin.geiger_native). Used only after
    -- a byte-identical self-test against the shim; kill switch aes_native.
    local nativeEnc = nil
    local nativeStatus = "off"
    do
        local gDisable = rawget(_G, "GEIGER_PERF_DISABLE")
        if type(gDisable) == "table" and gDisable.aes_native then
            nativeStatus = "disabled_by_flag"
        else
            local okN, plugin = pcall(require, "plugin.geiger_native")
            if okN and type(plugin) == "table" and type(plugin.aes256_cbc_encrypt) == "function" then
                local fn = plugin.aes256_cbc_encrypt
                local nkey = randBytes(32, 29)
                local niv = randBytes(16, 31)
                local same = true
                -- Short inputs are checked against the shim itself. Long inputs are
                -- checked against fastEncrypt, which selfTest() already proved
                -- byte-identical to the shim: running the shim on 64 KB cost ~210 ms
                -- of boot time.
                local lens = { 0, 1, 15, 16, 17, 4096, 16384 }
                for li = 1, #lens do
                    local pt = randBytes(lens[li], 500 + li)
                    local okE, got = pcall(fn, pt, nkey, niv)
                    local want
                    if lens[li] <= 17 then
                        want = origEncrypt(cipher, pt, nkey, niv)
                    else
                        want = fastEncrypt(pt, nkey, niv)
                    end
                    if not okE or got ~= want then
                        same = false
                        break
                    end
                end
                if same then
                    local pt = randBytes(33, 777)
                    local okE, got = pcall(fn, pt, randBytes(20, 41), nil)
                    if not okE or got ~= origEncrypt(cipher, pt, randBytes(20, 41), nil) then
                        same = false
                    end
                end
                if same then
                    nativeEnc = fn
                    nativeStatus = "active"
                else
                    nativeStatus = "selftest_failed"
                end
            else
                nativeStatus = "no_native_aes"
            end
        end
        if type(logPerf) == "function" then
            pcall(logPerf, "aes: native encrypt " .. nativeStatus)
        end
    end

    local stats = { enc = 0, dec = 0, fallbacks = 0, encMs = 0, decMs = 0, nativeEnc = 0, native = nativeStatus }
    local disabled = false
    local clock = os.clock

    local function argsOf(self, data, key, iv)
        if type(self) == "string" then
            return self, data, key
        end
        return data, key, iv
    end

    cipher.encrypt = function(self, ...)
        if not disabled then
            local data, key, iv = argsOf(self, ...)
            if data == nil then data = "" end
            if type(data) == "string" and (key == nil or type(key) == "string") and (iv == nil or type(iv) == "string") then
                local t0 = clock()
                local ok, res
                if nativeEnc then
                    ok, res = pcall(nativeEnc, data, key or "", iv)
                    if ok and type(res) == "string" then
                        stats.nativeEnc = stats.nativeEnc + 1
                    else
                        nativeEnc = nil
                        stats.native = "runtime_failed"
                        ok, res = pcall(fastEncrypt, data, key or "", iv)
                    end
                else
                    ok, res = pcall(fastEncrypt, data, key or "", iv)
                end
                if ok and type(res) == "string" then
                    stats.enc = stats.enc + 1
                    stats.encMs = stats.encMs + (clock() - t0) * 1000
                    return res
                end
                disabled = true
                stats.fallbacks = stats.fallbacks + 1
                logPerf("aes: fast encrypt failed, shim restored: " .. tostring(res), true)
            end
        end
        return origEncrypt(self, ...)
    end
    cipher.decrypt = function(self, ...)
        if not disabled then
            local data, key, iv = argsOf(self, ...)
            if type(data) == "string" and #data > 0 and #data % 16 == 0
                and (key == nil or type(key) == "string") and (iv == nil or type(iv) == "string") then
                local t0 = clock()
                local ok, res = pcall(fastDecrypt, data, key or "", iv)
                if ok then
                    stats.dec = stats.dec + 1
                    stats.decMs = stats.decMs + (clock() - t0) * 1000
                    return res
                end
                disabled = true
                stats.fallbacks = stats.fallbacks + 1
                logPerf("aes: fast decrypt failed, shim restored: " .. tostring(res), true)
            end
        end
        return origDecrypt(self, ...)
    end
    cipher._geigerFastAes = true
    cipher._geigerAesStats = stats
    cipher._geigerAesRestore = function()
        cipher.encrypt, cipher.decrypt = origEncrypt, origDecrypt
        cipher._geigerFastAes = nil
    end
    return "active", detail, stats
end
