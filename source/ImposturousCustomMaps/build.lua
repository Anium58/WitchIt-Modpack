-- From markers to the Imposturous actors of a custom map. markers: {rec={cat,type,p},x,y,z,yaw,pitch,roll}.
-- Every entry: {class,x,y,z,yaw,pitch,roll,scale,props,host,lift,camera,monitor,rune,vote,map}.
-- host entries replicate (the host spawns them); the others exist on every machine on their own.
return function(D)
    local B={}
    local function first(by,c,t) return ((by[c] or {})[t] or {})[1] end
    local function list(by,c,t) return (by[c] or {})[t] or {} end

    -- The Q map camera: straight down at yaw -90 (the game draws the player arrow with the raw look yaw,
    -- which matches only that turn), FOV 40, 16:9 around everything with 15 m margin, unless the map
    -- camera marker gives the centre, size and the height above which blocks are left out.
    local function mapCamera(markers,cams,starts)
        local m=cams[1]
        local pts,maxZ={},-math.huge
        for _,f in ipairs(markers) do
            local r=f.rec
            if not (r.cat==D.MISC and r.type>=D.M.WIN and r.type<=D.M.MAP_CAMERA) then pts[#pts+1]={f.x,f.y};maxZ=math.max(maxZ,f.z) end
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
        return {class='B_SabotageCamera',x=cx,y=cy,z=(m and m.z or maxZ)+h,yaw=-90,
            map={hideAbove=m and m.rec.p[2]>0 and m.z+m.rec.p[2]*100 or nil},
            frame={cx=cx,cy=cy,w=size,h=size*9/16,z=m and m.z or minZ}}
    end

    -- The Q map camera of these markers (its frame: the area the map picture shows).
    function B.camera(markers,starts)
        local cams={}
        for _,m in ipairs(markers) do if m.rec.cat==D.MISC and m.rec.type==D.M.MAP_CAMERA then cams[#cams+1]=m end end
        return mapCamera(markers,cams,starts)
    end

    -- The objects of single markers, as the map build and the editor's look both make them.
    -- A task's field; the first task of its type spans to its area corner (the game's tiles) where
    -- its width or length is 0. An editable field holds amount x pool things on distinct tiles: a
    -- field too small takes fewer, at least one (lengthened for that), and says so (note).
    local function field(m,td,t,corner)
        local p,props=m.rec.p,{}
        local x,y,note=m.x,m.y,nil
        if td.decoys and p[2]>0 then props.DummyChance=(p[2]-1)/100 end
        if td.edit then
            local W,L=p[3]>0 and p[3]-1 or td.w,p[4]>0 and p[4]-1 or td.l
            if corner then
                local lx,ly=D.rotate(corner.x-m.x,corner.y-m.y,-m.yaw)
                local ox,oy=0,0
                if p[4]==0 then L=math.floor(math.abs(lx)/td.t+.5);ox=math.min(lx,0) end
                if p[3]==0 then W=math.floor(math.abs(ly)/td.t+.5);oy=math.min(ly,0) end
                ox,oy=D.rotate(ox,oy,m.yaw)
                x,y=m.x+ox,m.y+oy
            end
            local asked=p[1]>0 and p[1] or td.amount
            local amount=math.max(1,math.min(asked,math.floor((W+1)*(L+1)/td.pool)))
            while (W+1)*(L+1)<amount*td.pool do L=L+1 end
            if amount<asked then note=td.name..': the field has room for '..amount..' (asked '..asked..')' end
            props.FieldWidth,props.FieldLength,props.FieldTargetAmount=W,L,amount
        end
        return {class=td.field,x=x,y=y,z=m.z+(td.dz or 0),yaw=m.yaw,props=props,host=true,note=note}
    end
    local function sign(s,t) return {class='B_TaskStarter',x=s.x,y=s.y,z=s.z+D.SIGN_DZ,yaw=s.yaw+90,props={TaskType=t},sign=t} end
    local function runes(m,kind,length)
        local out={}
        local layout=kind==D.S.RUNE_CODE and D.rune_code(length) or D.RUNE_PAD
        for i,o in ipairs(layout) do
            local x,y=D.rotate(o[1],o[2],m.yaw)
            local props={Index=i-1,CodeIndex=m.rec.p[1]}
            if kind==D.S.RUNE_CODE then props.IsCode=true end
            out[#out+1]={class='B_SabotageSymbol',x=m.x+x,y=m.y+y,z=m.z+o[3],pitch=-1,yaw=m.yaw+90,roll=-90,
                scale=kind==D.S.RUNE_CODE and .5 or 1,props=props,rune=true}
        end
        return out
    end
    local function single(m)
        local c,t=m.rec.cat,m.rec.type
        if c==D.SAB and t==D.S.CRYSTAL then return {class='B_SabotageStormCrystal',x=m.x,y=m.y,z=m.z,yaw=m.yaw,lift='StaticMesh',host=true} end
        if c==D.SAB and t==D.S.BOMB_CAULDRON then return {class='B_SabotageBombCauldron',x=m.x,y=m.y,z=m.z,yaw=m.yaw,lift='SM_Cauldron',host=true} end
        if c==D.SAB and t==D.S.DOOR then
            local e={class='B_SabotageDoor',x=m.x,y=m.y,z=m.z,yaw=m.yaw,lift='SM_DoorFrame',host=true}
            if m.rec.p[2]>0 then e.props={MaxCooldown=m.rec.p[2]+0.0} end
            if m.rec.p[1]>0 then e.props=e.props or {};e.props.SabotageCloseTime=m.rec.p[1]+0.0 end
            return e
        end
        if c==D.MISC and t==D.M.SECURITY_CAMERA then return {class='B_SpyCamera',x=m.x,y=m.y,z=m.z,yaw=m.yaw,pitch=m.pitch,roll=m.roll,host=true,camera=m.rec.p[1]} end
        if c==D.MISC and t==D.M.MONITOR then return {class='B_SpyMonitor',x=m.x,y=m.y,z=m.z,yaw=m.yaw+180,lift='SM_SpyGlasses',host=true,monitor=m.rec.p[1]} end
        if c==D.MISC and t==D.M.WITCH_PORTAL then return {class='B_ImpostorWitchPortal',x=m.x,y=m.y,z=m.z,yaw=m.yaw,lift='StaticMesh',host=true} end
    end
    -- What one marker shows (the editor's look): its objects, a task's field spanning to its area
    -- corner as the map build makes it (markers: all of the map's, in the build's order; key: which
    -- block a marker is); none
    -- for markers that stand for a point (corners, cameras, map buttons, the win screen).
    -- The rune code's length: the portal marker's (0 or none: the game's 5, at most 9) - one answer for
    -- the editor's look and the built map (audit 11-20: the look always drew 5).
    local function codeLength(markers)
        for _,o in ipairs(markers) do
            if o.rec.cat==D.SAB and o.rec.type==D.S.PORTAL then return o.rec.p[3]>0 and math.min(o.rec.p[3],9) or 5 end
        end
        return 5
    end
    function B.one(m,markers)
        local c,t=m.rec.cat,m.rec.type
        local td=D.TASKS[t]
        if c==D.TASK and td then
            local task,corner
            for _,o in ipairs(markers) do
                if o.rec.type==t and o.rec.cat==D.TASK and not task then task=o end
                if o.rec.type==t and o.rec.cat==D.AREA and not corner then corner=o end
            end
            return {field(m,td,t,task and task.key==m.key and corner or nil)}
        end
        if c==D.SIGN and td then return {sign(m,t)} end
        if c==D.SAB and (t==D.S.RUNE_CODE or t==D.S.RUNE_PAD) then return runes(m,t,codeLength(markers)) end
        local e=single(m)
        return e and {e} or {}
    end

    -- starts: the hunter/witch/player start positions of the map (for the map camera).
    function B.build(markers,starts)
        local out,warn,by={},{},{}
        for _,m in ipairs(markers) do
            local c,t=m.rec.cat,m.rec.type
            by[c]=by[c] or {};by[c][t]=by[c][t] or {}
            table.insert(by[c][t],m)
        end
        local function add(e) out[#out+1]=e;return e end
        local function tname(t) return D.TASKS[t] and D.TASKS[t].name or '?' end

        -- Task fields (host) and their signs (every machine).
        local carry=first(by,D.AREA,D.CARRY)
        for _,t in ipairs(D.TASK_IDS) do
            local td=D.TASKS[t]
            local areas,signs=list(by,D.TASK,t),list(by,D.SIGN,t)
            if #areas>1 and t~=8 then warn[#warn+1]=tname(t)..': several task markers - the game only uses the first' end
            if #areas>0 and #signs==0 then warn[#warn+1]=tname(t)..': task without a sign' end
            if #signs>0 and #areas==0 then warn[#warn+1]=tname(t)..': sign without a task - sign not created' end
            for i,m in ipairs(areas) do
                local e=field(m,td,t,i==1 and first(by,D.AREA,t) or nil)
                if e.note then warn[#warn+1]=e.note end
                if t==D.CARRY then
                    if carry then e.props.StartPoint={X=carry.x,Y=carry.y,Z=carry.z+100}
                    else warn[#warn+1]='Carry valuables: no item spot (Task areas > Carry valuables - item spot)' end
                end
                add(e)
            end
            -- A sign without its task would hand out a task that can never be done. The sign's
            -- arrow is 90 degrees off the actor's facing: turned to point where the marker points.
            if #areas>0 then
                for _,s in ipairs(signs) do add(sign(s,t)) end
            end
        end

        -- Meeting table: the marker is the bottom of the vote scrolls (the game stacks them from the spawn
        -- point, the first 3 cm above it); the meeting button, an invisible 6 m sphere, sits 61 cm lower.
        local meeting=first(by,D.MISC,D.M.MEETING)
        if meeting then
            local voteZ=meeting.z-3
            add({class='B_MeetingStarter',x=meeting.x,y=meeting.y,z=voteZ-61,yaw=0,scale=6})
            add({class='B_VoteStarterSpawnPoint',x=meeting.x,y=meeting.y,z=voteZ,yaw=0,vote=true})
        else warn[#warn+1]='no meeting table marker - no meeting button / voting' end
        -- Win screen and its camera.
        local win,winCam=first(by,D.MISC,D.M.WIN),first(by,D.MISC,D.M.WIN_CAMERA)
        if not win and meeting then
            win={x=meeting.x,y=meeting.y,z=meeting.z+5000,yaw=D.WIN_CAM.base}
            warn[#warn+1]='no win screen marker - team stage floats 50 m above the meeting table'
        end
        if win then
            add({class='B_TeamPlayerStart',x=win.x,y=win.y,z=win.z,yaw=win.yaw})
            if winCam then add({class='B_TeamCamera',x=winCam.x,y=winCam.y,z=winCam.z,yaw=winCam.yaw,pitch=winCam.pitch,roll=winCam.roll})
            else
                local x,y,z,d=D.place(win,D.WIN_CAM)
                add({class='B_TeamCamera',x=x,y=y,z=z,yaw=D.WIN_CAM.yaw+d,pitch=D.WIN_CAM.pitch,roll=D.WIN_CAM.roll})
            end
        end
        -- Vote-out: the model stands on the marker; the camera waits where the animation starts it.
        local yeet=first(by,D.MISC,D.M.VOTE_OUT)
        if not yeet and win then
            local o=D.YEET_FROM_WIN
            local x,y,z,d=D.place(win,{dx=o.dx,dy=o.dy,dz=o.dz,base=D.WIN_CAM.base})
            yeet={x=x,y=y,z=z,yaw=o.yaw+d}
        end
        if yeet then
            add({class='B_VoteOutSequence',x=yeet.x,y=yeet.y,z=yeet.z,yaw=yeet.yaw,yeet={x=yeet.x,y=yeet.y,z=yeet.z,yaw=yeet.yaw}})
            local c=D.yeet_camera(yeet)
            add({class='B_VoteOutCamera',x=c.x,y=c.y,z=c.z,yaw=c.yaw,pitch=c.pitch,roll=0})
        end
        local camera=mapCamera(markers,list(by,D.MISC,D.M.MAP_CAMERA),starts)
        if camera then add(camera) end

        -- Sabotages (host). The storm and the bomb collect their crystals and cauldrons; the build links them.
        local function sabotage(m,e)
            if m.rec.p[2]>0 then e.props=e.props or {};e.props.MaxCooldown=m.rec.p[2]+0.0 end
            e.host=true;return add(e)
        end
        for _,t in ipairs({D.S.CRYSTAL,D.S.BOMB_CAULDRON,D.S.DOOR}) do for _,m in ipairs(list(by,D.SAB,t)) do add(single(m)) end end
        local storm,bomb,portal=first(by,D.SAB,D.S.STORM),first(by,D.SAB,D.S.BOMB),first(by,D.SAB,D.S.PORTAL)
        if storm then sabotage(storm,{class='B_SabotageStorm',x=storm.x,y=storm.y,z=storm.z,yaw=storm.yaw}) end
        if bomb then sabotage(bomb,{class='B_SabotageBomb',x=bomb.x,y=bomb.y,z=bomb.z,yaw=bomb.yaw,countdown=bomb.rec.p[1]>0 and bomb.rec.p[1] or nil}) end
        if portal then sabotage(portal,{class='B_SabotagePortal',x=portal.x,y=portal.y,z=portal.z,yaw=portal.yaw,countdown=portal.rec.p[1]>0 and portal.rec.p[1] or nil}) end
        if storm and #list(by,D.SAB,D.S.CRYSTAL)==0 then warn[#warn+1]='fog storm without storm crystals' end
        if bomb and #list(by,D.SAB,D.S.BOMB_CAULDRON)==0 then warn[#warn+1]='bomb without cauldrons' end
        if portal and (#list(by,D.SAB,D.S.RUNE_CODE)==0 or #list(by,D.SAB,D.S.RUNE_PAD)==0) then warn[#warn+1]='portal sabotage needs rune code + rune pad markers' end
        -- Runes (every machine); the code's length from the portal marker.
        local length=codeLength(markers)
        for _,kind in ipairs({D.S.RUNE_CODE,D.S.RUNE_PAD}) do
            for _,m in ipairs(list(by,D.SAB,kind)) do
                for _,e in ipairs(runes(m,kind,length)) do add(e) end
            end
        end
        -- Security cameras and monitors (host), paired by number; witch portals (host).
        for _,m in ipairs(list(by,D.MISC,D.M.SECURITY_CAMERA)) do add(single(m)) end
        local numbers={};for _,m in ipairs(list(by,D.MISC,D.M.SECURITY_CAMERA)) do numbers[m.rec.p[1]]=true end
        for _,m in ipairs(list(by,D.MISC,D.M.MONITOR)) do
            if not numbers[m.rec.p[1]] then warn[#warn+1]='security monitor '..m.rec.p[1]..' has no security camera with that number' end
            add(single(m))
        end
        for _,m in ipairs(list(by,D.MISC,D.M.WITCH_PORTAL)) do add(single(m)) end
        return out,warn,{runes=length,stormPostProcess=storm~=nil}
    end
    return B
end
