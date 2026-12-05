-- From markers to the Imposturous actors: which, where, and on which machine.
local dir='candidate/anium/ImposturousCustomMaps/'
local json=dofile('candidate/runtime-source/WitchItRuntime/Scripts/json.lua')
local D=dofile(dir..'defs.lua')(json)
local B=dofile(dir..'build.lua')(D)
local function m(cat,typ,x,y,p) return {rec={cat=cat,type=typ,p=p or {0,0,0,0,0,0}},x=x,y=y,z=0,yaw=0,pitch=0,roll=0} end
local markers={m(D.TASK,2,0,0,{4,0,0,0,0,0}),m(D.SIGN,2,100,0),m(D.SIGN,3,200,0),m(D.MISC,1,500,500),
    m(D.SAB,2,0,900),m(D.SAB,3,50,900),m(D.SAB,6,0,1000,{0,0,7,0,0,0}),m(D.SAB,4,0,1100),m(D.SAB,5,0,1200),
    m(D.MISC,7,300,300,{2,0,0,0,0,0}),m(D.MISC,8,310,300,{2,0,0,0,0,0})}
local entries,warnings,info=B.build(markers,{})
local by={}
for _,e in ipairs(entries) do by[e.class]=by[e.class] or {};table.insert(by[e.class],e) end
assert(#by.B_GarlicField==1 and by.B_GarlicField[1].host and by.B_GarlicField[1].props.FieldTargetAmount==4,'task field on the host, amount from the marker')
assert(#by.B_TaskStarter==1 and by.B_TaskStarter[1].sign==2 and not by.B_TaskStarter[1].host,'a sign only for a task that exists, on every machine')
assert(#by.B_MeetingStarter==1 and by.B_VoteStarterSpawnPoint[1].z==-3,'meeting table: scrolls 3 cm above the marker')
assert(by.B_SabotageStorm[1].host and #by.B_SabotageStormCrystal==1,'storm and crystal on the host')
assert(info.runes==7 and #by.B_SabotageSymbol==7+9,'rune code length from the portal marker, plus the 3x3 pad')
assert(by.B_SpyCamera[1].camera==2 and by.B_SpyMonitor[1].monitor==2,'camera and monitor paired by number')
assert(by.B_SabotageCamera and by.B_SabotageCamera[1].map,'a map camera for the Q map')
local sawSign=false;for _,w in ipairs(warnings) do if w:find('sign without a task',1,true) then sawSign=true end end
assert(sawSign,'a sign without its task is reported')
-- Duplicates (Anium 04.12): a second meeting table is left out and said; two security cameras of one number too.
local _,dup=B.build({m(D.MISC,1,0,0),m(D.MISC,1,900,0),m(D.MISC,7,0,0,{3,0,0,0,0,0}),m(D.MISC,7,50,0,{3,0,0,0,0,0}),m(D.MISC,7,99,0,{4,0,0,0,0,0})},{})
local said={}
for _,w in ipairs(dup) do said[#said+1]=w end
local text=table.concat(said,' | ')
assert(text:find('Meeting table: several markers',1,true),'two meeting tables are reported: '..text)
assert(select(2,text:gsub('security camera 3: several',''))==1 and not text:find('security camera 4: several',1,true),'one camera number twice is reported once')
assert(not select(2,B.build(markers,{}))[2] or not table.concat(select(2,B.build(markers,{})),' '):find('several markers',1,true),'a map with one of each says nothing of duplicates')
-- A field holds amount x pool things on distinct tiles: one too small takes fewer (the game would
-- look for free tiles for ever) and says so; one with no room at all is lengthened.
local function garlic(task)
    local out,warn=B.build({task,m(D.SIGN,2,0,-100)},{})
    for _,e in ipairs(out) do if e.class=='B_GarlicField' then return e.props,warn end end
end
local props,warn=garlic(m(D.TASK,2,0,0,{0,0,3,3,0,0}))
assert(props.FieldWidth==2 and props.FieldLength==2 and props.FieldTargetAmount==4,'a 3x3 garlic field holds 4 (pool 2): '..props.FieldTargetAmount)
local said=false;for _,w in ipairs(warn) do if w:find('room for 4',1,true) then said=true end end
assert(said,'a field too small is reported')
props=garlic(m(D.TASK,2,0,0,{0,0,1,1,0,0}))
assert(props.FieldTargetAmount==1 and (props.FieldWidth+1)*(props.FieldLength+1)>=2,'a one-tile field is lengthened for one')
props=garlic(m(D.TASK,2,0,0))
assert(props.FieldWidth==5 and props.FieldLength==5 and props.FieldTargetAmount==5,'no numbers: the game defaults')
for _,e in ipairs(B.build({m(D.TASK,4,0,0,{9,0,3,3,0,0}),m(D.SIGN,4,0,-100)},{})) do
    if e.class=='B_CookingField' then assert(next(e.props)==nil,'a field the game keeps (not editable) gets nothing from the marker') end
end
-- Task areas are gone (Anium 22.11): a field's size is its numbers; the carry item's spot is a Tasks marker.
assert(D.CATEGORIES[3]==nil and D.decode(json.encode({cat=3,type=2,p={}}))==nil,'no task area category')
for _,c in ipairs(D.CATEGORY_IDS) do assert(D.CATEGORIES[c],'every category has its name') end
assert(D.CATEGORIES[D.MISC]=='Miscellaneous','the misc category is called Miscellaneous')
assert(D.type(D.TASK,D.CARRY_SPOT).name=='Carry valuables - item spot','the item spot is a Tasks type')
local out,carryWarn=B.build({m(D.TASK,D.CARRY,0,0),m(D.SIGN,D.CARRY,0,-100),m(D.TASK,D.CARRY_SPOT,500,600)},{})
for _,e in ipairs(out) do if e.class=='B_CarryField' then assert(e.props.StartPoint.X==500 and e.props.StartPoint.Y==600,'the item lies at its spot') end end
for _,w in ipairs(carryWarn) do assert(not w:find('item spot',1,true),'a spot marker in Tasks counts: '..w) end
local spot=B.one(m(D.TASK,D.CARRY_SPOT,1,2),{})[1]
assert(spot.class=='B_CarryStartInteractionActor' and spot.lift and not spot.host,'the editor shows the item at its spot')
assert(D.class('B_CarryStartInteractionActor'):find('/Tasks/TaskTargets/',1,true),'the item is a task target class')
-- Rotten food lays out its own dishes (no tiles): no tile preview
assert(not D.TASKS[7].t and not D.TASKS[7].play,'rotten food has no tiles')
for id,td in pairs(D.TASKS) do assert((td.t~=nil)==(td.play~=nil),'a tile task says what is on its tiles: '..td.name) end
local r=D.decode(D.encode({cat=D.SAB,type=6,p={1,2,3,4,5,6}}))
assert(r.cat==D.SAB and r.type==6 and r.p[3]==3,'marker record round trip')
print('PASS Imposturous build: fields, signs, meeting, sabotages, runes, cameras')
