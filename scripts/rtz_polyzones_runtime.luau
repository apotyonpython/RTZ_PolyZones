-- RTZ_PolyZones persistent runtime. Install alongside RTZ_Target 0.1.5 + PZ patch.
local G=require("rtz_pz_geometry")
local KEY="polyzones_v1"
if not (vise.exports and vise.events and vise.storage) then
    vise.log("RTZ PolyZones: exports, events and storage are required");return
end
local zones, revision={},0
local writable=true
local ok,record=pcall(vise.storage.get,KEY)
if not ok or (record~=nil and (type(record)~="table" or record.schema~=1 or type(record.zones)~="table")) then
    writable=false
    vise.log("RTZ PolyZones: storage invalid/unavailable; refusing writes")
elseif record then
    local seen={}
    if #record.zones>G.MAX_ZONES then writable=false end
    for _,raw in ipairs(record.zones) do
        local z=G.validate(raw)
        if not z or seen[z.name] then writable=false else zones[#zones+1]=z;seen[z.name]=true end
    end
    revision=G.finite(record.revision) and record.revision or 0
    if not writable then vise.log("RTZ PolyZones: invalid stored zones; refusing writes") end
end
local function find(name)
    for i,z in ipairs(zones) do if z.name==name then return i,z end end
end
local function save(nextZones)
    if not writable then return false,"Storage unavailable; existing file not overwritten" end
    local nextRevision=revision+1
    local success,res=pcall(vise.storage.set,KEY,{schema=1,revision=nextRevision,zones=nextZones})
    if not success or res~=true then return false,"Storage rejected change; previous zones preserved" end
    zones=nextZones; revision=nextRevision
    return true
end
local function copyZones()
    local out={}
    for i,z in ipairs(zones) do out[i]=z end
    return out
end
local editing=false
local function provide(name,fn) vise.exports.provide("rtz_polyzones."..name,fn) end
provide("list",copyZones)
provide("revision",function() return revision end)
provide("get",function(name) local _,z=find(name);return z end)
provide("save",function(raw,replace)
    local z,why=G.validate(raw)
    if not z then return false,why end
    local i=find(z.name)
    if i and replace~=true then return false,"Zone already exists; use /pzedit" end
    if not i and replace==true then return false,"Zone was deleted; create a new one" end
    if not i and #zones>=G.MAX_ZONES then return false,"Zone limit reached ("..G.MAX_ZONES..")" end
    local out=copyZones()
    out[i or #out+1]=z
    local yes,msg=save(out)
    if not yes then return false,msg end
    return true,z.name
end)
provide("delete",function(name)
    local i,z
    if name==nil or name=="" then i=#zones;z=zones[i] else i,z=find(name) end
    if not z then return false,"Zone not found" end
    local out=copyZones();table.remove(out,i)
    local yes,msg=save(out)
    if not yes then return false,msg end
    return true,z.name
end)
provide("export",function() return save(copyZones()) end)
-- Editing lease expires automatically if the editor is disabled or hot-reloaded.
local lease=0
provide("editing",function() return lease>0 end)
provide("editor_lease",function(on) lease=on==true and 0.5 or 0;return true end)
vise.on_tick(function(dt) lease=math.max(0,lease-math.max(0,math.min(0.25,tonumber(dt) or .016))) end)
provide("ray",function(v,p,limit)
    if lease>0 or type(v)~="table" or type(p)~="table" or not G.finite(limit) or limit<0 or limit>100 then return nil end
    for _,k in ipairs({"x","y","z","dx","dy","dz"}) do if not G.finite(v[k]) then return nil end end
    for _,k in ipairs({"x","y","z"}) do if not G.finite(p[k]) then return nil end end
    if math.abs(v.dx*v.dx+v.dy*v.dy+v.dz*v.dz-1)>0.001 then return nil end
    return G.best(zones,v,p,limit)
end)
provide("activate",function(name,point,pp)
    local _,z=find(name)
    if not z or lease>0 or type(point)~="table" or type(pp)~="table" then return false end
    for _,k in ipairs({"x","y","z"}) do if not G.finite(point[k]) or not G.finite(pp[k]) then return false end end
    if not G.contains(z,point) or G.distance(point,pp)>z.range+0.01 then return false end
    -- Default action is an event. Custom mods can listen for the zone name
    -- or configure a distinct label/event via the save export.
    vise.events.emit(z.event,{name=z.name,point=point,player=pp})
    vise.log("RTZ PolyZones: selected "..z.name.." ("..z.event..")")
    return true
end)
vise.log("RTZ PolyZones runtime 0.1.0 loaded; "..#zones.." zones")
