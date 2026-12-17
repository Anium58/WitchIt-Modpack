local game=dofile('review-tests/reflection/game.lua')
local redrawn   -- (the game's colour square drawn anew after a change from the drop)
-- The Tools window on the Witch It+ UIKit: every page builds, and every control on it can be used,
-- without an error (an empty selection; the game answers nothing). A page pulled out into a window
-- of its own is built with the chosen one.
local errors={}
local frames={}
local function frame() local fns=frames;frames={};for _,fn in ipairs(fns) do fn() end end
-- The game: no objects, no player.
local function userdata() return setmetatable({},{__index=function() return function() end end}) end
FText=function(s) return s end;FName=function(s) return s end
-- The local creative player: nothing selected, the host.
local empty={GetArrayNum=function() return 0 end}
local pc={SelectedActors=empty,PlacedActors=empty,ActorsToPlace={},MaxGroupSize=25,ShiftIsDown=false}
-- (the camera, the screen and the level answer as the game's do: a view straight ahead, nothing hit)
pc.PlayerCameraManager=game.stub('/Script/Engine.PlayerCameraManager',{GetCameraLocation=function() return {X=0,Y=0,Z=200} end,GetCameraRotation=function() return {Pitch=0,Yaw=0,Roll=0} end,GetFOVAngle=function() return 90 end})
pc.DeprojectScreenPositionToWorld=function(_,_,_,l,d) l.X,l.Y,l.Z=0,0,200;d.X,d.Y,d.Z=1,0,0;return true end
pc.ProjectWorldLocationToScreen=function(_,_,o) o.X,o.Y=100,100;return true end
for _,m in ipairs({'IsValid','IsLocalController','HasAuthority'}) do pc[m]=function() return true end end
setmetatable(pc,{__index=function() return function() end end})
FindAllOf=function(name) if name=='B_CreativePlayerController_C' then return {pc} end return {} end
-- Engine widgets made by hand (an object's picture): accept what they are told.
-- (class: what the game has it as, if it is one of its objects; its members are checked by game.stub)
local function made(class) local o=setmetatable({IsValid=function() return true end},{__index=function() return function() end end});if class then game.stub(class,o) end return o end
-- The game places what Creative Tools asks for (the world settings, first world colour on a map without them).
local worlds={}
pc.PlacedActors={GetArrayNum=function(self) return #self end}
pc.PlaceActorServer=function(self,cls)
    local a=made();a.GetFullName=function() return 'BP_WorldProperties_C /Game/Map.Map:PersistentLevel.W'..#worlds end
    local white={X=1,Y=1,Z=1};a.FogColor,a.FogLightColor,a.DirectionalLightColor,a.SkyLightColor=white,white,white,white
    a.IsPreview=false;game.stub('/Game/Blueprints/StaticProps/Placeable/Utility/BP_WorldProperties.BP_WorldProperties_C',a);worlds[#worlds+1]=a;self.PlacedActors[#self.PlacedActors+1]=a
end
game.stub('/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C',pc)
FindFirstOf=function(name) if name=='BP_WorldProperties_C' then return worlds[1] end return nil end
local findAll=FindAllOf
FindAllOf=function(name) if name=='BP_WorldProperties_C' then return worlds end return findAll(name) end
-- (the widget library makes a widget with a tree, as the game's does)
local library=made();library.Create=function() local w,root=made(),made();root.AddChildToCanvas=function() return made() end;w.WidgetTree={RootWidget=root};game.stub('/Script/UMG.UserWidget',w);game.stub('/Script/UMG.CanvasPanel',root);return w end
game.stub('/Script/UMG.WidgetBlueprintLibrary',library)
umg={}
StaticFindObject=function(path)
    if tostring(path)=='/Script/UMG.Default__WidgetBlueprintLibrary' then return library end
    if tostring(path)=='/Script/Engine.Default__InputSettings' then return {ActionMappings={}} end   -- (no action keys: the defaults)
    if tostring(path)=='/Script/Engine.Default__KismetSystemLibrary' then
        local k=made();k.GetPrimaryAssetIdFromClass=function() return {PrimaryAssetName={ToString=function() return 'BP_WorldProperties' end}} end
        return game.stub('/Script/Engine.KismetSystemLibrary',k)
    end
    if tostring(path)=='/Script/UMG.Default__WidgetLayoutLibrary' then
        local l=made();l.GetViewportSize=function() return {X=1920,Y=1080} end;l.GetViewportScale=function() return 1 end
        l.GetMousePositionOnViewport=function() return {X=0,Y=0} end
        return game.stub('/Script/UMG.WidgetLayoutLibrary',l)
    end
    -- (a widget class: the same object each time, so a fake widget can say what it is)
    if tostring(path):find('^/Script/UMG%.[A-Z]') and not tostring(path):find('Default__') then
        umg[path]=umg[path] or made('/Script/CoreUObject.Class');return umg[path]
    end
    if tostring(path):find('^/Script/UMG%.') or tostring(path):find('^/Script/Engine%.Default__') then return made() end
    -- (a map without world settings yet: the class, no default values read from it)
    if tostring(path):find('BP_WorldProperties_C',1,true) then return {} end
    return nil
end
StaticConstructObject=function() local w=made();w.Background={OutlineSettings={}};return w end;LoadAsset=function() end
ExecuteInGameThread=function(fn) fn() end
local loops={}
LoopInGameThreadWithDelay=function(_,fn) loops[#loops+1]=fn end
LoopInGameThreadAfterFrames=function(_,fn) loops[#loops+1]=fn end
local realOpen=io.open
io.open=function(path,mode) if tostring(path):find('ue4ss',1,true) then return nil end return realOpen(path,mode) end
package.preload.UEHelpers=function() return {GetPlayerController=function() return nil end,GetWorld=function() return nil end} end
-- The runtime and Core.
local shortcuts={}
local posts={}
local R={saved_root="saved/",prepare_directory=function() end,codes={LEFT_MOUSE=1,RIGHT_MOUSE=2,SHIFT=16,CTRL=17,ALT=18,ENTER=13,ESCAPE=27,DELETE=46},post=function(path,fn) posts[path]=fn end,pre=function() end,on=function() end,valid=function(v) return v end,json={encode=function() return '' end,decode=function() return {} end},
    next_frame=function(fn) frames[#frames+1]=fn end,after=function(_,fn) frames[#frames+1]=fn end,
    key=function(id,chord,fn,about) shortcuts[id]={current=chord,fn=fn} end,
    hotkeys=function() local rows={};for id,k in pairs(shortcuts) do rows[#rows+1]={id=id,current=k.current} end;return rows end,
    key_held=function() return false end,assets=function() end,asset=function(path) return StaticFindObject(path) end,on_asset=function() return function() end end,native={widget_rect=function() return {left=0,top=0,right=400,bottom=600} end,load_asset=function() return nil end,on_input=function() end,on_key=function() end,key_down=function() return false end}}
-- (the runtime's own: a callback's failure is told, not thrown; a valid object or nil)
R.finally=R.finally or function(fn,after,...) local r=table.pack(xpcall(fn,debug.traceback,...)) after() if not r[1] then error(r[2],0) end return table.unpack(r,2,r.n) end   -- (the runtime's)
-- (a failure in a frame step is an error of the test too)
R.call=R.call or function(fn,...) local ok,v=pcall(fn,...) if ok then return v end;errors[#errors+1]=tostring(v) end
R.valid=R.valid or function(v) if v~=nil and (type(v)~='table' or v.IsValid==nil or v:IsValid()) then return v end end
R.manifests={CreativeToolsPlus=dofile("candidate/anium/CreativeToolsPlus/manifest.lua")}   -- (the runtime's: every installed mod's manifest by id)
local world=made('/Script/Engine.World');world.GetAddress=function() return 1 end
local Core={session=function() return {mode='creative',is_creative=true,pc=pc,world=world,is_playtest=false} end,
    net={watch=function() end,publish=function() end},owns=function() return true end}
function Core.on_session(fn) fn(Core.session()) end
-- (as Core's C.owns: this machine runs the level - Creative alone or its host)
function Core.owns(s) return (s or Core.session()).role~='client' end
-- UIKit: windows and controls as records; every control's action is kept to be used.
local actions={}
local created={}   -- (every control made, in order)
local function control(kind,o)
    local w={kind=kind,o=o,children={}}
    w.Slot=setmetatable({},{__index=function() return function() end end})
    for _,m in ipairs({'SetText','SetColorAndOpacity','SetActiveState','SetValue','SetBackgroundColor','SetToolTipText','ForceLayoutPrepass','SetJustification','SetVisibility','SetBrushFromTexture','SetRenderTransformAngle'}) do w[m]=function() end end
    function w:GetDesiredSize() return {X=380,Y=30} end
    function w:SetText(t) w.said=t end
    w.MyButton={SetBackgroundColor=function() end}
    function w:GetValue() return o and o.value or 1 end
    function w:GetText() return {ToString=function() return '' end} end
    function w:GetParent() return control('frame') end
    function w:GetOuter() return {} end
    function w:HasAnyUserFocus() return false end
    function w:HasFocusedDescendants() return false end
    function w:IsHovered() return false end
    function w:AddChild() end
    if o and (o.on_click or o.on_change) then actions[#actions+1]=w end
    created[#created+1]=w
    return w
end
local windows={}
local Kit={}
local pulled={}   -- (pages pulled out of a window, by key: as WindowKit's - below)
local focused   -- (the focused window: one at a time, none by itself - as WindowKit's)
function Kit.focused() return focused end
function Kit.opened() local l={};for _,p in pairs(pulled) do if p.window.shown() then l[#l+1]=p.window end end;return l end
function Kit.window(o)
    local win={opts=o,isOpen=false}
    function win.shown() return win.isOpen end
    function win.help(t) win.help_text=t end
    -- (the parts of a window as WindowKit builds them: head above, the body, the foot's bar at the bottom)
    local function built()
        win.head_box,win.body_box=control('box'),control('box')
        if o.head then o.head(win.head_box,win) end
        o.build(win.body_box,win)
        if o.foot then win.foot_bar=control('flow');o.foot(win.foot_bar,win) end
    end
    function win.open() win.isOpen=true;built() end
    function win.close() win.isOpen=false;if focused==win then focused=nil;if o.on_focus then o.on_focus(false,win) end end end
    function win.toggle() if win.isOpen then win.close() else win.open() end end
    function win.refresh()
        if win.isOpen then built() end
        -- (the pages pulled out of a window are refreshed with it, also when it is closed)
        if not tostring(o.id):find(' / out: ',1,true) then for _,p in pairs(pulled) do if p.window.shown() then p.window.refresh() end end end
    end
    function win.focus(on)
        if not (win.isOpen and o.focus) or (focused==win)==on then return end
        local was=focused;focused=on and win or nil
        if was and was.opts.on_focus then was.opts.on_focus(false,was) end
        if on and o.on_focus then o.on_focus(true,win) end
    end
    windows[o.id]=win
    return win
end
for _,k in ipairs({'text','button','toggle','choice','number','input','flow','section','icon','row','segments','colour','tab','tile','action','bare','main'}) do
    Kit[k]=function(parent,o) local w=control(k,o);w.parent=parent;return w,function() end,control('image') end
end
function Kit.fill(w) return w end
-- (a page pulled out: a window of its own per key, opened by the pull; its x puts it back)
function Kit.outs() local l={};for k,p in pairs(pulled) do if p.kept then l[#l+1]=k end end;table.sort(l);return l end
function Kit.out(_,key) local p=pulled[key];return p and p.window.shown() and p.window or nil end
function Kit.pullout(owner,key,title,build,back)
    local p=pulled[key]
    if not p then
        p={title=title};pulled[key]=p
        p.window=Kit.window{id=owner.opts.id..' / out: '..key,title=title,build=function(box,win) p.page(box,win) end,
            focus=owner.opts.focus,on_focus=owner.opts.on_focus,fold_down=owner.opts.fold_down,
            dismiss=function() pulled[key]=nil;p.back() end}
        p.window.raise=function() p.raised=(p.raised or 0)+1 end
    end
    p.page,p.back=build,back
    return p.window
end
function Kit.pull_page(owner,key,title,build,back,mouse) Kit.pullout(owner,key,title,build,back).open();back() end
-- (hover: told at once, as the mouse would come over the button and leave it)
local hovers=0
function Kit.on_hover(w,fn) hovers=hovers+1;fn(true);fn(false) end
-- (a keyed list as WindowKit's: new rows built, kept rows updated, gone rows dropped)
function Kit.list(_,o)
    local rows={}
    return control('list'),{set=function(items)
        local seen={}
        for _,it in ipairs(items) do
            local k=o.key(it);seen[k]=true
            if rows[k] then if rows[k].update then rows[k].update(it) end else rows[k]=o.build(control('box'),it) or {} end
        end
        for k in pairs(rows) do if not seen[k] then rows[k]=nil end end
    end}
end
function Kit.picture() return {} end
function Kit.remove() end
-- A control's change as the game would send it (a colour picker sends hue, saturation and value).
function change(w)
    if w.kind=='colour' then return w.o.on_change(120,.5,.8) end
    if w.kind=='input' then return w.o.on_change('Test') end   -- (a text field sends its text)
    return w.o.on_change(w.kind=='toggle' and true or (w.o.options and w.o.options[1].value) or 1)
end
-- WorldKit, the real one, over this game.
R.log=function() end
R.picture=function() return {} end
R.settings=function(_,d) local t={};for k,v in pairs(d) do t[k]=v end;return t end
R.save_settings=function() end
R.values=function(a) local t={};for i,v in ipairs(a or {}) do t[i]=v end;return t end
local optionsBuild
R.options=function(fn) optionsBuild=fn end
-- UIKit's failure line: an error inside the mod is caught here.
local placeListeners={}
local menus={}
local UI={menu_entry=function(screen,anchor,text,click,room,when,caption) menus[text]={screen=screen,anchor=anchor,click=click,when=when,caption=caption} end,safe=function(tag,_,fn,...) local ok,err=pcall(fn,...);if not ok then errors[#errors+1]=tag..': '..tostring(err) end;return ok,err end,
    error_line=function(msg) errors[#errors+1]=msg end,rgb=function(_,s,v) return v,v*(1-s),v*(1-s) end,
    hsv=function(r,g,b) local hi,lo=math.max(r,g,b),math.min(r,g,b);return 0,hi>0 and (hi-lo)/hi or 0,hi end,
    text=function(_,o) return control('text',o) end,under=function() return false end,on_press=function() end,
    slider=function(_,o) local w=control('slider',o);return w,function() end end,combo=function(_,o) return control('combo',o) end,
    parts={native=function() local w={Slot={}};setmetatable(w.Slot,{__index=function() return function() end end})
        return setmetatable(w,{__index=function() return function() end end}) end,object=function() return made() end},
    on_colour_change=function() end,colour_changed=function() end,
    -- (the mods' layer, as UIKit's U.overlay: a blank host on it - widget, canvas, slot)
    overlay=function() local w=library.Create();return w,w.WidgetTree.RootWidget,made() end,
    on_colour_place=function(fn) placeListeners[#placeListeners+1]=fn end,colour_place=function(p) for _,fn in ipairs(placeListeners) do fn(p) end end,input=function(p,o) local w=control("input",o);w.parent=p;return w,function() end end}
R.key_label=function(id) return '['..id..']' end
Core.HOST_WIDGET,Core.PIXEL_FONT='/Game/UserInterface/Information/WB_EarlyVersionWatermark.WB_EarlyVersionWatermark_C','/Game/UserInterface/Fonts/PixelFont.PixelFont'
Core.CREATIVE_PC='/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C'
Core.CREATIVE_GS='/Game/Blueprints/Gamemodes/CreativeMode/B_CreativeGameState.B_CreativeGameState_C'
R.packages={MapKit={module=function() end,on_load=function() end,LAYOUT={file='F',map='M'},MAP={events='E',list='L',file='F',name='N',builtin='B'}},UIKit=UI,WorldKit=dofile('candidate/runtime-source/WorldKit/package.lua')(R,Core),MapMarkers={marker=function() end}}
-- (the marks the Tools windows give WorldKit to draw in the level: what is drawn is what the focus allows)
local marked
local newMarks=R.packages.WorldKit.newMarks
R.packages.WorldKit.newMarks=function() local m=newMarks();local set=m.set;function m:set(list) marked=list;return set(self,list) end;return m end
-- The mod.
dofile('candidate/runtime-source/Core/tests/lib/effects.lua')(R,Core)
local main=assert(loadfile('candidate/anium/CreativeToolsPlus/Scripts/main.lua'))
main(R,Core,Kit,'candidate/anium/CreativeToolsPlus/Scripts/')
local tools=windows['WitchItUI tools']
assert(tools and windows['WitchItUI explorer'],'the Tools and Explorer windows exist')
shortcuts['anium.tools_panel'].fn()
assert(tools.shown(),'the tools key opens the window')
-- The Tools window: every tool (and every Copies mode) builds and its controls work.
local tools3=tools
local rail3={Brush=true,Copies=true,Arrange=true,Measure=true}
-- (Brush's Replace also with one object selected and one in the palette: the sample is taken and used)
local function actor(n)
    local cls=game.stub('/Script/CoreUObject.Class',{GetFName=function() return {ToString=function() return 'B_Test_C' end} end,GetFullName=function() return 'BlueprintGeneratedClass /Game/Test.B_Test_C' end})
    local a=made()
    a.GetClass=function() return cls end;a.GetAddress=function() return n end
    a.GetFullName=function() return 'B_Test_C /Game/Map.Map:PersistentLevel.B_Test_'..n end
    a.K2_GetActorLocation=function() return {X=n*100,Y=n*30,Z=0} end;a.K2_GetActorRotation=function() return {Pitch=0,Yaw=0,Roll=0} end
    a.GetActorScale3D=function() return {X=1,Y=1,Z=1} end
    a.K2_GetComponentsByClass=function() return {GetArrayNum=function() return 0 end} end
    a.GetActorBounds=function(_,_,o,e) o.X,o.Y,o.Z=n*100,n*30,50;e.X,e.Y,e.Z=50,50,50 end
    return game.stub('/Script/Engine.Actor',a)
end
for _,name in ipairs({'Brush','Copies','Arrange','Measure'}) do
    if name=='Brush' then
        local one=actor(7)
        pc.SelectedActors={GetArrayNum=function() return 1 end,[1]=one};pc.ActorsToPlace={actor(8)}
    elseif name=='Copies' then
        -- (two objects: the original and its copy / the centre and the ring's / two ends to fill)
        pc.SelectedActors={GetArrayNum=function() return 2 end,[1]=actor(1),[2]=actor(3)};pc.ActorsToPlace={}
    else pc.SelectedActors=empty;pc.ActorsToPlace={} end
    actions={};tools3.refresh()
    for _,w in ipairs(actions) do if w.kind=='icon' and w.o.tooltip==name then w.o.on_click() end end
    frame()
    -- (Arrange with a selection: its buttons act on objects; "To the steps" called a missing function, live VM1 11-20)
    if name=='Arrange' then pc.SelectedActors={GetArrayNum=function() return 2 end,[1]=actor(1),[2]=actor(3)} end
    for _,mode in ipairs(name=='Copies' and {'repeat','numbers','shape','interpolate','mirror'} or {false}) do
        actions={};tools3.refresh()
        local top=(mode=='numbers' and 'repeat') or ((mode=='shape' or mode=='interpolate') and 'curve') or mode
        if mode then for _,w in ipairs(actions) do if w.kind=='segments' and w.o.options and w.o.options[1].label=='Repeat' then w.o.on_change(top) end end;frame() end
        if mode=='shape' or mode=='interpolate' then actions={};tools3.refresh();for _,w in ipairs(actions) do if w.kind=='segments' and w.o.options and w.o.options[1].label=='Shape' then w.o.on_change(mode) end end;frame() end
        if mode=='numbers' then for _,w in ipairs(actions) do if w.kind=='segments' and w.o.options and w.o.options[1].label=='Example' then w.o.on_change('numbers') end end;frame() end
        actions={};tools3.refresh()
        local list={};for k,w in ipairs(actions) do list[k]=w end
        for _,w in ipairs(list) do
            if not (w.kind=='icon' and (rail3[w.o.tooltip] or (w.o.tooltip or ''):find('^Groups'))) and not (w.kind=='segments' and w.o.options and (w.o.options[1].label=='Repeat' or w.o.options[1].label=='Shape')) then
                if w.o.on_click then w.o.on_click() end
                if w.o.on_change then change(w) end
            end
            frame()
        end
        assert(#errors==0,name..' '..tostring(mode)..' (Tools 3): '..tostring(errors[1]))
    end
    if name=='Arrange' then pc.SelectedActors=empty end
end
-- The pages (Tools 5, the only design since 11-20): every tool, mode and tab builds and its controls work.
do
    local function find(test) for _,w in ipairs(actions) do if test(w) then return w end end end
    actions={};tools3.refresh()
    local function all(name)
        actions={};tools3.refresh()
        local list={};for k,w in ipairs(actions) do list[k]=w end
        for _,w in ipairs(list) do
            -- (tiles and tabs move between pages: each page is gone through on its own below)
            if w.kind~='tile' and w.kind~='tab' and not (w.kind=='icon' and (w.o.tooltip or ''):find('^Groups'))
                and not tostring(w.o.tooltip):find('^Layout') then
                if w.o.on_click then w.o.on_click() end
                if w.o.on_change then change(w) end
            end
            frame()
        end
        assert(#errors==0,name..' (Tools 5): '..tostring(errors[1]))
    end
    -- (user 11-20: one tile per tool, tabs only for a tool's own parts)
    local tabs={Brush={'Placement','Rotation','Contact','Replace'},Array={'Example','Numbers'},Path={'Points','Copies'}}
    local tiles={'Brush','Array','Circle','Spiral','Path','Mirror','Drop','Align','Match'}
    for _,name in ipairs(tiles) do
        pc.SelectedActors={GetArrayNum=function() return 2 end,[1]=actor(1),[2]=actor(3)};pc.ActorsToPlace={}
        actions={};tools3.refresh()
        find(function(w) return w.kind=='tile' and w.o.label==name end).o.on_click();frame()
        actions={};tools3.refresh()
        assert(find(function(w) return w.kind=='tile' and w.o.label==name and w.o.active end),'the tile '..name..' is lit once chosen')
        all(name)
        for _,tab in ipairs(tabs[name] or {}) do
            actions={};tools3.refresh()
            local t5=find(function(w) return w.kind=='tab' and w.o.label==tab end)
            assert(t5,name..' has the tab '..tab)
            t5.o.on_click();frame()
            all(name..' '..tab)
            if tab=='Numbers' then
                for _,sub in ipairs({'Offset','Rotation','Pivot'}) do
                    actions={};tools3.refresh()
                    find(function(w) return w.kind=='tab' and w.o.label==sub end).o.on_click();frame()
                    all(name..' Numbers '..sub)
                end
            end
        end
    end
    pc.SelectedActors=empty
    actions={};tools3.refresh()
end
-- A tile and a tab pulled out of the Tools window (user 11-20): each opens a window of its own that builds
-- just that page, the main window keeps its page and shows the pulled one faint, a click on that brings
-- the window up, and its x puts it back.
do
    local function find(test) local r;for _,w in ipairs(actions) do if test(w) then r=w end end;return r end
    local function count(test) local n=0;for _,w in ipairs(actions) do if test(w) then n=n+1 end end;return n end
    pc.SelectedActors={GetArrayNum=function() return 2 end,[1]=actor(1),[2]=actor(3)};pc.ActorsToPlace={}
    actions={};tools3.refresh()
    find(function(w) return w.kind=='tile' and w.o.label=='Brush' end).o.on_click();frame()
    actions={};tools3.refresh()
    local mains=count(function(w) return w.kind=='main' end)
    assert(count(function(w) return w.o and w.o.apart end)==0,'nothing faint')
    -- a tile: the Circle page in a window of its own
    find(function(w) return w.kind=='tile' and w.o.label=='Circle' end).o.on_pull({X=300,Y=200});frame()
    local tile=pulled['tile:Circle']
    assert(tile and tile.title=='Circle' and tile.window.shown(),'the pulled tile opens a window titled with the tool')
    actions={};tools3.refresh();frame()
    assert(count(function(w) return w.kind=='main' end)==mains+1,'the main window keeps its page, the pulled one has its own main action')
    assert(find(function(w) return w.kind=='tile' and w.o.label=='Circle' end).o.apart,'its tile stays, faint')
    assert(find(function(w) return w.kind=='tile' and w.o.label=='Brush' end).o.active and not find(function(w) return w.kind=='tile' and w.o.label=='Brush' end).o.apart,'the main window still shows Brush')
    find(function(w) return w.kind=='tile' and w.o.label=='Circle' end).o.on_click()
    assert(tile.raised==1 and find(function(w) return w.kind=='tile' and w.o.label=='Circle' end).o.apart,'a click on it brings its window up, the main page stays')
    local list={};for k,w in ipairs(actions) do list[k]=w end
    for _,w in ipairs(list) do
        if w.kind~='tile' and w.kind~='tab' and not (w.kind=='icon' and (w.o.tooltip or ''):find('^Groups')) then
            if w.o.on_click then w.o.on_click() end;if w.o.on_change then change(w) end;frame()
        end
    end
    assert(#errors==0,'pulled Circle: '..tostring(errors[1]))
    -- a tab: only that tab's content, no strip
    actions={};tools3.refresh();frame()
    local tabs=count(function(w) return w.kind=='tab' end)
    find(function(w) return w.kind=='tab' and w.o.label=='Rotation' end).o.on_pull({X=400,Y=200});frame()
    local tab=pulled['tab:Brush:Brush:Rotation']
    assert(tab and tab.title=='Brush · Rotation' and tab.window.shown(),'the pulled tab opens a window titled tool and tab')
    actions={};tools3.refresh();frame()
    assert(count(function(w) return w.kind=='tab' end)==tabs,'its window has no tab strip')
    assert(find(function(w) return w.kind=='tab' and w.o.label=='Rotation' end).o.apart,'the tab stays, faint')
    find(function(w) return w.kind=='tab' and w.o.label=='Placement' end).o.on_click();frame()
    actions={};tools3.refresh();frame()
    assert(count(function(w) return w.o and w.o.label=='Follow ground' end)<=1,'the main window shows Placement, the window Rotation alone')
    local list={};for k,w in ipairs(actions) do list[k]=w end
    for _,w in ipairs(list) do
        if w.kind~='tile' and w.kind~='tab' and not (w.kind=='icon' and (w.o.tooltip or ''):find('^Groups')) then
            if w.o.on_click then w.o.on_click() end;if w.o.on_change then change(w) end;frame()
        end
    end
    assert(#errors==0,'pulled Brush Rotation: '..tostring(errors[1]))
    -- the x: both are back in the main window
    for _,p in pairs({tile,tab}) do p.window.opts.dismiss();p.window.close() end
    frame();actions={};tools3.refresh()
    assert(count(function(w) return w.o and w.o.apart end)==0 and count(function(w) return w.kind=='main' end)==1,'x puts them back: nothing faint, one page')
    pc.SelectedActors=empty
    actions={};tools3.refresh()
end
-- Focus (user 11-21): a window never takes it by itself; the marks, gizmo points and previews in the level are those
-- of the focused window's page (the main window's, or a pulled-out one's with its own mode); none focused: none drawn.
do
    local function count(test) local n=0;for _,w in ipairs(actions) do if test(w) then n=n+1 end end;return n end
    local function find(test) local r;for _,w in ipairs(actions) do if test(w) then r=w end end;return r end
    assert(tools.opts.focus and tools.opts.fold_down and tools.opts.foot,'the Tools window opts into focus and fold down, with a foot')
    local ex=windows['WitchItUI explorer'].opts
    assert(not ex.focus and not ex.fold_down and ex.fold_up~=false and ex.head,'the Explorer: fold up only, its search and buttons in a head that does not scroll')
    local function keys() local t={};for _,m in ipairs(marked or {}) do t[#t+1]=tostring(m.key) end;table.sort(t);return table.concat(t,',') end
    pc.SelectedActors={GetArrayNum=function() return 2 end,[1]=actor(1),[2]=actor(3)};pc.ActorsToPlace={}
    actions={};tools3.refresh();frame();frame()
    assert(Kit.focused()==nil and marked and #marked==0,'nothing is focused by itself: no marks in the level, with a selection')
    tools.focus(true);frame();frame()
    assert(Kit.focused()==tools and #marked>0,'the focused Tools window: its page\'s marks')
    local main_marks=keys()
    -- a page pulled out: its window does not take the focus; focused, its own page (its own mode) is drawn
    find(function(w) return w.kind=='tile' and w.o.label=='Circle' end).o.on_pull({X=300,Y=200});frame()
    local circle=pulled['tile:Circle'].window
    assert(Kit.focused()==tools and keys()==main_marks,'pulling a page out changes no focus and no marks')
    circle.focus(true);frame();frame()
    assert(Kit.focused()==circle and #marked>0 and keys()~=main_marks,'the pulled page focused: its marks, not the main window\'s')
    circle.focus(false);frame();frame()
    assert(Kit.focused()==nil and #marked==0,'the lit one again: none focused, nothing drawn')
    -- the Tools window closed with that page left open (anchored): its page still marks while focused
    circle.focus(true);frame();frame();local circle_marks=keys()
    tools.close();frame();frame();frame()
    assert(not tools.shown() and circle.shown() and Kit.focused()==circle and keys()==circle_marks and #marked>0,'a page left open after Tools closes keeps its marks')
    -- (closing the focused window: no focus, no marks)
    circle.opts.dismiss();circle.close();frame();frame()
    assert(Kit.focused()==nil and #marked==0,'the focused window closing leaves none focused')
    tools.open();actions={};tools3.refresh();frame()
    pc.SelectedActors=empty
end
-- Colours: the small button by a colour of World Properties' panel (in the row around the game's
-- colour button) opens the colour panel for that colour, on the game's edit UI canvas right of its
-- outer frame; every control of it works; a world colour on a map without world settings gives them;
-- the drop again closes it.
do
    local added
    local canvas=made('/Script/UMG.CanvasPanel');canvas.GetOuter=function() return made() end
    canvas.AddChildToCanvas=function(_,w) added=w;local slot=made('/Script/UMG.CanvasPanelSlot');slot.SetPosition=function(_,p) slot.at=p end;w.slot=slot;return slot end
    local function is(name) return function(_,c) return c==umg['/Script/UMG.'..name] end end
    canvas.IsA=is('CanvasPanel')
    local edit=made('/Script/UMG.Border');edit.GetParent=function() return canvas end;edit.Background={DrawAs=1,TintColor={SpecifiedColor={R=1,G=1,B=1,A=1}}};edit.BrushColor={R=1,G=1,B=1,A=1};edit.Padding={};edit.IsA=is('Border')
    edit.Slot=made('/Script/UMG.CanvasPanelSlot');edit.Slot.GetPosition=function() return {X=10,Y=20} end;edit.Slot.GetAutoSize=function() return true end
    edit.GetDesiredSize=function() return {X=600,Y=900} end
    local row=made('/Script/UMG.HorizontalBox');row.IsA=is('HorizontalBox');row.GetParent=function() return edit end;row.GetAddress=function() return 77 end
    local fog=made('/Script/UMG.Widget');fog.GetParent=function() return row end
    for _,w in ipairs({edit,row,fog,canvas}) do w.IsVisible=function() return true end end
    for w,name in pairs({[edit]='OuterBorder',[row]='Row',[fog]='Fog',[canvas]='Canvas'}) do w.GetFName=function() return {ToString=function() return name end} end end
    -- (their members are all set now: checked again)
    game.stub('/Script/UMG.CanvasPanel',canvas);game.stub('/Script/UMG.Border',edit);game.stub('/Script/UMG.CanvasPanelSlot',edit.Slot)
    game.stub('/Script/UMG.HorizontalBox',row);game.stub('/Script/UMG.Widget',fog)
    actions={}
    posts['/Game/Blueprints/Gamemodes/CreativeMode/PlacementAndEditUI/Tabs/WB_WorldProperties.WB_WorldProperties_C:UpdateShowcaseColorButton'](game.stub('/Game/Blueprints/Gamemodes/CreativeMode/PlacementAndEditUI/Tabs/WB_WorldProperties.WB_WorldProperties_C',{ShowcaseFogColorButton=fog,UpdateShowcaseColorButton=function() redrawn=(redrawn or 0)+1 end}))
    local drop;for _,w in ipairs(actions) do if w.kind=='icon' and w.o.tooltip=='Any colour' then drop=w end end
    assert(drop,'a drop button by the colour')
    pc.SelectedActors=empty;actions={};drop.o.on_click();frame()
    assert(added and added.slot.at and added.slot.at.X==618 and added.slot.at.Y==20,'the panel opens right of the edit panel, at its top')
    local list={};for k,w in ipairs(actions) do list[k]=w end
    for _,w in ipairs(list) do if w.o.on_click then w.o.on_click() end;if w.o.on_change then change(w) end end
    frame();assert(#errors==0,'Colours: '..tostring(errors[1]))
    assert(redrawn and redrawn>0,'a colour changed from the drop has the game draw its square anew')
    local removed;added.RemoveFromParent=function() removed=true end
    drop.o.on_click();assert(removed,'its drop again closes it')
end
-- A click whose result is shown in place (undo: its tooltip) builds nothing again.
do
    pc.SelectedActors={GetArrayNum=function() return 2 end,[1]=actor(1),[2]=actor(3)};pc.ActorsToPlace={}
    actions={};tools3.refresh();frame()
    local builds,build=0,tools3.opts.build
    tools3.opts.build=function(...) builds=builds+1;return build(...) end
    for _,w in ipairs(actions) do if w.kind=='icon' and tostring(w.o.tooltip):find('undo',1,true) or w.kind=='icon' and w.o.tooltip=='Nothing to undo' then w.o.on_click() end end
    frame()
    tools3.opts.build=build
    assert(builds==0,'undo shows its result in place, the window is not built again ('..builds..')')
    pc.SelectedActors=empty
end
assert(#worlds==1,'the first world colour gives the map its world settings, once')
local rows={}
local U={checkbox=function(_,o) rows[#rows+1]=o;return {} end,slider=function(_,o) rows[#rows+1]=o;return {} end}
assert(#optionsBuild({},U)==11,'the options are in Settings > Mods (the colour picker\'s two with them; no "3D markers": marks are the one dot drawing)')
for _,o in ipairs(rows) do if o.on_change then o.on_change(true) else o.on_commit(4) end end
assert(#errors==0,tostring(errors[1]))
-- The Explorer: it opens and every control of it works (the library folded open too).
local explorer=windows['WitchItUI explorer']
actions={};explorer.toggle();frame()
local head0,body0=explorer.head_box,explorer.body_box   -- (the boxes of this build: clicking rebuilds the window)
local elist={};for k,w in ipairs(actions) do elist[k]=w end
assert(#elist>4,'the explorer has its controls')
for _,w in ipairs(elist) do
    if w.o.on_click then w.o.on_click() end
    if w.o.on_change then change(w) end
    frame()
end
assert(#errors==0,'Explorer: '..tostring(errors[1]))
-- Only the list scrolls (user 11-21): the search field and the buttons are in the head, the list in the body.
do
    local function where(test) local r;for _,w in ipairs(elist) do if test(w) then r=w end end;return r end
    local search=where(function(w) return w.kind=='input' and w.o.hint=='search name / type' end)
    local group=where(function(w) return w.kind=='button' and tostring(w.o.label):find('^Group') end)
    assert(search and group and search.parent==head0 and group.parent.parent==head0,'the search field and the buttons stay in the head')
    local lists=0
    for _,w in ipairs(created) do if w.kind=='section' and w.parent==body0 then lists=lists+1 end end
    assert(lists==1 and not (function() for _,w in ipairs(created) do if w.kind=='section' and w.parent==head0 and not (w.o and w.o.label) then return true end end end)(),'the list alone is in the scrolling body')
end
-- The Explorer's icon is at the right of the Tools window's bottom bar, not in the tile column.
do
    actions={};tools.refresh()
    local icon;for _,w in ipairs(actions) do if w.kind=='icon' and tostring(w.o.tooltip):find('^Groups') then icon=w end end
    assert(icon and icon.parent==tools.foot_bar,'the Explorer icon is in the bottom bar')
end
-- What a plan misses is told once, by its action - not by every preview of it (TODO 313: "pick the centre
-- point first" 6 times in 1.5 s while the Circle preview was computed again and again).
do
    local function find(test) local r;for _,w in ipairs(actions) do if test(w) then r=w end end;return r end
    local said,log=0,R.log
    R.log=function(_,_,msg) if tostring(msg)=='pick the centre point first' then said=said+1 end end
    pc.SelectedActors={GetArrayNum=function() return 2 end,[1]=actor(1),[2]=actor(3)};pc.ActorsToPlace={}
    tools.open();actions={};tools.refresh();frame()
    find(function(w) return w.kind=='tile' and w.o.label=='Circle' end).o.on_click();frame()
    actions={};tools.refresh()
    find(function(w) return w.kind=='choice' and w.o.options and w.o.options[2].value=='point' end).o.on_change('point');frame()
    tools.focus(true)
    for _=1,6 do actions={};tools.refresh();frame() end
    assert(said==0,'previews of the Circle with no centre point tell nothing ('..said..')')
    actions={};tools.refresh()
    local make=find(function(w) return w.kind=='main' end)
    assert(make,'the Circle page has its make button')
    make.o.on_click();frame()
    assert(said==1,'the make button tells what is missing, once ('..said..')')
    -- (TODO 319: the status line wraps at the window's edge - 'Copies: 7 made and grouped - one click selects them
    -- all' was cut off there)
    local line
    for _,w in ipairs(created) do if w.kind=='text' and w.said=='pick the centre point first' then line=w end end
    assert(line and line.o.wrap~=false,'the status line wraps')
    R.log=log
    tools.focus(false);pc.SelectedActors=empty
end
-- TODO 323: the selection deleted with the game's Delete (its HandleDelete empties SelectedActors itself): the Tools
-- window follows - Replace's button counts what is selected now, not the 5 deleted.
do
    local function find(test) local r;for _,w in ipairs(actions) do if test(w) then r=w end end;return r end
    local main=Kit.main
    Kit.main=function(parent,o) local w=control('main',o);w.parent=parent;return w,function(_,label) w.label=label end end
    local five={GetArrayNum=function() return 5 end}
    for i=1,5 do five[i]=actor(10+i) end
    pc.SelectedActors=five;pc.ActorsToPlace={}
    tools.open();actions={};tools.refresh();frame()
    find(function(w) return w.kind=='tile' and w.o.label=='Brush' end).o.on_click();frame()
    actions={};tools.refresh()
    find(function(w) return w.kind=='tab' and w.o.label=='Replace' end).o.on_click();frame()
    actions={};tools.refresh();frame()
    local function replace() local r;for _,w in ipairs(created) do if w.kind=='main' and tostring(w.label):find('^Replace') then r=w end end;return r end
    assert(replace() and replace().label=='Replace 5','Replace counts the 5 selected: '..tostring(replace() and replace().label))
    local delete=posts[Core.CREATIVE_PC..':HandleDelete']
    assert(delete,'WorldKit hears the game\'s Delete')
    pc.SelectedActors=empty;delete(pc);frame();frame()
    assert(replace().label=='Replace 0','the selection deleted: Replace counts none ('..tostring(replace().label)..')')
    Kit.main=main
    assert(#errors==0,tostring(errors[1]))
end
print('CreativeTools pages passed')
