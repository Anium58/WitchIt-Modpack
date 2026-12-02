-- A tile task in the editor as a hunter sees it while doing it (Anium 22.11): what stands on each tile, on the
-- field's own tiles (the pumpkin ghost's upright), and the things the targets would make of their own.
local json=dofile('candidate/runtime-source/WitchItRuntime/Scripts/json.lua')
local D=dofile('candidate/anium/ImposturousCustomMaps/defs.lua')(json)
local game=dofile('review-tests/reflection/game.lua')
local spawned={}
-- The task classes the preview makes (the game's Blueprints under ImpostorMode/Tasks).
local FIELD={B_PumpkinGhostField='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskFields/B_PumpkinGhostField.B_PumpkinGhostField_C',
    B_ChickenFeedField='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskFields/B_ChickenFeedField.B_ChickenFeedField_C',
    B_RottenEggField='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskFields/B_RottenEggField.B_RottenEggField_C',
    B_ShootingRangeField='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskFields/B_ShootingRangeField.B_ShootingRangeField_C'}
local GHOST='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskTargets/B_PumpkinGhostShootActor.B_PumpkinGhostShootActor_C'
local BOWL='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskTargets/B_ChickenFeedInteractionActor.B_ChickenFeedInteractionActor_C'
local DOUBLE='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskDummies/B_ChickenFeedDoubleDummy.B_ChickenFeedDoubleDummy_C'
local CHICKEN='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskDummies/B_ChickenFeedChickenDummy.B_ChickenFeedChickenDummy_C'
local NEST='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskTargets/B_RottenEggInteractionActor.B_RottenEggInteractionActor_C'
local EGG='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskDummies/B_RottenEggDummy.B_RottenEggDummy_C'
local HEN='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskDummies/B_RottenEggChickenDummy.B_RottenEggChickenDummy_C'
local BOARD='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskTargets/B_ShootingRangeShootActor.B_ShootingRangeShootActor_C'
local DUMMY_BOARD='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskDummies/B_ShootingRangeDummy.B_ShootingRangeDummy_C'
local match={object=function(e,world,init,class)
    local a={class=class,e=e,props={}}
    local path=type(class)=='table' and class.path or class:gsub('^CLASS:','')
    -- (each class has what its Blueprint has: the bowl its chickens and their places, the nest its egg)
    if path==BOWL then a.TargetChickenAmount=2 end
    if path==NEST then a.HasDummyEgg=true end
    for k,v in pairs(e.props or {}) do a[k]=v end
    init(a)
    local function at(x,y,z) return game.stub('/Script/Engine.SceneComponent',{K2_GetComponentLocation=function() return {X=x,Y=y,Z=z} end}) end
    if path==BOWL then
        a.StaticMesh=at(0,0,7)
        for i,n in ipairs({'ChickenPlacementBox','ChickenPlacementBox1','ChickenPlacementBox2','ChickenPlacementBox3'}) do a[n]=at(e.x+i,e.y,99) end
    end
    a.DefaultSceneRoot=at(e.x,e.y,e.z+1)
    game.stub(path,a)
    spawned[#spawned+1]=a
    return a
end}
local idle={}
local R={valid=function(v) return v end,log=function() end,native={on_idle=function(fn) idle[#idle+1]=fn;return function() end end}}
local P=dofile('candidate/anium/ImposturousCustomMaps/play.lua')(R,D,match)

-- The plan: amount x pool tiles can hold a target, `amount` targets among them, dummies on the others.
local garlic=D.TASKS[2]
local rows=P.plan(garlic.play,{width=5,length=5,amount=5,pool=2,chance=1,tiles=false})
local targets,dummies=0,0
for _,r in ipairs(rows) do targets=targets+(r.target and 1 or 0);dummies=dummies+(r.dummy and 1 or 0) end
assert(targets==5 and dummies==36-10,'garlic: 5 targets, a dummy on each of the 26 tiles that cannot hold one: '..targets..' '..dummies)
-- Dummies at the field's rate.
rows=P.plan(D.TASKS[17].play,{width=8,length=8,amount=3,pool=4,chance=.2,tiles=false})
dummies=0;for _,r in ipairs(rows) do dummies=dummies+(r.dummy and 1 or 0) end
assert(dummies==math.floor((81-12)*.2+1e-9),'voodoo: a fifth of the free tiles get a dummy: '..dummies)
-- Anvil: 3 tile stands (crates), 0 tile targets (the single hammer stands above the anvil itself, not on the crates).
rows=P.plan(D.TASKS[12].play,{width=0,length=2,amount=3,pool=1,chance=1,tiles=true})
targets,dummies=0,0
for _,r in ipairs(rows) do targets=targets+(r.target and 1 or 0);dummies=dummies+(r.dummy and 1 or 0);assert(r.tile) end
assert(#rows==3 and targets==0 and dummies==0,'anvil: 3 crates, 0 crate hammers (single hammer is at the anvil)')
-- Shooting range (B_ShootingRangeTask.SpawnTargets): a stand on each tile, 2 targets, the task's dummy board on each other one.
rows=P.plan(D.TASKS[3].play,{width=1,length=5,amount=2,pool=1,chance=0,tiles=true})
targets,dummies=0,0
for _,r in ipairs(rows) do
    targets=targets+(r.target and 1 or 0);assert(r.tile)
    if r.dummy then dummies=dummies+1;assert(r.dummy=='B_ShootingRangeDummy' and not r.target,'a dummy board where no target is') end
end
assert(#rows==12 and targets==2 and dummies==10,'shooting range: 12 stands, 2 targets, 10 dummy boards: '..targets..' '..dummies)
-- Pumpkin ghost: a pumpkin on every tile but the ghost's.
rows=P.plan(D.TASKS[14].play,{width=3,length=2,amount=1,pool=1,chance=1,tiles=true})
dummies=0
for _,r in ipairs(rows) do dummies=dummies+(r.dummy and 1 or 0);if r.target then assert(r.target==1 and not r.dummy,'the ghost stands alone') end end
assert(#rows==12 and dummies==11,'pumpkin ghost: 11 pumpkins and the ghost')
-- Chicken feed: every other dummy the double one.
rows=P.plan(D.TASKS[5].play,{width=12,length=12,amount=3,pool=4,chance=1,tiles=false})
local double=0;for _,r in ipairs(rows) do if r.dummy=='B_ChickenFeedDoubleDummy' then double=double+1 end end
assert(double>0,'chicken feed: double dummies among them')
-- A huge field: at most P.MAX things.
local cut;rows,cut=P.plan(garlic.play,{width=40,length=40,amount=30,pool=2,chance=1,tiles=true})
local n=0;for _,r in ipairs(rows) do n=n+(r.tile and 1 or 0)+(r.dummy and 1 or 0)+(r.target and 1 or 0) end
assert(cut and n<=P.MAX,'a huge field shows at most '..P.MAX..' things')

-- Drawing: the tiles where the field's own function puts them (here upright: length goes up, as the pumpkin
-- ghost's), the outline in that plane, the ghost made with IsHealthy false, every thing with its own stream.
local TILE={path='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskFields/TaskTiles/B_PumpkinGhostTile.B_PumpkinGhostTile_C'}
local DUMMY={path='/Game/Blueprints/Gamemodes/ImpostorMode/Tasks/TaskDummies/B_PumpkinGhostDummy.B_PumpkinGhostDummy_C'}
local function field(td,w,l,amount,pool)
    local f={Width=w,Length=l,TargetAmount=amount,PoolSize=pool,DummyChance=1,HasFieldTiles=true,TileType=TILE,DummyType=DUMMY,updated=false}
    function f:UpdateFieldParameters() self.updated=true end
    function f:GetSpawnTransformByIndices(li,wi,out) out.Translation={X=1000,Y=wi*200,Z=li*200} end
    function f:K2_GetActorRotation() return {Yaw=0} end
    function f:GetWorld() return 'world' end
    return game.stub(FIELD[td.field],f)
end
local loads={}
local function look()
    local L={list={loads={}}}
    function L.spawn(make) return make(function(a) a.local_=true end) end
    function L.asset(path,ready) loads[#loads+1]=path;ready('CLASS:'..path) end
    return L
end
local edges={}
spawned={}
local f=field(D.TASKS[14],3,2,1,1)
P.draw(f,D.TASKS[14],look(),function(a,b) edges[#edges+1]={a,b} end)
assert(f.updated,'the field takes the map\'s numbers first, as in play')
assert(#edges==4,'the outline')
for _,e in ipairs(edges) do assert(e[1].X==1000 and e[2].X==1000,'the outline stands in the tiles\' upright plane') end
local zs={};for _,e in ipairs(edges) do zs[e[1].Z]=true;zs[e[2].Z]=true end
assert(zs[-100] and zs[500],'the outline reaches half a tile beyond the top and bottom tiles')
assert(#spawned==0 and #idle==1,'the things are made once nothing loads')
idle[1]()
local tiles,pumpkins,ghosts,seeds=0,0,0,{}
for _,a in ipairs(spawned) do
    assert(a.local_,'every thing is the look\'s own')
    seeds[a.RandomStream.Seed]=true
    if a.class==TILE then tiles=tiles+1 elseif a.class==DUMMY then pumpkins=pumpkins+1
    elseif a.class=='CLASS:'..GHOST then ghosts=ghosts+(a.IsHealthy==false and 1 or 0) end
end
assert(tiles==12 and pumpkins==11 and ghosts==1,'12 stands, 11 pumpkins and the ghost: '..tiles..' '..pumpkins..' '..ghosts)
local n=0;for _ in pairs(seeds) do n=n+1 end
assert(n==#spawned,'each thing its own random stream')
-- Chicken feed: the bowls make no chickens of their own; the look puts them at the bowls' places, on the bowl's height.
spawned,idle,edges={},{},{}
P.draw(field(D.TASKS[5],2,2,1,1),D.TASKS[5],look(),nil)
idle[1]()
local bowls,chickens,doubles=0,0,0
for _,a in ipairs(spawned) do
    if a.class=='CLASS:'..BOWL then bowls=bowls+1;assert(a.TargetChickenAmount==0,'a bowl makes no chickens itself') end
    if a.class=='CLASS:'..DOUBLE then doubles=doubles+1 end
    if a.class=='CLASS:'..CHICKEN then chickens=chickens+1;assert(a.e.z==7,'a chicken on the bowl\'s height') end
end
assert(doubles>0,'double dummies among the field\'s')
assert(bowls==1 and chickens==2,'one bowl, its two chickens: '..bowls..' '..chickens)
assert(#edges==0,'no outline when it is not asked for (the objects-only view)')
-- Rotten eggs: the nest's egg made by the look, the chicken below each tile that can hold a nest.
spawned,idle={},{}
P.draw(field(D.TASKS[6],1,3,2,2),D.TASKS[6],look(),nil)
idle[1]()
local eggs,hens=0,0
for _,a in ipairs(spawned) do
    if a.class=='CLASS:'..NEST then assert(a.HasDummyEgg==false,'a nest makes no egg itself') end
    if a.class=='CLASS:'..EGG then eggs=eggs+1 end
    if a.class=='CLASS:'..HEN then hens=hens+1;assert(a.e.z%200==185,'15 below the tile') end
end
assert(eggs==2 and hens==4,'two nests with eggs, four hens: '..eggs..' '..hens)
-- Shooting range (TODO 323: its targets sat face down inside the tiles, not seen, not clickable): every board - the
-- targets and the dummy boards - turned up as the task turns them as it starts (its Pivot, 180 degrees about the roll).
spawned,idle={},{}
local turns={}
local spawn=match.object
match.object=function(...)
    local a=spawn(...)
    local path=type(a.class)=='table' and a.class.path or a.class:gsub('^CLASS:','')
    if path==BOARD or path==DUMMY_BOARD then
        a.Pivot=game.stub('/Script/Engine.SceneComponent',{K2_AddRelativeRotation=function(_,r,sweep,hit,teleport) turns[a]=r;assert(sweep==false and type(hit)=='table' and teleport==false) end})
        game.stub(path,a)
    end
    return a
end
P.draw(field(D.TASKS[3],1,5,2,1),D.TASKS[3],look(),nil)
idle[1]()
match.object=spawn
local boards=0
for _,a in ipairs(spawned) do
    local target,board=a.class=='CLASS:'..BOARD,a.class=='CLASS:'..DUMMY_BOARD
    assert(BOARD==D.class('B_ShootingRangeShootActor') and DUMMY_BOARD==D.class('B_ShootingRangeDummy'))
    if target or board then
        boards=boards+1
        local r=turns[a]
        assert(r and r.Roll==180 and r.Pitch==0 and r.Yaw==0,'each board turned up out of its tile')
    else assert(not turns[a],'a stand is not turned') end
end
assert(boards==12,'12 boards on the 12 stands: '..boards)
for _,path in ipairs(loads) do assert(path:find('/Tasks/Task',1,true),'targets and dummies from the task folders: '..path) end
print('PASS Imposturous task preview: tiles, dummies, targets as in play')
