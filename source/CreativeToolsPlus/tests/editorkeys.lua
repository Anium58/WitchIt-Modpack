-- The game's editor keys made rebindable: on the game's key nothing is held back; on another key
-- the game's key is held back in Creative and the new key calls the game's event (press, and the
-- release once the key is let go).
local dir=debug.getinfo(1,'S').source:match('^@(.+[\\/])')
local game=dofile('review-tests/reflection/game.lua')
FName=function(s) return s end
StaticFindObject=function(path)
    if path=='/Script/Engine.Default__InputSettings' then
        return game.stub('/Script/Engine.InputSettings',{ActionMappings={{ActionName={ToString=function() return 'ActivateUtilitySkill' end},Key={KeyName={ToString=function() return 'E' end}}}}})
    end
    return path
end
local pre,post,events,keys,frames,held,on_key={},{},{},{},{},false,{}
local typing=false   -- (a text field has the keyboard)
local playtest=false   -- (where the player is: the runtime's place, Creative or a Playtest)
local R={log=function() end,values=function(t) return t end,valid=function(v) return v end,
    native={on_key=function(path,fn) on_key[path]=fn end},
    pre=function(path,fn) pre[path]=pre[path] or {};table.insert(pre[path],fn) end,
    post=function(path,fn) post[path]=fn end,on=function(name,fn) events[name]=fn end,
    chord_keys=function(chord) if chord=='Disabled' then return {} end return {(chord=='Shift' and 'LeftShift' or chord=='Ctrl' and 'LeftControl' or chord)} end,
    key=function(id,chord,fn,about) keys[id]={chord=chord,fn=fn,default=chord,about=about,spare=about.spare} end,
    hotkey=function(id) local k=keys[id];return {id=id,current=k.chord,spare=k.spare or 'Disabled'} end,
    -- (as the runtime: the key works where one of its places is the player's)
    key_here=function(id) for _,p in ipairs(keys[id].about.places) do if p==(playtest and 'playtest' or 'creative') then return true end end;return false end,
    key_held=function() return held end,typing=function() return typing end,
    next_frame=function(fn) frames[#frames+1]=fn end}
R.finally=R.finally or function(fn,after,...) local r=table.pack(xpcall(fn,debug.traceback,...)) after() if not r[1] then error(r[2],0) end return table.unpack(r,2,r.n) end   -- (the runtime's)
local calls={}
local function object(class,tag)   -- (an object of that class: its events called are logged)
    return game.stub(class or '/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C',
        setmetatable({IsA=function(_,c) return class==nil or c==class end},
        {__index=function(_,name) return function(_,key) calls[#calls+1]=(tag or '')..name..':'..key.KeyName end end}))
end
local SPECTATOR='/Game/Blueprints/Gamemodes/CreativeMode/B_CreativeSpectator.B_CreativeSpectator_C'
local PROP='/Game/Blueprints/Player/Pawns/B_PropPawnPhysics.B_PropPawnPhysics_C'
local camera=object(SPECTATOR,'camera.')   -- (the flying camera)
local player=object()
rawset(player,'Pawn',camera)
local sessions={}
local Core={session=function() return {is_playtest=playtest} end,on_session=function(fn) sessions[#sessions+1]=fn end}
dofile(dir..'../Scripts/editorkeys.lua')(R,function() return player end,Core)
local function fire(path) local stop;for _,fn in ipairs(pre[path] or {}) do stop=fn(player) or stop end;return stop end
local C='/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C:'
local B='/Game/Blueprints/Player/B_PlayerController.B_PlayerController_C:'
assert(keys['editor.tool'].default=='E','an action key defaults to the game\'s binding')
assert(keys['editor.group'].chord=='Shift' and keys['editor.saved1'].chord=='1' and keys['editor.saved0'].chord=='0')
assert(not keys['editor.delete'],'Delete is not rebindable')
-- On the game's keys: nothing held back, our keys do nothing.
assert(not fire(C..'InpActEvt_LeftShift_K2Node_InputKeyEvent_20'))
keys['editor.group'].fn('Shift');assert(#calls==0)
-- Ctrl of a chord typed in a text field does not take the camera down (Anium 20.12); let go, it is passed on.
assert(not fire(SPECTATOR..':InpActEvt_LeftControl_K2Node_InputKeyEvent_2'),'Ctrl goes down')
typing=true
assert(fire(SPECTATOR..':InpActEvt_LeftControl_K2Node_InputKeyEvent_2')==true and fire(SPECTATOR..':InpActEvt_C_K2Node_InputKeyEvent_0')==true,'not while typing')
assert(not fire(SPECTATOR..':InpActEvt_LeftControl_K2Node_InputKeyEvent_3'),'its release goes through')
assert(not fire(C..'InpActEvt_LeftShift_K2Node_InputKeyEvent_20'),'the other keys as before')
typing=false
-- Shift moved to Ctrl: the game's Shift is held back; Ctrl presses and, let go, releases it.
keys['editor.group'].chord='Ctrl'
assert(fire(C..'InpActEvt_LeftShift_K2Node_InputKeyEvent_20')==true,'the game\'s own Shift is held back')
held=true;keys['editor.group'].fn('Ctrl')
assert(calls[1]=='InpActEvt_LeftShift_K2Node_InputKeyEvent_20:LeftShift')
local wait=table.remove(frames,1);wait();assert(#calls==1,'still held: no release yet')
held=false;table.remove(frames,1)()
assert(calls[2]=='InpActEvt_LeftShift_K2Node_InputKeyEvent_21:LeftShift','let go: the release (the higher node number, user 11-20)')
-- The game's key kept, another as the spare (user 11-20: Tab and T): the game's key is not held back,
-- the spare calls the game's event.
keys['editor.group'].chord,keys['editor.group'].spare='Shift','Ctrl';held=false;calls={};frames={}
assert(not fire(C..'InpActEvt_LeftShift_K2Node_InputKeyEvent_20'),'the game\'s own key still works')
keys['editor.group'].fn('Ctrl');table.remove(frames,1)()
assert(calls[1]=='InpActEvt_LeftShift_K2Node_InputKeyEvent_20:LeftShift' and calls[2]=='InpActEvt_LeftShift_K2Node_InputKeyEvent_21:LeftShift','the spare key presses and releases it')
keys['editor.group'].spare=nil
-- Q moved: held back in Creative only (the base controller's event also runs in matches).
keys['editor.tool'].chord='T'
assert(fire(B..'InpActEvt_ActivateUtilitySkill_K2Node_InputActionEvent_2')==true)
player.IsA=function() return false end
assert(not fire(B..'InpActEvt_ActivateUtilitySkill_K2Node_InputActionEvent_2'),'a match keeps the game\'s Q')
-- The edit window and the item collection read Shift / Tab / Escape themselves (TODO 237): a key whose
-- action the player gave another key passes them on to the game; the game's own keys stay theirs.
local EDIT='/Game/Blueprints/Gamemodes/CreativeMode/PlacementAndEditUI/WB_PlaceAndEditUI.WB_PlaceAndEditUI_C:OnPreviewKeyDown'
local ITEMS='/Game/Blueprints/Gamemodes/CreativeMode/WB_PropCollectionWidgetCreative.WB_PropCollectionWidgetCreative_C:OnPreviewKeyDown'
local function window(path,key) return on_key[path]({},key) end
for _,key in ipairs({'LeftShift','RightShift','Tab','Escape','A','LeftControl'}) do
    assert(window(EDIT,key)==false,'own keys: the edit window keeps '..key)
end
assert(window(ITEMS,'Tab')==false and window(ITEMS,'Escape')==false,'own keys: the item collection keeps Tab')
keys['editor.mode'].chord='T'
assert(window(EDIT,'Tab')==true and window(ITEMS,'Tab')==true,'Tab given to T: both windows pass Tab on')
assert(window(EDIT,'T')==false and window(EDIT,'Escape')==false,'the rest of the edit window stays')
keys['editor.mode'].spare='Tab'
assert(window(EDIT,'Tab')==false and window(ITEMS,'Tab')==false,'Tab kept as the spare: the windows keep it')
keys['editor.mode'].chord,keys['editor.mode'].spare='Tab',nil
keys['editor.menu'].chord='P'
assert(window(EDIT,'Escape')==true and window(ITEMS,'Escape')==false,'Escape given away: the edit window passes it on')
keys['editor.menu'].chord='Escape'
keys['editor.group'].chord='Ctrl'
assert(window(EDIT,'LeftShift')==true and window(EDIT,'RightShift')==true,'Shift given away: both Shifts pass the edit window')
assert(window(EDIT,'LeftControl')==true and window(EDIT,'A')==true,'and every other key: the window would clear its Shift')
assert(window(EDIT,'Tab')==false and window(EDIT,'Escape')==false,'its own Tab and Escape still work')
keys['editor.group'].chord='Shift'
assert(keys['editor.f5'],'F5 is rebindable too (only Delete is not)')
-- Every key registers in the real runtime too (its refusals, e.g. F5 for a mod shortcut, end the mod's start).
local saved={}
local real={settings=function(name,d) saved[name]=saved[name] or d;return saved[name] end,save_settings=function() end,
    mod_name=function() return 'Creative Tools' end,owner=function() return 'CreativeToolsPlus' end,
    native={on_input=function() end}}
dofile('candidate/runtime-source/WitchItRuntime/Scripts/keys.lua')(real,function() end,function() end)
for id,k in pairs(keys) do
    local ok,why=pcall(real.key,id,k.default,function() end,k.about or {})
    assert(ok,id..' is refused by the runtime: '..tostring(why))
end
-- The Creative screen's key hints show the key the player gave the action (live 11-19: still Q).
local hud,nested,others
local function tex(key) return game.stub('/Script/Engine.Texture2D',{GetFName=function() return {ToString=function() return 'T_Keyboard_Black_'..key end} end,key=key,GetAddress=function(self) return self end}) end
local TEX={}   -- (one texture object per picture, as the engine's)
local function picture(key) TEX[key]=TEX[key] or tex(key);return TEX[key] end
local NAMES={Tab='Tab',LeftAlt='Alt',LeftShift='Shift',One='1',Zero='0'}
local function icon(key,outer)
    local i={}
    local bound={KeyName={ToString=function(self) return self.v end,v=key}}
    local drawn=game.stub('/Script/UMG.Image',{IsA=function(_,c) return c=='/Script/UMG.Image' end})   -- (the icon's picture: an Image)
    drawn.Brush={}
    setmetatable(drawn.Brush,{__index=function(_,f) if f=='ResourceObject' then return picture(NAMES[bound.KeyName.v] or bound.KeyName.v) end end})
    i.WidgetTree={RootWidget={IsA=function() return false end,GetAllChildren=function() return {drawn} end}}
    function i:GetAddress() return self end
    function i:GetOuter() return outer end
    i.BoundKey=bound
    function i:SetBoundKey(k) self.BoundKey.KeyName.v=k.KeyName;if post[ICONPATH] then post[ICONPATH](self) end end
    function i:IsA(c) return c==ICONCLASS or c=='/Script/UMG.UserWidget' end
    return game.stub('/Game/UserInterface/ControllerIcons/WB_ControllerIcon.WB_ControllerIcon_C',i)
end
ICONPATH='/Game/UserInterface/ControllerIcons/WB_ControllerIcon.WB_ControllerIcon_C:SetBoundKey'
ICONCLASS='/Game/UserInterface/ControllerIcons/WB_ControllerIcon.WB_ControllerIcon_C'
-- (a panel of the screen's tree: its children)
local function panel(list) return {IsA=function(_,c) return c=='/Script/UMG.PanelWidget' end,GetAllChildren=function() return list() end} end
-- (the screen's icons, one of them inside a nested widget of it; another screen's icon stays as it is)
local HUDCLASS='/Game/UserInterface/CreativeMode/WB_CreativeHUD.WB_CreativeHUD_C'
hud={GetAddress=function(self) return self end}
nested=game.stub('/Script/UMG.UserWidget',{GetAddress=function(self) return self end,GetOuter=function() return hud end,
    IsA=function(_,c) return c=='/Script/UMG.UserWidget' end})
hud.ModifyModeIcon,hud.SwitchModeIcon,hud.DeleteIcon=icon('E',hud),icon('Tab',nested),icon('Delete',hud)
game.stub(HUDCLASS,hud)
others=icon('E',{GetAddress=function(self) return self end,GetOuter=function() return nil end})
-- The pictures of keys: Tab (change mode), Alt + 1 (save selection), the mouse wheel (not a rebindable key).
local function image(key)
    local m={Brush={ResourceObject=picture(key)}}
    function m:GetAddress() return self end
    function m:GetOuter() return hud end
    function m:SetBrushFromTexture(t) self.Brush.ResourceObject=t end
    function m:IsA(c) return c=='/Script/UMG.Image' end
    return game.stub('/Script/UMG.Image',m)
end
local tabImage,altImage,oneImage,wheelImage=image('Tab'),image('Alt'),image('1'),image('Mouse_Middle')
FindFirstOf=function() return hud end
-- (the screen's tree: its icons and pictures, one icon inside the nested widget; the other screen's icon is in none)
local pictures={tabImage,altImage,oneImage,wheelImage}
nested.WidgetTree={RootWidget=panel(function() return {hud.SwitchModeIcon} end)}
hud.WidgetTree={RootWidget=panel(function()
    local l={hud.ModifyModeIcon,nested,hud.DeleteIcon}
    for _,m in ipairs(pictures) do l[#l+1]=m end
    return l
end)}
FindAllOf=function() error('the screen is walked, not every object of a class') end
keys['editor.tool'].chord='E';keys['editor.mode'].chord='Tab'
post['/Game/UserInterface/CreativeMode/WB_CreativeHUD.WB_CreativeHUD_C:Construct'](hud)
assert(hud.ModifyModeIcon.BoundKey.KeyName.v=='E' and hud.SwitchModeIcon.BoundKey.KeyName.v=='Tab','own keys: the game\'s hints')
keys['editor.tool'].chord='T';events.hotkeys()
assert(hud.ModifyModeIcon.BoundKey.KeyName.v=='T' and hud.DeleteIcon.BoundKey.KeyName.v=='Delete','rebound: the hint shows the new key')
assert(others.BoundKey.KeyName.v=='E','an icon outside the Creative screen is not touched')
hud.ModifyModeIcon:SetBoundKey({KeyName='E'})
assert(hud.ModifyModeIcon.BoundKey.KeyName.v=='T','the screen setting its hints again keeps the new key')
keys['editor.tool'].chord='E';events.hotkeys()
assert(hud.ModifyModeIcon.BoundKey.KeyName.v=='E','back on the game\'s key: its hint')
-- A picture of a rebound key shows the new key's picture (the one the game's key icon draws for it).
keys['editor.mode'].chord='T';keys['editor.mouse'].chord='Ctrl';events.hotkeys()
assert(tabImage.Brush.ResourceObject==picture('T') and altImage.Brush.ResourceObject==picture('LeftControl'),'Tab and Alt pictures: the new keys')
assert(oneImage.Brush.ResourceObject==picture('1') and wheelImage.Brush.ResourceObject==picture('Mouse_Middle'),'the others as they were')
assert(hud.ModifyModeIcon.BoundKey.KeyName.v=='E','the icon lent to draw a picture shows its own key again')
keys['editor.mode'].chord='Tab';keys['editor.mouse'].chord='Alt';events.hotkeys()
assert(tabImage.Brush.ResourceObject==picture('Tab') and altImage.Brush.ResourceObject==picture('Alt'),'back on the game\'s keys: its pictures')
-- A rebound picture keeps its record: rebound twice it shows the second key, back home the game's own.
keys['editor.mode'].chord='T';events.hotkeys();keys['editor.mode'].chord='Y';events.hotkeys()
assert(tabImage.Brush.ResourceObject==picture('Y'),'rebound again: the new key')
keys['editor.mode'].chord='Tab';events.hotkeys()
assert(tabImage.Brush.ResourceObject==picture('Tab'),'and back: the game\'s')
-- The screen made again (after a Playtest) has new pictures at old addresses (live VM2 23.11: the '1' of
-- Alt + 1 took the Q picture an old picture there had shown): each shows its own key.
local fresh=image('1');function fresh:GetAddress() return tabImage end
local fresh2=image('Q');function fresh2:GetAddress() return oneImage end
pictures={fresh,fresh2,altImage}
post['/Game/UserInterface/CreativeMode/WB_CreativeHUD.WB_CreativeHUD_C:Construct'](hud)
assert(fresh.Brush.ResourceObject==picture('1') and fresh2.Brush.ResourceObject==picture('Q'),'a new picture at an old address shows its own key')
keys['editor.saved1'].chord='K';events.hotkeys()
assert(fresh.Brush.ResourceObject==picture('K'),'and follows its own action\'s key')
keys['editor.saved1'].chord='1';events.hotkeys()
-- The same for the screen's key icons (review R3, finding 5): a new icon at an old icon's address shows its own
-- game key, not the one the old icon there showed.
keys['editor.tool'].chord='T';events.hotkeys()
assert(hud.ModifyModeIcon.BoundKey.KeyName.v=='T')
local old=hud.ModifyModeIcon
hud.ModifyModeIcon=icon('Tab',hud);function hud.ModifyModeIcon:GetAddress() return old end
post['/Game/UserInterface/CreativeMode/WB_CreativeHUD.WB_CreativeHUD_C:Construct'](hud)
assert(hud.ModifyModeIcon.BoundKey.KeyName.v=='Tab','a new icon at an old address: its own key (Tab), not the old one\'s')
keys['editor.tool'].chord='E';keys['editor.mode'].chord='Y';events.hotkeys()
assert(hud.ModifyModeIcon.BoundKey.KeyName.v=='Y','and follows its own action\'s key')
keys['editor.mode'].chord='Tab';events.hotkeys()
hud.ModifyModeIcon=old
-- The flying camera's down (TODO 306, user 24.11): the game's keys by default - Ctrl the key, C the spare.
local S='/Game/Blueprints/Gamemodes/CreativeMode/B_CreativeSpectator.B_CreativeSpectator_C:'
local down=keys['editor.down']
assert(down and down.default=='Ctrl' and down.spare=='C' and down.about.game and down.about.label=='Fly down','fly down: the game\'s Ctrl, C the spare')
assert(not fire(S..'InpActEvt_LeftControl_K2Node_InputKeyEvent_2') and not fire(S..'InpActEvt_LeftControl_K2Node_InputKeyEvent_3'),'Ctrl lowers the camera as the game\'s')
assert(not fire(S..'InpActEvt_C_K2Node_InputKeyEvent_0') and not fire(S..'InpActEvt_C_K2Node_InputKeyEvent_1'),'and C')
calls={};frames={};down.fn('C');assert(#calls==0 and #frames==0,'the game\'s own keys: no second press from here')
-- Ctrl given away (Creative's Ctrl chords): the game's Ctrl is held back, C still lowers it.
down.chord='Disabled'
assert(fire(S..'InpActEvt_LeftControl_K2Node_InputKeyEvent_2')==true and not fire(S..'InpActEvt_C_K2Node_InputKeyEvent_0'),'Ctrl held back, C kept')
-- Given X and no spare: both game keys held back, X presses Ctrl on the camera and, let go, releases it.
down.chord,down.spare='X',nil
assert(fire(S..'InpActEvt_C_K2Node_InputKeyEvent_0')==true and fire(S..'InpActEvt_LeftControl_K2Node_InputKeyEvent_2')==true,'both given away: held back')
calls={};frames={};held=true;down.fn('X')
assert(calls[1]=='camera.InpActEvt_LeftControl_K2Node_InputKeyEvent_2:LeftControl','X presses the camera\'s down')
held=false;table.remove(frames,1)()
assert(calls[2]=='camera.InpActEvt_LeftControl_K2Node_InputKeyEvent_3:LeftControl','let go: up again')
-- In Playtest (no camera) a key given to it does nothing.
local prop=object(PROP,'prop.')   -- (the witch's prop)
rawset(player,'Pawn',prop);down.chord='X';calls={};frames={};down.fn('X')
assert(#calls==0 and #frames==0,'Playtest: the camera\'s key calls nothing on the prop')
down.chord,down.spare='Ctrl','C'
-- Playtest (TODO 310): the game's Stabilize key (Shift) stands the witch's prop up as in a match: the Creative
-- controller's Shift events call the prop's own Stabilize events.
player.IsA=function() return true end;calls={}
assert(not fire(C..'InpActEvt_LeftShift_K2Node_InputKeyEvent_20'))
assert(calls[1]=='prop.InpActEvt_Stabilize_K2Node_InputActionEvent_11:LeftShift','Shift down: the prop stands up')
fire(C..'InpActEvt_LeftShift_K2Node_InputKeyEvent_21')
assert(calls[2]=='prop.InpActEvt_Stabilize_K2Node_InputActionEvent_12:LeftShift','Shift let go: it is let go')
-- Shift given to the group action elsewhere: the game's Shift event is held back, the prop still stands up;
-- the new key's replay of the Shift event does not.
keys['editor.group'].chord='Ctrl';calls={};frames={}
assert(fire(C..'InpActEvt_LeftShift_K2Node_InputKeyEvent_20')==true and calls[1]=='prop.InpActEvt_Stabilize_K2Node_InputActionEvent_11:LeftShift')
calls={};held=true;keys['editor.group'].fn('Ctrl')
assert(#calls==1 and calls[1]=='InpActEvt_LeftShift_K2Node_InputKeyEvent_20:LeftShift','the replay is the group action only')
held=false;table.remove(frames,1)();keys['editor.group'].chord='Shift'
-- While editing (the camera, no prop) Shift stands nothing up; other keys never do.
rawset(player,'Pawn',camera);calls={}
fire(C..'InpActEvt_LeftShift_K2Node_InputKeyEvent_20');fire(C..'InpActEvt_R_K2Node_InputKeyEvent_18')
assert(#calls==0,'editing: Shift is the editor\'s alone')
rawset(player,'Pawn',prop);fire(C..'InpActEvt_R_K2Node_InputKeyEvent_18');fire(C..'InpActEvt_LeftAlt_K2Node_InputKeyEvent_16')
assert(#calls==0,'Playtest: only the Stabilize key stands the prop up')
-- A Playtest plays the match's keys (live VM2 11-22: a rebound Move / turn / size held the witch's Q back):
-- nothing is held back there, and the editor's own new key does not call the game's event.
keys['editor.tool'].chord='J'
playtest=true;calls={}
assert(not fire(B..'InpActEvt_ActivateUtilitySkill_K2Node_InputActionEvent_2'),'in a Playtest the game\'s Q is not held back')
assert(table.concat(keys['editor.tool'].about.places,',')=='creative','the editor\'s J works in the editor only (the runtime\'s dispatcher)')
assert(table.concat(keys['editor.f5'].about.places,',')=='creative,playtest' and table.concat(keys['editor.menu'].about.places,',')=='creative,playtest','F5 and Escape: in both')
keys['editor.f5'].chord='F9'
assert(fire(C..'InpActEvt_F5_K2Node_InputKeyEvent_0'),'F5 rebound stays held back in a Playtest (it ends the Playtest)')
calls={};keys['editor.f5'].fn('F9');assert(#calls==1,'and the new key ends the Playtest')
keys['editor.f5'].chord='F5'
playtest=false
assert(fire(B..'InpActEvt_ActivateUtilitySkill_K2Node_InputActionEvent_2'),'in the editor it is held back again')
keys['editor.tool'].chord='E'
print('Editor keys passed')
