-- sb_voice.lua: gunshots and radio calls of the Unknown Operatives.
local ctx = ...
local D, B = ctx.data, ctx.battle
local V = { said = 0, shots = 0 }

local GAP = 3200 -- ms between two calls; pain, death and kill may cut in
local CHANCE = { contact = 1, wave = 1, attack = 0.45, push = 0.25, hit = 0.4, pain = 0.7, death = 1, mandown = 0.75, reload = 0.25, grenade = 0.9, kill = 1, flash = 1, gas = 1, frag = 1 }
local CUTS_IN = { pain = true, death = true, kill = true, flash = true, gas = true, frag = true }

local voiceOf, nextVoice, lastLine, lastShot = {}, 1, {}, {}
local quietUntil, shooter = 0, nil

local function role(u) return u and type(u.objId) == "string" and u.objId:match("^sb_op_(%a+)_") or nil end

local function voice(u) -- the commander has his own voice; the others take turns with the two operator voices
    if role(u) == "commander" then return 3 end
    if not voiceOf[u.id] then
        voiceOf[u.id] = nextVoice
        nextVoice = 3 - nextVoice
    end
    return voiceOf[u.id]
end

local function pick(n, last) -- 1..n, never the same one twice in a row
    if n < 2 then return 1 end
    if not last then return math.random(n) end
    local i = math.random(n - 1)
    return i >= last and i + 1 or i
end

local function speak(u, event)
    if not role(u) or math.random() > CHANCE[event] then return false end
    local now = system.getTimer()
    if not CUTS_IN[event] then
        if now < quietUntil then return false end
        quietUntil = now + GAP
    end
    local who = voice(u)
    local key = who .. event
    lastLine[key] = pick(D.voiceLines[event][who], lastLine[key])
    V.said = V.said + 1
    main.sound:run({ id = D.voiceId(who, event, lastLine[key]) })
    return true
end

local function anyOperative(except)
    local h = main.battle:getHeroObj()
    if not h then return nil end
    local list = {}
    for _, u in ipairs(main.battle:getUnitList({ factionId = h.factionId, isEnemy = true, isLife = true }) or {}) do
        if role(u) and u ~= except and not u.isDead then list[#list + 1] = u end
    end
    return list[1] and list[math.random(#list)]
end

function V.call(event, delay, except) -- one living operative says something about the whole room
    B.after(delay, "voice " .. event, function()
        if not B.inRoom() or B.leaving then return end
        local u = anyOperative(except)
        if u then speak(u, event) end
    end)
end

function V.roomStarted()
    voiceOf, quietUntil, shooter = {}, 0, nil
    V.call("contact", 900)
end

function V.onStep(data) -- called for every step the board animates: attacks, hits, moves and deaths
    local event, u = data.eventId, data.unit1
    if not u or data.animId == "unit_talk" then return end -- a speech bubble repeats the event it belongs to
    local op = role(u) ~= nil
    if event == "onAttack" then
        local nade = op and ctx.gas.kindOf(data.weapon1)
        shooter = op and not nade and u or nil
        if nade then
            speak(u, nade)
        elseif op then
            if not speak(u, "attack") then
                B.after(1300, "voice reload", function()
                    if B.inRoom() and not u.isDead then speak(u, "reload") end
                end)
            end
        elseif data.animId == "grenade_attack" then
            V.call("grenade", 30)
        end
    elseif event == "onUnitDamage" then
        if op then
            -- the event runs before the health comes off; a killing blow leaves only the death cry
            if (u.hp or 0) > (data.damageHp or 0) then speak(u, "pain") end
        elseif shooter and not shooter.isDead then
            speak(shooter, "hit")
        end
    elseif event == "onDeath" then
        if op then
            speak(u, "death")
            V.call("mandown", 900, u)
        elseif shooter and not shooter.isDead then
            local by = shooter
            B.after(700, "voice kill", function() speak(by, "kill") end) -- the hero's death closes the room before this
        end
    elseif event == "onMove" and op then
        speak(u, "push")
    end
end

function V.shot(id) -- every round of a burst plays another take of the same gun
    local gun = D.shotGun[id]
    if not gun then return id end
    lastShot[gun] = pick(D.SHOT_TAKES, lastShot[gun])
    V.shots = V.shots + 1
    return D.shotId(gun, lastShot[gun])
end

function V.release() -- the decoded clips take tens of megabytes; give them back once the run is over
    B.after(8000, "voice release", function()
        if B.run then return end
        for _, s in ipairs(D.newSounds()) do
            local o = main.sound:get(s.id)
            if o and o.fileObj then
                audio.dispose(o.fileObj)
                o.fileObj = nil
            end
        end
    end)
end

return V
