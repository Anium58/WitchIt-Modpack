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
-- A guest builds from the host's markers; its own marker blocks are Map Markers' too.
session.role='client';writes=0
R.on=function() end
watches['imp.markers'](published['imp.markers'])
assert(writes==0,'A guest leaves its marker blocks to Map Markers')
print('PASS Imposturous marker blocks: Map Markers alone hides them')
