-- The Q map in the editor: the frame of the map camera, the rectangles of map cutouts, and the map preview -
-- while it is on, the blocks the Q map leaves out (map.lua) are hidden on this machine, so what is left is
-- what the map will show. Only the look of this machine changes (no block is changed or saved).
return function(R,C,D,B,match,MM)
    local V={on=false}
    local Map=B.map
    local BLOCKS='/Game/Blueprints/StaticProps/Placeable/BP_PlaceableStaticProp.BP_PlaceableStaticProp_C'
    local PRIMITIVE='/Script/Engine.PrimitiveComponent'
    local WHY='map preview'
    local function rules() return Map.rules(match.markers()) end
    -- One block: its parts hidden on this machine (MapMarkers' one helper: parts added since are hidden too) while the
    -- preview is on and the map leaves it out; given back otherwise.
    local function apply(actor,r)
        local out=false
        if r and not MM.marker(actor) then
            local origin,extent={},{}
            actor:GetActorBounds(false,origin,extent,false)
            out=Map.hidden(r,origin,extent)
        end
        if out then MM.hide(actor,WHY,MM.values(actor:K2_GetComponentsByClass(MM.asset(PRIMITIVE)))) else MM.show(actor,WHY) end
    end
    local function all()
        local r=V.on and rules() or nil
        for _,actor in ipairs(R.find_all(BLOCKS)) do apply(actor,r) end
    end
    function V.set(on)
        if V.on==on then return end
        V.on=on
        C.state(D.PKG,'Map preview',on and 'on - the blocks the Q map leaves out are hidden here' or 'off')
        all()
    end
    -- The map's rules changed (a map camera or cutout drawn again: placed, moved, its numbers set): all
    -- blocks again, once in that frame.
    local waiting
    local function soon()
        if not V.on or waiting then return end
        waiting=R.next_frame(function() waiting=nil;all() end)
    end
    -- Blocks moved (each again), placed or taken away (all again).
    R.packages.WorldKit.on_changed(function(moved,added)
        if not V.on or not MM.editing() then return end
        if added then soon();return end
        local r=rules()
        for _,actor in ipairs(moved) do if actor:IsA(BLOCKS) then apply(actor,r) end end
    end)
    -- Playtest and the next level show the map as it is.
    C.on_playtest(function() if not MM.editing() then V.set(false) end end)
    R.on('world_end',function() V.on,waiting=false,nil end)

    -- The look of a map camera (the frame of the picture, an arrow at the side that is the top) or of a map
    -- cutout (its rectangle at its height). draw: {bar(x,y,z,length,width,yaw), arrow(x,y,z,yaw,pitch,c,size)}.
    function V.look(m,markers,draw,colour)
        soon()
        if m.rec.type==D.M.MAP_CAMERA then
            local f=Map.camera(markers,match.starts()).frame
            local x0,x1,y0,y1,z=f.cx-f.w/2,f.cx+f.w/2,f.cy-f.h/2,f.cy+f.h/2,f.z+5
            draw.bar(f.cx,y0,z,f.w,30,0);draw.bar(f.cx,y1,z,f.w,30,0);draw.bar(x0,f.cy,z,30,f.h,0);draw.bar(x1,f.cy,z,30,f.h,0)
            draw.arrow(f.cx,y0,z,-90,0,colour,3)
        else
            local c=Map.rules({m}).cutouts[1]
            local function at(x,y) local dx,dy=D.rotate(x,y,c.yaw);return c.x+dx,c.y+dy end
            local function side(x,y,length,yaw) local px,py=at(x,y);draw.bar(px,py,c.top,length,20,c.yaw+yaw) end
            side(c.l/2,0,c.w,90);side(-c.l/2,0,c.w,90);side(0,c.w/2,c.l,0);side(0,-c.w/2,c.l,0)
        end
    end
    -- The panel of a map camera or cutout: the map preview's switch (this machine's view, so a guest has it too).
    function V.fields(P)
        local box=P.checkbox(P.content,'Map preview',function() return V.on end,function(on) V.set(on) end)
        box:SetIsEnabled(true)
        box:SetToolTipText(FText('Hide the blocks the Q map leaves out, to see what it will show'))
    end
    V.map={[D.M.MAP_CAMERA]=true,[D.M.MAP_CUTOUT]=true}   -- (the marker types the preview belongs to)
    return V
end
