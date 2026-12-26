-- Each template describes a partition on a 6 x 2 grid. Preview, hit test
-- and final placement share this data, even at a fractional monitor scale.
local shapes={
    {{0,0,3,2},{3,0,6,2}},
    {{0,0,6,1},{0,1,6,2}},
    {{0,0,3,1},{3,0,6,1},{0,1,3,2},{3,1,6,2}},
    {{0,0,3,2},{3,0,6,1},{3,1,6,2}},
    {{0,0,3,1},{0,1,3,2},{3,0,6,2}},
    {{0,0,2,2},{2,0,4,2},{4,0,6,2}},
    {{0,0,4,2},{4,0,6,2}},
    {{0,0,2,2},{2,0,6,2}},
    {{0,0,6,2}}
}
local function split(a,n)
    if n==3 then return a.midX end
    return a.x+math.floor(a.w*n/6)
end
local function cell(a,c)
    local x=c[1]==0 and a.x or split(a,c[1])+a.left
    local y=c[2]==0 and a.y or a.midY+a.top
    local right=c[3]==6 and a.x+a.w or split(a,c[3])-a.right
    local bottom=c[4]==2 and a.y+a.h or a.midY-a.bottom
    return x,y,right-x,bottom-y
end
local function partition(a,id,index)
    if not shapes[id] or not shapes[id][index] then return end
    local target,remaining=nil,{}
    for i,c in ipairs(shapes[id]) do
        local x,y,w,h=cell(a,c)
        local r={x=x,y=y,w=w,h=h}
        if r.w<1 or r.h<1 then return end
        if i==index then target=r else table.insert(remaining,r) end
    end
    return target,id==9 and "max" or "tile",remaining
end
-- Only used on explicit key presses. Also recognizes a slot left by the
-- previous compositor configuration, without retaining any client handles.
local function identify(a,r)
    -- 4 and 5 consist entirely of the halves and quarters in 1 and 3.
    for _,id in ipairs({1,2,3,6,7,8}) do
        for index,c in ipairs(shapes[id]) do
            local x,y,w,h=cell(a,c)
            if math.abs(x-r.x)<=2 and math.abs(y-r.y)<=2
                and math.abs(w-r.w)<=2 and math.abs(h-r.h)<=2 then return id,index end
        end
    end
end
local function clamp(v,lo,hi)return math.min(hi,math.max(lo,v))end

local function build(m,a,p)
    local list={1,2,3,4,5}
    if a.w>=1530 then list={1,2,3,4,5,6,7,8} end
    table.insert(list,9)
    local tw=math.min(68,math.floor((a.w-44)/#list)-10)
    if tw<42 then return end
    local th=math.floor(tw*.66)
    local width,height=(tw+10)*#list+18,th+46
    local x=clamp(p.x-width/2,a.x+8,a.x+a.w-width-8)
    local y=clamp(p.y-height/2,a.y+8,a.y+a.h-height-8)
    -- Always open inward. A stationary cursor keeps its original edge action.
    if p.y<a.y+145 then y=p.y+36
    elseif p.y>a.y+a.h-145 then y=p.y-height-36
    elseif p.x<a.midX then x=p.x+36
    else x=p.x-width-36 end
    x=math.floor(clamp(x,a.x+8,a.x+a.w-width-8))
    y=math.floor(clamp(y,a.y+8,a.y+a.h-height-8))
    local tray={name=m.name,x=x,y=y,w=width,h=height,px=p.x,py=p.y,cells={}}
    local blocks={}
    for col,id in ipairs(list)do
        for index,c in ipairs(shapes[id]) do
            local l=14+(col-1)*(tw+10)+math.floor(c[1]*tw/6)
            local t=34+math.floor(c[2]*th/2)
            local r=14+(col-1)*(tw+10)+math.floor(c[3]*tw/6)
            local b=34+math.floor(c[4]*th/2)
            table.insert(tray.cells,{id=id,index=index,l=l,t=t,r=r,b=b})
            table.insert(blocks,string.format("%d,%d,%d,%d",l+1,t+1,r-l-2,b-t-2))
        end
    end
    tray.geometry=string.format("%s %d %d %d %d ",m.name,x-m.x,y-m.y,width,height)
    tray.blocks=table.concat(blocks," ")
    return tray
end
local function setup(publish)
    local last
    local function post(value)
        if value~=last then publish(value);last=value end
    end
    local function hide()post("")end
    hide()
    local function select(s,m,p,a,raw,kind,id,index)
        local menu=s.menu
        if menu and (menu.name~=m.name or p.x<math.min(menu.x,menu.px)-28 or
                p.x>math.max(menu.x+menu.w,menu.px)+28 or p.y<math.min(menu.y,menu.py)-28 or
                p.y>math.max(menu.y+menu.h,menu.py)+28) then
            menu=nil;s.menu=nil;s.wait=0;hide()
        end
        if not menu then
            if raw then
                if s.hover~=m.name or not s.hx or math.abs(s.hx-p.x)>24 or math.abs(s.hy-p.y)>24 then
                    s.hover=m.name;s.hx=p.x;s.hy=p.y;s.wait=0
                end
                s.wait=s.wait+1
                if s.wait==12 and m.name:match("^[%w_%.%-]+$") then
                    menu=build(m,a,p)
                    s.menu=menu
                    if menu then menu.id=id;menu.index=index end
                end
            else
                s.hover=nil;s.wait=0
            end
        end
        if menu then
            local x,y,active=p.x-menu.x,p.y-menu.y,0
            for i,c in ipairs(menu.cells) do
                if x>=c.l and x<c.r and y>=c.t and y<c.b then
                    id,index,active=c.id,c.index,i
                    break
                end
            end
            if active==0 and (not id or (x>=0 and x<=menu.w and y>=0 and y<=menu.h)) then
                id,index=menu.id,menu.index
            end
            if menu.active~=active then
                menu.active=active
                post(menu.geometry..active.." "..menu.blocks)
            end
        end
        -- The partition only depends on the work area, preset and cell.
        -- Its remaining slots are consumed once, on release.
        if id then
            if s.partsArea~=a or s.partsId~=id or s.partsIndex~=index then
                s.partsArea,s.partsId,s.partsIndex=a,id,index
                s.dest,s.action,s.slots=partition(a,id,index)
            end
            return s.dest,s.action,s.slots
        end
        return raw,kind
    end
    return {select=select,hide=hide,partition=partition,identify=identify}
end
return {setup=setup,partition=partition,shapes=shapes}
