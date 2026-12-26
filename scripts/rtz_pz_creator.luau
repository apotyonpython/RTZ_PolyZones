-- RTZ_PZCreationTool v0.1.2: in-game editor for RTZ_PolyZones.
local G=require("rtz_pz_geometry")
if not (vise.native and vise.input and vise.ui and vise.events and vise.exports and vise.joaat) then
    vise.log("RTZ PZ Creator: VISE Luau native, HUD, events and exports are required");return
end
local ui=vise.ui
local function runtime(name,...)
    local n="rtz_polyzones."..name
    if not vise.exports.has(n) then return nil,"RTZ PolyZones runtime not loaded" end
    local results=table.pack(pcall(vise.exports.call,n,...))
    if not results[1] then return nil,"Runtime error: "..tostring(results[2]) end
    return table.unpack(results,2,results.n)
end
local warned={}
local function native(name,sig,...)
    local r=table.pack(pcall(vise.native.call,name,sig,...))
    if not r[1] then
        if not warned[name] then vise.log("RTZ PZ: "..name.." failed: "..tostring(r[2]));warned[name]=true end
        return nil
    end
    return table.unpack(r,2,r.n)
end
local function vector(x,y,z)
    if G.finite(x) and G.finite(y) and G.finite(z) then return {x=x,y=y,z=z} end
end
local function player()
    local p=native("PLAYER::PLAYER_PED_ID","->h")
    if type(p)~="string" or not vise.native.handle_valid(p) or
        native("ENTITY::DOES_ENTITY_EXIST","h->b",p)~=true or native("ENTITY::IS_ENTITY_DEAD","h->b",p)~=false then return end
    return p,vector(native("ENTITY::GET_ENTITY_COORDS","h,b->v3",p,true))
end
local function camera()
    local p=vector(native("CAMERA::GET_FINAL_RENDERED_CAM_COORD","->v3"))
    local pitch,_,yaw=native("CAMERA::GET_FINAL_RENDERED_CAM_ROT","i32->v3",2)
    if not p or not G.finite(pitch) or not G.finite(yaw) then
        p=vector(native("CAMERA::GET_GAMEPLAY_CAM_COORD","->v3"))
        pitch,_,yaw=native("CAMERA::GET_GAMEPLAY_CAM_ROT","i32->v3",2)
    end
    if not p or not G.finite(pitch) or not G.finite(yaw) then return nil end
    p.dx=-math.sin(yaw)*math.cos(pitch);p.dy=math.cos(yaw)*math.cos(pitch);p.dz=math.sin(pitch)
    p.rx=math.cos(yaw);p.ry=math.sin(yaw)
    return p
end
local hitBuf,coordBuf,normalBuf,entityBuf=buffer.create(4),buffer.create(16),buffer.create(16),buffer.create(16)
local bx,by=buffer.create(8),buffer.create(8)
local function screen(x,y,z)
    if native("GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD","v3,buf,buf->b",x,y,z,bx,by)~=true then return end
    local u,v=buffer.readf32(bx,0),buffer.readf32(by,0)
    if G.finite(u) and G.finite(v) and u>=0 and u<=1 and v>=0 and v<=1 then return {x=u,y=v} end
end

-- Invert the game's own projection on a plane perpendicular to camera forward.
-- This measures both axes, including aspect, camera roll and zoom, in the current frame.
local function cursorRay(c)
    local a=camera()
    if not a then return end
    local x,y,z=a.x+12*a.dx,a.y+12*a.dy,a.z+12*a.dz
    local ux,uy,uz=a.ry*a.dz,-a.rx*a.dz,a.rx*a.dy-a.ry*a.dx
    local o=screen(x,y,z)
    local r=screen(x+a.rx,y+a.ry,z)
    local u=screen(x+ux,y+uy,z+uz)
    if not o or not r or not u then return end
    local rx,ry=r.x-o.x,r.y-o.y
    local tx,ty=u.x-o.x,u.y-o.y
    local det=rx*ty-ry*tx
    if math.abs(det)<1e-9 then return end
    local dx,dy=c.x-o.x,c.y-o.y
    local right,up=(dx*ty-dy*tx)/det,(rx*dy-ry*dx)/det
    local vx,vy,vz=12*a.dx+right*a.rx+up*ux,12*a.dy+right*a.ry+up*uy,12*a.dz+up*uz
    local len=math.sqrt(vx*vx+vy*vy+vz*vz)
    if not G.finite(len) or len<1 then return end
    -- Do not guess at the center when the rendered projection is unavailable.
    local q=screen(a.x+vx,a.y+vy,a.z+vz)
    if not q or math.abs(q.x-c.x)*c.w>3 or math.abs(q.y-c.y)*c.h>3 then return end
    a.dx=vx/len;a.dy=vy/len;a.dz=vz/len
    return a
end
local clock,hover,nextRay=0,nil,0
local aim,aimAt=nil,0
local clicks={}
local draft,show=nil,false
local incoming,cursor,armed,lastSample,renew=nil,nil,false,0,0
local pointerStatus="Starting cursor..."
local hudW,hudH=0,0

-- The bridge samples LMB and the cursor in the same client coordinate space.
-- Consume each sample only once, on a script tick. No game natives in event callbacks.
vise.events.on("rtz.pz.pointer",function(data)
    if not draft then return end
    incoming=false
    if type(data)=="table" and G.finite(data.x) and G.finite(data.y)
        and G.finite(data.w) and G.finite(data.h) and data.w>=400 and data.h>=300
        and data.x>=0 and data.x<data.w and data.y>=0 and data.y<data.h
        and type(data.down)=="boolean" then
        incoming={x=data.x/data.w,y=data.y/data.h,w=data.w,h=data.h,down=data.down}
    end
end)
local function readPointer()
    if clock>=renew then vise.events.emit("rtz.pz.capture",true);renew=clock+.12 end
    local c=incoming;incoming=nil
    if c==nil then
        if clock-lastSample>.18 then cursor=nil;armed=false;pointerStatus="Waiting for rtz-pz-cursor.asi" end
        return false
    end
    lastSample=clock
    if not c then
        cursor=nil;armed=false;pointerStatus="Focus the game and close menus"
        return false
    end
    local clicked=armed and c.down
    armed=not c.down
    cursor=c
    local w,h=hudW>0 and hudW or c.w,hudH>0 and hudH or c.h
    local x,y=c.x*w,c.y*h
    c.panel=x>=w-324 and x<=w-10 and y>=18 and y<=244
    if c.panel then pointerStatus="Move the cursor off this panel"
    else pointerStatus="Point at a surface within 75 m" end
    return clicked and not c.panel
end
local saved,lastRevision={},nil
local lastRefresh=0
local note,noteUntil="",0
local pending={}
local frame={lines={},labels={}}
local function notify(s)
    note=tostring(s);noteUntil=clock+4.5;vise.log("RTZ PZ: "..note)
end
local function refresh(force)
    if not force and clock<lastRefresh then return end
    lastRefresh=clock+.25
    local r=runtime("revision")
    if r==nil then saved={};lastRevision=nil;return end
    if force or r~=lastRevision then
        local list=runtime("list")
        if type(list)=="table" then saved=list;lastRevision=r end
    end
end
local function resetRay()
    hover=nil;aim=nil;clicks={};nextRay=0
    incoming=nil;cursor=nil;armed=false;lastSample=clock;renew=0;pointerStatus="Starting cursor..."
end
local function endDraft()
    draft=nil;resetRay();runtime("editor_lease",false);vise.events.emit("rtz.pz.capture",false)
end
local function uniqueName()
    local used={}
    for _,z in ipairs(saved) do used[z.name]=true end
    for i=1,999 do local n=string.format("zone_%03d",i);if not used[n] then return n end end
end
local function begin(name,edit)
    if draft then notify("Finish or cancel the current draft first");return end
    refresh(true)
    if runtime("revision")==nil then notify("Install RTZ PolyZones runtime");return end
    if edit then
        local z=runtime("get",name)
        if type(z)~="table" then notify("Zone not found: "..name);return end
        draft=z;draft.edit=true;draft.manualMin=true;draft.manualMax=true
    else
        if #saved>=G.MAX_ZONES then notify("Zone limit reached");return end
        name=name~="" and name or uniqueName()
        if not G.name(name) then notify("Use letters, numbers, underscores, dots or hyphens");return end
        if runtime("get",name) then notify("Zone exists; use /pzedit "..name);return end
        draft={name=name,points={},minZ=0,maxZ=2,range=G.DEFAULT_RANGE,edit=false}
    end
    resetRay();runtime("editor_lease",true);notify("Editing "..draft.name)
end
local function command(line)
    if type(line)~="string" or #line>128 then return end
    local cmd,arg=line:match("^%s*(/%w+)%s*(.-)%s*$")
    if not cmd then return end
    cmd=cmd:lower()
    if cmd=="/pzcreate" then begin(arg,false)
    elseif cmd=="/pzedit" then
        if not G.name(arg) then notify("Usage: /pzedit <name>");return end
        begin(arg,true)
    elseif cmd=="/pzdelete" then
        if draft then notify("Finish or cancel the draft before deleting");return end
        if arg~="" and not G.name(arg) then notify("Usage: /pzdelete [name]");return end
        local ok,msg=runtime("delete",arg)
        if ok then refresh(true);notify("Deleted "..msg.." | target unregistered") else notify(msg or "Delete failed") end
    elseif cmd=="/pzshow" and arg=="" then show=true;refresh(true);notify("Zone boundaries visible")
    elseif cmd=="/pzhide" and arg=="" then show=false;notify("Zone boundaries hidden; targets still active")
    elseif cmd=="/pzlist" and arg=="" then
        refresh(true)
        local names={}
        for _,z in ipairs(saved) do names[#names+1]=z.name end
        notify(#names==0 and "No zones saved" or table.concat(names,", "))
        vise.log("RTZ PZ zones: "..table.concat(names,", "))
    elseif cmd=="/pzexport" and arg=="" then
        local ok,msg=runtime("export")
        if ok then refresh(true);notify("Export queued: Desktop Export companion must be running")
        else notify(msg or "Export failed") end
    else notify("Unknown command or arguments") end
end
vise.events.on("rtz.polyzones.command",function(payload)
    -- Event callbacks queue requests; all input/native work stays on tick.
    if type(payload)=="string" and #payload<=128 and #pending<8 then pending[#pending+1]=payload end
end)
-- Clicks get an independent ray from their exact screen position. A delayed
-- hover result cannot become a corner, even if two clicks arrive close together.
local function probe(p,v)
    local id=native("SHAPETEST::START_SHAPE_TEST_LOS_PROBE","v3,v3,i32,h,i32->i32",
        v.x,v.y,v.z,v.x+v.dx*75,v.y+v.dy*75,v.z+v.dz*75,-1,p,4)
    if type(id)=="number" and id~=0 then return {id=id,view=v,time=clock} end
end
local function poll(job)
    buffer.fill(hitBuf,0,0);buffer.fill(coordBuf,0,0);buffer.fill(normalBuf,0,0);buffer.fill(entityBuf,0,0)
    local status=native("SHAPETEST::GET_SHAPE_TEST_RESULT","i32,buf,buf,buf,buf,b->u32",
        job.id,hitBuf,coordBuf,normalBuf,entityBuf,false)
    if clock-job.time>.40 then return true end
    if status==1 then return false end
    if status~=2 or buffer.readi32(hitBuf,0)==0 then return true end
    local point=vector(buffer.readf32(coordBuf,0),buffer.readf32(coordBuf,4),buffer.readf32(coordBuf,8))
    local v=job.view
    if not point or G.distance(point,v)>75.1 then return true end
    local dx,dy,dz=point.x-v.x,point.y-v.y,point.z-v.z
    local dist=dx*v.dx+dy*v.dy+dz*v.dz
    if dist<.01 or (dx-dist*v.dx)^2+(dy-dist*v.dy)^2+(dz-dist*v.dz)^2>.01 then return true end
    return true,point
end
local function updateAim(p,view)
    if hover then
        local done,point=poll(hover)
        if done then aim=point;aimAt=clock;hover=nil end
    end
    if aim then
        local q=screen(aim.x,aim.y,aim.z)
        if not view or not q or clock-aimAt>.15 or math.abs(q.x-cursor.x)*cursor.w>5
           or math.abs(q.y-cursor.y)*cursor.h>5 then aim=nil end
    end
    if view and not hover and clock>=nextRay then
        hover=probe(p,view);nextRay=clock+.035
    end
end
local function autoBounds()
    if #draft.points==0 then return end
    local m=G.metrics(draft.points)
    if not draft.manualMin then draft.minZ=m.lowZ-.10 end
    if not draft.manualMax then draft.maxZ=m.highZ+2.0 end
end
local function addPoint(p)
    if not p then notify("No surface there. Click ground or a wall within 75 m.");return end
    if #draft.points>=G.MAX_POINTS then notify("Corner limit reached");return end
    for _,q in ipairs(draft.points) do
        if (q.x-p.x)^2+(q.y-p.y)^2<.01 then notify("Too close to an existing corner");return end
    end
    draft.points[#draft.points+1]={x=p.x,y=p.y,z=p.z}
    autoBounds();notify("Placed corner "..#draft.points)
end
local function adjust(amount,bottom)
    if #draft.points==0 then notify("Place a corner first");return end
    if bottom then
        draft.minZ=math.max(draft.maxZ-G.MAX_HEIGHT,math.min(draft.maxZ-.1,draft.minZ+amount));draft.manualMin=true
    else
        draft.maxZ=math.min(draft.minZ+G.MAX_HEIGHT,math.max(draft.minZ+.1,draft.maxZ+amount));draft.manualMax=true
    end
end
local function save()
    local z,why=G.validate(draft)
    if not z then notify(why);return end
    local ok,msg=runtime("save",z,draft.edit)
    if not ok then notify(msg or "Save failed");return end
    local name=draft.name;endDraft();refresh(true)
    notify("Saved "..name.." | active, "..(show and "visible" or "invisible"))
end
-- World-space outlines are projected on script ticks, never in HUD callbacks.
-- Segmented lines preserve partial visibility when an endpoint is off-screen.
local budget=0
local function project(p)
    if budget<=0 then return nil end
    budget=budget-1
    return screen(p.x,p.y,p.z)
end
local cyan={.12,.87,1,.80};local dim={.12,.74,.92,.64};local yellow={1,.82,.22,.95}
local ghost={.12,.81,.96,.34}
local function segment(a,b,color)
    local steps=math.max(1,math.min(12,math.ceil(G.distance(a,b)/3)))
    local prev=project(a)
    for i=1,steps do
        local t=i/steps
        local cur=project({x=a.x+(b.x-a.x)*t,y=a.y+(b.y-a.y)*t,z=a.z+(b.z-a.z)*t})
        if prev and cur then frame.lines[#frame.lines+1]={prev,cur,color} end
        prev=cur
    end
end
local function at(p,z) return {x=p.x,y=p.y,z=z} end
local function marker(p,txt,color)
    local pos=project(p)
    if pos then frame.labels[#frame.labels+1]={point=pos,text=txt,color=color} end
end
local function outline(z,color,isDraft)
    local n=#z.points
    if n==0 then return end
    for i,p in ipairs(z.points) do
        local q=z.points[i%n+1]
        if i<n or n>=3 then
            local edgeColor=isDraft and ghost or color
            segment(at(p,z.minZ),at(q,z.minZ),edgeColor)
            segment(at(p,z.maxZ),at(q,z.maxZ),edgeColor)
            if isDraft then segment(p,q,i<n and cyan or ghost) end
        end
        segment(at(p,z.minZ),at(p,z.maxZ),isDraft and ghost or color)
        if isDraft then
            local pos=project(p)
            if pos then
                frame.corners[#frame.corners+1]=pos
                frame.labels[#frame.labels+1]={point=pos,text=tostring(i),color=yellow}
            end
        end
    end
    local m=G.metrics(z.points)
    marker({x=m.centerX,y=m.centerY,z=z.maxZ+.14},z.name,color)
end
local function buildFrame(pp)
    frame={lines={},labels={},corners={}};budget=4096
    if draft then
        outline(draft,cyan,true)
        local n=#draft.points
        -- The guide follows the cursor immediately, even while a hit is pending.
        if cursor and not cursor.panel and n>0 and n<G.MAX_POINTS then
            local last=project(draft.points[n])
            if last then frame.lines[#frame.lines+1]={last,cursor,yellow} end
        end
    end
    if show and pp then
        local near={}
        for _,z in ipairs(saved) do
            if not draft or z.name~=draft.name then
                local m=G.metrics(z.points)
                local dx=math.max(m.minX-pp.x,0,pp.x-m.maxX)
                local dy=math.max(m.minY-pp.y,0,pp.y-m.maxY)
                near[#near+1]={z=z,d=dx*dx+dy*dy}
            end
        end
        table.sort(near,function(a,b) return a.d<b.d end)
        for _,v in ipairs(near) do if budget>0 then outline(v.z,dim,false) end end
    end
end
local function key(k) return vise.input.is_down(k) end
local function edge(k) return vise.input.just_pressed(k) end

-- Keep a drawing click from firing a weapon or swinging the camera. These
-- are per-frame game actions. Never change Windows cursor or runner settings.
local clickMasks={0x07CE1E61,0xB2F377E8}
local lookMasks={}
for _,name in ipairs({"INPUT_VEH_ATTACK","INPUT_VEH_ATTACK2","INPUT_VEH_ACCELERATE",
    "INPUT_MELEE_ATTACK_LIGHT","INPUT_MELEE_ATTACK_HEAVY"}) do
    clickMasks[#clickMasks+1]=vise.joaat(name)
end
for _,name in ipairs({"INPUT_LOOK_LR","INPUT_LOOK_UD","INPUT_VEH_LOOK_LR","INPUT_VEH_LOOK_UD",
    "INPUT_AIM_LOOK_LR","INPUT_AIM_LOOK_UD"}) do lookMasks[#lookMasks+1]=vise.joaat(name) end
local function mask(list)
    local ok=true
    for _,hash in ipairs(list) do
        local success=pcall(vise.native.call,"PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,hash,true)
        if not success then ok=false end
    end
    return ok
end
local releaseGuard=false
local function placeClicks()
    while #clicks>0 do
        local done,point=poll(clicks[1])
        if not done then break end
        table.remove(clicks,1)
        addPoint(point)
    end
end
vise.on_tick(function(dt)
    clock=clock+math.max(0,math.min(.25,tonumber(dt) or .016))
    local queued=pending;pending={}
    for _,line in ipairs(queued) do command(line) end
    refresh(false)
    local chord=key("CTRL") and key("SHIFT") and not key("ALT")
    if chord and edge("F6") then if draft then endDraft();notify("Draft cancelled") else begin("",false) end end
    if chord and edge("F7") then show=not show;notify(show and "Zone boundaries visible" or "Zone boundaries hidden; targets active") end
    if draft and edge("F9") then endDraft();notify("Draft cancelled; saved zones unchanged") end
    if releaseGuard and not key("LMB") then releaseGuard=false end
    if not vise.native.available() or not ui.available() then
        if draft then runtime("editor_lease",true);resetRay() end
        frame={lines={},labels={}};return
    end
    if releaseGuard and not draft then mask(clickMasks) end
    local p,pp
    if draft or show then p,pp=player() end
    if draft then
        runtime("editor_lease",true)
        local blocked=mask(clickMasks)
        mask(lookMasks)
        releaseGuard=key("LMB")
        local click=readPointer()
        if p and pp then
            local view=cursor and not cursor.panel and cursorRay(cursor)
            if not blocked then pointerStatus="Input block unavailable";view=nil end
            if not chord and edge("F7") then
                if #clicks>0 then table.remove(clicks);notify("Pending corner removed")
                elseif #draft.points>0 then table.remove(draft.points);autoBounds();notify("Removed last corner") end
                click=false
            end
            placeClicks()
            if click and not chord then
                if not blocked then notify("Cannot suppress attack. Click ignored.")
                elseif not view then notify("Camera unavailable. Move the cursor onto the scene.")
                elseif #draft.points+#clicks>=G.MAX_POINTS then notify("Corner limit reached")
                else
                    local job=probe(p,view)
                    if job then clicks[#clicks+1]=job else notify("Could not test that surface. Click again.") end
                end
            end
            updateAim(p,view)
            if not chord then
                if edge("PAGEUP") then adjust(.25,key("SHIFT")) end
                if edge("PAGEDOWN") then adjust(-.25,key("SHIFT")) end
                if edge("F8") then
                    if #clicks>0 then notify("Checking the last corner. Press F8 again when placed.")
                    else save() end
                end
            end
        else
            resetRay();pointerStatus="Waiting for player"
        end
    end
    buildFrame(pp)
end)
local function text(x,y,s,c) ui.draw_text(x,y,s,c[1],c[2],c[3],c[4]) end
local white={.95,.97,1,1};local muted={.65,.74,.81,1}
local function panel(x,y,w,h)
    ui.draw_rect(x,y,w,h,.025,.045,.065,.94,6)
    ui.draw_rect(x,y,3,h,.12,.87,1,1,1)
end
ui.on_hud(function()
    if not draft and not show and clock>=noteUntil then return end
    local w,h=ui.viewport_size()
    if w<400 or h<300 then return end
    hudW,hudH=w,h
    for _,l in ipairs(frame.lines) do
        local a,b,c=l[1],l[2],l[3]
        ui.draw_line(a.x*w,a.y*h,b.x*w,b.y*h,c[1],c[2],c[3],c[4],2)
    end
    if frame.corners then
        for _,pos in ipairs(frame.corners) do
            ui.draw_rect(pos.x*w-5,pos.y*h-5,10,10,.025,.045,.065,1,5)
            ui.draw_rect(pos.x*w-3,pos.y*h-3,6,6,cyan[1],cyan[2],cyan[3],1,3)
        end
    end
    for _,l in ipairs(frame.labels) do
        local p,c=l.point,l.color
        text(p.x*w+7,p.y*h-10,l.text,c)
    end
    if draft then
        local x,y=math.max(10,w-324),18;local pw=314
        panel(x,y,pw,226)
        local m=G.metrics(draft.points)
        text(x+13,y+10,"RTZ  /  POLYZONE CREATOR",cyan)
        text(x+13,y+34,draft.name.."  •  "..#draft.points.."/"..G.MAX_POINTS.." corners",white)
        text(x+13,y+56,string.format("Z: %.2f .. %.2f   H: %.2f m",draft.minZ,draft.maxZ,draft.maxZ-draft.minZ),white)
        text(x+13,y+78,m and string.format("XY: %.2f × %.2f m   %.2f m²",m.width,m.length,m.area) or "Place corners around the perimeter",muted)
        text(x+13,y+100,aim and string.format("Hit: %.2f, %.2f, %.2f",aim.x,aim.y,aim.z) or pointerStatus,aim and cyan or yellow)
        text(x+13,y+125,"LMB  Place corner at cursor",cyan)
        text(x+13,y+147,"F7  Undo    F8  Save    F9  Cancel",white)
        text(x+13,y+169,"PGUP / PGDN  Adjust top ±0.25 m",muted)
        text(x+13,y+191,"SHIFT + PGUP / PGDN  Adjust bottom",muted)
        if cursor and not cursor.panel then
            local cx,cy=cursor.x*w,cursor.y*h
            local c=aim and cyan or yellow
            ui.draw_line(cx-10,cy,cx-3,cy,c[1],c[2],c[3],1,2)
            ui.draw_line(cx+3,cy,cx+10,cy,c[1],c[2],c[3],1,2)
            ui.draw_line(cx,cy-10,cx,cy-3,c[1],c[2],c[3],1,2)
            ui.draw_line(cx,cy+3,cx,cy+10,c[1],c[2],c[3],1,2)
            ui.draw_rect(cx-1,cy-1,2,2,1,1,1,1,1)
        end
    elseif show then
        panel(w-222,18,208,42);text(w-210,31,"POLYZONES  •  "..#saved.." saved",cyan)
    end
    if clock<noteUntil then
        local pw=math.min(600,w-32);local x,y=(w-pw)/2,h-64
        panel(x,y,pw,40)
        if ui.push_clip_rect then ui.push_clip_rect(x+8,y,pw-16,40) end
        text(x+12,y+12,note,white)
        if ui.pop_clip_rect then ui.pop_clip_rect() end
    end
end)
if vise.on_unload then vise.on_unload(function() if draft then endDraft() end end) end
vise.log("RTZ PZ Creator 0.1.2 loaded | /pzcreate or Ctrl+Shift+F6 | LMB places corners")
