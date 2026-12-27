-- Imposturous custom maps: what a marker can be, and the game facts the build uses.
-- A marker is any creative block carrying the map record `anium.imp` (MAPDATA.md), version 1:
-- JSON {"cat":<category>,"type":<type>,"p":[six numbers]}. The block's place and facing are the marker's.
return function(json)
    local D={ID='anium.imp',VERSION=1,PKG='ImposturousCustomMaps'}
    D.IMP='/Game/Blueprints/Gamemodes/ImpostorMode/'
    D.MODE='B_ImpostorGameMode_C'
    -- (category 3, task areas, is gone - Anium 22.11: a task's size is its numbers; the carry item's spot
    -- is a Tasks marker; the numbers of the others stay as maps have them)
    D.SIGN,D.TASK,D.SAB,D.MISC=1,2,4,5
    D.CATEGORY_IDS={D.SIGN,D.TASK,D.SAB,D.MISC}
    D.CATEGORIES={[0]='None (normal prop)',[D.SIGN]='Signs',[D.TASK]='Tasks',[D.SAB]='Sabotages',[D.MISC]='Miscellaneous'}
    D.TAGS={[D.SIGN]='SIGN',[D.TASK]='TASK',[D.SAB]='SABOTAGE',[D.MISC]='MISCELLANEOUS'}   -- (labels' category)
    D.MAP_FOV=40   -- (the map camera's field of view: the build frames the map for it, the match sets it)

    -- E_TaskType -> field class and its class defaults. w/l/t: FieldWidth/FieldLength/TileSize of tile
    -- tasks, amount: FieldTargetAmount, pool: FieldPoolSize, decoys: DummyChance, dz: field height
    -- above the marker. edit: the game takes the field's amount and size from the map (its
    -- 'Is Editable'); a field that is not editable keeps its own.
    -- A field puts amount x pool things on distinct tiles of its (w+1) x (l+1): the game picks tiles
    -- until it has them all, so a field with fewer tiles never starts its round (B.field fits it).
    -- play (tile tasks, B_*Field.ActOnSpawnTransform and B_*Task): what a hunter sees on the tiles while doing
    -- the task, for the editor's look (preview.lua). target: the task's thing (its TargetType[0]) on `amount`
    -- tiles; spots='all': every tile can hold it (else amount x pool tiles can, the others get dummies);
    -- dummies='every': a dummy on every tile; others: this dummy on every tile without a target; turn: what the task
    -- turns its targets and those dummies by as it starts ({part, roll}); double: every other dummy of this class; extra: on each tile that
    -- can hold a target (dz below it); quiet: the target's values set before it starts (it would make actors of
    -- its own), around: what it would make, at its components (count: the quieted value saying how many, z: the
    -- component giving the height); first: the first target's values (alone: no dummy on its tile).
    D.CARRY=15   -- (the Carry valuables task)
    D.CARRY_SPOT=99   -- (a Tasks marker type that is no task: where the Carry valuables item lies)
    D.TASKS={
        [2]={name='Garlic',field='B_GarlicField',w=5,l=5,t=150,amount=5,pool=2,edit=true,
            play={target='B_GarlicInteractionActor'}},
        -- (B_ShootingRangeTask: a board on every tile - the targets, its dummy boards on the rest - each made face down
        -- in its tile and turned up as the round starts, TurnBoards: its Pivot 180 degrees about the roll)
        [3]={name='Shooting range',field='B_ShootingRangeField',w=1,l=5,t=300,amount=2,pool=1,edit=true,
            play={target='B_ShootingRangeShootActor',spots='all',others='B_ShootingRangeDummy',turn={part='Pivot',roll=180}}},
        [4]={name='Cooking',field='B_CookingField',amount=3},
        [5]={name='Chicken feed',field='B_ChickenFeedField',w=12,l=12,t=100,amount=3,pool=4,edit=true,decoys=.25,
            play={target='B_ChickenFeedInteractionActor',double='B_ChickenFeedDoubleDummy',quiet={TargetChickenAmount=0},
                around={class='B_ChickenFeedChickenDummy',count='TargetChickenAmount',z='StaticMesh',
                    at={'ChickenPlacementBox','ChickenPlacementBox1','ChickenPlacementBox2','ChickenPlacementBox3'}}}},
        [6]={name='Rotten eggs',field='B_RottenEggField',w=1,l=3,t=200,amount=2,pool=2,edit=true,decoys=.5,
            play={target='B_RottenEggInteractionActor',extra={class='B_RottenEggChickenDummy',dz=-15},
                quiet={HasDummyEgg=false},around={class='B_RottenEggDummy',count='HasDummyEgg',at={'DefaultSceneRoot'}}}},
        -- (Rotten food takes its dishes from its own model, B_RottenFoodField.InitializeByTag: no tiles)
        [7]={name='Rotten food',field='B_RottenFoodField',amount=2},
        [8]={name='Wood chopping',field='B_WoodChopField',amount=1},
        [9]={name='Witch skill study',field='B_WitchSkillStudyField',amount=3,dz=95},
        [10]={name='Witch study',field='B_WitchStudyField',amount=2},
        [11]={name='Plan study',field='B_PlanStudyField',amount=1},
        [12]={name='Anvil',field='B_AnvilField',w=0,l=2,t=200,amount=3,play={target='B_AnvilInteractionActor',at='field'}},
        [13]={name='Catch Luaq',field='B_CatchLuaqField',w=4,l=4,t=100,amount=1,pool=3,edit=true,
            play={target='B_CatchLuaqShootActor'}},
        -- (its tiles stand upright: the length goes up, B_PumpkinGhostField.GetSpawnTransformByIndices; the task
        -- turns its first pumpkin into the ghost, which hides the pumpkin under it)
        [14]={name='Pumpkin ghost',field='B_PumpkinGhostField',w=3,l=2,t=200,amount=1,pool=1,edit=true,
            play={target='B_PumpkinGhostShootActor',dummies='every',first={props={IsHealthy=false},alone=true}}},
        [D.CARRY]={name='Carry valuables',field='B_CarryField',amount=1},
        [16]={name='Close portal',field='B_ClosePortalField',amount=2},
        [17]={name='Voodoo',field='B_VoodooField',w=8,l=8,t=200,amount=3,pool=4,edit=true,decoys=.2,
            play={target='B_VoodooShootActor'}},
    }
    -- (the task ids, in order: TASKS's keys)
    D.TASK_IDS={}
    for id in pairs(D.TASKS) do D.TASK_IDS[#D.TASK_IDS+1]=id end
    table.sort(D.TASK_IDS)
    local SIGNS='/Game/ImposterModeContent/MiniGameSign/'
    local function mi(n) return SIGNS..n..'.'..n end
    D.SIGN_MATERIALS={[2]=mi('MI_SignHarvestGarlic'),[3]=mi('MI_SignShootWitch'),[4]=mi('MI_SignCookMeal'),
        [5]=mi('MI_MiniGameSign_ChickenFeed'),[6]=mi('MI_SignBadEggs'),[7]=mi('MI_SignBadMeal'),
        [8]=mi('MI_SignChopWood'),[9]=mi('MI_MiniGameSignWitchSkillStudy'),[10]=mi('MI_SignStudyEnemy'),
        [11]=mi('MI_SignStudyStrategy'),[12]=mi('MI_MiniGameSign_Anvil'),[13]=mi('MI_SignCatchLuaq'),
        [14]=mi('MI_SignBadPumpkin'),[15]=mi('MI_SignBurnValuables'),[16]=mi('MI_SignClosePortal'),
        [17]=mi('MI_SignBurnVoodoo')}
    local DIRS={B_TaskStarter='Tasks/TaskStarters/',B_MeetingStarter='',B_TeamCamera='',B_TeamPlayerStart='',
        B_VoteStarterSpawnPoint='Voting/',B_VoteOutSequence='Voting/',B_VoteOutCamera='Voting/',B_SabotageCamera='Sabotage/',
        B_SabotageDoor='Sabotage/SabotageActors/',B_SabotageStorm='Sabotage/SabotageActors/',
        B_SabotageStormCrystal='Sabotage/SabotageActors/',B_SabotageSymbol='Sabotage/SabotageActors/',
        B_SabotageActor='Sabotage/SabotageActors/',B_SabotagePortal='Sabotage/SabotageActors/',B_SabotageBomb='Sabotage/SabotageActors/',
        B_SabotageBombCauldron='Sabotage/SabotageActors/',B_SpyCamera='SecurityCamera/',B_SpyMonitor='SecurityCamera/',
        B_ImpostorWitchPortal='Portals/',B_CarryStartInteractionActor='Tasks/TaskTargets/'}
    -- (the things of the tasks' play: targets and dummies)
    for _,td in pairs(D.TASKS) do
        local play=td.play or {}
        if play.target then DIRS[play.target]='Tasks/TaskTargets/' end
        for _,c in pairs({play.double,play.others,play.extra and play.extra.class or nil,play.around and play.around.class or nil}) do DIRS[c]='Tasks/TaskDummies/' end
    end
    function D.class(short)
        return D.IMP..(DIRS[short] or 'Tasks/TaskFields/')..short..'.'..short..'_C'
    end

    -- The sabotage and misc marker types by name (a marker's type is its number in the record).
    D.S={DOOR=1,STORM=2,CRYSTAL=3,RUNE_CODE=4,RUNE_PAD=5,PORTAL=6,BOMB=7,BOMB_CAULDRON=8}
    D.M={MEETING=1,WIN=2,WIN_CAMERA=3,VOTE_OUT=4,VOTE_CAMERA=5,MAP_CAMERA=6,SECURITY_CAMERA=7,MONITOR=8,WITCH_PORTAL=9,MAP_CUTOUT=10}
    -- Marker types per category: {id,name,params}; a param is one of the six numbers (slot 1..6),
    -- 0 meaning the game's own value where zeroText says so (with help: the row's tooltip); initial: a new marker's value (else its lowest);
    -- auto: a check box of that name stands for 0 (the value worked out), the number shows only without it.
    local COOLDOWN={slot=2,label='Cooldown',min=0,max=120,unit=' s',zeroText='game default'}
    local PANEL={slot=1,label='Rune panel',min=0,max=1,names={[0]='Panel 1','Panel 2'}}
    local NUMBER={slot=1,label='Camera number',min=1,max=9}
    D.SABOTAGES={
        {id=D.S.DOOR,name='Door (witch can lock it)',class='B_SabotageDoor',params={
            {slot=1,label='Stays closed',min=0,max=60,unit=' s',zeroText='game default (10 s)'},COOLDOWN}},
        {id=D.S.STORM,name='Fog storm - map button',class='B_SabotageStorm',params={COOLDOWN}},
        {id=D.S.CRYSTAL,name='Storm crystal (hunters clear the fog)',class='B_SabotageStormCrystal'},
        {id=D.S.RUNE_CODE,name='Rune code board (shows the code)',params={PANEL}},
        {id=D.S.RUNE_PAD,name='Rune pad 3x3 (enter the code)',params={PANEL}},
        {id=D.S.PORTAL,name='Portal - map button',class='B_SabotagePortal',params={
            {slot=1,label='Countdown',min=0,max=180,unit=' s',zeroText='game default (45 s)'},COOLDOWN,
            {slot=3,label='Code length',min=0,max=9,unit=' runes',zeroText='game default (5)'}}},
        {id=D.S.BOMB,name='Bomb - map button',class='B_SabotageBomb',params={
            {slot=1,label='Countdown',min=0,max=180,unit=' s',zeroText='game default (30 s)'},COOLDOWN}},
        {id=D.S.BOMB_CAULDRON,name='Bomb cauldron (hunters defuse)',class='B_SabotageBombCauldron'},
    }
    D.MISC_TYPES={
        {id=D.M.MEETING,name='Meeting table (button + voting)'},
        {id=D.M.WIN,name='Win screen (team stage)'},
        {id=D.M.WIN_CAMERA,name='Win screen camera'},
        {id=D.M.VOTE_OUT,name='Vote out (model start + facing)'},
        {id=D.M.VOTE_CAMERA,name='Vote out camera (not used)'},
        {id=D.M.MAP_CAMERA,name='Map camera (centre of the Q map)',params={
            {slot=1,label='Map size',min=10,max=500,unit=' m',auto='Auto size',
                tip='The map fits every marker and start point, with a 15 m border. Untick to set its width yourself.'},
            {slot=2,label='Hide above',min=0,max=100,unit=' m',zeroText='off (roofs shown)',
                help='Blocks and props whose bottom is higher than this above the camera are left off the Q map (roofs).'}}},
        {id=D.M.SECURITY_CAMERA,name='Security camera',params={NUMBER}},
        {id=D.M.MONITOR,name='Security monitor',params={NUMBER}},
        {id=D.M.WITCH_PORTAL,name='Witch portal'},
        -- (the Q map leaves out the blocks in its rectangle whose bottom is above its height: a lower roof line
        -- in one place than the map camera's "Hide above")
        {id=D.M.MAP_CUTOUT,name='Map cutout (hide lower in an area)',params={
            {slot=1,label='Width',min=1,max=250,unit=' m',initial=10},
            {slot=2,label='Length',min=1,max=250,unit=' m',initial=10},
            {slot=3,label='Hide above',min=0,max=100,unit=' m',initial=3,zeroText='this marker\'s height',
                help='Blocks and props in the area whose bottom is higher than this above the marker are left off the Q map.'}}},
    }
    function D.types(cat)
        local out={}
        if cat==D.SIGN then
            for _,t in ipairs(D.TASK_IDS) do out[#out+1]={id=t,name=D.TASKS[t].name..' sign'} end
        elseif cat==D.TASK then
            for _,t in ipairs(D.TASK_IDS) do
                local td,ps=D.TASKS[t],{}
                if td.edit then ps[#ps+1]={slot=1,label='Amount',min=0,max=30,zeroText='game default ('..td.amount..')'} end
                if td.decoys then ps[#ps+1]={slot=2,label='Decoys',min=0,max=101,decoy=true,def=td.decoys} end
                if td.edit then
                    ps[#ps+1]={slot=3,label='Width (tiles)',min=0,max=41,zeroText='game default ('..(td.w+1)..')'}
                    ps[#ps+1]={slot=4,label='Length (tiles)',min=0,max=41,zeroText='game default ('..(td.l+1)..')'}
                end
                out[#out+1]={id=t,name=td.name,params=ps}
            end
            out[#out+1]={id=D.CARRY_SPOT,name='Carry valuables - item spot'}
        elseif cat==D.SAB then out=D.SABOTAGES
        elseif cat==D.MISC then out=D.MISC_TYPES end
        return out
    end
    function D.type(cat,id) for _,t in ipairs(D.types(cat)) do if t.id==id then return t end end end

    -- The marker record.
    function D.decode(data)
        local r=json.decode(data)
        if type(r)~='table' or type(r.type)~='number' then return end
        -- (legacy v1/v2 Carry valuables item spot used removed category 3, type 15)
        if r.cat==3 and r.type==D.CARRY then r.cat,r.type=D.TASK,D.CARRY_SPOT end
        if not D.CATEGORIES[r.cat] then return end
        local p={}
        for i=1,6 do p[i]=type(r.p)=='table' and tonumber(r.p[i]) or 0 end
        return {cat=r.cat,type=r.type,p=p}
    end
    function D.encode(r) return json.encode({cat=r.cat,type=r.type,p=r.p}) end

    -- Game facts the build places things with, measured in WinterDreamImposter (the original map).
    -- Rune code and pad layouts: offsets in the anchor's own frame (x forward, y right, z up).
    D.RUNE_CODE={{0,41.6,-1},{0,20.2,-.5},{0,-.4,0},{0,-20.1,.5},{0,-41.3,1}}
    D.RUNE_PAD={{0,46.3,46.5},{0,-1,44.5},{0,-46.2,43.8},{0,46.6,1.6},{0,-.7,-.4},{0,-45.9,-1.1},{0,46.9,-43.4},{0,-.4,-45.4},{0,-45.6,-46.1}}
    function D.rune_code(n)
        if n==5 then return D.RUNE_CODE end
        local out,c={},(n-1)/2
        for i=0,n-1 do out[#out+1]={0,(c-i)*20.7,(i-c)*.5} end
        return out
    end
    -- Win screen: the ten player spots of B_TeamPlayerStart (x, y, yaw; 1 = the local player).
    D.WIN_SPOTS={{0,0,0},{-17.2,-117.3,-5},{-14.7,102,10},{-41,-225.4,-10},{-34.9,205,15},{-91.9,-338.4,-15},{-62,314.1,20},
        {-151.5,-449.4,-20},{-105.8,403.4,30},{-234.5,-546.5,-30}}
    D.WIN_CAM={dx=-418.05,dy=33.45,dz=194.12,base=179.1187,pitch=-1.027,yaw=-1.7819,roll=-.2132}
    D.YEET_FROM_WIN={dx=132.49,dy=110.41,dz=3.77,yaw=-56.9942}
    -- The vote-out animation's first frame (PlayerVotedOutMaster, measured 2026-11-06): the model starts
    -- where WinterDream's vote-out actor stands; the camera 18 m away, looking back at it, 11 degrees up.
    -- The model turns 48.52 degrees before it is shot up.
    D.YEET={m={x=-3142.30,y=-1531.76,z=2183.19,yaw=-56.995},c={x=-1326.12,y=-1234.29,z=2134.09,yaw=-171.372,pitch=11},turn=48.52}
    D.YEET_SEQUENCE='/Game/ImposterModeContent/Sequences/PlayerVotedOut/PlayerVotedOutMaster'
    D.SIGN_DZ=165

    function D.rotate(x,y,deg)
        local c,s=math.cos(math.rad(deg)),math.sin(math.rad(deg))
        return x*c-y*s,x*s+y*c
    end
    -- A point given in WinterDream's frame (whose yaw was o.base) placed at marker m.
    function D.place(m,o)
        local d=m.yaw-o.base
        local x,y=D.rotate(o.dx,o.dy,d)
        return m.x+x,m.y+y,m.z+o.dz,d
    end
    -- Where the vote-out animation must start so its first frame stands on marker m.
    function D.yeet_origin(m)
        local d=m.yaw-D.YEET.m.yaw
        local x,y=D.rotate(D.YEET.m.x,D.YEET.m.y,d)
        return {d=d,tx=m.x-x,ty=m.y-y,tz=m.z-D.YEET.m.z}
    end
    function D.yeet_camera(m)
        local f,c=D.yeet_origin(m),D.YEET.c
        local x,y=D.rotate(c.x,c.y,f.d)
        return {x=f.tx+x,y=f.ty+y,z=f.tz+c.z,yaw=c.yaw+f.d,pitch=c.pitch}
    end
    return D
end
