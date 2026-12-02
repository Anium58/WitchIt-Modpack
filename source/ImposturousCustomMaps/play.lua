-- A tile task in the editor as a hunter sees it while doing it (Anium 22.11: the bare grid looked nothing like
-- play): on the field's own tiles (B_TaskField.GetSpawnTransformByIndices - the pumpkin ghost's stand upright,
-- the shooting range's back row higher) its tiles, dummies and targets, as defs' `play` of the task says; and
-- the outline of the field. Everything is the look's own (L.spawn: this machine only, met by a click as the
-- marker, gone with the look).
return function(R,D,match)
    local P={MAX=120}   -- (objects per field at most: a look is drawn again as its marker moves)

    -- What stands on each tile: n = the field's numbers in play {width, length, amount, pool, chance, tiles}.
    -- The game picks amount x pool tiles that can hold a target (the others get a dummy at its chance) and the
    -- task puts `amount` targets among them; here they are spread evenly, the dummies at the same rate.
    -- Tiles are numbered as the game numbers them: width row by width row (index w*(length+1)+l).
    -- -> list of {l, w, tile, dummy ('dummy' or the double's class), target (the target's number), extra}, cut
    function P.plan(play,n)
        local count=(n.width+1)*(n.length+1)
        local spots,can={},{}
        if play.at=='field' then
            -- (single target sits at the field's own station, e.g. the anvil, not on its tiles)
        elseif play.spots=='all' then
            for i=0,count-1 do spots[#spots+1]=i end
        else
            local k=math.min(count,n.amount*n.pool)
            for j=0,k-1 do spots[#spots+1]=math.floor((j+.5)*count/k) end
        end
        for _,i in ipairs(spots) do can[i]=true end
        local targets={}
        local amount=math.min(n.amount,#spots)
        for j=0,amount-1 do targets[spots[math.floor((j+.5)*#spots/amount)+1]]=j+1 end
        local out,objects,rate,dummies=({}),0,0,0
        for i=0,count-1 do
            local row={w=i//(n.length+1),l=i%(n.length+1),tile=n.tiles,target=targets[i],extra=can[i] and play.extra or nil}
            if play.at=='field' then
            elseif play.others then
                if not row.target then row.dummy=play.others end
            elseif (play.dummies=='every' or not can[i]) and not (row.target==1 and play.first and play.first.alone) then
                rate=rate+n.chance
                if rate>=1-1e-9 then
                    rate=rate-1;dummies=dummies+1
                    row.dummy=play.double and dummies%2==0 and play.double or 'dummy'
                end
            end
            local size=(row.tile and 1 or 0)+(row.dummy and 1 or 0)+(row.target and 1 or 0)+(row.extra and 1 or 0)
            if objects+size>P.MAX then return out,true end
            objects=objects+size
            if size>0 then out[#out+1]=row end
        end
        return out,false
    end

    -- The field (the look's spawned field actor, its numbers set as in play), td its task, L the look,
    -- edge(a,b) a line of the outline between two points.
    function P.draw(field,td,L,edge)
        local play=td.play
        field:UpdateFieldParameters()   -- (the game's own step before it lays the field out: the map's numbers)
        local n={width=field.Width,length=field.Length,amount=field.TargetAmount,pool=field.PoolSize,
            chance=field.DummyChance,tiles=field.HasFieldTiles and R.valid(field.TileType)~=nil}
        local function at(l,w) local t={};field:GetSpawnTransformByIndices(l,w,t);return t.Translation end
        -- The outline: half a tile beyond the outer tiles, in the plane the tiles stand in.
        local o,a,b=at(0,0),at(1,0),at(0,1)
        local function corner(i,j)
            return {X=o.X+i*(a.X-o.X)+j*(b.X-o.X),Y=o.Y+i*(a.Y-o.Y)+j*(b.Y-o.Y),Z=o.Z+i*(a.Z-o.Z)+j*(b.Z-o.Z)}
        end
        if edge then
            local l0,l1,w0,w1=-.5,n.length+.5,-.5,n.width+.5
            edge(corner(l0,w0),corner(l1,w0));edge(corner(l0,w1),corner(l1,w1))
            edge(corner(l0,w0),corner(l0,w1));edge(corner(l1,w0),corner(l1,w1))
        end
        local rows,cut=P.plan(play,n)
        if cut then R.log('Imposturous','%s: the editor shows the first %d tiles\' things of the field',td.name,#rows) end
        local yaw=field:K2_GetActorRotation().Yaw
        local world=field:GetWorld()
        local seed=0
        -- One thing at a point: its class (a class object, or a short name loaded now), its values before it starts
        -- (its own random stream: a dummy without one asks the Imposturous game state), then(actor) once made.
        local function put(class,p,props,quiet,then_)
            seed=seed+1
            local values={RandomStream={InitialSeed=seed,Seed=seed}}
            for k,v in pairs(props or {}) do values[k]=v end
            local function make(loaded)
                local kept={}
                local actor=L.spawn(function(init)
                    return match.object({x=p.X,y=p.Y,z=p.Z,yaw=yaw,props=values},world,function(a)
                        init(a)
                        for k,v in pairs(quiet or {}) do kept[k]=a[k];a[k]=v end
                    end,loaded)
                end)
                if actor and then_ then then_(actor,kept) end
            end
            if type(class)=='string' then L.asset(D.class(class),make) else make(class) end
        end
        -- What a target would make of its own, made here instead (chickens by a feed bowl, a nest's egg).
        local function around(target,kept)
            local spec=play.around
            local count=kept[spec.count]
            count=count==true and 1 or count==false and 0 or count or #spec.at
            local floor=spec.z and target[spec.z]:K2_GetComponentLocation().Z
            for i=1,math.min(count,#spec.at) do
                local p=target[spec.at[i]]:K2_GetComponentLocation()
                put(spec.class,{X=p.X,Y=p.Y,Z=floor or p.Z})
            end
        end
        -- The task's start, done here (no task runs in the editor): its boards turned up out of the tile, as
        -- B_ShootingRangeTask.TurnBoards turns them (TODO 323: the targets stayed face down inside the tiles).
        local function turned(actor)
            local t=play.turn
            actor[t.part]:K2_AddRelativeRotation({Pitch=0,Yaw=0,Roll=t.roll},false,{},false)
        end
        local function made(target,kept)
            if play.turn then turned(target) end
            if play.around then around(target,kept) end
        end
        -- (made once nothing is loading: many actors made while a class loads can hang the game - native.lua)
        L.list.loads[#L.list.loads+1]=R.native.on_idle(function()
            for _,row in ipairs(rows) do
                local p=at(row.l,row.w)
                if row.tile then put(field.TileType,p) end
                if row.dummy then
                    put(row.dummy=='dummy' and field.DummyType or row.dummy,p,nil,nil,row.dummy==play.others and play.turn and turned or nil)
                end
                if row.extra then put(row.extra.class,{X=p.X,Y=p.Y,Z=p.Z+row.extra.dz}) end
                if row.target then
                    put(play.target,p,row.target==1 and play.first and play.first.props,play.quiet,made)
                end
            end
            if play.at=='field' then
                local loc=field:K2_GetActorLocation()
                local pos={X=loc.X,Y=loc.Y,Z=loc.Z}
                local sm=StaticFindObject and StaticFindObject('/Script/Engine.StaticMeshComponent')
                if sm and field.K2_GetComponentsByClass then
                    for _,c in ipairs(R.values and R.values(field:K2_GetComponentsByClass(sm)) or {}) do
                        if R.valid(c) and c:IsVisible() and c.StaticMesh and c.StaticMesh:IsValid() then
                            local cl=c:K2_GetComponentLocation()
                            pos={X=cl.X,Y=cl.Y,Z=loc.Z}
                            break
                        end
                    end
                end
                put(play.target,pos,play.first and play.first.props,play.quiet,made)
            end
        end)
    end
    return P
end
