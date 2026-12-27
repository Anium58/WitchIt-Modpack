-- The test panel on the Witch It+ UIKit: its window builds, and its controls do what they say.
local json=dofile('candidate/runtime-source/WitchItRuntime/Scripts/json.lua')
local D=dofile('candidate/anium/ImposturousCustomMaps/defs.lua')(json)
local game=dofile('review-tests/reflection/game.lua')
local frames={}
local function frame() local fns=frames;frames={};for _,fn in ipairs(fns) do fn() end end
FText=function(s) return s end;FName=function(s) return s end
-- (class: what the game has it as, if it is one of its objects; its members are checked by game.stub)
local function made(class) local o=setmetatable({IsValid=function() return true end},{__index=function() return function() end end});if class then game.stub(class,o) end return o end
-- The engine: a widget library whose widgets accept what they are told (labels on the screen).
local library=made('/Script/UMG.WidgetBlueprintLibrary');library.Create=function() local w=made('/Script/UMG.UserWidget');w.WidgetTree=game.stub('/Script/UMG.WidgetTree',{RootWidget=made('/Script/UMG.CanvasPanel')});return w end
game.stub('/Script/UMG.WidgetBlueprintLibrary',library)
StaticFindObject=function(path) if path:find('WidgetBlueprintLibrary',1,true) then return library end return made() end
StaticConstructObject=function() return made() end;LoadAsset=function() end
ExecuteInGameThread=function(fn) fn() end
local loops={}
LoopInGameThreadWithDelay=function(_,fn) loops[#loops+1]=fn end
LoopInGameThreadAfterFrames=function(_,fn) loops[#loops+1]=fn end
local player
-- One block selected by the local creative player; its map record kept here.
local records={}
local block=made('/Game/Blueprints/StaticProps/Placeable/BP_PlaceableStaticProp.BP_PlaceableStaticProp_C');block.IsA=function(_,c) return c:find('BP_PlaceableStaticProp',1,true)~=nil end
block.GetAddress=function() return 1 end
game.stub('/Game/Blueprints/StaticProps/Placeable/BP_PlaceableStaticProp.BP_PlaceableStaticProp_C',block)
local selected={GetArrayNum=function() return 1 end,[1]=block}
local pc=made('/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C');pc.SelectedActors=selected;pc.IsLocalController=function() return true end
player=pc
local pawn=made('/Script/Engine.Pawn');pawn.K2_GetActorLocation=function() return {X=1,Y=2,Z=3} end
game.stub('/Script/Engine.Pawn',pawn)
pc.K2_GetPawn=function() return pawn end;pc.GetControlRotation=function() return {Yaw=90} end
game.stub('/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C',pc)
FindAllOf=function(name) if name=='B_CreativePlayerController_C' then return {pc} end return {} end
FindFirstOf=function(name) if name=='B_CreativePlayerController_C' then return pc end end
-- The runtime, Core and Imposturous.
local shortcuts={}
local R={packages={},post=function() end,pre=function() end,on=function() end,valid=function(v) return v end,json=json,log=function() end,next_frame=function(fn) frames[#frames+1]=fn end,
    find_all=function(path) if path:find('BP_PlaceableStaticProp',1,true) then return {block} end return {} end,assets=function() end,asset=function() return nil end,on_asset = function() end, native={on_input=function() end,key_down=function() return false end,load_asset=function() return nil end,spawn=function() return nil end},
    key=function(id,chord,fn) shortcuts[id]={current=chord,fn=fn} end,
    hotkeys=function() local rows={};for id,k in pairs(shortcuts) do rows[#rows+1]={id=id,current=k.current} end;return rows end,
    key_held=function() return false end}
local gs=made('/Game/Blueprints/Gamemodes/ImpostorMode/B_ImpostorGameState.B_ImpostorGameState_C');gs.IsA=function() return true end
game.stub('/Game/Blueprints/Gamemodes/ImpostorMode/B_ImpostorGameState.B_ImpostorGameState_C',gs)
local gi=setmetatable({},{__index=function() return {LayoutData={FileName_6_F3CC8069497D007AD2E96A9AE00D2700={ToString=function() return '' end}}} end})
local session={mode='creative',is_playtest=false,gs=gs,gi=gi,role='host',world=made('/Script/Engine.World')}
local debugOn=false
local ruleChanged
local C={session=function() return session end,scoped=function() return {pre=function() end,post=function() end} end,
    map={records=function() return records end,write=function(_,id,ver,data) records[id]=data and {data=data} or nil end}}
-- MapMarkers as the package sets it up: the block's record, read and written.
D.MM={marker=function() local r=records[D.ID];local info=r and D.decode(r.data)
        if info and info.cat>0 then info.kind='imp.'..info.cat;return info,{record=D.ID} end end,
    stamp=function(_,info) records[D.ID]={data=D.encode(info)} end}
local P={D=D,PKG=D.PKG,B={},menu={picked=function() return nil end},match={built=function() return nil end}}
-- UIKit: windows and controls as records.
local actions,windows={},{}
local function control(kind,o)
    local w=made('/Script/UMG.UserWidget');w.kind,w.o=kind,o
    w.GetValue=function() return o and o.value or 0 end
    w.GetParent=function() return made('/Script/UMG.PanelWidget') end
    w.HasAnyUserFocus=function() return false end;w.HasFocusedDescendants=function() return false end
    if o and (o.on_click or o.on_change) then actions[#actions+1]=w end
    return w
end
local Kit={fill=function(w) return w end,remove=function() end}
function Kit.window(o)
    local win={opts=o,isOpen=false}
    function win.shown() return win.isOpen end
    function win.open() if o.available() then win.isOpen=true;o.build(control('box')) end end   -- (as WindowKit: only where available)
    function win.close() win.isOpen=false;if o.on_close then o.on_close() end end
    function win.toggle() if win.isOpen then win.close() else win.open() end end
    function win.refresh() if win.isOpen then o.build(control('box')) end end
    windows[o.id]=win
    return win
end
for _,k in ipairs({'text','button','toggle','choice','number','input','flow','section','segments'}) do
    Kit[k]=function(_,o) return control(k,o),function() end end
end
local errors={}
R.key_label=function(id) return '['..id..']' end
-- UIKit's screen label (the test panel's status line).
R.packages.RulesKit={get=function(pkg,key) return pkg==D.PKG and key=='debug' and debugOn end,on_change=function(fn) ruleChanged=fn end}
R.packages.UIKit={label=function() local w=made('/Script/UMG.UserWidget');return {widget=w,set=function() end,colour=function() end} end}
C.CREATIVE_PC='/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C'
C.CREATIVE_GS='/Game/Blueprints/Gamemodes/CreativeMode/B_CreativeGameState.B_CreativeGameState_C'
R.packages.WorldKit=dofile('candidate/runtime-source/WorldKit/package.lua')(R,C)
-- (an event is heard by every machine, the host's own included)
local heard,sent={},{}
C.net={on_event=function(topic,fn) heard[topic]=fn end,event=function(topic,v) sent[#sent+1]=topic;heard[topic](v) end}
dofile('candidate/anium/ImposturousCustomMaps/debug.lua')(R,C,P,Kit)
-- The test panel: its key opens it in an Imposturous match; every control works.
session.mode=D.ID;session.pc=player
actions={}
shortcuts['anium.test_panel'].fn()
assert(not windows['WitchItUI test'].shown(),'without Debug mode the test key does nothing')
debugOn=true;ruleChanged(D.PKG,'debug')
assert(not windows['WitchItUI test'].shown(),'switching Debug mode on opens nothing by itself (user 11-20)')
shortcuts['anium.test_panel'].fn()
assert(windows['WitchItUI test'].shown(),'with Debug mode the test key opens the test window')
local list={};for i,w in ipairs(actions) do list[i]=w end
for _,w in ipairs(list) do
    if w.o.on_click then w.o.on_click() end
    if w.o.on_change then w.o.on_change(w.kind=='toggle' and true or 2) end
    frame()
end
assert(#errors==0,tostring(errors[1]))
-- A sabotage button says what it did (Anium 22.11: Fog storm showed nothing and nobody could tell why).
local said
local text=Kit.text
Kit.text=function(parent,o) if o.text and o.text:find('Fog storm:',1,true) then said=o.text end return text(parent,o) end
for _,w in ipairs(list) do if w.kind=='button' and w.o.label=='Fog storm' then w.o.on_click() end end
frame()
assert(said=='Fog storm: none on this map','the window says the map has no fog storm: '..tostring(said))
local storm=made('/Game/Blueprints/Gamemodes/ImpostorMode/Sabotage/SabotageActors/B_SabotageStorm.B_SabotageStorm_C');storm.HasAuthority=function() return true end
game.stub('/Game/Blueprints/Gamemodes/ImpostorMode/Sabotage/SabotageActors/B_SabotageStorm.B_SabotageStorm_C',storm)
local find=R.find_all
R.find_all=function(path) if path:find('B_SabotageStorm.',1,true) then return {storm} end return find(path) end
for _,w in ipairs(list) do if w.kind=='button' and w.o.label=='Fog storm' then w.o.on_click() end end
frame()
assert(said:find('started',1,true) and said:find('only hunters',1,true),'started, and who sees the fog: '..said)
-- A sabotage is started on every machine (Anium 26.12: "doors are invisible for clients": the host's button closed its
-- own doors alone), and opened again so.
local door={cooldown=9};function door:Sabotage() self.closed=true end;function door:Stop() self.closed=false end
R.find_all=function(path) if path:find('B_SabotageDoor.',1,true) then return {door} end return {} end
local function press(label) for _,w in ipairs(list) do if w.kind=='button' and w.o.label==label then w.o.on_click() end end end
sent={};press('Doors')
assert(sent[1]=='imp.sabotage' and door.closed and door.Cooldown==0,'the button tells every machine')
door.closed=nil;heard['imp.sabotage']('B_SabotageDoor');assert(door.closed,'a guest that hears it closes its own')
sent={};press('Stop all');assert(sent[1]=='imp.open_doors' and door.closed==false,'and opens them')
print('Imposturous windows passed')
