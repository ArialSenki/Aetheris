-- Coordinates are logical pixels, including on rotated and scaled outputs.
local function clamp(n, low, high)
    return math.max(low, math.min(high, n))
end

-- HL.Monitor.size reports native pixels before rotation; reservations,
-- window extents and absolute pointer positions use logical pixels.
local function logicalSize(m)
    local width,height=m.size.width,m.size.height
    local scale=tonumber(m.scale) or 1
    if scale<=0 then scale=1 end
    if (tonumber(m.transform) or 0)%2==1 then width,height=height,width end
    return math.floor(width/scale+.5),math.floor(height/scale+.5)
end

-- Hyprland's outer gap is measured from the reserved work area to the
-- border. Each tile contributes its own inner gap and border at a split.
local function gaps(name)
    local g=hl.get_config("general."..name)
    if type(g)=="table" then return g end
    local v=tonumber(g) or 0
    return {left=v,right=v,top=v,bottom=v}
end

local function area(m)
    local r,outer,inner=m.reserved,gaps("gaps_out"),gaps("gaps_in")
    local b=hl.get_config("general.border_size") or 1
    local x,y=m.x+r.left+outer.left+b,m.y+r.top+outer.top+b
    local width,height=logicalSize(m)
    width,height=width-r.left-r.right,height-r.top-r.bottom
    return {x=x,y=y,w=width-outer.left-outer.right-2*b,h=height-outer.top-outer.bottom-2*b,
        midX=m.x+r.left+math.floor(width/2),midY=m.y+r.top+math.floor(height/2),
        left=inner.left+b,right=inner.right+b,top=inner.top+b,bottom=inner.bottom+b}
end

local function half(a,left,top)
    local x,y,w,h=a.x,a.y,a.w,a.h
    if left==true then w=a.midX-a.right-x
    elseif left==false then x=a.midX+a.left;w=a.x+a.w-x end
    if top==true then h=a.midY-a.bottom-y
    elseif top==false then y=a.midY+a.top;h=a.y+a.h-y end
    if w<1 or h<1 then return end
    return {x=x,y=y,w=w,h=h}
end

local function zone(m, p, a)
    a = a or area(m)
    local l, r = p.x-a.x, a.x+a.w-p.x
    local t, b = p.y-a.y, a.y+a.h-p.y
    local horizontal = math.min(l,r)
    local vertical = math.min(t,b)
    -- Enter the zone before the physical seam between outputs. The
    -- pointer remains unconstrained if the user continues to the next one.
    local side=clamp(math.floor(a.w*.05),80,116)
    local endZone=clamp(math.floor(a.h*.065),52,84)
    if horizontal>side and vertical>endZone then return end
    local corner = horizontal<=side+45 and vertical<=endZone+44
    if corner then
        local left,top=l<r,t<b
        return half(a,left,top),"tile",3,(top and 0 or 2)+(left and 1 or 2)
    end
    if vertical<=endZone then
        if t<b then return a,"max",9,1 end
        return half(a,nil,false),"tile",2,2
    end
    return half(a,l<r,nil),"tile",1,l<r and 1 or 2
end

local function place(w, rect)
    local resized=w.size.x ~= rect.w or w.size.y ~= rect.h
    if resized then
        hl.dispatch(hl.dsp.window.resize({window=w,x=rect.w,y=rect.h,relative=false}))
    end
    if resized or w.at.x ~= rect.x or w.at.y ~= rect.y then
        hl.dispatch(hl.dsp.window.move({window=w,x=rect.x,y=rect.y,relative=false}))
    end
end

-- Steam creates toast surfaces as normal X11 windows, sometimes with
-- a temporary web-helper title. Never offer, resize or raise those.
local function ignored(w, covered)
    if not w or (w.accepts_input==false and not covered) then return true end
    if w.class~="steam" then return false end
    local name=(w.title or ""):lower()
    return name:match("^notificationtoasts_") or (w.initial_title or ""):lower():match("^notificationtoasts_")
        or name=="steamwebhelper" or name:match("^about:blank%?createflags=")
end

-- Proton also assigns a game class to the mod manager. Only accept that
-- class after dialogos.py verified ModOrganizer.exe for this stable window.
local function hasTag(w,name)
    for _,tag in ipairs(w.tags or {}) do
        if tag==name then return true end
    end
    return false
end

local function organizer(w)
    if not w or not w.xwayland or w.content_type=="game" or not w.size or w.size.x<650 or w.size.y<210
        or not (w.title or ""):find("Mod Organizer 2: Revamped v%d") or hasTag(w,"aetheris-dialog")
        or hasTag(w,"aetheris-mo2-dialog") or hasTag(w,"game") then return false end
    if w.class=="steam_proton" and not hasTag(w,"game*") then return true end
    return (w.class=="steam_proton" or (w.class or ""):match("^steam_app_%d+$")~=nil)
        and hasTag(w,"aetheris-mo2")
end
local function eligible(w,minimized)
    if ignored(w,minimized) or not w.mapped or (not minimized and (not w.visible or (w.workspace and w.workspace.visible==false)))
        or w.hidden or w.pinned or w.group or (w.fullscreen or 0)>=2 or w.content_type=="game" then return false end
    local class=w.class or ""
    if class:match("^steam_app_") or class=="steam_proton" then
        return organizer(w) or (w.xwayland and w.floating and hasTag(w,"aetheris-mo2-dialog")
            and hasTag(w,"aetheris-dialog") and not hasTag(w,"game"))
    end
    return class~="gamescope" and class~="polkit-gnome-authentication-agent-1"
end

local function box(w)
    return {x=w.at.x, y=w.at.y, w=w.size.x, h=w.size.y}
end

-- XWayland clients may reserve a title strip without starting a compositor
-- move. Only grab empty space: Steam menus, account, friends, notifications
-- and window buttons must still receive their own clicks.
local function headerAt(w,x,y)
    if y<4 or y>=34 then return false end
    if w.class=="Chatgpt" then return x>=360 and x<w.size.x-110 end
    if w.class~="steam" or w.title~="Steam" or w.initial_title~="Steam" then return false end
    return x>=300 and x<w.size.x-435
end

-- Hyprland computes the initial offset as it starts a grab. With a
-- nonzero threshold it discards the first motion (often a whole input
-- packet). Bypass it for this dispatch only, never for a maximized tile:
-- grabbing that one immediately would unmaximize it on a plain click.
local function beginMove(w)
    local drag=hl.dsp.window.drag()
    local threshold=w.floating and (w.fullscreen or 0)==0 and hl.get_config("binds.drag_threshold")
    if type(threshold)~="number" or threshold<=0 then return hl.dispatch(drag) end
    hl.config({binds={drag_threshold=0}})
    local ok,result=pcall(hl.dispatch,drag)
    hl.config({binds={drag_threshold=threshold}})
    if not ok then error(result) end
    return result
end

local function sameRect(a,b)
    return a and b and math.abs(a.x-b.x)<=4 and math.abs(a.y-b.y)<=4
        and math.abs(a.w-b.w)<=4 and math.abs(a.h-b.h)<=4
end

local function projected(r,a,b)
    local function scale(n,from,to) return math.floor(n*to/from+0.5) end
    local width=clamp(scale(r.w,a.w,b.w),1,b.w)
    local height=clamp(scale(r.h,a.h,b.h),1,b.h)
    return {x=b.x+clamp(scale(r.x-a.x,a.w,b.w),0,b.w-width),
        y=b.y+clamp(scale(r.y-a.y,a.h,b.h),0,b.h-height),w=width,h=height,tiled=r.tiled}
end

-- Prefer an adjacent output on the same row, including those with a
-- different scale or a negative origin. Never wrap at the outer edge.
local function neighbour(m,dir)
    local best,distance
    local width,height=logicalSize(m)
    for _,v in ipairs(hl.get_monitors()) do
        if v.name~=m.name and v.enabled~=false and not v.is_mirror and v.dpms_status~=false then
            local vw,vh=logicalSize(v)
            local dx=dir=="left" and m.x-v.x-vw or v.x-m.x-width
            if dx>=-1 then
                local dy=math.max(m.y-v.y-vh,v.y-m.y-height,0)
                local score=dx+dy*2+math.abs(v.y+vh/2-m.y-height/2)*.1
                if not best or score<distance then best,distance=v,score end
            end
        end
    end
    return best
end

local function setup(settings, under_pointer, detach, publish, offer, makeDivider, layouts, grips, buttons, cancelStartup, restoreMax, gameBelow)
    local shown, shownRect, shownOutput
    local function preview(rect,m)
        if not publish or (shown~=nil and rect==shownRect and (not rect or m.name==shownOutput)) then return end
        shownRect,shownOutput=rect,m and m.name
        local nextValue = ""
        if rect and m and m.name:match("^[%w_%.%-]+$") then
            nextValue=string.format("%s %.0f %.0f %.0f %.0f",m.name,rect.x-m.x,rect.y-m.y,rect.w,rect.h)
        end
        if nextValue ~= shown then
            publish(nextValue)
            shown=nextValue
        end
    end
    preview(nil)
    local state, timer, sample
    local saved, snapped = {}, {}
    local paired,waiting={},{}
    local function unlink(id)
        local row=paired[id]
        if row then paired[row.peer]=nil end
        paired[id],waiting[id]=nil,nil
    end
    -- A choice is valid only for this split and the exact clients present
    -- when the pointer was released. Never use titles as window selectors.
    local pending, expiry
    local serial=0
    local function dismiss()
        if not pending then return end
        pending=nil
        if expiry then expiry:set_enabled(false) end
        offer("")
    end
    if offer then offer("") end

    local function identity(w)
        return {id=w.stable_id,addr=w.address,pid=w.pid,ws=w.workspace.id,monitor=w.monitor.name}
    end
    local function candidate(w,minimized)
        return eligible(w,minimized) and w.workspace and (minimized or not w.workspace.special) and w.monitor
            and w.pid and w.pid>0 and w.address:match("^0x%x+$")
            and w.class~="org.freedesktop.impl.portal.desktop.gtk"
            and w.class~="pinentry" and not w.class:match("^pinentry%-")
    end
    local function ordinary(w)
        return (w.fullscreen_client or 0)<2 and w.class~="org.quickshell"
            and not w.class:match("^polkit%-") and not w.class:match("^pinentry")
            and not hasTag(w,"aetheris-dialog") and not hasTag(w,"aetheris-mo2-dialog")
            and not hasTag(w,"game") and (not hasTag(w,"game*") or organizer(w))
    end
    -- Native on-screen placement can shift an oversized client but cannot
    -- shrink it. Bound only the overflowing dimensions at map time. Never
    -- fight minimum sizes, manual drags or later fullscreen transitions.
    hl.on("window.open",function(w)
        if not w or not w.floating or w.fullscreen~=0 or (w.fullscreen_client or 0)~=0
            -- XWayland can report visible=false before the first frame.
            or w.accepts_input==false or not candidate(w,w.active) or w.workspace.special
            or not ordinary(w) or organizer(w) or not w.monitor.reserved then return end
        local a=area(w.monitor)
        if a.w<1 or a.h<1 or (w.size.x<=a.w and w.size.y<=a.h) then return end
        local width,height=math.min(w.size.x,a.w),math.min(w.size.y,a.h)
        place(w,{x=clamp(w.at.x,a.x,a.x+a.w-width),y=clamp(w.at.y,a.y,a.y+a.h-height),
            w=width,h=height})
    end)
    local function resolve(row)
        if not row then return end
        local w=hl.get_window("address:"..row.addr)
        if candidate(w) and w.stable_id==row.id and w.pid==row.pid and w.workspace.id==row.ws
            and w.monitor.name==row.monitor then return w end
    end

    -- A client can enforce a wider minimum after the resize was dispatched.
    -- Recheck once, but never move a window the user has since dragged away.
    local fits,fitTimer={}
    local function fitVisible()
        fitTimer:set_enabled(false)
        local pendingFits=fits
        fits={}
        for _,check in pairs(pendingFits) do
            local w=resolve(check.owner)
            local target=check.rect
            if w and w.floating and w.fullscreen==0 and (not state or state.id~=w.stable_id)
                and math.abs(w.at.x-target.x)<=4 and math.abs(w.at.y-target.y)<=4 then
                local a=area(w.monitor)
                local x=math.min(math.max(w.at.x,a.x),a.x+a.w-w.size.x)
                local y=clamp(w.at.y,a.y,a.y+a.h-w.size.y)
                if x~=w.at.x or y~=w.at.y then
                    hl.dispatch(hl.dsp.window.move({window=w,x=x,y=y,relative=false}))
                    if grips and grips.refresh then grips.refresh() end
                end
                if pending and pending.first.id==w.stable_id and
                    (math.abs(w.size.x-target.w)>4 or math.abs(w.size.y-target.h)>4) then dismiss() end
            end
        end
    end
    local function placeVisible(w,r)
        place(w,r)
        if not w.xwayland or not candidate(w) then return end
        fits[w.stable_id]={owner=identity(w),rect=r}
        if not fitTimer then
            fitTimer=hl.timer(fitVisible,{timeout=220,type="repeat"})
        else
            fitTimer:set_enabled(false)
            fitTimer:set_enabled(true)
        end
    end

    local divider=makeDivider and makeDivider({
        settings=settings,area=area,candidate=candidate,place=place,identity=identity,resolve=resolve,
        remember=function(w,r)
            snapped[w.stable_id]=r
            local row=paired[w.stable_id]
            if row then row.slot=r end
        end
    })
    -- Coalesce adjacent free quarters only on the same side. The chooser
    -- can take the whole space or put its unused half back in the queue.
    local function vacancy(a,target,remaining)
        if not remaining then
            if target.h==a.h and target.w<a.w and target.y==a.y then
                return half(a,target.x~=a.x,nil)
            end
            return
        end
        if #remaining>=2 then
            for _,left in ipairs({target.x~=a.x,target.x==a.x}) do
                local t,b=half(a,left,true),half(a,left,false)
                local first,second
                for i,r in ipairs(remaining) do
                    if sameRect(t,r) then first=i elseif sameRect(b,r) then second=i end
                end
                if first and second then
                    table.remove(remaining,math.max(first,second))
                    table.remove(remaining,math.min(first,second))
                    return half(a,left,nil)
                end
            end
        end
        return table.remove(remaining,1)
    end
    local function subdivisions(a,r)
        local choices={}
        if r.y==a.y and r.h==a.h then
            local y=a.midY+a.top
            if a.midY-a.bottom-r.y>=240 and r.y+r.h-y>=240 then
                choices[1]={x=r.x,y=r.y,w=r.w,h=a.midY-a.bottom-r.y}
                choices[2]={x=r.x,y=y,w=r.w,h=r.y+r.h-y}
                return choices,"zones:12 "
            end
        elseif r.x==a.x and r.w==a.w then
            local x=a.midX+a.left
            if a.midX-a.right-r.x>=260 and r.x+r.w-x>=260 then
                choices[3]={x=r.x,y=r.y,w=a.midX-a.right-r.x,h=r.h}
                choices[4]={x=x,y=r.y,w=r.x+r.w-x,h=r.h}
                return choices,"zones:34 "
            end
        end
        return choices,""
    end
    local function minimizedHere(other,ws)
        return buttons and ws and other and other.workspace and other.workspace.special
            and tonumber((buttons.origin(other)))==ws
    end
    local function suggest(w,m,target,remaining,used,restored)
        local _,snap,assist=settings()
        if not offer or not snap or not assist or not candidate(w,restored) or w.monitor.name~=m.name then return end
        local a=area(m)
        local rect=vacancy(a,target,remaining)
        if not rect or rect.w<260 or rect.h<240 then return end
        used=used or {}
        used[w.stable_id]=true
        local rows,allowed={},{}
        for _,other in ipairs(hl.get_windows({mapped=true})) do
            local minimized=minimizedHere(other,w.workspace.id)
            if not used[other.stable_id] and candidate(other,minimized) and ordinary(other)
                and (other.fullscreen or 0)==0 and (minimized or other.workspace.id==w.workspace.id
                    or other.monitor.name~=m.name) then
                local row=identity(other)
                row.minimized=minimized
                allowed[row.addr]=row
                table.insert(rows,row.addr..":"..tostring(row.pid))
            end
        end
        if #rows==0 then return end
        dismiss()
        serial=serial+1
        local token=tostring(os.time()).."-"..serial
        local choices,zones=subdivisions(a,rect)
        pending={token=token,first=identity(w),allowed=allowed,rect=rect,source=target,area=a,
            remaining=remaining or {},used=used,choices=choices}
        offer(string.format("%s %s %.0f %.0f %.0f %.0f %s %d %s%s",token,m.name,rect.x-m.x,
            rect.y-m.y,rect.w,rect.h,w.address,w.pid,zones,table.concat(rows," ")))
        if not expiry then
            expiry=hl.timer(dismiss,{timeout=30000,type="repeat"})
        else
            expiry:set_enabled(false)
            expiry:set_timeout(30000)
            expiry:set_enabled(true)
        end
    end

    local function choose(token,address,pid,position)
        local request=pending
        if not request or token~=request.token then return false end
        dismiss()
        if not address or address=="" then return false end
        local first=resolve(request.first)
        local row=request.allowed[address]
        if position==nil then position=0 end
        local r=position==0 and request.rect or request.choices[position]
        if not first or not first.floating or first.fullscreen~=0 or not row or row.pid~=pid or not r then return false end
        local bounds=area(first.monitor)
        for k,v in pairs(request.area) do if bounds[k]~=v then return false end end
        if not sameRect(box(first),request.source) then return false end
        local w=hl.get_window("address:"..row.addr)
        if not w or w.stable_id~=row.id or w.pid~=pid or (w.fullscreen or 0)~=0
            or not candidate(w,row.minimized) or not ordinary(w) or w.workspace.id~=row.ws
            or w.monitor.name~=row.monitor then return false end
        if row.minimized then
            if not minimizedHere(w,first.workspace.id) or not buttons.restore(w,true) then return false end
            -- Within this same dispatch, Hyprland has already changed the
            -- workspace but won't mark the surface visible until it repaints.
            if not candidate(w,true) or w.workspace.special or w.workspace.visible==false
                or w.workspace.id~=first.workspace.id or not w.accepts_input then return false end
        end
        if position~=0 then
            table.insert(request.remaining,1,request.choices[position%2==1 and position+1 or position-1])
        end
        local prev=box(w)
        if w.monitor.name~=first.monitor.name then
            local source=area(w.monitor)
            hl.dispatch(hl.dsp.window.move({window=w,monitor=first.monitor.name,follow=true}))
            if not w.monitor or w.monitor.name~=first.monitor.name then return false end
            prev=projected(saved[w.stable_id] or prev,source,bounds)
            saved[w.stable_id]=nil
        end
        prev.tiled=prev.tiled or not w.floating
        if not w.floating and not detach(w,r.x,r.y,r.w,r.h) then return false end
        saved[w.stable_id]=saved[w.stable_id] or prev
        snapped[w.stable_id]=r
        placeVisible(w,r)
        if divider then divider.refresh() end
        if grips then grips.refresh() end
        hl.dispatch(hl.dsp.focus({window=w}))
        hl.dispatch(hl.dsp.window.alter_zorder({mode="top",window=w}))
        if request.remaining and #request.remaining>0 then
            suggest(w,first.monitor,r,request.remaining,request.used,row.minimized)
        end
        return true
    end

    local function stop()
        if layouts then layouts.hide() end
        preview(nil)
        if timer then
            timer:set_enabled(false)
            if state and state.outer then timer:set_timeout(16) end
        end
        if state and state.outer and state.marked then
            local w=hl.get_window("address:"..state.addr)
            if w and w.mapped and w.stable_id==state.id then
                hl.dispatch(hl.dsp.window.tag({window=w,tag="-aetheris-resizing"}))
            end
        end
        if state and state.shifted and grips then grips.resume() end
        state = nil
    end
    local function start(w, super, outer)
        if state then stop() end
        local mode = settings()
        if mode == "2" or not eligible(w) then return end
        local p = hl.get_cursor_pos()
        if not p then return end
        local x, y = p.x - w.at.x, p.y - w.at.y
        -- Ignore document selections, scrollbars, controls and resizing.
        if not super and not outer and (y < 3 or y > 80 or x < 5 or x >= w.size.x-5) then return end
        local header = not super and not outer and (headerAt(w,x,y) or (grips and grips.hit(w,p)))
        local previous=snapped[w.stable_id]
        if previous and w.fullscreen~=1 and (not w.floating or math.abs(previous.w-w.size.x)>3 or math.abs(previous.h-w.size.y)>3) then
            saved[w.stable_id],snapped[w.stable_id]=nil,nil
        end
        state = {addr=w.address, id=w.stable_id, from=box(w), px=p.x, py=p.y, x=x, y=y,
            tiled=not w.floating, maximized=w.fullscreen==1, header=header,
            super=super, outer=outer, ticks=0, shifted=false}
        local m=hl.get_monitor_at_cursor()
        if m then
            local a=area(m)
            state.origin=m.name
            state.output,state.area=m.name,a
            -- A horizontal pull on an already top-aligned title bar should
            -- not maximize it unless the pointer actually approaches the top.
            state.atTop=p.y<=a.y+clamp(math.floor(a.h*.065),52,84)
            state.tall=w.size.y>=a.h-4 or (w.size.x>=a.w*.95 and w.size.y>=a.h*.90)
        end
        if not timer then
            timer=hl.timer(function() sample(false) end,{timeout=outer and 8 or 16,type="repeat"})
        else
            if outer then timer:set_timeout(8) end
            timer:set_enabled(true)
        end
    end
    local function restoreSize(s, p, a)
        local old = saved[s.id] or s.from
        local width, height = old.w, old.h
        if width >= a.w*.95 and height >= a.h*.90 then
            width, height = math.floor(a.w*.68), math.floor(a.h*.75)
        elseif height>=a.h-4 or (old==s.from and s.tall) then
            -- A restored half or a resized split may have no earlier free
            -- geometry (e.g. after a reload). Leave space to move it vertically.
            height=math.min(height,math.floor(a.h*.76))
        end
        width, height = math.min(width,a.w), math.min(height,a.h)
        return {x=math.floor(p.x-s.x/s.from.w*width), y=math.floor(p.y-math.min(s.y,height-10)),
                w=width, h=height}
    end
    sample=function(released)
        local s=state
        if not s then return end
        s.ticks=s.ticks+1
        local p=hl.get_cursor_pos()
        if not p or s.ticks>(s.outer and 3600 or 1800) then stop();return end
        local dx, dy=p.x-s.px,p.y-s.py
        if not s.shifted and dx*dx+dy*dy<64 then
            if released then stop() end
            return
        end
        -- Don't poll the window list while resting in the interior. Edge
        -- dwell still gets all its ticks until the layout tray has appeared.
        if not released and s.shifted and p.x==s.lastX and p.y==s.lastY
            and (not s.hover or s.menu) then return end
        local w=hl.get_window("address:"..s.addr)
        local m=hl.get_monitor_at_cursor()
        local mode, snap=settings()
        if mode=="2" or not m or not eligible(w) or w.stable_id~=s.id then
            stop()
            return
        end
        if released or m.name~=s.output then
            s.output,s.area=m.name,area(m)
        end
        local a=s.area
        s.lastX,s.lastY=p.x,p.y
        -- A native drag has no client under the pointer in the outer
        -- gap. Move only the verified client, preserving the initial offset.
        if s.outer then
            if (w.fullscreen or 0)~=0 or not w.workspace or w.workspace.special then stop();return end
            if not s.marked then
                if s.tiled and not detach(w,s.from.x,s.from.y,s.from.w,s.from.h) then stop();return end
                if not w.floating then stop();return end
                s.marked=true
                hl.dispatch(hl.dsp.window.tag({window=w,tag="+aetheris-resizing"}))
                hl.dispatch(hl.dsp.window.alter_zorder({mode="top",window=w}))
            end
            if not w.floating then stop();return end
            local x,y=math.floor(s.from.x+dx),math.floor(s.from.y+dy)
            if w.at.x~=x or w.at.y~=y then
                hl.dispatch(hl.dsp.window.move({window=w,x=x,y=y,relative=false}))
            end
        end
        local moved=math.abs(w.at.x-s.from.x)+math.abs(w.at.y-s.from.y)>3
        local resized=math.abs(w.size.x-s.from.w)+math.abs(w.size.y-s.from.h)>4
        if w.floating and moved and (not resized or s.tiled or s.maximized) then
            if not s.shifted and grips then grips.pause() end
            s.shifted=true
            if s.tiled then s.last=box(w) end
        end
        local target,kind,remaining
        if s.shifted and snap then
            local raw,action,id,index=zone(m,p,a)
            if s.atTop and (m.name~=s.origin or (p.y<=a.y+3 and (not s.outer or dy<=-6)) or not raw or action~="max") then
                s.atTop=false
            end
            if s.atTop then raw,action,id,index=nil,nil,nil,nil end
            if layouts then
                target,kind,remaining=layouts.select(s,m,p,a,raw,action,id,index)
            else
                target,kind=raw,action
            end
        end
        if not released then
            if s.shifted and snap then preview(target,m) end
            return
        end
        stop()
        if divider then divider.refresh() end
        if not s.shifted or (not w.active and not s.outer) then return end
        -- A native title-bar grab can put its tile back just before release.
        if not w.floating and s.tiled and s.last then
            local r=s.last
            if not detach(w,r.x,r.y,r.w,r.h) then return end
        end
        if not w.floating or (w.fullscreen or 0)~=0 then return end
        local final=box(w)
        -- Absolute positioning alone does not reassign the workspace in
        -- Hyprland. Move to the actual output first, then set the rectangle.
        if w.monitor and w.monitor.name ~= m.name and not (w.workspace and w.workspace.special) then
            hl.dispatch(hl.dsp.window.move({window=w,monitor=m.name,follow=true}))
        end
        if snap and target then
            saved[s.id]=saved[s.id] or s.from
            snapped[s.id]=target
            if kind=="max" then
                hl.dispatch(hl.dsp.window.fullscreen({window=w,mode="maximized",action="set"}))
            else
                placeVisible(w,target)
                suggest(w,m,target,remaining)
            end
        else
            local r=(saved[s.id] or s.tall) and restoreSize(s,p,a) or final
            saved[s.id],snapped[s.id]=nil,nil
            -- Keep the title bar reachable on the destination output.
            r.w, r.h = math.min(r.w,a.w), math.min(r.h,a.h)
            r.x=clamp(r.x,a.x,a.x+a.w-r.w)
            r.y=clamp(r.y,a.y,a.y+a.h-r.h)
            placeVisible(w,r)
        end
    end
    hl.on("workspace.active",function()
        if state and state.outer then stop() end
        if pending and not resolve(pending.first) then dismiss() end
    end)
    hl.on("config.unload",function() if state and state.outer then stop() end end)
    hl.on("monitor.layout_changed",function()
        dismiss()
        if state then state.output=nil end
    end)
    hl.on("window.close",function(w)
        if w and w.stable_id then
            fits[w.stable_id]=nil
            saved[w.stable_id],snapped[w.stable_id]=nil,nil
            if state and state.id==w.stable_id then stop() end
            if pending and pending.first.id==w.stable_id then dismiss() end
        end
    end)
    -- Hyprland swallows the release of a native drag. Only claim its
    -- matching press on the empty title strip. Pass through every other
    -- press (also on callback errors via auto_consuming).
    local pass={ok=true,pass_event=true}
    local dragging,tap,timeout,splitting,outerHeld
    local function titleClick(s)
        local p=hl.get_cursor_pos()
        if not s or s.shifted or not p or math.abs(p.x-s.px)>3 or math.abs(p.y-s.py)>3 then
            tap=nil
            return
        end
        if tap and tap.id==s.id and math.abs(tap.x-p.x)<=4 and math.abs(tap.y-p.y)<=4 then
            tap=nil
            local w=hl.get_window("address:"..s.addr)
            if eligible(w) and w.stable_id==s.id then
                hl.dispatch(hl.dsp.window.fullscreen({window=w,mode="maximized"}))
            end
        else
            tap={id=s.id,x=p.x,y=p.y}
            if not timeout then
                timeout=hl.timer(function()timeout:set_enabled(false);tap=nil end,{timeout=360,type="repeat"})
            else
                timeout:set_enabled(false)
                timeout:set_timeout(360)
                timeout:set_enabled(true)
            end
        end
    end
    hl.bind("mouse:272",function()
        if cancelStartup then cancelStartup() end
        if outerHeld then
            outerHeld=false
            local s=state
            sample(true)
            titleClick(s)
            return {ok=true}
        end
        if splitting then
            splitting=false
            divider.finish()
            if grips then grips.resume() end
            return {ok=true}
        end
        if dragging then
            dragging=false
            local result=hl.dispatch(hl.dsp.window.drag())
            local s=state
            sample(true)
            titleClick(s)
            return result
        end
        if pending then
            local p,r=hl.get_cursor_pos(),pending.rect
            if p and p.x>=r.x and p.x<r.x+r.w and p.y>=r.y and p.y<r.y+r.h then return pass end
            dismiss()
        end
        if grips and grips.buttons and grips.buttons.hit(hl.get_cursor_pos()) then return pass end
        if settings()=="2" then return pass end
        local w,ambiguous=under_pointer()
        if ambiguous then return pass end
        if divider and divider.start(w) then
            splitting=true
            if grips then grips.pause() end
            tap=nil
            return {ok=true,request_release=true}
        end
        if not w and grips and grips.edge then
            local edge=grips.edge(hl.get_cursor_pos())
            if edge then
                start(edge,false,true)
                if state then
                    outerHeld=true
                    return {ok=true,request_release=true}
                end
            end
        end
        start(w,false)
        if state and state.header then
            -- A press on a verified free title strip selects its own window,
            -- even when the previous monitor had no focused client.
            if not w.active then
                hl.dispatch(hl.dsp.focus({window=w}))
                if not w.active then stop();return pass end
            end
            local result=beginMove(w)
            dragging=true
            return result
        end
        tap=nil
        return pass
    end,{auto_consuming=true,description="Aetheris · Arrastrar desde el título"})
    hl.bind("mouse:272",function()
        if splitting then splitting=false;divider.finish();if grips then grips.resume() end end
        outerHeld=false
        if state and not state.super then sample(true) end
    end,{release=true,non_consuming=true,ignore_mods=true,description="Aetheris · Ajustar al soltar"})
    -- Explicit shortcuts are independent of edge detection. Never race
    -- an active mouse grab or act on a recycled compositor address.
    local function keyboardAllowed(w)
        local mode=settings()
        if (mode~="0" and mode~="1") or state or splitting or dragging or outerHeld
            or not candidate(w) or not ordinary(w) or not w.stable_id or not w.workspace.id
            or w.monitor.active_special_workspace or w.monitor.enabled==false then return false end
        local owner=w.workspace.fullscreen_window
        if owner and owner.stable_id~=w.stable_id then return false end
        return resolve(identity(w))~=nil
    end
    local function refreshKeys()
        if divider then divider.refresh() end
        if grips then grips.refresh() end
    end
    local function maximize(w,enable)
        hl.dispatch(hl.dsp.window.fullscreen({window=w,mode="maximized",action=enable and "set" or "unset"}))
        return w.fullscreen==(enable and 1 or 0)
    end
    local function currentSlot(w,a)
        local key=w.stable_id
        local current=box(w)
        if not w.floating or not sameRect(snapped[key],current) then
            saved[key],snapped[key]=nil,nil
        end
        if w.floating and layouts and layouts.identify then
            local id,index=layouts.identify(a,current)
            if id then snapped[key]=current end
            return id,index
        end
    end
    local function restoreSlot(w,a)
        local key=w.stable_id
        local old=saved[key]
        saved[key],snapped[key],fits[key]=nil,nil,nil
        dismiss()
        if old and old.tiled and settings()=="0" then
            hl.dispatch(hl.dsp.window.float({window=w,action="off"}))
        elseif old then
            placeVisible(w,projected(old,a,a))
        else
            -- A recognized split can outlive a configuration reload.
            local width,height=math.floor(a.w*.68),math.floor(a.h*.75)
            placeVisible(w,{x=a.x+math.floor((a.w-width)/2),y=a.y+math.floor((a.h-height)/2),
                w=width,h=height})
        end
        refreshKeys()
        return true
    end
    local function applyLayout(w,a,id,index,quiet)
        if not layouts or not layouts.partition then return false end
        local r,action,remaining=layouts.partition(a,id,index)
        if not r then return false end
        local key=w.stable_id
        dismiss()
        fits[key]=nil
        if action=="max" then
            if w.fullscreen==1 then return true end
            if not maximize(w,true) then return false end
        else
            local wasMax=w.fullscreen==1
            if wasMax and not maximize(w,false) then return false end
            local prev=box(w)
            prev.tiled=not w.floating
            if not w.floating and not detach(w,r.x,r.y,r.w,r.h) then
                if wasMax then maximize(w,true) end
                return false
            end
            if not snapped[key] then saved[key]=prev end
            snapped[key]=r
            placeVisible(w,r)
            if not quiet then suggest(w,w.monitor,r,remaining) end
        end
        refreshKeys()
        return true
    end
    -- Closing either member of an automatic split restores only its partner.
    -- Never infer a pair from geometry: a manual split may look identical.
    local function rememberPair(w,peer,original,max)
        local row=identity(w)
        row.peer,row.original,row.max,row.slot=peer.stable_id,original,max,snapped[row.id]
        paired[row.id]=row
    end
    local function stillSplit(row)
        local w=hl.get_window("address:"..row.addr)
        if w and w.stable_id==row.id and w.pid==row.pid and w.mapped and w.floating and w.fullscreen==0
            and w.workspace and not w.workspace.special and w.workspace.id==row.ws
            and w.monitor and w.monitor.name==row.monitor and sameRect(box(w),row.slot) then return w end
    end
    -- Reclaim the reserved strip only for intact automatic pairs. Keep the
    -- divider ratio, including a split manually resized by the user.
    local function reflowPairs()
        if state or splitting or dragging or outerHeld or pending then return end
        local changed=false
        for id,row in pairs(paired) do
            local peer=paired[row.peer]
            if peer and peer.peer==id and row.slot.x<peer.slot.x then
                local l,r=stillSplit(row),stillSplit(peer)
                if l and r and not l.hidden and not r.hidden and not l.pinned and not r.pinned
                    and row.monitor==peer.monitor and row.ws==peer.ws and l.monitor.reserved then
                    local a=area(l.monitor)
                    local gap=a.left+a.right
                    if a.w>=1120 and a.h>=480 and row.slot.w+peer.slot.w>0 then
                        local width=a.w-gap
                        local split=math.floor(width*row.slot.w/(row.slot.w+peer.slot.w)+.5)
                        local left={x=a.x,y=a.y,w=split,h=a.h}
                        local right={x=a.x+split+gap,y=a.y,w=width-split,h=a.h}
                        if not sameRect(left,row.slot) or not sameRect(right,peer.slot) then
                            row.slot,peer.slot=left,right
                            snapped[id],snapped[row.peer]=left,right
                            place(l,left)
                            place(r,right)
                            changed=true
                        end
                    end
                end
            end
        end
        if changed then refreshKeys() end
    end
    -- Hand off an intact pair across a rules reload. Tags exist only during
    -- the reload. Verify both live identities and rectangles before adoption.
    local prefix="aetheris-pair-v1-"
    local function marker(row)
        local old,r=row.original,row.slot
        local kind=(row.max and 2 or 0)+(old.tiled and 1 or 0)
        return prefix..table.concat({row.peer,kind,old.x,old.y,old.w,old.h,row.id,row.pid,row.addr,
            row.ws,row.monitor:gsub("[^%w]","_"),r.x,r.y,r.w,r.h},"_")
    end
    hl.on("config.unload",function()
        for _,row in pairs(paired) do
            local w=stillSplit(row)
            if w then
                -- Accept XWayland rounding, but encode the observed box.
                row.slot=box(w)
                hl.dispatch(hl.dsp.window.tag({window=w,tag="+"..marker(row)}))
            end
        end
    end)
    hl.on("config.reloaded",function()
        local rows={}
        for _,w in ipairs(hl.get_windows({mapped=true})) do
            for _,tag in ipairs(w.tags or {}) do
                if tag:sub(1,#prefix)==prefix and tag:match("^[%w_%-]+$") then
                    hl.dispatch(hl.dsp.window.tag({window=w,tag="-"..tag}))
                    local peer,k,x,y,width,height=tag:sub(#prefix+1):match("^(%x+)_([0-3])_(%-?%d+)_(%-?%d+)_(%d+)_(%d+)_")
                    if peer and peer~=w.stable_id and w.monitor and w.workspace and w.floating and w.fullscreen==0
                        and #x<=7 and #y<=7 and #width<=5 and #height<=5 and tonumber(width)>0 and tonumber(height)>0 then
                        local row=identity(w)
                        row.peer,row.max,row.slot=peer,tonumber(k)>=2,box(w)
                        row.original={x=tonumber(x),y=tonumber(y),w=tonumber(width),h=tonumber(height),tiled=tonumber(k)%2==1}
                        if marker(row)==tag then rows[row.id]=row end
                    end
                end
            end
        end
        local mode,_,_,auto=settings()
        if mode~="0" or not auto then return end
        for id,row in pairs(rows) do
            local other=rows[row.peer]
            if other and other.peer==id and other.ws==row.ws and other.monitor==row.monitor then
                paired[id],saved[id],snapped[id]=row,row.original,row.slot
            end
        end
    end)
    local closeTimer
    local function restorePartners()
        closeTimer:set_enabled(false)
        for id,row in pairs(waiting) do
            local w=stillSplit(row)
            waiting[id]=nil
            if w and settings()=="0" and not state and not splitting and not dragging and not outerHeld
                and ordinary(w) and not w.pinned and not w.group then
                -- Only override the compositor's automatic close fallback.
                -- A subsequent user choice, even a fast Alt+Tab, wins.
                if row.fallback and not w.active and candidate(w) and not w.workspace.fullscreen_window
                    and not w.monitor.active_special_workspace then
                    local active=hl.get_active_window()
                    if active and active.stable_id==row.fallback then
                        hl.dispatch(hl.dsp.focus({window=w}))
                    end
                end
                row.fallback,row.closing=nil,nil
                if not w.active or w.workspace.fullscreen_window or w.monitor.active_special_workspace then
                    waiting[id]=row
                elseif candidate(w) then
                    local a=area(w.monitor)
                    local old=projected(row.original,a,a)
                    saved[id],snapped[id],fits[id]=nil,nil,nil
                    if old.tiled then
                        hl.dispatch(hl.dsp.window.float({window=w,action="off"}))
                    elseif not row.max or not restoreMax then
                        placeVisible(w,old)
                    end
                    if row.max then
                        if restoreMax and not old.tiled then restoreMax(w,old)
                        else maximize(w,true) end
                    end
                    refreshKeys()
                end
            end
        end
    end
    local function afterClose()
        if closeTimer then closeTimer:set_enabled(true)
        else closeTimer=hl.timer(restorePartners,{timeout=12,type="repeat"}) end
    end
    hl.on("window.close",function(w)
        if not w or not w.stable_id then return end
        local row=paired[w.stable_id]
        local other=row and paired[row.peer]
        unlink(w.stable_id)
        if other and row.addr==w.address and row.pid==w.pid and settings()=="0" and select(5,settings())~=false then
            -- Closing one side should reveal the game, not expand the other.
            if gameBelow and gameBelow(w) then return end
            other.closing=w.active
            waiting[other.id]=other
            afterClose()
        end
    end)
    local function closingFor(w,reason)
        if not w or not w.workspace or not w.monitor then return false end
        for _,row in pairs(waiting) do
            if row.closing and row.ws==w.workspace.id and row.monitor==w.monitor.name then
                row.fallback=nil
                -- FOCUS_REASON_UNMAP_WINDOW_FLOATING, never a click or Alt+Tab.
                if reason==(1 << 14) and w.stable_id~=row.id then
                    local other=stillSplit(row)
                    if other and candidate(other) and ordinary(other) then
                        row.fallback=w.stable_id
                        return true
                    end
                end
            end
        end
        return false
    end
    hl.on("window.active",function(w)
        if w and waiting[w.stable_id] then afterClose() end
    end)
    hl.on("window.move_to_workspace",function(w)
        if w and w.stable_id then unlink(w.stable_id) end
    end)
    -- Reuse the same cells, restore boxes and divider as manual snapping.
    -- A new client never takes a partner from another output or a game.
    local function pairOnOpen(prev,w,normal,wasMax)
        if settings()~="0" or state or splitting or dragging or outerHeld or pending or not layouts
            or not candidate(prev) or not candidate(w) or not ordinary(prev) or not ordinary(w)
            or not w.active or prev.active or prev.stable_id==w.stable_id or w.fullscreen~=0
            or prev.workspace.id~=w.workspace.id or prev.monitor.name~=w.monitor.name
            or w.monitor.active_special_workspace or w.monitor.enabled==false
            or not resolve(identity(prev)) or not resolve(identity(w)) then return false end
        local owner=w.workspace.fullscreen_window
        if owner and owner.stable_id~=prev.stable_id then return false end
        local a=area(w.monitor)
        if a.w<1120 or a.h<480 then return false end
        local id,side
        if prev.fullscreen~=1 then id,side=currentSlot(prev,a) end
        local first=id==1 and side or 1
        local maximized=wasMax or prev.fullscreen==1
        local original=box(prev)
        original.tiled=not prev.floating
        local incoming=box(w)
        incoming.tiled=not w.floating
        local former=paired[prev.stable_id]
        if former and stillSplit(former) then
            original,maximized=former.original,former.max
        end
        if not applyLayout(prev,a,1,first,true) then return false end
        if normal then saved[prev.stable_id]=normal end
        if not applyLayout(w,a,1,3-first,true) then
            restoreSlot(prev,a)
            return false
        end
        unlink(prev.stable_id)
        unlink(w.stable_id)
        if maximized then original=normal or saved[prev.stable_id] or original end
        rememberPair(prev,w,original,maximized)
        rememberPair(w,prev,incoming,false)
        return true
    end
    local function keyboardLayout(w,id,index)
        if not keyboardAllowed(w) then return false end
        local a=area(w.monitor)
        if w.fullscreen~=1 then currentSlot(w,a) end
        return applyLayout(w,a,id,index)
    end
    local function keyboard(w,dir)
        if not keyboardAllowed(w) then return false end
        local a,key=area(w.monitor),w.stable_id
        local id,index
        if w.fullscreen~=1 then id,index=currentSlot(w,a) end
        if dir=="left" or dir=="right" then
            local side=dir=="left" and 1 or 2
            if (id==1 or id==3) and (index-1)%2+1~=side then return restoreSlot(w,a) end
            return applyLayout(w,a,1,side)
        end
        if dir~="up" and dir~="down" then return false end
        if w.fullscreen==1 then
            if dir=="down" then
                dismiss()
                if maximize(w,false) and sameRect(snapped[key],a) then return restoreSlot(w,a) end
                refreshKeys()
            end
            return true
        end
        if id==1 then return applyLayout(w,a,3,index+(dir=="up" and 0 or 2)) end
        if id==3 and ((index<=2 and dir=="down") or (index>2 and dir=="up")) then
            return applyLayout(w,a,1,(index-1)%2+1)
        end
        if dir=="up" then return applyLayout(w,a,9,1) end
        if id or snapped[key] then return restoreSlot(w,a) end
        return false
    end
    local function transfer(w,dir)
        if (dir~="left" and dir~="right") or not keyboardAllowed(w) then return false end
        local m=neighbour(w.monitor,dir)
        if not m or m.active_special_workspace or not m.active_workspace or m.active_workspace.special then return false end
        local wasMax=w.fullscreen==1
        local owner=m.active_workspace.fullscreen_window
        if owner and (wasMax or not eligible(owner) or not ordinary(owner)) then return false end
        local a,b=area(w.monitor),area(m)
        if math.min(a.w,a.h,b.w,b.h)<1 then return false end
        dismiss()
        if wasMax and not maximize(w,false) then return false end
        local key=w.stable_id
        local mouseMax=wasMax and sameRect(snapped[key],a)
        local id,index
        if not mouseMax then id,index=currentSlot(w,a) end
        local dest
        if w.floating then
            dest=id and layouts.partition(b,id,index) or projected(box(w),a,b)
        end
        hl.dispatch(hl.dsp.window.move({window=w,monitor=m.name,follow=true}))
        if not w.monitor or w.monitor.name~=m.name then
            if wasMax and w.mapped then maximize(w,true) end
            return false
        end
        fits[key]=nil
        if dest and w.floating then
            if saved[key] then saved[key]=projected(saved[key],a,b) end
            if snapped[key] then snapped[key]=mouseMax and b or dest end
            placeVisible(w,dest)
        end
        local ok=not wasMax or maximize(w,true)
        refreshKeys()
        return ok
    end
    return {keyboard=keyboard,keyboardLayout=keyboardLayout,keyboardAllowed=keyboardAllowed,transfer=transfer,pairOnOpen=pairOnOpen,
        clearPairs=function() paired,waiting={},{} end,closingFor=closingFor,reflowPairs=reflowPairs,
        start=function(w,super) dismiss();start(w,super) end,finish=function()sample(true)end,
        cancel=function()
            outerHeld=false
            dismiss();stop()
            if divider then divider.cancel() end
            if grips then grips.resume() end
        end,choose=choose,refresh=function() if divider then divider.scan() end end}
end

return {setup=setup,zone=zone,area=area,logicalSize=logicalSize,ignored=ignored,organizer=organizer,eligible=eligible,beginMove=beginMove}
