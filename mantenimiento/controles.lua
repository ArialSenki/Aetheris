-- Keep client controls when already supplied. The fallback uses a free
-- part of the top row or, for undecorated clients, a retractable strip.
local function native(w)
    local class=(w.class or ""):lower()
    return class=="steam" or class=="chatgpt" or class=="firefox" or class=="firefox-esr"
        or class=="librewolf" or class=="chromium" or class=="google-chrome"
        or class:match("^brave") or class:match("^vivaldi") or class:match("^zen%-browser")
end
local function origin(w)
    local ws=w and w.workspace
    if not ws or ws.special==false then return end
    return (ws.addressable_name or ws.name or ""):match("^special:aetheris%-min%-([1-9]%d*)%-([01])$")
end
-- Foot exposes its startup title before the shell sets a dynamic title.
-- Respect the top padding of the matching local terminal profile.
local function topPadding(path)
    local f=io.open(path,"r")
    if not f then return 0 end
    local top=0
    for line in f:lines() do
        if line:match("^%s*%[") then break end
        local v=line:match("^%s*pad%s*=%s*%d+x(%d+)")
        if v then top=tonumber(v) end
    end
    f:close()
    return top
end
local function setup(allowed,publish,compact,organizer,mayMinimize,logicalSize,beforeMinimize)
    logicalSize=logicalSize or function(m) return m.size.width,m.size.height end
    -- Providing fallback decorations is independent of native minimize requests.
    mayMinimize=mayMinimize or allowed
    local home=os.getenv("HOME").."/.config/"
    local regularPad=topPadding(home.."foot/foot.ini")
    local desktopPad=topPadding(home.."aetheris/terminal/foot.ini")
    local function terminal(w)
        if w.class~="foot" or w.size.x<180 or w.size.y<84 then return end
        local pad=math.min(36,w.initial_title=="Aetheris" and desktopPad or regularPad)
        if pad>=22 then return {{l=6,t=1,r=math.floor(w.size.x)-6,b=pad-1}} end
    end
    local controls,last={},nil
    local function send(value)
        if value~=last then last=value;publish(value) end
    end
    local function clear()
        controls={}
        send("")
    end
    local function restore(w,deferMax)
        local ws,max=origin(w)
        if not ws then return false end
        hl.dispatch(hl.dsp.window.move({window=w,workspace=ws,follow=false}))
        if not w.workspace or w.workspace.special or w.workspace.id~=tonumber(ws) then return false end
        if deferMax then return true,max=="1" end
        if max=="1" and (w.fullscreen or 0)==0 then
            hl.dispatch(hl.dsp.window.fullscreen({window=w,mode="maximized",action="set"}))
        end
        return true
    end
    local function minimize(w)
        if not w or not mayMinimize(w) or not w.workspace or w.workspace.special or
            not w.workspace.id or w.workspace.id<1 then return false end
        local max=w.fullscreen==1
        local dst="special:aetheris-min-"..w.workspace.id..(max and "-1" or "-0")
        if max then hl.dispatch(hl.dsp.window.fullscreen({window=w,mode="maximized",action="unset"})) end
        if beforeMinimize and w.active then beforeMinimize(w) end
        hl.dispatch(hl.dsp.window.move({window=w,workspace=dst,follow=false}))
        if origin(w) then return true end
        if max and w.fullscreen==0 then hl.dispatch(hl.dsp.window.fullscreen({window=w,mode="maximized",action="set"})) end
        return false
    end

    local function scan(stack,blocked,bars,advertised)
        local rows={}
        controls={}
        for i,v in ipairs(stack) do
            local w=v.client
            local m=w.monitor
            local id=tostring(w.stable_id)
            if allowed(w) and not native(w) and not (bars[id] and bars[id].native) and not blocked[m.name] and w.pid and w.pid>0
                and w.size.x>=180 and w.size.y>=84 and m.name:match("^[%w_%.%-]+$") and id:match("^%x+$") then
                local minimal=compact and compact()
                local width,height=minimal and 96 or 102,minimal and 36 or 30
                local x,y=math.floor(v.r-width),math.floor(v.y)
                local inline=false
                local flush=true
                local data=advertised[id]
                if organizer and organizer(w) then
                    inline=true
                    -- Only patched builds reserve the corner in the Qt layout.
                    -- Stock builds still own the right side for their menus.
                    if not w.title:match("Mod Organizer 2: Revamped v[%w%.%-]+%+aetheris%f[%W]") then
                        x,y=math.floor(v.r-width-128),math.floor(v.y+(54-height)/2)
                        flush=false
                    end
                elseif data and w.pid==data.pid and bars[id] then
                    local best=0
                    for _,z in ipairs(bars[id]) do
                        -- Use the right edge only. Never float three icons in
                        -- the middle of a toolbar or on the left of its menu.
                        if z.r-z.l>=width+4 and z.b-z.t>=16 and z.r>best
                            and z.r>=w.size.x-48 then
                            best=z.r
                            inline=true
                            flush=z.r==math.floor(w.size.x)-6 and z.t==1
                            if minimal and flush then
                                -- The rightmost click target reaches the rounded
                                -- corner. The underlying menu is empty here.
                                x,y=math.floor(v.r-width),math.floor(v.y)
                                height=math.min(36,z.b+1)
                            else
                                height=math.min(30,z.b-z.t)
                                x=math.floor(v.x+z.r-width)
                                y=math.floor(v.y+(z.t+z.b-height)/2)
                            end
                        end
                    end
                end
                local mw,mh=logicalSize(m)
                local clearArea=x>=m.x and y>=m.y and x+width<=m.x+mw and y+height<=m.y+mh
                for j=1,i-1 do
                    local o=stack[j]
                    if o.x<x+width and o.r>x and o.y<y+height and o.b>y then clearArea=false;break end
                end
                if clearArea then
                    controls[id]={addr=w.address,pid=w.pid,ws=w.workspace.id,monitor=m.name,
                        x=x,y=y,w=width,h=height,left=v.x,top=v.y,r=v.r,b=v.b,max=w.fullscreen==1}
                    local row=string.format("%s %s %d %d %d %d %d %d %d",m.name,id,w.pid,
                        x-m.x,y-m.y,width,height,inline and 1 or 0,w.fullscreen==1 and 1 or 0)
                    table.insert(rows,row..(minimal and (flush and " 1" or " 2") or ""))
                end
            end
        end
        table.sort(rows)
        send(table.concat(rows,"\n"))
    end
    -- Resolve the exact window again at release. A title, a new owner of
    -- the address or a newly active client cannot redirect a close request.
    local function action(id,pid,what)
        local c=controls[id]
        if not c or pid~=c.pid then return false end
        local w=hl.get_window("address:"..c.addr)
        if not w or not allowed(w) or w.pid~=pid or tostring(w.stable_id)~=id or not w.monitor
            or w.monitor.name~=c.monitor or w.workspace.id~=c.ws or (w.fullscreen==1)~=c.max
            or w.at.x~=c.left or w.at.y~=c.top or w.at.x+w.size.x~=c.r or w.at.y+w.size.y~=c.b then return false end
        if what=="min" then return minimize(w) end
        if what=="max" then
            hl.dispatch(hl.dsp.window.fullscreen({window=w,mode="maximized"}))
        elseif what=="close" then
            hl.dispatch(hl.dsp.window.close({window=w}))
        else return false end
        return true
    end
    local function forget(w)
        local id=tostring(w.stable_id)
        local c=controls[id]
        if not c or c.addr~=w.address or c.pid~=w.pid then return end
        controls[id]=nil
        local keep={}
        for row in (last or ""):gmatch("[^\n]+") do
            if row:match("^%S+ (%x+) ")~=id then keep[#keep+1]=row end
        end
        send(table.concat(keep,"\n"))
    end
    local function hit(p)
        if not p then return false end
        for _,c in pairs(controls) do
            if p.x>=c.x and p.x<c.x+c.w and p.y>=c.y and p.y<c.y+c.h then
                for _,v in ipairs(hl.get_layers({namespace="aetheris-controles"})) do
                    if v.mapped and v.namespace=="aetheris-controles" and v.x==c.x and v.y==c.y
                        and p.x<v.x+v.w and p.y<v.y+v.h then return true end
                end
            end
        end
        return false
    end
    hl.layer_rule({name="aetheris-controles",match={namespace="aetheris-controles"},no_anim=true})
    return {terminal=terminal,scan=scan,forget=forget,hit=hit,action=action,clear=clear,minimize=minimize,restore=restore,origin=origin}
end
return {setup=setup,origin=origin}
