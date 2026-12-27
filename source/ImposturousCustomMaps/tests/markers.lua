-- Imposturous's marker blocks in a match: Map Markers alone hides them and lets nothing meet them (review 11-22: this
-- mod hid them too, a second writer of the same block); the host here only keeps them relevant for late joiners.
local json=dofile('candidate/runtime-source/WitchItRuntime/Scripts/json.lua')
local D=dofile('candidate/anium/ImposturousCustomMaps/defs.lua')(json)
local game=dofile('review-tests/reflection/game.lua')
local events,watches,published={},{},{}
StaticFindObject=function() return {} end
NotifyOnNewObject=function() end
local writes=0
local function block(n)
    local a={n=n}
    function a:K2_GetActorLocation() return {X=n,Y=0,Z=0} end
    function a:K2_GetActorRotation() return {Yaw=0,Pitch=0,Roll=0} end
    function a:GetAddress() return n end
    function a:SetActorHiddenInGame() writes=writes+1 end
    function a:SetActorEnableCollision() writes=writes+1 end
    return game.stub('/Script/Engine.Actor',a)
end
local blocks={block(1),block(2)}
D.MM={markers=function() local out={};for _,a in ipairs(blocks) do out[#out+1]={actor=a,info={cat=D.MISC,type=1,p={0,0,0,0,0,0}}} end return out end}
local world=game.stub('/Script/Engine.World',{})
local gs=game.stub('/Game/Blueprints/Gamemodes/ImpostorMode/B_ImpostorGameState.B_ImpostorGameState_C',{GetWorld=function() return world end,HasAuthority=function() return true end})
local session={mode=D.ID,role='host',gs=gs}
local R={log=function() end,valid=function(v) return v end,on=function() end,find_all=function() return {} end,find=function() end,
    on_asset = function() return function() end end, native={}}
local hooks={post=function() end,pre=function() end,on=function(event,fn) events[event]=fn end}
local C={scoped=function() return hooks end,session=function() return session end,owns=function() return session.role~='client' end,starts=function() return {} end,
    on_session=function(fn) watches.session=fn end,
    net={publish=function(topic,value) published[topic]=value end,watch=function(topic,fn) watches[topic]=fn end}}
local B={build=function() return {},{},{runes=5} end}
dofile('candidate/anium/ImposturousCustomMaps/match.lua')(R,C,D,B)
-- (real runtime.lua event shape: NO info.host field - host authority comes from C.owns())
events.layout_loaded({world=world,layout_id='x.pl'})
assert(writes==0,'The host leaves its marker blocks\' hiding and collision to Map Markers')
assert(blocks[1].bAlwaysRelevant==true and blocks[2].bAlwaysRelevant==true,'The host keeps its marker blocks relevant for late joiners')
assert(#published['imp.markers']==2,'The markers go to the guests')
-- What the host spawns for the map stays with every guest however far its view is (the Q map looks from far above:
-- its buttons went grey, Anium 04.12, 26.12); what a machine makes for itself is its own.
do
    local made={}
    local function spawn(_,_,_,init) local a={};init(a);made[#made+1]=a;return a end
    R.native.spawn=spawn;R.native.spawn_local=function(...) return spawn(...) end
    local match=dofile('candidate/anium/ImposturousCustomMaps/match.lua')(R,C,D,B)
    match.object({class='B_SabotageDoor',x=0,y=0,z=0,host=true},world,nil,{})
    match.object({class='B_TaskStarter',x=0,y=0,z=0},world,nil,{})
    match.object({class='B_SabotageDoor',x=0,y=0,z=0,host=true},world,function() end,{})   -- (the editor's look)
    assert(made[1].bAlwaysRelevant==true and made[2].bAlwaysRelevant==nil and made[3].bAlwaysRelevant==nil,'the host\'s objects reach every guest always')
end
-- A guest builds from the host's markers; its own marker blocks are Map Markers' too.
session.role='client';writes=0
R.on=function() end
watches['imp.markers'](published['imp.markers'])
assert(writes==0,'A guest leaves its marker blocks to Map Markers')
-- A guest's monitor finds its camera as it is used, whichever of them came last (Anium 26.12: "camera doesnt work for
-- clients"): the pairing by number is the host's and does not replicate.
do
    local function placed(x) return {K2_GetActorLocation=function() return {X=x,Y=0,Z=0} end} end
    local camera,other,monitor=placed(5),placed(7),placed(9)
    R.find_all=function(path) return path:find('B_SpyCamera',1,true) and {other,camera} or {} end
    local uses={};hooks.pre=function(path,fn) uses[path]=fn end
    dofile('candidate/anium/ImposturousCustomMaps/match.lua')(R,C,D,B)
    watches['imp.markers']({{rec={cat=D.MISC,type=D.M.SECURITY_CAMERA,p={3}},x=5,y=0,z=0},{rec={cat=D.MISC,type=D.M.SECURITY_CAMERA,p={2}},x=7,y=0,z=0},
        {rec={cat=D.MISC,type=D.M.MONITOR,p={3}},x=9,y=0,z=0}})
    uses[D.class('B_SpyMonitor')..':Interact'](monitor)
    assert(monitor.MyCamera==camera,'the camera of its number')
    monitor.MyCamera=other
    uses[D.class('B_SpyMonitor')..':Interact'](monitor)
    assert(monitor.MyCamera==other,'the host\'s own pairing stays')
end
-- The portal reached the guest after its runes: they learn it as it begins play - by its parent's event, it has none of
-- its own (Anium 26.12: "clients dont see runes when they are not sus": a rune shows only while the portal it knows is on).
do
    local portal={HasAuthority=function() return false end}
    gs.HasAuthority=function() return false end
    local runes={};local come=false
    R.native.spawn_local=function(_,_,_,init) local a={};init(a);runes[#runes+1]=a;return a end
    R.find_all=function() return {} end;R.find=function(path) return come and path:find('B_SabotagePortal.',1,true) and portal or nil end
    local begins={};hooks.post=function(path,fn) begins[path]=fn end
    dofile('candidate/anium/ImposturousCustomMaps/match.lua')(R,C,D,{build=function() return {{class='B_SabotageSymbol',x=0,y=0,z=0,rune=true}},{},{runes=5} end})
    local found=StaticFindObject;StaticFindObject=function(path) return found(path) or {} end
    watches['imp.markers']({})
    assert(#runes==1 and runes[1].SabotagePortal==nil,'a rune before its portal')
    come=true;begins[D.class('B_SabotageActor')..':ReceiveBeginPlay'](portal)
    assert(runes[1].SabotagePortal==portal,'a rune knows the portal that came after it')
    StaticFindObject=found
end
-- The storm's crystals reached the guest before their storm: they learn it when it begins play (Anium 26.12: "clients
-- cant fix fog": the game lets a crystal be used only while the storm it knows is on).
do
    local crystal,storm={},{HasAuthority=function() return false end}
    gs.HasAuthority=function() return false end
    R.find_all=function(path) return path:find('B_SabotageStormCrystal',1,true) and {crystal} or {} end
    R.find=function(path) return path:find('B_SabotageStorm.',1,true) and storm or path:find('PostProcessVolume',1,true) and {} or nil end
    local begins={};hooks.post=function(path,fn) begins[path]=fn end
    dofile('candidate/anium/ImposturousCustomMaps/match.lua')(R,C,D,B)
    watches['imp.markers']({})
    crystal.SabotageStorm=nil
    begins[D.class('B_SabotageStorm')..':ReceiveBeginPlay'](storm)
    assert(crystal.SabotageStorm==storm,'a crystal knows the storm that came after it')
end
-- Every mesh of a block is a wall for the ghost and the names (Anium 26.12: "the roof in imposturous still has no
-- collision for camera (ghost)": a house keeps its body in a second mesh); a mesh of another type stays as it is.
do
    local function mesh(kind) return {kind=kind,GetCollisionObjectType=function(m) return m.kind end,SetCollisionObjectType=function(m,k) m.kind=k end} end
    local begins={};hooks.post=function(path,fn) begins[path]=fn end
    R.values=function(list) return list end
    dofile('candidate/anium/ImposturousCustomMaps/match.lua')(R,C,D,B)
    local roof,body,sign=mesh(1),mesh(1),mesh(14)
    begins['/Game/Blueprints/StaticProps/Placeable/BP_PlaceableStaticProp.BP_PlaceableStaticProp_C:ReceiveBeginPlay'](
        {StaticMesh=roof,K2_GetComponentsByClass=function() return {roof,body,sign} end})
    assert(roof.kind==0 and body.kind==0 and sign.kind==14,'a house is solid with its roof and its body')
end
print('PASS Imposturous marker blocks: Map Markers alone hides them')
