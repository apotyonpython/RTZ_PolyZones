-- Pure Lua 5.4-compatible mock of VISE. Run from release root:
-- lua tests/target_regression.lua
-- Does NOT test real game rendering/native behavior. Simulates the documented ABI.
local path=arg and arg[1] or "scripts/rtz_target.luau"
local P,V,N,W=string.rep("p",16),string.rep("v",16),string.rep("n",16),string.rep("w",16)
local ZERO=string.rep("\0",16)
buffer={}
function buffer.create(n) return {size=n,values={}} end
function buffer.readi32(b,i) return b.values[i] or 0 end
function buffer.readu32(b,i) return b.values[i] or 0 end
function buffer.fill(b,i,v) b.values={} end
function buffer.readf32(b,i) return b.values[i] or 0 end
function buffer.readstring(b,i,n) return b.values[i] or ZERO end

local function clone(v)
    if type(v)~="table" then return v end
    local t={};for k,x in pairs(v) do t[k]=clone(x) end;return t
end
local checks=0
local function check(v,m) assert(v,m); checks=checks+1 end
local function setup(enablePed,overrides,store,poly,editor)
    local cfg=assert(loadfile("tests/rtz_target_config.luau"))()
    -- Regression suite intentionally uses legacy unrestricted vehicle behavior.
    -- New ownership tests below use the release configuration.
    cfg.ownershipRequired=false; cfg.repair=true
    if enablePed then cfg.pedInteractions=true end
    for k,v in pairs(overrides or {}) do cfg[k]=v end
    require=function(name)
        if name=="rtz_target_config" then return cfg end
        if name=="rtz_pz_geometry" then return dofile("scripts/lib/rtz_pz_geometry.luau") end
        error("Unknown module: "..name)
    end
    local state={ticks={},renders={},playerPos={0,0,0},keys={},edges={},target=V,hit=true,coord={-0.9,0.35,0.65}, camera={-3,0.35,0.65}, yaw=-math.pi/2,lock=1,ratio=0,
        seat=true,fallbackCar=false,fallbackPed=false,projection=true,los=true,array=false,doors={[0]=true,[1]=true,[4]=true,[5]=true},actions={},logs={},
        hud={},inputCalls=0,api=true,bridge=true,pedAlive=true,occupied=false,dpad={},exports={},emits={},listeners={},rects={},wheelEmits={},mask={},rayCalls=0,pedScans=0,windows={[0]=true,[1]=true},plate="TES123",store=store or {}}
    local function act(name,...)
        state.actions[#state.actions+1]={name,...}
    end
    state.lines={};state.jobs={};state.pointer={x=960,y=540,w=1920,h=1080,down=false}
    -- A pinhole camera looking down at z=0. Allow roll, zoom and different window sizes.
    local function project(x,y,z)
        if state.noProjection then return false end
        if state.perspective then
            -- Camera at (100,200,8), pitched down 45 degrees and looking east.
            local dx,dy,dz=x-100,y-200,z-8
            local d=(dx-dz)/math.sqrt(2)
            if d<=0 then return false end
            local u,v=.5-.5*dy/d,.5-(dx+dz)/math.sqrt(2)*8/9/d
            return u>=0 and u<=1 and v>=0 and v<=1,u,v
        end
        local d=8-z
        if d<=0 then return false end
        local co,si=math.cos(state.roll or 0),math.sin(state.roll or 0)
        local a=(state.scale or .5)/d
        local u=.5+a*(co*x+si*y)
        local v=.5-a*(co*y-si*x)*state.pointer.w/state.pointer.h
        return u>=0 and v>=0 and u<=1 and v<=1,u,v
    end
    function state.move(x,y,down)
        local q=state.pointer
        q.x=x;q.y=y;q.down=down or false
        state.keys.LMB=q.down
        state.step()
    end
    function state.click(x,y)
        state.move(x,y,true);state.move(x,y,false)
    end
    vise={
        joaat=editor and function(name) return name:sub(1,6)=="INPUT_" and name or 0 end or nil,
        log=function(m) state.logs[#state.logs+1]=m end,
        native={
            available=function() return state.api end,
            handle_valid=function(h) return type(h)=="string" and #h==16 and h~=ZERO end,
            call=function(name,sig,...)
                local a={...}
                if name=="PLAYER::PLAYER_PED_ID" then return P end
                if name=="PED::GET_PED_NEARBY_VEHICLES" or name=="PED::GET_PED_NEARBY_PEDS" then
                    if name=="PED::GET_PED_NEARBY_PEDS" then state.pedScans=state.pedScans+1 end
                    assert(a[2].size==16)
                    if state.array then
                        a[2].values[0]=name=="PED::GET_PED_NEARBY_VEHICLES" and 65536 or 131072
                    end
                    return
                end
                if name=="VEHICLE::GET_CLOSEST_VEHICLE" then
                    assert(sig=="v3,f32,u64,i32->h" and #a==6)
                    return state.fallbackCar and V or ZERO
                end
                if name=="PED::GET_CLOSEST_PED" then
                    state.pedScans=state.pedScans+1
                    assert(sig=="v3,f32,b,b,buf,b,b,b,b->b" and #a==11)
                    a[7].values[0]=state.fallbackPed and N or ZERO
                    return state.fallbackPed
                end
                if name=="GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD" then
                    assert(sig=="v3,buf,buf->b" and #a==5)
                    if state.top then
                        local visible,u,v=project(a[1],a[2],a[3])
                        a[4].values[0]=u;a[5].values[0]=v
                        return visible
                    end
                    a[4].values[0]=state.projection and 0.51 or 0.9
                    a[5].values[0]=0.51
                    return true
                end
                if name=="ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY" then return state.los end
                if name=="ENTITY::DOES_ENTITY_EXIST" then return a[1]==P or a[1]==V or a[1]==N or a[1]==W end
                if name=="ENTITY::IS_ENTITY_DEAD" then return a[1]==N and not state.pedAlive end
                if name=="ENTITY::GET_ENTITY_COORDS" then
                    if a[1]==P then return table.unpack(state.playerPos) end
                    return table.unpack(state.coord)
                end
                if name=="PED::GET_VEHICLE_PED_IS_USING" then return state.occupied and a[1]==P and V or ZERO end
                if name=="ENTITY::IS_ENTITY_A_VEHICLE" then return a[1]==V end
                if name=="ENTITY::IS_ENTITY_A_PED" then return a[1]==N or a[1]==P end
                if name=="PED::IS_PED_A_PLAYER" then return a[1]==P end
                if name=="CAMERA::GET_FINAL_RENDERED_CAM_COORD" or name=="CAMERA::GET_GAMEPLAY_CAM_COORD" then if state.perspective then return 100,200,8 end;if state.top then return 0,0,8 end;return table.unpack(state.camera) end
                if name=="CAMERA::GET_FINAL_RENDERED_CAM_ROT" or name=="CAMERA::GET_GAMEPLAY_CAM_ROT" then if state.perspective then return -math.pi/4,0,-math.pi/2 end;if state.top then return -math.pi/2,state.roll or 0,0 end;return 0,0,state.yaw end
                if name=="ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS" then
                    assert(sig=="h,v3->v3"); return a[2],a[3],a[4]
                end
                if name=="ENTITY::GET_ENTITY_MODEL" then return "0x1111111111111111" end
                if name=="VISE::_GET_VEHICLE_PLATE_TEXT" then
                    if state.noPlate then return 0 end
                    a[2].values[0]=state.plate;return #state.plate
                end
                if name=="VEHICLE::IS_VEHICLE_WINDOW_INTACT" then return state.windows[a[2]]==true end
                if name=="VEHICLE::SMASH_VEHICLE_WINDOW" then
                    act(name,...);state.windows[a[2]]=false;return
                end
                if name=="VEHICLE::SET_VEHICLE_DOORS_LOCKED" then
                    act(name,...);if not state.failedUnlock then state.lock=a[2] end;return
                end
                if name=="MISC::GET_MODEL_DIMENSIONS" then
                    assert(sig=="u64,buf,buf->" and a[2].size==16 and a[3].size==16)
                    a[2].values={[0]=-1,[4]=-2,[8]=-.2}; a[3].values={[0]=1,[4]=2,[8]=1.5}; return
                end
                if name=="SHAPETEST::START_SHAPE_TEST_LOS_PROBE" or
                    name=="SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE" then
                    assert(sig=="v3,v3,i32,h,i32->i32" and #a==9 and a[8]==P)
                    local length=math.sqrt((a[4]-a[1])^2+(a[5]-a[2])^2+(a[6]-a[3])^2)
                    assert(math.abs(length-20)<.01 or math.abs(length-75)<.01)
                    if state.top and length>74 then
                        state.rayCalls=state.rayCalls+1
                        local id=state.rayCalls+100
                        local t=-a[3]/(a[6]-a[3])
                        state.jobs[id]={x=a[1]+(a[4]-a[1])*t,y=a[2]+(a[5]-a[2])*t,
                            delay=state.delay or 0,hit=state.hit and t>0 and t<1}
                        return id
                    end
                    assert(math.abs(a[4]-a[1]+math.sin(state.yaw)*length)<.01 and math.abs(a[5]-a[2]-math.cos(state.yaw)*length)<.01,"rendered-camera radians and direction")
                    state.rayCalls=state.rayCalls+1
                    return state.negativeRay and -123 or 1
                end
                if name=="SHAPETEST::GET_SHAPE_TEST_RESULT" then
                    assert(sig=="i32,buf,buf,buf,buf,b->u32" and #a==6 and a[6]==false)
                    assert(a[2].size==4 and a[3].size==16 and a[4].size==16 and a[5].size==16)
                    local job=state.jobs[a[1]]
                    if job then
                        if job.delay>0 then job.delay=job.delay-1;return 1 end
                        state.jobs[a[1]]=nil
                        a[2].values[0]=job.hit and 1 or 0
                        a[3].values={[0]=job.x,[4]=job.y,[8]=0}
                        return 2
                    end
                    a[2].values[0]=state.hit and 1 or 0
                    a[3].values={[0]=state.coord[1],[4]=state.coord[2],[8]=state.coord[3]}
                    a[5].values[0]=state.target or ZERO
                    return 2
                end
                if name=="VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS" then return 1 end
                if name=="VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS" then return state.lock end
                if name=="VEHICLE::IS_VEHICLE_SEAT_FREE" then return state.seat end
                if name=="VEHICLE::_DOES_VEHICLE_HAVE_DOOR" then return state.doors[a[2]]==true end
                if name=="VEHICLE::IS_VEHICLE_DOOR_DAMAGED" then return false end
                if name=="VEHICLE::GET_VEHICLE_DOOR_ANGLE_RATIO" then return state.ratio end
                if name=="VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING" then return false end
                if name=="PAD::DISABLE_CONTROL_ACTION" then
                    state.inputCalls=state.inputCalls+1;state.mask[a[2]]=true
                    if state.failBlock then error("mock block unavailable") end
                    return
                end
                if name=="PAD::IS_CONTROL_PRESSED" then return false end
                if name=="TASK::TASK_ENTER_VEHICLE" or name:match("^VEHICLE::SET_") or name:match("^TASK::TASK_") then
                    act(name,...);return
                end
                error("unmocked native: "..name)
            end,
        },
        storage={get=function(k) return state.store[k] end,set=function(k,v) if state.failStore then return false end;state.store[k]=v;return true end},
        memory={read=function(address,n)
            if not state.array then return nil end
            if address==65536 or address==131072 then
                local count=address==65536 and (state.fallbackCar and 1 or 0) or
                    (state.fallbackPed and 1 or 0)
                if address==65536 and state.arrayBad then return {values={[8]=999,[12]=32,[16]=16}} end
                return {values={[8]=count,[12]=32,[16]=16}}
            end
            if address==65576 then return {values={[0]=V}} end
            if address==131112 then return {values={[0]=N}} end
        end},
        input={
            is_down=function(k) return state.keys[k]==true end,
            just_pressed=function(k) return state.edges[k]==true end,
            pad_is_down=function(k) return state.dpad[k]==true end
        },
        ui={
            available=function() return state.bridge end,
            on_hud=function(fn) state.renders[#state.renders+1]=fn end,
            viewport_size=function() return 1920,1080 end,
            draw_rect=function(x,y,w,h) state.rects[#state.rects+1]={x,y,w,h} end, draw_line=function(...) state.lines[#state.lines+1]={...} end,
            draw_text=function(x,y,s) state.hud[#state.hud+1]=s end,
            push_clip_rect=function() end,pop_clip_rect=function() end
        },
        on_tick=function(fn) state.ticks[#state.ticks+1]=fn end,
        on_unload=function(fn) state.unload=fn end,
        exports={provide=function(name,fn) state.exports[name]=fn end,
            has=function(name) return state.exports[name]~=nil end,
            call=function(name,...)
                local a=clone(table.pack(...))
                local r=clone(table.pack(assert(state.exports[name])(table.unpack(a,1,a.n))))
                return table.unpack(r,1,r.n)
            end},
        events={on=function(name,fn) state.listeners[name]=fn; return 1 end,
            emit=function(name,payload)
                if name=="rtz.pz.capture" then state.lease=payload;return 1 end
                local dest=name=="rtz.wheel.capture" and state.wheelEmits or state.emits
                dest[#dest+1]={name,payload};return 1
            end},
    }
    if poly then dofile("scripts/rtz_polyzones_runtime.luau") end
    dofile(path)
    if editor then dofile("scripts/rtz_pz_creator.luau") end
    function state.render() for _,fn in ipairs(state.renders) do fn() end end
    function state.step(n)
        for _=1,n or 1 do
            if state.lease and not state.noPlugin then
                if state.unfocused then state.listeners["rtz.pz.pointer"](false)
                else state.listeners["rtz.pz.pointer"](clone(state.pointer)) end
            end
            for _,fn in ipairs(state.ticks) do fn(.05) end
            state.edges={}
        end
    end
    function state.press(k)
        state.keys[k]=true;state.edges[k]=true;state.step();state.keys[k]=false;state.step()
    end
    function state.open()
        state.keys.LALT=true;state.step(8)
    end
    function state.hasText(t)
        state.hud={};state.rects={};state.render()
        for _,s in ipairs(state.hud) do if s:find(t,1,true) then return true end end
        return false
    end
    function state.hasAction(label)
        state.hud={};state.render()
        for _,v in ipairs(state.hud) do if v==label then return true end end
        return false
    end
    return state
end
local s=setup()
s.step(2); check(not s.hasText("Enter driver seat"),"inactive HUD stays hidden")
s.open(); check(s.hasText("Enter driver seat"),"vehicle target acquired")
check(not s.hasText("RTZ / TARGET") and not s.hasText("Scroll") and not s.hasText("VEHICLE |"),"actions-only HUD")
check(s.hasText("Enter driver seat"),"driver seat present")
check(not s.hasText("Rear left door"),"nonexistent door hidden")
check(s.inputCalls>0,"input suppression requested")
s.press("ENTER"); check(#s.actions==1 and s.actions[1][1]=="TASK::TASK_ENTER_VEHICLE","driver entry")
check(s.actions[1][4]==10000 and s.actions[1][5]==-1,"entry timeout and seat correct")
check(s.hasText("Requested: Enter driver seat"),"confirmation displayed")
local bottom=false;for _,r in ipairs(s.rects) do if r[2]+r[4]==1068 then bottom=true end end
check(bottom,"confirmation 12px from bottom")
s.press("ENTER");check(#s.actions==1,"no duplicate while ALT held")
s.keys.LALT=false;s.step();s.open();s.dpad.DPAD_DOWN=true;s.step();s.dpad.DPAD_DOWN=false;s.step()
s.press("LMB");check(s.actions[2][1]=="VEHICLE::SET_VEHICLE_DOOR_OPEN" and s.actions[2][3]==0,"wheel mapping and LMB door selection")
s.keys.LALT=false;s.step();s.ratio=0.5;s.open();s.press("PAGEDOWN");s.press("ENTER")
check(s.actions[3][1]=="VEHICLE::SET_VEHICLE_DOOR_SHUT","dynamic closing label/action")
s=setup();s.seat=false;s.open();check(not s.hasText("Enter driver seat"),"occupied seat hidden")
s=setup();s.lock=2;s.open();check(s.hasText("Unlock vehicle") and not s.hasText("Open driver door"),"locked car hides opening")
s.press("ENTER");check(s.actions[1][1]=="VEHICLE::SET_VEHICLE_DOORS_LOCKED" and s.actions[1][3]==1,"unlock")
s=setup(true);s.target=N;s.open();check(s.hasText("Ask to stop") and s.hasText("Ask to stop"),"ped rows")
s.press("PAGEDOWN");s.press("ENTER");check(s.actions[1][1]=="TASK::TASK_GO_TO_ENTITY","ped approach")
s=setup(true);s.target=N;s.pedAlive=false;s.open();check(not s.hasText("Ask to stop"),"dead NPC ignored")
s=setup();s.coord={0,15,0};s.open();check(not s.hasText("Enter driver seat"),"range enforced");s.press("ENTER");check(#s.actions==0,"no out-of-range action")
s=setup();s.open();s.target=W;s.press("ENTER");check(#s.actions==0,"fresh occlusion check blocks stale selection")
s=setup();s.open();s.seat=false;s.press("ENTER");check(#s.actions==0,"changed seat cannot be entered")
s=setup();s.open();s.press("RMB");check(not s.hasText("Enter driver seat"),"cancel closes");s.press("ENTER");check(#s.actions==0,"cancel stays closed until release")
s=setup();s.open();s.failBlock=true;s.press("LMB");check(#s.actions==0,"mouse select fails closed if mask fails")
s=setup();s.api=false;s.open();check(not s.hasText("Enter driver seat"),"no native bridge, no target")
s=setup();s.occupied=true;s.open();check(not s.hasText("Enter driver seat"),"disabled while driving")
s=setup(true);s.target=N
check(s.exports["rtz_target.register"]({id="test",kind="ped",label="Test action",event="test.action"}),"custom register")
s.open();s.press("PAGEUP");s.press("ENTER")
check(#s.emits==1 and s.emits[1][1]=="test.action" and #s.emits[1][2].handle_hex==32,"custom emits hex handle")
check(s.exports["rtz_target.unregister"]("test"),"custom unregister")
s=setup();s.open();s.unload();check(not s.hasText("Enter driver seat"),"unload closes")
s=setup();s.hit=false;s.fallbackCar=true;s.open()
check(s.hasText("Enter driver seat"),"automatic screen-nearby car fallback")
s.press("ENTER");check(#s.actions==1 and s.actions[1][1]=="TASK::TASK_ENTER_VEHICLE","vehicle fallback dispatch")
s=setup(true);s.hit=false;s.fallbackPed=true;s.open()
check(s.hasText("Ask to stop"),"automatic screen-nearby pedestrian fallback")
s.press("ENTER");check(#s.actions==1 and s.actions[1][1]=="TASK::TASK_STAND_STILL","pedestrian fallback dispatch")
s=setup();s.hit=false;s.fallbackCar=true;s.projection=false;s.open()
check(not s.hasText("Enter driver seat"),"off-center fallback rejected")
s.press("HOME");s.step(8);check(s.hasText("Enter driver seat"),"explicit nearest mode bypasses projection")
s.press("ENTER");check(#s.actions==1 and s.actions[1][1]=="TASK::TASK_ENTER_VEHICLE","manual nearest dispatch")
s=setup(true);s.hit=false;s.fallbackPed=true;s.los=false;s.open()
check(not s.hasText("Ask to stop"),"automatic fallback LOS rejected")
s=setup();s.hit=false;s.array=true;s.fallbackCar=true;s.open();check(s.hasText("Enter driver seat"),"managed vehicle array acquisition")
s=setup(true);s.hit=false;s.array=true;s.fallbackPed=true;s.open();check(s.hasText("Ask to stop"),"managed ped array acquisition")
s=setup();s.hit=false;s.array=true;s.fallbackCar=true;s.arrayBad=true;s.open()
check(s.hasText("Enter driver seat"),"invalid managed array falls back to direct nearest")
s=setup();s.hit=false;s.fallbackCar=true;s.open();s.fallbackCar=false;s.press("ENTER")
check(#s.actions==0,"fallback recheck blocks vanished entity")
s=setup();s.negativeRay=true;s.open();check(s.hasText("Enter driver seat"),"negative nonzero shape handle accepted")
-- Context-sensitive vehicle parts: no unrelated options.
s=setup();s.coord={0,1.6,0.6};s.open()
check(s.hasText("Open hood") and not s.hasText("Enter driver seat") and not s.hasText("Open trunk") and not s.hasText("Repair vehicle"),"hood only")
s.press("ENTER");check(s.actions[1][1]=="VEHICLE::SET_VEHICLE_DOOR_OPEN" and s.actions[1][3]==4,"hood native index")
s=setup();s.coord={0,-1.7,0.6};s.open()
check(s.hasText("Open trunk") and not s.hasText("Open hood"),"trunk only")
s=setup();s.coord={0.9,0.5,0.6};s.open()
check(s.hasText("Open front passenger door") and s.hasText("Enter front passenger seat") and not s.hasText("Open driver door"),"passenger side only")
s=setup();s.doors[2]=true;s.coord={-0.9,-0.5,0.6};s.open()
check(s.hasText("Open rear left door") and not s.hasText("Open driver door"),"rear left door")
s=setup();s.coord={0,0.1,1.5};s.open()
check(s.hasText("Repair vehicle") and not s.hasText("Open hood"),"general roof/body actions")
s=setup();s.open();s.coord={0,1.8,0.6};s.step(6)
check(s.hasText("Open hood") and not s.hasText("Open driver door"),"aim moving on same car changes rows")
s=setup();s.open();s.coord={0,1.8,0.6};s.press("ENTER");check(#s.actions==0,"stale door selection rejected")
-- Raw wheel events, high-resolution half-notches and duplicate D-pad suppression.
s=setup();s.open();check(#s.wheelEmits>0 and s.wheelEmits[1][2]==true,"bridge activation lease")
s.listeners["rtz.wheel.ready"](true);s.listeners["rtz.wheel.delta"](-60);s.step()
s.listeners["rtz.wheel.delta"](-60);s.dpad.DPAD_DOWN=true;s.step();s.dpad.DPAD_DOWN=false;s.step()
s.press("ENTER");check(s.actions[1][1]=="VEHICLE::SET_VEHICLE_DOOR_OPEN","raw notch selects next, no duplicate dpad")
check(s.wheelEmits[#s.wheelEmits][2]==false,"bridge lease releases")
s=setup();s.open();s.yaw=0;s.step(1)
check(not s.hasText("Open driver door"),"camera turn immediately drops stale part")
check(not s.mask[0xA987235F] and not s.mask[0xD2047988],"look axes never blocked")
-- Pedestrians disabled in default configuration, including fallback scans.
s=setup();s.target=N;s.open()
check(not s.hasText("Ask to stop"),"ped rows disabled")
check(not s.exports["rtz_target.register"]({id="pedmod",kind="ped",label="Ped action",event="test.ped"}),"ped extension disabled")
s.press("ENTER");check(#s.actions==0,"no pedestrian task dispatched")
s=setup();s.hit=false;s.fallbackPed=true;s.array=true;s.open();s.press("HOME")
check(not s.hasText("Ask to stop") and s.pedScans==0,"both fallback modes skip ped scans")
s.press("ENTER");check(#s.actions==0,"no fallback ped action")
s=setup();s.open();s.step(45)
local timeout=false;for _,msg in ipairs(s.logs) do if msg:find("Raw wheel bridge not responding",1,true) then timeout=true end end
check(timeout,"missing companion diagnostic")
-- Camera/movement isolation and lighter input mask.
s=setup();s.open()
check(not s.mask[0xF84FA74F] and not s.mask[0xF8982F00] and not s.mask[0x9959A6F0]
    and not s.mask[0x7F8D09B8] and not s.mask[0x8FFC75D6] and not s.mask[0xDB096B85],
    "aim/lock-on/alternate camera/sprint/crouch remain native")
check(s.inputCalls<=9*8 and s.mask[0x07CE1E61] and s.mask[0xB2F377E8],"light mask preserves click safety")
s=setup();s.target=W;s.open();check(s.inputCalls==2*8,"empty targeting only masks attack and melee")
-- Release defaults and ownership gates.
local defaults=assert(loadfile("tests/rtz_target_config.luau"))()
check(defaults.ownershipRequired and not defaults.repair and not defaults.pedInteractions,"release config defaults")
local restricted={ownershipRequired=true,repair=false}
s=setup(false,restricted);s.open()
check(s.hasText("Break window") and s.hasText("Clone key") and not s.hasText("Enter driver seat") and not s.hasText("Open driver door"),"unregistered vehicle actions only")
check(not s.hasText("Start engine") and not s.hasText("Repair vehicle") and not s.hasText("Unlock vehicle"),"no unregistered vehicle control")
s.press("ENTER");check(s.actions[1][1]=="VEHICLE::SMASH_VEHICLE_WINDOW" and s.actions[1][3]==0,"real window smash uses relevant side index")
s.keys.LALT=false;s.step();s.open()
check(s.hasText("Clone key") and not s.hasText("Enter driver seat"),"window break alone does not give key")
s.press("ENTER");check(s.actions[2][1]=="VEHICLE::SET_VEHICLE_DOORS_LOCKED" and s.actions[2][3]==1,"clone unlocks car via verified game native")
s.keys.LALT=false;s.step();s.open()
check(s.hasText("Enter driver seat") and s.hasText("Open driver door") and not s.hasAction("Clone key"),"cloned key permits access")
check(next(s.store)==nil,"cloned key not persisted")
s=setup(false,restricted);s.lock=2;s.failedUnlock=true;s.open();s.press("PAGEDOWN");s.press("ENTER")
s.keys.LALT=false;s.step();s.open()
check(not s.hasText("Enter driver seat") and s.hasText("Clone key"),"failed unlock does not grant access")
s=setup(false,restricted);s.open();s.press("F7");s.step(6)
check(s.hasText("Enter driver seat") and not s.hasAction("Clone key"),"F7 registers aimed vehicle")
local stored=s.store
check(type(stored.owned_vehicle_identities_v1)=="table" and stored.owned_vehicle_identities_v1["0x1111111111111111|TES123"],"registration saves exact model and plate")
s=setup(false,restricted,stored);s.open()
check(s.hasText("Enter driver seat"),"manual ownership survives reload")
s.press("F7");s.step(6);check(s.hasText("Clone key") and not s.hasText("Enter driver seat"),"F7 removes ownership")
s=setup(false,restricted);s.noPlate=true;s.open();s.press("F7");s.step(6)
check(s.hasText("Enter driver seat") and next(s.store)==nil,"missing plate API permits session registration only")
s=setup(false,{ownershipRequired=true,repair=false,ownedVehicles={{model="0x1111111111111111",plate="TES123"}}})
s.coord={0,0.1,1.5};s.open()
check(s.hasText("Start engine") and not s.hasText("Repair vehicle"),"registered body menu excludes repair")
s=setup(false,{ownershipRequired=true,repair=true,ownedVehicles={{model="0x1111111111111111",plate="TES123"}}})
s.coord={0,0.1,1.5};s.open();check(s.hasText("Repair vehicle"),"repair config opt-in on owned car")
s=setup(false,{ownershipRequired=true,repair=true});s.coord={0,0.1,1.5};s.open()
check(not s.hasText("Repair vehicle"),"repair opt-in cannot bypass access requirement")
s=setup(false,{ownershipRequired=true,repair=false,doors=false,seats=false,ownedVehicles={{model="0x1111111111111111",plate="TES123"}}})
s.open();check(not s.hasText("Enter driver seat") and not s.hasText("Open driver door"),"config disables owned seats and doors")
s=setup(false,{ownershipRequired=true,repair=false,breakWindow=false,cloneKey=false});s.open()
check(not s.hasText("Break window") and not s.hasAction("Clone key"),"config disables both unowned actions")
s=setup(false,restricted);s.fallbackCar=true;s.open();s.press("HOME");s.step(6)
check(not s.hasText("Enter driver seat") and not s.hasText("Repair vehicle"),"nearest mode cannot bypass access")
s.press("F7");s.step(6);check(not s.hasText("Enter driver seat"),"nearest mode does not register ambiguous car")
local oldChecks=checks
-- Real polygon runtime, actual patched target, and editor with the shared mocked VISE.
local G=dofile("scripts/lib/rtz_pz_geometry.luau")
local function square(name,x)
    x=x or -1
    return {name=name,points={{x=x,y=-1,z=0},{x=x+2,y=-1,z=0},{x=x+2,y=1,z=0},{x=x,y=1,z=0}},minZ=-.1,maxZ=2}
end
local z=assert(G.validate(square("garage")))
check(G.contains(z,{x=0,y=0,z=1}) and G.contains(z,{x=-1,y=0,z=2}),"inside and boundary")
check(not G.contains(z,{x=0,y=0,z=3}),"height excludes upper floor")
local v={x=-3,y=.35,z=.65,dx=1,dy=0,dz=0}
local pp={x=0,y=0,z=0}
local t=G.ray(z,v,pp,20)
check(math.abs(t-2)<1e-6,"ray enters prism")
check(G.ray(z,v,pp,1)==nil,"collision clips polygon")
local bow=square("bow");bow.points[2],bow.points[3]=bow.points[3],bow.points[2]
check(G.validate(bow)==nil,"self intersection rejected")
local conc=assert(G.validate({name="L",minZ=0,maxZ=2,points={{x=0,y=0,z=0},{x=3,y=0,z=0},{x=3,y=1,z=0},{x=1,y=1,z=0},{x=1,y=3,z=0},{x=0,y=3,z=0}}}))
check(G.contains(conc,{x=.5,y=2,z=1}) and not G.contains(conc,{x=2,y=2,z=1}),"concave polygon correctly classified")
check(G.ray(conc,{x=2,y=2,z=4,dx=0,dy=0,dz=-1},{x=2,y=2,z=1},10)==nil,"vertical ray excludes concave notch")
s=setup(false,nil,nil,true)
check(s.exports["rtz_polyzones.save"](square("garage"),false),"runtime save")
s.hit=false;s.open()
check(s.hasAction("Interact: garage"),"invisible zone target with ray miss")
s.press("ENTER")
check(s.emits[#s.emits][1]=="rtz.polyzone.selected" and s.emits[#s.emits][2].name=="garage","zone event actually dispatched")
check(#s.actions==0,"no vehicle native dispatched for polygon")
s.keys.LALT=false;s.step()
s.hit=true;s.coord={-2,.35,.65};s.target=W;s.open()
check(not s.hasAction("Interact: garage"),"wall before zone blocks target")
s.keys.LALT=false;s.step()
s.hit=false;s.open();check(s.hasAction("Interact: garage"),"zone reacquired")
s.exports["rtz_polyzones.delete"]("garage")
s.press("ENTER")
check(#s.emits==1,"deleted zone cannot dispatch stale action")
s.keys.LALT=false;s.step()
check(s.exports["rtz_polyzones.save"](square("one"),false),"save one")
check(s.exports["rtz_polyzones.save"](square("two",1),false),"save two")
check(not s.exports["rtz_polyzones.save"](square("one"),false),"duplicate rejected")
s.failStore=true;check(not s.exports["rtz_polyzones.delete"]("two"),"delete rolls back on storage failure")
check(#s.exports["rtz_polyzones.list"]()==2,"rollback retained zones")
s.failStore=false;check(s.exports["rtz_polyzones.delete"](),"delete last")
check(s.exports["rtz_polyzones.get"]("one")~=nil and not s.exports["rtz_polyzones.get"]("two"),"delete latest only")
local persisted=s.store
s=setup(false,nil,persisted,true)
check(s.exports["rtz_polyzones.get"]("one")~=nil,"zones survive runtime reload")
s.hit=false;s.open();check(s.hasAction("Interact: one"),"creator not required")
s.exports["rtz_polyzones.editor_lease"](true);s.step()
check(not s.hasAction("Interact: one"),"editor lease closes target")
-- Editor commands, world placement, draft cancellation, height, show/hide.
s=setup(false,nil,nil,true,true)
local function cmd(line) s.listeners["rtz.polyzones.command"](line);s.step() end
s.top=true
cmd("/pzcreate shop");s.step(2)
check(s.hasText("POLYZONE CREATOR"),"command opens visual editor")
check(s.hasText("LMB  Place") and not s.hasText("F6"),"HUD only advertises cursor placement")
s.press("F6");s.keys.SHIFT=true;s.press("F6");s.keys.SHIFT=false
check(s.hasText("0/12 corners"),"neither F6 binding places a point")
check(s.mask[0x07CE1E61] and s.mask[0xB2F377E8] and s.mask.INPUT_LOOK_LR and s.mask.INPUT_LOOK_UD,"suppress attacks and camera look")
s.click(1750,100)
check(s.hasText("0/12 corners"),"editor panel doesn't place points")
s.move(1080,660,true);s.move(960,650,true);s.move(840,660,true);s.move(840,660,false)
check(s.hasText("1/12 corners"),"holding click never repeats")
local function line(x1,y1,x2,y2)
    s.lines={};s.render()
    for _,l in ipairs(s.lines) do
        if math.abs(x1-l[1])<.01 and math.abs(y1-l[2])<.01 and
           math.abs(x2-l[3])<.01 and math.abs(y2-l[4])<.01 then return true end
    end
    return false
end
check(line(1080,660,840,660),"live guide follows cursor left before clicking")
check(line(830,660,837,660),"crosshair follows cursor")
s.click(840,660);s.move(840,420)
check(line(1080,660,840,660) and line(840,660,840,420),"locked segment plus moving guide")
s.click(840,660)
check(s.hasText("2/12 corners") and s.hasText("Too close"),"duplicate rejected")
s.hit=false;s.click(840,420);s.hit=true
check(s.hasText("2/12 corners") and s.hasText("No surface"),"miss cannot reuse a hover hit")
s.delay=2;s.move(840,420,true);s.delay=0;s.move(1080,420,false);s.move(1080,420,true);s.move(900,500,false)
s.step(2)
check(s.hasText("4/12 corners"),"delayed clicks keep original location and order")
s.press("PAGEUP");s.press("F8")

local shop=s.exports["rtz_polyzones.get"]("shop")
check(shop and #shop.points==4 and math.abs(shop.maxZ-2.25)<1e-6,"placed polygon and adjusted height persisted")
check(not s.hasText("POLYZONE CREATOR") and not s.lease,"save closes editor")
for i,pt in ipairs({{1,-1},{-1,-1},{-1,1},{1,1}}) do
    check(math.abs(shop.points[i].x-pt[1])<1e-6 and math.abs(shop.points[i].y-pt[2])<1e-6 and shop.points[i].z==0,"world corner "..i)
end
check(math.abs(G.metrics(shop.points).area-4)<1e-6,"four clicks made a square")
s.top=false
cmd("/pzshow");check(s.hasText("POLYZONES"),"show boundaries UI")
cmd("/pzhide");check(not s.hasText("POLYZONES  •"),"hide debug UI")
s.playerPos={0,0,0};s.hit=false;s.open();check(s.hasAction("Interact: shop"),"hide keeps target active")
s.keys.LALT=false;s.step()
cmd("/pzedit shop");s.press("F7");s.press("F9")
check(#s.exports["rtz_polyzones.get"]("shop").points==4,"cancel edit preserves polygon")
cmd("/pzexport");check(s.store.polyzones_v1.revision>=2,"export advances revision")
cmd("/pzdelete");check(#s.exports["rtz_polyzones.list"]()==0,"delete command unregisters")
s=setup(false,nil,nil,true,true)
s.top=true;s.keys.CTRL=true;s.keys.SHIFT=true;s.press("F6");s.keys.CTRL=false;s.keys.SHIFT=false
check(s.hasText("POLYZONE CREATOR"),"toggle chord opens editor")
s.unfocused=true;s.click(400,400)
s.unfocused=false;s.move(500,500,true);s.move(550,550,false)
check(s.hasText("0/12 corners"),"focus regain with held button does not place")
s.noPlugin=true;s.step(6);s.click(440,440)
check(s.hasText("0/12 corners") and s.hasText("Waiting for rtz-pz-cursor.asi"),"missing plugin is visible and never places center points")
s.noPlugin=false;s.step(2)
s.noProjection=true;s.click(600,400);s.noProjection=false
check(s.hasText("0/12 corners"),"projection failure has no center fallback")
s.failBlock=true;s.click(400,300);s.failBlock=false
check(s.hasText("0/12 corners"),"attack mask failure ignores click")
s.delay=4;s.click(400,300);s.press("F7");s.delay=0;s.step(6)
check(s.hasText("0/12 corners"),"undo drops pending click")
s.click(400,300);s.press("F7")
check(s.hasText("0/12 corners"),"undo drops completed click")
s.delay=3;s.click(500,300);s.press("F9");s.delay=0
check(not s.lease and not s.hasText("POLYZONE CREATOR"),"cancel releases cursor")
cmd("/pzcreate wide");s.step(6)
check(s.hasText("0/12 corners"),"late hit never leaks into next draft")
s.pointer.w=2560;s.pointer.h=1080;s.roll=math.pi/2;s.scale=1
for _,pt in ipairs({{1600,860},{960,860},{960,220},{1600,220}}) do s.click(pt[1],pt[2]) end
s.press("F8")
local wide=s.exports["rtz_polyzones.get"]("wide")
check(wide and math.abs(wide.points[1].x-1)<1e-6 and math.abs(wide.points[1].y-1)<1e-6
    and math.abs(G.metrics(wide.points).area-4)<1e-6,"correct world clicks after zoom, roll and ultra-wide resize")
local before=s.inputCalls;s.click(400,300)
check(s.inputCalls==before and not s.lease and #s.exports["rtz_polyzones.list"]()==1,"ordinary click after save is left alone")

s=setup(false,nil,nil,true,true)
s.top=true;s.perspective=true
cmd("/pzcreate east");s.step(2)
for _,pt in ipairs({{106,202},{106,198},{110,198},{110,202}}) do
    local d=(pt[1]-100+8)/math.sqrt(2)
    s.click(960-960*(pt[2]-200)/d,540-960*(pt[1]-108)/math.sqrt(2)/d)
end
s.press("F8")
local east=s.exports["rtz_polyzones.get"]("east")
check(east and #east.points==4 and math.abs(G.metrics(east.points).area-16)<1e-5,"perspective ground square")
check(math.abs(east.points[1].x-106)<1e-5 and math.abs(east.points[1].y-202)<1e-5,"pitch and yaw preserve off-center world position")
print("PASS: "..oldChecks.." original assertions + "..(checks-oldChecks).." PolyZones assertions")
