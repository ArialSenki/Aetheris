-- Session-local shortcuts. Only restore clients minimized by this batch.
-- Each client must still have its original identity and special workspace.
local function setup(grab,buttons,standard,layouts,publish)
    local enabled=false
    local batch={}
    local serial,pending=0,nil
    local ok,functions=pcall(require,"utils.functions")
    local function special(name)
        if ok and functions.toggle then return functions.toggle(name) end
        return function() hl.dispatch(hl.dsp.workspace.toggle_special(name)) end
    end
    local music,chat=special("music"),special("communication")
    local function resolve(v)
        local w=hl.get_window("address:"..v.addr)
        if w and w.mapped and w.stable_id==v.id and w.pid==v.pid then return w end
    end
    local function reference(w)
        return {id=w.stable_id,pid=w.pid,addr=w.address,ws=w.workspace.id,monitor=w.monitor.name}
    end
    local function active()
        if hl.get_active_special_workspace and hl.get_active_special_workspace() then return end
        return hl.get_active_window()
    end
    local function close()
        pending=nil
        publish("")
    end
    close()
    local function open()
        if pending then close(); return end
        local w=active()
        if not w or not grab.keyboardAllowed(w) or not w.monitor.name:match("^[%w_%.%-]+$") then return end
        grab.cancel()
        local a=layouts.area(w.monitor)
        local ids=a.w>=1530 and {1,2,3,4,5,6,7,8,9} or {1,2,3,4,5,9}
        local cells={}
        for _,id in ipairs(ids) do
            for index,c in ipairs(layouts.shapes[id]) do
                cells[#cells+1]=table.concat({id,index,c[1],c[2],c[3],c[4]},",")
            end
        end
        serial=serial+1
        pending=reference(w)
        pending.token=tostring(os.time()).."-"..serial
        pending.cells=cells
        publish(pending.token.." "..pending.monitor.." "..table.concat(cells," "))
    end
    local function choose(token,n)
        local item=pending
        if not item or item.token~=token then return false end
        close()
        if not enabled or type(n)~="number" or not item.cells[n] then return false end
        local w=resolve(item)
        if not w or (hl.get_active_window() and not w.active) or not grab.keyboardAllowed(w) or w.workspace.id~=item.ws or w.monitor.name~=item.monitor then return false end
        local id,index=item.cells[n]:match("^(%d+),(%d+),")
        return grab.keyboardLayout(w,tonumber(id),tonumber(index))
    end
    local function direction(dir,transfer)
        return function()
            if pending then close() end
            local w=active()
            if not w or not grab.keyboardAllowed(w) then return end
            if transfer then return grab.transfer(w,dir) end
            local free=w.fullscreen==0
            if not grab.keyboard(w,dir) and free and dir=="down" and w.active then buttons.minimize(w) end
        end
    end
    local function minimizeAll()
        if pending then close() end
        local current=hl.get_active_window()
        if (hl.get_active_special_workspace and hl.get_active_special_workspace()) or
            (current and ((current.fullscreen or 0)>=2 or current.content_type=="game")) then return end
        grab.cancel()
        local list,allowed={},{}
        for _,w in ipairs(hl.get_windows({mapped=true})) do
            if w.workspace and not w.workspace.special and w.workspace.visible and w.monitor then
                if (w.fullscreen or 0)>=2 or w.content_type=="game" then allowed[w.monitor.name]=false end
                local row=reference(w)
                row.rank=w==current and -1 or (w.focus_history_id or 100000)
                list[#list+1]=row
            end
        end
        table.sort(list,function(a,b)return a.rank<b.rank end)
        for _,row in ipairs(list) do
            local w=resolve(row)
            if w and allowed[row.monitor]~=false and standard(w) and not w.workspace.special and w.workspace.visible
                and buttons.minimize(w) then table.insert(batch,row) end
        end
    end
    local function restoreAll()
        local left,restored={},false
        local current=hl.get_active_window()
        if (hl.get_active_special_workspace and hl.get_active_special_workspace()) or
            (current and ((current.fullscreen or 0)>=2 or current.content_type=="game")) then return false end
        local targets={}
        for _,m in ipairs(hl.get_monitors()) do
            local ws=m.active_workspace
            if ws then targets[ws.id]=m.name end
        end
        local front
        for i=#batch,1,-1 do
            local row=batch[i]
            local w=resolve(row)
            if w and tonumber((buttons.origin(w)))==row.ws then
                if targets[row.ws]==row.monitor and buttons.restore(w) then
                    if w.floating then hl.dispatch(hl.dsp.window.alter_zorder({mode="top",window=w})) end
                    front=w
                    restored=true
                else
                    table.insert(left,1,row)
                end
            end
        end
        batch=left
        if front then hl.dispatch(hl.dsp.focus({window=front})) end
        return restored
    end
    local function desktop()
        if #batch==0 or not restoreAll() then minimizeAll() end
    end
    hl.on("window.close",function(w)
        if pending and pending.id==w.stable_id then close() end
        for i=#batch,1,-1 do if batch[i].id==w.stable_id then table.remove(batch,i) end end
    end)
    local function bind(key,fn,label)
        hl.bind(key,fn,{description="Aetheris · "..label})
    end
    local function mute()
        hl.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
    end
    local function set(on)
        if enabled==on then return end
        close()
        enabled=on
        for _,dir in ipairs({"left","right","up","down"}) do
            local key="SUPER + "..dir
            hl.unbind(key)
            if on then bind(key,direction(dir),({left="Mitad izquierda",right="Mitad derecha",up="Arriba o maximizar",down="Abajo, restaurar o minimizar"})[dir])
            else hl.bind(key,function() hl.dispatch(hl.dsp.focus({direction=dir})) end) end
            if dir=="left" or dir=="right" then
                key="SUPER + SHIFT + "..dir
                hl.unbind(key)
                if on then bind(key,direction(dir,true),"Pasar a la pantalla "..(dir=="left" and "izquierda" or "derecha"))
                else hl.bind(key,function() hl.dispatch(hl.dsp.window.move({direction=dir})) end) end
            end
        end
        for _,key in ipairs({"SUPER + Z","SUPER + D","SUPER + M","SUPER + SHIFT + M"}) do hl.unbind(key) end
        if on then
            bind("SUPER + Z",open,"Distribuciones")
            bind("SUPER + D",desktop,"Mostrar u ocultar el escritorio")
            bind("SUPER + M",minimizeAll,"Minimizar todas")
            bind("SUPER + SHIFT + M",restoreAll,"Recuperar el grupo minimizado")
            bind("SUPER + ALT + M",music,"Espacio de música")
            bind("SUPER + ALT + D",chat,"Espacio de comunicación")
            bind("SUPER + CTRL + M",mute,"Silenciar o activar el audio")
        else
            for _,key in ipairs({"SUPER + ALT + M","SUPER + ALT + D","SUPER + CTRL + M"}) do hl.unbind(key) end
            hl.bind("SUPER + Z",hl.dsp.window.drag(),{mouse=true})
            hl.bind("SUPER + M",music)
            hl.bind("SUPER + D",chat)
            hl.bind("SUPER + SHIFT + M",mute,{locked=true})
        end
    end
    return {set=set,choose=choose}
end
return {setup=setup}
