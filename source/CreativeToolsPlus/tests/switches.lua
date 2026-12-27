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
local C={CREATIVE_GS='GS',session=function() return session end,owns=function(s) return (s or session).role~='client' end}
StaticFindObject=function(p) return p end
-- (WorldKit, as switches.lua uses it: an object by its name, the ones deleted, the undo's part of a delete)
local level,gone,deleting,steps={},{},nil,{}
local WK={fullName=function(a) return a.name end,resolve=function(n) return level[n] end,gone=function(a) return gone[a]==true end,
    on_deleting=function(fn) deleting=fn end,undo={add=function(_,make) steps[#steps+1]=make() end}}
local links=dofile('candidate/anium/CreativeToolsPlus/Scripts/switches.lua')(R,C,WK,dofile('candidate/anium/CreativeToolsPlus/Scripts/copies.lua')(R,C))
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
-- Two levers and two plates in one point (copies not moved apart, TODO 404): each keeps its own number and links.
do
    local l1,l2,p1,p2=actor(500),actor(500),actor(500),actor(500)
    for i,a in ipairs({l1,l2,p1,p2}) do a.GetAddress=function() return 5000+i end end
    l1.TargetList=array({p1});l2.TargetList=array({p2});actors={l1,l2,p1,p2}
    local r={}
    for i=1,4 do r[i]={Id=0,Location={X=500,Y=0,Z=0},SwitchTargets=array({})} end
    store(nil,nil,out({}),out({}),out({}),out(r),out({}))
    local function targets(i) return table.concat(R.values(r[i].SwitchTargets),' ') end
    assert(targets(1)==tostring(r[3].Id) and targets(2)==tostring(r[4].Id) and targets(3)=='' and targets(4)=='','switches in one point keep each its own links: '..targets(1)..' / '..targets(2)..' / '..targets(3)..' / '..targets(4))
end
-- Copies (Anium 20.12: "when duplicating chain of levers / anything connected, it duplicates, but its all
-- disconnected"): linked among themselves as the originals, in their order, with the editor's own call - nothing else
-- of the level changed, so a player needs no mod.
do
    local SWITCH='/Game/Blueprints/StaticProps/Placeable/Utility/BP_Switch.BP_Switch_C'
    local n=1000
    local function thing(class,targets)
        n=n+1;local at=n
        return game.stub(class,{TargetList=class==SWITCH and array(targets or {}) or nil,GetAddress=function() return at end,IsA=function(_,c) return c==class end})
    end
    local function switch(targets) return thing(SWITCH,targets) end
    local function door() return thing('/Script/Engine.Actor') end
    local calls=0
    session.pc={AddTargetToSwitchServer=function(_,target,sw,before)
        calls=calls+1
        local list=array(before);list[#list+1]=target;sw.TargetList=list   -- (the game's AddTargetToSwitch)
    end}
    local function pairs_of(list) return {ForEach=function(_,fn) for _,p in ipairs(list) do fn({get=function() return p[1] end},{get=function() return p[2] end}) end end} end
    local d1,d2,far=door(),door(),door()
    local second=switch({d2});local first=switch({d1,second,far})
    local c1,c2,cd1,cd2=switch(),switch(),door(),door()
    logs={}
    hooks['GS:NotifyDuplicatedActors'](nil,pairs_of({{first,c1},{second,c2},{d1,cd1},{d2,cd2}}))
    assert(#c1.TargetList==2 and c1.TargetList[1]==cd1 and c1.TargetList[2]==c2 and #c2.TargetList==1 and c2.TargetList[1]==cd2,'the copies are linked as the originals, in order')
    assert(#first.TargetList==3 and first.TargetList[3]==far,'the originals keep theirs')
    assert(calls==3 and logs[1]=='Switch links: 3 links between the copies','each link by the game\'s own call, the log says it')
    local alone=switch();calls=0
    hooks['GS:NotifyDuplicatedActors'](nil,pairs_of({{first,alone}}))
    assert(calls==0 and #alone.TargetList==0,'a switch copied alone: no links, as in the game')
    session.role='client';hooks['GS:NotifyDuplicatedActors'](nil,pairs_of({{first,switch()},{second,switch()}}));session.role='host'
    assert(calls==0,'a guest changes nothing')
    -- (a level without switches: their class is not in memory)
    local find=StaticFindObject;StaticFindObject=function() return nil end;calls=0
    hooks['GS:NotifyDuplicatedActors'](nil,pairs_of({{d1,door()},{d2,door()}}));StaticFindObject=find
    assert(calls==0,'other objects copied: nothing to link')
    assert(links.targets(d1)==nil and #links.targets(first)==3,'what a switch is linked to')
end
-- Undo of a delete, and Replace (user 24.12): the game forgets a deleted object's links; they come back with it, or go
-- over to the object put in its place, each at its place in the switch's list.
do
    local SWITCH='/Game/Blueprints/StaticProps/Placeable/Utility/BP_Switch.BP_Switch_C'
    local n=2000
    local function put(name,class,targets)
        n=n+1;local at=n
        local a=game.stub(class,{name=name,TargetList=class==SWITCH and array(targets or {}) or nil,GetAddress=function() return at end,IsA=function(_,c) return c==class end})
        level[name]=a
        return a
    end
    local function switch(name,targets) return put(name,SWITCH,targets) end
    local function door(name) return put(name,'/Script/Engine.Actor') end
    local other=switch('Other')
    -- (the game's AddTargetToSwitch: a wall takes no link; a loop is looked for from SelectedSwitch)
    local function reaches(from,to)
        for _,t in ipairs(from.TargetList or {}) do if t==to or reaches(t,to) then return true end end
        return false
    end
    session.pc={SelectedSwitch=other,AddTargetToSwitchServer=function(self,target,sw,before)
        if target.name=='Wall' or target.TargetList and reaches(target,self.SelectedSwitch) then return end
        local list=array(before);list[#list+1]=target;sw.TargetList=list
    end}
    local function names(sw) local t={};for i,a in ipairs(sw.TargetList) do t[i]=a.name end;return table.concat(t,' ') end
    -- the game deletes: the object is gone, the switches forget it
    local function delete(list)
        steps={};deleting(list)
        for _,a in ipairs(list) do
            gone[a]=true
            for _,sw in ipairs(actors) do
                local left={};for _,t in ipairs(sw.TargetList) do if t~=a then left[#left+1]=t end end
                sw.TargetList=array(left)
            end
        end
    end
    local function again(name,made) level[name]=made end   -- (another object now goes by the name: WorldKit's resolve)
    local function undo() for i=#steps,1,-1 do steps[i](session.pc) end end
    local a,b,c=door('A'),door('B'),door('C')
    local second=switch('Second',{c});local first=switch('First',{a,second,b})
    actors={first,second,other}
    delete({b});assert(names(first)=='A Second' and #steps==1,'a door gone: the lever forgets it')
    again('B',door('B2'));undo()
    assert(names(first)=='A Second B2','undone: the door is linked again, in its place')
    delete({a});local lamp=door('Lamp');first.TargetList=array({second,level.B,lamp})
    first.TargetList=array({second,lamp})   -- (since then: a link made, one taken away by hand)
    again('A',door('A2'));undo()
    assert(names(first)=='A2 Second Lamp','what was linked and taken away since stays so: '..names(first))
    -- a chain deleted whole and undone
    first.TargetList=array({level.A,second,lamp});delete({first,second,c})
    local first2,second2,c2=switch('First2'),switch('Second2'),door('C2')
    again('First',first2);again('Second',second2);again('C',c2);actors={first2,second2,other};undo()
    assert(names(first2)=='A2 Second2 Lamp' and names(second2)=='C2','a chain comes back linked: '..names(first2)..' / '..names(second2))
    assert(session.pc.SelectedSwitch==other,'the editor\'s own selected switch stays')
    -- Replace: a lever for a lever, a door for a door, a wall for a door (the game links none), a crate for a lever
    local function replace(old,new) local kept=links.around({old});delete({old});again(old.name,new);actors={};for _,s in pairs(level) do if s.TargetList and not gone[s] then actors[#actors+1]=s end end;links.restore(kept) end
    local plate=switch('Plate');replace(second2,plate)
    assert(names(first2)=='A2 Plate Lamp' and names(plate)=='C2','a plate in a lever\'s place: driven by the same, drives the same: '..names(first2)..' / '..names(plate))
    local wall=door('Wall');replace(lamp,wall)
    assert(names(first2)=='A2 Plate','a wall in a lamp\'s place: the game links none')
    replace(plate,door('Crate'));assert(names(first2)=='A2 Crate','a crate in a plate\'s place has no links of its own')
    -- an object no switch is linked to: nothing of the undo's
    delete({door('Barrel')});assert(#steps==0,'no links: no part of the step')
    session.role='client';local before=names(first2);links.restore({{switch='First2',targets={{name='Barrel',back=true}}}});session.role='host'
    assert(names(first2)==before,'a guest links nothing')
    local find=StaticFindObject;StaticFindObject=function() return nil end;steps={};deleting({a});StaticFindObject=find
    assert(#steps==0,'a level without switches')
end
print('PASS switch links stored, and kept between copies, by undo and by Replace')
