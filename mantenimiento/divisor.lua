-- Two adjacent, snapped floating windows share one moving boundary. Only
-- publish the resting hit areas. No IPC calls are needed for mouse motion.
local function setup(api, publish)
    local drag, timer, deferred, last, tap, tapTimer
    local regions={}
    local tag="aetheris-resizing"
    hl.window_rule({name="aetheris-resizing",match={tag=tag},no_anim=true})
    local function usable(w)
        return api.candidate(w) and w.floating and w.fullscreen==0 and w.class~="org.quickshell"
    end
    local function enabled()
        local mode,snap=api.settings()
        return mode~="2" and snap
    end
    -- XWayland can round a snapped client by one logical pixel.
    local function near(x,y) return math.abs(x-y)<=1 end
    local function pairs_at()
        local lefts,rights,found,areas={},{},{},{}
        if not enabled() then return found end
        local windows=hl.get_windows({mapped=true})
        for _,w in ipairs(windows) do
            if usable(w) then
                local area=areas[w.monitor.name] or api.area(w.monitor)
                areas[w.monitor.name]=area
                local x,y,r,b=w.at.x,w.at.y,w.at.x+w.size.x,w.at.y+w.size.y
                local top=near(y,area.y)
                local bottom=near(b,area.y+area.h)
                if (top and bottom) or (top and near(b,area.midY-area.bottom))
                    or (bottom and near(y,area.midY+area.top)) then
                    if near(x,area.x) then table.insert(lefts,{win=w,area=area}) end
                    if near(r,area.x+area.w) then table.insert(rights,w) end
                end
            end
        end
        for _,entry in ipairs(lefts) do
            local l,a=entry.win,entry.area
            for _,r in ipairs(rights) do
                local width=a.left+a.right
                local x=l.at.x+l.size.x
                if l.monitor.name==r.monitor.name and l.workspace.id==r.workspace.id
                    and near(r.at.y,l.at.y) and near(l.size.y,r.size.y) and near(r.at.x-x,width) and width>0 then
                    local score=(l.focus_history_id or 0)+(r.focus_history_id or 0)
                    local depth=math.min(l.focus_history_id or 0,r.focus_history_id or 0)
                    local blocked=false
                    for _,other in ipairs(windows) do
                        if other.visible and not other.hidden and other.workspace and other.workspace.visible~=false and other.monitor and other.monitor.name==l.monitor.name
                            and other.stable_id~=l.stable_id and other.stable_id~=r.stable_id
                            and ((other.fullscreen or 0)>0 or (other.floating and
                                (other.pinned or (other.focus_history_id or 0)<depth)
                                and other.at.x<x+width and other.at.x+other.size.x>x
                                and other.at.y<l.at.y+l.size.y and other.at.y+other.size.y>l.at.y)) then
                            blocked=true;break
                        end
                    end
                    if not blocked then
                        table.insert(found,{left=l,right=r,a=a,x=x,y=l.at.y,w=width,h=l.size.y,score=score,depth=depth})
                    end
                end
            end
        end
        table.sort(found,function(a,b)return a.score<b.score end)
        return found
    end
    local function refresh()
        if drag then return end
        local rows,seen={},{}
        regions={}
        for _,pair in ipairs(pairs_at()) do
            local m=pair.left.monitor
            local key=m.name..":"..pair.y..":"..pair.h
            if not seen[key] and m.name:match("^[%w_%.%-]+$") then
                seen[key]=true
                table.insert(regions,{x=pair.x,y=pair.y,w=pair.w,h=pair.h})
                table.insert(rows,string.format("%s %.0f %.0f %.0f %.0f",m.name,
                    pair.x-m.x,pair.y-m.y,pair.w,pair.h))
            end
        end
        table.sort(rows)
        local text=table.concat(rows,"\n")
        if text~=last then publish(text);last=text end
    end
    local function later()
        if not deferred then
            deferred=hl.timer(function()
                deferred:set_enabled(false)
                refresh()
            end,{type="repeat",timeout=200})
        else
            deferred:set_enabled(false)
            deferred:set_timeout(200)
            deferred:set_enabled(true)
        end
    end
    local function mark(w,on)
        if w and w.mapped then
            hl.dispatch(hl.dsp.window.tag({window=w,tag=(on and "+" or "-")..tag}))
        end
    end
    -- Wait for the new layer surface to cover the gap before restoring
    -- hover focus. An immediate restore can select the window behind it.
    local suspended,resumeTimer
    local function resume()
        if resumeTimer then resumeTimer:set_enabled(false) end
        if suspended then
            local input=suspended
            suspended=nil
            hl.config({input=input})
        end
    end
    local function clear(waitForStrip)
        if waitForStrip~=true then resume() end
        local s=drag
        if not s then return end
        drag=nil
        timer:set_enabled(false)
        if s.input and waitForStrip==true then
            suspended=s.input
            if not resumeTimer then
                resumeTimer=hl.timer(resume,{type="repeat",timeout=90})
            else
                resumeTimer:set_enabled(true)
            end
        elseif s.input then
            hl.config({input=s.input})
        end
        for _,row in ipairs({s.left,s.right}) do
            local w=hl.get_window("address:"..row.addr)
            if w and w.stable_id==row.id then mark(w,false) end
        end
    end
    local function resize(s,l,r,delta)
        local total=s.a.w-s.w
        -- Keep a usable width on smaller outputs, and never jump on pickup.
        local min=math.min(480,math.floor(total*.32),s.initial,total-s.initial)
        local width=math.max(min,math.min(total-min,math.floor(s.initial+delta+.5)))
        if s.width==width then return end
        s.width=width
        local left={x=s.a.x,y=s.y,w=width,h=s.h}
        local right={x=s.a.x+width+s.w,y=s.y,w=total-width,h=s.h}
        api.place(l,left)
        api.place(r,right)
        api.remember(l,left)
        api.remember(r,right)
    end
    local function update(released)
        local s=drag
        if not s then return end
        local p=hl.get_cursor_pos()
        local l,r=api.resolve(s.left),api.resolve(s.right)
        s.ticks=s.ticks+1
        if not p or not usable(l) or not usable(r) or not enabled() or s.ticks>5600 then
            clear();later();return
        end
        local delta=p.x-s.px
        if s.moved or math.abs(delta)>=2 then
            tap=nil
            s.moved=true
            resize(s,l,r,delta)
        elseif released then
            if tap and tap.l==s.left.id and tap.r==s.right.id and math.abs(tap.y-p.y)<6 then
                tap=nil
                resize(s,l,r,s.a.midX-s.a.right-s.a.x-s.initial)
            else
                tap={l=s.left.id,r=s.right.id,y=p.y}
                if not tapTimer then
                    tapTimer=hl.timer(function()tapTimer:set_enabled(false);tap=nil end,{type="repeat",timeout=360})
                else
                    tapTimer:set_enabled(false)
                    tapTimer:set_timeout(360)
                    tapTimer:set_enabled(true)
                end
            end
        end
        if released then
            clear(s.moved)
            refresh()
            later()
        end
    end
    local function start(under)
        if not enabled() or drag or (under and (under.fullscreen or 0)>0) then return false end
        local p=hl.get_cursor_pos()
        if not p then return false end
        -- Normal clicks must not enumerate or compare window pairs on
        -- the compositor thread. Revalidate only a published handle.
        local hit=false
        for _,r in ipairs(regions) do
            if p.x>=r.x and p.x<r.x+r.w and p.y>=r.y and p.y<r.y+r.h then hit=true;break end
        end
        if not hit then return false end
        for _,pair in ipairs(pairs_at()) do
            if p.x>=pair.x and p.x<pair.x+pair.w and p.y>=pair.y and p.y<pair.y+pair.h then
                if under and under.floating and (under.focus_history_id or 0)<=pair.depth then return false end
                local l,r=pair.left,pair.right
                drag={left=api.identity(l),right=api.identity(r),a=pair.a,px=p.x,y=pair.y,
                    w=pair.w,h=pair.h,width=l.size.x,initial=l.size.x,ticks=0}
                mark(l,true);mark(r,true)
                if not timer then
                    timer=hl.timer(function()update(false)end,{type="repeat",timeout=8})
                else
                    timer:set_enabled(true)
                end
                -- On entering the old gap a background client can get
                -- focus before the resized windows reach the cursor.
                -- Suspend focus-follows-mouse only for this gesture.
                local follow=hl.get_config("input.follow_mouse")
                local override=hl.get_config("input.float_switch_override_focus")
                if suspended then
                    resumeTimer:set_enabled(false)
                    drag.input=suspended
                    suspended=nil
                elseif follow and override and (follow~=0 or override~=0) then
                    drag.input={follow_mouse=follow,float_switch_override_focus=override}
                    hl.config({input={follow_mouse=0,float_switch_override_focus=0}})
                end
                local lower,upper=l,r
                if l.active then lower,upper=r,l end
                hl.dispatch(hl.dsp.window.alter_zorder({mode="top",window=lower}))
                hl.dispatch(hl.dsp.window.alter_zorder({mode="top",window=upper}))
                return true
            end
        end
        return false
    end
    hl.on("config.reloaded",refresh)
    hl.on("config.unload",clear)
    hl.on("window.active",function() if not drag and last~=nil then later() end end)
    hl.on("monitor.layout_changed",function()clear();later()end)
    hl.on("workspace.active",function()clear();later()end)
    hl.on("window.close",function(w)
        if drag and (drag.left.id==w.stable_id or drag.right.id==w.stable_id) then clear() end
        later()
    end)
    for _,event in ipairs({"window.open","window.fullscreen","window.move_to_workspace","window.minimize"}) do
        hl.on(event,later)
    end
    return {start=start,finish=function()update(true)end,cancel=clear,refresh=later,scan=refresh}
end
return {setup=setup}
