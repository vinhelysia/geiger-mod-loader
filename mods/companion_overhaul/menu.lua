-- Companion roster. A leather binder, paper tabs, rank insignia and field notes
-- share the visual conventions of Wasteland Perk Overhaul. No dependency on it.
local C=...
local T=C.t
local max,min,floor,ceil=math.max,math.min,math.floor,math.ceil
local function clamp(x,a,b) return min(max(x,a),b) end
local stage,frame,shade,group,owner,view,paused,subscribed,lastOwner,lastId
local draw,back
local V,override
local ink,faded,cream,muted={.135,.075,.026},{.32,.205,.105},{1,.89,.68},{.78,.665,.47}
local olive,red,dark,gold={.23,.31,.067},{.55,.115,.046},{.117,.081,.047},{.98,.72,.292}
local green={.76,.876,.374}
local stat={hp="image/interface/icon_stat2/hp.png",food="image/interface/icon_stat2/food.png"}
local buttons={normal="image/interface/buttons/button1.png",green="image/interface/buttons/button1_green.png",
    disabled="image/interface/buttons/button1_grey.png",tab="image/interface/buttons/button5wide_over.png",
    close="image/interface/buttons/shop_button2.png",square="image/interface/buttons/button2.png"}
local border="image/interface/npc_border.png"
local paper="image/texture/bg_paper.jpg"
local light="image/texture/bg_paper_light.jpg"
local slots="image/interface/bg/slot_bg_ragged.png"
local function ignore() return true end

-- Use safe content coordinates, including asymmetric camera cutouts and Android's
-- system gesture area. Density only changes targets and text, never the artwork.
local function metrics()
    local w,h=display.actualContentWidth,display.actualContentHeight
    local ox,oy=display.screenOriginX,display.screenOriginY
    local x,y=display.safeScreenOriginX,display.safeScreenOriginY
    local sw,sh=display.safeActualContentWidth,display.safeActualContentHeight
    if not (x and y and sw and sh and sw>0 and sh>0) then
        local t,l,b,r=0,0,0,0
        if display.getSafeAreaInsets then t,l,b,r=display.getSafeAreaInsets() end
        x,y,sw,sh=ox+l,oy+t,w-l-r,h-t-b
    end
    local os=system.getInfo("platform")
    local touch=os=="android" or os=="ios"
    local dp=min(w,h)/392
    if os=="android" then
        local ok,dpi=pcall(system.getInfo,"androidDisplayApproximateDpi")
        local px=min(display.pixelWidth or 0,display.pixelHeight or 0)
        if ok and tonumber(dpi) and tonumber(dpi)>0 and px>0 then dp=(dpi/160)*min(w,h)/px end
    end
    if override then
        local o=override
        x=ox+(w-o.w)/2+o.left
        y=oy+(h-o.h)/2+o.top
        sw,sh=o.w-o.left-o.right,o.h-o.top-o.bottom
        touch,dp=o.mobile,o.dp
    end
    local portrait=sw/sh<.87
    local compact=touch and min(sw,sh)/dp<535
    local rim=touch and .989 or .962
    local scale=portrait and sw*rim/610 or min(sh*rim/680,sw*rim/800)
    local W,H=min(1640,floor(sw*rim/scale+.5)),min(1400,floor(sh*rim/scale+.5))
    local target=touch and clamp(ceil(48*dp/scale),46,101) or 42
    local pad=compact and 7 or 10
    local head=max(target,compact and 78 or 52)
    local foot=compact and 46 or 38
    local side=not portrait and W>=1090
    local rail=portrait and 0 or floor(clamp(W*.199,176,compact and 270 or 258))
    local info=side and floor(clamp(W*.231,229,313)) or 0
    local contentW=W-2*pad
    local left=pad+rail+(rail>0 and 7 or 0)
    local right=W-pad-info-(info>0 and 7 or 0)
    local start=pad+head+3
    local strip=portrait and clamp(H*.12,target+4,137) or 0
    local band=not side and max(compact and 87 or 85,min(118,floor(H*.132))) or 0
    local tabs=portrait and max(61,target) or 0
    local top=start+strip+band+tabs
    local bh=H-pad-foot-2-top
    local density=compact and 1.17 or 1
    local oversample=clamp(1.32*scale,1.25,2.6)
    local limit=tonumber(system.getInfo("maxTextureSize")) or 2048
    return {w=W,h=H,x=x+(sw-W*scale)*.5,y=y+(sh-H*scale)*.5,scale=scale,hit=target,
        mobile=touch,small=compact,tall=portrait,pad=pad,head=head,foot=foot,start=start,
        rail=rail,info=info,band=band,strip=strip,tabs=tabs,left=left,right=right,
        top=top,bh=bh,bw=right-left,iw=contentW,fs=density,res=oversample,limit=min(3072,max(1024,limit-8)),
        body=H-pad-foot-2-start}
end

local function box(x,y,w,h,col,a)
    local o=display.newRect(group,x+w/2,y+h/2,max(.1,w),max(.1,h))
    o:setFillColor(unpack(col))
    o.alpha=a or 1
    return o
end

local function im(path,cx,cy,w,h,col,dir)
    if not path then return end
    local ok,o=pcall(display.newImageRect,group,path,dir or system.ResourceDirectory,w,h or w)
    if ok and o then
        o.x,o.y=cx,cy
        if col then o:setFillColor(unpack(col)) end
        return o
    end
end
local function modArt(name,cx,cy,w,col)
    local file=C.base..name
    return im(file,cx,cy,w,w,col,system.DocumentsDirectory) or im(file,cx,cy,w,w,col)
end
local function sheet(path,x,y,w,h,tint)
    if not im(path,x+w/2,y+h/2,w,h,tint) then box(x,y,w,h,path==paper and cream or dark) end
end
local function rule(x,y,w,col,a)
    box(x,y,w,1.3,col or ink,a or .32)
    box(x,y+1.4,w,.9,cream,.28)
end

-- The title face lacks Vietnamese glyphs. Keep the original face for ASCII
-- headings and use the game's bundled Unicode mono font for localized text.
local function font(name)
    if native and native.newFont then
        local ok,v=pcall(native.newFont,name)
        if ok and v then return v end
    end
    return name
end
local titleFace=font("russo_one.ttf")
local mono=font("freemono_bold.ttf")
local function label(s,x,y,size,col,w,align,heading)
    if s==nil or s=="" then return end
    local t=tostring(s)
    local bold=heading and not t:find("[\128-\255]")
    local px=size*V.fs*(bold and .94 or 1.11)
    local res=V.res
    local _,bytes=t:gsub("[\128-\191]","")
    local n=max(1,#t-bytes)
    res=min(res,V.limit/(n*px*.66))
    local obj=display.newText{parent=group,text=t,font=bold and titleFace or mono,
        fontSize=max(7,floor(px*res+.5)),x=x,y=y}
    obj.anchorX=align=="center" and .5 or align=="right" and 1 or 0
    local z=min(1/res,(w or V.w)/max(1,obj.width))
    obj.xScale,obj.yScale=z,z
    obj:setFillColor(unpack(col or ink))
    return obj
end
local function mid(s,x,y,size,col,w,heading) return label(s,x,y,size,col,w,"center",heading) end
local function title(s,x,y,size,col,w) return label(s,x,y,size,col,w,"left",true) end
local function para(s,x,y,w,h,sz,col)
    local res=min(V.res,V.limit/w)
    local obj=display.newText{parent=group,text=s,width=floor(w*res),fontSize=floor(sz*V.fs*res*1.095),
        font=mono,x=x,y=y,align="left"}
    obj.anchorX=0
    local fit=min(1/res,h/max(1,obj.height))
    obj.xScale,obj.yScale=fit,fit
    obj:setFillColor(unpack(col or faded))
end

-- Hit rectangles are independent from the smaller button faces. Touch-up
-- outside a control cancels. A queued tap cannot affect a subsequent page.
local function hit(x,y,w,h,fn,key)
    local o=box(x,y,w,h,dark,.001)
    o.isHitTestable=true
    o.coKey=key
    local parent=group
    local function activate()
        if view and group==parent and not view.wait and view.character==C.world() then
            local v=view
            v.wait=true
            timer.performWithDelay(1,function()
                if view~=v then return end
                v.wait=false
                if parent~=group or v.character~=C.world() then return end
                local ok,err=pcall(fn)
                if not ok then C.close() print("[companion_overhaul] input "..tostring(err)) end
            end)
        end
        return true
    end
    local lastTouch
    o:addEventListener("touch",function(ev)
        if ev.phase=="began" then
            display.getCurrentStage():setFocus(o,ev.id)
            o.pressed=true
            o.alpha=.15
        elseif o.pressed then
            local a=o.contentBounds
            local inside=ev.x>=a.xMin and ev.x<=a.xMax and ev.y>=a.yMin and ev.y<=a.yMax
            o.alpha=inside and .15 or .001
            if ev.phase=="ended" or ev.phase=="cancelled" then
                display.getCurrentStage():setFocus(nil,ev.id)
                o.pressed=false
                o.alpha=.001
                lastTouch=system.getTimer()
                if inside and ev.phase=="ended" then activate() end
            end
        end
        return true
    end)
    o:addEventListener("tap",function()
        if lastTouch and system.getTimer()-lastTouch<350 then return true end
        return activate()
    end)
end
local function button(text,cx,cy,w,fn,style,key,areaH)
    local active=style=="green"
    local close=style=="close"
    local h=close and 34 or style=="tab" and 31 or 35
    if V.small then h=h+12 end
    local target=areaH or V.hit
    h=min(target-2,h)
    local face=buttons[not fn and "disabled" or style or "normal"]
    local art=im(face,cx,cy,close and h or w-3,h)
    if not art then box(cx-w*.5+2,cy-h*.5,w-4,h,active and green or cream) end
    if not close or not art then mid(text,cx,cy-1,V.small and 17 or 16,fn and ink or faded,w-17,true) end
    if fn and fn~=ignore then hit(cx-w/2,cy-target/2,w,target,fn,key or text) end
end
local function item(id,cx,cy,sz,slot)
    if slot then im(slots,cx,cy,sz,sz) end
    if not id then return mid("+",cx,cy,29,faded,sz) end
    local obj=C.item(id)
    if not (obj and im(obj.image,cx,cy,sz*(slot and .85 or 1))) then mid("?",cx,cy,22,red,sz) end
end
local function face(e,cx,cy,size)
    local o
    if e.animal then
        im(slots,cx,cy,size,size)
        o=im(e.image,cx,cy,size*.91)
    else
        o=modArt("portraits/"..e.id..".jpg",cx,cy,size)
    end
    if not o then mid(e.name:sub(1,1),cx,cy,26,cream,size) end
    im(border,cx,cy,size+4)
end
local function meter(x,y,w,n,col,h)
    h=h or 9
    box(x,y-h*.5,w,h,dark,.86)
    box(x+1.5,y-h*.5+1.5,w-3,h-3,muted,.22)
    if n>0 then
        local length=(w-3)*min(1,n)
        box(x+1.5,y-h*.5+1.5,length,h-3,col)
        box(x+1.5,y-h*.5+1.5,length,1,cream,.4)
    end
end
local function vital(x,y,w,k,n,pct)
    im(stat[k],x+13,y,26)
    meter(x+33,y,w-90,n/100,k=="hp" and {.70,.18,.105} or {.54,.62,.16},12)
    label(floor(n)..(pct and "%" or ""),x+w,y,17,ink,54,"right")
end
local function entries(s)
    local list={}
    for _,id in ipairs(C.order) do
        local d,p=C.roster[id],s.people[id]
        local joined=p and p.joined
        local done=joined and p.job and p.job.due<=C.now()
        local issue=joined and not p.job and (p.hp<25 or p.food<C.foodCost(p,d.combat))
        list[#list+1]={id=id,name=d.name,role=T(d.role,d.vi),status=C.status(id,p),
            p=p,d=d,done=done,issue=issue,joined=joined}
    end
    for _,info in ipairs(main.ally:getHaveInfoList() or {}) do
        local obj=main.ally:get(info.id)
        if obj then
            local done=main.ally:checkCommandComplete{id=info.id,info=info}
            local status=done and T("Report ready","Đã về") or info.commandId and T("On assignment","Làm nhiệm vụ") or T("In camp","Ở trại")
            list[#list+1]={id=info.id,name=obj.name,role=T("Animal  Lv. %d","Thú  Cấp %d",obj:getLevel(info)),status=status,joined=true,
                image=obj:getImage(info),animal=obj,info=info,done=done,p=C.petProfile(s,obj,info)}
        end
    end
    return list
end

local function show(tab)
    view.node=nil
    view.tab=tab or 1
    view.pick,view.route,view.confirm,view.note,view.error=nil,nil,nil,nil,nil
    draw()
end

local function order(cmd,arg)
    local ok,msg=C.action(view.selected,cmd,arg)
    view.note,view.error=msg,not ok
    view.confirm=nil
    if ok then
        view.pick,view.route=nil,nil
        if cmd=="dismiss" or cmd=="recruit" then view.tab=1 end
        if cmd=="retrain" then view.node=nil end
    end
    draw()
end
local function command(cmd,arg) return function() order(cmd,arg) end end



local tabs={{"Orders","Nhiệm vụ"},{"Equipment","Trang bị"},{"Training","Kỹ năng"},{"Care","Chăm sóc"}}
local function hexBadge(skill,x,y,sz,known,ready)
    modArt("ui/perk_frame.png",x,y,sz)
    local r=sz*.312
    local a=r*.866
    local o=display.newPolygon(group,x,y,{0,-r,a,-r*.5,a,r*.5,0,r,-a,r*.5,-a,-r*.5})
    o:setFillColor(unpack(known and {.81,.76,.45} or ready and {.90,.805,.595} or {.61,.55,.44}))
    o.strokeWidth=max(1.2,sz*.024)
    o:setStrokeColor(unpack(known and {.63,.81,.25} or ready and gold or faded))
    im(skill[4],x,y,sz*.425)
    if known then im("image/interface/icon/icon_checkmark.png",x+sz*.29,y+sz*.25,sz*.285) end
end

local function paperSheet(x,y,w,h,pale)
    box(x,y,w,h,{.48,.34,.19})
    sheet(pale and light or paper,x+1,y+1,w-2,h-2)
end
local function shell()
    if frame then display.remove(frame) end
    group=nil
    V=metrics()
    local m=V
    shade.x,shade.y=display.contentCenterX,display.contentCenterY
    shade.width,shade.height=display.actualContentWidth*2,display.actualContentHeight*2
    frame=display.newGroup()
    stage:insert(frame)
    group=frame
    frame.x,frame.y,frame.xScale,frame.yScale=m.x,m.y,m.scale,m.scale
    frame.coFrame=true
    sheet("image/texture/bg_net.jpg",0,0,m.w,m.h,{.84,.78,.63})
    box(0,0,m.w,m.h,dark,.21)
    for _,d in ipairs({{m.w/2,4,m.w,0,-1},{m.w/2,m.h-4,m.w,0,1},{4,m.h/2,m.h,90,1},{m.w-4,m.h/2,m.h,-90,1}}) do
        local o=im("image/texture/edge_leather.png",d[1],d[2],d[3],9)
        if o then o.rotation,o.yScale=d[4],d[5] end
    end
    for i=0,3 do
        local o=im("image/interface/leather_corner.png",(i==1 or i==2) and m.w-10 or 10,i>=2 and m.h-10 or 10,21)
        if o then o.rotation=i*90 end
    end
    paperSheet(m.left,m.top,m.bw,m.bh)
    if m.info>0 then paperSheet(m.right+7,m.start,m.info,m.body,true) end
    if m.band>0 then
        paperSheet(m.left,m.start+m.strip,m.bw,m.band-4,true)
    end
    group=nil
end

local function roster(list)
    local n,chosen,joined=#list,1,0
    for i,e in ipairs(list) do
        if view.selected==e.id then chosen=i end
        if e.joined then joined=joined+1 end
    end
    local m=V
    local perPage=min(5,n)
    if n>5 then
        perPage=m.tall and min(5,floor(m.iw/m.hit)-2) or min(5,floor(m.body/m.hit)-1)
    end
    local pages=ceil(n/perPage)
    local page=floor((chosen-1)/perPage)
    local function flip(by)
        view.selected=list[1+perPage*((page+by)%pages)].id
        show()
    end
    local x,y,w=m.pad,m.start,m.rail
    local inset=pages>1 and (m.tall and m.hit or min(m.hit,w*.5)) or 0
    local cap=m.tall and m.strip or pages>1 and m.hit or 35
    if pages>1 then
        local width=m.tall and m.iw or w
        button("<",x+inset*.5,y+cap*.5,inset,function() flip(-1) end,"square","party_prev")
        button(">",x+width-inset*.5,y+cap*.5,inset,function() flip(1) end,"square","party_next")
        if not m.tall and w-2*inset>37 then mid((page+1).." / "..pages,x+w*.5,y+cap*.5,16,cream,w-2*inset) end
    elseif not m.tall then
        title(T("Party","Đội hình"),x+9,y+15,17,cream,w-85)
        label(joined.." / "..n,x+w-9,y+15,16,muted,73,"right")
        rule(x+5,y+31,w-10,cream,.18)
    end
    local count=min(perPage,n-page*perPage)
    local stash=m.small and 61 or 76
    if not m.tall and m.body-cap-count*m.hit<stash then stash=0 end
    local row=(m.body-cap-stash)/perPage
    for i=1,count do
        local idx=page*perPage+i
        local e=list[idx]
        local on=idx==chosen
        local l,t,b,h=x,y+cap+(i-1)*row,w,row
        if m.tall then
            b,h=(m.iw-2*inset)/perPage,m.strip-3
            l,t=x+inset+(i-1)*b,y
        end
        if on then
            sheet(light,l+1,t+2,b-2,h-4)
            box(l+1,t+2,4,h-4,olive)
        else
            box(l+1,t+2,b-2,h-4,cream,.046)
            box(l+3,t+h-1,b-6,1,cream,.20)
        end
        local sz=m.tall and min(b-14,h-33,91) or min(h-18,b*.302,80)
        local cx,cy=l+sz/2+10,t+h/2
        if m.tall then cx,cy=l+b*.5,t+(h-22)*.5 end
        face(e,cx,cy,sz)
        local nameColor=on and ink or cream
        if m.tall then mid(e.name,cx,t+h-16,15,nameColor,b-8,true)
        else
            local start,tw=cx+sz/2+10,b-sz-26
            local dy=min(h*.245,27)
            title(e.name,start,cy-dy,19,nameColor,tw-24)
            label(e.role,start,cy,14.5,on and faded or muted,tw)
            local color=e.issue and (on and red or {1,.57,.39}) or e.done and (on and olive or green) or on and olive or cream
            label(e.status,start,cy+dy,15,color,tw)
            local j=e.p and e.p.job
            if j and j.start and j.start<j.due then
                meter(start,t+h-7,tw,(C.now()-j.start)/(j.due-j.start),on and olive or green,5)
            end
        end
        if e.done then im("image/interface/icon/icon_checkmark.png",l+b-16,t+16,23)
        elseif e.joined and e.p and C.points(e.p)>0 then
            label("+"..C.points(e.p),l+b-8,t+min(h*.25,19),14,on and olive or gold,26,"right")
        end
        hit(l,t,b,h,function()
            view.selected=e.id
            show(e.joined and view.tab==3 and 3 or 1)
        end,"select_"..e.id)
    end
    if not m.tall and stash>0 then
        local sy=m.start+m.body-stash
        if not m.small then mid(T("In pack","Trong ba lô"),x+w/2,sy+16,15,muted,w-12) end
        for i,id in ipairs({"beef_can","bint","spark_plug"}) do
            local cx=x+(i-.5)*w/3
            local cy=sy+stash-(m.small and 29 or 23)
            item(id,cx-11,cy,min(38,w*.15))
            label(C.count(id),cx+10,cy,17,cream,w/6-9)
        end
    end
    view.selected=list[chosen].id
    return list[chosen],joined,n
end

local function header(e,s,joined,n)
    local m=V
    local y=m.pad+m.head*.5
    local size=m.tall and 24 or 22
    local af=max(m.hit,53)
    local right=m.w-m.pad
    local cw=right-af*2-8
    local x,w=m.left,m.bw
    local actions=e.joined
    title(T("Companions","Đồng hành"),m.pad+10,y,size,cream,m.tall and m.w*.41 or m.rail-16)
    local cy=y
    if m.tall then
        cy=m.top-m.tabs*.5
        mid(joined.." / "..n,m.w*.5,y,17,muted,83)
    end
    local clock=m.tall and cw>m.w*.5+149 or not m.tall and cw-x>max(m.hit,108)*4+107
    local limit=m.tall and m.iw or min(w,cw-(clock and 107 or 0)-x)
    if actions then
        local visible=e.animal and {1,3} or {1,2,3,4}
        for position,i in ipairs(visible) do
            local pair=tabs[i]
            button(T(pair[1],pair[2]),x+(position-.5)*limit/#visible,cy,limit/#visible-2,function() show(i) end,
                i==view.tab and "green" or "tab",pair[1],m.tall and m.tabs or m.head)
        end
    else
        local text=T("Recruitment","Chiêu mộ")
        im("image/interface/bg/currency_bg3.png",x+limit/2,cy,limit-6,36)
        mid(text,x+limit/2,cy,19,cream,limit-16,true)
    end
    local date=main.calculate:get("dateText")
    local time=tostring(date and date.clockText or ""):gsub("(%d%d)%D+(%d%d)","%1:%2")
    if clock then
        im("image/interface/icon/icon_clock.png",cw-83,y,23)
        label(time,cw-64,y,17,cream,62)
    end
    button(T("VI","EN"),right-1.5*af,y,af,function()
        s.language=C.vi() and "en" or "vi"
        view.note,view.error=nil,nil
        draw()
    end,"tab","language")
    button("X",right-af*.5,y,af,C.close,"close","Close")
end

local function record(e)
    local p=e.p
    local active=p and p.joined
    local hp,food
    if active then hp,food=p.hp,p.food
    elseif e.animal then hp,food=e.info.hp or 0,e.info.food or 0 end
    local m=V
    local rank=active and T("Rank %d","Bậc %d",C.rank(p))
    if m.band>0 then
        local x,y,w,h=m.left,m.start+m.strip,m.bw,m.band-4
        local sz=h-15
        face(e,x+10+sz/2,y+h/2,sz)
        local lx=x+sz+22
        local space=w-sz-29
        local tw=space*.51
        title(e.name,lx,y+h*.32,21,ink,tw*.54)
        if rank then label(rank,lx+tw-.5,y+h*.32,16,olive,tw*.44,"right") end
        label(e.role,lx,y+h*.69,16,faded,tw-4)
        if hp then
            vital(lx+tw+10,y+h*.31,space-tw-14,"hp",hp,e.animal)
            vital(lx+tw+10,y+h*.7,space-tw-14,"food",food,e.animal)
        else
            mid(e.status,lx+tw+(space-tw)/2,y+h*.5,19,olive,space-tw-8)
        end
        return
    end
    local x,y,w,h=m.right+7,m.start,m.info,m.body
    local cx=x+w/2
    local size=min(w*.64,h*.285,h-337)
    mid(e.name,cx,y+27,25,ink,w-14,true)
    face(e,cx,y+53+size/2,size)
    mid(e.role,cx,y+size+77,18,faded,w-12)
    local off=y+size+104
    if not hp then
        rule(x+16,off,w-32)
        mid(T("Specialty","Chuyên môn"),cx,off+32,19,ink,w-12,true)
        if e.d.combat then
            modArt("ui/boris.png",cx,off+120,94,ink)
            mid(T("Armed escort","Hộ tống vũ trang"),cx,off+199,17,olive,w-18)
        else
            for i,j in ipairs(e.d.jobs) do
                local py=off+82+(i-1)*62
                item(j.drops[1][1],x+45,py,49,true)
                label(C.title(j),x+83,py,16,ink,w-93)
            end
        end
        return
    end
    rule(x+16,off,w-32)
    vital(x+16,off+31,w-32,"hp",hp,e.animal)
    vital(x+16,off+69,w-32,"food",food,e.animal)
    rule(x+16,off+96,w-32)
    local r=C.earned(p)
    local slots=6
    title(e.animal and T("Training","Kỹ năng") or rank,x+17,off+124,17,ink,w*.42)
    local step=(w*.5-12)/slots
    for i=1,slots do
        im("image/interface/icon/icon_star.png",x+w-16-(slots-i+.5)*step,off+124,
            min(18,step-1),min(18,step-1),i<=r and {.69,.405,.075} or {.65,.54,.40})
    end
    local nextStep
    if e.animal then
        local goal=C.nextLevel(p)
        meter(x+16,off+150,w-32,goal and p.petLevel/goal or 1,olive,8)
        nextStep=goal and T("Next point at level %d","Điểm mới ở cấp %d",goal)
    else
        local progress=r==6 and 3 or p.xp%3
        for i=0,2 do
            local span=(w-32)/3
            box(x+16+span*i,off+147,span-4,7,i<progress and olive or faded,i<progress and 1 or .32)
        end
        if r<6 then nextStep=T("%d / 3 to rank %d","%d / 3 lên bậc %d",progress,r+2) end
    end
    mid(nextStep or T("Veteran","Kỳ cựu"),cx,off+176,15,faded,w-12)
    local rest=y+h-(off+195)
    local badge=min(75,w/3-5,rest*.65)
    local by=off+195+rest*.61
    mid(T("Skills   %d / 6","Kỹ năng   %d / 6",C.spent(p)),cx,off+207,15,ink,w-20,true)
    local tree=C.tree(e.id)
    for i=1,3 do
        local a=i*2+2
        local k=tree[C.has(p,tree[a][1]) and a or C.has(p,tree[a+1][1]) and a+1 or i]
        hexBadge(k,x+(i-.5)*w/3,by,badge,C.has(p,k[1]),C.points(p)>0)
    end
    local tap=max(m.hit,badge)
    hit(x+4,min(by-tap*.5,y+h-tap),w-8,tap,function() show(3) end,"profile_skills")
end

-- Only reserve a heading when it adds context or navigation to the active tab.
local function leaf(heading,meta,handler,key)
    local x,y,w,h=V.left,V.top,V.bw,V.bh
    if not heading then return x+14,y+7,w-28,h-14 end
    local band=max(V.small and 61 or 49,handler and V.hit or 0)
    local rw=handler and max(V.hit,105) or w*.42
    box(x+2,y+2,w-4,band-4,{.19,.118,.05},.75)
    im("image/interface/bg/caption_bg2.png",x+w*.5,y+band*.5,w-3,band-2,{.27,.18,.105})
    rule(x+2,y+band-2,w-4,ink,.52)
    title(heading,x+17,y+band/2,21,cream,w-rw-33)
    if handler then button(meta,x+w-11-rw/2,y+band/2,rw,handler,"tab",key)
    else label(meta,x+w-17,y+band/2,16,cream,rw,"right") end
    return x+14,y+band+5,w-28,h-band-12
end
local function row(x,y,w,h,i)
    local cy=y+(i-.5)*h
    if i>1 then rule(x,cy-h*.5,w) end
    return cy
end

local function recruit(e)
    local d=e.d
    local n=C.count(d.cost)
    local x,y,w,h=leaf(d.name,e.status)
    local step=h*.30
    para(T(d.story,d.storyVi),x+12,y+step*.54,w-24,step*.9,18,ink)
    rule(x,y+step,w)
    local cy=y+step*1.54
    local sz=min(step*.77,86)
    item(d.cost,x+sz/2+10,cy,sz,true)
    title(C.name(d.cost).."  x"..d.count,x+sz+25,cy-18,19,ink,w-sz-38)
    label(T("In pack   %d","Trong ba lô   %d",n),x+sz+25,cy+17,17,n>=d.count and olive or red,w-sz-38)
    rule(x,y+step*2,w)
    local reward=d.combat and T("Fights alongside you","Chiến đấu cùng bạn") or T("Searches for supplies","Tìm kiếm vật tư")
    local note=d.combat and T("Requires a weapon","Cần trang bị vũ khí") or T("Tool   %s","Dụng cụ   %s",C.name(d.tool))
    cy=y+h*.8
    local bw=min(178,w*.37)
    title(reward,x+8,cy-17,17,ink,w-bw-14)
    label(note,x+8,cy+16,16,faded,w-bw-14)
    button(T("Recruit ","Mời ")..e.name,x+w-bw/2-2,cy,bw,n>=d.count and command("recruit"),"green","Recruit "..e.name)
    if n<d.count then return T("Missing %d x %s.","Còn thiếu %d x %s.",d.count-n,C.name(d.cost)) end
    return T("Recruiting spends the supplies shown above.","Vật phẩm trên sẽ được dùng để chiêu mộ.")
end

local function escort(p)
    local ready,why=C.ready(p)
    local cost=C.foodCost(p,true)
    local x,y,w,h=leaf(T("Escort duty","Hộ tống"),T("%d food per fight","Mỗi trận tốn %d độ no",cost))
    local gap=h*.325
    local cy=y+gap*.5
    local sz=min(94,gap*.78)
    local bw=min(w*.3,156)
    local lx=x+sz+20
    local span=w-bw-sz-31
    item(p.weapon and p.weapon.id,x+sz*.5+6,cy,sz,true)
    local ammo,shot,mismatch=C.pouch(p)
    local name=p.weapon and C.name(p.weapon.id) or T("Unarmed","Tay không")
    local ammoText=ammo and not mismatch and T("%d shots","%d lượt bắn",floor(p.rounds/shot)) or ""
    title(name,lx,cy-gap*.21,19,ink,span)
    label(why or (p.escort and T("On escort","Đang hộ tống") or T("Ready for duty","Sẵn sàng")),lx,cy,16,ready and olive or red,span)
    local armor=T("%d armor","%d giáp",C.protection(p))
    label(ammoText~="" and ammoText.."  /  "..armor or armor,lx,cy+gap*.21,16,faded,span)
    if ready or p.escort then
        button(p.escort and T("Stand down","Ở lại trại") or T("Bring along","Đi cùng"),x+w-bw*.5,cy,bw,command("escort"),p.escort and "normal" or "green","escort")
    elseif p.food<cost or p.hp<25 then
        button(T("Care","Chăm sóc"),x+w-bw*.5,cy,bw,function() show(4) end,"green","guard_care")
    else
        button(T("Equip","Trang bị"),x+w-bw*.5,cy,bw,function() show(2) end,"green","guard_gear")
    end
    rule(x,y+gap,w)
    local top=y+gap
    local zone=h*.40
    local line=top+zone*.17
    title(T("First ally slot","Ưu tiên đồng minh"),x+7,line,18,ink,w*.61)
    local limit=main.calculate:get("allyLimit") or 0
    label(T("Slots   %d","Số vị trí   %d",limit),x+w-5,line,16,faded,w*.36,"right")
    cy=top+zone*.62
    for i=1,2 do
        local first=i==1
        local selected=first==(not not p.first)
        local l=x+(i-1)*w*.5
        local tw=w*.5-10
        local ht=max(V.hit,min(92,zone*.54))
        local size=min(61,ht*.74,tw*.285)
        local xx=l+size/2+11
        box(l+4,cy-ht/2,tw,ht,selected and olive or ink,selected and .17 or .055)
        if first then
            local badge=display.newCircle(group,xx,cy,size*.5)
            badge:setFillColor(unpack(dark))
            modArt("ui/boris.png",xx,cy,size*.85,selected and green or cream)
        else
            local pet=(main.ally:getHaveInfoList() or {})[1]
            local obj=pet and main.ally:get(pet.id)
            im(obj and obj:getImage(pet) or "image/ally_perks/search_component.png",xx,cy,size*.96)
        end
        local width=min(tw-size-24,156)
        button(first and "Boris" or T("Animals","Thú"),l+(tw+size+14)*.5,cy,width,ignore,selected and "green" or "tab",first and "boris_first" or "pets_first",ht)
        hit(l+4,cy-ht*.5,tw,ht,selected and ignore or command("priority"),first and "boris_first" or "pets_first")
    end
    rule(x,top+zone,w)
    cy=top+zone+(h-gap-zone)*.5
    if p.report then
        title(T("Last fight","Trận trước"),x+7,cy-18,18,ink,w-16)
        local report=T("HP %d   Armor %d   Ammo used %d","Máu %d   Giáp %d   Đạn đã dùng %d",-p.report.hp,-p.report.armor,p.report.ammo)
        if (p.report.healed or 0)>0 then report=report..T("   Healed +%d","   Hồi +%d",p.report.healed) end
        label(report,x+7,cy+16,16,faded,w-14)
    else
        local ap=C.startAP(p)
        title(T("Battle commands","Điều khiển"),x+7,cy-18,18,ink,w*.67)
        label(T("%d starting AP","%d AP đầu trận",ap),x+w-6,cy-18,16,olive,w*.35,"right")
        label(T("You control Boris during his turn.","Bạn điều khiển Boris khi đến lượt anh ấy."),x+7,cy+15,16,faded,w-14)
    end
    if not p.escort then return T("Escort is off. Boris stays at camp.","Đã tắt hộ tống. Boris ở lại trại.") end
    return p.first and T("Boris takes the first ally slot in regular battles.","Boris chiếm vị trí đồng minh đầu tiên trong trận thường.")
        or T("Boris joins if a slot is free after selected animals.","Boris đi cùng nếu còn chỗ sau khi chọn thú.")
end

local function planRoute(e,p)
    local kind,stops=view.route,view.stops
    local j=e.d.jobs[kind]
    local plan=C.plan(p,j,stops)
    local x,y,w,h=leaf(C.title(j).."  /  "..C.site(j),T("Back","Trở về"),function() show() end,"plan_back")
    local top=h*.425
    local step=min(h*.27,max(V.hit+4,h*.215))
    local sz=min(87,top*.47)
    for i,drop in ipairs(j.drops) do
        local cx=x+(i-.5)*w/3
        if i>1 then box(cx-w/6,y+10,1,top-22,ink,.22) end
        item(drop[1],cx,y+top*.30,sz,true)
        mid(C.name(drop[1]),cx,y+top*.67,16,ink,w/3-12,true)
        local low,high=drop[2]+plan.bonus[stops],drop[2]+plan.bonus[1]
        local amount=low==high and tostring(low) or low.."-"..high
        mid(T("x%s  Pack %d","x%s  Có %d",amount,C.count(drop[1])),cx,y+top*.855,15,faded,w/3-12)
    end
    rule(x,y+top,w)
    local cy=y+top+step*.5
    title(T("Stops","Số điểm"),x+4,cy,17,ink,w*.16)
    local span=clamp(V.hit+2,56,w*.176)
    for i=1,3 do
        button(tostring(i),x+w*.169+(i-.5)*span,cy,span-2,function() view.stops=i draw() end,
            i==stops and "green" or "normal","stops_"..i,min(step-2,V.hit))
    end
    local tx=max(x+w*.575,x+w*.169+3*span+7)
    local used=x+w-tx
    im("image/interface/icon/icon_clock.png",tx+9,cy,23)
    label(C.duration(plan.seconds),tx+25,cy,16,ink,used*.57-27)
    im(stat.food,tx+used*.63,cy,24)
    label("-"..plan.food,tx+used*.63+15,cy,17,p.food>=plan.food and ink or red,used*.36-13)
    rule(x,y+top+step,w)
    local rest=h-top-step
    cy=y+h-rest*.5
    local bw=min(w*.29,160)
    local avail=w-bw-19
    local notes={}
    if p.scouted then notes[#notes+1]=T("Raven -1h","Quạ -1g") end
    if plan.extra>0 then notes[#notes+1]=T("+%d supplies","+%d vật phẩm",plan.extra) end
    if plan.armored>0 then notes[#notes+1]=T("-10%% time (%d/%d)","-10%% giờ (%d/%d)",plan.armored,stops) end
    if #notes==0 then notes[1]=T("One random find per stop","Mỗi điểm tìm được một loại đồ") end
    label(table.concat(notes,"  /  "),x+6,cy-rest*.22,16,olive,avail)
    local wear={}
    local function addWear(g,dep,name)
        if not g or dep==g.dep then return end
        local suffix=dep>=C.wearLimit(g)-1 and T(" (repair)"," (cần sửa)") or ""
        wear[#wear+1]=name..string.format(" -%g",dep-g.dep)..suffix
    end
    addWear(p.tool,plan.tool,T("Tool","Dụng cụ"))
    addWear(p.armor,plan.armor,T("Armor","Giáp"))
    label(#wear>0 and table.concat(wear,"  /  ") or T("Food left   %d","Độ no còn lại   %d",max(0,p.food-plan.food)),x+6,cy,16,faded,avail)
    local gain=T("On return   +%d XP","Khi về   +%d KN",stops)
    if C.rank(p)<C.maxRank and p.xp%3+stops>=3 then gain=gain..T("   /   +1 skill point","   /   +1 điểm kỹ năng") end
    if p.food<plan.food then
        label(T("Short by %d food","Thiếu %d độ no",plan.food-p.food),x+6,cy+rest*.22,16,red,avail)
        button(T("Feed first","Cho ăn trước"),x+w-bw*.5,cy,bw,function() show(4) end,"tab","plan_care",min(rest,V.hit))
        return T("Reduce the number of stops or feed %s.","Chọn ít điểm hơn hoặc cho %s ăn.",e.name)
    end
    label(gain,x+6,cy+rest*.22,16,ink,avail)
    button(T("Send %s","Cử %s",e.name),x+w-bw*.5,cy,bw,command("dispatch",{kind=kind,stops=stops}),"green","dispatch",min(rest,V.hit))
    return T("Each stop yields one of the three supplies above.","Mỗi điểm nhận ngẫu nhiên một trong ba loại trên.")
end

local function prompt(x,y,w,h,text,note,stay,cancel,leave,fn,confirm)
    mid(text,x+w/2,y+h*.235,23,ink,w-14,true)
    para(note,x+20,y+h*.47,w-40,h*.28,17,red)
    local bw=min(w*.4,195)
    button(stay,x+w*.28,y+h*.77,bw,function() show(view.tab) end,"green",cancel)
    button(leave,x+w*.72,y+h*.77,bw,fn,"normal",confirm)
end
local function fieldReport(e,p)
    local j=p.job
    local def=e.d.jobs[j.kind]
    local left,stops=j.due-C.now(),j.stops or 1
    local x,y,w,h=leaf(C.title(def),C.duration(left))
    if left<=0 then
        local rows={}
        for _,r in ipairs(C.haul(j)) do if r.n>0 then rows[#rows+1]=r end end
        local cell=w/max(1,#rows)
        title(C.site(def),x+5,y+h*.099,20,ink,w*.58)
        label(T("Stops   %d","Số điểm   %d",stops),x+w-5,y+h*.099,16,faded,w*.40,"right")
        rule(x,y+h*.19,w)
        for i,r in ipairs(rows) do
            local cx=x+(i-.5)*cell
            item(r.id,cx,y+h*.40,min(h*.30,cell*.7,114),true)
            mid(C.name(r.id).."  x"..r.n,cx,y+h*.625,18,ink,cell-10,true)
            mid(T("Pack   %d","Đang có   %d",C.count(r.id)),cx,y+h*.717,15,faded,cell-10)
        end
        rule(x,y+h*.785,w)
        label(T("+%d XP on collection","+%d KN khi nhận đồ",stops),x+6,y+h*.89,17,olive,w*.56)
        local bw=min(w*.4,160)
        button(T("Collect","Nhận đồ"),x+w-bw/2,y+h*.89,bw,command("collect"),"green","Collect",min(V.hit,h*.215))
        return T("Collect the haul to finish the trip.","Nhận đồ để kết thúc chuyến đi.")
    end
    if view.confirm=="recall" then
        prompt(x,y,w,h,T("Recall %s now?","Gọi %s về ngay?",e.name),
            T("No supplies or XP. Food and gear wear are spent.","Không nhận đồ hay kinh nghiệm. Không hoàn thức ăn và độ bền."),
            T("Keep searching","Tiếp tục tìm"),"cancel_recall",T("Recall","Gọi về"),command("recall"),"confirm_recall")
        return T("Your companion will return to camp immediately.","Đồng hành sẽ trở về trại ngay.")
    end
    local total=j.start and j.due-j.start or def.hrs*3600
    local pct=clamp(1-left/max(total,1),0,1)
    title(C.site(def),x+5,y+h*.09,20,ink,w*.68)
    label(floor(pct*100).."%",x+w-7,y+h*.09,20,olive,w*.30,"right")
    meter(x+5,y+h*.2,w-10,pct,{.49,.61,.15},16)
    for i=1,stops-1 do box(x+5+(w-10)*i/stops,y+h*.2-10,2,20,ink) end
    label(T("Stops   %d","Số điểm   %d",stops),x+5,y+h*.30,16,faded,w*.45)
    label(T("Total   %s","Tổng   %s",C.duration(total)),x+w-7,y+h*.30,16,faded,w*.53,"right")
    for i,drop in ipairs(def.drops) do
        local cx=x+(i-.5)*w/3
        item(drop[1],cx,y+h*.505,min(80,h*.21),true)
        mid(C.name(drop[1]),cx,y+h*.685,16,ink,w/3-10)
    end
    rule(x,y+h*.76,w)
    local bw=min(w*.29,137)
    para(T("Travel, work or rest to pass time.","Di chuyển, làm việc hoặc nghỉ để thời gian trôi."),x+6,y+h*.88,w-bw-15,h*.21,16,faded)
    button(T("Recall","Gọi về"),x+w-bw/2,y+h*.88,bw,function() view.confirm="recall" view.note=nil draw() end,"normal","recall",min(h*.24,V.hit))
    return T("Gear stays with %s until the trip ends.","%s giữ trang bị đến khi kết thúc chuyến đi.",e.name)
end

local function orders(e,p)
    if e.d.combat then return escort(p) end
    if p.job then return fieldReport(e,p) end
    if view.route then return planRoute(e,p) end
    local cost=C.foodCost(p,false)
    local x,y,w,h=leaf(T("Search by type","Nhóm vật phẩm"),T("%d food per stop","Mỗi nơi tốn %d độ no",cost))
    local rh=h/3
    for i,j in ipairs(e.d.jobs) do
        local cy=row(x,y,w,rh,i)
        local sw=min(w*.105,rh*.57,64)
        local sx=x+sw*.52
        local bw=min(119,w*.21)
        for t,drop in ipairs(j.drops) do item(drop[1],sx+(t-1)*sw,cy,sw*.96,true) end
        local lx=x+sw*3+12
        local tw=x+w-bw-lx-13
        title(C.title(j),lx,cy-rh*.19,19,ink,tw)
        label(C.site(j),lx,cy+rh*.013,16,faded,tw)
        label(C.duration(C.trip(p,j)),lx,cy+rh*.21,16,olive,tw)
        local again=p.lastKind==i
        local function plan()
            view.route,view.stops,view.note=i,again and p.lastStops or 1,nil
            draw()
        end
        hit(x,cy-rh*.5+1,w-bw,rh-2,plan,"preview_"..i)
        button(again and T("Plan again","Chọn lại") or T("Plan","Chọn"),x+w-bw*.5,cy,bw,plan,again and "green" or "normal","route_"..i)
    end
    if p.food<cost then return T("Feed %s under Care before the next trip.","Cho %s ăn trong mục Chăm sóc để đi tiếp.",e.name) end
    if p.scouted then return T("Raven marked a route. Your next trip saves one hour.","Quạ đã dò đường. Chuyến kế tiếp nhanh hơn một giờ.") end
    return T("Plan up to three stops. Each stop yields one random find.","Tối đa ba điểm. Mỗi điểm nhận một loại vật phẩm ngẫu nhiên.")
end



local function slotTitle(key)
    if key=="armor" then return T("Armor","Giáp") end
    if key=="weapon" then return T("Weapon","Vũ khí") end
    return T("Tool","Dụng cụ")
end

local function details(g,key,brief,p)
    local obj=C.item(g.id)
    if not obj then return T("Restore the missing item mod.","Cài lại mod của vật phẩm này.") end
    if not C.usable(g) then return T("Return for repair","Trả về để sửa chữa") end
    local text=math.ceil(100*(1-g.dep/C.wearLimit(g)))..(brief and "%" or T("% condition","% độ bền"))
    local sep=brief and " / " or "   /   "
    if key=="armor" then return text..sep..T("%d armor","%d giáp",C.protection({armor=g,skills=p and p.skills})) end
    if key=="tool" then return text..sep..T("+1 per stop","+1 đồ mỗi điểm") end
    local w=main.battle.weapon:get(obj.weaponId or g.id)
    local dmg=w and w.damage
    if not dmg then return text end
    if type(dmg)=="table" then dmg=tostring(dmg[1]).."-"..tostring(dmg[2] or dmg[1]) end
    return text..sep..T("%s damage","%s sát thương",tostring(dmg))
end

local function condition(g,x,cy,w)
    local limit=C.wearLimit(g)
    if limit<=0 then return end
    local pct=clamp(1-g.dep/limit,0,1)
    meter(x,cy,w,pct,pct<.2 and red or {.50,.57,.16},8)
end

local function picker(e,key)
    local items={}
    local current=e.p[key]
    for _,g in ipairs(C.options(e.id,key)) do
        if not current or current.id~=g.id or current.dep~=g.dep then items[#items+1]=g end
    end
    local pages=max(1,ceil(#items/3))
    local page=min(view.page,pages-1)
    local x,y,w,h=leaf(slotTitle(key)..T(" in pack"," trong ba lô"),T("Back","Trở về"),function() show(2) end,"gear_back")
    if pages>1 then
        local function flip(by) view.page=(page+by)%pages draw() end
        local bh=max(V.hit,50)
        local bw=max(V.hit,65)
        local cy=y+h-bh*.5
        button("<",x+w*.5-bw-42,cy,bw,function() flip(-1) end,"normal","prev_gear")
        mid((page+1).." / "..pages,x+w/2,cy,18,ink,bw+55)
        button(">",x+w*.5+bw+42,cy,bw,function() flip(1) end,"normal","next_gear")
        h=h-bh
        rule(x,y+h,w)
    end
    if #items==0 then
        mid(T("No suitable spare in your pack","Không có trang bị dự phòng phù hợp"),x+w*.5,y+h*.38,22,faded,w-10)
        local hint=key=="tool" and T("Required tool   %s","Dụng cụ cần có   %s",C.name(e.d.tool)) or
            T("Unequip it first or check its condition.","Hãy tháo trang bị hoặc kiểm tra độ bền trước.")
        mid(hint,x+w*.5,y+h*.55,17,faded,w-10)
    end
    local rh=h/3
    for i=1,3 do
        local g=items[page*3+i]
        if g then
            local cy=row(x,y,w,rh,i)
            local size=min(rh*.75,83)
            local bw=min(116,w*.23)
            item(g.id,x+size*.5+5,cy,size,true)
            local lx,tw=x+size+22,w-bw-size-33
            title(C.name(g.id),lx,cy-rh*.18,19,ink,tw)
            label(details(g,key,tw<347*V.fs,e.p),lx,cy+rh*.058,16,faded,tw)
            condition(g,lx,cy+rh*.258,tw*.83)
            button(current and T("Swap","Đổi") or T("Issue","Giao"),x+w-bw*.5,cy,bw,command(key,g),"green","issue_"..g.id.."_"..g.dep,min(V.hit,rh-2))
        end
    end
    if current then
        if key=="weapon" and e.p.rounds>0 then
            return T("Swapping returns %s and %d rounds.","Đổi vũ khí sẽ trả %s và %d viên đạn.",C.name(current.id),e.p.rounds)
        end
        return T("Equipped   %s   /   %s","Đang dùng   %s   /   %s",C.name(current.id),details(current,key,false,e.p))
    end
    return T("Choose a spare by condition. Your equipped items stay with you.","Chọn theo độ bền. Đồ bạn đang dùng sẽ được giữ lại.")
end

local function equipment(e,p)
    if view.pick then return picker(e,view.pick) end
    local d=e.d
    local ammo,shot,mismatch=C.pouch(p)
    local x,y,w,h=leaf()
    local rh=h/3
    local bw=min(111,max(V.hit,w*.168))
    local size=min(106,rh*.67,w*.165)
    local lx=x+size+22
    for i,key in ipairs({d.combat and "weapon" or "tool","armor"}) do
        local g=p[key]
        local cy=row(x,y,w,rh,i)
        item(g and g.id,x+size*.5+6,cy,size,true)
        local hint
        if key=="weapon" then hint=T("Melee weapon or firearm","Vũ khí cận chiến hoặc súng")
        elseif key=="armor" then
            hint=d.combat and T("Absorbs damage","Hấp thụ sát thương") or T("10% less travel time","Giảm 10% thời gian di chuyển")
        else hint=C.name(d.tool)..T("   /   +1 per stop","   /   +1 đồ mỗi điểm") end
        local tw=w-(g and (2*bw+6) or bw)-size-37
        label(slotTitle(key),lx,cy-rh*.28,14,faded,tw)
        title(g and C.name(g.id) or T("Empty","Trống"),lx,cy-rh*.073,20,ink,tw)
        label(g and details(g,key,tw<347*V.fs,p) or hint,lx,cy+rh*.135,16,g and not C.usable(g) and red or faded,tw)
        if g then condition(g,lx,cy+rh*.303,tw*.92) end
        local function choose() view.page,view.pick,view.note=0,key,nil draw() end
        if g then
            button(T("Swap","Đổi"),x+w-bw*1.5-6,cy,bw,not p.job and choose,"green","slot_"..key)
            button(T("Return","Trả lại"),x+w-bw*.5,cy,bw,not p.job and command("return",key),"normal","return_"..key)
        else
            button(T("Choose","Chọn"),x+w-bw*.5,cy,bw,not p.job and choose,"green","slot_"..key)
        end
    end
    local cy=row(x,y,w,rh,3)
    if ammo then
        local n=C.item(ammo) and C.count(ammo) or 0
        local cap=not mismatch and shot*30 or p.rounds
        local canLoad=not mismatch and p.rounds<cap and n>0 and C.item(ammo)
        local aw=max(V.hit,min(91,w*.142))
        local tw=w-3*aw-size-38
        item(ammo,x+size*.5+6,cy,size,true)
        title(C.name(ammo),lx,cy-rh*.246,18,ink,tw)
        label(p.rounds..(mismatch and "" or " / "..cap),lx,cy-rh*.027,18,olive,tw)
        label(mismatch and T("Unload old rounds","Tháo đạn cũ") or T("Pack %d   Per shot %d","Ba lô %d   Mỗi phát %d",n,shot),lx,cy+rh*.208,15,mismatch and red or faded,tw)
        button(T("Unload","Tháo"),x+w-2.5*aw-6,cy,aw,p.rounds>0 and command("unload"),"normal","Unload")
        button(T("Load","Nạp"),x+w-1.5*aw-3,cy,aw,canLoad and command("load"),"green","Load")
        button(T("Fill","Nạp đầy"),x+w-.5*aw,cy,aw,canLoad and command("load","fill"),"normal","Fill")
        return T("Load adds up to 10 shots. Fill tops up to 30 shots.","Nạp tối đa 10 phát mỗi lần. Nạp đầy đến 30 phát.")
    end
    if d.combat then
        modArt("ui/boris.png",x+size*.5+6,cy,size*.72,ink)
        title(T("Escort status","Tình trạng hộ tống"),lx,cy-18,19,ink,w-size-36)
        local _,why=C.ready(p)
        label(why or e.status,lx,cy+18,17,why and red or olive,w-size-36)
    else
        title(T("Trip bonuses","Hiệu quả chuyến đi"),x+6,cy-rh*.23,18,ink,w-12)
        local plan=C.plan(p,d.jobs[1],1)
        label(T("+%d supplies per stop","Thêm %d đồ mỗi điểm",plan.extra),x+6,cy+rh*.065,17,olive,w*.51)
        label(T("Travel time  -%d%%","Thời gian  -%d%%",floor(.5+100*(1-plan.seconds/(d.jobs[1].hrs*3600)))),x+w-6,cy+rh*.065,17,faded,w*.46,"right")
        label(T("Each stop wears the tool and armor.","Dụng cụ và giáp hao mòn sau mỗi điểm."),x+6,cy+rh*.27,15,faded,w-12)
    end
    if p.job then return T("Collect the supplies before changing gear.","Nhận đồ trước khi thay đổi trang bị.") end
    return T("Gear keeps its wear. Return worn items for repair.","Độ bền được giữ nguyên. Trả đồ đã mòn để sửa chữa.")
end

local function care(e,p)
    local x,y,w,h=leaf(T("Camp care","Chăm sóc"),e.status)
    if view.confirm then
        prompt(x,y,w,h,T("Part ways with %s?","Chia tay %s?",e.name),
            T("Issued gear and ammunition will return to your pack.","Trang bị và đạn đã giao sẽ trở về ba lô."),
            T("Stay together","Ở lại"),"stay",T("Part ways","Chia tay"),command("dismiss"),"confirm_dismiss")
        return T("Recruiting again costs supplies. Rank and condition carry over.","Mời lại sẽ tốn vật phẩm. Giữ nguyên cấp bậc và thể trạng.")
    end
    local rh=h/3
    local bw=min(135,w*.26)
    for i,cost in ipairs({"beef_can","bint"}) do
        local feeding=i==1
        local n=C.count(cost)
        local current=feeding and p.food or p.hp
        local gain=max(0,min(feeding and 50 or C.treatment(),100-current))
        local cy=row(x,y,w,rh,i)
        local size=min(86,rh*.71)
        item(cost,x+size*.5+8,cy,size,true)
        local lx,tw=x+size+23,w-bw-size-36
        title(C.name(cost).."  x1",lx,cy-rh*.21,19,ink,tw)
        local effect=gain==0 and (feeding and T("Full","Đã no") or T("Healthy","Khỏe mạnh")) or
            T("%d  >  %d   (+%d)","%d  >  %d   (+%d)",current,current+gain,gain)
        im(stat[feeding and "food" or "hp"],lx+11,cy+1,22)
        label(effect,lx+29,cy+1,17,gain>0 and olive or faded,tw-29)
        label(T("In pack   %d","Trong ba lô   %d",n),lx,cy+rh*.235,16,n==0 and gain>0 and red or faded,tw)
        local enabled=not p.job and n>0 and gain>0
        button(feeding and T("Feed","Cho ăn") or T("Treat","Băng bó"),x+w-bw*.5,cy,bw,enabled and command(feeding and "feed" or "treat"),"green",feeding and "Feed" or "Treat")
    end
    local cy=row(x,y,w,rh,3)
    title(T("Service record","Hồ sơ"),x+9,cy-24,18,ink,w-bw-20)
    local counter=e.d.combat and T("Battles fought","Số trận đã tham gia") or T("Stops completed","Số điểm đã tìm")
    label(counter.."    "..p.xp,x+9,cy+4,16,faded,w-bw-20)
    label(T("Rank   %d / %d","Bậc   %d / %d",C.rank(p),C.maxRank),x+9,cy+30,16,olive,w-bw-20)
    button(T("Part ways","Chia tay"),x+w-bw*.5,cy,bw,not p.job and function() view.confirm=true view.note=nil draw() end,"normal","dismiss")
    if p.job then return T("Care is available after the supply run.","Chăm sóc sau khi kết thúc chuyến đi.") end
    return T("You can recruit a dismissed companion again.","Bạn có thể mời lại người đã chia tay.")
end

local function trainingHint(e,p)
    if p.job then return T("Finish the assignment before training.","Hoàn thành nhiệm vụ trước khi học kỹ năng.") end
    if C.earned(p)>=6 then return T("All points earned. Choose one upgrade per branch.","Đã nhận đủ điểm. Mỗi nhánh chỉ chọn một nâng cấp.") end
    if e.animal then return T("Next point at level %d. Original perks stay active.","Nhận điểm ở cấp %d. Kỹ năng gốc vẫn có hiệu lực.",C.nextLevel(p)) end
    local left=3-p.xp%3
    if e.d.combat then return T("Battles to next point   %d   /   One upgrade per branch","Còn %d trận để nhận điểm   /   Mỗi nhánh chọn một nâng cấp",left) end
    return T("Stops to next point   %d   /   One upgrade per branch","Còn %d điểm tìm kiếm để nhận điểm   /   Mỗi nhánh chọn một nâng cấp",left)
end

local function nodeInfo(tree,p,i)
    local state,link=C.nodeState(tree,p,i)
    local k=link and tree[link]
    if state=="known" then return T("Learned","Đã học"),olive end
    if state=="parent" then return T("Requires %s","Cần học %s",T(k[2],k[5])),red end
    if state=="other" then return T("Chose %s","Đã chọn %s",T(k[2],k[5])),red end
    if state=="busy" then return T("On assignment","Đang làm nhiệm vụ"),red end
    if state=="points" then return T("Need 1 point","Cần 1 điểm"),red end
    return i<=3 and T("Base skill","Kỹ năng gốc") or T("Pick one of two","Chọn một trong hai"),olive
end

local function nodeDetail(e,p,tree,i,x,y,w,h,side)
    local k=tree[i]
    local state=C.nodeState(tree,p,i)
    local ready=state=="ready"
    local name=T(k[2],k[5])
    local desc=T(k[3],k[6])
    local why,col=nodeInfo(tree,p,i)
    local learned=state=="known"
    local action=learned and T("Learned","Đã học") or ready and T("Learn  1 pt","Học  1 điểm") or T("Locked","Đã khóa")
    local bx,by,bw,bh
    if side then
        local cx=x+w*.5
        local portrait=min(72,w*.28)
        face(e,x+14+portrait*.5,y+54,portrait)
        title(e.name,x+portrait+26,y+37,20,ink,w-portrait-35)
        label(e.animal and T("Level %d","Cấp %d",p.petLevel) or T("Rank %d","Bậc %d",C.rank(p)),
            x+portrait+26,y+70,17,faded,w-portrait-35)
        rule(x+14,y+103,w-28)
        local size=min(112,h*.2)
        hexBadge(k,cx,y+h*.32,size,learned,ready)
        mid(name,cx,y+h*.474,21,ink,w-23,true)
        local root=tree[C.rootOf(i)]
        mid(i<=3 and T("Foundation","Cơ bản") or T("Branch   %s","Nhánh   %s",T(root[2],root[5])),
            cx,y+h*.538,15,faded,w-22)
        rule(x+14,y+h*.58,w-28)
        para(desc,x+17,y+h*.688,w-34,h*.19,16,ink)
        mid(why,cx,y+h*.82,16,col,w-19,true)
        bx,by,bw,bh=cx,y+h-max(V.hit*.51,39),min(191,w-24),V.hit
    else
        local avail=w*.72-20
        local t=x+13
        box(x+1,y+1,w-2,h-2,cream,.38)
        rule(x+5,y,w-10)
        title(name,t,y+h*.235,18,ink,avail*.52)
        label(why,t+avail,y+h*.235,15,col,avail*.46,"right")
        para(desc,t,y+h*.643,avail,h*.53,16,ink)
        bx,by,bw,bh=x+w*.855,y+h*.5,w*.25,min(h-1,V.hit)
    end
    if learned then
        im("image/interface/icon/icon_checkmark.png",bx-10,by,28)
        if not side then mid(action,bx+11,by,16,olive,bw-35,true) end
    else
        button(action,bx,by,bw,ready and command("learn",i),"green","learn_"..i,bh)
    end
end

local function skillLink(x1,y1,x2,y2,active)
    local c=active and olive or {.34,.25,.165}
    if y1==y2 then
        box(min(x1,x2)-2,y1-2,math.abs(x2-x1)+4,4,c)
        box(min(x1,x2),y1+2,math.abs(x2-x1),1,cream,.6)
    else
        box(x1-2,min(y1,y2),4,math.abs(y2-y1),c)
    end
end
local function skillTree(tree,p,selected,x,y,w,h)
    local span=w/3
    local tier1,tier2=y+h*.219,y+h*.713
    local rootSize=min(132,h*.311,span*.697)
    local childSize=min(span*.43,108,h*.306)
    local function node(i,cx,cy,sz,width)
        local k=tree[i]
        local state=C.nodeState(tree,p,i)
        local known=state=="known"
        local ready=state=="ready"
        local locked=state=="parent" or state=="other"
        local active=i==selected
        local cap=clamp(h*.066,22,31)
        local ly=cy+sz*.47+cap*.46
        local bw=min(width-5,i<=3 and span*.886 or span*.5-6)
        if active then
            local halo=display.newCircle(group,cx,cy,sz*.515)
            halo:setFillColor(.98,.78,.31,.62)
            halo.strokeWidth=2.7
            halo:setStrokeColor(.34,.19,.05)
        end
        hexBadge(k,cx,cy,sz,known,ready)
        if locked then
            local r=min(13,sz*.14)
            local tag=display.newCircle(group,cx+sz*.275,cy+sz*.242,r)
            tag:setFillColor(unpack(state=="other" and red or dark))
            im("image/interface/icon/icon_lock.png",tag.x,tag.y,r*1.13,r*1.34,cream)
        end
        local bg=active and dark or known and olive or cream
        box(cx-bw*.5,ly-cap*.5,bw,cap,ink,.83)
        box(cx-bw*.5+1,ly-cap*.5+1,bw-2,cap-2,bg,locked and not active and .62 or 1)
        mid(T(k[2],k[5]),cx,ly,i<=3 and 16 or 14.5,(active or known) and cream or ink,bw-6,true)
        local top=max(y,cy-max(sz*.54,V.hit*.5))
        local bottom=min(y+h,ly+cap*.5+2)
        hit(cx-width*.5,top,width,max(bottom-top,min(V.hit,y+h-top)),function()
            view.node,view.note,view.error=i,nil,nil
            draw()
        end,"node_"..i)
    end
    for i=1,3 do
        local cx=x+(i-.5)*span
        if i>1 then box(cx-span*.5,y+8,1,h-16,ink,.21) end
        local a=i*2+2
        local fork=y+h*.51
        skillLink(cx,tier1,cx,fork,C.has(p,tree[i][1]))
        for j=0,1 do
            local tx=cx+(j-.5)*span*.5
            local on=C.has(p,tree[a+j][1])
            skillLink(cx,fork,tx,fork,on)
            skillLink(tx,fork,tx,tier2,on)
        end
        local knot=display.newRect(group,cx,fork,10,10)
        knot.rotation=45
        knot:setFillColor(unpack(C.has(p,tree[i][1]) and olive or faded))
        knot.strokeWidth=1.5
        knot:setStrokeColor(unpack(cream))
        node(i,cx,tier1,rootSize,span-2)
        node(a,cx-span*.25,tier2,childSize,span*.5-1)
        node(a+1,cx+span*.25,tier2,childSize,span*.5-1)
    end
end

local function training(e,p)
    local tree=C.tree(e.id)
    local points,used=C.points(p),C.spent(p)
    if view.confirm=="reset" then
        local x,y,w,h=leaf(T("Reset training","Đặt lại kỹ năng"),e.name)
        prompt(x,y,w,h,T("Return %d skill points?","Hoàn lại %d điểm kỹ năng?",used),
            T("Only this companion's new training will be cleared. Level, original perks and equipment are kept.",
              "Chỉ xóa kỹ năng mới của đồng hành này. Giữ nguyên cấp, kỹ năng sẵn có và trang bị."),
            T("Keep skills","Giữ lại"),"keep_skills",T("Reset","Đặt lại"),command("retrain"),"confirm_reset")
        return T("No fee. You can choose different upgrades.","Miễn phí. Có thể chọn nâng cấp khác.")
    end
    view.node=view.node or C.initialNode(tree,p)
    local m=V
    local x,y,w,h=m.left,m.top,m.bw,m.bh
    local bar=max(53,m.hit)
    local bw=max(m.hit,min(128,w*.21))
    box(x+2,y+2,w-4,bar-4,{.19,.118,.05},.82)
    title(T("Points   %d","Điểm   %d",points),x+13,y+bar*.5,18,points>0 and green or cream,w*.285)
    local width=w-bw-w*.3-25
    local step=min(26,width*.44/6)
    local start=x+w*.30
    for k=1,6 do
        local a=display.newRect(group,start+(k-.5)*step,y+bar*.5,step*.55,step*.55)
        a.rotation=45
        a:setFillColor(unpack(k<=used and green or k<=used+points and gold or dark))
        a.strokeWidth=1.2
        a:setStrokeColor(unpack(muted))
    end
    label(T("Learned %d/6","Đã học %d/6",used),start+6*step+10,y+bar*.5,15,cream,width-step*6-10)
    button(T("Reset","Đặt lại"),x+w-bw*.5-8,y+bar*.5,bw,used>0 and not p.job and function()
        view.confirm="reset" view.note=nil draw()
    end,"normal","reset_skills")
    local panel=m.info>0 and 0 or min(h*.32,max(112,m.hit+14,h*.257))
    local th=h-panel-bar-3
    local map=im("image/texture/bg_paper_tree.jpg",x+w*.5,y+bar+th*.5,w-4,th)
    if map then map.alpha=.33 end
    skillTree(tree,p,view.node,x+4,y+bar,w-8,th)
    if m.info>0 then nodeDetail(e,p,tree,view.node,m.right+7,m.start,m.info,m.body,true)
    else nodeDetail(e,p,tree,view.node,x+2,y+h-panel,w-4,panel,false) end
    return trainingHint(e,p)
end

local function animal(e)
    local obj,a=e.animal,main.ally
    local done=e.done
    local can,reason=a:checkAccess{id=e.id,isCommand=true}
    local x,y,w,h=leaf(T("Field orders","Nhiệm vụ"),e.status)
    local function shortcut(action) return function() C.animal(obj,action) end end
    local cards={
        {"image/ally_perks/search_component.png",done and T("Collect","Nhận đồ") or T("Assignments","Giao việc"),(done or can) and shortcut("assign"),done and "Collect" or "Assignments"},
        {"image/interface/icon/icon_star.png",T("Open record","Hồ sơ"),shortcut(),"record"},
        {stat.hp,T("Heal","Chữa trị"),a:checkNeedHealing{id=e.id} and shortcut("heal"),"Heal"},
        {stat.food,T("Feed","Cho ăn"),a:checkNeedFeed{obj=obj} and shortcut("feed"),"Feed"},
    }
    local cellH=h*.391
    rule(x,y+cellH,w)
    box(x+w/2,y+9,1,cellH*2-19,ink,.22)
    for i,t in ipairs(cards) do
        local cx=x+((i-1)%2+.5)*w/2
        local cy=y+(floor((i-1)/2)+.5)*cellH
        local size=min(cellH*.43,61)
        local offset=min(cellH*.235,41)
        im(t[1],cx,cy-offset,size,size,i==2 and {.63,.36,.07} or nil)
        button(t[2],cx,cy+offset,min(165,w*.42),t[3],i==1 and "green" or "normal",t[4],min(V.hit,cellH*.5))
    end
    rule(x,y+cellH*2,w)
    local hint=e.id=="raven" and T("Parts and medicine searches mark routes for Viktor and Nina.","Tìm phụ tùng và thuốc để dò đường cho Viktor và Nina.") or
        T("Give orders, collect finds or review learned perks.","Giao việc, nhận đồ hoặc xem kỹ năng đã học.")
    para(hint,x+8,y+h*.895,w-16,h*.19,16,faded)
    if not done and not can and reason then return reason end
    return e.id=="raven" and T("A marked route saves one hour on the next trip.","Dò đường rút ngắn một giờ cho chuyến tiếp theo.") or
        T("Health and food are shown as percentages.","Máu và độ no hiển thị theo phần trăm.")
end

local pages={[1]=orders,[2]=equipment,[4]=care}
draw=function()
    local s=C.state()
    if not view or not s or C.world()~=view.character then return C.close(true) end
    if not frame then shell() end
    if group then display.remove(group) end
    group=display.newGroup()
    frame:insert(group)
    local e,joined,n=roster(entries(s))
    header(e,s,joined,n)
    local studying=e.joined and view.tab==3
    if not studying or V.band>0 or view.confirm then record(e) end
    local footer
    if studying then footer=training(e,e.p)
    elseif e.animal then footer=animal(e)
    elseif not e.joined then footer=recruit(e)
    else footer=pages[view.tab](e,e.p) end
    local m=V
    mid(view.note or footer,m.w/2,m.h-m.pad-m.foot*.5,16,view.error and {1,.48,.32} or view.note and green or cream,m.iw-24)
end

-- For desktop testing only. Insets and dpScale are in Solar2D content units.
-- Clear the override with no arguments to resume using the device safe area.
function C.setSimulatedViewport(w,h,insets)
    override=nil
    if w and h then
        local o=type(insets)=="table" and insets or {left=insets,right=insets}
        local width,height=min(w,display.actualContentWidth),min(h,display.actualContentHeight)
        local l,r=max(0,o.left or 0),max(0,o.right or 0)
        local t,b=max(0,o.top or 0),max(0,o.bottom or 0)
        if width>l+r and height>t+b then
            override={w=width,h=height,mobile=o.mobile~=false,dp=max(.01,o.dpScale or 1),
                left=l,right=r,top=t,bottom=b}
        end
    end
    if view then shell() draw() end
end

function C.canOpen()
    return C.world() and main.game and main.ally and not main.cache:get("isBattle") and not main.cache:get("isAnimBattle") and not C.fight
end

function C.close(reset)
    if reset then lastOwner,lastId=nil,nil end
    if not stage then return end
    if not reset and view then lastOwner,lastId=owner,view.selected end
    local resume=paused and not reset and owner==C.world()
    display.remove(stage)
    stage,frame,shade,group,owner,view,paused=nil,nil,nil,nil,nil,nil,nil
    if resume then main.game:timeResume() end
end

-- Use the loader's modal layer so map HUD buttons stay behind the roster.
-- Dismiss only a visible legacy dossier when switching to Companions.
local function attachRoster()
    local old=_G.MercenaryCompanion
    if old and old.UI and old.UI.isOpen and old.closeDossier then
        local ok,visible=pcall(old.UI.isOpen)
        if ok and visible then pcall(old.closeDossier) end
    end
    if type(C.api.getOverlayLayer)=="function" then
        local ok,layer=pcall(C.api.getOverlayLayer)
        if ok and layer and layer.insert and stage.parent~=layer then layer:insert(stage) end
    end
    stage:toFront()
end

function C.open(id)
    if not C.canOpen() or not C.state() then return false end
    if stage and owner~=C.world() then C.close(true) end
    if not stage then
        owner=C.world()
        paused=not main.game:checkPause()
        if paused then main.game:timePause() end
        stage=display.newGroup()
        shade=display.newRect(stage,display.contentCenterX,display.contentCenterY,display.actualContentWidth*2,display.actualContentHeight*2)
        shade:setFillColor(.035,.024,.015,.82)
        shade:addEventListener("touch",ignore)
        shade:addEventListener("tap",ignore)
    end
    local ok,err=pcall(function()
        attachRoster()
        if not id then
            for _,e in ipairs(entries(C.state())) do
                if e.done then id=e.id break end
            end
        end
        view={character=owner,selected=id or (owner==lastOwner and lastId) or "boris",tab=1}
        draw()
    end)
    if not ok then
        C.close()
        print("[companion_overhaul] roster "..tostring(err))
        return false
    end
    return true
end

function C.isOpen() return stage~=nil end
back=function()
    if view.pick or view.confirm or view.route then show(view.tab) else C.close() end
end

function C.listen()
    if subscribed or not Runtime then return end
    subscribed=true
    Runtime:addEventListener("resize",function() if view and frame then shell() draw() end end)
    Runtime:addEventListener("key",function(ev)
        local k=ev.keyName
        if view and (k=="back" or k=="escape" or k=="j") then
            if ev.phase=="up" then
                if k=="j" then C.close() else back() end
            end
            return true
        end
        if k=="j" and ev.phase=="up" and C.canOpen() and not main.game:checkPause() then return C.open() end
        return false
    end)
end
