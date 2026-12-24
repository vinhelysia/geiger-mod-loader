local C=...
local unitId="co_boris"
-- The same transparent stencil is used by the combat HUD and by the map token.
-- Geiger resolves it from the installed folder or Android Documents.
local sprites={
    ["image/battle/unit_icon/co_boris_hood.png"]="mods/companion_overhaul/ui/boris.png"
}
local emblem=next(sprites)
if type(C.api.registerAssets)=="function" then
    C.api.registerAssets("companion_overhaul",sprites)
else
    emblem=sprites[emblem]
end
C.api.appendUniqueById("lib.battle.obj_list.unit_ally_list", {{
    id=unitId, name="Boris", factionId="ally", isAlly=true,
    isControlPlayer=true, isUseAp=true, hp=100, armor=0, speed=3,
    apStart=5, apRegen=4, apMax=9, apMove=1, dodgeChance=0.08,
    tagList={"human_tag"},
    iconLayer={color="player_party",image=emblem},
    weaponList={{id="fist"}},
}})

-- Bind just this unit's private weapon instance. Native attacks still
-- calculate AP, range, hit rolls, damage, counterattacks and effects.
local function issue(w,p)
    local item=C.item(p.weapon.id)
    local _,shot=C.ammo(p.weapon)
    local wear=tonumber(item.events.usedInBattle.depreciation)
    local check,after=w.checkUse,w.afterUseEvent
    -- The ally panel displays maxUse - countUse as remaining attacks.
    -- With ammo unset the game's spender never reaches the hero's pack.
    w.ammo=false
    if shot then
        local shots=math.floor(p.rounds/shot)
        w.maxUse=w.maxUse and w.maxUse>0 and math.min(w.maxUse,shots) or shots
    end
    w.checkAmmo=function() return not shot or p.rounds>=shot end
    w.checkUse=function(self,...)
        if not C.usable(p.weapon) then return false,strings.weaponIsBroken end
        if not self:checkAmmo() then return false,strings.notEnoughAmmo end
        return check(self,...)
    end
    w.afterUseEvent=function(self,...)
        if shot then p.rounds=math.max(0,p.rounds-shot) end
        C.wear(p.weapon,C.has(p,"oil") and wear*.5 or wear)
        return after(self,...)
    end
end

local function candidate(b)
    local c=C.world()
    local s=c and c.companion_overhaul
    local p=s and s.version==1 and s.people and s.people.boris
    if not p or not p.joined or not p.escort or C.fight or not C.ready(p) then return end
    local e=b:get("enemy")
    local opt=b:get("battleOptions") or {}
    if not e or not b:get("hero") or e.notHeroInBattle or e.isOnlyPets or e.isFixedPosition
        or e.isTutorial or e.isQuest or e.noAlly or e.notAlly or opt.loadout
        or opt.allyTakeList or b:get("isBattleSequence") or b:get("isRoguelikeBattle")
        or b:get("isOnlyPets") or opt.isOnlyPets or opt.notHeroInBattle then return end
    local limit=main.calculate:get("allyLimit") or 0
    if limit>0 then return p,limit end
end

local function deploy(b,p)
    local c=C.world()
    local armor=C.protection(p)
    local item=C.item(p.weapon.id)
    local spec={
        id=unitId, name="Boris", hp=p.hp, hpMax=100, armor=armor, armorMax=armor,
        isNeedItem=false, isControlPlayer=true, apStart=C.startAP(p),
        speed=C.has(p,"sprint") and 4 or 3,dodgeChance=C.has(p,"sidestep") and .18 or .08,
        weaponList={{id=item.weaponId or item.id,notAllyMultDamage=true},{id="fist",notAllyMultDamage=true}},
    }
    local u=b.unit:spawn{unitInfo=spec,eventInfo={isSpawnDefault=true},isVisible=true}
    if not u then return end
    C.fight={person=p,unit=u,character=c,hp=p.hp,ammo=p.rounds,armor=armor}
    u.isNeedItem=false
    issue(u.weaponList[1],p)
    b:setOrderUnits()
    return u
end

-- Keep human units out of the animal XP / hunger list. Commit once,
-- including when a fight ends by retreat rather than victory.
local function settle()
    local f=C.fight
    if not f then return end
    C.fight=nil
    if f.character~=C.world() then return end
    local p,u=f.person,f.unit
    p.hp=u.isDead and 0 or math.max(0,math.min(100,math.floor(u.hp)))
    p.food=math.max(0,p.food-C.foodCost(p,true))
    if C.usable(p.armor) then
        local ev=C.item(p.armor.id).events
        local wear=ev and ev.depOneBattle and ev.depOneBattle.depreciation
        C.wear(p.armor,(tonumber(wear) or 1)*(C.has(p,"repair") and 0.5 or 1))
    end
    p.report={hp=math.max(0,f.hp-p.hp),ammo=math.max(0,f.ammo-p.rounds),
        armor=math.max(0,math.floor(f.armor-(u.armor or 0)))}
    if p.hp>0 then
        p.xp=p.xp+1
        if C.has(p,"aid") then
            p.report.healed=math.min(5,100-p.hp)
            p.hp=p.hp+p.report.healed
        end
    end
    if not C.ready(p) then p.escort=false end
end

function C.hookBattle(b)
    C.wrap(b,"addAllyList",function(native)
        return function(self,...)
            local ok,p,limit=pcall(candidate,self)
            if not ok or not p then return native(self,...) end
            local selected=self:get("allyTakeList") or {}
            -- In "Boris first" mode reserve one slot for this formation only.
            -- If his spawn fails, leave the original pet selection intact.
            if p.first and #selected>=limit then
                local spawned,unit=pcall(deploy,self,p)
                if spawned and unit then
                    local keep={}
                    for i=1,limit-1 do keep[i]=selected[i] end
                    self:edit("allyTakeList",keep)
                    local success,result=pcall(native,self,...)
                    self:edit("allyTakeList",selected)
                    if not success then error(result) end
                    return result
                end
                if not spawned then print("[companion_overhaul] guard "..tostring(unit)) end
                return native(self,...)
            end
            local result=native(self,...)
            if #(self:get("allyUnitList") or {})<limit then
                local spawned,err=pcall(deploy,self,p)
                if not spawned then print("[companion_overhaul] guard "..tostring(err)) end
            end
            return result
        end
    end)
    for _,key in ipairs({"afterBattle","win","lose","clear","close"}) do
        C.wrap(b,key,function(native)
            return function(...)
                settle()
                return native(...)
            end
        end)
    end
end
