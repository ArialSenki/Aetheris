-- Applies only in the Aetheris session. Existing windows keep their geometry.
if not os.getenv("AETHERIS_SESSION") then return end
local home = os.getenv("HOME")
local installed = io.open(home .. "/.config/quickshell/aetheris/modules/windowpicker/WindowPicker.qml", "r")
if not installed then return end
installed:close()

local defaults = "0 0 0 1"
local shortcuts
local settings = io.open(home .. "/.config/aetheris/ventanas.conf", "r")
local line = settings and settings:read("*l") or defaults
if settings then settings:close() end
local function valid(value)
    if type(value)~="string" or #value<7 or #value>29 or #value%2==0 then return false end
    return value:match("^[012]"..(" [01]"):rep((#value-1)/2).."$")~=nil
end
if not valid(line) then line=defaults end

local adjustment=dofile(os.getenv("AETHERIS_SESSION").."/lib/mantenimiento/ajuste.lua")
hl.window_rule({name="aetheris-steam-toasts",
    match={class="steam",title="(?i)^notificationtoasts_.*$"},
    float=true,no_initial_focus=true,focus_on_activate=false})
-- A background game asking for attention must not reclaim the keyboard.
-- Leave initial mapping, explicit focus and Steam's main window untouched.
hl.window_rule({name="aetheris-game-activation",match={class="^(steam_app_[0-9]+|gamescope)$"},
    focus_on_activate=false})
local rule = hl.window_rule({
    name = "aetheris-floating",
    enabled = false,
    match = { class = "negative:^(steam_app_.*|gamescope|org.quickshell)$" },
    float = true,
})

-- Use the same outer gap as snapping. Hyprland normally uses a separate
-- work area for floating windows and doubles the gap for a single tile.
local profile=package.loaded.variables
if profile and profile.windowGapsOut then
    local margin=profile.windowGapsOut
    hl.config({general={float_gaps=margin}})
    hl.workspace_rule({workspace="w[tv1]s[false]",gaps_out=margin})
    hl.workspace_rule({workspace="f[1]s[false]",gaps_out=margin,float_gaps=margin})
end

-- The picker is a full-output overlay. Sliding it out moves its dimmer
-- across an already moving image. Only the picker should fade in place.
hl.layer_rule({name="aetheris-picker-fade",match={namespace="^caelestia-window-picker$"},animation="fade"})
-- Hyprland uses fadeIn for both window entry and fullscreen visibility.
-- Leave headroom for the first frames after a game releases the output.
-- The standard curve already covers ~70% in the first 50 ms.
local animate=package.loaded["hyprland.animations"] and hl.get_config("animations.enabled")~=false
if animate then
    hl.curve("aetherisBlend",{type="bezier",points={{0.32,0},{0.42,1}}})
    -- Start ordinary toplevels and dialogs at their final geometry. A
    -- single native alpha curve covers both XWayland and Wayland. Leave
    -- move, close, layers and explicit app animations alone.
    hl.animation({leaf="windowsIn",enabled=true,speed=2.35,bezier="aetherisBlend",style="popin 100%"})
    hl.animation({leaf="fadeIn",enabled=true,speed=2.35,bezier="aetherisBlend"})
    hl.animation({leaf="fadeSwitch",enabled=true,speed=1.6,bezier="aetherisBlend"})
end

local visual,present,placePointer,releaseCover,followSelection
local function cycle(forward)
    local action=forward and hl.dsp.window.cycle_next() or hl.dsp.window.cycle_next({next=false})
    return function()
        local result=hl.dispatch(action)
        local selected=hl.get_active_window()
        if selected then
            releaseCover(selected)
            present(selected)
            placePointer(selected)
        end
        return result
    end
end
local function picker(on)
    if visual == on then return end
    for _, key in ipairs({"ALT + TAB", "SHIFT + ALT + TAB", "CTRL + ALT + TAB", "CTRL + SHIFT + ALT + TAB"}) do
        hl.unbind(key)
    end
    if on then
        hl.bind("ALT + TAB", hl.dsp.global("caelestia:windowPickerNext"), {repeating=true, description="Aetheris · Ventana siguiente"})
        hl.bind("SHIFT + ALT + TAB", hl.dsp.global("caelestia:windowPickerPrevious"), {repeating=true, description="Aetheris · Ventana anterior"})
        hl.bind("CTRL + ALT + TAB", hl.dsp.global("caelestia:windowPickerOpen"), {description="Aetheris · Selector de ventanas"})
    else
        hl.bind("ALT + TAB", cycle(true), {repeating=true})
        hl.bind("SHIFT + ALT + TAB", cycle(false), {repeating=true})
        hl.bind("CTRL + ALT + TAB", hl.dsp.group.next(), {repeating=true})
    end
    hl.bind("CTRL + SHIFT + ALT + TAB", hl.dsp.group.prev(), {repeating=true})
    visual = on
end

-- 0 combinado (perfil anterior), 1 Windows, 2 original.
local mode, follow, changing, snap, assist, grab, handles, grips, showButtons, buttons, compact
local pairOnOpen,gameFull,restorePair,gameBlend=false,false,true,true
local autoTag = "aetheris-from-tile"
local function regular(w)
    return not adjustment.ignored(w) and w.mapped and not w.hidden and not w.pinned and not w.group
        and (w.fullscreen or 0) == 0 and w.content_type ~= "game"
        and (not w.class:match("^steam_app_") or adjustment.organizer(w)) and w.class ~= "gamescope"
        and (w.class ~= "steam_proton" or adjustment.organizer(w)) and w.class ~= "org.quickshell"
end

local function detach(w, x, y, width, height)
    hl.dispatch(hl.dsp.window.float({action="on", window=w}))
    if not w.floating then return false end
    hl.dispatch(hl.dsp.window.resize({x=width, y=height, relative=false, window=w}))
    hl.dispatch(hl.dsp.window.move({x=x, y=y, relative=false, window=w}))
    return true
end

-- Snapshot all rectangles before the first tile leaves the layout. Only
-- tiles converted by this preset should return when the user switches back.
local function convert_visible(enter)
    local candidates = {}
    local current = hl.get_active_window()
    for _, w in ipairs(hl.get_windows({mapped=true})) do
        if regular(w) then
            if enter and w.visible and not (w.workspace and w.workspace.special) and not w.floating then
                table.insert(candidates, {w, w.at.x, w.at.y, w.size.x, w.size.y})
            elseif not enter then
                for _, tag in ipairs(w.tags or {}) do
                    if tag == autoTag then
                        hl.dispatch(hl.dsp.window.tag({window=w, tag="-" .. autoTag}))
                        if w.floating then hl.dispatch(hl.dsp.window.float({action="off", window=w})) end
                        break
                    end
                end
            end
        end
    end
    for _, item in ipairs(candidates) do
        if detach(table.unpack(item)) then
            hl.dispatch(hl.dsp.window.tag({window=item[1], tag="+" .. autoTag}))
        end
    end
    if current and current.mapped and not current.active then
        hl.dispatch(hl.dsp.focus({window=current}))
    end
end

local function raise_selected(w)
    if changing or not w or not w.mapped or not w.floating or w.hidden
        or (w.fullscreen or 0) ~= 0 or w.pinned then return end
    if mode == "1" or (mode == "0" and follow == 0) then
        hl.dispatch(hl.dsp.window.alter_zorder({mode="top", window=w}))
    end
end
hl.on("window.active", raise_selected)

-- A tiled client sits below every floating client, regardless of focus.
local function obscured(w)
    for _,v in ipairs(hl.get_windows({mapped=true})) do
        if v.floating and v.visible and not v.hidden and not v.pinned and v.workspace
            and v.workspace.id==w.workspace.id and v.monitor and v.monitor.name==w.monitor.name
            and v.at.x<w.at.x+w.size.x and w.at.x<v.at.x+v.size.x
            and v.at.y<w.at.y+w.size.y and w.at.y<v.at.y+v.size.y then return true end
    end
    return false
end

local promoted={}
local gameFullTag,canvasTag,fadeTag="aetheris-game-full","aetheris-game-canvas","aetheris-game-transition"
local function tagged(w,name)
    for _,tag in ipairs(w.tags or {}) do if tag==name then return true end end
    return false
end
local function mark(w,tag)
    hl.dispatch(hl.dsp.window.tag({window=w,tag=tag}))
end
hl.window_rule({name=fadeTag,match={tag=fadeTag},opacity="0.03 override 0.03 override",no_blur=true})
local function managed(w) return tagged(w,gameFullTag) end
-- In combined mode a new tile would first halve the background game's
-- resolution, then resize it again when present() detaches the new app.
-- Some games reassert fullscreen in response. Float ordinary newcomers
-- before layout, scoped to the workspace containing that large game tile.
local gameRules={}
local function syncGameRules(closing)
    local wanted={}
    if mode=="0" then
        for _,w in ipairs(hl.get_windows({mapped=true})) do
            if w.stable_id~=closing and (not w.floating or tagged(w,canvasTag)) and not w.hidden and not w.pinned and not w.group
                and w.workspace and not w.workspace.special and w.workspace.id>0 and w.monitor
                and (w.content_type=="game" or w.class=="gamescope" or (w.class or ""):match("^steam_app_%d+$"))
                and not adjustment.organizer(w) then
                local mw,mh=adjustment.logicalSize(w.monitor)
                if w.size.x>=mw*.72 and w.size.y>=mh*.72 then wanted[w.workspace.id]=true end
            end
        end
    end
    for id in pairs(wanted) do
        if not gameRules[id] then
            local r=hl.window_rule({name="aetheris-game-workspace-"..id,enabled=false,float=true,
                match={workspace=tostring(id),class="negative:^(steam_app_.*|steam_proton|gamescope|org[.]quickshell)$"}})
            gameRules[id]={rule=r,enabled=false}
        end
    end
    for id,item in pairs(gameRules) do
        local enabled=wanted[id]==true
        if item.enabled~=enabled then
            item.enabled=enabled
            item.rule:set_enabled(enabled)
        end
    end
end
hl.on("window.move_to_workspace",function() syncGameRules() end)
local function borderless(w)
    if not w or not w.mapped or w.pinned or w.group or not w.monitor
        or (w.floating and not tagged(w,canvasTag))
        or not w.workspace or w.workspace.special or adjustment.organizer(w)
        or (w.fullscreen_client~=0 and not (w.fullscreen_client==2 and (managed(w) or tagged(w,canvasTag))))
        or not (w.content_type=="game" or w.class=="gamescope" or (w.class or ""):match("^steam_app_%d+$")) then return false end
    for _,tag in ipairs(w.tags or {}) do
        if tag=="aetheris-dialog" or tag=="aetheris-mo2-dialog" or tag:match("^xwl_popup") then return false end
    end
    local mw,mh=adjustment.logicalSize(w.monitor)
    return w.size.x>=mw*.72 and w.size.y>=mh*.72
end
-- When the pointer is over the half being minimized, Hyprland normally
-- focuses whatever is under that point. Keep the remaining app above a
-- background game, without moving the pointer or crossing outputs.
local function sameDesk(w,v)
    return w.workspace and not w.workspace.special and w.monitor and not w.monitor.active_special_workspace
        and v.stable_id~=w.stable_id and v.mapped and not v.hidden and not v.pinned
        and v.monitor and v.monitor.name==w.monitor.name and v.workspace and not v.workspace.special
        and v.workspace.id==w.workspace.id
end
local function gameBelow(w)
    for _,v in ipairs(hl.get_windows({mapped=true})) do
        if sameDesk(w,v) and v.fullscreen==0 and (tagged(v,canvasTag) or borderless(v)) then return true end
    end
    return false
end
local function desktopPeer(w)
    local best,rank=nil,math.huge
    for _,v in ipairs(hl.get_windows({mapped=true})) do
        if sameDesk(w,v) and v.visible and regular(v) and v.accepts_input~=false
            and not v.class:match("^pinentry") and not v.class:match("^polkit%-")
            and v.class~="org.freedesktop.impl.portal.desktop.gtk" then
            local r=v.focus_history_id or -1
            r=r>=0 and r or 1000000
            if r<rank then best,rank=v,r end
        end
    end
    return best
end
local function keepDesktopFocus(w)
    if changing or not gameBelow(w) then return end
    local nextWindow=desktopPeer(w)
    if nextWindow then hl.dispatch(hl.dsp.focus({window=nextWindow})) end
end
local function fillGame(w)
    if not gameFull or not w or not w.active or w.hidden or (w.fullscreen~=0 and w.fullscreen~=1)
        or not borderless(w) then return false end
    -- Only the compositor goes fullscreen. Never ask Proton to change its
    -- video mode, and never take ownership of a native fullscreen request.
    hl.dispatch(hl.dsp.window.fullscreen_state({window=w,internal=2,client=w.fullscreen_client,action="set"}))
    if w.fullscreen~=2 then return false end
    if not managed(w) then hl.dispatch(hl.dsp.window.tag({window=w,tag="+"..gameFullTag})) end
    return true
end
local function returnGame(w)
    if fillGame(w) then return end
    if not w or not w.active or not w.mapped or w.hidden or w.pinned or w.group
        or not w.workspace or w.workspace.special or not w.monitor or (w.fullscreen or 0)~=0
        or w.fullscreen_client==nil or adjustment.organizer(w)
        or not (w.content_type=="game" or w.class=="gamescope" or w.class:match("^steam_app_%d+$")) then return end
    for _,tag in ipairs(w.tags or {}) do
        if tag=="aetheris-dialog" or tag=="aetheris-mo2-dialog" or tag:match("^xwl_popup") then return end
    end
    if w.floating then
        hl.dispatch(hl.dsp.window.alter_zorder({mode="top",window=w}))
        return
    end
    local mw,mh=adjustment.logicalSize(w.monitor)
    -- Only a large borderless tile, selected by the user, needs a compositor
    -- slot. Preserve the client protocol state. Never resize or float Steam
    -- dialogs or change the game's own fullscreen request.
    if w.size.x<mw*.72 or w.size.y<mh*.72 or not obscured(w) then return end
    hl.dispatch(hl.dsp.window.fullscreen_state({window=w,internal=1,client=w.fullscreen_client,action="set"}))
    if w.fullscreen==1 and w.fullscreen_client==0 then promoted[w.stable_id]=w.address end
end

present=function(w)
    if changing or not regular(w) or not w.visible or not w.workspace
        or w.workspace.special or not w.monitor or w.accepts_input==false then return end
    if not w.floating then
        local covered=obscured(w)
        if not covered then return end
        local x,y,width,height=w.at.x,w.at.y,w.size.x,w.size.y
        -- Keep the exact tile rectangle, even for a single large tile.
        if not detach(w,x,y,width,height) then return end
        hl.dispatch(hl.dsp.window.tag({window=w,tag="+"..autoTag}))
    end
    hl.dispatch(hl.dsp.window.alter_zorder({mode="top",window=w}))
end

-- Maximized and fullscreen clients compete for a single compositor slot.
-- Never send a leave-fullscreen request to the game. Park only the internal
-- state and remember the exact owner, including a maximized desktop client.
local parked,normalFrames={},{}
local switching=false
local function owner(w)
    if not w.workspace or w.workspace.special or not w.monitor or w.pinned then return end
    for _,v in ipairs(hl.get_windows({mapped=true})) do
        if not v.hidden and v.stable_id~=w.stable_id and (v.fullscreen or 0)>0
            and v.workspace and v.workspace.id==w.workspace.id
            and v.monitor and v.monitor.name==w.monitor.name then return v end
    end
end
local function internalMode(w,mode,client)
    hl.dispatch(hl.dsp.window.fullscreen_state({window=w,internal=mode,client=client or w.fullscreen_client,action="set"}))
end
-- A maximized floating window normally shrinks as soon as the compositor
-- slot is released. Preserve its visible rectangle through the crossfade.
-- Keep the restore box separately until the user actually unmaximizes.
local function frame(w)
    return {x=w.at.x,y=w.at.y,w=w.size.x,h=w.size.y}
end
local function setFrame(w,r)
    if w.size.x~=r.w or w.size.y~=r.h then
        hl.dispatch(hl.dsp.window.resize({window=w,x=r.w,y=r.h,relative=false}))
    end
    if w.at.x~=r.x or w.at.y~=r.y then
        hl.dispatch(hl.dsp.window.move({window=w,x=r.x,y=r.y,relative=false}))
    end
end
local function desktopFrame(w)
    if w.fullscreen==1 and w.fullscreen_client==1 and w.floating and not w.pinned and not w.group
        and w.content_type~="game" and w.class~="gamescope"
        and (not w.class:match("^steam_app_") or adjustment.organizer(w)) then return frame(w) end
end
local function keepFrame(w,r,box)
    if not box or not w.floating or not w.mapped or w.fullscreen~=0 or w.size.x<1 or w.size.y<1 then return end
    if box.x==w.at.x and box.y==w.at.y and box.w==w.size.x and box.h==w.size.y then return end
    r.normal=r.normal or frame(w)
    setFrame(w,box)
end
local function snapshot(w,mode)
    return {pid=w.pid,address=w.address,workspace=w.workspace.id,monitor=w.monitor.name,
        client=w.fullscreen_client,mode=mode}
end
local function samePlace(w,record)
    return w.mapped and not w.pinned and record.pid==w.pid and record.address==w.address
        and w.workspace and not w.workspace.special and record.workspace==w.workspace.id
        and w.monitor and record.monitor==w.monitor.name
end
local function matches(w,record)
    return w.fullscreen==0 and record.client==w.fullscreen_client and samePlace(w,record)
end
local function savedFrame(w)
    local r=normalFrames[w.stable_id]
    if r and w.floating and not w.group and samePlace(w,r) then return r.normal end
end

-- Lua locals are discarded on reload. Static window tags survive just long
-- enough to hand the parked state to the next config. Recompute the entire
-- marker from the live client before accepting it; never infer a previous
-- mode from fullscreen_client (a borderless game's 1/0 is intentional).
local parkPrefix="aetheris-park-v1-"
local function marker(id,record)
    local fields={id,record.pid,record.address,record.workspace,record.monitor,record.client,math.tointeger(record.mode)}
    if record.resumeClient then fields[#fields+1]="restore1" end
    local value=table.concat(fields,"/")
    local name=parkPrefix..value:gsub("[^%w]",function(c)return string.format("_%02x",string.byte(c)) end)
    local r=record.normal
    if r then name=name..string.format("-g%d_%d_%d_%d",r.x,r.y,r.w,r.h) end
    return name
end
hl.on("config.unload",function()
    for id,record in pairs(normalFrames) do
        local w=hl.get_window("address:"..record.address)
        if w and w.stable_id==id and desktopFrame(w) and savedFrame(w) then
            hl.dispatch(hl.dsp.window.tag({window=w,tag="+"..marker(id,record).."-max"}))
        end
    end
    for id,record in pairs(parked) do
        local w=hl.get_window("address:"..record.address)
        if w and w.stable_id==id and matches(w,record) then
            hl.dispatch(hl.dsp.window.tag({window=w,tag="+"..marker(id,record)}))
        end
    end
end)
local function adoptPark(w)
    for _,tag in ipairs(w.tags or {}) do
        if tag:sub(1,#parkPrefix)==parkPrefix and tag:match("^[%w_%-]+$") then
            hl.dispatch(hl.dsp.window.tag({window=w,tag="-"..tag}))
            if w.stable_id and w.workspace and w.monitor and w.fullscreen_client~=nil then
                local raw=tag:gsub("%-max$","")
                local base,x,y,width,height=raw:match("^(.-)%-g(%-?%d+)_(%-?%d+)_(%d+)_(%d+)$")
                base=base or raw
                local mode=tonumber(base:sub(-1))
                if mode==1 or mode==2 then
                    local record=snapshot(w,mode)
                    if base:sub(-8)=="restore1" and record.client==0 then record.resumeClient=1 end
                    if x and mode==1 and w.floating and #x<=7 and #y<=7 and #width<=5 and #height<=5
                        and tonumber(width)>0 and tonumber(height)>0 then
                        record.normal={x=tonumber(x),y=tonumber(y),w=tonumber(width),h=tonumber(height)}
                    end
                    if matches(w,record) and marker(w.stable_id,record)==tag then parked[w.stable_id]=record end
                    if record.normal and desktopFrame(w) and marker(w.stable_id,record).."-max"==tag then
                        normalFrames[w.stable_id]=record
                    end
                end
            end
        end
    end
end
-- Keep a borderless game at output size behind floating desktop windows.
-- Only take over a single game tile we promoted ourselves. A second tile
-- needs the regular layout and must never be buried behind a float.
local function gameCanvas(w)
    if not w.floating then
        for _,v in ipairs(hl.get_windows({mapped=true})) do
            if v.stable_id~=w.stable_id and v.workspace and v.workspace.id==w.workspace.id
                and not v.hidden and not v.floating then return end
        end
        local m=w.monitor
        local width,height=adjustment.logicalSize(m)
        if not detach(w,m.x,m.y,width,height) then return end
        mark(w,"+"..canvasTag)
    end
    return true
end
local function keepGameSize(w)
    if not gameFull or mode=="2" or not managed(w) or not borderless(w) or w.fullscreen~=0 or not gameCanvas(w) then return end
    hl.dispatch(hl.dsp.window.alter_zorder({window=w,mode="bottom"}))
end
local function park(w)
    local mode=w.fullscreen
    if not w.stable_id or (mode~=1 and mode~=2) or w.fullscreen_client==nil then return false end
    local record=snapshot(w,mode)
    local box=desktopFrame(w)
    record.normal=box and savedFrame(w)
    normalFrames[w.stable_id]=nil
    internalMode(w,0)
    if w.fullscreen~=0 then
        if record.normal then normalFrames[w.stable_id]=record end
        return false
    end
    if mode==2 then keepGameSize(w) end
    keepFrame(w,record,box)
    parked[w.stable_id]=record
    return true
end
local function restoreMode(w)
    local record=parked[w.stable_id]
    if not record then return end
    if not matches(w,record) then
        parked[w.stable_id]=nil
        return
    end
    if w.hidden or owner(w) then return end
    -- Drop the entry before dispatch to avoid re-entering via window.active.
    parked[w.stable_id]=nil
    if fillGame(w) then return end
    internalMode(w,record.mode,record.resumeClient)
    if record.normal and desktopFrame(w) and samePlace(w,record) then
        local saved=snapshot(w,1)
        saved.normal=record.normal
        normalFrames[w.stable_id]=saved
    end
    if w.mapped and w.fullscreen==0 and w.fullscreen_client==record.client then
        parked[w.stable_id]=record
    end
end
-- XWayland may withdraw, reassert and withdraw fullscreen again after
-- Alt+Tab. Each client change can evict the unrelated maximized owner.
-- Track state edges of that exact pair, never a time window in which a
-- user's own Restore would be ignored. No polling or focus dispatch.
local guards={}
local deferred,repairTimer
local function repairOnce()
    repairTimer:set_enabled(false)
    local task=deferred
    deferred=nil
    if not task then return end
    local w=hl.get_active_window()
    local r=task.target
    if not w or w.stable_id~=task.id or not matches(w,r) or w.hidden or owner(w) then return end
    local guard=task.guard
    local v
    if guard then
        v=hl.get_window("address:"..guard.other.address)
        if not v or v.active or v.stable_id~=guard.source or v.hidden then return end
        -- More than one protocol change can arrive before this callback.
        guard.other.client=v.fullscreen_client
        if not matches(v,guard.other) then return end
    end
    internalMode(w,r.mode,r.mode)
    if guard and w.fullscreen==1 and w.fullscreen_client==1 then
        -- A program reacting to configure events must not start a loop.
        guards[task.id]=guard.remaining>0 and guard or nil
    end
end
local function deferMode(id,r,guard)
    deferred={target=r,id=id,guard=guard}
    if repairTimer then repairTimer:set_enabled(true)
    else repairTimer=hl.timer(repairOnce,{timeout=1,type="repeat"}) end
end
hl.on("window.fullscreen",function(w)
    if not w or not w.stable_id then return end
    local id=w.stable_id
    if normalFrames[id] and w.fullscreen==0 then
        local box=savedFrame(w)
        normalFrames[id]=nil
        if box then setFrame(w,box) end
    end
    if promoted[id] and w.fullscreen~=1 then
        local source=promoted[id]
        promoted[id]=nil
        if not switching and w.active and w.address==source and w.fullscreen==0 and w.fullscreen_client==2
            and w.workspace and not w.workspace.special and w.monitor then
            -- Honor the native fullscreen request after a temporary
            -- borderless promotion, only if still the foreground client.
            deferMode(id,snapshot(w,2))
        end
    end
    local guard=guards[id]
    guards[id]=nil
    if w.fullscreen==1 and w.fullscreen_client==1 and w.active and w.workspace and not w.workspace.special
        and w.monitor and w.content_type~="game" and not w.class:match("^steam_app_") then
        for _,v in ipairs(hl.get_windows({mapped=true})) do
            if v.fullscreen==0 and v.fullscreen_client==2 and v.workspace and v.workspace.id==w.workspace.id
                and v.monitor and v.monitor.name==w.monitor.name and not v.active then
                guards[id]={source=v.stable_id,other=snapshot(v,2),desktop=snapshot(w,1),remaining=6}
                break
            end
        end
    elseif guard and not switching and w.active and w.fullscreen==0 and w.fullscreen_client==0 then
        local v=hl.get_window("address:"..guard.other.address)
        if not v or v.active or v.hidden or v.stable_id~=guard.source
            or v.fullscreen_client==guard.other.client
            or (v.fullscreen_client~=0 and v.fullscreen_client~=2) then return end
        guard.other.client=v.fullscreen_client
        guard.desktop.client=0
        if not matches(v,guard.other) or not matches(w,guard.desktop) then return end
        parked[guard.source]=nil
        guard.remaining=guard.remaining-1
        deferMode(id,guard.desktop,guard)
    end
end)
hl.on("window.close",function(w)
    if w and w.stable_id then
        syncGameRules(w.stable_id)
        parked[w.stable_id],guards[w.stable_id],promoted[w.stable_id],normalFrames[w.stable_id]=nil,nil,nil,nil
        for id,guard in pairs(guards) do
            if guard.source==w.stable_id then guards[id]=nil end
        end
    end
end)
-- With a fullscreen owner Hyprland stops painting the covered floats.
-- Give the game focus immediately, fade the windows in their existing
-- positions, then commit fullscreen only if the same game is still active.
-- Hyprland chooses the opening geometry before window.open. Preserve the
-- full rectangle while its native fadeIn paints over the previous frame.
local entryRule=hl.window_rule({name="aetheris-game-entry",enabled=false,
    match={class="^steam_app_[0-9]+$",float=false,xwayland=true},animation="popin 100%"})
-- A native X11 fullscreen request can arrive during fadeIn. Accept the
-- client's state immediately, but do not occlude the desktop until it ends.
local entryTag="aetheris-game-fade-in"
-- Re-evaluate both overrides on fullscreen changes, just like the desktop
-- opacity rule. Otherwise a Proton request can put 95% back mid-transition.
-- Pin the initial alpha, then reveal in a single native fadeSwitch (Alt+Tab).
local rampTag="aetheris-game-ramp"
hl.window_rule({name=entryTag,match={tag=entryTag,fullscreen=false},sync_fullscreen=false,
    opaque=false,no_blur=true,opacity="1 override 1 override 1 override"})
hl.window_rule({name=rampTag,match={tag=rampTag,fullscreen=false},no_anim=true,
    opacity="0.01 override 0.01 override 0.01 override"})
local blend,blendTimer
local function endBlend(commit)
    local b=blend
    if not b then return end
    blend=nil
    blendTimer:set_enabled(false)
    local w=hl.get_active_window()
    if b.entry then
        local source=hl.get_window("address:"..b.record.address)
        if source and source.stable_id==b.id and source.pid==b.record.pid and tagged(source,entryTag) then
            if tagged(source,rampTag) then mark(source,"-"..rampTag) end
            mark(source,"-"..entryTag)
        end
        if commit and w and w.stable_id==b.id and w.fullscreen==0 and samePlace(w,b.record)
            and tagged(w,canvasTag) and not owner(w) then fillGame(w) end
        return
    end
    for _,v in ipairs(hl.get_windows({mapped=true})) do
        if tagged(v,fadeTag) then mark(v,"-"..fadeTag) end
    end
    if commit and w and w.stable_id==b.id and samePlace(w,b.record) and w.fullscreen==0 and not owner(w) then
        restoreMode(w)
        if w.fullscreen==0 then returnGame(w) end
    end
end
local function advanceBlend()
    local b=blend
    if b and b.ramp then
        local w=hl.get_active_window()
        if not w or w.stable_id~=b.id or not samePlace(w,b.record) or w.hidden or not tagged(w,entryTag) then
            return endBlend(false)
        end
        b.ramp=false
        mark(w,"-"..rampTag)
        blendTimer:set_timeout(170) -- fadeSwitch + 10 ms, even if the first frame was late
        return
    end
    endBlend(true)
end
local function entryDelay(w)
    -- With a separate splash, leave it in place through the initial burst
    -- of surface imports. Never delay ordinary switches or other screens.
    for _,v in ipairs(hl.get_windows({mapped=true})) do
        if v.class==w.class and v.pid~=w.pid and v.floating and v.visible and not v.hidden and not v.pinned
            and v.workspace and v.workspace.id==w.workspace.id and v.monitor and v.monitor.name==w.monitor.name
            and v.size.x<w.size.x*.72 and v.size.y<w.size.y*.72 then return 255 end
    end
    return 105
end
local function scheduleBlend(w,entry)
    blend={id=w.stable_id,record=snapshot(w,2),entry=entry,ramp=entry}
    local delay=entry and entryDelay(w) or 160
    if not blendTimer then blendTimer=hl.timer(advanceBlend,{type="repeat",timeout=delay})
    else blendTimer:set_timeout(delay);blendTimer:set_enabled(true) end
end
local function beginEntry(w)
    if not gameBlend or not animate or not gameFull or mode=="2" or blend or not w.active or w.hidden or not w.stable_id
        or w.floating or not w.xwayland or not w.class:match("^steam_app_%d+$")
        or w.fullscreen~=0 or w.fullscreen_client~=0 or not borderless(w) or owner(w)
        or hl.get_config("animations.enabled")==false or not gameCanvas(w) then return false end
    -- Give the new game input and its final pixel size immediately. Only
    -- occlusion waits. Never fade, move, or capture the previous windows.
    hl.dispatch(hl.dsp.window.alter_zorder({window=w,mode="top"}))
    mark(w,"+"..entryTag)
    mark(w,"+"..rampTag)
    scheduleBlend(w,true)
    return true
end
local function beginBlend(w)
    if not gameBlend or not animate or not gameFull or not w.active or w.fullscreen~=0 or not tagged(w,canvasTag)
        or not borderless(w) or hl.get_config("animations.enabled")==false then return false end
    local candidates={}
    for _,v in ipairs(hl.get_windows({mapped=true})) do
        if v.stable_id~=w.stable_id and v.workspace and v.workspace.id==w.workspace.id
            and not v.hidden and v.visible and not v.pinned then
            if not v.floating or not regular(v) or v.class:match("^pinentry") or v.class:match("^polkit") then return false end
            candidates[#candidates+1]=v
        end
    end
    if #candidates==0 then return false end
    hl.dispatch(hl.dsp.window.alter_zorder({window=w,mode="bottom"}))
    scheduleBlend(w,false)
    for _,v in ipairs(candidates) do mark(v,"+"..fadeTag) end
    return true
end
hl.on("config.unload",function() endBlend(false) end)
hl.on("window.close",function(w) if blend and w.stable_id==blend.id then endBlend(false) end end)
-- Returning by clicking the exposed client, or closing the foreground app,
-- must also restore its state. Never warp on passive focus changes.
-- Hyprland eFocusReason includes FOCUS_REASON_CLICK for both press
-- and release. A direct click can focus a tiled game without raising it.
local clickReason=1 << 4
hl.on("window.active",function(w,reason)
    if blend then
        if w and w.stable_id==blend.id then return end
        endBlend(false)
    end
    if switching or not w or not w.active then return end
    if grab and grab.closingFor(w,reason) then return end
    if parked[w.stable_id] then restoreMode(w) end
    if type(reason)~="number" or (reason & clickReason)==0 or changing or w.fullscreen~=0
        or w.pinned or w.group or w.hidden or not w.mapped or not w.workspace or w.workspace.special
        or not w.monitor or w.accepts_input==false then return end
    for _,tag in ipairs(w.tags or {}) do
        if tag=="aetheris-dialog" or tag=="aetheris-mo2-dialog" or tag:match("^xwl_popup") then return end
    end
    if w.floating and (mode=="1" or (mode=="0" and follow==0)) then return end -- already raised
    if not w.floating and not owner(w) then returnGame(w) end
    if w.fullscreen==0 and not w.class:match("^pinentry") and not w.class:match("^polkit%-")
        and w.class~="org.freedesktop.impl.portal.desktop.gtk" then present(w) end
end)

releaseCover=function(w)
    if not w or w.hidden or not w.mapped then return end
    local cover=owner(w)
    if cover then park(cover) end
    if w.active then
        restoreMode(w)
        if not owner(w) then returnGame(w) end
    end
end

-- Coordinates are global logical pixels. Aim inside the visible portion,
-- even when the window spans a seam or an output has a negative origin.
placePointer=function(w,refresh)
    if not w or not w.active or w.hidden or not w.mapped or not w.monitor or not w.at or not w.size
        or w.visible==false or w.accepts_input==false or not followSelection then return end
    local m=w.monitor
    local x,y=math.max(w.at.x,m.x or 0),math.max(w.at.y,m.y or 0)
    local mw,mh=adjustment.logicalSize(m)
    local right=math.min(w.at.x+w.size.x,(m.x or 0)+mw)
    local bottom=math.min(w.at.y+w.size.y,(m.y or 0)+mh)
    if right<=x or bottom<=y then return end
    local pos=hl.get_cursor_pos()
    local inside=pos and pos.x>=x and pos.x<right and pos.y>=y and pos.y<bottom
    if inside and not refresh then return end
    -- Refresh a game cursor in place if it already falls on the selected app.
    hl.dispatch(hl.dsp.cursor.move({x=inside and pos.x or math.floor((x+right)/2),
        y=inside and pos.y or math.floor((y+bottom)/2),relative=false}))
end

function aetheris_front(address,pid)
    local w=hl.get_window("address:"..address)
    if not w or w.pid~=pid or not w.mapped or w.hidden then return false end
    local cover=owner(w)
    local covered=cover and w.visible==false and not w.allowed_over_fullscreen and (w.fullscreen or 0)==0
    local minimized=buttons and buttons.origin(w)
    if adjustment.ignored(w,covered or minimized~=nil) then return false end
    local restoreMax=false
    if minimized then
        local restored
        restored,restoreMax=buttons.restore(w,true)
        if not restored then return false end
        cover=owner(w)
    end
    local old=hl.get_active_window()
    local refresh=old and old.stable_id~=w.stable_id and (old.fullscreen==2
        or old.content_type=="game" or ((old.class or ""):match("^steam_app_") and not adjustment.organizer(old)))
    endBlend(false)
    switching=true
    local held=cover and park(cover)
    hl.dispatch(hl.dsp.focus({window=w}))
    if w.active then
        if old and old.stable_id~=w.stable_id and beginBlend(w) then
            switching=false
            return true
        end
        restoreMode(w)
        if restoreMax and w.fullscreen==0 and not owner(w) then
            hl.dispatch(hl.dsp.window.fullscreen({window=w,mode="maximized",action="set"}))
        end
        if not owner(w) then returnGame(w) end
        present(w)
        -- A game can leave its cursor hidden even inside the new bounds.
        -- Refresh pointer focus once, without injecting a click or a timer.
        if w.fullscreen~=2 and w.content_type~="game" and (not w.class:match("^steam_app_") or adjustment.organizer(w)) then
            placePointer(w,refresh)
        end
    elseif held then
        restoreMode(cover)
    end
    switching=false
    return w.active
end

-- A new tile can clear BOTH maximized flags before window.open. Record
-- the exact desktop owner across this mapping only. Never take focus or
-- resize the incoming client. A normal window must stay normal.
local beforeMap,beforePair
hl.on("window.open_early",function(w)
    beforeMap,beforePair=nil,nil
    if not w or not w.stable_id or w.pinned then return end
    if pairOnOpen then
        local last=hl.get_active_window() or owner(w)
        if last and last.stable_id~=w.stable_id and last.monitor and last.workspace and not last.workspace.special
            and (last.floating or last.fullscreen==1) and not last.hidden and last.mapped then
            beforePair={incoming=w.stable_id,id=last.stable_id,record=snapshot(last,last.fullscreen)}
        end
    end
    local prev=owner(w) or hl.get_active_window()
    if not prev or not prev.stable_id or prev.stable_id==w.stable_id or not prev.mapped
        or prev.hidden or prev.pinned or prev.group or not prev.workspace or prev.workspace.special
        or not prev.monitor or prev.fullscreen~=1 or prev.fullscreen_client~=1
        or prev.content_type=="game" or prev.class=="gamescope"
        or ((prev.class or ""):match("^steam_app_") and not adjustment.organizer(prev)) then return end
    beforeMap={incoming=w.stable_id,id=prev.stable_id,record=snapshot(prev,1),box=desktopFrame(prev)}
end)
local function rememberDisplaced(w)
    local pending=beforeMap
    beforeMap=nil
    if not pending or not w or w.stable_id~=pending.incoming or not w.mapped or w.hidden
        or not w.active or w.pinned or not w.workspace or w.workspace.special or not w.monitor then return end
    local r=pending.record
    if w.workspace.id~=r.workspace or w.monitor.name~=r.monitor then return end
    local prev=hl.get_window("address:"..r.address)
    if not prev or prev.stable_id~=pending.id or prev.active or prev.group then return end
    if prev.fullscreen_client==0 then r.client=0;r.resumeClient=1 end
    if matches(prev,r) then
        parked[pending.id]=r
        -- A freshly mapped game can already have displaced a maximized
        -- window before it requests fullscreen. Use the same borderless
        -- check as Alt+Tab, never cover a newly mapped tile with the desktop.
        if pending.box and not w.floating and w.fullscreen==0 and w.class~="steam_app_489830"
            and w.class~="steam_app_22380" then returnGame(w) end
        if w.fullscreen~=0 or tagged(w,canvasTag) or regular(w) then keepFrame(prev,r,pending.box) end
    end
end

local function browserMain(w)
    return w.class=="firefox" and (w.initial_title=="Mozilla Firefox"
        or (w.initial_title or ""):match(" — Mozilla Firefox$")~=nil)
end
local function browserSize(w)
    -- Firefox can request a 296 px restore height when maximization was
    -- declined. Repair only a tiny main window once, never a later resize.
    if not w.floating or not browserMain(w) or w.size.x>640 or w.size.y>380 or not w.monitor
        or not w.monitor.reserved or not w.workspace or w.workspace.special then return end
    for _,v in ipairs(hl.get_windows({mapped=true})) do
        if v.pid==w.pid and v.stable_id~=w.stable_id and browserMain(v) then return end
    end
    local a=adjustment.area(w.monitor)
    if a.w<800 or a.h<500 then return end
    local width,height=math.min(a.w,math.max(800,math.floor(a.w*.70+.5))),math.floor(a.h*.80+.5)
    setFrame(w,{x=a.x+math.floor((a.w-width)/2),y=a.y+math.floor((a.h-height)/2),w=width,h=height})
end
local function tryPair(w,prior)
    if not pairOnOpen or not prior or not grab or not w.active or not regular(w)
        or prior.incoming~=w.stable_id or not w.workspace or w.workspace.special then return end
    local prev=hl.get_window("address:"..prior.record.address)
    if not prev or prev.stable_id~=prior.id or not samePlace(prev,prior.record)
        or prev.class=="steam" or w.class=="steam" or adjustment.organizer(prev) or adjustment.organizer(w)
        or (prev.class=="firefox" and not browserMain(prev)) or (w.class=="firefox" and not browserMain(w)) then return end
    -- Natively floating utility windows are usually dialogs. Only accept
    -- a browser main window or an independent large app on a game workspace.
    if w.floating and not browserMain(w) then
        local r=gameRules[w.workspace.id]
        if not r or not r.enabled or prev.pid==w.pid or w.size.x<760 or w.size.y<480 then return end
    end
    local old=parked[prior.id]
    if grab.pairOnOpen(prev,w,old and old.normal,prior.record.mode==1) then
        parked[prior.id]=nil
        return true
    end
end
local opening,openTimer={}
local function afterOpen()
    local batch=opening
    opening={}
    for address,entry in pairs(batch) do
        local w=hl.get_window("address:"..address)
        if w and w.stable_id==entry.id and (w.active or w.class=="steam") then
            -- An ordinary newly opened desktop window can already be
            -- allowed over a fullscreen owner before its native maximize.
            if not tryPair(w,entry.prior) and w.active and w.allowed_over_fullscreen and regular(w) then
                local cover=owner(w)
                -- Steam launch notices and other floating tools can sit
                -- above a maximized desktop without taking its slot.
                if not (w.floating and cover and desktopFrame(cover)) then releaseCover(w) end
            end
            present(w)
        end
    end
end
hl.on("window.open",function(w)
    local prior=beforePair
    beforePair=nil
    local entering=beginEntry(w)
    rememberDisplaced(w)
    syncGameRules()
    if not entering and gameFull and w.active and not owner(w) then fillGame(w) end
    if not regular(w) then return end
    browserSize(w)
    opening[w.address]={id=w.stable_id,prior=prior}
    if not openTimer then
        openTimer=hl.timer(function()openTimer:set_enabled(false);afterOpen()end,{type="repeat",timeout=65})
    else
        openTimer:set_enabled(false);openTimer:set_timeout(65);openTimer:set_enabled(true)
    end
end)

function aetheris_windows(value)
    assert(valid(value))
    endBlend(false)
    if grab then grab.cancel() end
    local nextMode = value:sub(1,1)
    local nextFollow = tonumber(value:sub(3,3))
    rule:set_enabled(nextMode == "1")
    hl.config({
        binds = {drag_center_window=nextMode=="2",drag_threshold=nextMode=="2" and 0 or 3},
        -- Mode 2 sends pointer events to hovered surfaces while preserving
        -- keyboard focus. Only a deliberate selection may move the pointer.
        input = {follow_mouse=nextFollow==1 and 1 or 2, float_switch_override_focus=nextFollow,
            focus_on_close=nextFollow==1 and 1 or 2},
        misc = {mouse_move_focuses_monitor=nextFollow==1},
        cursor = {no_warps=true,warp_on_change_workspace=0,warp_on_monitor_change=0,warp_on_toggle_special=0},
        general = {resize_on_border=value:sub(5,5) == "1"},
    })
    picker(value:sub(7,7) == "1")
    if mode and mode ~= nextMode and (mode == "1" or nextMode == "1" or nextMode == "2") then
        changing = true
        local ok, err = pcall(convert_visible, nextMode == "1")
        changing = false
        assert(ok, err)
    end
    mode, follow, snap = nextMode, nextFollow, value:sub(9,9)~="0"
    pairOnOpen=mode=="0" and value:sub(23,23)=="1"
    restorePair=value:sub(27,27)~="0"
    gameBlend=value:sub(29,29)~="0"
    if grab and (not pairOnOpen or not restorePair) then grab.clearPairs() end
    local changed=gameFull~=(value:sub(25,25)=="1")
    gameFull=value:sub(25,25)=="1"
    entryRule:set_enabled(not not animate and gameFull and gameBlend and mode~="2")
    if grab and (not gameFull or mode=="2") then
        for _,w in ipairs(hl.get_windows({mapped=true})) do
            if tagged(w,canvasTag) then
                mark(w,"-"..canvasTag)
                if w.floating then hl.dispatch(hl.dsp.window.float({window=w,action="off"})) end
            end
        end
    end
    if changed and grab then
        if gameFull then
            local w=hl.get_active_window()
            if w and not owner(w) then fillGame(w) end
        else
            for _,w in ipairs(hl.get_windows({mapped=true})) do
                if managed(w) then
                    hl.dispatch(hl.dsp.window.tag({window=w,tag="-"..gameFullTag}))
                    local record=parked[w.stable_id]
                    if record and record.mode==2 and record.client==0 then record.mode=1 end
                    if w.fullscreen==2 and w.fullscreen_client==0 then internalMode(w,1,0) end
                end
            end
        end
    end
    syncGameRules()
    assist=value:sub(11,11)~="0"
    handles=value:sub(13,13)~="0"
    showButtons=value:sub(15,15)~="0"
    compact=value:sub(17,17)~="0"
    followSelection=value:sub(19,19)~="0"
    if grab then grab.refresh() end
    if grips then grips.refresh() end
    if shortcuts then shortcuts.set(mode~="2" and value:sub(21,21)~="0") end
    raise_selected(hl.get_active_window())
end
aetheris_windows(line)
-- The global dispatcher pairs the original press and release even if Tab
-- is still down. A release-only modifier bind can miss that order.
hl.bind("Alt_L", hl.dsp.global("caelestia:windowPickerReleaseAlt"),
    {non_consuming=true, ignore_mods=true, description="Aetheris · Mantener o soltar Alt"})
hl.bind("ALT + F4", hl.dsp.window.close(), {description="Aetheris · Cerrar ventana"})

-- Only the visible tile under the pointer is detached. A floating client
-- above it is already movable, even when focus follows clicks.
local function pointer_window()
    local p, monitor = hl.get_cursor_pos(), hl.get_monitor_at_cursor()
    if not p or not monitor then return end
    local tile, overlay
    for _, w in ipairs(hl.get_windows({mapped=true})) do
        if w.visible and not w.hidden and (not w.workspace or w.workspace.visible~=false) and p.x >= w.at.x and p.x < w.at.x + w.size.x
            and p.y >= w.at.y and p.y < w.at.y + w.size.y then
            if (w.fullscreen or 0) >= 2 then return end
            if w.fullscreen == 1 then return w end
            if w.floating then
                if not overlay or w.active or (w.focus_history_id or 99999) < (overlay.focus_history_id or 99999) then overlay = w end
            elseif not tile or w.active then
                tile = w
            end
        end
    end
    return overlay or tile
end

-- A modal can ask for focus again when the pointer crosses its disabled
-- parent. Reject that request without changing the app's initial focus,
-- pointer constraints, keyboard switching or the rest of the desktop.
hl.window_rule({name="aetheris-modal",match={modal=true,fullscreen=false,
    class="negative:^(steam_app_.*|gamescope)$"},focus_on_activate=false})
hl.window_rule({name="aetheris-transient",match={tag="aetheris-dialog",fullscreen=false},
    focus_on_activate=false})

-- Dynamic rules prevent a recognized utility from stealing activation from
-- another workspace without changing initial focus, Alt+Tab or game input.
-- A +aetheris main window announces its full title before the first
-- layout. Only float it here; moving, tagging and maximizing still require
-- the executable and stable client identity check in dialogos.py.
hl.window_rule({name="aetheris-mo2-start",
    match={class="^steam_app_(489830|22380)$",xwayland=true,
        title="^.*Mod Organizer 2: Revamped v[0-9]+[.][0-9]+[.][0-9]+[a-zA-Z0-9.-]*[+]aetheris( [(].*[)])?$"},
    float=true})
hl.window_rule({name="aetheris-mo2-activation",match={tag="aetheris-mo2",fullscreen=false},
    focus_on_activate=false})

local function patchedTitle(w)
    return w and (w.class=="steam_app_489830" or w.class=="steam_app_22380")
        and (w.title or ""):find("Mod Organizer 2: Revamped v[%w%.%-]+%+aetheris%f[%W]")
end
local function xclient(w)
    return w and w.xwayland and w.mapped and w.pid and w.pid>0 and ((w.fullscreen or 0)<2 or patchedTitle(w))
        and w.content_type~="game" and w.class~="gamescope" and not adjustment.ignored(w,true)
end
local function mainTitle(w)
    return (w.class=="steam_proton" or (w.class or ""):match("^steam_app_%d+$"))
        and (w.title or ""):find("Mod Organizer 2: Revamped v%d+%.%d+%.%d+")
end
local function child(w)
    return xclient(w) and w.floating and (w.fullscreen or 0)==0
end
function aetheris_dialog(address,stable,pid)
    local w=hl.get_window("address:"..address)
    if child(w) and w.stable_id==stable and w.pid==pid and not w.class:match("^steam_app_") then
        hl.dispatch(hl.dsp.window.tag({window=w,tag="+aetheris-dialog"}))
    end
end
-- Only applies after the Wine helper has verified ModOrganizer.exe.
-- A reload adopts the existing windows without moving them. New windows
-- use the stored geometry of the matching organizer instance.
local mo2=dofile(os.getenv("AETHERIS_SESSION").."/lib/mantenimiento/organizador.lua").setup(
    adjustment,detach,function()return mode end,mainTitle)
local existing={}
hl.on("window.close",function(w)
    if w and w.stable_id then existing[w.stable_id]=nil end
end)
function aetheris_mo2(address,stable,pid,dialog)
    local w=hl.get_window("address:"..address)
    if not xclient(w) or w.stable_id~=stable or w.pid~=pid then return end
    if dialog then
        if mainTitle(w) or w.fullscreen~=0 then return end
        mo2.place(w,true,existing[stable]==address)
        hl.dispatch(hl.dsp.window.tag({window=w,tag="+aetheris-dialog"}))
        hl.dispatch(hl.dsp.window.tag({window=w,tag="+aetheris-mo2-dialog"}))
    elseif mainTitle(w) then
        mo2.place(w,false,existing[stable]==address)
        hl.dispatch(hl.dsp.window.tag({window=w,tag="+aetheris-mo2"}))
    end
    if grips then grips.refresh() end
end

local pending,dialogTimer={},nil
local function check_child(w)
    if not xclient(w) or not w.address:match("^0x%x+$") or not w.stable_id:match("^%x+$") then return end
    local steam=w.class:match("^steam_app_%d+$") or w.class=="steam_proton"
    if not mainTitle(w) and not child(w) and not steam then return end
    for _,tag in ipairs(w.tags or {}) do
        if tag=="aetheris-dialog" or tag=="aetheris-mo2" then return end
    end
    if not mainTitle(w) then
        local found=false
        for _,parent in ipairs(hl.get_windows({mapped=true})) do
            if parent.pid==w.pid and parent.stable_id~=w.stable_id and parent.xwayland
                and (not steam or mainTitle(parent) or parent.title=="ModOrganizer") then
                found=true
                break
            end
        end
        if not found then return end
    end
    hl.exec_cmd(string.format('/usr/bin/python -I "$AETHERIS_SESSION/lib/mantenimiento/dialogos.py" %s %s %d',
        w.address,w.stable_id,w.pid))
end
local function flushChildren()
    dialogTimer:set_enabled(false)
    local batch=pending
    pending={}
    for address,id in pairs(batch) do
        local w=hl.get_window("address:"..address)
        if w and w.stable_id==id then check_child(w) end
    end
end
local function queueChild(w)
    if not xclient(w) then return end
    pending[w.address]=w.stable_id
    if not dialogTimer then
        dialogTimer=hl.timer(flushChildren,{type="repeat",timeout=125})
    else
        dialogTimer:set_enabled(true)
    end
end
-- Wait for X11 to publish its title and parent, once per opening burst.
hl.on("window.open",function(w)
    -- Avoid the X11 property delay for the principal window. Retain the
    -- coalesced check in case Wine has not published the client yet.
    if patchedTitle(w) and mainTitle(w) then check_child(w) end
    queueChild(w)
end)
hl.on("window.title",function(w)
    if w and (mainTitle(w) or w.title=="Game settings restored") then queueChild(w) end
end)
hl.on("config.reloaded",function()
    syncGameRules()
    for _,w in ipairs(hl.get_windows({mapped=true})) do
        adoptPark(w)
        if tagged(w,rampTag) then mark(w,"-"..rampTag) end
        if tagged(w,entryTag) then mark(w,"-"..entryTag) end
        if tagged(w,fadeTag) then mark(w,"-"..fadeTag) end
        if not w.active and not w.floating and w.visible and not w.hidden then keepGameSize(w) end
        if xclient(w) and w.stable_id then
            existing[w.stable_id]=w.address
            if mainTitle(w) and adjustment.organizer(w) then mo2.place(w,false,true) end
        end
        queueChild(w)
    end
end)

-- Only publish zone changes, never window titles or a stream of cursor events.
local function publish(kind,value)
    local dir=os.getenv("XDG_RUNTIME_DIR")
    local session=os.getenv("HYPRLAND_INSTANCE_SIGNATURE")
    if not dir or not session or not session:match("^[%w_-]+$") then return end
    local path=dir.."/aetheris-"..kind.."-"..session
    local file=io.open(path,"w")
    if file then file:write(value.."\n"); file:close() end
end
local controlModule=dofile(os.getenv("AETHERIS_SESSION").."/lib/mantenimiento/controles.lua")
local function standard(w)
    if not w then return true end
    return adjustment.eligible(w) and w.workspace and not w.workspace.special
        and w.class~="org.quickshell" and w.class~="org.freedesktop.impl.portal.desktop.gtk"
        and not w.class:match("^polkit%-") and not w.class:match("^pinentry")
end
local function handleAllowed(w)
    return mode~="2" and handles and standard(w)
end
local function buttonAllowed(w)
    if not showButtons or not standard(w) then return false end
    for _,tag in ipairs(w and w.tags or {}) do
        if tag=="aetheris-mo2-dialog" then return false end
    end
    return true
end
hl.on("window.close",function(w)
    if w and w.active and standard(w) then keepDesktopFocus(w) end
end)
buttons=controlModule.setup(buttonAllowed,
    function(value) publish("controles",value) end,function()return compact end,adjustment.organizer,standard,adjustment.logicalSize,keepDesktopFocus)
-- A task click may arrive after a focus change or after address reuse.
function aetheris_task_minimize(address,pid,stable)
    local w=hl.get_active_window()
    if not w or w.address~=address or w.pid~=pid or w.stable_id~=stable or not standard(w) then return false end
    return buttons.minimize(w)
end
function aetheris_control(id,pid,action)
    return buttons.action(id,pid,action)
end
hl.on("hyprland.start",function()
    hl.exec_cmd('/usr/bin/python -I "$AETHERIS_SESSION/lib/mantenimiento/minimizar-nativo"')
end)
-- Explicit requests only. The optional native bridge forwards minimize=true;
-- foreign-toplevel may also explicitly request restoration of an exact client.
hl.on("window.minimize",function(w,value)
    if value==true then
        buttons.minimize(w)
    elseif value==false and buttons.origin(w) and w.mapped and not w.hidden then
        aetheris_front(w.address,w.pid)
    end
end)
hl.bind("ALT + F9",function() buttons.minimize(hl.get_active_window()) end,
    {description="Aetheris · Minimizar ventana"})
grips=dofile(os.getenv("AETHERIS_SESSION").."/lib/mantenimiento/agarre.lua").setup(handleAllowed,
    function(value) publish("agarres",value) end,
    function(value) publish("barras",value) end,buttons,buttonAllowed,adjustment.organizer,adjustment.logicalSize)
-- Wine may set the final title after mapping the window.
hl.on("window.title",function(w)
    if w and (w.class=="steam_proton" or w.class:match("^steam_app_%d+$")) then grips.refresh() end
end)
function aetheris_barras(value)
    grips.received(value)
end
hl.bind("mouse:273",function() grips.refresh() end,
    {release=true,non_consuming=true,ignore_mods=true,description="Aetheris · Actualizar agarres al redimensionar"})
grab=adjustment.setup(function()return mode,snap,assist,pairOnOpen,restorePair end, grips.pointer, detach,
    function(value) publish("encaje",value) end,
    function(value) publish("pareja",value) end,
    function(api)
        local divider=dofile(os.getenv("AETHERIS_SESSION").."/lib/mantenimiento/divisor.lua")
        return divider.setup(api,function(value) publish("divisor",value) end)
    end,
    dofile(os.getenv("AETHERIS_SESSION").."/lib/mantenimiento/distribuciones.lua").setup(
        function(value) publish("distribuciones",value) end),grips,buttons,mo2.cancel,
    function(w,normal)
        if not pairOnOpen or owner(w) or not w.active then return end
        -- Reuse the same restore box as Alt+Tab. Do not send an intermediate
        -- resize to a client on its way from half-screen to maximized.
        internalMode(w,1,1)
        if desktopFrame(w) then
            local record=snapshot(w,1)
            record.normal=normal
            normalFrames[w.stable_id]=record
        end
    end,gameBelow)
local layoutData=dofile(os.getenv("AETHERIS_SESSION").."/lib/mantenimiento/distribuciones.lua")
shortcuts=dofile(os.getenv("AETHERIS_SESSION").."/lib/mantenimiento/atajos.lua").setup(
    grab,buttons,standard,{area=adjustment.area,shapes=layoutData.shapes},
    function(value) publish("teclado",value) end)
shortcuts.set(mode~="2" and line:sub(21,21)~="0")
function aetheris_reflow_pairs()
    if pairOnOpen then grab.reflowPairs() end
end
function aetheris_layout(token,index)
    return shortcuts.choose(token,index)
end
function aetheris_pair(token, address, pid, position)
    return grab.choose(token,address,pid,position)
end

local function free_drag()
    -- The native dispatcher requests a second invocation on button release.
    local releasing = false
    return function()
        if releasing then
            releasing = false
            local result=hl.dispatch(hl.dsp.window.drag())
            grab.finish()
            return result
        end
        mo2.cancel()
        if mode == "2" then
            releasing = true
            return hl.dispatch(hl.dsp.window.drag())
        end
        local w = pointer_window()
        if not w or (w.class:match("^steam_app_") and not adjustment.organizer(w)) or w.class == "gamescope" then return end
        if not w.floating and w.class == "org.quickshell" then return end
        grab.start(w,true)
        if not w.floating and w.fullscreen~=1 then
            if not detach(w, w.at.x, w.at.y, w.size.x, w.size.y) then grab.cancel();return end
        end
        local result = adjustment.beginMove(w)
        releasing = true
        return result
    end
end

hl.unbind("SUPER + mouse:272")
hl.bind("SUPER + mouse:272", free_drag(), {mouse=true, description="Aetheris · Mover libremente"})
hl.bind("SUPER + SHIFT + mouse:272", hl.dsp.window.drag(), {mouse=true, description="Aetheris · Reordenar mosaico"})

-- Hyprland uses cursor.default_monitor at login. XWayland forgets its
-- primary output after a disconnect. Reapply the saved preference once
-- RandR has received the new list, without moving the pointer or focus.
local primaryTimer
local function syncPrimary()
    local name=hl.get_config("cursor.default_monitor")
    if type(name)~="string" or not name:match("^[%w_.-]+$") then return end
    if primaryTimer then
        primaryTimer:set_enabled(false)
        primaryTimer:set_enabled(true)
        return
    end
    primaryTimer=hl.timer(function()
        primaryTimer:set_enabled(false)
        hl.exec_cmd('/usr/bin/python -I "$AETHERIS_SESSION/lib/mantenimiento/display.py" sync >/dev/null')
    end,{timeout=800,type="repeat"})
end
for _,event in ipairs({"hyprland.start","monitor.added","monitor.removed","config.reloaded"}) do
    hl.on(event,syncPrimary)
end
