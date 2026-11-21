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
-- A field holds amount x pool things on distinct tiles: one too small takes fewer (the game would
-- look for free tiles for ever) and says so; one with no room at all is lengthened.
local function garlic(task,corner)
    local list={task,m(D.SIGN,2,0,-100)};if corner then list[#list+1]=corner end
    local out,warn=B.build(list,{})
    for _,e in ipairs(out) do if e.class=='B_GarlicField' then return e.props,warn end end
end
local props,warn=garlic(m(D.TASK,2,0,0),m(D.AREA,2,300,300))
assert(props.FieldWidth==2 and props.FieldLength==2 and props.FieldTargetAmount==4,'a 3x3 garlic field holds 4 (pool 2): '..props.FieldTargetAmount)
local said=false;for _,w in ipairs(warn) do if w:find('room for 4',1,true) then said=true end end
assert(said,'a field too small is reported')
props=garlic(m(D.TASK,2,0,0),m(D.AREA,2,10,10))
assert(props.FieldTargetAmount==1 and (props.FieldWidth+1)*(props.FieldLength+1)>=2,'a one-tile field is lengthened for one')
props=garlic(m(D.TASK,2,0,0,{0,0,4,0,0,0}),m(D.AREA,2,300,600))
assert(props.FieldWidth==3 and props.FieldLength==2,'a width set on the marker wins over the corner, the length comes from it')
props=garlic(m(D.TASK,2,0,0))
assert(props.FieldWidth==5 and props.FieldLength==5 and props.FieldTargetAmount==5,'no corner, no numbers: the game defaults')
for _,e in ipairs(B.build({m(D.TASK,4,0,0,{9,0,3,3,0,0}),m(D.SIGN,4,0,-100)},{})) do
    if e.class=='B_CookingField' then assert(next(e.props)==nil,'a field the game keeps (not editable) gets nothing from the marker') end
end
for _,t in ipairs(D.types(D.AREA)) do assert(t.id==15 or D.TASKS[t.id].edit,'area corners only for fields the game sizes from the map') end
local r=D.decode(D.encode({cat=D.SAB,type=6,p={1,2,3,4,5,6}}))
assert(r.cat==D.SAB and r.type==6 and r.p[3]==3,'marker record round trip')
print('PASS Imposturous build: fields, signs, meeting, sabotages, runes, cameras')
