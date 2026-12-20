-- Switch links (Creative Tools' switches.lua): as the game stores a Creative map, each switch gets the next number
-- after every other object's and its live links to other switches; links it has keep; on a vanilla server too (the
-- map plays without the mod, user 19.12), not on a guest (the host stores the map). (Live 11-17: lever 1 -> lever 2 saved as ids 1, 2 and targets {2}, back after loading.)
local game=dofile('review-tests/reflection/game.lua')
local hooks,logs={},{}
local function array(items)
    local a={}
    for i,v in ipairs(items) do a[i]=v end
    function a:ForEach(fn) for i,v in ipairs(self) do fn(i,{get=function() return v end}) end end
    function a:GetArrayNum() return #self end
    return a
end
local function out(items) local a=array(items);return {get=function() return a end} end
local actors={}
local R={post=function(p,fn) hooks[p]=fn end,valid=function(v) return v end,find_all=function() return actors end,
    values=function(a) local t={};for i,v in ipairs(a) do t[i]=v end;return t end,
    log=function(_,fmt,...) logs[#logs+1]=string.format(fmt,...) end}
local session={is_creative=true,mode='creative',role='host'}
local C={session=function() return session end,owns=function(s) return s.role~='client' end}
dofile('candidate/anium/CreativeToolsPlus/Scripts/switches.lua')(R,C)
local store=hooks['/Game/Blueprints/Match/BFL_MapLayoutLoading.BFL_MapLayoutLoading_C:StoreMapLayout']

local function actor(x,targets)
    local a={TargetList=array(targets or {})}
    function a:K2_GetActorLocation() return {X=x,Y=0,Z=0} end
    function a:GetAddress() return x end
    return game.stub('/Game/Blueprints/StaticProps/Placeable/Utility/BP_Switch.BP_Switch_C',a)
end
local lever2=actor(200)
local lever1=actor(100,{lever2,game.stub('/Script/Engine.Actor',{GetAddress=function() return 'door' end})})
actors={lever1,lever2}
-- (as the game stores them: id 0, a link to a door (id 4) kept, none to the other switch)
local s1={Id=0,Location={X=100,Y=0,Z=0},SwitchTargets=array({4})}
local s2={Id=0,Location={X=200,Y=0,Z=0},SwitchTargets=array({})}
store(nil,nil,out({{Id=3}}),out({{Id=4}}),out({{Id=5}}),out({s1,s2}),out({{Id=6}}))
assert(s1.Id==7 and s2.Id==8,'switches are numbered after every other object')
assert(#s1.SwitchTargets==2 and s1.SwitchTargets[1]==8 and s1.SwitchTargets[2]==4 and #s2.SwitchTargets==0,'the link to the other switch is kept in its place (first, as in the live list), the door link stays')
assert(logs[1]=='Switch links: stored 2 switches, 1 switch links','the log says it')
-- Stored again (the game builds the records anew): with no other objects the switches start at 0.
s1={Id=0,Location={X=100,Y=0,Z=0},SwitchTargets=array({})};s2={Id=0,Location={X=200,Y=0,Z=0},SwitchTargets=array({})}
store(nil,nil,out({}),out({}),out({}),out({s1,s2}),out({}))
assert(s1.Id==0 and s2.Id==1 and #s1.SwitchTargets==1 and s1.SwitchTargets[1]==1,'numbers from 0, the link once')
session.is_vanilla_session=true;logs={};store(nil,nil,out({}),out({}),out({}),out({s1}),out({}))
assert(#logs==1,'a vanilla server stores the links too')
session.role='client';logs={};store(nil,nil,out({}),out({}),out({}),out({s1}),out({}))
assert(#logs==0,'a guest stores nothing')
-- The live order kept: door A, switch, door B -> the game's ids {A, B} become {A, switch, B}.
session.role='host'
do
    local sw2=actor(300)
    local door=function(a) return game.stub('/Script/Engine.Actor',{GetAddress=function() return a end}) end
    local lever=actor(400,{door('a'),sw2,door('b')})
    actors={lever,sw2}
    local r1={Id=0,Location={X=400,Y=0,Z=0},SwitchTargets=array({5,6})}
    local r2={Id=0,Location={X=300,Y=0,Z=0},SwitchTargets=array({})}
    store(nil,nil,out({{Id=5},{Id=6}}),out({}),out({}),out({r1,r2}),out({}))
    assert(r1.SwitchTargets[1]==5 and r1.SwitchTargets[2]==r2.Id and r1.SwitchTargets[3]==6,'a switch target keeps its place between the others')
end
print('PASS switch links stored')
