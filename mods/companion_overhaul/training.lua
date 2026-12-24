-- One point per node. The three original skill IDs remain the roots.
-- Child slots 4/5, 6/7 and 8/9 form the three forks.
local C=...
local T=C.t
local floor,min,max=math.floor,math.min,math.max
local function skill(id,icon,en,vi,desc,descVi)
    return {id,en,desc,"image/ally_perks/"..icon..".png",vi,descVi}
end
local roots={
    skill("extra","search_component","Salvage","Tận thu","Find one more item at every stop.","Mỗi điểm tìm thêm 1 vật phẩm."),
    skill("speed","speed","Shortcuts","Đường tắt","Cut base search time by 25%.","Giảm 25% thời gian cơ bản mỗi điểm."),
    skill("ration","feed","Travel light","Gọn nhẹ","Each stop costs 15 food instead of 25.","Mỗi điểm chỉ tốn 15 độ no thay vì 25.")
}
local lunch=skill("lunch","search_food","Lunchbox","Cơm hộp","Reduce food cost further to 10 per stop.","Mỗi điểm chỉ còn tốn 10 độ no.")
local trees={
    boris={
        skill("initiative","move","First watch","Tiên phong","Start combat with 6 AP instead of 5.","Bắt đầu trận với 6 AP thay vì 5."),
        skill("repair","stash","Patchwork","Vá giáp","Armor wears half as fast in combat.","Giảm một nửa hao mòn giáp trong trận."),
        skill("ration","feed","Trail rations","Khẩu phần","Each battle costs 5 food instead of 10.","Mỗi trận chỉ tốn 5 độ no thay vì 10."),
        skill("sprint","speed","Sprint","Nước rút","Move one more tile per move action.","Mỗi lần di chuyển đi xa thêm 1 ô."),
        skill("ambush","accuracy","Ambush","Phục kích","Start combat with 7 AP instead of 6.","Bắt đầu trận với 7 AP thay vì 6."),
        skill("sidestep","dodge","Sidestep","Né đòn","Raise dodge chance from 8% to 18%.","Tăng tỉ lệ né đòn từ 8% lên 18%."),
        skill("plates","fortress","Plating","Gia cố","Gain 20% more armor from your issued suit.","Tăng 20% giáp từ bộ đồ Boris đang mặc."),
        skill("oil","search_ammo","Upkeep","Bảo trì","Weapon use costs half the usual durability.","Giảm một nửa hao mòn vũ khí khi tấn công."),
        skill("aid","search_medicine","First aid","Sơ cứu","Recover 5 HP after surviving a battle.","Hồi 5 máu sau mỗi trận sống sót.")
    },
    nina={
        roots[1],roots[2],roots[3],
        skill("chemist","search_medicine","Pharmacy","Dược sĩ","Find 2 extra items per Medicine stop.","Mỗi điểm Thuốc men tìm thêm 2 vật phẩm."),
        skill("botany","search_herb","Botany","Thảo mộc","Find 3 extra items per Wild herbs stop.","Mỗi điểm Thảo dược tìm thêm 3 vật phẩm."),
        skill("rounds","move","Rounds","Đi buồng","Save one more hour per First aid stop before armor bonuses.","Bớt 1 giờ mỗi điểm Sơ cứu trước khi tính hiệu quả giáp."),
        skill("blade","scratch","Fine cut","Dao bén","Your knife loses 1 durability per stop instead of 2.","Dao chỉ hao 1 độ bền mỗi điểm thay vì 2."),
        lunch,
        skill("medic","hunt2","Infirmary","Bệnh xá","While Nina is in camp, bandages heal 50 HP for any human companion.","Khi Nina ở trại, băng gạc hồi 50 máu cho mọi đồng hành là người.")
    },
    viktor={
        roots[1],roots[2],roots[3],
        skill("salvager","stash","Dismantle","Tháo dỡ","Find 1 extra item per Vehicle parts stop.","Mỗi điểm Phụ tùng xe tìm thêm 1 vật phẩm."),
        skill("bulk","search_component","Bulk bins","Kho lẻ","Find 3 extra items per Hardware stop.","Mỗi điểm Vật tư tìm thêm 3 vật phẩm."),
        skill("wire","bionica_skill1","Rewire","Đi dây","Save one more hour per Electrical stop before armor bonuses.","Bớt 1 giờ mỗi điểm Đồ điện trước khi tính hiệu quả giáp."),
        skill("edge","bear_paw","Keen edge","Mài rìu","Your axe loses 1 durability per stop instead of 2.","Rìu chỉ hao 1 độ bền mỗi điểm thay vì 2."),
        lunch,
        skill("lining","fortress","Lining","Lót giáp","Viktor's armor wears half as fast on supply runs.","Giảm nửa hao mòn giáp của Viktor khi tìm đồ.")
    }
}

-- The native level and perk list stay under Day R's control. Each species
-- has its own final talent. Conditional bonuses use food at deployment.
local signature={
    raven=skill("gift","raven_blind","Survey","Do thám","Finish a timed assignment to mark a route for both Nina and Viktor. Each saves 1 hour on the next trip.","Hoàn tất nhiệm vụ có hẹn giờ để dò đường cho Nina và Viktor. Mỗi người bớt 1 giờ cho chuyến kế tiếp."),
    falcon=skill("gift","falcon_shot","Dive","Bổ nhào","At 80+ food, deal 20% more level-scaled damage.","Từ 80 độ no, tăng 20% sát thương tính theo cấp."),
    wolf=skill("gift","wolf_attack","Pursuit","Truy đuổi","At 80+ food, gain 1 extra move per turn.","Từ 80 độ no, thêm 1 lượt di chuyển mỗi hiệp."),
    pumpkin=skill("gift","pumpkin_vines","Roots","Bám rễ","At 80+ food, gain 15% max HP and 5 more dodge points.","Từ 80 độ no, tăng 15% máu tối đa và 5 điểm né."),
    polar_fox=skill("gift","polar_fox_debuff","Snow veil","Ẩn tuyết","At 80+ food, gain 10 more dodge points.","Từ 80 độ no, tăng thêm 10 điểm né."),
    polar_bear=skill("gift","bear_roar","Thick fur","Lông dày","At 80+ food, gain 25% max HP in battle.","Từ 80 độ no, tăng 25% máu tối đa trong trận."),
    emba_varan=skill("gift","varan2","Venom","Nọc độc","At 80+ food, gain 10% level-scaled damage and 5 dodge points.","Từ 80 độ no, tăng 10% sát thương theo cấp và 5 điểm né."),
    ch_tiger=skill("gift","tiger_jumping","Pounce","Vồ mồi","At 80+ food, gain 1 tile of speed and 10% level-scaled damage.","Từ 80 độ no, đi xa thêm 1 ô và tăng 10% sát thương theo cấp."),
    bionica=skill("gift","bionica_skill4","Overdrive","Tăng tốc","At 80+ food, move 2 more tiles per move action.","Từ 80 độ no, mỗi lần di chuyển đi xa thêm 2 ô."),
    smug_sheepdog=skill("gift","sheepdog_guard","Sentry","Canh gác","At 80+ food, gain 1 tile of speed and 10% max HP.","Từ 80 độ no, đi xa thêm 1 ô và tăng 10% máu tối đa."),
    colossus=skill("gift","monster","Titan","Khổng lồ","At 80+ food, gain 15% max HP and 10% level-scaled damage.","Từ 80 độ no, tăng 15% máu tối đa và 10% sát thương theo cấp.")
}
local standard={
    skill("vigor","fortress","Vigor","Sức bền","Gain 15% max HP in battle.","Tăng 15% máu tối đa trong trận."),
    skill("alert","dodge","Alert","Cảnh giác","Gain 5 percentage points of dodge chance.","Tăng 5 điểm phần trăm tỉ lệ né đòn."),
    skill("forage","feed","Forage","Kiếm ăn","Recover half of the food spent in battle.","Hồi nửa số điểm no đã tốn trong trận."),
    skill("hide","bear_paw","Ironhide","Da dày","Increase Vigor to 30% max HP in battle.","Tăng hiệu quả Sức bền lên 30% máu tối đa."),
    skill("hunter","hunt","Hunter","Săn mồi","Deal 12% more damage with attacks that scale with level.","Tăng 12% sát thương đòn đánh tính theo cấp."),
    skill("pace","speed","Stride","Sải bước","Move one more tile per move action.","Mỗi lần di chuyển đi xa thêm 1 ô."),
    skill("slip","shadow","Elusive","Lẩn tránh","Increase Alert to 12 percentage points of dodge.","Tăng hiệu quả Cảnh giác lên 12 điểm phần trăm né đòn."),
    skill("swift","move","Courier","Đưa tin","Finish timed assignments 20% sooner. Cooldowns do not change.","Giảm 20% thời gian nhiệm vụ có hẹn giờ. Giữ nguyên thời gian chờ."),
    skill("gift","hunt2","Instinct","Bản năng","At 80+ food, gain 10% max HP in battle.","Từ 80 độ no, tăng 10% máu tối đa trong trận.")
}
for id,gift in pairs(signature) do
    local t={unpack(standard)}
    t[9]=gift
    trees[id]=t
end

function C.tree(id) return trees[id] or standard end
C.maxRank=7
local thresholds={1,10,20,35,50,70}
function C.rank(p) return min(C.maxRank,1+floor(p.xp/3)) end
function C.has(p,key) return p and p.skills and p.skills[key] end
function C.earned(p)
    if not p.petLevel then return C.rank(p)-1 end
    for i,v in ipairs(thresholds) do if p.petLevel<v then return i-1 end end
    return #thresholds
end
function C.nextLevel(p) return thresholds[C.earned(p)+1] end
function C.spent(p)
    local n=0
    for _,known in pairs(p.skills or {}) do if known then n=n+1 end end
    return n
end
function C.points(p) return max(0,C.earned(p)-C.spent(p)) end
function C.petProfile(s,obj,info)
    return {petLevel=obj:getLevel(info),job=info.commandId,skills=s.pets and s.pets[obj.id]}
end
function C.rootOf(i) return i<=3 and i or floor(i/2)-1 end
function C.nodeState(tree,p,i)
    if C.has(p,tree[i][1]) then return "known" end
    if i>3 then
        local parent=C.rootOf(i)
        if not C.has(p,tree[parent][1]) then return "parent",parent end
        local other=i%2==0 and i+1 or i-1
        if C.has(p,tree[other][1]) then return "other",other end
    end
    if p.job then return "busy" end
    if C.points(p)<1 then return "points" end
    return "ready"
end
function C.initialNode(tree,p)
    for _,state in ipairs({"ready","points","busy"}) do
        for i=1,#tree do if C.nodeState(tree,p,i)==state then return i end end
    end
    return 1
end

-- Validate again at commit time, independently of the highlighted node.
function C.train(s,id,cmd,arg)
    local d=C.roster[id]
    local subject=d and s.people[id]
    local name
    if d then
        if not subject or not subject.joined then return false,T("Recruit first.","Cần chiêu mộ trước.") end
        name=d.name
    else
        local obj=type(id)=="string" and main.ally:get(id)
        local info=obj and main.character:getObj("allyList",id)
        if not info then return false,T("Companion unavailable.","Đồng hành không có ở đây.") end
        subject=C.petProfile(s,obj,info)
        name=obj.name
    end
    if subject.job then return false,T("Finish the assignment first.","Cần hoàn thành nhiệm vụ trước.") end
    local tree=C.tree(id)
    local msg
    if cmd=="retrain" then
        if C.spent(subject)==0 then return false,T("No skills to reset.","Chưa học kỹ năng nào.") end
        subject.skills=nil
        msg=T("%s can spend the points again.","%s có thể dùng lại điểm kỹ năng.",name)
    else
        local i=type(arg)=="number" and arg
        if not i or not tree[i] or C.nodeState(tree,subject,i)~="ready" then
            return false,T("Skill unavailable.","Chưa thể học kỹ năng này.")
        end
        local skill=tree[i]
        subject.skills=subject.skills or {}
        subject.skills[skill[1]]=true
        msg=T("%s learned %s.","%s đã học %s.",name,T(skill[2],skill[5]))
    end
    if not d then
        s.pets=s.pets or {}
        s.pets[id]=subject.skills
        if subject.skills then C.bindPet(main.ally:get(id)) end
    end
    return true,msg
end

function C.treatment()
    local s=C.state()
    local n=s and s.people.nina
    return n and n.joined and not n.job and C.has(n,"medic") and 50 or 30
end
function C.startAP(p) return C.has(p,"ambush") and 7 or C.has(p,"initiative") and 6 or 5 end

-- All stat reads are per owned companion. Never edit shared weapon lists,
-- combat templates, native perk definitions or the encoded level / XP data.
local gifts={
    raven={},falcon={power=20},wolf={moves=1},pumpkin={health=15,dodge=.05},
    polar_fox={dodge=.1},polar_bear={health=25},emba_varan={power=10,dodge=.05},
    ch_tiger={speed=1,power=10},bionica={speed=2},smug_sheepdog={speed=1,health=10},
    colossus={health=15,power=10}
}
local generic={health=10}
local none={}
local function learned(id)
    local c=C.world()
    local s=c and c.companion_overhaul
    return s and s.version==1 and s.pets and s.pets[id]
end
local function bonuses(obj,info)
    local k=info and info.id==obj.id and learned(obj.id)
    if not k then return end
    local active=k.gift and (info.food or 0)>=80
    return k,active and (gifts[obj.id] or generic) or none
end
-- Install once per method on this live instance. A later mod may wrap the
-- method and delegate to us; wrapping its decorator again doubles the bonus.
-- New world/service instances get their own hooks; absent methods can retry.
local trainingHooks=setmetatable({},{__mode="k"})
local function hookOnce(obj,key,build)
    if not obj or type(obj[key])~="function" then return end
    local seen=trainingHooks[obj]
    if not seen then seen={} trainingHooks[obj]=seen end
    if seen[key] then return end
    obj[key]=build(obj[key])
    seen[key]=true
end
function C.bindPet(obj)
    hookOnce(obj,"getBattleHp",function(native)
        return function(self,info,...)
            local base=native(self,info,...)
            local k,g=bonuses(self,info)
            if not k then return base end
            local extra=(k.hide and 30 or k.vigor and 15 or 0)+(g.health or 0)
            return floor(base*(100+extra)/100+.5)
        end
    end)
    hookOnce(obj,"getDamageMult",function(native)
        return function(self,info,...)
            local base=native(self,info,...)
            local k,g=bonuses(self,info)
            if not k then return base end
            return base*(100+(k.hunter and 12 or 0)+(g.power or 0))/100
        end
    end)
    hookOnce(obj,"getUnitValue",function(native)
        return function(self,info,key,...)
            local base=native(self,info,key,...)
            local k,g=bonuses(self,info)
            if not k then return base end
            if key=="speed" then return (base or 0)+(k.pace and 1 or 0)+(g.speed or 0) end
            if key=="maxMove" and g.moves then return (base or 0)+g.moves end
            if key=="dodgeChance" and (k.alert or g.dodge) then
                return (base or 0)+(k.slip and .12 or k.alert and .05 or 0)+(g.dodge or 0)
            end
            return base
        end
    end)
end

local function bindSaved(ally)
    local c=C.world()
    local s=c and c.companion_overhaul
    if not (s and s.version==1 and s.pets) then return end
    for id in pairs(s.pets) do C.bindPet(ally:get(id)) end
end
function C.hookTraining(ally)
    bindSaved(ally)
    hookOnce(ally,"getUnitList",function(native)
        return function(self,...)
            bindSaved(self)
            return native(self,...)
        end
    end)
    hookOnce(ally,"afterBattle",function(native)
        return function(self,args,...)
            local rations={}
            for _,u in ipairs(args and args.unitList or {}) do
                local id=u.allyId
                local k=id and learned(id)
                local info=k and k.forage and main.character:getObj("allyList",id)
                if info then rations[info]=info.food end
            end
            local result=native(self,args,...)
            for info,was in pairs(rations) do
                if info.food<was then info.food=info.food+floor((was-info.food)/2) end
            end
            return result
        end
    end)
    hookOnce(ally.command,"run",function(native)
        return function(self,args,...)
            local id=args and (args.id or args.obj and args.obj.id)
            local k=id and learned(id)
            local info=k and k.swift and main.character:getObj("allyList",id)
            local fresh=info and not info.commandId
            local result=native(self,args,...)
            if fresh and info.commandId and info.commandId==args.commandId then
                local trip=info.commandTable[info.commandId]
                local task=self:get(info.commandId)
                if trip and trip.isRun and trip.timeRun and task and (task.duration or 0)>0 then
                    -- Native timers compare timeRun + duration. Advance only this
                    -- instance's departure. Completion still sets its own cooldown.
                    trip.timeRun=trip.timeRun-floor(task.duration/5)
                end
            end
            return result
        end
    end)
end
