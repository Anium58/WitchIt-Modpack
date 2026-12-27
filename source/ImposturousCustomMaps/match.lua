-- Imposturous on a custom map. The host reads the markers once the layout is loaded, builds the
-- replicated actors and publishes the markers; every machine builds its own local actors from them.
-- State per world: nil (not built) -> built {markers, actors by role}. Nothing runs on a timer.
return function(R,C,D,B)
    local M={}
    local hooks=C.scoped(function(s) return s.mode==D.ID end)
    local IMP=D.IMP
    local BLOCKS='/Game/Blueprints/StaticProps/Placeable/BP_PlaceableStaticProp.BP_PlaceableStaticProp_C'
    local STATE=IMP..'B_ImpostorGameState.B_ImpostorGameState_C'
    local system=StaticFindObject('/Script/Engine.Default__KismetSystemLibrary')
    local built
    local function log(fmt,...) R.log('Imposturous',fmt,...) end
    local function imposturous() return C.session().mode==D.ID end

    -- Markers: blocks carrying an `anium.imp` record.
    function M.markers()
        local out={}
        for _,row in ipairs(D.MM.markers(D.ID)) do
            local a,rec=row.actor,row.info
            do
                local l,o=a:K2_GetActorLocation(),a:K2_GetActorRotation()
                out[#out+1]={actor=a,key=a:GetAddress(),rec=rec,x=l.X,y=l.Y,z=l.Z,yaw=o.Yaw,pitch=o.Pitch,roll=o.Roll}
            end
        end
        return out
    end
    local function starts()
        local out={}
        for _,team in ipairs({'hunter','witch'}) do
            for _,a in ipairs(C.starts(team)) do out[#out+1]=a:K2_GetActorLocation() end
        end
        return out
    end
    -- Marker blocks are placeholders: Map Markers hides them and lets nothing meet them, on every machine (its
    -- kinds here are never shown in a match - review 11-22: this mod hid them too). The host only keeps them
    -- relevant, so late joiners still get them.
    local function relevant(markers)
        for _,m in ipairs(markers) do m.actor.bAlwaysRelevant=true end
    end
    -- Lift a spawned actor so the bottom of its mesh rests on the marker point.
    local function lift(actor,component,floor)
        local origin,extent,radius={},{},{}
        system:GetComponentBounds(actor[component],origin,extent,radius)
        local dz=floor-(origin.Z-extent.Z)
        if math.abs(dz)>1 and math.abs(dz)<3000 then
            local l=actor:K2_GetActorLocation()
            actor:K2_SetActorLocation({X=l.X,Y=l.Y,Z=l.Z+dz},false,{},true)
        end
    end

    -- The map picture renders only the level: nothing animated (players, their clothes and weapons, the models of the
    -- win screen and the vote-out - live VM2 04.12: a player's clothes, separate actors, stood on the picture; Anium
    -- took it for a stale picture of himself), no pawn or what is attached to it, no text, hidden markers, or the
    -- blocks and props the map leaves out (map.lua: whose bottom is above the map camera's or a map cutout's
    -- height - roofs, ceilings; a wall that starts below it stays whole).
    local function showOnly(capture,rules)
        local skip={}
        -- (an actor left out with what is attached to it: a hat is a static mesh on the head's actor)
        local function leave(actor)
            skip[actor:GetAddress()]=true
            local attached={};actor:GetAttachedActors(attached,true,true)
            for _,a in ipairs(attached) do a=a.get and a:get() or a;skip[a:GetAddress()]=true end
        end
        for _,p in ipairs(R.find_all('/Script/Engine.Pawn')) do leave(p) end
        for _,c in ipairs(R.find_all('/Script/Engine.SkeletalMeshComponent')) do
            local owner=c:GetOwner()
            if R.valid(owner) and not skip[owner:GetAddress()] then leave(owner) end
        end
        for _,a in ipairs(R.find_all('/Script/Engine.TextRenderActor')) do skip[a:GetAddress()]=true end
        local cut=B.map.any(rules)
        local function out(a)
            local origin,extent={},{}
            a:GetActorBounds(false,origin,extent,false)
            return B.map.hidden(rules,origin,extent)
        end
        local list={}
        for _,a in ipairs(R.find_all('/Script/Engine.Actor')) do
            if not skip[a:GetAddress()] and not a.bHidden and not (cut and B.map.cuttable(a) and out(a)) then
                list[#list+1]=a
            end
        end
        capture.ShowOnlyActors=list
        capture.PrimitiveRenderMode=2
        log('Map picture: %d level actors (left out: %d animated or players)',#list,(function() local n=0;for _ in pairs(skip) do n=n+1 end;return n end)())
    end
    -- The sabotage screen stretches the picture over the whole screen and puts the buttons where the camera
    -- sees the objects on this screen (WB_SabotageScreen: ProjectWorldToScreen). The game's view keeps the
    -- height of the field of view (the engine's default: FOV 40 is across a 16:9 screen; a wider screen sees
    -- more on the sides), the picture is 1920x1080 at FOV 40 across (B_SabotageCamera): on a screen of another
    -- shape the buttons stood off their objects (Anium 04.12; VM2 09.12, 2544x1226: two doors' buttons 264 px
    -- apart, their spots on the picture 309). The picture takes the screen's shape and the view's width.
    local rendering=StaticFindObject('/Script/Engine.Default__KismetRenderingLibrary')
    local layout=StaticFindObject('/Script/UMG.Default__WidgetLayoutLibrary')
    local function screenShape(capture)
        local target,pc=capture.TextureTarget,C.session().pc
        if not R.valid(target) or not R.valid(pc) then return end
        local view=layout:GetViewportSize(pc)
        if view.X<1 or view.Y<1 then return end
        local aspect=view.X/view.Y
        local height=math.floor(1920/aspect+0.5)
        if target.SizeX~=1920 or target.SizeY~=height then rendering:ResizeRenderTarget2D(target,1920,height) end
        capture.FOVAngle=math.deg(2*math.atan(math.tan(math.rad(D.MAP_FOV/2))*aspect/(16/9)))
    end
    local function picture(camera)
        local capture=camera.actor.SceneCaptureComponent2D
        screenShape(capture)
        showOnly(capture,camera.entry.map)
        capture:CaptureScene()
    end

    -- A guest's monitors and cameras come without their pairing (the host's): a monitor finds its camera by the markers'
    -- numbers as it is used - either may have come last, and a camera's class tells nothing as it begins play (Anium
    -- 26.12: "camera doesnt work for clients"; two players, 27.12: no camera at the guest's monitor).
    local function cameraOf(monitor)
        local function near(actor,m) local l=actor:K2_GetActorLocation();return math.abs(l.X-m.x)<1 and math.abs(l.Y-m.y)<1 end
        local number
        for _,m in ipairs(built.markers) do
            if m.rec.cat==D.MISC and m.rec.type==D.M.MONITOR and near(monitor,m) then number=m.rec.p[1] end
        end
        for _,m in ipairs(built.markers) do
            if m.rec.cat==D.MISC and m.rec.type==D.M.SECURITY_CAMERA and m.rec.p[1]==number then
                for _,camera in ipairs(R.find_all(D.class('B_SpyCamera'))) do if near(camera,m) then return camera end end
            end
        end
    end
    hooks.pre(D.class('B_SpyMonitor')..':Interact',function(monitor)
        if built and not R.valid(monitor.MyCamera) then monitor.MyCamera=cameraOf(monitor) end
    end)
    -- One entry's actor: its properties set before it starts, resting on its point, a sign's picture.
    -- init(actor) runs before it starts too (the editor's look: not replicated); class: the loaded
    -- class (the path is loaded now otherwise). The match's replicated actors are the host's; every
    -- other is this machine's own (a guest's too, which cannot spawn the match's).
    function M.object(e,world,init,class)
        local placement={X=e.x,Y=e.y,Z=e.z,Yaw=e.yaw or 0,Pitch=e.pitch or 0,Roll=e.roll or 0,
            ScaleX=e.scale or 1,ScaleY=e.scale or 1,ScaleZ=e.scale or 1}
        local spawn=e.host and not init and R.native.spawn or R.native.spawn_local
        local actor,why=spawn(class or D.class(e.class),world,placement,function(actor)
            for k,v in pairs(e.props or {}) do actor[k]=v end
            -- The map's own objects are there for every player wherever they look from, as those of the game's map are
            -- (part of its level). A guest's machine drops a spawned one 5 seconds after it is over 150 m from its view,
            -- and the Q map looks from far above: its buttons went grey, their objects gone (Anium 04.12, 26.12).
            if spawn==R.native.spawn then actor.bAlwaysRelevant=true end
            if init then init(actor) end
        end)
        if not actor then return nil,why end
        if e.lift then lift(actor,e.lift,e.z) end
        -- The sign's picture: the game loads it when asked; the sign gets it when it has come.
        if e.sign then
            R.on_asset(D.SIGN_MATERIALS[e.sign],function(picture) if R.valid(actor) then actor.Sphere:SetMaterial(0,picture) end end)
        end
        return actor
    end
    -- Build this machine's part of the map: host entries on the host only. The game loads the
    -- classes only when asked, and not while its level is still loading: the map is built at once
    -- with the classes it has, else when the others have come (loading: their waits, nil once
    -- built or the world ended).
    local loading
    local function spawn(markers,host,entries,info,classes)
        local world=C.session().gs:GetWorld()   -- (the match's: a joining guest's session may still name the menu's)
        local b={world=world,markers=markers,info=info,by={},cameras={},runes={},countdown={}}
        local missing={}
        for _,e in ipairs(entries) do
            if host or not e.host then
                if e.monitor then e.props=e.props or {};e.props.MyCamera=b.cameras[e.monitor] end
                local actor,why=M.object(e,world,nil,classes[D.class(e.class)])
                -- (one object the game cannot make is left out; the rest of the map is built)
                e.actor=actor
                if not actor then
                    log('could not spawn %s: %s',e.class,tostring(why))
                    missing[#missing+1]=e.class:match('([^/.]+)$') or e.class
                else
                    b.by[e.class]=b.by[e.class] or {};table.insert(b.by[e.class],actor)
                    if e.rune then b.runes[#b.runes+1]=actor end
                    if e.camera then b.cameras[e.camera]=actor end
                    if e.countdown then b.countdown[e.class..'_C']=e.countdown end
                    if e.map then
                        actor.Camera:SetProjectionMode(0);actor.Camera:SetFieldOfView(D.MAP_FOV)
                        actor.SceneCaptureComponent2D.ProjectionType=0;actor.SceneCaptureComponent2D.FOVAngle=D.MAP_FOV
                        b.map={actor=actor,entry=e}
                    end
                    if e.yeet then b.yeet=e.yeet end
                end
            end
        end
        loading,built=nil,b
        M.link()
        -- (the player sees what is missing, not only the log)
        if #missing>0 then
            R.packages.UIKit.message('Imposturous','Some objects of this map could not be created and are left out: '..table.concat(missing,', ')..'.')
        end
        log('Built %d markers as %s',#markers,host and 'host' or 'guest')
    end
    local function build(markers,host)
        local entries,warnings,info=B.build(markers,starts())
        for _,w in ipairs(warnings) do log('Map warning: %s',w) end
        local classes,left={},0
        for _,e in ipairs(entries) do
            local path=D.class(e.class)
            if (host or not e.host) and classes[path]==nil then
                classes[path]=R.valid(StaticFindObject(path)) or false
                if not classes[path] then left=left+1 end
            end
        end
        if left==0 then spawn(markers,host,entries,info,classes);return end
        loading={}
        for path,class in pairs(classes) do
            if not class then
                loading[#loading+1]=R.on_asset(path,function(loaded)
                    classes[path]=loaded;left=left-1
                    if left==0 then spawn(markers,host,entries,info,classes) end
                end)
            end
        end
    end

    -- Links the game makes in BeginPlay, before our actors existed. Each is set once, to the actors built here.
    function M.link()
        local b=built;if not b then return end
        local gs=C.session().gs
        local function one(class) return (b.by[class] or {})[1] or R.find(D.class(class)) end
        local storm,bomb,portal=one('B_SabotageStorm'),one('B_SabotageBomb'),one('B_SabotagePortal')
        if gs:HasAuthority() then
            M.sabotages()
            if storm then storm.StormCrystals=b.by.B_SabotageStormCrystal or {} end
            if bomb then bomb.Cauldrons=b.by.B_SabotageBombCauldron or {} end
            local vote=(b.by.B_VoteStarterSpawnPoint or {})[1]
            if vote then gs.VoteStarterSpawnPoint=vote end
            -- The game makes a 5-rune code; the portal marker may ask for another length.
            if b.info.runes~=5 then
                local code={};for i=1,b.info.runes do code[i]=math.random(0,8) end
                C.replicate(gs,'SabotageCode',code,49)
            end
            -- Player names show up to 20 m, as unmodded players see them.
            gs.PlayerNameVisibleDistance=2000.0
        end
        if storm then
            -- (a crystal can be used only while the storm it knows is on: the guests' too, whose crystals may come first)
            for _,c in ipairs(R.find_all(D.class('B_SabotageStormCrystal'))) do c.SabotageStorm=storm end
            local pp=R.find('/Script/Engine.PostProcessVolume')
            if not pp then pp=R.native.spawn_local('/Script/Engine.PostProcessVolume',b.world,{X=0,Y=0,Z=0},function(a) a.bUnbound=true end) end
            storm.PostProcessVolume=pp
        end
        if portal then for _,rune in ipairs(b.runes) do rune.SabotagePortal=portal end end
        for _,widget in ipairs(R.find_all('/Game/UserInterface/ImpostorMode/WB_ImpostorHUD.WB_ImpostorHUD_C')) do M.hud(widget) end
    end
    -- The game's sabotage manager lists this map's sabotages. It exists once the match starts.
    function M.sabotages()
        local manager=C.session().gs.SabotageManager
        if not built or not R.valid(manager) then return end
        local list={}
        for _,c in ipairs({'B_SabotageDoor','B_SabotageStorm','B_SabotagePortal','B_SabotageBomb'}) do
            for _,a in ipairs(built.by[c] or {}) do list[#list+1]=a end
        end
        manager.Sabotages=list
    end
    hooks.post(IMP..'B_ImpostorGameMode.B_ImpostorGameMode_C:HandleStartMatch',function() M.sabotages() end)
    -- HUD widgets keep the bomb and the portal they found when they were made.
    function M.hud(widget)
        local bomb,portal=R.find(D.class('B_SabotageBomb')),R.find(D.class('B_SabotagePortal'))
        if bomb then widget.SabotageBomb=bomb end
        if portal then widget.SabotagePortal=portal end
    end

    -- The host builds on the layout's load (MapKit puts the game's layout picker into a level that has none).
    hooks.on('layout_loaded',function()
        if not C.owns() then return end
        local markers=M.markers()
        if #markers==0 then return end
        relevant(markers)
        build(markers,true)
        local wire={}
        for i,m in ipairs(markers) do wire[i]={rec=m.rec,x=m.x,y=m.y,z=m.z,yaw=m.yaw,pitch=m.pitch,roll=m.roll} end
        C.net.publish('imp.markers',wire)
    end)
    -- A guest: the host's markers arrive once, maybe before the guest knows the match is
    -- Imposturous: it builds when it has both.
    local wire
    local function guest()
        if C.session().role~='client' or not wire or built or loading or not imposturous() then return end
        build(wire,false)
    end
    C.net.watch('imp.markers',function(value) wire=value;guest() end)
    C.on_session(guest)
    -- Replicated actors reach a guest before or after its build: link each as it begins play too. (B_SabotageActor's event
    -- is the portal's, which has none of its own: the runes of a guest never knew their portal and stayed unseen - Anium
    -- 26.12, two players 27.12.)
    for _,c in ipairs({'B_SabotageActor','B_SabotageStorm','B_SabotageBomb'}) do
        hooks.post(D.class(c)..':ReceiveBeginPlay',function(actor) if built and not actor:HasAuthority() then M.link() end end)
    end
    hooks.post('/Game/UserInterface/ImpostorMode/WB_ImpostorHUD.WB_ImpostorHUD_C:Construct',function(w) if built then M.hud(w) end end)
    -- A sabotage button on the Q map: the screen centres its slot on the object (alignment 0.5), but the slot keeps
    -- the canvas' default 100x30 while the button inside sits at 15,15 and is 110 wide (WB_SabotageEntry) - the
    -- button stood right of and below its object (Anium 04.12, a 16:9 screen; VM2 09.12: two doors' buttons 17 px
    -- right of their projected spots = 20 x 0.75 x screen scale). A 140x140 slot has the button in its middle.
    hooks.post('/Game/UserInterface/ImpostorMode/WB_SabotageEntry.WB_SabotageEntry_C:Construct',function(w)
        if built and R.valid(w.Slot) and w.Slot:IsA('/Script/UMG.CanvasPanelSlot') then w.Slot:SetSize({X=140,Y=140}) end
    end)
    -- Bomb and portal countdowns: the game sets ExplodeTime inside Sabotage().
    for _,c in ipairs({'B_SabotageBomb','B_SabotagePortal'}) do
        hooks.post(D.class(c)..':Sabotage',function(a)
            local t=built and built.countdown[c..'_C']
            if t and a:HasAuthority() then a.ExplodeTime=t end
        end)
    end
    -- The map picture: the camera takes it itself a moment after it begins play (CaptureScene after a
    -- delay); just before, it is told to see the level only. Again at the team reveal, when every task
    -- object exists.
    local retaking=false
    hooks.pre('/Script/Engine.SceneCaptureComponent2D:CaptureScene',function(capture)
        if retaking or not built or not built.map or not R.valid(built.map.actor) then return end
        if capture:GetOwner():GetAddress()==built.map.actor:GetAddress() then
            screenShape(capture)
            showOnly(capture,built.map.entry.map)
        end
    end)
    hooks.post(STATE..':ShowTeamCamera',function()
        if not (built and built.map and R.valid(built.map.actor)) then return end
        retaking=true;R.finally(picture,function() retaking=false end,built.map)
    end)
    -- Creative blocks are WorldDynamic, which the check of the names over heads looks through and the ghost flies
    -- through; on a custom Imposturous map they are walls like those of the original map (local, nothing replicates).
    -- All of a block's meshes: a house has its body, roof or beams in further ones (Anium 26.12: "the roof in
    -- imposturous still has no collision for camera (ghost) and some houses the body").
    local MESH=StaticFindObject('/Script/Engine.StaticMeshComponent')
    hooks.post(BLOCKS..':ReceiveBeginPlay',function(block)
        for _,mesh in ipairs(R.values(block:K2_GetComponentsByClass(MESH))) do
            if mesh:GetCollisionObjectType()==1 then mesh:SetCollisionObjectType(0) end
        end
    end)
    -- A monitor lights up only when someone steps into its zone while the round runs; a player already
    -- standing there when the monitors switch on gets the light too.
    hooks.post(D.class('B_SpyMonitor')..':Activated',function(monitor)
        local pawn=C.session().pc and C.session().pc.Pawn
        if not built or monitor.Highlighted or not R.valid(pawn) or not monitor.Highlight:IsOverlappingActor(pawn) then return end
        StaticFindObject('/Game/Blueprints/Player/Libraries/B_WitchHuntFunctionLibrary.Default__B_WitchHuntFunctionLibrary_C'):SetHighlightChannel(monitor.SM_SpyGlasses,0,monitor)
        StaticFindObject('/Game/Blueprints/Props/Libraries/B_StaticMeshPropLibrary.Default__B_StaticMeshPropLibrary_C'):SetStaticMeshHighlight(monitor.SM_SpyGlasses,true,monitor)
        monitor.Highlighted=true
    end)
    -- Vote-out: B_VoteOutSequence plays the level sequence made for WinterDreamImposter, bound there to that
    -- level's actors. Move the whole animation (transform origin) so its first frame stands on the vote-out
    -- marker, and bind the model to this map's vote-out actor. Local animation: every machine does it.
    local function guid(g) return {A=g.A,B=g.B,C=g.C,D=g.D} end
    local function voteOut(lsa)
        if not built or not built.yeet or not R.valid(lsa) then return end
        local asset=lsa.LevelSequenceAsset
        if not R.valid(asset) or not asset:GetFullName():find('VotedOut',1,true) then return end
        local actor=(built.by.B_VoteOutSequence or {})[1] or R.find(D.class('B_VoteOutSequence'))
        if not actor then return end
        local m=built.yeet
        actor:K2_TeleportTo({X=m.x,Y=m.y,Z=m.z},{Pitch=0,Yaw=m.yaw,Roll=0})
        local f=D.yeet_origin(m);local d=math.rad(f.d)
        lsa.bOverrideInstanceData=true
        lsa.DefaultInstanceData.TransformOrigin={Rotation={X=0,Y=0,Z=math.sin(d/2),W=math.cos(d/2)},
            Translation={X=f.tx,Y=f.ty,Z=f.tz},Scale3D={X=1,Y=1,Z=1}}
        -- The model is the master sequence's 'B_VoteOutSequence' (the cooked game keeps no compiled
        -- hierarchy to reach sub-sequences by: the master's own bindings are all there is).
        local bound=0
        asset.MovieScene.Possessables:ForEach(function(_,value)
            local p=value:get();local name=p.Name:ToString():lower();local parent=p.ParentGuid
            local child=parent.A~=0 or parent.B~=0 or parent.C~=0 or parent.D~=0
            if not child and (name:find('voteout') or name:find('sequence') and not name:find('camera')) then
                lsa:SetBinding({Guid=guid(p.Guid),SequenceID=0,ResolveParentIndex=0},{actor},false)
                bound=bound+1
            end
        end)
        -- Without a binding change the player never re-reads the new origin.
        if bound==0 then lsa:ResetBindings() end
    end
    NotifyOnNewObject('/Script/LevelSequence.LevelSequenceActor',function(lsa)
        -- The sequence asset is set right after the actor is made.
        R.next_frame(function() if imposturous() then voteOut(lsa) end end)
    end)
    R.on('world_end',function()
        for _,cancel in ipairs(loading or {}) do cancel() end
        loading,built,wire=nil,nil,nil
    end)
    function M.built() return built end
    M.starts=starts
    -- The hunter spawns: {x,y,yaw}.
    function M.spawns()
        local out={}
        for _,a in ipairs(C.starts('hunter')) do
            local l=a:K2_GetActorLocation()
            out[#out+1]={x=l.X,y=l.Y,yaw=a:K2_GetActorRotation().Yaw}
        end
        return out
    end
    return M
end
