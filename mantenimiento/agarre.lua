-- The indicator is a fallback. Also use all free stretches of title and
-- menu bars identified by the accessibility worker, without blocking IPC.
-- Layers paint the handle only. Hyprland owns the actual pointer grab.
local function setup(allowed, publish, request, buttons, enabled, organizer, logicalSize)
    logicalSize=logicalSize or function(m) return m.size.width, m.size.height end
    local paused, timer, last = false, nil, nil
    local current, advertised, bars, previous = {}, {}, {}, nil
    local function requestBars(rows)
        if not request then return end
        table.sort(rows)
        local text=table.concat(rows,"\n")
        if text~=previous then
            previous=text
            request(text)
        end
    end
    local refresh
    local function received(value)
        if type(value)~="string" or #value>6400 then return end
        local nextBars={}
        for part in value:gmatch("[^|]+") do
            local id,pid,w,h,l,t,r,b=part:match("^(%x+) (%d+) (%d+) (%d+) (%d+) (%d+) (%d+) (%d+)$")
            local obj=advertised[id]
            if obj and obj.pid==tonumber(pid) and obj.width==tonumber(w) and obj.height==tonumber(h) then
                l,t,r,b=tonumber(l),tonumber(t),tonumber(r),tonumber(b)
                if l==0 and t==0 and r==0 and b==0 then
                    nextBars[id]={native=true}
                elseif l>=6 and r<=obj.width-6 and r-l>=22 and t>=1 and b<=math.min(72,obj.height) and b>t then
                    local list=nextBars[id] or {}
                    table.insert(list,{l=l,t=t,r=r,b=b})
                    nextBars[id]=list
                end
            end
        end
        bars=nextBars
        if refresh and buttons then refresh() end
    end
    local ready,scheduled=false,false
    local function send(value)
        if value~=last then
            last=value
            publish(value)
        end
    end
    local function bounds(w)
        local width=math.min(108, math.floor(w.size.x*.25))
        if width<42 or w.size.y<84 then return end
        return math.floor(w.at.x+(w.size.x-width)/2), math.floor(w.at.y+3), width, 10
    end
    local function rank(w)
        if (w.fullscreen or 0)>=2 then return -2 end
        if w.pinned then return -1 end
        local n=w.focus_history_id
        if not n or n<0 then n=99999 end
        return ((w.floating or w.fullscreen==1) and 0 or 100000)+(w.active and 0 or n+1)
    end
    -- Use the same stacking order for painting and for a plain press. An
    -- unfocused client with history -1 must never outrank the active one.
    -- Keep excluded windows in the hit test so clicks cannot fall through.
    local function pointer()
        local p,m=hl.get_cursor_pos(),hl.get_monitor_at_cursor()
        if not p or not m then return nil,true end
        -- The global button binding runs before Wayland hit testing. Yield
        -- to the shell's input mask instead of starting a drag/double click
        -- on a title behind a panel. Only inspect the pointer's output.
        for _,v in ipairs(hl.get_layers({monitor=m})) do
            if v.mapped and v.layer==3 and (v.namespace=="caelestia-drawers"
                or v.namespace=="caelestia-window-picker" or v.namespace=="aetheris-atajos")
                and p.x>=v.x and p.x<v.x+v.w and p.y>=v.y and p.y<v.y+v.h then
                return nil,true
            end
        end
        local target,best,tied
        for _,w in ipairs(hl.get_windows({mapped=true})) do
            if w.visible and not w.hidden and (not w.workspace or w.workspace.visible~=false)
                -- XWayland can report the old fullscreen rectangle while
                -- changing resolution. Only floating clients may span outputs.
                and (not w.monitor or w.monitor.name==m.name or (w.floating and (w.fullscreen or 0)==0))
                and p.x>=w.at.x and p.x<w.at.x+w.size.x and p.y>=w.at.y and p.y<w.at.y+w.size.y then
                local score=rank(w)
                if not best or score<best then
                    target,best,tied=w,score,false
                elseif score==best then
                    tied=true
                end
            end
        end
        if tied then return nil,true end
        return target
    end
    local function scan()
        scheduled=false
        if timer then timer:set_enabled(false) end
        if paused then return end
        current={}
        if not allowed() and not (buttons and enabled()) then
            if buttons then buttons.clear() end
            advertised,bars={},{}
            send("")
            requestBars({})
            return
        end
        local clients,requests={},{}
        local stack,blocked,rows={},{},{}
        for _,w in ipairs(hl.get_windows({mapped=true})) do
            if w.visible and not w.hidden and w.monitor and w.workspace and w.workspace.visible~=false then
                local m=w.monitor
                local mw,mh=logicalSize(m)
                if (w.fullscreen or 0)>=2 then blocked[m.name]=true end
                local x,y,r,b=w.at.x,w.at.y,w.at.x+w.size.x,w.at.y+w.size.y
                if not w.floating or (w.fullscreen or 0)>0 then
                    x,y=math.max(x,m.x),math.max(y,m.y)
                    r,b=math.min(r,m.x+mw),math.min(b,m.y+mh)
                end
                if r>x and b>y then
                    table.insert(stack,{client=w,rank=rank(w),x=x,y=y,r=r,b=b})
                end
            end
        end
        table.sort(stack,function(a,b)return a.rank<b.rank end)
        for i,v in ipairs(stack) do
            local w=v.client
            local m=w.monitor
            local mw,mh=logicalSize(m)
            local id=tostring(w.stable_id)
            if not blocked[m.name] and (allowed(w) or (buttons and enabled(w))) and id:match("^%x+$") and m.name:match("^[%w_%.%-]+$") then
                if request and w.pid and w.pid>0 and w.size.x>=168 and w.size.y>=84 then
                    local width,height=math.floor(w.size.x),math.floor(w.size.y)
                    -- Only patched main windows export a toolbar gap. A Steam
                    -- app id alone says nothing about the program inside Wine.
                    local patched=organizer and organizer(w) and (w.title or ""):match("Mod Organizer 2: Revamped v[%w%.%-]+%+aetheris%f[%W]")
                    local scale=patched and math.floor((tonumber(m.scale) or 1)*1000+.5) or 1000
                    local suffix=patched and (scale==1000 and " mo2" or " mo2 "..scale) or ""
                    clients[id]={pid=w.pid,width=width,height=height,terminal=buttons and buttons.terminal(w),suffix=suffix}
                    table.insert(requests,string.format("%s %d %d %d%s",id,w.pid,width,height,suffix))
                end
                -- Discard stale accessibility data before deciding whether
                -- to paint this frame, including after a monitor resize.
                local old,new=advertised[id],clients[id]
                if not old or not new or old.pid~=new.pid or old.width~=new.width or old.height~=new.height or old.suffix~=new.suffix then
                    bars[id]=nil
                end
                local x,y,width,height=bounds(w)
                if allowed(w) and x and y>=m.y and y+height<=m.y+mh then
                    -- A covered centre does not obscure the entire outer
                    -- edge. Its exact point is hit-tested again on press.
                    local r={x=x,y=y,w=width,h=height,addr=w.address,pid=w.pid,monitor=m.name,
                        left=w.at.x,top=w.at.y,right=w.at.x+w.size.x}
                    current[id]=r
                    if x>=m.x and x+width<=m.x+mw and not (new and new.suffix~="")
                        and not bars[id] and not (new and new.terminal) then
                        local covered=false
                        for j,above in ipairs(stack) do
                            if above.rank>v.rank then break end
                            if i~=j and above.x<x+width and above.r>x and above.y<y+height and above.b>y then
                                covered=true
                                break
                            end
                        end
                        if not covered then
                            r.painted=true
                            table.insert(rows,string.format("%s %s %d %d %d %d",m.name,id,x-m.x,y-m.y,width,height))
                        end
                    end
                end
            end
        end
        for id in pairs(bars) do
            if not clients[id] then bars[id]=nil end
        end
        if buttons then
            for id,obj in pairs(clients) do
                if obj.terminal and not bars[id] then bars[id]=obj.terminal end
            end
        end
        advertised=clients
        if buttons then buttons.scan(stack,blocked,bars,advertised) end
        requestBars(requests)
        table.sort(rows)
        send(table.concat(rows,"\n"))
    end
    refresh=function()
        if not ready or paused or scheduled then return end
        scheduled=true
        if not timer then
            timer=hl.timer(scan,{type="repeat",timeout=115})
        else
            timer:set_enabled(true)
        end
    end
    local function pause()
        if paused or (not next(current) and not buttons) then return end
        if buttons then buttons.clear() end
        paused=true
        scheduled=false
        if timer then timer:set_enabled(false) end
        send("-")
    end
    local function resume()
        paused=false
        refresh()
    end
    -- A client without a title (e.g. a terminal) still has a free
    -- outer edge. Never borrow another window's pixels or the panel.
    local function edge(p)
        if paused or not p or not allowed() then return end
        local chosen
        for id,r in pairs(current) do
            local top=r.top
            if p.y>=top-9 and p.y<top and p.x>=r.left+16 and p.x<r.right-16 then
                local w=hl.get_window("address:"..r.addr)
                if w and tostring(w.stable_id)==id and w.pid==r.pid and allowed(w) and (w.fullscreen or 0)==0
                    and w.at.x==r.left and w.at.y==top and w.at.x+w.size.x==r.right and w.monitor then
                    local m=w.monitor
                    local mw,mh=logicalSize(m)
                    if m.name==r.monitor and p.y>=m.y+m.reserved.top and p.y<m.y+mh-m.reserved.bottom
                        and p.x>=m.x+m.reserved.left and p.x<m.x+mw-m.reserved.right then
                        if chosen then return end
                        chosen=w
                    end
                end
            end
        end
        return chosen
    end
    local function hit(w,p)
        if paused or not allowed(w) then return false end
        local id=tostring(w.stable_id)
        local obj=advertised[id]
        if bars[id] and obj and obj.pid==w.pid and math.floor(w.size.x)==obj.width and math.floor(w.size.y)==obj.height then
            local dx,dy=p.x-w.at.x,p.y-w.at.y
            for _,zone in ipairs(bars[id]) do
                if dx>=zone.l and dx<zone.r and dy>=zone.t and dy<zone.b then return true end
            end
            -- Do not let the fallback handle take over an accessible
            -- menu, toolbar button or other control under its center.
            return false
        end
        local r=current[id]
        if not r or not r.painted or w.address~=r.addr or w.pid~=r.pid or not w.monitor or w.monitor.name~=r.monitor
            or p.x<r.x or p.x>=r.x+r.w or p.y<r.y or p.y>=r.y+r.h then return false end
        local x,y,width,height=bounds(w)
        if x~=r.x or y~=r.y or width~=r.w or height~=r.h or not allowed(w) then
            refresh()
            return false
        end
        -- A shell restart or an obsolete geometry must not leave an
        -- invisible sensitive area in the application.
        for _,v in ipairs(hl.get_layers({namespace="aetheris-agarre"})) do
            if v.mapped and v.namespace=="aetheris-agarre" and v.x==x and v.y==y and v.w==width and v.h==height then
                return true
            end
        end
        return false
    end
    hl.layer_rule({name="aetheris-agarre",match={namespace="aetheris-agarre"},no_anim=true})
    for _,event in ipairs({"window.active","window.open","window.close","window.fullscreen",
            "window.move_to_workspace","window.minimize","window.pin","window.update_state","monitor.layout_changed",
            "workspace.active","workspace.special_active"}) do
        hl.on(event,refresh)
    end
    -- Do not wait for the debounced geometry scan to remove a closed
    -- client's buttons. The normal scan still updates newly exposed clients.
    hl.on("window.close",function(w)
        if w and buttons and buttons.forget then buttons.forget(w) end
    end)
    hl.on("config.unload",function()send("")end)
    hl.on("config.reloaded",function()ready=true;scan()end)
    hl.on("hyprland.start",function()ready=true;scan()end)
    return {buttons=buttons,pointer=pointer,received=received,edge=edge,hit=hit,pause=pause,resume=resume,refresh=refresh,scan=scan}
end
return {setup=setup}
