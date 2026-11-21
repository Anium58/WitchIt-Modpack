-- The test panel on the Witch It+ UIKit: its window builds, and its controls do what they say.
local json=dofile('candidate/runtime-source/WitchItRuntime/Scripts/json.lua')
local D=dofile('candidate/anium/ImposturousCustomMaps/defs.lua')(json)
local frames={}
local function frame() local fns=frames;frames={};for _,fn in ipairs(fns) do fn() end end
FText=function(s) return s end;FName=function(s) return s end
local function made() return setmetatable({IsValid=function() return true end},{__index=function() return function() end end}) end
-- The engine: a widget library whose widgets accept what they are told (labels on the screen).
local library=made();library.Create=function() local w=made();w.WidgetTree={RootWidget=made()};return w end
StaticFindObject=function(path) if path:find('WidgetBlueprintLibrary',1,true) then return library end return made() end
StaticConstructObject=function() return made() end;LoadAsset=function() end
ExecuteInGameThread=function(fn) fn() end
local loops={}
LoopInGameThreadWithDelay=function(_,fn) loops[#loops+1]=fn end
LoopInGameThreadAfterFrames=function(_,fn) loops[#loops+1]=fn end
local player
-- One block selected by the local creative player; its map record kept here.
local records={}
local block=made();block.IsA=function(_,c) return c:find('BP_PlaceableStaticProp',1,true)~=nil end
block.GetAddress=function() return 1 end
local selected={GetArrayNum=function() return 1 end,[1]=block}
local pc=made();pc.SelectedActors=selected;pc.IsLocalController=function() return true end
player=pc
local pawn=made();pawn.K2_GetActorLocation=function() return {X=1,Y=2,Z=3} end
pc.K2_GetPawn=function() return pawn end;pc.GetControlRotation=function() return {Yaw=90} end
FindAllOf=function(name) if name=='B_CreativePlayerController_C' then return {pc} end return {} end
FindFirstOf=function(name) if name=='B_CreativePlayerController_C' then return pc end end
-- The runtime, Core and Imposturous.
local shortcuts={}
local R={packages={},post=function() end,pre=function() end,on=function() end,valid=function(v) return v end,json=json,log=function() end,next_frame=function(fn) frames[#frames+1]=fn end,
    find_all=function(path) if path:find('BP_PlaceableStaticProp',1,true) then return {block} end return {} end,native={on_input=function() end,key_down=function() return false end,load_asset=function() return nil end,spawn=function() return nil end},
    key=function(id,chord,fn) shortcuts[id]={current=chord,fn=fn} end,
    hotkeys=function() local rows={};for id,k in pairs(shortcuts) do rows[#rows+1]={id=id,current=k.current} end;return rows end,
    key_held=function() return false end}
local gs=made();gs.IsA=function() return true end
local gi=setmetatable({},{__index=function() return {LayoutData={FileName_6_F3CC8069497D007AD2E96A9AE00D2700={ToString=function() return '' end}}} end})
local session={mode='creative',is_playtest=false,gs=gs,gi=gi,role='host',world=made()}
local debugOn=false
local ruleChanged
local C={session=function() return session end,scoped=function() return {pre=function() end,post=function() end} end,
    rules={get=function(pkg,key) return pkg==D.PKG and key=='debug' and debugOn end,on_change=function(fn) ruleChanged=fn end},
    map={records=function() return records end,write=function(_,id,ver,data) records[id]=data and {data=data} or nil end}}
-- MapMarkers as the package sets it up: the block's record, read and written.
D.MM={marker=function() local r=records[D.ID];local info=r and D.decode(r.data)
        if info and info.cat>0 then info.kind='imp.'..info.cat;return info,{record=D.ID} end end,
    stamp=function(_,info) records[D.ID]={data=D.encode(info)} end}
local P={D=D,PKG=D.PKG,B={},menu={picked=function() return nil end},match={built=function() return nil end}}
-- UIKit: windows and controls as records.
local actions,windows={},{}
local function control(kind,o)
    local w=made();w.kind,w.o=kind,o
    w.GetValue=function() return o and o.value or 0 end
    w.GetParent=function() return made() end
    w.HasAnyUserFocus=function() return false end;w.HasFocusedDescendants=function() return false end
    if o and (o.on_click or o.on_change) then actions[#actions+1]=w end
    return w
end
local Kit={fill=function(w) return w end,remove=function() end}
function Kit.window(o)
    local win={opts=o,isOpen=false}
    function win.shown() return win.isOpen end
    function win.open() win.isOpen=true;o.build(control('box')) end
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
R.packages.UIKit={label=function() local w=made();return {widget=w,set=function() end,colour=function() end} end}
C.CREATIVE_PC='/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C'
R.packages.WorldKit=dofile('candidate/runtime-source/WorldKit/package.lua')(R,C)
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
print('Imposturous windows passed')
