-- Called only after dialogos.py has checked the executable and ventanas.lua
-- has resolved the exact Wine client. A Steam app id alone is never enough.
local games={steam_app_489830="489830",steam_app_22380="22380"}
local function setup(adjustment,detach,mode,mainTitle)
    local directory=os.getenv("HOME").."/.config/aetheris/"
    local tracked,seen,settling={},{},{}
    local function path(game)return directory.."mo2-"..game..".geom" end
    local function read(game)
        local f=io.open(path(game),"r")
        if not f then return end
        local data=f:read(65) or ""
        f:close()
        local x,y,w,h=data:match("^(%d+) (%d+) (%d+) (%d+)\n?$")
        if not x or #data>=65 then return end
        x,y,w,h=tonumber(x),tonumber(y),tonumber(w),tonumber(h)
        if w<650 or h<210 or math.max(x,y,w,h)>65535 then return end
        return x,y,w,h
    end
    local function save(game,data)
        local file=path(game)
        local tmp=file..".tmp"
        os.remove(tmp)
        local f=io.open(tmp,"w")
        if not f then return false end
        local written=f:write(data)
        if f:close() and written and os.rename(tmp,file) then return true end
        os.remove(tmp)
        return false
    end
    local function safe(w)
        return w and w.xwayland and w.pid and w.pid>0 and w.stable_id and w.monitor and w.workspace
            and not w.workspace.special and not w.pinned and not w.group and not w.hidden
            and (w.fullscreen or 0)==0 and w.content_type~="game" and w.class~="gamescope"
    end
    -- Keep the normal rectangle independent of an edge layout, including
    -- an uneven split caused by the size hints of one Wine client.
    local function snapped(a,x,y,width,height,unreserved)
        if width>a.w*.7 then return false end
        local edge=math.min(math.abs(x),math.abs(x+width-a.w))
        if math.abs(y)<=2 and math.abs(height-a.h)<=2 and edge<=2 then return true end
        -- While the shell restarts, its reserved margins disappear briefly.
        -- The split rectangle still has the same symmetric top/bottom inset.
        return unreserved and y>2 and y<=a.h*.03 and math.abs(height+2*y-a.h)<=2 and edge<=a.w*.05
    end
    local function rectangle(game,a)
        local x,y,width,height=read(game)
        if x and not snapped(a,x,y,width,height) then return x,y,width,height end
        width,height=math.min(1450,a.w),math.min(860,a.h)
        return math.floor((a.w-width)/2),math.floor((a.h-height)/2),width,height
    end
    local function remember(w)
        local row=w and tracked[w.stable_id]
        if not row or settling[w.stable_id] or not safe(w) or not w.floating or row.pid~=w.pid or row.addr~=w.address
            or games[w.class]~=row.game or w.size.x<650 or w.size.y<210 then return end
        local a=adjustment.area(w.monitor)
        local x,y=w.at.x-a.x,w.at.y-a.y
        if x+w.size.x<=0 or x>=a.w or y< -40 or y>=a.h then return end
        -- If the window slightly crosses a reserved edge, keep the far
        -- edge aligned with its neighbour when restoring inside the area.
        local width=x<0 and x>=-48 and math.max(650,w.size.x+x) or w.size.x
        local height=y<0 and math.max(210,w.size.y+y) or w.size.y
        if snapped(a,x,y,width,height,w.monitor.reserved.top==0 and w.monitor.reserved.bottom==0) then return end
        local data=string.format("%.0f %.0f %.0f %.0f\n",math.max(0,x),math.max(0,y),width,height)
        if data~=row.last and save(row.game,data) then row.last=data end
    end
    local function flush()
        for _,row in pairs(tracked) do remember(hl.get_window("address:"..row.addr)) end
    end
    hl.on("window.active",flush)
    hl.on("config.unload",flush)
    hl.on("window.close",function(w)
        if not w or not w.stable_id then return end
        remember(w)
        tracked[w.stable_id],seen[w.stable_id],settling[w.stable_id]=nil,nil,nil
    end)

    local function parentOf(w)
        for _,v in ipairs(hl.get_windows({mapped=true})) do
            if v.pid==w.pid and v.stable_id~=w.stable_id and v.class==w.class and v.xwayland
                and mainTitle(v) and v.visible and v.monitor and v.workspace and v.workspace.visible
                and not v.workspace.special and (v.fullscreen or 0)<2 then return v end
        end
    end
    local function laptop()
        for _,m in ipairs(hl.get_monitors()) do
            local ws=m.active_workspace
            if m.name=="eDP-1" and m.enabled~=false and m.dpms_status~=false and not m.is_mirror
                and not m.active_special_workspace and ws and not ws.special and not ws.fullscreen_window then return m end
        end
    end
    -- Wine may send a final fullscreen/resize after mapping. Only a
    -- verified, newly launched organizer gets two bounded rechecks.
    local timer
    local function cancelPending()
        if not next(settling) then return end
        settling={}
        if timer then timer:set_enabled(false) end
    end
    local function normal(w)
        if w.fullscreen~=0 then
            hl.dispatch(hl.dsp.window.fullscreen_state({window=w,internal=0,client=0,action="set"}))
        end
        return w.fullscreen==0
    end
    local function arrange(w,target,dialog,parent,game)
        if game and not normal(w) then return false end
        if target and target.name~=w.monitor.name then
            -- Transfer the floating client, not the tile that filled the
            -- old output: Wine would treat the new output's size as fullscreen.
            if game and not w.floating then
                hl.dispatch(hl.dsp.window.float({window=w,action="on"}))
            end
            hl.dispatch(hl.dsp.window.move({window=w,monitor=target.name,follow=false}))
            if not safe(w) or not w.mapped or w.monitor.name~=target.name then return false end
        end
        local a=adjustment.area(w.monitor)
        if a.w<1 or a.h<1 then return false end
        local x,y,width,height
        if game then x,y,width,height=rectangle(game,a) end
        local native=dialog and w.floating and w.size.x>=100 and w.size.y>=60
        width=math.min(a.w,width or (native and w.size.x) or (dialog and 780 or 1450))
        height=math.min(a.h,height or (native and w.size.y) or (dialog and 420 or 860))
        local cx=parent and parent.at.x+parent.size.x/2 or a.x+a.w/2
        local cy=parent and parent.at.y+parent.size.y/2 or a.y+a.h/2
        x=math.floor(math.max(a.x,math.min(a.x+a.w-width,x and a.x+x or cx-width/2)))
        y=math.floor(math.max(a.y,math.min(a.y+a.h-height,y and a.y+y or cy-height/2)))
        -- Qt centers transient frames including their invisible Wine border.
        -- Do not animate a second move for this small inset, but still fix
        -- clipped dialogs and never relax saved main-window positions.
        local fits=native and w.at.x>=a.x and w.at.y>=a.y and w.at.x+w.size.x<=a.x+a.w
            and w.at.y+w.size.y<=a.y+a.h
        local tolerance=dialog and (fits and 12 or 0) or 1
        local same=w.floating and math.abs(w.at.x-x)<=tolerance and math.abs(w.at.y-y)<=tolerance
            and math.abs(w.size.x-width)<=1 and math.abs(w.size.y-height)<=1
        if not same and not detach(w,x,y,width,height) then return false end
        -- Set a normal restore rectangle before maximizing. Leave the bar
        -- available and never evict another workspace's fullscreen owner.
        if game and w.fullscreen==0 and not w.workspace.fullscreen_window then
            hl.dispatch(hl.dsp.window.fullscreen({window=w,mode="maximized",action="set"}))
        end
        return true
    end
    local function settle()
        for id,row in pairs(settling) do
            local w=hl.get_window("address:"..row.addr)
            if not w or w.stable_id~=id or w.pid~=row.pid or not w.mapped or w.hidden or w.pinned or w.group
                or not w.workspace or w.workspace.special or not w.workspace.visible or not w.monitor
                or not mainTitle(w) or games[w.class]~=row.game or w.content_type=="game" or not w.xwayland then
                settling[id]=nil
            else
                local target=laptop()
                if w.fullscreen==2 or (w.fullscreen==1 and target and w.monitor.name~=target.name) then normal(w) end
                if safe(w) then arrange(w,laptop(),false,nil,row.game) end
                row.checks=row.checks-1
                if row.checks<=0 then settling[id]=nil;remember(w) end
            end
        end
        if not next(settling) then timer:set_enabled(false) end
    end
    local function place(w,dialog,existing)
        if not w or not w.mapped or not w.address or not w.stable_id then return false end
        local id=w.stable_id
        if seen[id] then return false end
        if not dialog and not mainTitle(w) then return false end
        local game=games[w.class]
        local patched=game and not dialog and (w.title or ""):find("Mod Organizer 2: Revamped v[%w%.%-]+%+aetheris%f[%W]")
        if patched and not existing and (w.fullscreen==2 or w.fullscreen==1) and w.content_type~="game" and w.xwayland
            and not w.hidden and not w.pinned and not w.group and w.monitor
            and w.workspace and not w.workspace.special and w.workspace.visible then normal(w) end
        if not safe(w) and not (existing and patched and w.fullscreen==1) then return false end
        seen[id]=true
        local row=patched and {game=game,pid=w.pid,addr=w.address,checks=2}
        if existing then
            if row then tracked[id]=row;remember(w) end
            return false
        end
        if not w.workspace.visible or (not dialog and not patched and (mode()=="2" or w.floating)) then return false end
        local parent=dialog and parentOf(w)
        local target=parent and parent.monitor or ((patched or (dialog and game)) and laptop())
        local result=arrange(w,target,dialog,parent,patched and game or nil)
        if row then
            tracked[id]=row
            settling[id]=row
            if not timer then timer=hl.timer(settle,{type="repeat",timeout=550})
            else timer:set_enabled(true) end
        end
        return result
    end
    return {place=place,remember=remember,cancel=cancelPending}
end
return {setup=setup}
