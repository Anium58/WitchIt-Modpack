-- The Q map (the map camera's picture): its frame and which blocks it leaves out. One answer for the
-- match's picture (match.lua), the editor's frame and map cutouts (preview.lua) and the map build.
-- markers: {rec={cat,type,p},x,y,z,yaw}; starts: the map's start points {X,Y,Z}.
return function(D)
    local Map={}
    -- What the picture can leave out: the map's blocks and its props (Anium 04.12: the preview hid blocks only, a
    -- prop on a roof stayed). Players turned into props are pawns, never left out.
    Map.CUT={'/Game/Blueprints/StaticProps/Placeable/BP_PlaceableStaticProp.BP_PlaceableStaticProp_C',
        '/Game/Blueprints/Props/Bases/B_StaticMeshProp.B_StaticMeshProp_C'}
    function Map.cuttable(actor)
        for _,class in ipairs(Map.CUT) do if actor:IsA(class) then return true end end
        return false
    end
    -- Markers that stand for no place of play (stages, cameras, the map's own markers): the automatic
    -- frame leaves them out.
    local OFF={[D.M.WIN]=true,[D.M.WIN_CAMERA]=true,[D.M.VOTE_OUT]=true,[D.M.VOTE_CAMERA]=true,
        [D.M.MAP_CAMERA]=true,[D.M.MAP_CUTOUT]=true}
    local function of(markers,t)
        local out={}
        for _,m in ipairs(markers) do if m.rec.cat==D.MISC and m.rec.type==t then out[#out+1]=m end end
        return out
    end
    -- What the picture leaves out: blocks whose bottom is above `above` (the map camera's "Hide
    -- above"), and in each cutout's rectangle those whose bottom is above its own height.
    function Map.rules(markers)
        local m=of(markers,D.M.MAP_CAMERA)[1]
        local r={above=m and m.rec.p[2]>0 and m.z+m.rec.p[2]*100 or nil,cutouts={}}
        for _,c in ipairs(of(markers,D.M.MAP_CUTOUT)) do
            r.cutouts[#r.cutouts+1]={x=c.x,y=c.y,yaw=c.yaw,w=c.rec.p[1]*100,l=c.rec.p[2]*100,top=c.z+c.rec.p[3]*100}
        end
        return r
    end
    function Map.any(r) return r.above~=nil or #r.cutouts>0 end
    -- Is a block with these bounds (origin, extent: the game's actor bounds) out of the picture? A cutout
    -- takes the blocks whose middle is inside its rectangle.
    function Map.hidden(r,origin,extent)
        local bottom=origin.Z-extent.Z
        if r.above and bottom>r.above then return true end
        for _,c in ipairs(r.cutouts) do
            local x,y=D.rotate(origin.X-c.x,origin.Y-c.y,-c.yaw)
            if math.abs(x)<=c.l/2 and math.abs(y)<=c.w/2 and bottom>c.top then return true end
        end
        return false
    end
    -- The map camera: straight down at yaw -90 (the game draws the player arrow with the raw look yaw,
    -- which matches only that turn), FOV D.MAP_FOV across a 16:9 screen. Auto size (Map size 0): around every
    -- marker and start point with 15 m border; otherwise the size set. Centre: the map camera marker, else the
    -- middle. The frame (the editor's rectangle) is what a 16:9 screen shows: the game keeps the height of the
    -- view, so a wider screen sees more on the sides and a narrower one less (the picture follows, match.lua).
    function Map.camera(markers,starts)
        local m=of(markers,D.M.MAP_CAMERA)[1]
        local pts,maxZ={},-math.huge
        for _,f in ipairs(markers) do
            if not (f.rec.cat==D.MISC and OFF[f.rec.type]) then pts[#pts+1]={f.x,f.y};maxZ=math.max(maxZ,f.z) end
        end
        for _,s in ipairs(starts) do pts[#pts+1]={s.X,s.Y};maxZ=math.max(maxZ,s.Z) end
        if #pts==0 and not m then return end
        if #pts==0 then pts[1]={m.x,m.y};maxZ=m.z end   -- (the camera marker alone: around it)
        local minX,minY,maxX,maxY=math.huge,math.huge,-math.huge,-math.huge
        for _,q in ipairs(pts) do minX,maxX,minY,maxY=math.min(minX,q[1]),math.max(maxX,q[1]),math.min(minY,q[2]),math.max(maxY,q[2]) end
        local cx,cy=(minX+maxX)/2,(minY+maxY)/2
        if m then cx,cy=m.x,m.y end
        local size
        if m and m.rec.p[1]>0 then size=m.rec.p[1]*100
        else
            local hx=math.max(math.abs(maxX-cx),math.abs(minX-cx))
            local hy=math.max(math.abs(maxY-cy),math.abs(minY-cy))
            size=math.max(2*hx+1500,(2*hy+1500)*16/9)
        end
        local h=(size/2)/math.tan(math.rad(D.MAP_FOV/2))
        local minZ=math.huge
        for _,f in ipairs(markers) do minZ=math.min(minZ,f.z) end
        if minZ==math.huge then minZ=maxZ end
        return {class='B_SabotageCamera',x=cx,y=cy,z=(m and m.z or maxZ)+h,yaw=-90,map=Map.rules(markers),
            frame={cx=cx,cy=cy,w=size,h=size*9/16,z=m and m.z or minZ}}
    end
    return Map
end
