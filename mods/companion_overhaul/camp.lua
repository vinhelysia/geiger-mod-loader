-- Only scalar data and tables are saved alongside the character inventory.
local C=...
local floor,min,max=math.floor,math.min,math.max

function C.world()
    local m=_G.main
    local c=m and m.character and m.character.table
    if c and c.slotId and not c.online and type(c.inventory)=="table" and m.inventory then return c end
end

function C.state()
    local c=C.world()
    if not c then return end
    if c.companion_overhaul==nil then c.companion_overhaul={version=1,people={}} end
    local s=c.companion_overhaul
    if type(s)=="table" and s.version==1 and type(s.people)=="table" then return s end
end

function C.vi()
    local c=C.world()
    local s=c and c.companion_overhaul
    if s and s.language then return s.language=="vi" end
    return main.setting and main.setting:get("language")=="vi"
end

local function T(en,vi,...)
    local value=C.vi() and vi or en
    if select("#",...)>0 then return string.format(value,...) end
    return value
end
C.t=T

C.order={"boris","nina","viktor"}
C.roster={
    boris={
        name="Boris", role="Railway guard", vi="Gác tàu", combat=true, cost="beef_can", count=2,
        story="I kept watch at the freight yard until the last train left. Share a meal with me and I'll watch your back.",
        storyVi="Tôi gác sân ga đến khi chuyến tàu cuối cùng rời bến. Chia tôi một bữa ăn, tôi sẽ yểm trợ anh.",
    },
    nina={
        name="Nina", role="Field medic", vi="Y tá dã chiến", cost="bint", count=2, tool="knife",
        story="Two patients still need bandages. Help me get them on their feet and I'll show you where we hid the clinic supplies.",
        storyVi="Còn hai người cần băng bó. Giúp tôi chăm sóc họ rồi tôi sẽ dẫn anh đến chỗ giấu thuốc của trạm xá.",
        jobs={
            {name="First aid",vi="Sơ cứu",site="Station clinic",place="Trạm xá nhà ga",hrs=4,drops={{"bint",2},{"rags2",3},{"alcohol",1}}},
            {name="Medicine",vi="Thuốc men",site="District pharmacy",place="Hiệu thuốc huyện",hrs=8,drops={{"medicine1",1},{"medicine3",1},{"bint",3}}},
            {name="Wild herbs",vi="Thảo dược",site="River bank",place="Bờ sông",hrs=3,drops={{"nettle",4},{"moss",3},{"dandelion",3}}},
        },
    },
    viktor={
        name="Viktor",role="Depot mechanic",vi="Thợ máy",cost="spark_plug",count=1,tool="axe",
        story="A bus full of people is waiting on one spark plug. Get them moving and I'll salvage whatever I can from the depots.",
        storyVi="Cả xe khách đang chờ một cái bugi. Giúp họ lên đường rồi tôi sẽ đi tìm phụ tùng ở các bến xe cho anh.",
        jobs={
            {name="Vehicle parts",vi="Phụ tùng xe",site="Bus depot",place="Bến xe",hrs=8,drops={{"spark_plug",1},{"auto_part",1},{"tire",1}}},
            {name="Hardware",vi="Vật tư",site="Repair shop",place="Xưởng sửa chữa",hrs=4,drops={{"iron_nut",4},{"nail",6},{"tape",2}}},
            {name="Electrical",vi="Đồ điện",site="Signal box",place="Trạm tín hiệu",hrs=6,drops={{"batteryaaa",2},{"cable",2},{"tape",3}}},
        },
    },
}

function C.now() return floor(main.character:get("seconds") or 0) end
function C.title(j) return T(j.name,j.vi) end
function C.site(j) return T(j.site,j.place) end
function C.foodCost(p,combat)
    if combat then return C.has(p,"ration") and 5 or 10 end
    return C.has(p,"lunch") and 10 or C.has(p,"ration") and 15 or 25
end
function C.item(id) return id and main.itemlist:get(id) end
function C.count(id) return id and main.inventory.getItemCount(id) or 0 end
function C.name(id)
    local obj=C.item(id)
    return obj and obj.name or id
end
function C.wearLimit(g)
    local obj=g and C.item(g.id)
    return obj and obj:getDurabilityMax() or 0
end
function C.usable(g) return g and g.dep<C.wearLimit(g)-1 end
function C.wear(g,amount)
    if C.usable(g) then g.dep=min(C.wearLimit(g)-1,g.dep+max(0,amount)) end
end

function C.protection(p)
    if not C.usable(p.armor) then return 0 end
    local n=C.item(p.armor.id):getArmorValue({[4]={p.armor.dep}})
    return C.has(p,"plates") and floor(n*1.2+.5) or n
end

-- A caliber mod may change or disappear between sessions. Loaded rounds
-- keep their original item ID until they are returned or spent.
function C.ammo(g)
    local item=g and C.item(g.id)
    local a=item and item.ammo
    if a then return a[1],max(1,tonumber(a[2]) or 1) end
end
function C.pouch(p)
    local current,shot=C.ammo(p.weapon)
    local stored=(p.rounds or 0)>0 and (p.ammoId or current) or nil
    return stored or current,shot,stored~=nil and stored~=current
end

function C.ready(p)
    if p.hp<25 then return false,T("Treat Boris first.","Chữa trị cho Boris trước.") end
    if p.food<C.foodCost(p,true) then return false,T("Boris needs food.","Boris cần ăn.") end
    if not C.usable(p.weapon) then return false,T("Issue a working weapon.","Trang bị vũ khí còn dùng được.") end
    local item=C.item(p.weapon.id)
    local attack=main.battle.weapon:get(item.weaponId or item.id)
    local use=item.events and item.events.usedInBattle
    if not attack or not attack.damage or not use or not tonumber(use.depreciation) or (not item.ammo and not attack.isMelee) then
        return false,T("Check weapon compatibility.","Kiểm tra loại vũ khí.")
    end
    local ammo,n,mismatch=C.pouch(p)
    if mismatch then return false,T("Unload the old ammunition.","Tháo đạn cũ trước.") end
    if ammo and (not C.item(ammo) or (p.rounds or 0)<n) then return false,T("Load ammunition.","Cần nạp đạn.") end
    return true
end

local function worn(id, obj)
    if obj:checkWearEquip() or main.equipment:checkWearWeapon(id) then return true end
    for _, w in pairs(main.character:get("wearWeaponList") or {}) do
        if w == id or (type(w) == "table" and (w.id == id or w[1] == id)) then return true end
    end
    return false
end

-- Only standard, individually worn equipment with a matching game object.
-- Charged, quest and disposable items may carry unrelated state.
function C.eligible(who, slot, id, wanted)
    local d, obj = C.roster[who], C.item(id)
    if not obj or not obj.singleDepreciation or obj.isItemProtect or obj.isCharge
        or obj.isQuest or obj.isQuestItem or not d then return end
    if slot=="tool" and id~=d.tool then return end
    if slot=="armor" and obj:getEquipSlotId()~="armor" then return end
    if slot=="weapon" and not (obj.events and obj.events.usedInBattle) then return end
    if C.count(id)<1 or worn(id,obj) then return end
    local row = main.inventory.getItem(id)
    if not row or row[1]~=id or (row[4] and type(row[4])~="table") then return end
    local dep,index
    local wear=row[4] or {}
    local limit=obj:getDurabilityMax()-1
    for i=1,math.min(C.count(id),#wear+1) do
        local value=wear[i] or 0
        if type(value)=="number" and value<limit and (wanted==nil or wanted==value) then
            dep,index=value,i
            break
        end
    end
    if dep==nil then return end
    if slot=="armor" then
        if obj:getEquipSlotId()~="armor" or obj:getArmorValueMax()<=0 then return end
    elseif slot=="weapon" and d.combat then
        local use = obj.events and obj.events.usedInBattle
        if not use or not tonumber(use.depreciation) then return end
        local w = main.battle.weapon:get(obj.weaponId or id)
        if not w or not w.damage or (not obj.ammo and not w.isMelee) then return end
        if obj.ammo and (not C.item(obj.ammo[1]) or not tonumber(obj.ammo[2])) then return end
    elseif slot~="tool" or d.tool~=id then return end
    return {id=id,dep=dep},index
end

function C.options(who, slot)
    local list, seen = {}, {}
    for _, row in ipairs(C.world().inventory) do
        local id = row[1]
        if id and not seen[id] then
            seen[id]=true
            local g = C.eligible(who, slot, id)
            if g then
                local conditions={}
                local wear=row[4] or {}
                for i=1,math.min(C.count(id),#wear+1) do
                    local value=wear[i] or 0
                    if type(value)=="number" and not conditions[value] and value<C.wearLimit(g)-1 then
                        list[#list+1]={id=id,dep=value}
                        conditions[value]=true
                    end
                end
            end
        end
    end
    table.sort(list,function(a,b)
        if a.id==b.id then return a.dep<b.dep end
        return (C.item(a.id).name or a.id)<(C.item(b.id).name or b.id)
    end)
    return list
end

-- Mutate the backpack row only. The general-purpose crafting spender
-- also looks on the ground and leaves the depreciation array in place.
local function take(id, n, index)
    local row, count = main.inventory.getItem(id), C.count(id)
    if n<1 or count<n or not row or row[1]~=id then return false end
    local obj=C.item(id)
    obj:setQuantity{info=row,quantity=count-n}
    if C.count(id)~=count-n then
        obj:setQuantity{info=row,quantity=count}
        return false
    end
    if index and row[4] and row[4][index]~=nil then table.remove(row[4],index) end
    return true
end

local function give(id, n, dep)
    if not id or not C.item(id) or n<=0 then return 0 end
    local before=C.count(id)
    main.inventory.add{id=id,quantity=n,depreciation=dep,notDrop=true}
    return min(n,max(0,C.count(id)-before))
end

local function unload(p)
    if (p.rounds or 0)>0 then
        local id=C.pouch(p)
        p.rounds=p.rounds-give(id,p.rounds)
        if p.rounds>0 then return false end
    end
    p.ammoId=nil
    p.escort=false
    return true
end

local function canReturn(p,key)
    local g=p[key]
    if not g then return true end
    if not C.item(g.id) then return false end
    if key=="weapon" and (p.rounds or 0)>0 and not C.item(C.pouch(p)) then return false end
    return true
end

local function returnSlot(p,key)
    local g=p[key]
    if not g then return true end
    if not canReturn(p,key) or (key=="weapon" and not unload(p)) then return false end
    if give(g.id,1,g.dep)~=1 then return false end
    p[key]=nil
    return true
end

-- The preview and the actual trip follow exactly the same wear curve.
-- Route markers apply once, even when there are several stops.
function C.plan(p,j,stops)
    local tool=p.tool and {id=p.tool.id,dep=p.tool.dep}
    local armor=p.armor and {id=p.armor.id,dep=p.armor.dep}
    local plan={seconds=0,food=C.foodCost(p,false)*stops,bonus={},extra=0,armored=0}
    local nina,viktor=C.roster.nina.jobs,C.roster.viktor.jobs
    local specialty=j==nina[2] and C.has(p,"chemist") and 2
        or j==nina[3] and C.has(p,"botany") and 3
        or j==viktor[1] and C.has(p,"salvager") and 1
        or j==viktor[2] and C.has(p,"bulk") and 3 or 0
    local fast=j==nina[1] and C.has(p,"rounds") or j==viktor[3] and C.has(p,"wire")
    local hours=j.hrs*(C.has(p,"speed") and .75 or 1)-(fast and 1 or 0)
    local wear=(C.has(p,"blade") or C.has(p,"edge")) and 1 or 2
    for i=1,stops do
        local good=C.protection({armor=armor})>0
        local bonus=(C.usable(tool) and 1 or 0)+(C.has(p,"extra") and 1 or 0)+specialty
        plan.seconds=plan.seconds+floor(3600*hours*(good and .9 or 1)+.5)
        plan.bonus[i]=bonus
        plan.extra=plan.extra+bonus
        if good then plan.armored=plan.armored+1 end
        C.wear(tool,wear)
        C.wear(armor,C.has(p,"lining") and .5 or 1)
    end
    plan.seconds=max(3600,plan.seconds-(p.scouted and 3600 or 0))
    plan.tool=tool and tool.dep
    plan.armor=armor and armor.dep
    return plan
end

function C.trip(p,j) return C.plan(p,j,1).seconds end
function C.duration(s)
    if s<=0 then return T("Ready","Đã về") end
    local m=math.ceil(s/60)
    return string.format(T("%dh %02dm","%dg %02dp"),floor(m/60),m%60)
end

function C.status(id,p)
    if not p or not p.joined then return T("Available","Có thể mời") end
    if p.job then
        local left=p.job.due-C.now()
        return left<=0 and T("Supplies ready","Đã mang đồ về") or T("%s left","Còn %s",C.duration(left))
    end
    if p.hp<25 then return T("Needs care","Bị thương") end
    if p.food<C.foodCost(p,C.roster[id].combat) then return T("Hungry","Đang đói") end
    if p.escort then return T("On escort","Hộ tống") end
    if C.points(p)>0 then return T("Training ready","Có điểm kỹ năng") end
    if p.scouted then return T("Route marked","Đã trinh sát") end
    return T("In camp","Ở trại")
end

-- Older saves store one item and quantity directly on the job.
function C.haul(job)
    return job.haul or {{id=job.item,n=job.n}}
end

local function dispatch(p,d,arg)
    local kind,stops=arg,1
    if type(arg)=="table" then kind,stops=arg.kind,arg.stops end
    local j=d.jobs and d.jobs[kind]
    if not j or (stops~=1 and stops~=2 and stops~=3) then return false,T("Invalid route.","Tuyến không hợp lệ.") end
    local plan=C.plan(p,j,stops)
    if p.food<plan.food then return false,T("Feed %s before this trip.","Cho %s ăn trước khi đi.",d.name) end
    local items,byId={},{}
    for i=1,stops do
        local drop=j.drops[math.random(#j.drops)]
        if not C.item(drop[1]) then return false,T("Supplies unavailable.","Không có vật phẩm.") end
        local row=byId[drop[1]]
        if not row then
            row={id=drop[1],n=0}
            items[#items+1]=row
            byId[row.id]=row
        end
        row.n=row.n+drop[2]+plan.bonus[i]
    end
    local start=C.now()
    p.job={kind=kind,stops=stops,start=start,due=start+plan.seconds,haul=items}
    p.food=p.food-plan.food
    p.scouted=nil
    if p.tool then p.tool.dep=plan.tool end
    if p.armor then p.armor.dep=plan.armor end
    return true,T("%s left for %s.","%s đã đi đến %s.",d.name,C.site(j))
end

local function collect(p)
    local j=p.job
    local items=C.haul(j)
    j.haul=items
    j.item,j.n=nil,nil
    local moved=0
    for _,row in ipairs(items) do
        if row.n>0 then
            local n=give(row.id,row.n)
            row.n=row.n-n
            moved=moved+n
        end
    end
    for _,row in ipairs(items) do
        if row.n>0 then
            return false,T("Pack full. Collect the rest later.","Ba lô đầy. Nhận phần còn lại sau."),moved>0
        end
    end
    local xp=j.stops or 1
    local points=C.points(p)
    p.job=nil
    p.xp=p.xp+xp
    p.lastKind,p.lastStops=j.kind,xp
    local note=T("Collected %d items.","Đã nhận %d vật phẩm.",moved)
    if C.points(p)>points then note=note..T(" New training point!"," Thêm điểm kỹ năng!") end
    return true,note
end

local function change(s,who,cmd,arg)
    local d,p=C.roster[who],s.people[who]
    local invalid=T("Order unavailable.","Không thể thực hiện.")
    local missing=T("Restore the missing gear mod first.","Bật lại mod trang bị bị thiếu trước.")
    local full=T("Make room in your pack.","Hãy dọn chỗ trong ba lô.")
    if cmd=="learn" or cmd=="retrain" then return C.train(s,who,cmd,arg) end
    if not d then return false,invalid end
    if not p or not p.joined then
        if cmd~="recruit" or not take(d.cost,d.count) then return false,T("Bring the supplies in your pack.","Cần mang đủ vật phẩm trong ba lô.") end
        p=p or {hp=100,food=100,xp=0,rounds=0}
        s.people[who]=p
        p.joined=true
        return true,T("%s joined your camp.","%s đã gia nhập trại.",d.name)
    end
    if p.job then
        if p.job.due<=C.now() then
            if cmd=="collect" then return collect(p) end
            return false,T("Collect the supplies first.","Nhận đồ trước.")
        end
        if cmd=="recall" then
            p.job=nil
            return true,T("%s returned early.","%s đã trở về sớm.",d.name)
        end
        return false,T("Still on assignment.","Vẫn đang làm nhiệm vụ.")
    end
    if cmd=="feed" or cmd=="treat" then
        local field=cmd=="feed" and "food" or "hp"
        local cost=cmd=="feed" and "beef_can" or "bint"
        if p[field]>=100 then return false,invalid end
        if not take(cost,1) then return false,T("Needed in pack  %s","Ba lô cần có  %s",C.name(cost)) end
        local delta=min(100-p[field],cmd=="feed" and 50 or C.treatment())
        p[field]=p[field]+delta
        return true,d.name.."  +"..delta.." "..(field=="hp" and T("health","máu") or T("food","điểm no"))
    elseif cmd=="dismiss" then
        local slots={"weapon","tool","armor"}
        for _,key in ipairs(slots) do if not canReturn(p,key) then return false,missing end end
        for _,key in ipairs(slots) do if not returnSlot(p,key) then return false,full,true end end
        p.joined,p.escort,p.scouted=false,false,nil
        return true,T("%s left. Gear returned.","%s đã rời đi. Đã trả trang bị.",d.name)
    elseif cmd=="priority" and d.combat then
        p.first=not p.first
        return true,p.first and T("Boris gets the first free ally slot.","Ưu tiên vị trí đầu cho Boris.") or T("Animals have priority.","Ưu tiên thú đồng hành.")
    elseif cmd=="escort" and d.combat then
        if not p.escort then
            local ok,why=C.ready(p)
            if not ok then return false,why end
        end
        p.escort=not p.escort
        return true,p.escort and T("Boris is on escort duty.","Boris bắt đầu hộ tống.") or T("Boris returned to camp.","Boris đã về trại.")
    elseif cmd=="dispatch" and d.jobs then
        return dispatch(p,d,arg)
    elseif cmd=="load" and p.weapon then
        local ammo,shot,mismatch=C.pouch(p)
        if mismatch or not ammo or not C.item(ammo) then return false,invalid end
        local n=min((arg=="fill" and 30 or 10)*shot,30*shot-p.rounds,C.count(ammo))
        if n<1 or not take(ammo,n) then return false,T("Pouch full or pack empty.","Túi đạn đầy hoặc đã hết đạn.") end
        p.ammoId=ammo
        p.rounds=p.rounds+n
        return true,T("Loaded %d x %s.","Đã nạp %d x %s.",n,C.name(ammo))
    elseif cmd=="unload" and p.weapon and p.rounds>0 then
        if not C.item(C.pouch(p)) then return false,missing end
        if not unload(p) then return false,full,true end
        return true,T("Ammo returned. Escort paused.","Đã trả đạn. Tạm ngừng hộ tống.")
    elseif cmd=="return" and (arg=="weapon" or arg=="tool" or arg=="armor") and p[arg] then
        if not canReturn(p,arg) then return false,missing end
        if not returnSlot(p,arg) then return false,full,true end
        return true,T("Returned to pack.","Đã trả vào ba lô.")
    elseif (cmd=="weapon" or cmd=="armor" or cmd=="tool") and arg then
        local id=type(arg)=="table" and arg.id or arg
        local wanted=type(arg)=="table" and arg.dep or nil
        local previous=p[cmd]
        local gear,index=C.eligible(who,cmd,id,wanted)
        if not gear or (previous and previous.id==gear.id and previous.dep==gear.dep) then return false,invalid end
        if previous then
            if not canReturn(p,cmd) then return false,missing end
            if not returnSlot(p,cmd) then return false,full,true end
            -- Returning a duplicate changes the native stack's wear order.
            gear,index=C.eligible(who,cmd,id,gear.dep)
        end
        if not gear or not take(id,1,index) then return false,T("Gear changed. Check your pack.","Kiểm tra lại trang bị trong ba lô."),previous~=nil end
        p[cmd]=gear
        return true,T("%s equipped %s.","%s đã trang bị %s.",d.name,C.name(id))
    end
    return false,invalid
end

-- The HUD already shows a completion marker on the Attendants button.
-- Extend that read only, leaving the per-animal result checks alone.
function C.hookAnimals(ally)
    C.hookTraining(ally)
    C.wrap(ally,"checkCommandCompleteAll",function(previous)
        return function(...)
            local result=previous(...)
            if result then return result end
            local c=C.world()
            local s=c and c.companion_overhaul
            if s and s.people then
                for _,p in pairs(s.people) do
                    if p.job and p.job.due<=C.now() then return true end
                end
            end
            return result
        end
    end)
    local routes={raven_search_component="viktor",raven_search_medicine="nina"}
    C.wrap(ally.command,"complete",function(previous)
        return function(self,args,...)
            local info,route,survey
            if C.world() and args and (args.id=="raven" or (args.obj and args.obj.id=="raven")) then
                info=main.character:getObj("allyList","raven")
                if info and ally:checkCommandComplete{id="raven",info=info} then
                    local id=args.commandId or info.commandId
                    route=routes[id]
                    local s=C.state()
                    local raven=s and s.pets and s.pets.raven
                    local task=raven and raven.gift and self:get(id)
                    survey=task and (task.duration or 0)>0
                end
            end
            local result=previous(self,args,...)
            if (route or survey) and not info.commandId then
                local s=C.state()
                if s then
                    for id,p in pairs(s.people) do
                        if p.joined and (id==route or survey and C.roster[id] and C.roster[id].jobs) then
                            p.scouted=true
                        end
                    end
                end
            end
            return result
        end
    end)
end

function C.action(who,cmd,arg)
    local s=C.state()
    if not s or C.busy or C.fight or main.cache:get("isBattle") then return false,T("Camp is unavailable.","Không thể mở trại.") end
    C.busy=true
    local ok,result,message,changed=pcall(change,s,who,cmd,arg)
    if ok and (result or changed) then
        local refreshed,err=pcall(main.inventory.afterAction)
        if not refreshed then print("[companion_overhaul] refresh "..tostring(err)) end
    end
    C.busy=false
    if not ok then
        print("[companion_overhaul] "..tostring(result))
        return false,T("Check your pack.","Kiểm tra ba lô.")
    end
    return result,message
end
