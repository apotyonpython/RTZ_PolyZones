-- RTZ PolyZones: pure geometry, shared by the editor and persistent target runtime.
local G = {MAX_ZONES=16, MAX_POINTS=12, MAX_SPAN=250, MAX_HEIGHT=100, DEFAULT_RANGE=4.5}
local EPS=1e-6
function G.finite(n) return type(n)=="number" and n==n and math.abs(n)<1000000 end
function G.name(n) return type(n)=="string" and #n>=1 and #n<=32 and n:match("^[%w_.%-]+$")~=nil end
local function cross(ax,ay,bx,by) return ax*by-ay*bx end
local function orient(a,b,c) return cross(b.x-a.x,b.y-a.y,c.x-a.x,c.y-a.y) end
local function on(a,b,p)
    return math.abs(orient(a,b,p))<=EPS and p.x>=math.min(a.x,b.x)-EPS and p.x<=math.max(a.x,b.x)+EPS
        and p.y>=math.min(a.y,b.y)-EPS and p.y<=math.max(a.y,b.y)+EPS
end
local function intersects(a,b,c,d)
    local x,y,z,w=orient(a,b,c),orient(a,b,d),orient(c,d,a),orient(c,d,b)
    if (x>EPS and y < -EPS or x < -EPS and y>EPS) and
       (z>EPS and w < -EPS or z < -EPS and w>EPS) then return true end
    return on(a,b,c) or on(a,b,d) or on(c,d,a) or on(c,d,b)
end
function G.metrics(points)
    if #points==0 then return nil end
    local minx,maxx,miny,maxy,minz,maxz=points[1].x,points[1].x,points[1].y,points[1].y,points[1].z,points[1].z
    local sum,perim,ox,oy=0,0,points[1].x,points[1].y
    for i,p in ipairs(points) do
        local q=points[i%#points+1]
        minx,maxx=math.min(minx,p.x),math.max(maxx,p.x)
        miny,maxy=math.min(miny,p.y),math.max(maxy,p.y)
        minz,maxz=math.min(minz,p.z),math.max(maxz,p.z)
        sum=sum+cross(p.x-ox,p.y-oy,q.x-ox,q.y-oy)
        perim=perim+math.sqrt((q.x-p.x)^2+(q.y-p.y)^2)
    end
    return {minX=minx,maxX=maxx,minY=miny,maxY=maxy,lowZ=minz,highZ=maxz,
        width=maxx-minx,length=maxy-miny,area=math.abs(sum)/2,perimeter=perim,
        centerX=(minx+maxx)/2,centerY=(miny+maxy)/2}
end
function G.validate(z)
    if type(z)~="table" or not G.name(z.name) then return nil,"Use a name of 1–32 letters, numbers, dots, underscores or hyphens" end
    if type(z.points)~="table" or #z.points<3 or #z.points>G.MAX_POINTS then return nil,"Place 3–"..G.MAX_POINTS.." corners" end
    local pts={}
    for i,p in ipairs(z.points) do
        if type(p)~="table" or not (G.finite(p.x) and G.finite(p.y) and G.finite(p.z)) then return nil,"Invalid corner" end
        pts[i]={x=p.x,y=p.y,z=p.z}
    end
    if not (G.finite(z.minZ) and G.finite(z.maxZ)) or z.maxZ-z.minZ<0.1 or z.maxZ-z.minZ>G.MAX_HEIGHT then
        return nil,"Height must be 0.1–"..G.MAX_HEIGHT.." m"
    end
    local m=G.metrics(pts)
    if m.width>G.MAX_SPAN or m.length>G.MAX_SPAN then return nil,"Zone footprint exceeds "..G.MAX_SPAN.." m" end
    if m.area<0.05 then return nil,"Polygon area is too small" end
    local n=#pts
    for i,a in ipairs(pts) do
        local b=pts[i%n+1]
        if (a.x-b.x)^2+(a.y-b.y)^2<0.01 then return nil,"Corners must be at least 0.1 m apart" end
        if math.abs(orient(pts[(i-2)%n+1],a,b))<=EPS then return nil,"Remove a redundant straight-line corner" end
        for j=i+1,n do
            if j~=i+1 and not (i==1 and j==n) and intersects(a,b,pts[j],pts[j%n+1]) then
                return nil,"Polygon edges cross or touch; place corners in perimeter order"
            end
        end
    end
    local label=z.label or ("Interact: "..z.name)
    local event=z.event or "rtz.polyzone.selected"
    local range=z.range or G.DEFAULT_RANGE
    if type(label)~="string" or #label<1 or #label>42 or label:find("%c") then return nil,"Invalid action label" end
    if type(event)~="string" or #event<1 or #event>96 or not event:match("^[%w_.:-]+$") then return nil,"Invalid event name" end
    if not G.finite(range) or range<0.25 or range>20 then return nil,"Interaction range must be 0.25–20 m" end
    return {name=z.name,points=pts,minZ=z.minZ,maxZ=z.maxZ,label=label,event=event,range=range}
end
function G.containsXY(points,x,y)
    local inside=false
    local p={x=x,y=y}
    for i,a in ipairs(points) do
        local b=points[i%#points+1]
        if on(a,b,p) then return true end
        if (a.y>y)~=(b.y>y) and x<(b.x-a.x)*(y-a.y)/(b.y-a.y)+a.x then inside=not inside end
    end
    return inside
end
function G.contains(z,p)
    return p.z>=z.minZ-EPS and p.z<=z.maxZ+EPS and G.containsXY(z.points,p.x,p.y)
end
function G.distance(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2) end
-- Frontmost ray point inside the prism, within interaction distance of player,
-- and no farther than the verified world collision (if any).
function G.ray(z,v,player,limit)
    local lo,hi=0,limit
    if math.abs(v.dz)<EPS then
        if v.z<z.minZ-EPS or v.z>z.maxZ+EPS then return nil end
    else
        local a,b=(z.minZ-v.z)/v.dz,(z.maxZ-v.z)/v.dz
        lo,hi=math.max(lo,math.min(a,b)),math.min(hi,math.max(a,b))
    end
    -- Intersect the ray with the player's range sphere, not the camera range.
    local px,py,pz=player.x-v.x,player.y-v.y,player.z-v.z
    local dot=px*v.dx+py*v.dy+pz*v.dz
    local disc=z.range*z.range-(px*px+py*py+pz*pz-dot*dot)
    if disc < -EPS then return nil end
    local r=math.sqrt(math.max(0,disc))
    lo,hi=math.max(lo,dot-r),math.min(hi,dot+r)
    if lo>hi+EPS then return nil end
    local cuts={lo,hi}
    for i,a in ipairs(z.points) do
        local b=z.points[i%#z.points+1]
        local ex,ey=b.x-a.x,b.y-a.y
        local den=cross(v.dx,v.dy,ex,ey)
        if math.abs(den)>EPS then
            local ax,ay=a.x-v.x,a.y-v.y
            local t,u=cross(ax,ay,ex,ey)/den,cross(ax,ay,v.dx,v.dy)/den
            if t>=lo-EPS and t<=hi+EPS and u>=-EPS and u<=1+EPS then cuts[#cuts+1]=math.max(lo,math.min(hi,t)) end
        end
    end
    table.sort(cuts)
    for i,t in ipairs(cuts) do
        if G.containsXY(z.points,v.x+v.dx*t,v.y+v.dy*t) then
            return t,{x=v.x+v.dx*t,y=v.y+v.dy*t,z=v.z+v.dz*t}
        end
        if i<#cuts then
            local mid=(t+cuts[i+1])*0.5
            if G.containsXY(z.points,v.x+v.dx*mid,v.y+v.dy*mid) then
                return t,{x=v.x+v.dx*t,y=v.y+v.dy*t,z=v.z+v.dz*t}
            end
        end
    end
end
function G.best(zones,v,player,limit)
    local best
    for _,z in ipairs(zones) do
        local t,p=G.ray(z,v,player,limit)
        if t and (not best or t<best.t-EPS or (math.abs(t-best.t)<=EPS and z.name<best.name)) then
            best={name=z.name,t=t,point=p,d=G.distance(p,player),label=z.label,event=z.event}
        end
    end
    return best
end
return G
